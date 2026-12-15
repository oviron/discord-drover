library drover;

{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
  {$ASMMODE INTEL}
{$ENDIF}

uses
{$IFDEF FPC}
  SysUtils,
  Windows,
  DDetours,
  WinSock2,
  IniFiles,
  RegExpr,
  base64,
  SocketManager,
  Options,
  Classes,
  DiscordFolders;
{$ELSE}
  System.SysUtils,
  Winapi.Windows,
  DDetours,
  PsAPI,
  TlHelp32,
  WinSock,
  WinSock2,
  System.IniFiles,
  System.RegularExpressions,
  System.NetEncoding,
  SocketManager,
  Options,
  System.IOUtils,
  Classes,
  DiscordFolders;
{$ENDIF}

const
  FROM_PROTOCOL_INFO = -1;
  INTERNET_SETTINGS_KEY = '\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
  REGISTRY_USER_PREFIX = '\REGISTRY\USER\';
  KEY_NAME_INFORMATION_CLASS = 3;
  RRF_RT_REG_SZ = $00000002;
  RRF_RT_REG_DWORD = $00000010;
  ERROR_UNSUPPORTED_TYPE = 1630;

type
  TWinHttpCurrentUserIEProxyConfig = record
    fAutoDetect: BOOL;
    lpszAutoConfigUrl: LPWSTR;
    lpszProxy: LPWSTR;
    lpszProxyBypass: LPWSTR;
  end;
  PWinHttpCurrentUserIEProxyConfig = ^TWinHttpCurrentUserIEProxyConfig;

var
  RealGetFileVersionInfoA: pointer;
  RealGetFileVersionInfoByHandle: pointer;
  RealGetFileVersionInfoExA: pointer;
  RealGetFileVersionInfoExW: pointer;
  RealGetFileVersionInfoSizeA: pointer;
  RealGetFileVersionInfoSizeExA: pointer;
  RealGetFileVersionInfoSizeExW: pointer;
  RealGetFileVersionInfoSizeW: pointer;
  RealGetFileVersionInfoW: pointer;
  RealVerFindFileA: pointer;
  RealVerFindFileW: pointer;
  RealVerInstallFileA: pointer;
  RealVerInstallFileW: pointer;
  RealVerLanguageNameA: pointer;
  RealVerLanguageNameW: pointer;
  RealVerQueryValueA: pointer;
  RealVerQueryValueW: pointer;

  RealCoreUICallComputeMaximumMessageSize, RealCoreUICallCreateConversationHost,
  RealCoreUICallCreateEndpointHost, RealCoreUICallCreateEndpointHostWithSendPriority,
  RealCoreUICallGetAddressOfParameterInBuffer, RealCoreUICallReceive, RealCoreUICallSend,
  RealCoreUICallSendVaList, RealCoreUIConfigureTestHost, RealCoreUIConfigureUserIntegration,
  RealCoreUICreate, RealCoreUICreateAnonymousStream, RealCoreUICreateEx,
  RealCoreUIInitializeTestService, RealCoreUIOpenExisting, RealCoreUIRouteToTestRegistrar,
  RealCoreUIUninitializeTestService, RealCreateDispatcherQueueController,
  RealCreateDispatcherQueueForCurrentThread, RealDllCanUnloadNow, RealDllGetActivationFactory,
  RealDllGetClassObject, RealGetDispatcherQueueForCurrentThread, RealMsgBlobCreateShared,
  RealMsgBlobCreateStack, RealMsgBufferShare, RealMsgRelease, RealMsgStringCreateShared,
  RealMsgStringCreateStack, RealServiceMain, RealSvchostPushServiceGlobals: pointer;

  RealGetEnvironmentVariableW: function(lpName: LPCWSTR; lpBuffer: LPWSTR; nSize: DWORD): DWORD; stdcall;
  RealRegQueryValueExW: function(hKey: HKEY; lpValueName: LPCWSTR; lpReserved: pointer; lpType: PDWORD;
    lpData: PByte; lpcbData: PDWORD): LongInt; stdcall;
  RealRegGetValueW: function(hKey: HKEY; lpSubKey, lpValue: LPCWSTR; dwFlags: DWORD; pdwType: PDWORD;
    pvData: pointer; pcbData: PDWORD): LongInt; stdcall;
  RealCreateProcessW: function(lpApplicationName: LPCWSTR; lpCommandLine: LPWSTR;
    lpProcessAttributes, lpThreadAttributes: PSecurityAttributes; bInheritHandles: bool; dwCreationFlags: DWORD;
    lpEnvironment: pointer; lpCurrentDirectory: LPCWSTR; const lpStartupInfo: TStartupInfoW;
    var lpProcessInformation: TProcessInformation): bool; stdcall;
  RealExitProcess: procedure(uExitCode: UINT); stdcall;
  RealGetCommandLineW: function: LPWSTR; stdcall;

  RealSocket: function(af, type_, protocol: integer): TSocket; stdcall;
  RealWSASocket: function(af, type_, protocol: integer; lpProtocolInfo: LPWSAPROTOCOL_INFO; g: GROUP; dwFlags: DWORD)
    : TSocket; stdcall;
  RealWSASend: function(s: TSocket; lpBuffers: LPWSABUF; dwBufferCount: DWORD; lpNumberOfBytesSent: PDWORD;
    dwFlags: DWORD; lpOverlapped: LPWSAOVERLAPPED; lpCompletionRoutine: LPWSAOVERLAPPED_COMPLETION_ROUTINE)
    : integer; stdcall;
  RealWSASendTo: function(s: TSocket; lpBuffers: LPWSABUF; dwBufferCount: DWORD; lpNumberOfBytesSent: LPDWORD;
    dwFlags: DWORD; const lpTo: TSockAddr; iTolen: integer; lpOverlapped: LPWSAOVERLAPPED;
    lpCompletionRoutine: LPWSAOVERLAPPED_COMPLETION_ROUTINE): integer; stdcall;
  RealSendTo: function(s: TSocket; const buf; len, flags: integer; to_: PSockAddr; tolen: integer)
    : integer; stdcall;
  RealSend: function(s: TSocket; const buf; len, flags: integer): integer; stdcall;
  RealRecv: function(s: TSocket; var buf; len, flags: integer): integer; stdcall;
  RealWinHttpGetIEProxyConfigForCurrentUser: function(pProxyConfig: PWinHttpCurrentUserIEProxyConfig): DWORD; stdcall;

  currentModulePath: string;
  currentProcessDir: string;
  isPhoenixProcess: boolean;
  sockManager: TSocketManager;
  droverOptions: TDroverOptions;
  proxyValue: TProxyValue;
  commandLineCache: string;

function NtQueryKey(KeyHandle: THandle; KeyInformationClass: integer; KeyInformation: pointer; Length: ULONG;
  var ResultLength: ULONG): LongInt; stdcall; external 'ntdll.dll';
function DroverRegGetValueW(hKey: HKEY; lpSubKey, lpValue: LPCWSTR; dwFlags: DWORD; pdwType: PDWORD;
  pvData: pointer; pcbData: PDWORD): LongInt; stdcall; external 'advapi32.dll' name 'RegGetValueW';

{$IFDEF FPC}
function ReadAllBytesFromFile(const path: string): TBytes;
var
  fs: TFileStream;
  sz: Int64;
begin
  Result := nil;
  fs := TFileStream.Create(path, fmOpenRead or fmShareDenyNone);
  try
    sz := fs.Size;
    if sz > 0 then
    begin
      SetLength(Result, sz);
      fs.ReadBuffer(Result[0], sz);
    end;
  finally
    fs.Free;
  end;
end;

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

procedure MyGetFileVersionInfoA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoA]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoA]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoA]{$ENDIF}
end;

