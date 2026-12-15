unit Main;

{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
{$ENDIF}

interface

uses
{$IFDEF FPC}
  Windows, Messages, SysUtils, Variants, Classes, Graphics,
  Controls, Forms, Dialogs, StdCtrls, ExtCtrls, Registry, RegExpr,
  Options, JwaTlHelp32, Menus, ShellApi, DiscordFolders;
{$ELSE}
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, System.Win.Registry, System.RegularExpressions,
  System.IOUtils, Options, TlHelp32, Vcl.Menus, ShellApi, DiscordFolders;
{$ENDIF}

type
  TVersion = array [0 .. 3] of integer;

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
    messageCaption: PChar;

    function FindMostSuitableOptionsPath: string;
    procedure FindDiscordBaseDirs(list: TStringList);
    procedure FindDiscordDirs(list: TStringList);
    function GetNewestDiscordDir(list: TStringList): string;
    function IsDiscordRunning: boolean;
    function ShowDiscordRunningMessage: boolean;
    procedure ProcessProxyTypeRadioButtonValue;
    procedure ProcessAuthCheckBoxValue;
    function ValidateAndPrepareProxySettings(var url: string): boolean;
    procedure ShowMsg(const text: string; flags: LongInt);
  public
    { Public declarations }
  end;

var
  frmMain: TfrmMain;

implementation

{$IFDEF FPC}
  {$R Main.lfm}
{$ELSE}
  {$R *.dfm}
{$ENDIF}

{$IFDEF FPC}
function GetTopDirectories(const baseDir, pattern: string): TArray<string>;
var
  sr: TSearchRec;
  count: integer;
begin
  Result := nil;
  count := 0;
  if FindFirst(IncludeTrailingPathDelimiter(baseDir) + pattern, faDirectory, sr) = 0 then
  begin
    try
      repeat
        if ((sr.Attr and faDirectory) <> 0) and (sr.Name <> '.') and (sr.Name <> '..') then
        begin
          SetLength(Result, count + 1);
          Result[count] := IncludeTrailingPathDelimiter(baseDir) + sr.Name;
          Inc(count);
        end;
      until FindNext(sr) <> 0;
    finally
      SysUtils.FindClose(sr);
    end;
  end;
end;
{$ENDIF}

procedure TfrmMain.FormCreate(Sender: TObject);
var
  optPath: string;
  opt: TDroverOptions;
  proxyValue: TProxyValue;
begin
  messageCaption := PChar(Application.Title);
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

  ProcessProxyTypeRadioButtonValue;
end;

procedure TfrmMain.FormShow(Sender: TObject);
begin
  self.ActiveControl := btnInstall;
end;

procedure TfrmMain.ShowMsg(const text: string; flags: LongInt);
begin
{$IFDEF FPC}
  MessageBoxW(Handle, PWideChar(UnicodeString(text)), PWideChar(UnicodeString(Application.Title)), flags);
{$ELSE}
  Application.MessageBox(PChar(text), messageCaption, flags);
{$ENDIF}
end;

procedure TfrmMain.miAboutClick(Sender: TObject);
begin
{$IFDEF FPC}
  ShellExecuteW(0, 'open', 'https://github.com/oviron/discord-drover', nil, nil, SW_SHOWNORMAL);
{$ELSE}
  ShellExecute(0, 'open', 'https://github.com/oviron/discord-drover', nil, nil, SW_SHOWNORMAL);
{$ENDIF}
end;

procedure TfrmMain.btnInstallClick(Sender: TObject);
var
  dirs, errors: TStringList;
  dir, dllPath, filename, srcPath, dstPath, s: string;
  TaskDialog: TTaskDialog;
  opt: TDroverOptions;
  extraFilenames: TArray<string>;
begin
  if (not FileExists(currentProcessDir + DLL_FILENAME_X64)) and (not FileExists(currentProcessDir + DLL_FILENAME_X86)) and
    (not FileExists(currentProcessDir + DLL_FILENAME)) then
  begin
    ShowMsg(Format('The files ''%s'' and ''%s'' are missing.', [DLL_FILENAME_X64, DLL_FILENAME_X86]), MB_ICONERROR);
    exit;
  end;

  if not ValidateAndPrepareProxySettings(opt.proxy) then
    exit;

  if ShowDiscordRunningMessage then
    exit;

  dirs := TStringList.Create;
  errors := TStringList.Create;
  try
    FindDiscordDirs(dirs);
    if dirs.Count = 0 then
    begin
      ShowMsg('The Discord folder was not found.', MB_ICONERROR);
      exit;
    end;

    s := currentProcessDir + OPTIONS_FILENAME;
    if not SaveOptions(s, opt) then
      errors.Add(s);

    extraFilenames := GetExtraFilenames(currentProcessDir, false);

    for dir in dirs do
    begin
      s := dir + OPTIONS_FILENAME;
      if not SaveOptions(s, opt) then
        errors.Add(s);

      s := dir + GetTargetDllFilename(IsPhoenixDir(dir));
      dllPath := DllSourceForDir(currentProcessDir, dir);
      if (dllPath = '') or (not SameText(dllPath, s) and
        not {$IFDEF FPC}CopyFileW(PWideChar(UnicodeString(dllPath)), PWideChar(UnicodeString(s)), false){$ELSE}CopyFile(PChar(dllPath), PChar(s), false){$ENDIF}) then
        errors.Add(s);

      for filename in extraFilenames do
      begin
        srcPath := currentProcessDir + filename;
        dstPath := dir + filename;
        if FileExists(srcPath) and not SameText(srcPath, dstPath) and
          not {$IFDEF FPC}CopyFileW(PWideChar(UnicodeString(srcPath)), PWideChar(UnicodeString(dstPath)), false){$ELSE}CopyFile(PChar(srcPath), PChar(dstPath), false){$ENDIF}
        then
          errors.Add(dstPath);
      end;
    end;

    if errors.Count > 0 then
    begin
      TaskDialog := TTaskDialog.Create(nil);
      try
        TaskDialog.Caption := messageCaption;
        TaskDialog.Title := 'Installation error';
        TaskDialog.Text := 'Some files could not be written.';
        TaskDialog.ExpandedText := Trim(errors.Text);
        TaskDialog.CommonButtons := [tcbClose];
        TaskDialog.Flags := [tfExpandFooterArea];
        TaskDialog.MainIcon := tdiError;
        TaskDialog.Execute;
      finally
        TaskDialog.Free;
      end;
    end
    else
    begin
      ShowMsg('Installation complete!', MB_ICONINFORMATION);
    end;
  finally
    dirs.Free;
    errors.Free;
  end;
end;

procedure TfrmMain.btnUninstallClick(Sender: TObject);
var
  dirs, errors: TStringList;
  dir, filename, s: string;
  TaskDialog: TTaskDialog;
begin
  if ShowDiscordRunningMessage then
    exit;

  dirs := TStringList.Create;
  errors := TStringList.Create;
  try
    FindDiscordDirs(dirs);
    for dir in dirs do
      for filename in [OPTIONS_FILENAME, DLL_FILENAME, PHOENIX_DLL_FILENAME] + GetExtraFilenames(dir, true) do
      begin
        s := dir + filename;
        if FileExists(s) and (not DeleteFile(s)) then
          errors.Add(s);
      end;

    if errors.Count > 0 then
    begin
      TaskDialog := TTaskDialog.Create(nil);
      try
        TaskDialog.Caption := messageCaption;
        TaskDialog.Title := 'Uninstallation error';
        TaskDialog.Text := 'Some files could not be deleted.';
        TaskDialog.ExpandedText := Trim(errors.Text);
        TaskDialog.CommonButtons := [tcbClose];
        TaskDialog.Flags := [tfExpandFooterArea];
        TaskDialog.MainIcon := tdiError;
        TaskDialog.Execute;
      finally
        TaskDialog.Free;
      end;
    end
    else
    begin
      ShowMsg('Uninstallation complete. All files have been successfully removed.', MB_ICONINFORMATION);
    end;
  finally
    dirs.Free;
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
  dirs, dirsWithOptions: TStringList;
  s, dir: string;
begin
  dirs := TStringList.Create;
  try
    FindDiscordDirs(dirs);
    dirsWithOptions := TStringList.Create;
    try
      for s in dirs do
      begin
        if FileExists(s + OPTIONS_FILENAME) then
          dirsWithOptions.Add(s);
      end;
      dir := GetNewestDiscordDir(dirsWithOptions);
    finally
      dirsWithOptions.Free;
    end;
  finally
    dirs.Free;
  end;

  if dir <> '' then
  begin
    s := dir + OPTIONS_FILENAME;
    if FileExists(s) then
      exit(s);
  end;

  s := currentProcessDir + OPTIONS_FILENAME;
  if FileExists(s) then
    exit(s);

  result := '';
end;

procedure TfrmMain.FindDiscordBaseDirs(list: TStringList);
var
  reg: TRegistry;
{$IFDEF FPC}
  re: TRegExpr;
{$ELSE}
  match: TMatch;
{$ENDIF}
  s, app, localAppData: string;
const
  APPS: array [0 .. 3] of string = ('Discord', 'DiscordCanary', 'DiscordPTB', 'DiscordPhoenix');
  LOCAL_APP_FOLDERS: array [0 .. 2] of string = ('Discord', 'DiscordCanary', 'DiscordPTB');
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
{$IFDEF FPC}
          re := TRegExpr.Create;
          try
            re.ModifierI := True;
            re.Expression := '^"(.+\\)(?:app|phoenix)-';
            if not re.Exec(s) then
            begin
              re.Expression := '^"(.+\\)(?:Discord|DiscordCanary|DiscordPTB)\.exe';
              if re.Exec(s) then
              begin
                s := re.Match[1];
                if DirectoryExists(s) then
                  list.Add(s);
              end;
            end
            else
            begin
              s := re.Match[1];
              if DirectoryExists(s) then
                list.Add(s);
            end;
          finally
            re.Free;
          end;
{$ELSE}
          match := TRegEx.match(s, '\A"(.+\\)(?:app|phoenix)-', [roIgnoreCase]);
          if not match.Success then
            match := TRegEx.match(s, '\A"(.+\\)(?:Discord|DiscordCanary|DiscordPTB)\.exe', [roIgnoreCase]);
          if match.Success then
          begin
            s := match.Groups[1].Value;
            if DirectoryExists(s) then
              list.Add(s);
          end;
{$ENDIF}
        end;
      end;
      reg.CloseKey;
    end;
  finally
    reg.Free;
  end;

  localAppData := GetEnvironmentVariable('LOCALAPPDATA');
  if localAppData <> '' then
  begin
    localAppData := IncludeTrailingPathDelimiter(localAppData);
    for app in LOCAL_APP_FOLDERS do
    begin
      s := IncludeTrailingPathDelimiter(localAppData + app);
      if DirectoryExists(s) then
        list.Add(s);
    end;
  end;
end;

procedure TfrmMain.FindDiscordDirs(list: TStringList);
var
  baseDirs: TStringList;
  subfolders: TArray<string>;
  s, subfolder, baseDir, prefix: string;
begin
  baseDirs := TStringList.Create;
  try
    FindDiscordBaseDirs(baseDirs);
    for baseDir in baseDirs do
    begin
      if DirectoryExists(baseDir) then
      begin
        for prefix in DISCORD_DIR_PREFIXES do
        begin
{$IFDEF FPC}
          subfolders := GetTopDirectories(baseDir, prefix + '*');
{$ELSE}
          subfolders := TDirectory.GetDirectories(baseDir, prefix + '*', TSearchOption.soTopDirectoryOnly);
{$ENDIF}
          for subfolder in subfolders do
          begin
            s := IncludeTrailingPathDelimiter(subfolder);
            if DirHasDiscordExecutable(s) then
            begin
              list.Add(s);
            end;
          end;
        end;
      end;
    end;
  finally
    baseDirs.Free;
  end;
end;

function TfrmMain.GetNewestDiscordDir(list: TStringList): string;
var
  i, partsLen: integer;
  dir, verStr: string;
{$IFDEF FPC}
  re: TRegExpr;
  slParts: TStringList;
{$ELSE}
  match: TMatch;
{$ENDIF}
  maxVer, curVer: TVersion;
  parts: TArray<string>;
begin
  if list.Count = 0 then
    exit('');

  result := list[0];
  maxVer := Default (TVersion);

  for dir in list do
  begin
{$IFDEF FPC}
    re := TRegExpr.Create;
    try
      re.ModifierI := True;
      re.Expression := '(?:app|phoenix)-([0-9.]+)';
      if not re.Exec(dir) then
        continue;
      verStr := re.Match[1];
    finally
      re.Free;
    end;
{$ELSE}
    match := TRegEx.match(dir, '(?:app|phoenix)-([\d.]+)', [roIgnoreCase]);
    if not match.Success then
      continue;
    verStr := match.Groups[1].Value;
{$ENDIF}
{$IFDEF FPC}
    slParts := TStringList.Create;
    try
      slParts.Delimiter := '.';
      slParts.StrictDelimiter := True;
      slParts.DelimitedText := verStr;
      SetLength(parts, slParts.Count);
      for i := 0 to slParts.Count - 1 do
        parts[i] := slParts[i];
    finally
      slParts.Free;
    end;
{$ELSE}
    parts := verStr.Split(['.']);
{$ENDIF}
    partsLen := Length(parts);
    for i := 0 to High(curVer) do
    begin
      if i < partsLen then
        curVer[i] := StrToIntDef(parts[i], 0)
      else
        curVer[i] := 0;
    end;

    for i := 0 to High(curVer) do
    begin
      if curVer[i] <> maxVer[i] then
      begin
        if curVer[i] > maxVer[i] then
        begin
          maxVer := curVer;
          result := dir;
        end;
        break;
      end;
    end;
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
        if IsDiscordExecutable(ExtractFileName(processEntry.szExeFile)) then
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
    ShowMsg('Please exit Discord before proceeding.', MB_ICONERROR);
  end
  else
  begin
    result := false;
  end;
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

function TfrmMain.ValidateAndPrepareProxySettings(var url: string): boolean;
const
  PROTO_SOCKS5 = 'socks5';
var
  s: string;
  isAuth: boolean;
  proto, host, login, password: string;
  port: integer;
begin
  url := '';

  if rbDirect.Checked then
    exit(true);

  result := false;

  proto := '';
  if rbHttp.Checked then
    proto := 'http';
  if rbSocks.Checked then
    proto := PROTO_SOCKS5;

  host := Trim(eHost.Text);
  port := StrToIntDef(Trim(ePort.Text), 0);
  isAuth := cbAuth.Checked;
  login := Trim(eLogin.Text);
  password := Trim(ePassword.Text);

  if proto = '' then
  begin
    ShowMsg('Protocol is not specified.', MB_ICONERROR);
    exit;
  end;
  if host = '' then
  begin
    ShowMsg('Invalid host specified.', MB_ICONERROR);
    exit;
  end;
  if (port < 1) or (port > 65535) then
  begin
    ShowMsg('Invalid port specified.', MB_ICONERROR);
    exit;
  end;

  if isAuth then
  begin
    if proto = PROTO_SOCKS5 then
    begin
      ShowMsg
        ('Authentication for SOCKS5 is not supported in the current version. Please use an unprotected proxy or switch to HTTP if authentication is required.',
        MB_ICONERROR);
      exit;
    end;
    if (login = '') or (password = '') then
    begin
      ShowMsg('Fill in Login and Password or uncheck Authentication.', MB_ICONERROR);
      exit;
    end;
  end;

  s := proto + '://';
  if isAuth then
    s := s + login + ':' + password + '@';
  s := s + host + ':' + IntToStr(port);

  url := s;

  result := true;
end;

end.
