unit usyntaxadapter;

{$mode objfpc}{$H+}

interface

uses
  Graphics, ATSynEdit_Adapter_EControl, ATSynEdit_LineParts;

type
  TEditorSyntaxAdapter = class(TATAdapterEControl)
  private
    function HasBufferedLine(ALine: Integer): Boolean;
  public
    procedure OnEditorCalcHilite(Sender: TObject; var AParts: TATLineParts;
      ALineIndex, ACharIndex, ALineLen: Integer; var AColorAfterEol: TColor;
      AMainText: Boolean); override;
    procedure OnEditorCalcPosColor(Sender: TObject; AX, AY: Integer;
      var AColor: TColor; AMainText: Boolean); override;
    procedure OnEditorCalcPosForeground(Sender: TObject; AX, AY: Integer;
      var AColor: TColor; var AFontStyles: TFontStyles); override;
  end;

implementation

function TEditorSyntaxAdapter.HasBufferedLine(ALine: Integer): Boolean;
begin
  { EControl fills its line offsets asynchronously. The final offset marks EOF. }
  Result := Assigned(AnClient) and (ALine >= 0) and (ALine < AnClient.Buffer.Count - 1);
end;

procedure TEditorSyntaxAdapter.OnEditorCalcHilite(Sender: TObject;
  var AParts: TATLineParts; ALineIndex, ACharIndex, ALineLen: Integer;
  var AColorAfterEol: TColor; AMainText: Boolean);
begin
  if HasBufferedLine(ALineIndex) then
    inherited;
end;

procedure TEditorSyntaxAdapter.OnEditorCalcPosColor(Sender: TObject; AX, AY: Integer;
  var AColor: TColor; AMainText: Boolean);
begin
  if HasBufferedLine(AY) then
    inherited;
end;

procedure TEditorSyntaxAdapter.OnEditorCalcPosForeground(Sender: TObject; AX, AY: Integer;
  var AColor: TColor; var AFontStyles: TFontStyles);
begin
  if HasBufferedLine(AY) then
    inherited
  else
  begin
    AColor := clNone;
    AFontStyles := [];
  end;
end;

end.