procedure MyGetFileVersionInfoByHandle; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoByHandle]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoByHandle]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoByHandle]{$ENDIF}
end;

procedure MyGetFileVersionInfoExA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoExA]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoExA]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoExA]{$ENDIF}
end;

procedure MyGetFileVersionInfoExW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoExW]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoExW]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoExW]{$ENDIF}
end;

procedure MyGetFileVersionInfoSizeA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoSizeA]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoSizeA]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoSizeA]{$ENDIF}
end;

procedure MyGetFileVersionInfoSizeExA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoSizeExA]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoSizeExA]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoSizeExA]{$ENDIF}
end;

procedure MyGetFileVersionInfoSizeExW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoSizeExW]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoSizeExW]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoSizeExW]{$ENDIF}
end;

procedure MyGetFileVersionInfoSizeW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoSizeW]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoSizeW]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoSizeW]{$ENDIF}
end;

procedure MyGetFileVersionInfoW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetFileVersionInfoW]{$ELSE}JMP DWORD PTR [RealGetFileVersionInfoW]{$ENDIF}{$ELSE}JMP [RealGetFileVersionInfoW]{$ENDIF}
end;

procedure MyVerFindFileA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerFindFileA]{$ELSE}JMP DWORD PTR [RealVerFindFileA]{$ENDIF}{$ELSE}JMP [RealVerFindFileA]{$ENDIF}
end;

procedure MyVerFindFileW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerFindFileW]{$ELSE}JMP DWORD PTR [RealVerFindFileW]{$ENDIF}{$ELSE}JMP [RealVerFindFileW]{$ENDIF}
end;

procedure MyVerInstallFileA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerInstallFileA]{$ELSE}JMP DWORD PTR [RealVerInstallFileA]{$ENDIF}{$ELSE}JMP [RealVerInstallFileA]{$ENDIF}
end;

procedure MyVerInstallFileW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerInstallFileW]{$ELSE}JMP DWORD PTR [RealVerInstallFileW]{$ENDIF}{$ELSE}JMP [RealVerInstallFileW]{$ENDIF}
end;

procedure MyVerLanguageNameA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerLanguageNameA]{$ELSE}JMP DWORD PTR [RealVerLanguageNameA]{$ENDIF}{$ELSE}JMP [RealVerLanguageNameA]{$ENDIF}
end;

procedure MyVerLanguageNameW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerLanguageNameW]{$ELSE}JMP DWORD PTR [RealVerLanguageNameW]{$ENDIF}{$ELSE}JMP [RealVerLanguageNameW]{$ENDIF}
end;

procedure MyVerQueryValueA; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerQueryValueA]{$ELSE}JMP DWORD PTR [RealVerQueryValueA]{$ENDIF}{$ELSE}JMP [RealVerQueryValueA]{$ENDIF}
end;

procedure MyVerQueryValueW; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealVerQueryValueW]{$ELSE}JMP DWORD PTR [RealVerQueryValueW]{$ENDIF}{$ELSE}JMP [RealVerQueryValueW]{$ENDIF}
end;

procedure MyCoreUICallComputeMaximumMessageSize; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallComputeMaximumMessageSize]{$ELSE}JMP DWORD PTR [RealCoreUICallComputeMaximumMessageSize]{$ENDIF}{$ELSE}JMP [RealCoreUICallComputeMaximumMessageSize]{$ENDIF}
end;

procedure MyCoreUICallCreateConversationHost; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallCreateConversationHost]{$ELSE}JMP DWORD PTR [RealCoreUICallCreateConversationHost]{$ENDIF}{$ELSE}JMP [RealCoreUICallCreateConversationHost]{$ENDIF}
end;

procedure MyCoreUICallCreateEndpointHost; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallCreateEndpointHost]{$ELSE}JMP DWORD PTR [RealCoreUICallCreateEndpointHost]{$ENDIF}{$ELSE}JMP [RealCoreUICallCreateEndpointHost]{$ENDIF}
end;

procedure MyCoreUICallCreateEndpointHostWithSendPriority; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallCreateEndpointHostWithSendPriority]{$ELSE}JMP DWORD PTR [RealCoreUICallCreateEndpointHostWithSendPriority]{$ENDIF}{$ELSE}JMP [RealCoreUICallCreateEndpointHostWithSendPriority]{$ENDIF}
end;

procedure MyCoreUICallGetAddressOfParameterInBuffer; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallGetAddressOfParameterInBuffer]{$ELSE}JMP DWORD PTR [RealCoreUICallGetAddressOfParameterInBuffer]{$ENDIF}{$ELSE}JMP [RealCoreUICallGetAddressOfParameterInBuffer]{$ENDIF}
end;

procedure MyCoreUICallReceive; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallReceive]{$ELSE}JMP DWORD PTR [RealCoreUICallReceive]{$ENDIF}{$ELSE}JMP [RealCoreUICallReceive]{$ENDIF}
end;

procedure MyCoreUICallSend; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallSend]{$ELSE}JMP DWORD PTR [RealCoreUICallSend]{$ENDIF}{$ELSE}JMP [RealCoreUICallSend]{$ENDIF}
end;

procedure MyCoreUICallSendVaList; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICallSendVaList]{$ELSE}JMP DWORD PTR [RealCoreUICallSendVaList]{$ENDIF}{$ELSE}JMP [RealCoreUICallSendVaList]{$ENDIF}
end;

procedure MyCoreUIConfigureTestHost; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIConfigureTestHost]{$ELSE}JMP DWORD PTR [RealCoreUIConfigureTestHost]{$ENDIF}{$ELSE}JMP [RealCoreUIConfigureTestHost]{$ENDIF}
end;

procedure MyCoreUIConfigureUserIntegration; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIConfigureUserIntegration]{$ELSE}JMP DWORD PTR [RealCoreUIConfigureUserIntegration]{$ENDIF}{$ELSE}JMP [RealCoreUIConfigureUserIntegration]{$ENDIF}
end;

procedure MyCoreUICreate; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICreate]{$ELSE}JMP DWORD PTR [RealCoreUICreate]{$ENDIF}{$ELSE}JMP [RealCoreUICreate]{$ENDIF}
end;

procedure MyCoreUICreateAnonymousStream; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICreateAnonymousStream]{$ELSE}JMP DWORD PTR [RealCoreUICreateAnonymousStream]{$ENDIF}{$ELSE}JMP [RealCoreUICreateAnonymousStream]{$ENDIF}
end;

procedure MyCoreUICreateEx; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUICreateEx]{$ELSE}JMP DWORD PTR [RealCoreUICreateEx]{$ENDIF}{$ELSE}JMP [RealCoreUICreateEx]{$ENDIF}
end;

