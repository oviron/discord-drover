unit Main;

interface

{$IFDEF FPC}
uses
  Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, Registry, JwaTlHelp32,
  Menus, ShellApi, Windows, FpcCompat, Options, DiscordFolders;
{$ELSE}
uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, System.Win.Registry, System.RegularExpressions,
  Options, TlHelp32, Vcl.Menus, ShellApi, DiscordFolders;
{$ENDIF}

type
  TfrmMain = class(TForm)
    pType: TPanel;
    rbHttp: TRadioButton;
    rbSocks: TRadioButton;
    btnInstall: TButton;
    btnUninstall: TButton;
    eHost: TEdit;
    ePort: TEdit;
    lHost: TLabel;
    lPort: TLabel;
    MainMenu: TMainMenu;
    miAbout: TMenuItem;
    cbAuth: TCheckBox;
    eLogin: TEdit;
    ePassword: TEdit;
    lLogin: TLabel;
    lPassword: TLabel;
    rbDirect: TRadioButton;
    cbUdp: TCheckBox;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure btnInstallClick(Sender: TObject);
    procedure btnUninstallClick(Sender: TObject);
    procedure miAboutClick(Sender: TObject);
    procedure cbAuthClick(Sender: TObject);
    procedure rbDirectClick(Sender: TObject);
    procedure rbHttpClick(Sender: TObject);
    procedure rbSocksClick(Sender: TObject);
  private
    currentProcessDir: string;

    function FindMostSuitableOptionsPath: string;
    procedure FindDiscordBaseDirs(list: TStringList);
    procedure InstallFilesIntoDir(const dir: string; isWin64: boolean; const opt: TDroverOptions; errors: TStringList);
    procedure InstallRootInBaseDir(const baseDir: string; const opt: TDroverOptions; errors: TStringList);
    function IsDiscordRunning: boolean;
    function ShowDiscordRunningMessage: boolean;
    function ShowRunFromDiscordFolderMessage(baseDirs: TStringList): boolean;
    procedure ProcessProxyTypeRadioButtonValue;
    procedure ProcessAuthCheckBoxValue;
    function ValidateAndPrepareProxySettings(var opt: TDroverOptions): boolean;
  public
    { Public declarations }
  end;

var
  frmMain: TfrmMain;

implementation

{$IFDEF FPC}
{$R *.lfm}
{$ELSE}
{$R *.dfm}
{$ENDIF}

procedure TfrmMain.FormCreate(Sender: TObject);
var
  optPath: string;
  opt: TDroverOptions;
  proxyValue: TProxyValue;
begin
  currentProcessDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));

  optPath := FindMostSuitableOptionsPath;

  if optPath <> '' then
  begin
    opt := LoadOptions(optPath);
  end
  else
  begin
    opt := Default (TDroverOptions);
    opt.proxy := '';
  end;

  proxyValue.ParseFromString(opt.proxy);

  rbHttp.Checked := proxyValue.isHttp;
  rbSocks.Checked := proxyValue.isSocks5;
  rbDirect.Checked := not proxyValue.isSpecified;

  eHost.Text := proxyValue.host;
  if proxyValue.port > 0 then
    ePort.Text := IntToStr(proxyValue.port)
  else
    ePort.Text := '';

  cbAuth.Checked := proxyValue.isAuth;
  eLogin.Text := proxyValue.login;
  ePassword.Text := proxyValue.password;
  cbUdp.Checked := opt.proxyUdp;

  ProcessProxyTypeRadioButtonValue;
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  self.ActiveControl := btnInstall;
end;

procedure TfrmMain.miAboutClick(Sender: TObject);
begin
  ShellExecuteW(0, 'open', 'https://github.com/oviron/discord-drover', nil, nil, SW_SHOWNORMAL);
end;

procedure ShowMessageBox(const Text: string; flags: integer);
begin
{$IFDEF FPC}
  MessageBoxW(Application.MainFormHandle, PChar(Text), PChar(string(Application.Title)), flags);
{$ELSE}
  Application.MessageBox(PChar(Text), PChar(Application.Title), flags);
{$ENDIF}
end;

procedure ShowError(const Text: string);
begin
  ShowMessageBox(Text, MB_ICONERROR);
end;

procedure ShowInfo(const Text: string);
begin
  ShowMessageBox(Text, MB_ICONINFORMATION);
end;

procedure ShowErrorList(const Title, Text: string; errors: TStringList);
var
  dialog: TTaskDialog;
