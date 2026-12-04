unit ueditorscrollbars;

{$mode objfpc}{$H+}

interface

uses
  ATSynEdit;

procedure InstallEditorScrollbars(AEditor: TATSynEdit);

implementation

uses
  Classes, Controls, Math, ATSynEdit_Scrollbar, tyControls.ScrollBar;

{$if not declared(TTyScrollEvent)}
  {$fatal TyEditor requires TyControls with Int64 scrollbars (ee65c6f1 or later)}
{$endif}

type
  TEditorScrollbar = class(TATEditorScrollbarBase)
  private
    FBar: TTyScrollBar;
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
  Result := FBar.Position;
end;

procedure TEditorScrollbar.Update(const AMax, ASmallChange, APageSize,
  APosition: Int64; AIndentCorner: Boolean);
begin
  FBar.OnChange := nil;
  try
    { ATSynEdit supplies the full extent in pixels. TyControls uses the last
      reachable position as Max and adds PageSize when sizing the thumb. }
    FBar.Max := Max(Int64(0), AMax - APageSize);
    FBar.PageSize := Max(Int64(1), APageSize);
    FBar.SmallChange := Max(Int64(1), ASmallChange);
    FBar.Position := APosition;
    if FBar.Kind = sbHorizontal then
      FBar.BorderSpacing.Right := IfThen(AIndentCorner, FBar.Height, 0);
  finally
    FBar.OnChange := @BarChanged;
  end;
end;

procedure TEditorScrollbar.BarChanged(Sender: TObject);
begin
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