procedure MyCoreUIInitializeTestService; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIInitializeTestService]{$ELSE}JMP DWORD PTR [RealCoreUIInitializeTestService]{$ENDIF}{$ELSE}JMP [RealCoreUIInitializeTestService]{$ENDIF}
end;

procedure MyCoreUIOpenExisting; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIOpenExisting]{$ELSE}JMP DWORD PTR [RealCoreUIOpenExisting]{$ENDIF}{$ELSE}JMP [RealCoreUIOpenExisting]{$ENDIF}
end;

procedure MyCoreUIRouteToTestRegistrar; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIRouteToTestRegistrar]{$ELSE}JMP DWORD PTR [RealCoreUIRouteToTestRegistrar]{$ENDIF}{$ELSE}JMP [RealCoreUIRouteToTestRegistrar]{$ENDIF}
end;

procedure MyCoreUIUninitializeTestService; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCoreUIUninitializeTestService]{$ELSE}JMP DWORD PTR [RealCoreUIUninitializeTestService]{$ENDIF}{$ELSE}JMP [RealCoreUIUninitializeTestService]{$ENDIF}
end;

procedure MyCreateDispatcherQueueController; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCreateDispatcherQueueController]{$ELSE}JMP DWORD PTR [RealCreateDispatcherQueueController]{$ENDIF}{$ELSE}JMP [RealCreateDispatcherQueueController]{$ENDIF}
end;

procedure MyCreateDispatcherQueueForCurrentThread; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealCreateDispatcherQueueForCurrentThread]{$ELSE}JMP DWORD PTR [RealCreateDispatcherQueueForCurrentThread]{$ENDIF}{$ELSE}JMP [RealCreateDispatcherQueueForCurrentThread]{$ENDIF}
end;

procedure MyDllCanUnloadNow; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealDllCanUnloadNow]{$ELSE}JMP DWORD PTR [RealDllCanUnloadNow]{$ENDIF}{$ELSE}JMP [RealDllCanUnloadNow]{$ENDIF}
end;

procedure MyDllGetActivationFactory; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealDllGetActivationFactory]{$ELSE}JMP DWORD PTR [RealDllGetActivationFactory]{$ENDIF}{$ELSE}JMP [RealDllGetActivationFactory]{$ENDIF}
end;

procedure MyDllGetClassObject; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealDllGetClassObject]{$ELSE}JMP DWORD PTR [RealDllGetClassObject]{$ENDIF}{$ELSE}JMP [RealDllGetClassObject]{$ENDIF}
end;

procedure MyGetDispatcherQueueForCurrentThread; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealGetDispatcherQueueForCurrentThread]{$ELSE}JMP DWORD PTR [RealGetDispatcherQueueForCurrentThread]{$ENDIF}{$ELSE}JMP [RealGetDispatcherQueueForCurrentThread]{$ENDIF}
end;

procedure MyMsgBlobCreateShared; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgBlobCreateShared]{$ELSE}JMP DWORD PTR [RealMsgBlobCreateShared]{$ENDIF}{$ELSE}JMP [RealMsgBlobCreateShared]{$ENDIF}
end;

procedure MyMsgBlobCreateStack; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgBlobCreateStack]{$ELSE}JMP DWORD PTR [RealMsgBlobCreateStack]{$ENDIF}{$ELSE}JMP [RealMsgBlobCreateStack]{$ENDIF}
end;

procedure MyMsgBufferShare; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgBufferShare]{$ELSE}JMP DWORD PTR [RealMsgBufferShare]{$ENDIF}{$ELSE}JMP [RealMsgBufferShare]{$ENDIF}
end;

procedure MyMsgRelease; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgRelease]{$ELSE}JMP DWORD PTR [RealMsgRelease]{$ENDIF}{$ELSE}JMP [RealMsgRelease]{$ENDIF}
end;

procedure MyMsgStringCreateShared; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgStringCreateShared]{$ELSE}JMP DWORD PTR [RealMsgStringCreateShared]{$ENDIF}{$ELSE}JMP [RealMsgStringCreateShared]{$ENDIF}
end;

procedure MyMsgStringCreateStack; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealMsgStringCreateStack]{$ELSE}JMP DWORD PTR [RealMsgStringCreateStack]{$ENDIF}{$ELSE}JMP [RealMsgStringCreateStack]{$ENDIF}
end;

procedure MyServiceMain; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealServiceMain]{$ELSE}JMP DWORD PTR [RealServiceMain]{$ENDIF}{$ELSE}JMP [RealServiceMain]{$ENDIF}
end;

procedure MySvchostPushServiceGlobals; {$IFDEF FPC}assembler; nostackframe;{$ENDIF}
asm
  {$IFDEF FPC}{$IFDEF CPUX64}JMP QWORD PTR [RIP + RealSvchostPushServiceGlobals]{$ELSE}JMP DWORD PTR [RealSvchostPushServiceGlobals]{$ENDIF}{$ELSE}JMP [RealSvchostPushServiceGlobals]{$ENDIF}
end;

function MyGetEnvironmentVariableW(lpName: LPCWSTR; lpBuffer: LPWSTR; nSize: DWORD): DWORD; stdcall;
var
  s: string;
  newValue: string;
  requiredSize: DWORD;
  matched: boolean;
begin
  if proxyValue.isSpecified and (lpName <> nil) then
  begin
    s := lpName;
    if isPhoenixProcess then
    begin
      matched := SameText(s, 'http_proxy') or SameText(s, 'https_proxy') or SameText(s, 'all_proxy');
      newValue := proxyValue.FormatToProxyUrl;
    end
    else
    begin
      matched := SameText(s, 'http_proxy') or SameText(s, 'https_proxy');
      newValue := proxyValue.FormatToHttpEnv;
    end;

    if matched then
    begin
      requiredSize := DWORD(Length(newValue)) + 1;
      if (lpBuffer = nil) or (nSize < requiredSize) then
        exit(requiredSize);
      StringToWideChar(newValue, lpBuffer, nSize);
      result := Length(newValue);
      exit;
    end;
  end;

  result := RealGetEnvironmentVariableW(lpName, lpBuffer, nSize);
end;

function MyWinHttpGetIEProxyConfigForCurrentUser(pProxyConfig: PWinHttpCurrentUserIEProxyConfig): DWORD; stdcall;
var
  proxyStr: UnicodeString;
  proxyBuf: PWideChar;
  byteLen: SIZE_T;
begin
  if isPhoenixProcess and proxyValue.isSpecified and (pProxyConfig <> nil) then
  begin
    proxyStr := proxyValue.FormatToProxyUrl;
    byteLen := SIZE_T((Length(proxyStr) + 1) * SizeOf(WideChar));
    proxyBuf := PWideChar(GlobalAlloc(GPTR, byteLen));
    if proxyBuf <> nil then
    begin
      FillChar(pProxyConfig^, SizeOf(TWinHttpCurrentUserIEProxyConfig), 0);
      pProxyConfig^.fAutoDetect := False;
      Move(PWideChar(proxyStr)^, proxyBuf^, byteLen);
      pProxyConfig^.lpszProxy := proxyBuf;
      exit(1);
    end;
  end;

  if Assigned(RealWinHttpGetIEProxyConfigForCurrentUser) then
    result := RealWinHttpGetIEProxyConfigForCurrentUser(pProxyConfig)
  else
    result := 0;
