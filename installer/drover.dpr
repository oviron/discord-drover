program drover;

{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
{$ENDIF}

uses
{$IFDEF FPC}
  Interfaces,
  Forms,
{$ELSE}
  Vcl.Forms,
{$ENDIF}
  Main in 'Main.pas' {frmMain},
  Options in '..\Options.pas',
  DiscordFolders in '..\DiscordFolders.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'Drover';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
