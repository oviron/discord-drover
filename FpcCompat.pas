unit FpcCompat;

// What the sources take from the Delphi RTL and Free Pascal 3.2 lacks or declares differently.
// Used by Free Pascal builds only; list it after Windows, WinSock2 and SysUtils, whose declarations
// it replaces. The Winsock functions here have Delphi's parameters and are not overloaded, so the
// address of each can be taken.

{$MODE OBJFPC}
{$MODESWITCH UNICODESTRINGS}
{$MODESWITCH ADVANCEDRECORDS}
{$MODESWITCH TYPEHELPERS}
{$H+}

interface

uses
  SysUtils,
  Classes,
  Windows,
  WinSock2;

const
  WS2_32 = 'ws2_32.dll';

  MOVEFILE_REPLACE_EXISTING = 1;
  FROM_PROTOCOL_INFO = -1;
  IPPROTO_IPV6 = 41;
  IMAGE_FILE_EXECUTABLE_IMAGE = $0002;
  IMAGE_FILE_DLL = $2000;

type
  Char = WideChar;
  PChar = PWideChar;

  TStringArray = array of string;

  TUnicodeStringHelper = type helper for UnicodeString
    function StartsWith(const value: string): boolean;
    function EndsWith(const value: string): boolean; overload;
    function EndsWith(const value: string; ignoreCase: boolean): boolean; overload;
    function CountChar(c: WideChar): integer;
  end;

  TGuidCompatHelper = record helper for TGUID
    class function Empty: TGUID; static;
  end;

  TRegExOption = (roIgnoreCase);
  TRegExOptions = set of TRegExOption;

  TGroup = record
    Value: string;
  end;

  TMatch = record
    Success: boolean;
    Groups: array of TGroup;
  end;

  // \A and \z are supported at the ends of a pattern
  TRegEx = record
    class function Match(const input, pattern: string; options: TRegExOptions): TMatch; static; overload;
    class function Match(const input, pattern: string): TMatch; static; overload;
  end;

  TBase64StringEncoding = record
    function EncodeBytesToString(const data: TBytes): string;
  end;

  TNetEncoding = record
    class function Base64String: TBase64StringEncoding; static;
  end;

  TDirectory = record
    class function Exists(const path: string): boolean; static;
    class function GetDirectories(const path, pattern: string): TStringArray; static;
  end;

  TFile = record
    class function ReadAllBytes(const path: string): TBytes; static;
  end;

  TWinHttpCurrentUserIEProxyConfig = record
    fAutoDetect: BOOL;
    lpszAutoConfigUrl: LPWSTR;
    lpszProxy: LPWSTR;
    lpszProxyBypass: LPWSTR;
  end;

  // WinSock2 declares the bytes of an address as Char
  SunB = record
    s_b1, s_b2, s_b3, s_b4: byte;
  end;

  TInAddr = record
    case integer of
      0: (S_un_b: SunB);
      1: (S_addr: u_long);
  end;

  PSockAddrIn = ^TSockAddrIn;

  TSockAddrIn = record
    case integer of
      0: (sin_family, sin_port: word; sin_addr: TInAddr; sin_zero: array [0 .. 7] of byte);
      1: (sa_family: word; sa_data: array [0 .. 13] of byte);
  end;

  TSockAddr = TSockAddrIn;
  PSockAddr = ^TSockAddr;
  LPSOCKADDR = PSockAddr;

  LPWSAMSG = ^WSAMSG;

  WSAMSG = record
    name: LPSOCKADDR;
    namelen: integer;
    lpBuffers: LPWSABUF;
    dwBufferCount: DWORD;
    Control: WSABUF;
    dwFlags: DWORD;
  end;

  PWSACMsgHdr = ^WSACMSGHDR;

  WSACMSGHDR = record
    cmsg_len: SIZE_T;
    cmsg_level: integer;
    cmsg_type: integer;
  end;

  LPWSAPROTOCOL_INFOW = ^WSAPROTOCOL_INFOW;
  LPWSAPROTOCOL_INFO = LPWSAPROTOCOL_INFOW;

  WSAPROTOCOL_INFOW = record
    dwServiceFlags1, dwServiceFlags2, dwServiceFlags3, dwServiceFlags4, dwProviderFlags: DWORD;
    ProviderId: TGUID;
    dwCatalogEntryId: DWORD;
    ProtocolChain: TWSAProtocolChain;
    iVersion, iAddressFamily, iMaxSockAddr, iMinSockAddr, iSocketType, iProtocol, iProtocolMaxOffset,
      iNetworkByteOrder, iSecurityScheme: integer;
    dwMessageSize, dwProviderReserved: DWORD;
    szProtocol: array [0 .. 255] of WideChar;
  end;

  Paddrinfo = ^addrinfo;

  addrinfo = record
    ai_flags, ai_family, ai_socktype, ai_protocol: integer;
    ai_addrlen: SIZE_T;
    ai_canonname: PAnsiChar;
    ai_addr: PSockAddr;
    ai_next: Paddrinfo;
  end;

  LPCOMPLETION = LPWSAOVERLAPPED_COMPLETION_ROUTINE;

