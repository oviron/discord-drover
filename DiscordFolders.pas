unit DiscordFolders;

interface

{$IFDEF FPC}
uses
  SysUtils,
  Windows,
  FpcCompat;
{$ELSE}
uses
  System.SysUtils;
{$ENDIF}

const
  DISCORD_FILENAME_MAIN = 'Discord.exe';
  DISCORD_FILENAME_CANARY = 'DiscordCanary.exe';
  DISCORD_FILENAME_PTB = 'DiscordPTB.exe';
  DISCORD_FILENAMES: array [0 .. 2] of string = (DISCORD_FILENAME_MAIN, DISCORD_FILENAME_CANARY, DISCORD_FILENAME_PTB);

  DISCORD_ORIG_FILENAME = 'Discord_orig.exe';
  DISCORD_MEDIA_FILENAME = 'discord_media.exe';
  DISCORD_UPDATER_BOOTSTRAP_FILENAME = 'updater_bootstrap.exe';
  DISCORD_CRASH_HANDLER_FILENAME = 'Discord Helper (Crash Handler).exe';

  DLL_FILENAME = 'version.dll';
  OPTIONS_FILENAME = 'drover.ini';
  PACKET_FILENAME = 'drover-packet.bin';
  BACKUP_LAUNCHER_FILENAME = 'drover-launcher.bin';
  // How this fork's v0.10 and v0.11 loaded into phoenix-* folders
  OLD_PHOENIX_DLL_FILENAME = 'CoreMessaging.dll';

  // A process loads only a DLL of its own bitness, so the package has both builds. They are installed under
  // the names above; the root folder also keeps both DLLs for the app-* folders of later updates.
  DLL_FILENAME_X64 = 'version.x64.dll';
  DLL_FILENAME_X86 = 'version.x86.dll';
  LAUNCHER_FILENAME_X64 = 'drover-launcher.x64.bin';
  LAUNCHER_FILENAME_X86 = 'drover-launcher.x86.bin';

  ORIG_LAUNCHER_INVALID_MESSAGE = '%s is missing, unreadable, or invalid. Try again; if the problem persists, ' +
    'reinstall Discord and run Discord Drover again.';

function IsDiscordExecutable(const filename: string): boolean;
function IsOrigLauncherExecutable(const filename: string): boolean;
function IsInjectableAuxiliaryExecutable(const filename: string): boolean;
function IsAnyDiscordProcessExecutable(const filename: string): boolean;
function DirHasDiscordExecutable(const dir: string): boolean;
function IsAppHostDir(const dir: string): boolean;
function IsClientHostDir(const dir: string): boolean;
function DiscordRootOf(const dir: string): string;
function DetectRootDiscordExecutableName(const rootDir: string): string;
function GetAppHostDirs(const rootDir: string): TArray<string>;
function GetPhoenixDirs(const rootDir: string): TArray<string>;

function IsDroverShim(const filePath: string): boolean;
function IsNativeDiscordLauncher(const filePath: string): boolean;

function IsWin64Image(const filePath: string; out isWin64: boolean): boolean;
function IsWin64DiscordDir(const dir: string): boolean;
function IsWin64DiscordRoot(const rootDir: string): boolean;
function FindDllForBitness(const srcDir: string; isWin64: boolean): string;
function FindLauncherForBitness(const srcDir: string; isWin64: boolean): string;

implementation

{$IFNDEF FPC}
uses
  Winapi.Windows,
  System.IOUtils;
{$ENDIF}

const
  // Must match {$SETPEUSERVERSION 17490.20310} in launcher.dpr; fixed marker, never change across releases
  SHIM_IMAGE_MAJOR = 17490;
  SHIM_IMAGE_MINOR = 20310;
  SHIM_IMAGE_VERSION = (Int64(SHIM_IMAGE_MAJOR) shl 16) or SHIM_IMAGE_MINOR;

function IsDiscordExecutable(const filename: string): boolean;
var
  s: string;
begin
  for s in DISCORD_FILENAMES do
  begin
    if SameText(s, filename) then
      exit(true);
  end;

  result := false;
end;

function IsOrigLauncherExecutable(const filename: string): boolean;
begin
  result := SameText(filename, DISCORD_ORIG_FILENAME);
end;

