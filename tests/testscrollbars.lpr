program testscrollbars;
{$mode objfpc}{$H+}

uses
  Interfaces, Forms, ATSynEdit, ATSynEdit_Scrollbar, tyControls.ScrollBar,
  ueditorscrollbars;

type
  TObserver = class
    Changes: Integer;
    Position: Int64;
    procedure Changed(Sender: TObject);
  end;

procedure TObserver.Changed(Sender: TObject);
begin
  Inc(Changes);
  Position := TATEditorScrollbarBase(Sender).Position;
end;

procedure Check(Condition: Boolean; const Description: string);
begin
  if not Condition then
  begin
    WriteLn('FAIL: ', Description);
    Halt(1);
  end;
end;

procedure CheckScrollbar(Impl: TATEditorScrollbarBase);
const
  Start = Int64(5000000001);
var
  Bar: TTyScrollBar;
  Observer: TObserver;
begin
  Bar := Impl.Control as TTyScrollBar;
  Observer := TObserver.Create;
  Impl.OnChange := @Observer.Changed;
  try
    Impl.Update(High(Int64), 17, 443, Start, True);
    Check(Bar.Max = High(Int64) - 443, 'last reachable pixel');
    Check((Bar.PageSize = 443) and (Bar.SmallChange = 17), 'pixel steps');
    Check(Bar.Position = Start, 'initial pixel');
    if Bar.Kind = sbHorizontal then
      Check(Bar.BorderSpacing.Right = Bar.Height, 'reserve scrollbar corner');

    Bar.Position := Bar.Position + 1;
    Check((Observer.Changes = 1) and (Observer.Position = Start + 1),
      'a one-pixel move must reach the editor unchanged');
    Bar.Position := Bar.Max;
    Check(Observer.Position = High(Int64) - 443, 'end of document');

    Impl.Update(1000, 17, 100, 999, False);
    Check((Bar.Max = 900) and (Impl.Position = 900), 'clamp after resize');
    Check(Bar.BorderSpacing.Right = 0, 'no corner padding');
    Impl.Update(50, 0, 100, -1, False);
    Check((Bar.Max = 0) and (Impl.Position = 0), 'document fits in viewport');
    Check(Observer.Changes = 2, 'synchronization must not trigger scrolling');
  finally
    Impl.OnChange := nil;
    Observer.Free;
  end;
end;

var
  Editor: TATSynEdit;
begin
  Application.Initialize;
  Editor := TATSynEdit.Create(nil);
  try
    InstallEditorScrollbars(Editor);
    CheckScrollbar(Editor.ScrollbarImplVert);
    CheckScrollbar(Editor.ScrollbarImplHorz);
  finally
    Editor.Free;
  end;
  WriteLn('PASS: editor scrollbars');
end.
