program TyEditor;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils,
  {$IFDEF LCLCocoa}umacfiles,{$ENDIF}
  umain;

{$R *.res}

begin
  RequireDerivedFormResource := False;
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  {$IFDEF LCLCocoa}
  if not Application.Terminated then RegisterFileService;
  {$ENDIF}
  Application.Run;
end.
