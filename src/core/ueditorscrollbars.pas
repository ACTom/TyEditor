unit ueditorscrollbars;

{$mode objfpc}{$H+}

interface

uses
  ATSynEdit;

procedure InstallEditorScrollbars(AEditor: TATSynEdit);

implementation

uses
  Classes, Controls, StdCtrls, Math, ATSynEdit_Scrollbar, tyControls.ScrollBar;

type
  {$if declared(TTyScrollEvent)}
  TBarValue = Int64;
  {$else}
  TBarValue = Integer;
  {$endif}

  TEditorScrollbar = class(TATEditorScrollbarBase)
  private
    FBar: TTyScrollBar;
    FLast, FPosition, FScale, FSmallChange, FPageSize: Int64;
    function ThumbPosition: TBarValue;
    procedure BarChanged(Sender: TObject);
    procedure BarScrolled(Sender: TObject; Code: TScrollCode; var Pos: TBarValue);
  protected
    function GetControl: TControl; override;
    function GetPosition: Int64; override;
  public
    constructor Create(AOwner: TComponent; AKind: TTyScrollBarKind);
    destructor Destroy; override;
    procedure Update(const AMax, ASmallChange, APageSize, APosition: Int64;
      AIndentCorner: Boolean); override;
  end;

constructor TEditorScrollbar.Create(AOwner: TComponent; AKind: TTyScrollBarKind);
begin
  inherited Create;
  FScale := 1;
  FBar := TTyScrollBar.Create(AOwner);
  FBar.Kind := AKind;
  FBar.AutoSize := True;
  FBar.AnimationsEnabled := False;
  FBar.OnScroll := @BarScrolled;
end;

destructor TEditorScrollbar.Destroy;
begin
  FBar.Free;
  inherited Destroy;
end;

function TEditorScrollbar.GetControl: TControl;
begin
  Result := FBar;
end;

function TEditorScrollbar.GetPosition: Int64;
begin
  Result := FPosition;
end;

function CeilDiv(Value, Divisor: Int64): Int64;
begin
  Result := Value div Divisor + Ord(Value mod Divisor <> 0);
end;

function TEditorScrollbar.ThumbPosition: TBarValue;
begin
  if FPosition = FLast then Exit(FBar.Max);
  if FPosition = 0 then Exit(0);
  { Reserve both ends of the track for the exact first and last pixels. }
  Result := Max(Int64(1), FPosition div FScale);
end;

procedure TEditorScrollbar.Update(const AMax, ASmallChange, APageSize,
  APosition: Int64; AIndentCorner: Boolean);
begin
  FLast := Max(Int64(0), Max(Int64(0), AMax) - Max(Int64(0), APageSize));
  FPosition := EnsureRange(APosition, Int64(0), FLast);
  FSmallChange := Max(Int64(1), ASmallChange);
  FPageSize := Max(Int64(1), APageSize);
  FScale := Max(Int64(1), CeilDiv(FLast, High(TBarValue)));
  FBar.OnChange := nil;
  try
    { ATSynEdit supplies the full extent in pixels. TyControls uses the last
      reachable position as Max and adds PageSize when sizing the thumb. }
    FBar.Max := CeilDiv(FLast, FScale);
    FBar.PageSize := EnsureRange(FPageSize div FScale, Int64(1), Int64(High(TBarValue)));
    FBar.SmallChange := EnsureRange(FSmallChange div FScale, Int64(1), Int64(High(TBarValue)));
    FBar.Position := ThumbPosition;
    if FBar.Kind = sbHorizontal then
      FBar.BorderSpacing.Right := IfThen(AIndentCorner, FBar.Height, 0);
  finally
    FBar.OnChange := @BarChanged;
  end;
end;

procedure TEditorScrollbar.BarChanged(Sender: TObject);
begin
  if FBar.Position = ThumbPosition then Exit;
  if FBar.Position = FBar.Max then
    FPosition := FLast
  else
    FPosition := Int64(FBar.Position) * FScale;
  DoChange;
end;

procedure TEditorScrollbar.BarScrolled(Sender: TObject; Code: TScrollCode;
  var Pos: TBarValue);
var
  Step, Target: Int64;
begin
  if FScale = 1 then Exit;
  { A line or page step can be smaller than a single unit on the track. }
  case Code of
    scLineUp, scLineDown: Step := FSmallChange;
    scPageUp, scPageDown: Step := FPageSize;
    scTop, scBottom: Step := FLast;
    else Exit;
  end;
  if Code in [scLineUp, scPageUp, scTop] then
    Target := FPosition - Min(Step, FPosition)
  else
    Target := FPosition + Min(Step, FLast - FPosition);
  Pos := FBar.Position;
  if Target = FPosition then Exit;
  FPosition := Target;
  FBar.Position := ThumbPosition;
  DoChange;
  Pos := FBar.Position;
end;

procedure InstallEditorScrollbars(AEditor: TATSynEdit);
var
  Vert: TControl;
begin
  AEditor.ScrollbarImplVert := TEditorScrollbar.Create(AEditor, sbVertical);
  AEditor.ScrollbarImplHorz := TEditorScrollbar.Create(AEditor, sbHorizontal);
  { alBottom takes precedence over alRight. Extend the vertical bar into
    the corner left by the horizontal bar to cover the editor text there. }
  Vert := AEditor.ScrollbarImplVert.Control;
  Vert.Align := alNone;
  Vert.Anchors := [akTop, akRight, akBottom];
  Vert.AnchorParallel(akRight, 0, AEditor);
  Vert.AnchorParallel(akBottom, 0, AEditor);
  AEditor.OptScrollbarsNew := True;
end;

end.
