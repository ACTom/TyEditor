unit uprintsetupdlg;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics,
  tyControls.Controller, tyControls.Form, tyControls.ScrollBox, tyControls.GroupBox,
  tyControls.ExPanel,
  tyControls.TyLabel, tyControls.CheckBox, tyControls.Button, tyControls.Edit,
  tyControls.SpinEdit, tyControls.ComboBox, tyControls.FontComboBox,
  usettings, utranslation, uprint;

const
  PrintGroupInset = 12;
  PrintPanelStyle = 'border-width: 0; border-radius: 0; padding: 0;';

type
  TPrintTemplateEdits = array[TPrintZone] of TTyEdit;

  { Shared by Page Setup, Preferences and the live preview. Only the preview
    owns per-job options such as the page range and number of copies. }
  TPrintSettingsControls = class(TComponent)
  private
    FPaper, FOrientation, FPreset: TTyComboBox;
    FFont: TTyFontComboBox;
    FSize, FLeft, FTop, FRight, FBottom: TTySpinEdit;
    FNumbers, FWrap, FSelection, FSyntax, FHeader, FFooter: TTyCheckBox;
    FHeaderText, FFooterText: TPrintTemplateEdits;
    FPlaceholders: TTyExPanel;
    FLoading: Boolean;
    FOnChange, FOnTemplates: TNotifyEvent;
    procedure Changed(Sender: TObject);
    procedure TemplateChanged(Sender: TObject);
    procedure BuildPlaceholders(ABox: TTyGroupBox; AWidth: Integer);
    procedure PlaceholdersToggled(Sender: TObject);
    procedure UpdateTemplateHints;
    procedure UpdatePreset;
    procedure UpdateEnabled;
  public
    constructor Create(AParent: TTyScrollBox; AX, AY, AWidth: Integer;
      AHasSelection: Boolean = True);
    procedure Load(ASettings: TAppSettings);
    procedure SaveTo(ASettings: TAppSettings);
    procedure RestoreDefaults;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnTemplates: TNotifyEvent read FOnTemplates write FOnTemplates;
  end;

  TPrintSetupForm = class(TTyForm)
  private
    FSettings: TAppSettings;
    FOptions: TPrintSettingsControls;
    procedure DoOK(Sender: TObject);
    procedure DoCancel(Sender: TObject);
    procedure DoDefaults(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; ASettings: TAppSettings);
    function Execute: Boolean;
  end;

implementation

const
  MarginPresets: array[0..2] of Integer = (15, 10, 25);

constructor TPrintSettingsControls.Create(AParent: TTyScrollBox;
  AX, AY, AWidth: Integer; AHasSelection: Boolean);
const
  RowLabelWidth = 76;
  CellGap = 6;
  MinCenterWidth = 116;