begin
  dialog := TTaskDialog.Create(nil);
  try
    dialog.Caption := Application.Title;
    dialog.Title := Title;
    dialog.Text := Text;
    dialog.ExpandedText := Trim(errors.Text);
    dialog.CommonButtons := [tcbClose];
    dialog.Flags := [tfExpandFooterArea, tfExpandedByDefault];
    dialog.MainIcon := tdiError;
    dialog.Execute;
  finally
    dialog.Free;
  end;
end;

procedure RemoveMarkOfTheWeb(const filePath: string);
begin
  // Avoid Windows security prompts when launching the unsigned shim from shortcuts
  DeleteFileW(PWideChar(filePath + ':Zone.Identifier'));
end;

function HasRootLauncher(const baseDir: string): boolean;
begin
  result := FileExists(baseDir + DISCORD_ORIG_FILENAME) or DirHasDiscordExecutable(baseDir);
end;

// Ignore empty folders left behind by uninstalled Discord channels
function IsInstallTarget(const baseDir: string): boolean;
begin
  result := HasRootLauncher(baseDir) or (Length(GetAppHostDirs(baseDir)) > 0);
end;

procedure DeleteDroverFiles(const folder: string; const filenames: TArray<string>; errors: TStringList);
var
  filename, s: string;
begin
  for filename in filenames do
  begin
    s := folder + filename;
    if FileExists(s) and (not DeleteFile(s)) then
      errors.Add(s);
  end;
end;

// v0.10 and v0.11 of this fork put a DLL into the phoenix-* folders themselves. Without drover.ini
// beside it the file is not ours.
procedure DeleteOldPhoenixFiles(const baseDir: string; errors: TStringList);
var
  dir: string;
begin
  for dir in GetPhoenixDirs(baseDir) do
    if FileExists(dir + OPTIONS_FILENAME) then
      DeleteDroverFiles(dir, [OLD_PHOENIX_DLL_FILENAME, DLL_FILENAME, PACKET_FILENAME, DLL_FILENAME_X64,
        DLL_FILENAME_X86, OPTIONS_FILENAME], errors);
end;

procedure TfrmMain.InstallFilesIntoDir(const dir: string; isWin64: boolean; const opt: TDroverOptions;
  errors: TStringList);
var
  dllPath, srcPath, dstPath, s: string;
begin
  s := dir + OPTIONS_FILENAME;
  if not SaveOptions(s, opt) then
    errors.Add(s);

  s := dir + DLL_FILENAME;
  dllPath := FindDllForBitness(currentProcessDir, isWin64);
  if (dllPath = '') or (not CopyFile(PChar(dllPath), PChar(s), false)) then
    errors.Add(s);

  srcPath := currentProcessDir + PACKET_FILENAME;
  dstPath := dir + PACKET_FILENAME;
  if not FileExists(srcPath) then
  begin
    if FileExists(dstPath) and (not DeleteFile(dstPath)) then
      errors.Add(dstPath);
  end
  else if not CopyFile(PChar(srcPath), PChar(dstPath), false) then
    errors.Add(dstPath);
end;

procedure TfrmMain.InstallRootInBaseDir(const baseDir: string; const opt: TDroverOptions; errors: TStringList);
var
  launcherSrcPath, appPath, origPath, backupPath, filename: string;
  errorCount: integer;
  ok, isWin64: boolean;
begin
  isWin64 := IsWin64DiscordRoot(baseDir);
  launcherSrcPath := FindLauncherForBitness(currentProcessDir, isWin64);
  // Pre-stage root files even without a root launcher so future updates adding one are intercepted
  errorCount := errors.Count;
  InstallFilesIntoDir(baseDir, isWin64, opt, errors);
  for filename in TArray<string>.Create(DLL_FILENAME_X64, DLL_FILENAME_X86) do
    if FileExists(currentProcessDir + filename) and
      (not CopyFile(PChar(currentProcessDir + filename), PChar(baseDir + filename), false)) then
      errors.Add(baseDir + filename);
  backupPath := baseDir + BACKUP_LAUNCHER_FILENAME;
  if (launcherSrcPath <> '') and CopyFile(PChar(launcherSrcPath), PChar(backupPath), false) then
    RemoveMarkOfTheWeb(backupPath)
  else
    errors.Add(backupPath);
  if (not HasRootLauncher(baseDir)) or (errors.Count > errorCount) then
    exit;

  appPath := baseDir + DetectRootDiscordExecutableName(baseDir);
  origPath := baseDir + DISCORD_ORIG_FILENAME;
  ok := false;
  if IsDroverShim(appPath) or (not FileExists(appPath)) then
  begin
    if not IsNativeDiscordLauncher(origPath) then
    begin
      errors.Add(Format(ORIG_LAUNCHER_INVALID_MESSAGE, [origPath]));
      exit;
    end;
    ok := CopyFile(PChar(backupPath), PChar(appPath), false);
  end
  else if IsNativeDiscordLauncher(appPath) and MoveFileExW(PWideChar(appPath), PWideChar(origPath),
    MOVEFILE_REPLACE_EXISTING) then
  begin
    ok := CopyFile(PChar(backupPath), PChar(appPath), false);
    if not ok then
      MoveFileExW(PWideChar(origPath), PWideChar(appPath), MOVEFILE_REPLACE_EXISTING);
  end;
  if not ok then
    errors.Add(appPath);