operator = (const a, b: TGUID): boolean;

procedure _FD_SET(s: TSocket; var fds: TFDSet);
function InterlockedCompareExchangePointer(var target: pointer; exchange, comparand: pointer): pointer;
function SysErrorMessage(code: DWORD): string;
function SameText(const a, b: string): boolean;
function Format(const template: string; const args: array of const): string;
function GetModuleName(module: HMODULE): string;
function ParamStr(index: integer): string;
function DeleteFile(const path: string): boolean;
function GetEnvironmentVariable(const name: string): string;
function LoadOptionsFile(const path: string): TMemoryStream;

function CopyFile(src, dst: LPCWSTR; failIfExists: BOOL): BOOL; stdcall; external 'kernel32.dll' name 'CopyFileW';
function GetFileSizeEx(h: THandle; out size: int64): BOOL; stdcall; external 'kernel32.dll';
function SetFilePointerEx(h: THandle; distance: int64; newPos: PInt64; method: DWORD): BOOL; stdcall;
  external 'kernel32.dll';
function IsWow64Process(process: THandle; out wow64: BOOL): BOOL; stdcall; external 'kernel32.dll';
procedure GetStartupInfoW(out info: TStartupInfoW); stdcall; external 'kernel32.dll';
function GetModuleHandle(name: LPCWSTR): HMODULE; stdcall; external 'kernel32.dll' name 'GetModuleHandleW';
function LoadLibrary(name: LPCWSTR): HMODULE; stdcall; external 'kernel32.dll' name 'LoadLibraryW';
function GetSystemDirectory(buf: LPWSTR; size: UINT): UINT; stdcall; external 'kernel32.dll' name 'GetSystemDirectoryW';

function WinHttpGetIEProxyConfigForCurrentUser(var config: TWinHttpCurrentUserIEProxyConfig): BOOL; stdcall;
  external 'winhttp.dll';

function getaddrinfo(node, service: PAnsiChar; constref hints: addrinfo; out res: Paddrinfo): integer; stdcall;
  external WS2_32;
procedure freeaddrinfo(var info: addrinfo); stdcall; external WS2_32;
function socket(af, type_, protocol: integer): TSocket; stdcall; external WS2_32;
function closesocket(s: TSocket): integer; stdcall; external WS2_32;
function bind(s: TSocket; constref name: TSockAddr; namelen: integer): integer; stdcall; external WS2_32;
function connect(s: TSocket; constref name: TSockAddr; namelen: integer): integer; stdcall; external WS2_32;
function getpeername(s: TSocket; var name: TSockAddr; var namelen: integer): integer; stdcall; external WS2_32;
function getsockname(s: TSocket; var name: TSockAddr; var namelen: integer): integer; stdcall; external WS2_32;
function getsockopt(s: TSocket; level, optname: integer; optval: PAnsiChar; var optlen: integer): integer; stdcall;
  external WS2_32;
function setsockopt(s: TSocket; level, optname: integer; optval: PAnsiChar; optlen: integer): integer; stdcall;
  external WS2_32;
function inet_ntoa(addr: TInAddr): PAnsiChar; stdcall; external WS2_32;
function ioctlsocket(s: TSocket; cmd: Longint; var arg: u_long): integer; stdcall; external WS2_32;
function send(s: TSocket; const buf; len, flags: integer): integer; stdcall; external WS2_32;
function recv(s: TSocket; var buf; len, flags: integer): integer; stdcall; external WS2_32;
function sendto(s: TSocket; const buf; len, flags: integer; toAddr: PSockAddr; tolen: integer): integer; stdcall;
  external WS2_32;
function recvfrom(s: TSocket; var buf; len, flags: integer; var from: TSockAddr; var fromlen: integer): integer;
  stdcall; external WS2_32;