function IsInjectableAuxiliaryExecutable(const filename: string): boolean;
begin
  result := SameText(filename, DISCORD_MEDIA_FILENAME) or SameText(filename, DISCORD_UPDATER_BOOTSTRAP_FILENAME);
end;

function IsAnyDiscordProcessExecutable(const filename: string): boolean;
begin
  result := IsDiscordExecutable(filename) or IsOrigLauncherExecutable(filename) or
    IsInjectableAuxiliaryExecutable(filename) or SameText(filename, DISCORD_CRASH_HANDLER_FILENAME);
end;

function DirHasDiscordExecutable(const dir: string): boolean;
var
  path, s: string;
begin
  path := IncludeTrailingPathDelimiter(dir);
  for s in DISCORD_FILENAMES do
  begin
    if FileExists(path + s) then
      exit(true);
  end;

  result := false;
end;

function ExtractFolderLowerName(const dir: string): string;
begin
  result := LowerCase(ExtractFileName(ExcludeTrailingPathDelimiter(dir)));
end;

function IsAppHostDir(const dir: string): boolean;
begin
  result := Copy(ExtractFolderLowerName(dir), 1, 4) = 'app-';
end;

function IsClientHostDir(const dir: string): boolean;
begin
  result := IsAppHostDir(dir) or (Copy(ExtractFolderLowerName(dir), 1, 8) = 'phoenix-');
end;

function DiscordRootOf(const dir: string): string;
begin
  result := IncludeTrailingPathDelimiter(dir);
  if IsClientHostDir(result) then
    result := IncludeTrailingPathDelimiter(ExtractFilePath(ExcludeTrailingPathDelimiter(result)));
end;

function DetectRootDiscordExecutableName(const rootDir: string): string;
var
  s, folderName: string;
begin
  for s in DISCORD_FILENAMES do
    if FileExists(IncludeTrailingPathDelimiter(rootDir) + s) then
      exit(s);

  folderName := ExtractFileName(ExcludeTrailingPathDelimiter(rootDir));
  for s in DISCORD_FILENAMES do
    if SameText(ChangeFileExt(s, ''), folderName) then
      exit(s);

  result := DISCORD_FILENAME_MAIN;
end;

function GetAppHostDirs(const rootDir: string): TArray<string>;
var
  dir: string;
begin
  result := nil;
  if TDirectory.Exists(rootDir) then
    for dir in TDirectory.GetDirectories(rootDir, 'app-*') do
      if DirHasDiscordExecutable(dir) then
        result := result + [IncludeTrailingPathDelimiter(dir)];
end;

function GetPhoenixDirs(const rootDir: string): TArray<string>;
var
  dir: string;
begin
  result := nil;
  if TDirectory.Exists(rootDir) then
    for dir in TDirectory.GetDirectories(rootDir, 'phoenix-*') do
      result := result + [IncludeTrailingPathDelimiter(dir)];
end;

function ReadNtHeaders(const filePath: string; out ntHdr: TImageNtHeaders32): boolean;
const
  OPT_IMAGE_VER_END = 48; // end of MinorImageVersion; layout up to here is identical in PE32 and PE32+
  NT_HEADERS_PREFIX_SIZE = SizeOf(DWORD) + SizeOf(TImageFileHeader) + OPT_IMAGE_VER_END;
var
  hFile: THandle;
  fileSize: Int64;
  bytesRead: DWORD;
  dosHdr: TImageDosHeader;