var
  ContentWidth, Col, X2, I, EdgeWidth: Integer;
  Box: TTyGroupBox;
  ZoneX, ZoneWidth: array[TPrintZone] of Integer;
  L: TTyLabel;

  procedure StartGroup(Height: Integer; const ACaption: string);
  begin
    Box := TTyGroupBox.Create(Self);
    Box.Parent := AParent;
    Box.SetBounds(AX, AY, AWidth, Height);
    Box.Caption := ACaption;
    Inc(AY, Height + 8);
  end;

  procedure AddLabel(X, Y, W: Integer; const ACaption: string);
  begin
    L := TTyLabel.Create(Self);
    L.Parent := Box;
    L.SetBounds(PrintGroupInset + X, Y, W, 20);
    L.Caption := ACaption;
  end;

  function Combo(X, Y, W: Integer): TTyComboBox;
  begin
    Result := TTyComboBox.Create(Self);
    Result.Parent := Box;
    Result.SetBounds(PrintGroupInset + X, Y, W, 30);
    Result.OnChange := @Changed;
  end;

  function Spin(X, Y, W, AMin, AMax: Integer): TTySpinEdit;
  begin
    Result := TTySpinEdit.Create(Self);
    Result.Parent := Box;
    Result.SetBounds(PrintGroupInset + X, Y, W, 30);
    Result.MinValue := AMin;
    Result.MaxValue := AMax;
    Result.OnChange := @Changed;
  end;

  function Check(X, Y, W: Integer; const ACaption: string): TTyCheckBox;
  begin
    Result := TTyCheckBox.Create(Self);
    Result.Parent := Box;
    Result.SetBounds(PrintGroupInset + X, Y, W, 24);
    Result.Caption := ACaption;
    Result.OnChange := @Changed;
  end;

  procedure ColumnTitle(Zone: TPrintZone; const ACaption: string);
  begin
    AddLabel(ZoneX[Zone], 18, ZoneWidth[Zone], ACaption);
    L.Alignment := taCenter;
  end;

  procedure TemplateRow(Y: Integer; out Edits: TPrintTemplateEdits);
  var
    Zone: TPrintZone;
  begin
    for Zone := Low(TPrintZone) to High(TPrintZone) do
    begin
      Edits[Zone] := TTyEdit.Create(Self);
      Edits[Zone].Parent := Box;
      Edits[Zone].SetBounds(PrintGroupInset + ZoneX[Zone], Y, ZoneWidth[Zone], 30);
      Edits[Zone].OnChange := @TemplateChanged;
    end;
  end;

begin
  inherited Create(AParent);
  FLoading := True;
  ContentWidth := AWidth - 2 * PrintGroupInset;
  Col := (ContentWidth - 14) div 2;
  X2 := ContentWidth - Col;

  StartGroup(192, Tr('Page layout'));
  AddLabel(0, 18, Col, Tr('Paper size'));
  FPaper := Combo(0, 40, Col);
  FPaper.Items.Add(Tr('Printer default'));
  for I := Low(PrintPapers) to High(PrintPapers) do
    FPaper.Items.Add(PrintPapers[I].Name);
  AddLabel(X2, 18, Col, Tr('Orientation'));
  FOrientation := Combo(X2, 40, Col);
  FOrientation.Items.Add(Tr('Portrait'));
  FOrientation.Items.Add(Tr('Landscape'));

  AddLabel(0, 83, Col, Tr('Margins (mm)'));
  FPreset := Combo(X2, 78, Col);
  FPreset.Items.Add(Tr('Normal'));
  FPreset.Items.Add(Tr('Narrow'));
  FPreset.Items.Add(Tr('Wide'));
  FPreset.Items.Add(Tr('Custom'));
  AddLabel(0, 119, 58, Tr('Top'));
  FTop := Spin(62, 114, Col - 62, 0, 50);
  AddLabel(X2, 119, 58, Tr('Bottom'));
  FBottom := Spin(X2 + 62, 114, Col - 62, 0, 50);
  AddLabel(0, 155, 58, Tr('Left'));
  FLeft := Spin(62, 150, Col - 62, 0, 50);
  AddLabel(X2, 155, 58, Tr('Right'));
  FRight := Spin(X2 + 62, 150, Col - 62, 0, 50);

  StartGroup(138, Tr('Text options'));
  AddLabel(0, 18, ContentWidth - 110, Tr('Font family'));
  FFont := TTyFontComboBox.Create(Self);
  FFont.Parent := Box;
  FFont.SetBounds(PrintGroupInset, 40, ContentWidth - 110, 30);
  FFont.FixedPitchOnly := False;
  FFont.OnChange := @Changed;
  AddLabel(ContentWidth - 96, 18, 96, Tr('Font size'));
  FSize := Spin(ContentWidth - 96, 40, 96, 6, 48);

  FNumbers := Check(0, 76, Col, Tr('Line numbers'));
  FWrap := Check(X2, 76, Col, Tr('Wrap long lines'));
  FSyntax := Check(0, 103, Col, Tr('Highlight syntax'));
  FSelection := Check(X2, 103, Col, Tr('Selection only'));
  FSelection.Enabled := AHasSelection;

  StartGroup(154, Tr('Header and footer'));
  { Reserve space for the localized page-count hint in the narrow sidebar. }
  EdgeWidth := (ContentWidth - RowLabelWidth - 2 * CellGap) div 3;
  if EdgeWidth < MinCenterWidth then
    EdgeWidth := (ContentWidth - RowLabelWidth - 2 * CellGap - MinCenterWidth) div 2;
  ZoneX[pzLeft] := RowLabelWidth;
  ZoneX[pzCenter] := RowLabelWidth + EdgeWidth + CellGap;
  ZoneX[pzRight] := ContentWidth - EdgeWidth;
  ZoneWidth[pzLeft] := EdgeWidth;
  ZoneWidth[pzCenter] := ZoneX[pzRight] - ZoneX[pzCenter] - CellGap;
  ZoneWidth[pzRight] := EdgeWidth;
  ColumnTitle(pzLeft, Tr('Left'));
  ColumnTitle(pzCenter, Tr('Center'));
  ColumnTitle(pzRight, Tr('Right'));
  FHeader := Check(0, 43, RowLabelWidth, Tr('Header'));
  TemplateRow(40, FHeaderText);
  FFooter := Check(0, 79, RowLabelWidth, Tr('Footer'));
  TemplateRow(76, FFooterText);
  BuildPlaceholders(Box, ContentWidth);
  FLoading := False;