end;

procedure TfrmMain.btnInstallClick(Sender: TObject);
var
  baseDirs, errors: TStringList;
  baseDir, appDir: string;
  opt: TDroverOptions;
  foundRoots: integer;
begin
  if (FindDllForBitness(currentProcessDir, true) = '') and (FindDllForBitness(currentProcessDir, false) = '') then
  begin
    ShowError(Format('The files ''%s'' and ''%s'' are missing.', [DLL_FILENAME_X64, DLL_FILENAME_X86]));
    exit;
  end;

  if (FindLauncherForBitness(currentProcessDir, true) = '') and (FindLauncherForBitness(currentProcessDir, false) = '')
  then
  begin
    ShowError(Format('The files ''%s'' and ''%s'' are missing or corrupted.',
      [LAUNCHER_FILENAME_X64, LAUNCHER_FILENAME_X86]));
    exit;
  end;

  if not ValidateAndPrepareProxySettings(opt) then
    exit;

  if ShowDiscordRunningMessage then
    exit;

  baseDirs := TStringList.Create;
  errors := TStringList.Create;
  try
    FindDiscordBaseDirs(baseDirs);
    if ShowRunFromDiscordFolderMessage(baseDirs) then
      exit;

    foundRoots := 0;
    for baseDir in baseDirs do
    begin
      if not IsInstallTarget(baseDir) then
        continue;

      InstallRootInBaseDir(baseDir, opt, errors);
      DeleteOldPhoenixFiles(baseDir, errors);
      Inc(foundRoots);
      for appDir in GetAppHostDirs(baseDir) do
        InstallFilesIntoDir(appDir, IsWin64DiscordDir(appDir), opt, errors);
    end;

    if foundRoots = 0 then
    begin
      ShowError('The Discord folder was not found.');
      exit;
    end;

    SaveOptions(currentProcessDir + OPTIONS_FILENAME, opt);

    if errors.Count > 0 then
      ShowErrorList('Installation error', 'Some files could not be installed.', errors)
    else
      ShowInfo('Installation complete!');
  finally
    baseDirs.Free;
    errors.Free;
  end;
end;

procedure TfrmMain.btnUninstallClick(Sender: TObject);
var
  baseDirs, errors: TStringList;
  baseDir, appDir, appPath, origPath: string;
begin
  if ShowDiscordRunningMessage then
    exit;

  baseDirs := TStringList.Create;
  errors := TStringList.Create;
  try
    FindDiscordBaseDirs(baseDirs);
    if baseDirs.Count = 0 then
    begin
      ShowError('The Discord folder was not found.');
      exit;
    end;
    if ShowRunFromDiscordFolderMessage(baseDirs) then
      exit;

    for baseDir in baseDirs do
    begin
      appPath := baseDir + DetectRootDiscordExecutableName(baseDir);
      origPath := baseDir + DISCORD_ORIG_FILENAME;
      if IsNativeDiscordLauncher(appPath) then
      begin
        if FileExists(origPath) and (not DeleteFile(origPath)) then
          errors.Add(origPath);
      end
      else if FileExists(origPath) or IsDroverShim(appPath) then
      begin
        if not IsNativeDiscordLauncher(origPath) then
        begin
          errors.Add(Format(ORIG_LAUNCHER_INVALID_MESSAGE, [origPath]));
          continue;
        end;
        if not MoveFileExW(PWideChar(origPath), PWideChar(appPath), MOVEFILE_REPLACE_EXISTING) then
        begin
          errors.Add(appPath);
          continue;
        end;
      end;

      DeleteDroverFiles(baseDir, [BACKUP_LAUNCHER_FILENAME, OPTIONS_FILENAME, DLL_FILENAME, PACKET_FILENAME,
        DLL_FILENAME_X64, DLL_FILENAME_X86], errors);
      DeleteOldPhoenixFiles(baseDir, errors);
      for appDir in GetAppHostDirs(baseDir) do
        DeleteDroverFiles(appDir, [OPTIONS_FILENAME, DLL_FILENAME, PACKET_FILENAME, DLL_FILENAME_X64,
          DLL_FILENAME_X86], errors);
    end;

    if errors.Count > 0 then
      ShowErrorList('Uninstallation error', 'Some files could not be restored or deleted.', errors)
    else
      ShowInfo('Uninstallation complete. All files have been successfully removed.');
  finally
    baseDirs.Free;
    errors.Free;
  end;
