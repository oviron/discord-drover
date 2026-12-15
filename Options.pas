unit Options;

{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
{$ENDIF}

interface

uses
{$IFDEF FPC}
  SysUtils,
  IniFiles,
  RegExpr,
  DiscordFolders;
{$ELSE}
  System.SysUtils,
  System.IniFiles,
  System.RegularExpressions,
  DiscordFolders;
{$ENDIF}

const
  DLL_FILENAME = 'version.dll';
  DLL_FILENAME_X64 = 'version.x64.dll';
  DLL_FILENAME_X86 = 'version.x86.dll';
  PHOENIX_DLL_FILENAME = 'CoreMessaging.dll';
  OPTIONS_FILENAME = 'drover.ini';
  PACKET_FILENAME = 'drover-packet.bin';

type
  TDroverOptions = record
    proxy: string;
  end;

  TProxyValue = record
    isSpecified: boolean;
    prot: string;
    login: string;
    password: string;
    host: string;
    port: integer;
    isHttp: boolean;
    isSocks5: boolean;
    isAuth: boolean;

    procedure ParseFromString(url: string);
    function FormatToHttpEnv: string;
    function FormatToChromeProxy: string;
    function FormatToProxyUrl: string;
  end;

function LoadOptions(filename: string): TDroverOptions;
function SaveOptions(filename: string; opt: TDroverOptions): boolean;
function GetExtraFilenames(const dir: string; forUninstall: boolean): TArray<string>;
function GetTargetDllFilename(isPhoenix: boolean): string;
function DllSourceForDir(const srcDir, discordDir: string; const fallbackModulePath: string = ''): string;

implementation

procedure TProxyValue.ParseFromString(url: string);
var
{$IFDEF FPC}
  re: TRegExpr;
{$ELSE}
  match: TMatch;
{$ENDIF}
begin
  isSpecified := false;
  prot := '';
  login := '';
  password := '';
  host := '';
  port := 0;
  isHttp := false;
  isSocks5 := false;
  isAuth := false;

{$IFDEF FPC}
  re := TRegExpr.Create;
  try
    re.ModifierI := True;
    re.ModifierM := False;
    re.ModifierS := False;
    re.Expression := '^(?:([a-z0-9]+)://)?(?:(.+):(.+)@)?(.+):([0-9]+)$';
    if not re.Exec(Trim(url)) then
      exit;

    isSpecified := true;

    prot := LowerCase(Trim(re.Match[1]));
    if (prot = '') or (prot = 'https') then
      prot := 'http';

    login := Trim(re.Match[2]);
    password := Trim(re.Match[3]);

    host := Trim(re.Match[4]);
    port := StrToIntDef(re.Match[5], 0);
  finally
    re.Free;
  end;
{$ELSE}
  match := TRegEx.match(Trim(url), '\A(?:([a-z\d]+)://)?(?:(.+):(.+)@)?(.+):(\d+)\z', [roIgnoreCase]);
  if not match.Success then
    exit;

  isSpecified := true;

  prot := LowerCase(Trim(match.Groups[1].Value));
  if (prot = '') or (prot = 'https') then
    prot := 'http';

  login := Trim(match.Groups[2].Value);
  password := Trim(match.Groups[3].Value);

  host := Trim(match.Groups[4].Value);
  port := StrToIntDef(match.Groups[5].Value, 0);
{$ENDIF}

  isHttp := (prot = 'http');
  isSocks5 := (prot = 'socks5');
  isAuth := (login <> '') and (password <> '');
end;

function TProxyValue.FormatToHttpEnv: string;
begin
  if not isSpecified then
    exit('');

  result := 'http://';
  if isAuth then
    result := result + login + ':' + password + '@';
  result := result + host + ':' + IntToStr(port);
end;

function TProxyValue.FormatToChromeProxy: string;
begin
  if isSpecified then
    result := Format('%s://%s:%d', [prot, host, port])
  else
    result := '';
end;

function TProxyValue.FormatToProxyUrl: string;
begin
  if not isSpecified then
    exit('');

  result := prot + '://';
  if isAuth then
    result := result + login + ':' + password + '@';
  result := result + host + ':' + IntToStr(port);
end;

function LoadOptions(filename: string): TDroverOptions;
var
  f: TIniFile;
begin
  result := Default (TDroverOptions);

  try
    f := TIniFile.Create(filename);
    try
      with f do
      begin
        result.proxy := ReadString('drover', 'proxy', '');
      end;
    finally
      f.Free;
    end;
  except
  end;
end;

function GetExtraFilenames(const dir: string; forUninstall: boolean): TArray<string>;
begin
  result := [PACKET_FILENAME, DLL_FILENAME_X64, DLL_FILENAME_X86];
end;

function GetTargetDllFilename(isPhoenix: boolean): string;
begin
  if isPhoenix then
    result := PHOENIX_DLL_FILENAME
  else
    result := DLL_FILENAME;
end;

// The build of version.dll that a Discord folder can load depends on the bitness of the Discord
// executable in that folder. Returns the source path to copy from, or an empty string when no
// build matching that folder is available.
function DllSourceForDir(const srcDir, discordDir: string; const fallbackModulePath: string = ''): string;
var
  isX64: boolean;
  name: string;
begin
  isX64 := DiscordExeIsWin64(discordDir);

  if isX64 then
    name := DLL_FILENAME_X64
  else
    name := DLL_FILENAME_X86;

  if FileExists(srcDir + name) then
    exit(srcDir + name);

  if FileExists(srcDir + DLL_FILENAME) and (FileIsWin64(srcDir + DLL_FILENAME) = isX64) then
    exit(srcDir + DLL_FILENAME);

  if FileExists(srcDir + PHOENIX_DLL_FILENAME) and (FileIsWin64(srcDir + PHOENIX_DLL_FILENAME) = isX64) then
    exit(srcDir + PHOENIX_DLL_FILENAME);

  if (fallbackModulePath <> '') and FileExists(fallbackModulePath) and (FileIsWin64(fallbackModulePath) = isX64) then
    exit(fallbackModulePath);

  result := '';
end;

function SaveOptions(filename: string; opt: TDroverOptions): boolean;
var
  f: TextFile;
begin
  try
    AssignFile(f, filename);
    try
      Rewrite(f);
      WriteLn(f, '[drover]');
      WriteLn(f, Trim('proxy = ' + opt.proxy));
    finally
      CloseFile(f);
    end;
    result := true;
  except
    result := false;
  end;
end;

end.