end;

procedure TPrintSettingsControls.BuildPlaceholders(ABox: TTyGroupBox; AWidth: Integer);
const
  HeaderHeight = 30;
  RowHeight = 22;
  Rows = 7;

  procedure AddField(Col, Row: Integer; const ACode, ADescription: string);
  var
    X, Y: Integer;
    L: TTyLabel;
  begin
    X := 10 + Col * (AWidth div 2);
    Y := HeaderHeight + 4 + Row * RowHeight;
    L := TTyLabel.Create(Self);
    L.Parent := FPlaceholders;
    L.SetBounds(X, Y, 28, RowHeight);
    L.Font.Style := [fsBold];
    L.Caption := ACode;
    L := TTyLabel.Create(Self);
    L.Parent := FPlaceholders;
    L.SetBounds(X + 30, Y, AWidth div 2 - 44, RowHeight);
    L.Caption := ADescription;
  end;

begin
  FPlaceholders := TTyExPanel.Create(Self);
  FPlaceholders.Parent := ABox;
  FPlaceholders.SetBounds(PrintGroupInset, 114, AWidth, HeaderHeight + Rows * RowHeight + 12);
  FPlaceholders.Caption := Tr('Placeholders');
  FPlaceholders.HeaderHeight := HeaderHeight;
  FPlaceholders.TabStop := True;
  FPlaceholders.AnimationDuration := 0;
  AddField(0, 0, '%f', Tr('File name'));
  AddField(0, 1, '%F', Tr('Full file path'));
  AddField(0, 2, '%D', Tr('Directory'));
  AddField(0, 3, '%b', Tr('Name without ext.'));
  AddField(0, 4, '%e', Tr('Extension'));
  AddField(0, 5, '%c', Tr('Encoding'));
  AddField(0, 6, '%l', Tr('Language'));
  AddField(1, 0, '%p', Tr('Page number'));
  AddField(1, 1, '%n', Tr('Total pages'));
  AddField(1, 2, '%d', Tr('Date'));
  AddField(1, 3, '%t', Tr('Time'));
  AddField(1, 4, '%L', Tr('Document lines'));
  AddField(1, 5, '%r', Tr('Line ending'));
  AddField(1, 6, '%%', Tr('Percent sign'));
  FPlaceholders.Collapsed := True;
  FPlaceholders.OnExpand := @PlaceholdersToggled;
  FPlaceholders.OnCollapse := @PlaceholdersToggled;
end;

procedure TPrintSettingsControls.PlaceholdersToggled(Sender: TObject);
var
  Box: TWinControl;
begin
  Box := FPlaceholders.Parent;
  Box.Height := FPlaceholders.Top + FPlaceholders.Height + 10;
  TTyScrollBox(Owner).ScrollInView(Box);