function WSASocketW(af, type_, protocol: integer; info: LPWSAPROTOCOL_INFOW; g: GROUP; dwFlags: DWORD): TSocket;
  stdcall; external WS2_32;
function WSASocket(af, type_, protocol: integer; info: LPWSAPROTOCOL_INFOW; g: GROUP; dwFlags: DWORD): TSocket;
  stdcall; external WS2_32 name 'WSASocketW';
function WSADuplicateSocketW(s: TSocket; processId: DWORD; var info: WSAPROTOCOL_INFOW): integer; stdcall;
  external WS2_32;
function WSASend(s: TSocket; buffers: LPWSABUF; count: DWORD; sent: PDWORD; dwFlags: DWORD; ov: LPWSAOVERLAPPED;
  routine: LPCOMPLETION): integer; stdcall; external WS2_32;
function WSARecv(s: TSocket; buffers: LPWSABUF; count: DWORD; recvd, dwFlags: PDWORD; ov: LPWSAOVERLAPPED;
  routine: LPCOMPLETION): integer; stdcall; external WS2_32;
function WSASendTo(s: TSocket; buffers: LPWSABUF; count: DWORD; sent: PDWORD; dwFlags: DWORD;
  constref toAddr: TSockAddr; tolen: integer; ov: LPWSAOVERLAPPED; routine: LPCOMPLETION): integer; stdcall;
  external WS2_32;
function WSARecvFrom(s: TSocket; buffers: LPWSABUF; count: DWORD; recvd: PDWORD; var dwFlags: DWORD; from: PSockAddr;
  fromlen: PInteger; ov: LPWSAOVERLAPPED; routine: LPCOMPLETION): integer; stdcall; external WS2_32;
function WSASendMsg(s: TSocket; msg: LPWSAMSG; dwFlags: DWORD; out sent: DWORD; ov: LPWSAOVERLAPPED;
  routine: LPCOMPLETION): integer; stdcall; external WS2_32;
function WSAIoctl(s: TSocket; code: DWORD; inBuf: pointer; inSize: DWORD; outBuf: pointer; outSize: DWORD;
  out returned: DWORD; ov: LPWSAOVERLAPPED; routine: LPCOMPLETION): integer; stdcall; external WS2_32;
function WSAGetOverlappedResult(s: TSocket; ov: LPWSAOVERLAPPED; out transferred: DWORD; wait: BOOL;
  out dwFlags: DWORD): BOOL; stdcall; external WS2_32;

implementation

uses
  uregexpr;

operator = (const a, b: TGUID): boolean;
begin
  result := CompareMem(@a, @b, SizeOf(TGUID));
end;

class function TGuidCompatHelper.Empty: TGUID;
begin
  result := Default(TGUID);
end;

function TUnicodeStringHelper.StartsWith(const value: string): boolean;
begin
  result := Copy(self, 1, Length(value)) = value;
end;

function TUnicodeStringHelper.EndsWith(const value: string): boolean;
begin
  result := EndsWith(value, false);
end;

function TUnicodeStringHelper.EndsWith(const value: string; ignoreCase: boolean): boolean;
var
  tail: string;
begin
  if Length(value) > Length(self) then
    exit(false);
  tail := Copy(self, Length(self) - Length(value) + 1, Length(value));
  if ignoreCase then
    result := UnicodeSameText(tail, value)
  else
    result := tail = value;
end;

function TUnicodeStringHelper.CountChar(c: WideChar): integer;
var
  ch: WideChar;
begin
  result := 0;
  for ch in self do
    if ch = c then
      Inc(result);
end;

class function TRegEx.Match(const input, pattern: string; options: TRegExOptions): TMatch;
var
  re: TRegExpr;
  i: integer;
begin
  result := Default(TMatch);
  re := TRegExpr.Create;
  try
    re.ModifierI := roIgnoreCase in options;
    re.ModifierM := false;
    re.ModifierS := false;
    re.Expression := UnicodeStringReplace(UnicodeStringReplace(pattern, '\A', '^', []), '\z', '$', []);
    result.Success := re.Exec(input);
    if result.Success then
    begin
      SetLength(result.Groups, re.SubExprMatchCount + 1);
      for i := 0 to High(result.Groups) do
        result.Groups[i].Value := re.Match[i];
    end;
  finally
    re.Free;
  end;
end;