end;

// Discord 1.0.9273+ (updater_client 101316) no longer reads http(s)_proxy from the environment:
// updater.node takes its proxy only from HKCU\...\Internet Settings (ProxyEnable/ProxyServer) and
// accepts only HTTP proxies there. Report the Drover proxy there; for a SOCKS5 proxy the resulting
// "CONNECT host:port" request is converted by ConvertHttpToSocks5.

function IsProxyValueName(lpValueName: LPCWSTR): boolean;
begin
  result := (lpValueName <> nil) and (SameText(lpValueName, 'ProxyEnable') or SameText(lpValueName, 'ProxyServer'));
end;

function GetRegistryKeyPath(hKey: HKEY): string;
var
  buf: array [0 .. 1023] of byte;
  len, nameLen: ULONG;
begin
  result := '';
  if hKey = HKEY_CURRENT_USER then
    exit(REGISTRY_USER_PREFIX + 'CurrentUser');
  if NtQueryKey(THandle(hKey), KEY_NAME_INFORMATION_CLASS, @buf, SizeOf(buf), len) <> 0 then
    exit;
  nameLen := PULONG(@buf)^;
  if nameLen > SizeOf(buf) - SizeOf(ULONG) then
    exit;
  SetString(result, PWideChar(@buf[SizeOf(ULONG)]), nameLen div SizeOf(WideChar));
end;

function IsInternetSettingsKey(hKey: HKEY; lpSubKey: LPCWSTR): boolean;
var
  path: string;