end;

procedure TPrintSettingsControls.UpdatePreset;
var
  I: Integer;
begin
  if (FLeft.Value = FRight.Value) and (FLeft.Value = FTop.Value) and
    (FLeft.Value = FBottom.Value) then
    for I := Low(MarginPresets) to High(MarginPresets) do
      if FLeft.Value = MarginPresets[I] then
      begin
        FPreset.ItemIndex := I;
        Exit;
      end;
  FPreset.ItemIndex := Length(MarginPresets);
end;

procedure TPrintSettingsControls.UpdateEnabled;
var
  Zone: TPrintZone;
begin
  for Zone := Low(TPrintZone) to High(TPrintZone) do
  begin
    FHeaderText[Zone].Enabled := FHeader.Checked;
    FFooterText[Zone].Enabled := FFooter.Checked;
  end;
end;

procedure TPrintSettingsControls.UpdateTemplateHints;
begin
  if (FHeaderText[pzCenter].Text = '') and (FHeaderText[pzRight].Text = '') then
    FHeaderText[pzLeft].TextHint := '%f'
  else
    FHeaderText[pzLeft].TextHint := '';
  if (FFooterText[pzLeft].Text = '') and (FFooterText[pzRight].Text = '') then
    FFooterText[pzCenter].TextHint := Tr('Page %p of %n')
  else
    FFooterText[pzCenter].TextHint := '';
end;

procedure TPrintSettingsControls.TemplateChanged(Sender: TObject);
begin
  if FLoading then Exit;
  UpdateTemplateHints;
  if Assigned(FOnTemplates) then FOnTemplates(Self);
end;

procedure TPrintSettingsControls.Changed(Sender: TObject);
var
  V: Integer;
begin
  if FLoading then Exit;
  FLoading := True;
  try
    if Sender = FPreset then
    begin
      if (FPreset.ItemIndex < 0) or (FPreset.ItemIndex > High(MarginPresets)) then Exit;
      V := MarginPresets[FPreset.ItemIndex];
      FTop.Value := V;
      FBottom.Value := V;
      FLeft.Value := V;
      FRight.Value := V;
    end
    else if (Sender = FLeft) or (Sender = FRight) or (Sender = FTop) or
      (Sender = FBottom) then UpdatePreset;
    UpdateEnabled;
  finally
    FLoading := False;
  end;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TPrintSettingsControls.Load(ASettings: TAppSettings);
var
  I: Integer;
  Zone: TPrintZone;
begin
  FLoading := True;
  try
    I := FPaper.Items.IndexOf(ASettings.PrintPaperSize);
    if I < 0 then I := 0;
    FPaper.ItemIndex := I;
    FOrientation.ItemIndex := Ord(ASettings.PrintLandscape);
    FFont.SelectedFont := ASettings.PrintFontName;
    FSize.Value := ASettings.PrintFontSize;
    FNumbers.Checked := ASettings.PrintLineNumbers;
    FWrap.Checked := ASettings.PrintWrapLines;
    FSelection.Checked := ASettings.PrintSelectionOnly and FSelection.Enabled;
    FSyntax.Checked := ASettings.PrintSyntaxHighlighting;
    FHeader.Checked := ASettings.PrintHeader;
    FFooter.Checked := ASettings.PrintFooter;
    for Zone := Low(TPrintZone) to High(TPrintZone) do
    begin
      FHeaderText[Zone].Text := ASettings.PrintHeaderText[Zone];
      FFooterText[Zone].Text := ASettings.PrintFooterText[Zone];
    end;
    UpdateTemplateHints;
    FLeft.Value := ASettings.PrintMarginLeft;
    FTop.Value := ASettings.PrintMarginTop;
    FRight.Value := ASettings.PrintMarginRight;
    FBottom.Value := ASettings.PrintMarginBottom;
    UpdatePreset;
    UpdateEnabled;
  finally
    FLoading := False;
  end;
end;

procedure TPrintSettingsControls.SaveTo(ASettings: TAppSettings);
var
  Zone: TPrintZone;
