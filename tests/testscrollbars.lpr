program testscrollbars;
{$mode objfpc}{$H+}

uses
  Interfaces, Forms, LCLType, ATSynEdit, ATSynEdit_Scrollbar, tyControls.ScrollBar,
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
  ForwardKey, BackKey: Word;

  procedure Press(Key: Word; Expected: Int64);
  var
    ChangesBefore: Integer;
  begin
    ChangesBefore := Observer.Changes;
    Check(Bar.ScrollByKey(Key), 'scroll key handled');
    Check((Impl.Position = Expected) and (Observer.Position = Expected),
      'exact editor position after scroll key');
    Check(Observer.Changes = ChangesBefore + 1, 'one event per move');
  end;

begin
  Bar := Impl.Control as TTyScrollBar;
  Observer := TObserver.Create;
  Impl.OnChange := @Observer.Changed;
  try
    if Bar.Kind = sbHorizontal then
    begin
      ForwardKey := VK_RIGHT;
      BackKey := VK_LEFT;
      Bar.SetBounds(0, 0, 400, 16);
    end
    else
    begin
      ForwardKey := VK_DOWN;
      BackKey := VK_UP;
      Bar.SetBounds(0, 0, 16, 400);
    end;
    Impl.Update(High(Integer), 17, 443, 12345, True);
    Check(Bar.Max = High(Integer) - 443, 'unscaled scrollbar range');
    Check((Bar.PageSize = 443) and (Bar.SmallChange = 17), 'unscaled pixel steps');
    Check(Bar.Position = 12345, 'unscaled pixel position');
    if Bar.Kind = sbHorizontal then
      Check(Bar.BorderSpacing.Right = Bar.Height, 'reserve scrollbar corner');

    Bar.Position := Bar.Position + 1;
    Check((Observer.Changes = 1) and (Observer.Position = 12346), 'single pixel');
    Impl.Update(High(Int64), 1, 443, Start, False);
    Check((Observer.Changes = 1) and (Impl.Position = Start), 'exact initial pixel');
    Press(ForwardKey, Start + 1);
    Press(VK_NEXT, Start + 444);
    Press(VK_PRIOR, Start + 1);
    Press(BackKey, Start);

    Bar.BeginThumbDrag(0);
    Bar.DragThumbTo(200);
    Check((Observer.Position > Start) and (Observer.Position < High(Int64) - 443),
      'drag into the document');
    Bar.DragThumbTo(10000);
    Bar.EndThumbDrag;
    Check(Observer.Position = High(Int64) - 443, 'drag to the last pixel');
    Press(BackKey, High(Int64) - 444);
    Press(VK_END, High(Int64) - 443);
    Press(VK_HOME, 0);
    Press(ForwardKey, 1);
    Bar.BeginThumbDrag(0);
    Bar.DragThumbTo(-10000);
    Bar.EndThumbDrag;
    Check(Impl.Position = 0, 'drag back to the first pixel');

    Observer.Changes := 0;
    Impl.Update(1000, 17, 100, 999, False);
    Check((Bar.Max = 900) and (Impl.Position = 900), 'clamp after resize');
    Check(Bar.BorderSpacing.Right = 0, 'no corner padding');
    Impl.Update(50, 0, 100, -1, False);
    Check((Bar.Max = 0) and (Impl.Position = 0), 'document fits in viewport');
    Check(Observer.Changes = 0, 'synchronization must not trigger scrolling');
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