begin
  path := GetRegistryKeyPath(hKey);
  if (lpSubKey <> nil) and (lpSubKey^ <> #0) then
    path := path + '\' + string(lpSubKey);
  path := ExcludeTrailingPathDelimiter(path);
  result := (Length(path) > Length(REGISTRY_USER_PREFIX) + Length(INTERNET_SETTINGS_KEY)) and
    SameText(Copy(path, 1, Length(REGISTRY_USER_PREFIX)), REGISTRY_USER_PREFIX) and
    SameText(Copy(path, Length(path) - Length(INTERNET_SETTINGS_KEY) + 1, MaxInt), INTERNET_SETTINGS_KEY);
end;

procedure GetFakeInternetSettingsValue(lpValueName: LPCWSTR; allowedTypes: DWORD; lpType: PDWORD; lpData: pointer;
  lpcbData: PDWORD; out status: LongInt);
var
  server: UnicodeString;
  valueType, requiredSize, enableValue: DWORD;
  src: pointer;
begin
  server := UnicodeString(proxyValue.host + ':' + IntToStr(proxyValue.port));
  enableValue := 1;

  if SameText(lpValueName, 'ProxyEnable') then
  begin
    valueType := REG_DWORD;
    src := @enableValue;
    requiredSize := SizeOf(DWORD);
  end
  else
  begin
    valueType := REG_SZ;
    src := PWideChar(server);
    requiredSize := DWORD(Length(server) + 1) * SizeOf(WideChar);
  end;

  if (allowedTypes <> 0) and (((valueType = REG_DWORD) and (allowedTypes and RRF_RT_REG_DWORD = 0)) or
    ((valueType = REG_SZ) and (allowedTypes and RRF_RT_REG_SZ = 0))) then
  begin
    status := ERROR_UNSUPPORTED_TYPE;
    exit;
  end;

  if lpType <> nil then
    lpType^ := valueType;

  if lpData = nil then
  begin
    if lpcbData <> nil then
      lpcbData^ := requiredSize;
    status := ERROR_SUCCESS;
  end
  else if (lpcbData = nil) or (lpcbData^ < requiredSize) then
  begin
    if lpcbData <> nil then
      lpcbData^ := requiredSize;
    status := ERROR_MORE_DATA;
  end
  else
  begin
    Move(src^, lpData^, requiredSize);
    lpcbData^ := requiredSize;
    status := ERROR_SUCCESS;
  end;
end;

function MyRegQueryValueExW(hKey: HKEY; lpValueName: LPCWSTR; lpReserved: pointer; lpType: PDWORD; lpData: PByte;
  lpcbData: PDWORD): LongInt; stdcall;
begin
  if IsProxyValueName(lpValueName) and IsInternetSettingsKey(hKey, nil) then
    GetFakeInternetSettingsValue(lpValueName, 0, lpType, lpData, lpcbData, result)
  else
    result := RealRegQueryValueExW(hKey, lpValueName, lpReserved, lpType, lpData, lpcbData);
end;

function MyRegGetValueW(hKey: HKEY; lpSubKey, lpValue: LPCWSTR; dwFlags: DWORD; pdwType: PDWORD; pvData: pointer;
  pcbData: PDWORD): LongInt; stdcall;
begin
  if IsProxyValueName(lpValue) and IsInternetSettingsKey(hKey, lpSubKey) then
    GetFakeInternetSettingsValue(lpValue, dwFlags and $FFFF, pdwType, pvData, pcbData, result)
  else
    result := RealRegGetValueW(hKey, lpSubKey, lpValue, dwFlags, pdwType, pvData, pcbData);
end;

procedure FindDiscordDirs(list: TStringList);
var
  subdirs: TArray<string>;
  s, subdir, baseDir, prefix: string;
begin
  baseDir := IncludeTrailingPathDelimiter(ExtractFilePath(ExcludeTrailingPathDelimiter(currentProcessDir)));
  if DirectoryExists(baseDir) then
  begin
    for prefix in DISCORD_DIR_PREFIXES do
    begin
{$IFDEF FPC}
      subdirs := GetTopDirectories(baseDir, prefix + '*');
{$ELSE}
      subdirs := TDirectory.GetDirectories(baseDir, prefix + '*', TSearchOption.soTopDirectoryOnly);
{$ENDIF}
      for subdir in subdirs do
      begin
        s := IncludeTrailingPathDelimiter(subdir);
        if DirHasDiscordExecutable(s) then
        begin
          list.Add(s);
        end;
      end;
    end;
  end;
end;

procedure CopyFilesToAllDiscordDirs;
var
  dirs: TStringList;
  dir, filename, srcPath: string;
  srcOptionsPath, srcDllPath, dstOptionsPath, dstDllPath: string;
  extraFilenames: TArray<string>;
begin
  srcOptionsPath := currentProcessDir + OPTIONS_FILENAME;

  if not FileExists(srcOptionsPath) then
    exit;

  extraFilenames := GetExtraFilenames(currentProcessDir, false);

  dirs := TStringList.Create;
  try
    FindDiscordDirs(dirs);

    for dir in dirs do
    begin
      dstOptionsPath := dir + OPTIONS_FILENAME;
      dstDllPath := dir + GetTargetDllFilename(IsPhoenixDir(dir));
      srcDllPath := DllSourceForDir(currentProcessDir, dir, currentModulePath);

      if (srcDllPath <> '') and DirHasDiscordExecutable(dir) and not FileExists(dstOptionsPath) and
        not FileExists(dstDllPath) then
      begin
        {$IFDEF FPC}
        CopyFileW(PWideChar(UnicodeString(srcOptionsPath)), PWideChar(UnicodeString(dstOptionsPath)), true);
        CopyFileW(PWideChar(UnicodeString(srcDllPath)), PWideChar(UnicodeString(dstDllPath)), true);
        {$ELSE}
        CopyFile(PChar(srcOptionsPath), PChar(dstOptionsPath), true);
        CopyFile(PChar(srcDllPath), PChar(dstDllPath), true);
        {$ENDIF}

        for filename in extraFilenames do
        begin
          srcPath := currentProcessDir + filename;
          if FileExists(srcPath) then
            {$IFDEF FPC}
            CopyFileW(PWideChar(UnicodeString(srcPath)), PWideChar(UnicodeString(dir + filename)), true);
            {$ELSE}
            CopyFile(PChar(srcPath), PChar(dir + filename), true);
            {$ENDIF}
        end;
      end;
    end;
  finally
    dirs.Free;
  end;
end;

procedure CopyFilesOnCreateProcessIfNeeded(lpApplicationName: LPCWSTR);
var
  appName: string;
begin
  if lpApplicationName = nil then
    exit;

  appName := ExtractFileName(lpApplicationName);

  if IsDiscordExecutable(appName) or SameText(appName, 'reg.exe') or SameText(appName, 'updater_bootstrap.exe') then
    CopyFilesToAllDiscordDirs;
end;

function ProxySwitch: string;
begin
  if isPhoenixProcess then
    result := ' --proxy-server=' + proxyValue.FormatToProxyUrl
  else
    result := ' --proxy-server=' + proxyValue.FormatToChromeProxy;
end;

// Discord rebuilds child command lines from its own (hooked) command line, so the switch added for the
// browser process also reaches the crashpad handler, the updater helper and other non-browser entry
// points, which fail to parse it. Chromium children take the proxy from the browser process, so the
// switch is dropped from every child command line.
procedure StripProxySwitch(lpCommandLine: LPWSTR);
var
  s, token: string;
  p, rest: integer;
begin
  if (lpCommandLine = nil) or (not proxyValue.isSpecified) then
    exit;

  token := ProxySwitch;
  s := lpCommandLine;
  p := Pos(token, s);
  if p = 0 then
    exit;

  rest := Length(s) - (p - 1 + Length(token));
  if rest > 0 then
    Move(s[p + Length(token)], lpCommandLine[p - 1], rest * SizeOf(WideChar));

  lpCommandLine[p - 1 + rest] := #0;
end;

function MyCreateProcessW(lpApplicationName: LPCWSTR; lpCommandLine: LPWSTR;
  lpProcessAttributes, lpThreadAttributes: PSecurityAttributes; bInheritHandles: bool; dwCreationFlags: DWORD;
  lpEnvironment: pointer; lpCurrentDirectory: LPCWSTR; const lpStartupInfo: TStartupInfoW;
  var lpProcessInformation: TProcessInformation): bool; stdcall;
begin
  CopyFilesOnCreateProcessIfNeeded(lpApplicationName);
  StripProxySwitch(lpCommandLine);

  result := RealCreateProcessW(lpApplicationName, lpCommandLine, lpProcessAttributes, lpThreadAttributes,
    bInheritHandles, dwCreationFlags, lpEnvironment, lpCurrentDirectory, lpStartupInfo, lpProcessInformation);
end;

procedure MyExitProcess(uExitCode: UINT); stdcall;
begin
  try
    CopyFilesToAllDiscordDirs;
  except
  end;
  if Assigned(RealExitProcess) then
    RealExitProcess(uExitCode);
end;

procedure BuildCommandLineCache;
var
  s: string;
begin
  if Assigned(RealGetCommandLineW) then
    s := RealGetCommandLineW
  else
    s := GetCommandLineW;
  if proxyValue.isSpecified then
  begin
    if IsDiscordExecutable(ExtractFileName(ParamStr(0))) and (Pos('--type=', s) = 0) then
      s := s + ProxySwitch;
  end;
  commandLineCache := s;
end;

function MyGetCommandLineW: LPWSTR; stdcall;
begin
  result := PChar(commandLineCache);
end;

function MySocket(af, type_, protocol: integer): TSocket; stdcall;
begin
  result := RealSocket(af, type_, protocol);
  if result <> INVALID_SOCKET then
    sockManager.Add(result, type_, protocol);
end;

function MyWSASocket(af, type_, protocol: integer; lpProtocolInfo: LPWSAPROTOCOL_INFO; g: GROUP; dwFlags: DWORD)
  : TSocket; stdcall;
begin
  result := RealWSASocket(af, type_, protocol, lpProtocolInfo, g, dwFlags);
  if result <> INVALID_SOCKET then
  begin
    if (type_ = FROM_PROTOCOL_INFO) and (lpProtocolInfo <> nil) then
      sockManager.Add(result, lpProtocolInfo^.iSocketType, lpProtocolInfo^.iProtocol)
    else
      sockManager.Add(result, type_, protocol);
  end;
end;

function AddHttpProxyAuthorizationHeader(socketManagerItem: TSocketManagerItem; lpBuffers: LPWSABUF;
  dwBufferCount: DWORD; lpNumberOfBytesSent: PDWORD; dwFlags: DWORD; lpOverlapped: LPWSAOVERLAPPED;
  lpCompletionRoutine: LPWSAOVERLAPPED_COMPLETION_ROUTINE): boolean;
var
  pck, injectedData, filler: RawByteString;
  uaStartPos, uaEndPos, uaLen, fillerLen: integer;
begin
  result := false;

  if (not proxyValue.isSpecified) or (not proxyValue.isHttp) or (not proxyValue.isAuth) or (not socketManagerItem.isTcp)
  then
    exit;

  if (lpBuffers = nil) or (dwBufferCount <> 1) or (lpBuffers^.len < 1) then
    exit;

  SetLength(pck, lpBuffers^.len);
  Move(lpBuffers^.buf^, pck[1], lpBuffers^.len);

  if Pos(RawByteString(#13#10 + 'Proxy-Authorization: '), pck) > 0 then
    exit;

  uaStartPos := Pos(RawByteString('User-Agent:'), pck);
  if uaStartPos < 1 then
    exit;

  uaEndPos := Pos(RawByteString(#13#10), pck, uaStartPos);
  if uaEndPos < 1 then
    exit;

  uaLen := uaEndPos - uaStartPos;

{$IFDEF FPC}
  injectedData := RawByteString('Proxy-Authorization: Basic ' +
    StringReplace(StringReplace(EncodeStringBase64(AnsiString(proxyValue.login + ':' + proxyValue.password)),
    #13, '', [rfReplaceAll]), #10, '', [rfReplaceAll]));
{$ELSE}
  injectedData := 'Proxy-Authorization: Basic ' +
    RawByteString(TNetEncoding.Base64.EncodeBytesToString(BytesOf(RawByteString(proxyValue.login + ':' +
    proxyValue.password))));
{$ENDIF}

  fillerLen := uaLen - Length(injectedData);
  if fillerLen < 6 then
    exit;

  filler := #13#10 + 'X: ' + RawByteString(StringOfChar('X', fillerLen - 5));
  injectedData := injectedData + filler;
  if Length(injectedData) <> uaLen then
    exit;

  Move(injectedData[1], pck[uaStartPos], uaLen);
  Move(pck[1], lpBuffers^.buf^, lpBuffers^.len);

  result := true;
end;

function MyWSASend(sock: TSocket; lpBuffers: LPWSABUF; dwBufferCount: DWORD; lpNumberOfBytesSent: PDWORD;
  dwFlags: DWORD; lpOverlapped: LPWSAOVERLAPPED; lpCompletionRoutine: LPWSAOVERLAPPED_COMPLETION_ROUTINE)
  : integer; stdcall;
var
  sockManagerItem: TSocketManagerItem;
begin
  if sockManager.IsFirstSend(sock, sockManagerItem) then
  begin
    AddHttpProxyAuthorizationHeader(sockManagerItem, lpBuffers, dwBufferCount, lpNumberOfBytesSent, dwFlags,
      lpOverlapped, lpCompletionRoutine);
  end;

  result := RealWSASend(sock, lpBuffers, dwBufferCount, lpNumberOfBytesSent, dwFlags, lpOverlapped,
    lpCompletionRoutine);
end;

procedure SendUdpBypass(sock: TSocket; payloadLen: integer; toAddr: PSockAddr; toLen: integer);
var
  payload: byte;
  sockManagerItem: TSocketManagerItem;
  packetData: TBytes;
  packetPath: string;
begin
  if not sockManager.IsFirstSend(sock, sockManagerItem) then
    exit;

  if sockManagerItem.isUdp and (toAddr <> nil) and (toLen > 0) and (payloadLen = 74) and Assigned(RealSendTo) then
  begin
    packetPath := currentProcessDir + PACKET_FILENAME;
    if FileExists(packetPath) then
    begin
      try
{$IFDEF FPC}
        packetData := ReadAllBytesFromFile(packetPath);
{$ELSE}
        packetData := TFile.ReadAllBytes(packetPath);
{$ENDIF}
        if Length(packetData) > 0 then
          RealSendTo(sock, packetData[0], Length(packetData), 0, toAddr, toLen);
      except
      end;
    end;
    payload := 0;
    RealSendTo(sock, payload, 1, 0, toAddr, toLen);
    payload := 1;
    RealSendTo(sock, payload, 1, 0, toAddr, toLen);
    Sleep(50);
  end;
end;

function MyWSASendTo(sock: TSocket; lpBuffers: LPWSABUF; dwBufferCount: DWORD; lpNumberOfBytesSent: LPDWORD;
  dwFlags: DWORD; const lpTo: TSockAddr; iTolen: integer; lpOverlapped: LPWSAOVERLAPPED;
  lpCompletionRoutine: LPWSAOVERLAPPED_COMPLETION_ROUTINE): integer; stdcall;
begin
  if (lpBuffers <> nil) and (dwBufferCount > 0) then
    SendUdpBypass(sock, lpBuffers^.len, @lpTo, iTolen);

  result := RealWSASendTo(sock, lpBuffers, dwBufferCount, lpNumberOfBytesSent, dwFlags, lpTo, iTolen, lpOverlapped,
    lpCompletionRoutine);
end;

function MySendTo(sock: TSocket; const buf; len, flags: integer; to_: PSockAddr; tolen: integer): integer; stdcall;
begin
  SendUdpBypass(sock, len, to_, tolen);

  result := RealSendTo(sock, buf, len, flags, to_, tolen);
end;

function ConvertHttpToSocks5(socketManagerItem: TSocketManagerItem; const buf; len, flags: integer): boolean;
var
  s, targetHost: RawByteString;
  targetPort: word;
  fdSet: TFDSet;
  tv: TTimeVal;
  i: integer;
{$IFDEF FPC}
  re: TRegExpr;
{$ELSE}
  match: TMatch;
{$ENDIF}
  sock: TSocket;
begin
  result := false;

  if (not proxyValue.isSpecified) or (not proxyValue.isSocks5) or (not socketManagerItem.isTcp) then
    exit;

  i := 8;
  if len < i then
    exit;
  SetLength(s, i);
  Move(buf, s[1], i);
  if s <> 'CONNECT ' then
    exit;

  SetLength(s, len);
  Move(buf, s[1], len);
{$IFDEF FPC}
  re := TRegExpr.Create;
  try
    re.ModifierI := True;
    re.ModifierM := False;
    re.ModifierS := False;
    re.Expression := '^CONNECT ([a-z0-9.-]+):([0-9]+)';
    if not re.Exec(string(s)) then
      exit;
    targetHost := RawByteString(re.Match[1]);
    targetPort := StrToIntDef(re.Match[2], 0);
  finally
    re.Free;
  end;
{$ELSE}
  match := TRegEx.match(string(s), '\ACONNECT ([a-z\d.-]+):(\d+)', [roIgnoreCase]);
  if not match.Success then
    exit;
  targetHost := RawByteString(match.Groups[1].Value);
  targetPort := StrToIntDef(match.Groups[2].Value, 0);
{$ENDIF}

  sock := socketManagerItem.sock;

  s := #$05#$01#$00;
  i := Length(s);
  if RealSend(sock, s[1], i, flags) <> i then
    exit;

  FD_ZERO(fdSet);
{$IFDEF FPC}
  FD_SET(sock, fdSet);
{$ELSE}
  _FD_SET(sock, fdSet);
{$ENDIF}
  tv.tv_sec := 10;
  tv.tv_usec := 0;

  if select(0, @fdSet, nil, nil, @tv) < 1 then
    exit;
  if not FD_ISSET(sock, fdSet) then
    exit;

  i := 2;
  SetLength(s, i);
  if RealRecv(sock, s[1], i, 0) <> i then
    exit;

  if s <> #$05#$00 then
    exit;

  s := #$05#$01#$00#$03 + RawByteString(AnsiChar(Length(targetHost))) + targetHost +
    RawByteString(AnsiChar(Hi(targetPort))) + RawByteString(AnsiChar(Lo(targetPort)));
  i := Length(s);
  if RealSend(sock, s[1], i, flags) <> i then
    exit;

  sockManager.SetFakeHttpProxyFlag(sock);

  result := true;
end;

function MySend(sock: TSocket; const buf; len, flags: integer): integer; stdcall;
var
  sockManagerItem: TSocketManagerItem;
begin
  if sockManager.IsFirstSend(sock, sockManagerItem) then
  begin
    if (not isPhoenixProcess) and ConvertHttpToSocks5(sockManagerItem, buf, len, flags) then
      exit(len);
  end;

  result := RealSend(sock, buf, len, flags);
end;

function MyRecv(sock: TSocket; var buf; len, flags: integer): integer; stdcall;
var
  s: RawByteString;
  i: integer;
begin
  result := RealRecv(sock, buf, len, flags);

  if isPhoenixProcess then
    exit;

  if (result > 0) and sockManager.ResetFakeHttpProxyFlag(sock) then
  begin
    if result >= 10 then
    begin
      // Potential issue: real server data may mix with the SOCKS5 response
      SetLength(s, result);
      Move(buf, s[1], result);
      if Copy(s, 1, 3) = #$05#$00#$00 then
      begin
        s := 'HTTP/1.1 200 Connection Established' + #13#10 + #13#10;
        i := Length(s);
        if i <= len then
        begin
          Move(s[1], buf, i);
          exit(i);
        end;
      end;
    end;
  end;
end;

function GetSystemFolder: string;
var
  s: UnicodeString;
begin
  SetLength(s, MAX_PATH);
  GetSystemDirectoryW(PWideChar(s), MAX_PATH);
  result := IncludeTrailingPathDelimiter(PWideChar(s));
end;

procedure LoadOriginalSystemDll;
var
  hOriginal: THandle;
begin
  if SameText(ExtractFileName(currentModulePath), PHOENIX_DLL_FILENAME) then
  begin
    hOriginal := LoadLibraryW(PWideChar(UnicodeString(GetSystemFolder + PHOENIX_DLL_FILENAME)));
    if hOriginal = 0 then
      raise Exception.Create('Error.');

    RealCoreUICallComputeMaximumMessageSize := GetProcAddress(hOriginal, 'CoreUICallComputeMaximumMessageSize');
    RealCoreUICallCreateConversationHost := GetProcAddress(hOriginal, 'CoreUICallCreateConversationHost');
    RealCoreUICallCreateEndpointHost := GetProcAddress(hOriginal, 'CoreUICallCreateEndpointHost');
    RealCoreUICallCreateEndpointHostWithSendPriority := GetProcAddress(hOriginal, 'CoreUICallCreateEndpointHostWithSendPriority');
    RealCoreUICallGetAddressOfParameterInBuffer := GetProcAddress(hOriginal, 'CoreUICallGetAddressOfParameterInBuffer');
    RealCoreUICallReceive := GetProcAddress(hOriginal, 'CoreUICallReceive');
    RealCoreUICallSend := GetProcAddress(hOriginal, 'CoreUICallSend');
    RealCoreUICallSendVaList := GetProcAddress(hOriginal, 'CoreUICallSendVaList');
    RealCoreUIConfigureTestHost := GetProcAddress(hOriginal, 'CoreUIConfigureTestHost');
    RealCoreUIConfigureUserIntegration := GetProcAddress(hOriginal, 'CoreUIConfigureUserIntegration');
    RealCoreUICreate := GetProcAddress(hOriginal, 'CoreUICreate');
    RealCoreUICreateAnonymousStream := GetProcAddress(hOriginal, 'CoreUICreateAnonymousStream');
    RealCoreUICreateEx := GetProcAddress(hOriginal, 'CoreUICreateEx');
    RealCoreUIInitializeTestService := GetProcAddress(hOriginal, 'CoreUIInitializeTestService');
    RealCoreUIOpenExisting := GetProcAddress(hOriginal, 'CoreUIOpenExisting');
    RealCoreUIRouteToTestRegistrar := GetProcAddress(hOriginal, 'CoreUIRouteToTestRegistrar');
    RealCoreUIUninitializeTestService := GetProcAddress(hOriginal, 'CoreUIUninitializeTestService');
    RealCreateDispatcherQueueController := GetProcAddress(hOriginal, 'CreateDispatcherQueueController');
    RealCreateDispatcherQueueForCurrentThread := GetProcAddress(hOriginal, 'CreateDispatcherQueueForCurrentThread');
    RealDllCanUnloadNow := GetProcAddress(hOriginal, 'DllCanUnloadNow');
    RealDllGetActivationFactory := GetProcAddress(hOriginal, 'DllGetActivationFactory');
    RealDllGetClassObject := GetProcAddress(hOriginal, 'DllGetClassObject');
    RealGetDispatcherQueueForCurrentThread := GetProcAddress(hOriginal, 'GetDispatcherQueueForCurrentThread');
    RealMsgBlobCreateShared := GetProcAddress(hOriginal, 'MsgBlobCreateShared');
    RealMsgBlobCreateStack := GetProcAddress(hOriginal, 'MsgBlobCreateStack');
    RealMsgBufferShare := GetProcAddress(hOriginal, 'MsgBufferShare');
    RealMsgRelease := GetProcAddress(hOriginal, 'MsgRelease');
    RealMsgStringCreateShared := GetProcAddress(hOriginal, 'MsgStringCreateShared');
    RealMsgStringCreateStack := GetProcAddress(hOriginal, 'MsgStringCreateStack');
    RealServiceMain := GetProcAddress(hOriginal, 'ServiceMain');
    RealSvchostPushServiceGlobals := GetProcAddress(hOriginal, 'SvchostPushServiceGlobals');
    exit;
  end;

  hOriginal := LoadLibraryW(PWideChar(UnicodeString(GetSystemFolder + 'version.dll')));
  if hOriginal = 0 then
    raise Exception.Create('Error.');

  RealGetFileVersionInfoA := GetProcAddress(hOriginal, 'GetFileVersionInfoA');
  RealGetFileVersionInfoByHandle := GetProcAddress(hOriginal, 'GetFileVersionInfoByHandle');
  RealGetFileVersionInfoExA := GetProcAddress(hOriginal, 'GetFileVersionInfoExA');
  RealGetFileVersionInfoExW := GetProcAddress(hOriginal, 'GetFileVersionInfoExW');
  RealGetFileVersionInfoSizeA := GetProcAddress(hOriginal, 'GetFileVersionInfoSizeA');
  RealGetFileVersionInfoSizeExA := GetProcAddress(hOriginal, 'GetFileVersionInfoSizeExA');
  RealGetFileVersionInfoSizeExW := GetProcAddress(hOriginal, 'GetFileVersionInfoSizeExW');
  RealGetFileVersionInfoSizeW := GetProcAddress(hOriginal, 'GetFileVersionInfoSizeW');
  RealGetFileVersionInfoW := GetProcAddress(hOriginal, 'GetFileVersionInfoW');
  RealVerFindFileA := GetProcAddress(hOriginal, 'VerFindFileA');
  RealVerFindFileW := GetProcAddress(hOriginal, 'VerFindFileW');
  RealVerInstallFileA := GetProcAddress(hOriginal, 'VerInstallFileA');
  RealVerInstallFileW := GetProcAddress(hOriginal, 'VerInstallFileW');
  RealVerLanguageNameA := GetProcAddress(hOriginal, 'VerLanguageNameA');
  RealVerLanguageNameW := GetProcAddress(hOriginal, 'VerLanguageNameW');
  RealVerQueryValueA := GetProcAddress(hOriginal, 'VerQueryValueA');
  RealVerQueryValueW := GetProcAddress(hOriginal, 'VerQueryValueW');
end;

exports
  MyGetFileVersionInfoA index 1 name 'GetFileVersionInfoA',
  MyGetFileVersionInfoByHandle index 2 name 'GetFileVersionInfoByHandle',
  MyGetFileVersionInfoExA index 3 name 'GetFileVersionInfoExA',
  MyGetFileVersionInfoExW index 4 name 'GetFileVersionInfoExW',
  MyGetFileVersionInfoSizeA index 5 name 'GetFileVersionInfoSizeA',
  MyGetFileVersionInfoSizeExA index 6 name 'GetFileVersionInfoSizeExA',
  MyGetFileVersionInfoSizeExW index 7 name 'GetFileVersionInfoSizeExW',
  MyGetFileVersionInfoSizeW index 8 name 'GetFileVersionInfoSizeW',
  MyGetFileVersionInfoW index 9 name 'GetFileVersionInfoW',
  MyVerFindFileA index 10 name 'VerFindFileA',
  MyVerFindFileW index 11 name 'VerFindFileW',
  MyVerInstallFileA index 12 name 'VerInstallFileA',
  MyVerInstallFileW index 13 name 'VerInstallFileW',
  MyVerLanguageNameA index 14 name 'VerLanguageNameA',
  MyVerLanguageNameW index 15 name 'VerLanguageNameW',
  MyVerQueryValueA index 16 name 'VerQueryValueA',
  MyVerQueryValueW index 17 name 'VerQueryValueW',
  MyCoreUICallComputeMaximumMessageSize index 18 name 'CoreUICallComputeMaximumMessageSize',
  MyCoreUICallCreateConversationHost index 19 name 'CoreUICallCreateConversationHost',
  MyCoreUICallCreateEndpointHost index 20 name 'CoreUICallCreateEndpointHost',
  MyCoreUICallCreateEndpointHostWithSendPriority index 21 name 'CoreUICallCreateEndpointHostWithSendPriority',
  MyCoreUICallGetAddressOfParameterInBuffer index 22 name 'CoreUICallGetAddressOfParameterInBuffer',
  MyCoreUICallReceive index 23 name 'CoreUICallReceive',
  MyCoreUICallSend index 24 name 'CoreUICallSend',
  MyCoreUICallSendVaList index 25 name 'CoreUICallSendVaList',
  MyCoreUIConfigureTestHost index 26 name 'CoreUIConfigureTestHost',
  MyCoreUIConfigureUserIntegration index 27 name 'CoreUIConfigureUserIntegration',
  MyCoreUICreate index 28 name 'CoreUICreate',
  MyCoreUICreateAnonymousStream index 29 name 'CoreUICreateAnonymousStream',
  MyCoreUICreateEx index 30 name 'CoreUICreateEx',
  MyCoreUIInitializeTestService index 31 name 'CoreUIInitializeTestService',
  MyCoreUIOpenExisting index 32 name 'CoreUIOpenExisting',
  MyCoreUIRouteToTestRegistrar index 33 name 'CoreUIRouteToTestRegistrar',
  MyCoreUIUninitializeTestService index 34 name 'CoreUIUninitializeTestService',
  MyCreateDispatcherQueueController index 35 name 'CreateDispatcherQueueController',
  MyCreateDispatcherQueueForCurrentThread index 36 name 'CreateDispatcherQueueForCurrentThread',
  MyDllCanUnloadNow index 37 name 'DllCanUnloadNow',
  MyDllGetActivationFactory index 38 name 'DllGetActivationFactory',
  MyDllGetClassObject index 39 name 'DllGetClassObject',
  MyGetDispatcherQueueForCurrentThread index 40 name 'GetDispatcherQueueForCurrentThread',
  MyMsgBlobCreateShared index 41 name 'MsgBlobCreateShared',
  MyMsgBlobCreateStack index 42 name 'MsgBlobCreateStack',
  MyMsgBufferShare index 43 name 'MsgBufferShare',
  MyMsgRelease index 44 name 'MsgRelease',
  MyMsgStringCreateShared index 45 name 'MsgStringCreateShared',
  MyMsgStringCreateStack index 46 name 'MsgStringCreateStack',
  MyServiceMain index 47 name 'ServiceMain',
  MySvchostPushServiceGlobals index 48 name 'SvchostPushServiceGlobals';

var
  hWinHttp, hKernel32, hAdvapi32, hWs2: THandle;
  pWinHttpGetIEProxy: pointer;

begin
  IsMultiThread := True;

  currentModulePath := GetModuleName(HInstance);
  if currentModulePath <> '' then
    currentProcessDir := IncludeTrailingPathDelimiter(ExtractFilePath(currentModulePath))
  else
    currentProcessDir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  isPhoenixProcess := IsPhoenixDir(currentProcessDir);
  sockManager := TSocketManager.Create;

  droverOptions := LoadOptions(currentProcessDir + OPTIONS_FILENAME);

  proxyValue.ParseFromString(droverOptions.proxy);

  LoadOriginalSystemDll;

  BuildCommandLineCache;

  hKernel32 := GetModuleHandleW('kernel32.dll');
  hAdvapi32 := GetModuleHandleW('advapi32.dll');
  hWs2 := GetModuleHandleW('ws2_32.dll');

  RealGetEnvironmentVariableW := InterceptCreate(Pointer(GetProcAddress(hKernel32, 'GetEnvironmentVariableW')),
    Pointer(@MyGetEnvironmentVariableW), nil, DefaultInterceptOptions);

  if proxyValue.isSpecified and (not isPhoenixProcess) then
  begin
    RealRegQueryValueExW := InterceptCreate(Pointer(GetProcAddress(hAdvapi32, 'RegQueryValueExW')),
      Pointer(@MyRegQueryValueExW), nil, DefaultInterceptOptions);
    RealRegGetValueW := InterceptCreate(Pointer(GetProcAddress(hAdvapi32, 'RegGetValueW')),
      Pointer(@MyRegGetValueW), nil, DefaultInterceptOptions);
  end;

  RealCreateProcessW := InterceptCreate(Pointer(GetProcAddress(hKernel32, 'CreateProcessW')),
    Pointer(@MyCreateProcessW), nil, DefaultInterceptOptions);
  RealExitProcess := InterceptCreate(Pointer(GetProcAddress(hKernel32, 'ExitProcess')),
    Pointer(@MyExitProcess), nil, DefaultInterceptOptions);
  RealGetCommandLineW := InterceptCreate(Pointer(GetProcAddress(hKernel32, 'GetCommandLineW')),
    Pointer(@MyGetCommandLineW), nil, DefaultInterceptOptions);

  RealSocket := InterceptCreate(Pointer(GetProcAddress(hWs2, 'socket')), Pointer(@MySocket), nil, DefaultInterceptOptions);
  RealWSASocket := InterceptCreate(Pointer(GetProcAddress(hWs2, 'WSASocketW')), Pointer(@MyWSASocket), nil, DefaultInterceptOptions);
  RealWSASend := InterceptCreate(Pointer(GetProcAddress(hWs2, 'WSASend')), Pointer(@MyWSASend), nil, DefaultInterceptOptions);
  RealWSASendTo := InterceptCreate(Pointer(GetProcAddress(hWs2, 'WSASendTo')), Pointer(@MyWSASendTo), nil, DefaultInterceptOptions);
  RealSendTo := InterceptCreate(Pointer(GetProcAddress(hWs2, 'sendto')), Pointer(@MySendTo), nil, DefaultInterceptOptions);
  RealSend := InterceptCreate(Pointer(GetProcAddress(hWs2, 'send')), Pointer(@MySend), nil, DefaultInterceptOptions);
  RealRecv := InterceptCreate(Pointer(GetProcAddress(hWs2, 'recv')), Pointer(@MyRecv), nil, DefaultInterceptOptions);

  hWinHttp := GetModuleHandleW('winhttp.dll');
  if hWinHttp <> 0 then
  begin
    pWinHttpGetIEProxy := GetProcAddress(hWinHttp, 'WinHttpGetIEProxyConfigForCurrentUser');
    if pWinHttpGetIEProxy <> nil then
      RealWinHttpGetIEProxyConfigForCurrentUser := InterceptCreate(Pointer(pWinHttpGetIEProxy),
        Pointer(@MyWinHttpGetIEProxyConfigForCurrentUser), nil, DefaultInterceptOptions);
  end;

end.
