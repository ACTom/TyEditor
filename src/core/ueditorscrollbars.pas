unit ueditorscrollbars;

{$mode objfpc}{$H+}

interface

uses
  ATSynEdit;

procedure InstallEditorScrollbars(AEditor: TATSynEdit);

implementation

uses
  Classes, Controls, Math, ATSynEdit_Scrollbar, tyControls.ScrollBar;

type
  TEditorScrollbar = class(TATEditorScrollbarBase)
  private
    FBar: TTyScrollBar;
    FLast, FScale, FPosition: Int64;
    procedure BarChanged(Sender: TObject);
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
  FBar := TTyScrollBar.Create(AOwner);
  FBar.Kind := AKind;
  FBar.AutoSize := True;
  FBar.AnimationsEnabled := False;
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

procedure TEditorScrollbar.Update(const AMax, ASmallChange, APageSize,
  APosition: Int64; AIndentCorner: Boolean);
const
  MaxSpan = High(Integer) div 2;
begin
  { ATSynEdit supplies the full extent in pixels. TyControls uses the last
    reachable position as Max and adds PageSize when sizing the thumb. }
  FLast := Max(Int64(0), AMax - APageSize);
  FPosition := EnsureRange(APosition, Int64(0), FLast);
  { Keep pixel precision until the range needs scaling. Leave headroom for
    page steps and round Max up so the last pixel is always reachable. }
  FScale := 1 + Max(AMax, APageSize) div MaxSpan;
  FBar.OnChange := nil;
  try
    FBar.Max := FLast div FScale + Ord(FLast mod FScale <> 0);
    FBar.PageSize := Max(Int64(1), APageSize div FScale);
    FBar.SmallChange := Max(Int64(1), ASmallChange div FScale);
    if FPosition = FLast then
      FBar.Position := FBar.Max
    else
      FBar.Position := FPosition div FScale;
    if FBar.Kind = sbHorizontal then
      FBar.BorderSpacing.Right := IfThen(AIndentCorner, FBar.Height, 0);
  finally
    FBar.OnChange := @BarChanged;
  end;
end;

procedure TEditorScrollbar.BarChanged(Sender: TObject);
begin
  if FBar.Position = FBar.Max then
    FPosition := FLast
  else
    FPosition := FBar.Position * FScale;
  DoChange;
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