class function TRegEx.Match(const input, pattern: string): TMatch;
begin
  result := Match(input, pattern, []);
end;

class function TNetEncoding.Base64String: TBase64StringEncoding;
begin
  result := Default(TBase64StringEncoding);
end;

function TBase64StringEncoding.EncodeBytesToString(const data: TBytes): string;
const
  ALPHABET: AnsiString = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
var
  i, left: integer;
  group: cardinal;
begin
  result := '';
  i := 0;
  while i < Length(data) do
  begin
    left := Length(data) - i;
    group := cardinal(data[i]) shl 16;
    if left > 1 then
      group := group or (cardinal(data[i + 1]) shl 8);
    if left > 2 then
      group := group or data[i + 2];
    result := result + WideChar(ALPHABET[(group shr 18) and 63 + 1]) + WideChar(ALPHABET[(group shr 12) and 63 + 1]);
    if left > 1 then
      result := result + WideChar(ALPHABET[(group shr 6) and 63 + 1])
    else
      result := result + '=';
    if left > 2 then
      result := result + WideChar(ALPHABET[group and 63 + 1])
    else
      result := result + '=';
    Inc(i, 3);
  end;
end;

class function TDirectory.Exists(const path: string): boolean;
begin
  result := DirectoryExists(path);
end;

class function TDirectory.GetDirectories(const path, pattern: string): TStringArray;
var
  search: TUnicodeSearchRec;
begin
  result := nil;
  if FindFirst(IncludeTrailingPathDelimiter(path) + pattern, faAnyFile, search) <> 0 then
    exit;
  try
    repeat
      if ((search.Attr and faDirectory) <> 0) and (search.Name <> '.') and (search.Name <> '..') then
      begin
        SetLength(result, Length(result) + 1);
        result[High(result)] := IncludeTrailingPathDelimiter(path) + search.Name;
      end;
    until FindNext(search) <> 0;
  finally
    SysUtils.FindClose(search);
  end;
end;

class function TFile.ReadAllBytes(const path: string): TBytes;
var
  h: THandle;
  size: int64;
begin
  // Not TFileStream: its file name is an AnsiString
  result := nil;
  h := FileOpen(path, fmOpenRead or fmShareDenyNone);
  if h = THandle(-1) then
    raise EInOutError.Create('Cannot open the file.');
  try
    size := FileSeek(h, int64(0), 2);
    FileSeek(h, int64(0), 0);
    SetLength(result, size);
    if (size > 0) and (FileRead(h, result[0], size) <> size) then
      raise EInOutError.Create('Cannot read the file.');
  finally
    FileClose(h);
  end;
end;

function LoadOptionsFile(const path: string): TMemoryStream;
var
  data: TBytes;
begin
  data := TFile.ReadAllBytes(path);
  result := TMemoryStream.Create;
  if Length(data) > 0 then
    result.WriteBuffer(data[0], Length(data));
  result.Position := 0;
end;

function SameText(const a, b: string): boolean;
begin
  result := UnicodeSameText(a, b);
end;

function Format(const template: string; const args: array of const): string;
begin
  result := UnicodeFormat(template, args);
end;

function GetModuleName(module: HMODULE): string;
var
  buf: array [0 .. 32767] of WideChar;
  len: DWORD;
begin
  len := GetModuleFileNameW(module, buf, Length(buf));
  SetString(result, PWideChar(@buf[0]), len);
end;

function ParamStr(index: integer): string;
begin
  if index = 0 then
    result := GetModuleName(0)
  else
    result := string(System.ParamStr(index));
end;

function DeleteFile(const path: string): boolean;
begin
  result := SysUtils.DeleteFile(path);
end;

function GetEnvironmentVariable(const name: string): string;
var
  size: DWORD;
begin
  result := '';
  size := GetEnvironmentVariableW(PWideChar(name), nil, 0);
  if size = 0 then
    exit;
  SetLength(result, size);
  SetLength(result, GetEnvironmentVariableW(PWideChar(name), PWideChar(result), size));
end;

procedure _FD_SET(s: TSocket; var fds: TFDSet);
begin
  FD_SET(s, fds);
end;

function InterlockedCompareExchangePointer(var target: pointer; exchange, comparand: pointer): pointer;
begin
  result := System.InterlockedCompareExchange(target, exchange, comparand);
end;

function SysErrorMessage(code: DWORD): string;
begin
  result := string(SysUtils.SysErrorMessage(code));
end;

end.
