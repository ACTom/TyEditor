program TyEditor;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Forms, SysUtils,
  {$IFDEF LCLCocoa}umacfiles,{$ENDIF}
  umain;

{ On Cocoa, AppKit reads the Dock icon from the bundle. Linking MAINICON here
  would make Application.Initialize replace it with the generic icon. }
{$IFNDEF LCLCocoa}
{$R *.res}
{$ENDIF}

begin
  RequireDerivedFormResource := False;
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  {$IFDEF LCLCocoa}
  if not Application.Terminated then RegisterFileService;
  {$ENDIF}
  Application.Run;
  {$IFDEF LCLCocoa}
  { Cocoa queues scrollbar size updates for newly shown forms. At shutdown
    LCL frees the forms before it runs the last queued callbacks. Process
    pending updates while the forms are alive, without dispatching input. }
  Application.DisableIdleHandler;
  try
    Application.Idle(False);
  finally
    Application.EnableIdleHandler;
  end;
  {$ENDIF}
end.