begin
  if FPaper.ItemIndex > 0 then
    ASettings.PrintPaperSize := PrintPapers[FPaper.ItemIndex - 1].Name
  else
    ASettings.PrintPaperSize := '';
  ASettings.PrintLandscape := FOrientation.ItemIndex = 1;
  if FFont.SelectedFont <> '' then ASettings.PrintFontName := FFont.SelectedFont;
  ASettings.PrintFontSize := FSize.Value;
  ASettings.PrintLineNumbers := FNumbers.Checked;
  ASettings.PrintWrapLines := FWrap.Checked;
  if FSelection.Enabled then ASettings.PrintSelectionOnly := FSelection.Checked;
  ASettings.PrintSyntaxHighlighting := FSyntax.Checked;
  ASettings.PrintHeader := FHeader.Checked;
  ASettings.PrintFooter := FFooter.Checked;
  for Zone := Low(TPrintZone) to High(TPrintZone) do
  begin
    ASettings.PrintHeaderText[Zone] := FHeaderText[Zone].Text;
    ASettings.PrintFooterText[Zone] := FFooterText[Zone].Text;
  end;
  ASettings.PrintMarginLeft := FLeft.Value;
  ASettings.PrintMarginTop := FTop.Value;
  ASettings.PrintMarginRight := FRight.Value;
  ASettings.PrintMarginBottom := FBottom.Value;
end;

procedure TPrintSettingsControls.RestoreDefaults;
var
  Defaults: TAppSettings;
begin
  Defaults := TAppSettings.Create;
  try
    Load(Defaults);
  finally
    Defaults.Free;
  end;
end;

constructor TPrintSetupForm.Create(AOwner: TComponent; ASettings: TAppSettings);
var
  Surface: TTyFormSurface;
  Title: TTyTitleBar;
  Scroll: TTyScrollBox;

  procedure AddButton(X, W: Integer; const ACaption: string; AClick: TNotifyEvent);
  var
    B: TTyButton;
  begin
    B := TTyButton.Create(Self);
    B.Parent := Surface;
    B.SetBounds(X, 576, W, 32);
    B.Caption := ACaption;
    B.OnClick := AClick;
  end;

begin
  RequireDerivedFormResource := False;
  inherited Create(AOwner);
  if (Application.MainForm <> nil) and
     (Application.MainForm.FormStyle = fsStayOnTop) then
    FormStyle := fsStayOnTop;
  FSettings := ASettings;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  SetBounds(0, 0, 460, 628);
  Caption := Tr('Page Setup');
  Controller := TyDefaultController;
  Surface := TTyFormSurface.Create(Self);
  Surface.Parent := Self;
  Surface.Align := alClient;
  Title := TTyTitleBar.Create(Self);
  Title.Parent := Surface;
  Title.Align := alTop;
  Title.Caption := Caption;
  Title.ShowIcon := True;
  Title.TitleAlignment := taCenter;
  Scroll := TTyScrollBox.Create(Self);
  Scroll.Parent := Surface;
  Scroll.SetBounds(0, 44, 460, 522);
  Scroll.StyleOverride := PrintPanelStyle;
  FOptions := TPrintSettingsControls.Create(Scroll, 16, 6, 428);
  FOptions.Load(FSettings);
  AddButton(24, 148, Tr('Restore Defaults'), @DoDefaults);
  AddButton(246, 90, Tr('OK'), @DoOK);
  AddButton(346, 90, Tr('Cancel'), @DoCancel);
  ApplyChromeTheme(TyDefaultController);
end;

procedure TPrintSetupForm.DoDefaults(Sender: TObject);
begin
  FOptions.RestoreDefaults;
end;

procedure TPrintSetupForm.DoOK(Sender: TObject);
begin
  FOptions.SaveTo(FSettings);
  FSettings.Save;
  ModalResult := mrOk;
end;

procedure TPrintSetupForm.DoCancel(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TPrintSetupForm.Execute: Boolean;
begin
  Result := ShowModal = mrOk;
end;

end.