end;

procedure TfrmMain.rbHttpClick(Sender: TObject);
begin
  ProcessProxyTypeRadioButtonValue;
end;

procedure TfrmMain.rbSocksClick(Sender: TObject);
begin
  ProcessProxyTypeRadioButtonValue;
end;

procedure TfrmMain.rbDirectClick(Sender: TObject);
begin
  ProcessProxyTypeRadioButtonValue;
end;

procedure TfrmMain.cbAuthClick(Sender: TObject);
begin
  ProcessAuthCheckBoxValue;
end;

function TfrmMain.FindMostSuitableOptionsPath: string;
var
  baseDirs: TStringList;
  baseDir, appDir: string;
begin
  result := '';
  baseDirs := TStringList.Create;
  try
    FindDiscordBaseDirs(baseDirs);
    for baseDir in baseDirs do
      if IsInstallTarget(baseDir) and FileExists(baseDir + OPTIONS_FILENAME) then
        exit(baseDir + OPTIONS_FILENAME);
    for baseDir in baseDirs do
    begin
      for appDir in GetAppHostDirs(baseDir) do
        if FileExists(appDir + OPTIONS_FILENAME) then
          result := appDir + OPTIONS_FILENAME;
      if result <> '' then
        exit;
    end;
  finally
    baseDirs.Free;
  end;

  result := currentProcessDir + OPTIONS_FILENAME;
  if not FileExists(result) then
    result := '';
end;

procedure TfrmMain.FindDiscordBaseDirs(list: TStringList);
var
  reg: TRegistry;
  match: TMatch;
  s, exePath, exeName, app: string;
const
  APPS: array [0 .. 2] of string = ('Discord', 'DiscordCanary', 'DiscordPTB');