begin
  result := false;
  hFile := CreateFileW(PWideChar(filePath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if hFile = INVALID_HANDLE_VALUE then
    exit;

  try
    if not GetFileSizeEx(hFile, fileSize) then
      exit;
    if (not ReadFile(hFile, dosHdr, SizeOf(dosHdr), bytesRead, nil)) or (bytesRead <> SizeOf(dosHdr)) or
      (dosHdr.e_magic <> IMAGE_DOS_SIGNATURE) or (dosHdr._lfanew < SizeOf(dosHdr)) then
      exit;
    if (not SetFilePointerEx(hFile, dosHdr._lfanew, nil, FILE_BEGIN)) or
      (not ReadFile(hFile, ntHdr, NT_HEADERS_PREFIX_SIZE, bytesRead, nil)) or (bytesRead <> NT_HEADERS_PREFIX_SIZE) or
      (ntHdr.Signature <> IMAGE_NT_SIGNATURE) then
      exit;
    if ((ntHdr.FileHeader.Characteristics and IMAGE_FILE_EXECUTABLE_IMAGE) = 0) or
      (ntHdr.FileHeader.SizeOfOptionalHeader < OPT_IMAGE_VER_END) or
      ((ntHdr.OptionalHeader.Magic <> IMAGE_NT_OPTIONAL_HDR32_MAGIC) and
      (ntHdr.OptionalHeader.Magic <> IMAGE_NT_OPTIONAL_HDR64_MAGIC)) or
      (Int64(dosHdr._lfanew) + SizeOf(DWORD) + SizeOf(TImageFileHeader) + ntHdr.FileHeader.SizeOfOptionalHeader >
      fileSize) then
      exit;

    result := true;
  finally
    CloseHandle(hFile);
  end;
end;

function GetExeImageVersion(const filePath: string): Int64;
var
  ntHdr: TImageNtHeaders32;
begin
  if ReadNtHeaders(filePath, ntHdr) and ((ntHdr.FileHeader.Characteristics and IMAGE_FILE_DLL) = 0) then
    result := (Int64(ntHdr.OptionalHeader.MajorImageVersion) shl 16) or ntHdr.OptionalHeader.MinorImageVersion
  else
    result := -1;
end;

function IsDroverShim(const filePath: string): boolean;
begin
  result := GetExeImageVersion(filePath) = SHIM_IMAGE_VERSION;
end;

function IsNativeDiscordLauncher(const filePath: string): boolean;
var
  ver: Int64;
begin
  ver := GetExeImageVersion(filePath);
  result := (ver >= 0) and (ver <> SHIM_IMAGE_VERSION);
end;

// Returns False if the file is not a readable x64 or x86 image.
function IsWin64Image(const filePath: string; out isWin64: boolean): boolean;
var
  ntHdr: TImageNtHeaders32;
begin
  isWin64 := false;
  if not ReadNtHeaders(filePath, ntHdr) then
    exit(false);
  isWin64 := ntHdr.FileHeader.Machine = $8664; // IMAGE_FILE_MACHINE_AMD64
  result := isWin64 or (ntHdr.FileHeader.Machine = $014C); // IMAGE_FILE_MACHINE_I386
end;

// Discord's current builds are 64-bit, so that is the answer when nothing readable is found.
function IsWin64DiscordDir(const dir: string): boolean;
var
  s: string;
  isWin64: boolean;
begin
  for s in DISCORD_FILENAMES do
    if IsWin64Image(IncludeTrailingPathDelimiter(dir) + s, isWin64) then
      exit(isWin64);
  result := true;
end;

// The bitness of Discord's own launcher, whether or not the shim has already taken its place.
function IsWin64DiscordRoot(const rootDir: string): boolean;
var
  root, appPath, dir: string;
  isWin64: boolean;
begin
  root := IncludeTrailingPathDelimiter(rootDir);
  appPath := root + DetectRootDiscordExecutableName(root);
  if IsNativeDiscordLauncher(appPath) and IsWin64Image(appPath, isWin64) then
    exit(isWin64);
  if IsWin64Image(root + DISCORD_ORIG_FILENAME, isWin64) then
    exit(isWin64);
  for dir in GetAppHostDirs(root) do
    exit(IsWin64DiscordDir(dir));
  result := true;
end;

function FindFileForBitness(const srcDir, nameX64, nameX86, commonName: string; isWin64: boolean): string;
var
  found: boolean;
begin
  if isWin64 then
    result := srcDir + nameX64
  else
    result := srcDir + nameX86;
  if IsWin64Image(result, found) and (found = isWin64) then
    exit;
  result := srcDir + commonName;
  if not(IsWin64Image(result, found) and (found = isWin64)) then
    result := '';
end;

// Both return '' if srcDir has no build of that bitness.
function FindDllForBitness(const srcDir: string; isWin64: boolean): string;
begin
  result := FindFileForBitness(srcDir, DLL_FILENAME_X64, DLL_FILENAME_X86, DLL_FILENAME, isWin64);
end;

function FindLauncherForBitness(const srcDir: string; isWin64: boolean): string;
begin
  result := FindFileForBitness(srcDir, LAUNCHER_FILENAME_X64, LAUNCHER_FILENAME_X86, BACKUP_LAUNCHER_FILENAME, isWin64);
  if not IsDroverShim(result) then
    result := '';
end;

end.