begin
  list.Clear;
  list.Sorted := true;
  list.Duplicates := dupIgnore;
  list.CaseSensitive := false;

  reg := TRegistry.Create(KEY_QUERY_VALUE);
  try
    reg.RootKey := HKEY_CURRENT_USER;

    for app in APPS do
    begin
      if reg.OpenKeyReadOnly('Software\Microsoft\Windows\CurrentVersion\Uninstall\' + app) then
      begin
        if reg.ValueExists('InstallLocation') then
        begin
          s := reg.ReadString('InstallLocation');
          if s <> '' then
          begin
            s := IncludeTrailingPathDelimiter(s);
            if DirectoryExists(s) then
              list.Add(s);
          end;
        end;
        reg.CloseKey;
      end;
    end;

    if reg.OpenKeyReadOnly('Software\Classes\Discord\shell\open\command') then
    begin
      if reg.ValueExists('') then
      begin
        s := reg.ReadString('');
        if s <> '' then
        begin
          match := TRegEx.match(s, '\A"([^"]+\.exe)"', [roIgnoreCase]);
          if match.Success then
          begin
            exePath := match.Groups[1].Value;
            exeName := ExtractFileName(exePath);
            if IsDiscordExecutable(exeName) or IsOrigLauncherExecutable(exeName) then
            begin
              s := DiscordRootOf(ExtractFilePath(exePath));
              if DirectoryExists(s) then
                list.Add(s);
            end;
          end;
        end;
      end;
      reg.CloseKey;
    end;
  finally
    reg.Free;
  end;

  // The registry entries may be missing or point elsewhere after a manual move or a broken update
  s := GetEnvironmentVariable('LOCALAPPDATA');
  if s <> '' then
    for app in APPS do
    begin
      exePath := IncludeTrailingPathDelimiter(IncludeTrailingPathDelimiter(s) + app);
      if DirectoryExists(exePath) then
        list.Add(exePath);
    end;
end;

function TfrmMain.IsDiscordRunning: boolean;
var
  snapshot: THandle;
  processEntry: TProcessEntry32;
begin
  result := false;
  snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if snapshot = INVALID_HANDLE_VALUE then
    exit;

  try
    processEntry.dwSize := SizeOf(processEntry);
    if Process32First(snapshot, processEntry) then
    begin
      repeat
        if IsAnyDiscordProcessExecutable(ExtractFileName(processEntry.szExeFile)) then
        begin
          result := true;
          break;
        end;
      until not Process32Next(snapshot, processEntry);
    end;
  finally
    CloseHandle(snapshot);
  end;
end;

function TfrmMain.ShowDiscordRunningMessage: boolean;
begin
  if IsDiscordRunning then
  begin
    result := true;
    ShowError('Please exit Discord before proceeding.');
  end
  else
  begin
    result := false;
  end;
end;

function TfrmMain.ShowRunFromDiscordFolderMessage(baseDirs: TStringList): boolean;
begin
  result := baseDirs.IndexOf(DiscordRootOf(currentProcessDir)) >= 0;
  if result then
    ShowError('Please move the Discord Drover files out of the Discord folder and run drover.exe again.');
end;

procedure TfrmMain.ProcessProxyTypeRadioButtonValue;
var
  b: boolean;
begin
  b := not rbDirect.Checked;
  eHost.Enabled := b;
  lHost.Enabled := b;
  ePort.Enabled := b;
  lPort.Enabled := b;
  cbAuth.Enabled := b;
  cbUdp.Enabled := rbSocks.Checked;

  ProcessAuthCheckBoxValue;
end;

procedure TfrmMain.ProcessAuthCheckBoxValue;
var
  b: boolean;
begin
  b := cbAuth.Checked and cbAuth.Enabled;
  eLogin.Enabled := b;
  lLogin.Enabled := b;
  ePassword.Enabled := b;
  lPassword.Enabled := b;
end;

function TfrmMain.ValidateAndPrepareProxySettings(var opt: TDroverOptions): boolean;
const
  PROTO_SOCKS5 = 'socks5';
var
  s: string;
  isAuth, isUdp, isIPv6: boolean;
  proto, host, login, password: string;
  port: integer;
begin
  opt := Default (TDroverOptions);

  if rbDirect.Checked then
    exit(true);

  result := false;

  proto := '';
  if rbHttp.Checked then
    proto := 'http';
  if rbSocks.Checked then
    proto := PROTO_SOCKS5;

  host := Trim(eHost.Text);
  isIPv6 := host.StartsWith('[') and host.EndsWith(']');
  port := StrToIntDef(Trim(ePort.Text), 0);
  isAuth := cbAuth.Checked;
  login := Trim(eLogin.Text);
  password := Trim(ePassword.Text);
  isUdp := cbUdp.Enabled and cbUdp.Checked;

  if proto = '' then
  begin
    ShowError('Protocol is not specified.');
    exit;
  end;
  if (host = '') or (LastDelimiter('/@ '#9, host) > 0) or ((Pos(':', host) > 0) and not isIPv6) then
  begin
    ShowError('Invalid host specified.');
    exit;
  end;
  if isUdp and isIPv6 then
  begin
    ShowError('Voice and video can only go through a proxy with an IPv4 address or a host name.');
    exit;
  end;
  if (port < 1) or (port > 65535) then
  begin
    ShowError('Invalid port specified.');
    exit;
  end;

  if isAuth then
  begin
    if proto = PROTO_SOCKS5 then
    begin
      ShowError('Authentication for SOCKS5 is not supported in the current version. ' +
        'Please use an unprotected proxy or switch to HTTP if authentication is required.');
      exit;
    end;
    if (login = '') or (password = '') then
    begin
      ShowError('Fill in Login and Password or uncheck Authentication.');
      exit;
    end;
    if Pos(':', login) > 0 then
    begin
      ShowError('Login cannot contain '':'' character.');
      exit;
    end;
  end;

  s := proto + '://';
  if isAuth then
    s := s + login + ':' + password + '@';
  s := s + host + ':' + IntToStr(port);

  opt.proxy := s;
  opt.proxyUdp := isUdp;

  result := true;
end;

end.
