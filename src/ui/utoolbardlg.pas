unit utoolbardlg;

{$mode objfpc}{$H+}

{ 工具栏自定义对话框：支持筛选添加内置命令、移除按钮、在任意位置插入/删除分隔线、
  通过按钮或鼠标拖拽调整顺序，并在底部实时预览工具栏排布效果。 }

interface

uses
  Classes, SysUtils, Types, Math, Forms, Controls, Graphics, ImgList, LCLType, LazUTF8,
  tyControls.Controller, tyControls.Form, tyControls.Panel, tyControls.ListView,
  tyControls.TyLabel, tyControls.Edit, tyControls.Button, tyControls.ComboBox,
  usettings, utoolbar, utoolbaricons, utoolbarview, utranslation;

type
  TToolbarCustomizeForm = class(TTyForm)
  private
    FSettings: TAppSettings;
    FCatalog: TToolbarCommandInfoArray;
    FIconPack: TToolbarIconPack;
    FImages: TCustomImageList;
    FDraft: TStringList;
    FGroupMap: TStringList;
    FGroupCollapsed: TStringList;

    FSurface: TTyFormSurface;
    FTitle: TTyTitleBar;
    FAvailLabel, FCurLabel, FCurHint, FDisplayLabel, FIconSizeLabel, FPreviewLabel: TTyLabel;
    FFilter: TTyEdit;
    FDisplayCombo, FIconSizeCombo: TTyComboBox;
    FAvailList, FCurList: TTyListView;
    FBtnAdd, FBtnRemove, FBtnSep: TTyButton;
    FBtnTop, FBtnUp, FBtnDown, FBtnBottom: TTyButton;
    FPreviewHost: TTyPanel;
    FPreview: TToolbarView;
    FBtnReset, FBtnClear, FBtnOK, FBtnCancel: TTyButton;

    FDragActive: Boolean;
    FDragPending: Boolean;
    FDragIndex: Integer;
    FDragStart: TPoint;

    procedure BuildUI;
    procedure LayoutControls;
    procedure DoFormResize(Sender: TObject);
    function EnsureGroup(const AName: string): Integer;
    procedure RefreshAvailable(APreferIndex: Integer = -1);
    procedure RefreshCurrent(ASelectIndex: Integer = -1);
    procedure RefreshPreview;
    procedure UpdateButtons;
    function SelectedAvailableID: string;
    function CurrentDisplayID: string;
    function CurrentIconSize: Integer;
    procedure SelectAppearance(const ADisplay: string; AIconSize: Integer);
    procedure DoAppearanceChange(Sender: TObject);

    procedure DoFilterChange(Sender: TObject);
    procedure DoAvailSelect(Sender: TObject);
    procedure DoCurSelect(Sender: TObject);
    procedure DoListKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure DoCurKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure DoCurMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DoCurMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DoCurMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DoAdd(Sender: TObject);
    procedure DoRemove(Sender: TObject);
    procedure DoAddSeparator(Sender: TObject);
    procedure DoMoveTop(Sender: TObject);
    procedure DoMoveUp(Sender: TObject);
    procedure DoMoveDown(Sender: TObject);
    procedure DoMoveBottom(Sender: TObject);
    procedure DoRestoreDefaults(Sender: TObject);
    procedure DoClear(Sender: TObject);
    procedure DoOK(Sender: TObject);
    procedure DoCancel(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; ASettings: TAppSettings;
      const ACatalog: TToolbarCommandInfoArray); reintroduce;
    destructor Destroy; override;
    function Execute: Boolean;
  end;

implementation

const
  DragThresholdPx = 6;
  DisplayIDs: array[0..3] of string = (
    ToolbarDisplayIcon,
    ToolbarDisplayText,
    ToolbarDisplayTextBeside,
    ToolbarDisplayTextUnder
  );

constructor TToolbarCustomizeForm.Create(AOwner: TComponent;
  ASettings: TAppSettings; const ACatalog: TToolbarCommandInfoArray);
begin
  RequireDerivedFormResource := False;
  inherited Create(AOwner);
  if (Application.MainForm <> nil) and
     (Application.MainForm.FormStyle = fsStayOnTop) then
    FormStyle := fsStayOnTop;

  FSettings := ASettings;
  FCatalog := ACatalog;
  FIconPack := FindToolbarIconPack(FSettings.ToolbarIconSet);
  if FIconPack <> nil then
    FImages := FIconPack.CreateImageList(Self, DefaultToolbarIconSize);

  FDraft := TStringList.Create;
  ResolveToolbarItems(FSettings.ToolbarCustomized, FSettings.ToolbarItems, FDraft);
  FGroupMap := TStringList.Create;
  FGroupCollapsed := TStringList.Create;

  BorderIcons := [biSystemMenu, biMaximize];
  Position := poScreenCenter;
  SetBounds(0, 0, 860, 600);
  Constraints.MinWidth := 740;
  Constraints.MinHeight := 520;
  Resizable := True;
  Caption := Tr('Customize Toolbar');
  Controller := TyDefaultController;

  BuildUI;
  SelectAppearance(FSettings.ToolbarDisplay, FSettings.ToolbarIconSize);
  ApplyChromeTheme(TyDefaultController);
  OnResize := @DoFormResize;
  LayoutControls;

  RefreshAvailable(0);
  if FDraft.Count > 0 then
    RefreshCurrent(0)
  else
    RefreshCurrent(-1);
  RefreshPreview;
  UpdateButtons;
end;

destructor TToolbarCustomizeForm.Destroy;
begin
  if FAvailList <> nil then
    FAvailList.SmallImages := nil;
  if FCurList <> nil then
    FCurList.SmallImages := nil;
  FreeAndNil(FImages);
  FreeAndNil(FDraft);
  FreeAndNil(FGroupMap);
  FreeAndNil(FGroupCollapsed);
  inherited Destroy;
end;

procedure TToolbarCustomizeForm.BuildUI;
var
  i: Integer;
begin
  FSurface := TTyFormSurface.Create(Self);
  FSurface.Parent := Self;
  FSurface.Align := alClient;

  FTitle := TTyTitleBar.Create(Self);
  FTitle.Parent := FSurface;
  FTitle.Align := alTop;
  FTitle.Caption := Tr('Customize Toolbar');
  FTitle.ShowIcon := True;
  FTitle.TitleAlignment := taCenter;

  FAvailLabel := TTyLabel.Create(Self);
  FAvailLabel.Parent := FSurface;
  FAvailLabel.Caption := Tr('Available buttons:');

  FFilter := TTyEdit.Create(Self);
  FFilter.Parent := FSurface;
  FFilter.TextHint := Tr('Filter commands...');
  FFilter.OnChange := @DoFilterChange;

  FAvailList := TTyListView.Create(Self);
  FAvailList.Parent := FSurface;
  FAvailList.ShowColumnHeaders := False;
  FAvailList.RowSelect := True;
  FAvailList.ReadOnly := True;
  FAvailList.GroupView := True;
  FAvailList.SmallImages := FImages;
  FAvailList.Columns.Add;
  FAvailList.OnClick := @DoAvailSelect;
  FAvailList.OnKeyUp := @DoListKeyUp;
  FAvailList.OnDblClick := @DoAdd;

  FBtnAdd := TTyButton.Create(Self);
  FBtnAdd.Parent := FSurface;
  FBtnAdd.Caption := Tr('Add ->');
  FBtnAdd.OnClick := @DoAdd;

  FBtnRemove := TTyButton.Create(Self);
  FBtnRemove.Parent := FSurface;
  FBtnRemove.Caption := Tr('<- Remove');
  FBtnRemove.OnClick := @DoRemove;

  FBtnSep := TTyButton.Create(Self);
  FBtnSep.Parent := FSurface;
  FBtnSep.Caption := Tr('Add Separator');
  FBtnSep.OnClick := @DoAddSeparator;

  FCurLabel := TTyLabel.Create(Self);
  FCurLabel.Parent := FSurface;
  FCurLabel.Caption := Tr('Current toolbar:');

  FCurHint := TTyLabel.Create(Self);
  FCurHint.Parent := FSurface;
  FCurHint.Caption := Tr('Drag items or use the buttons to reorder.');

  FCurList := TTyListView.Create(Self);
  FCurList.Parent := FSurface;
  FCurList.ShowColumnHeaders := False;
  FCurList.RowSelect := True;
  FCurList.ReadOnly := True;
  FCurList.GroupView := False;
  FCurList.SmallImages := FImages;
  FCurList.Columns.Add;
  FCurList.OnClick := @DoCurSelect;
  FCurList.OnKeyUp := @DoListKeyUp;
  FCurList.OnDblClick := @DoRemove;
  FCurList.OnKeyDown := @DoCurKeyDown;
  FCurList.OnMouseDown := @DoCurMouseDown;
  FCurList.OnMouseMove := @DoCurMouseMove;
  FCurList.OnMouseUp := @DoCurMouseUp;

  FBtnTop := TTyButton.Create(Self);
  FBtnTop.Parent := FSurface;
  FBtnTop.Caption := Tr('Move Top');
  FBtnTop.OnClick := @DoMoveTop;

  FBtnUp := TTyButton.Create(Self);
  FBtnUp.Parent := FSurface;
  FBtnUp.Caption := Tr('Move Up');
  FBtnUp.OnClick := @DoMoveUp;

  FBtnDown := TTyButton.Create(Self);
  FBtnDown.Parent := FSurface;
  FBtnDown.Caption := Tr('Move Down');
  FBtnDown.OnClick := @DoMoveDown;

  FBtnBottom := TTyButton.Create(Self);
  FBtnBottom.Parent := FSurface;
  FBtnBottom.Caption := Tr('Move Bottom');
  FBtnBottom.OnClick := @DoMoveBottom;

  FDisplayLabel := TTyLabel.Create(Self);
  FDisplayLabel.Parent := FSurface;
  FDisplayLabel.Caption := Tr('Toolbar display:');

  FDisplayCombo := TTyComboBox.Create(Self);
  FDisplayCombo.Parent := FSurface;
  FDisplayCombo.Items.Add(Tr('Icons only'));
  FDisplayCombo.Items.Add(Tr('Text only'));
  FDisplayCombo.Items.Add(Tr('Text beside icons'));
  FDisplayCombo.Items.Add(Tr('Text under icons'));
  FDisplayCombo.OnChange := @DoAppearanceChange;

  FIconSizeLabel := TTyLabel.Create(Self);
  FIconSizeLabel.Parent := FSurface;
  FIconSizeLabel.Caption := Tr('Toolbar icon size:');

  FIconSizeCombo := TTyComboBox.Create(Self);
  FIconSizeCombo.Parent := FSurface;
  for i := 0 to High(ToolbarIconSizes) do
    FIconSizeCombo.Items.Add(Format('%d px', [ToolbarIconSizes[i]]));
  FIconSizeCombo.OnChange := @DoAppearanceChange;

  FPreviewLabel := TTyLabel.Create(Self);
  FPreviewLabel.Parent := FSurface;
  FPreviewLabel.Caption := Tr('Preview:');

  FPreviewHost := TTyPanel.Create(Self);
  FPreviewHost.Parent := FSurface;
  FPreview := TToolbarView.Create(Self, FPreviewHost, True);

  FBtnReset := TTyButton.Create(Self);
  FBtnReset.Parent := FSurface;
  FBtnReset.Caption := Tr('Restore Defaults');
  FBtnReset.OnClick := @DoRestoreDefaults;

  FBtnClear := TTyButton.Create(Self);
  FBtnClear.Parent := FSurface;
  FBtnClear.Caption := Tr('Clear');
  FBtnClear.OnClick := @DoClear;

  FBtnOK := TTyButton.Create(Self);
  FBtnOK.Parent := FSurface;
  FBtnOK.Caption := Tr('OK');
  FBtnOK.OnClick := @DoOK;

  FBtnCancel := TTyButton.Create(Self);
  FBtnCancel.Parent := FSurface;
  FBtnCancel.Caption := Tr('Cancel');
  FBtnCancel.OnClick := @DoCancel;
end;

procedure TToolbarCustomizeForm.LayoutControls;
const
  Pad = 16;
  Gap = 12;
  MidW = 120;
  MoveW = 100;
  BtnH = 32;
  BtnGap = 8;
  OptH = 30;
var
  W, H, TopY, BottomY, PreviewH, PreviewTop, OptY, ListTop, ListH: Integer;
  AvailW, CurW, MidX, CurX, MoveX, MidY, MoveY: Integer;
begin
  if FSurface = nil then Exit;
  W := FSurface.ClientWidth;
  H := FSurface.ClientHeight;
  TopY := FTitle.Height + 12;
  BottomY := H - Pad - BtnH;
  PreviewH := Max(38, ToolbarRecommendedButtonHeight(CurrentDisplayID, CurrentIconSize) + 10);
  if (FPreview <> nil) and (FPreview.Bar <> nil) and (FPreview.Bar.Height + 2 > PreviewH) then
    PreviewH := FPreview.Bar.Height + 2;
  PreviewTop := BottomY - 14 - PreviewH;
  OptY := PreviewTop - 24 - 10 - OptH;
  ListTop := TopY + 24 + 6 + 30 + 8;
  ListH := Max(120, OptY - 12 - ListTop);

  AvailW := Max(180, (W - Pad * 2 - MidW - MoveW - Gap * 3) div 2);
  CurW := Max(180, W - Pad * 2 - AvailW - MidW - MoveW - Gap * 3);
  MidX := Pad + AvailW + Gap;
  CurX := MidX + MidW + Gap;
  MoveX := CurX + CurW + Gap;

  FAvailLabel.SetBounds(Pad, TopY, AvailW, 22);
  FFilter.SetBounds(Pad, TopY + 26, AvailW, 30);
  FAvailList.SetBounds(Pad, ListTop, AvailW, ListH);
  if FAvailList.Columns.Count > 0 then
    FAvailList.Columns[0].Width := Max(120, AvailW - 22);

  MidY := ListTop + Max(0, (ListH - (BtnH * 3 + BtnGap * 2)) div 2);
  FBtnAdd.SetBounds(MidX, MidY, MidW, BtnH);
  FBtnRemove.SetBounds(MidX, MidY + BtnH + BtnGap, MidW, BtnH);
  FBtnSep.SetBounds(MidX, MidY + (BtnH + BtnGap) * 2, MidW, BtnH);

  FCurLabel.SetBounds(CurX, TopY, CurW, 22);
  FCurHint.SetBounds(CurX, TopY + 30, CurW, 22);
  FCurList.SetBounds(CurX, ListTop, CurW, ListH);
  if FCurList.Columns.Count > 0 then
    FCurList.Columns[0].Width := Max(120, CurW - 22);

  MoveY := ListTop + Max(0, (ListH - (BtnH * 4 + BtnGap * 3)) div 2);
  FBtnTop.SetBounds(MoveX, MoveY, MoveW, BtnH);
  FBtnUp.SetBounds(MoveX, MoveY + BtnH + BtnGap, MoveW, BtnH);
  FBtnDown.SetBounds(MoveX, MoveY + (BtnH + BtnGap) * 2, MoveW, BtnH);
  FBtnBottom.SetBounds(MoveX, MoveY + (BtnH + BtnGap) * 3, MoveW, BtnH);

  FDisplayLabel.SetBounds(Pad, OptY + 4, 118, 22);
  FDisplayCombo.SetBounds(Pad + 122, OptY, 176, OptH);
  FIconSizeLabel.SetBounds(Pad + 320, OptY + 4, 124, 22);
  FIconSizeCombo.SetBounds(Pad + 448, OptY, 104, OptH);

  FPreviewLabel.SetBounds(Pad, PreviewTop - 22, W - Pad * 2, 20);
  FPreviewHost.SetBounds(Pad, PreviewTop, W - Pad * 2, PreviewH);

  FBtnReset.SetBounds(Pad, BottomY, 140, BtnH);
  FBtnClear.SetBounds(Pad + 150, BottomY, 96, BtnH);
  FBtnOK.SetBounds(W - Pad - 196, BottomY, 92, BtnH);
  FBtnCancel.SetBounds(W - Pad - 94, BottomY, 94, BtnH);
end;

procedure TToolbarCustomizeForm.DoFormResize(Sender: TObject);
begin
  LayoutControls;
end;

function TToolbarCustomizeForm.EnsureGroup(const AName: string): Integer;
var
  Idx: Integer;
  G: TTyListGroup;
begin
  Idx := FGroupMap.IndexOf(AName);
  if Idx >= 0 then
    Exit(PtrInt(FGroupMap.Objects[Idx]));
  G := FAvailList.Groups.Add;
  G.Caption := AName;
  Idx := FGroupCollapsed.IndexOf(AName);
  G.Collapsed := (Idx >= 0) and (FGroupCollapsed.Objects[Idx] <> nil);
  Idx := FAvailList.Groups.Count - 1;
  FGroupMap.AddObject(AName, TObject(PtrInt(Idx)));
  Result := Idx;
end;

procedure TToolbarCustomizeForm.RefreshAvailable(APreferIndex: Integer);
var
  i, GroupIdx: Integer;
  FilterText: string;
  It: TTyListItem;
begin
  for i := 0 to FAvailList.Groups.Count - 1 do
  begin
    GroupIdx := FGroupCollapsed.IndexOf(FAvailList.Groups[i].Caption);
    if GroupIdx < 0 then
      FGroupCollapsed.AddObject(FAvailList.Groups[i].Caption,
        TObject(PtrInt(Ord(FAvailList.Groups[i].Collapsed))))
    else
      FGroupCollapsed.Objects[GroupIdx] :=
        TObject(PtrInt(Ord(FAvailList.Groups[i].Collapsed)));
  end;

  FAvailList.Items.Clear;
  FAvailList.Groups.Clear;
  FGroupMap.Clear;

  FilterText := UTF8LowerCase(Trim(FFilter.Text));
  for i := 0 to High(FCatalog) do
  begin
    if FDraft.IndexOf(FCatalog[i].ID) >= 0 then
      Continue;
    if (FilterText <> '') and
       (Pos(FilterText, UTF8LowerCase(FCatalog[i].Caption)) = 0) and
       (Pos(FilterText, UTF8LowerCase(FCatalog[i].Group)) = 0) then
      Continue;
    GroupIdx := EnsureGroup(FCatalog[i].Group);
    It := FAvailList.Items.Add;
    It.Data := TObject(PtrInt(i));
    It.GroupIndex := GroupIdx;
    It.Caption := FCatalog[i].Caption;
    if FIconPack <> nil then
      It.ImageName := FIconPack.ImageNameForCommand(FCatalog[i].Command);
  end;

  if FAvailList.Items.Count = 0 then
    FAvailList.ItemIndex := -1
  else if APreferIndex >= 0 then
    FAvailList.ItemIndex := Min(APreferIndex, FAvailList.Items.Count - 1)
  else
    FAvailList.ItemIndex := 0;
end;

procedure TToolbarCustomizeForm.RefreshCurrent(ASelectIndex: Integer);
var
  i: Integer;
  ItemID: string;
  Info: TToolbarCommandInfo;
  It: TTyListItem;
begin
  FCurList.Items.Clear;
  for i := 0 to FDraft.Count - 1 do
  begin
    ItemID := FDraft[i];
    It := FCurList.Items.Add;
    if IsToolbarSeparator(ItemID) then
    begin
      It.Caption := Tr('--- Separator ---');
      It.ImageName := '';
    end
    else if FindToolbarCommandInfoByID(FCatalog, ItemID, Info) then
    begin
      It.Caption := Info.Caption;
      if FIconPack <> nil then
        It.ImageName := FIconPack.ImageNameForCommand(Info.Command);
    end
    else
    begin
      It.Caption := ItemID;
      It.ImageName := '';
    end;
  end;

  if (ASelectIndex >= 0) and (ASelectIndex < FCurList.Items.Count) then
    FCurList.ItemIndex := ASelectIndex
  else
    FCurList.ItemIndex := -1;
end;

procedure TToolbarCustomizeForm.RefreshPreview;
begin
  if FPreview <> nil then
  begin
    FPreview.Rebuild(FDraft, FCatalog, FSettings.ToolbarIconSet,
      CurrentDisplayID, CurrentIconSize);
    LayoutControls;
  end;
end;

procedure TToolbarCustomizeForm.UpdateButtons;
var
  HasAvail, HasCur: Boolean;
  CurIdx: Integer;
begin
  HasAvail := SelectedAvailableID <> '';
  CurIdx := FCurList.ItemIndex;
  HasCur := (CurIdx >= 0) and (CurIdx < FDraft.Count);

  FBtnAdd.Enabled := HasAvail;
  FBtnRemove.Enabled := HasCur;
  FBtnTop.Enabled := HasCur and (CurIdx > 0);
  FBtnUp.Enabled := HasCur and (CurIdx > 0);
  FBtnDown.Enabled := HasCur and (CurIdx < FDraft.Count - 1);
  FBtnBottom.Enabled := HasCur and (CurIdx < FDraft.Count - 1);
  FBtnClear.Enabled := FDraft.Count > 0;
  FBtnReset.Enabled := (not MatchesDefaultToolbarItems(FDraft)) or
    (CurrentDisplayID <> DefaultToolbarDisplay) or
    (CurrentIconSize <> DefaultToolbarIconSize);
  if FIconSizeCombo <> nil then
    FIconSizeCombo.Enabled := CurrentDisplayID <> ToolbarDisplayText;
end;

function TToolbarCustomizeForm.CurrentDisplayID: string;
var
  Idx: Integer;
begin
  if FDisplayCombo <> nil then
    Idx := FDisplayCombo.ItemIndex
  else
    Idx := 0;
  if (Idx >= Low(DisplayIDs)) and (Idx <= High(DisplayIDs)) then
    Result := DisplayIDs[Idx]
  else
    Result := DefaultToolbarDisplay;
end;

function TToolbarCustomizeForm.CurrentIconSize: Integer;
var
  Idx: Integer;
begin
  if FIconSizeCombo <> nil then
    Idx := FIconSizeCombo.ItemIndex
  else
    Idx := 0;
  if (Idx >= Low(ToolbarIconSizes)) and (Idx <= High(ToolbarIconSizes)) then
    Result := ToolbarIconSizes[Idx]
  else
    Result := DefaultToolbarIconSize;
end;

procedure TToolbarCustomizeForm.SelectAppearance(const ADisplay: string;
  AIconSize: Integer);
var
  Mode: string;
  SizePx, i: Integer;
begin
  Mode := NormalizeToolbarDisplay(ADisplay);
  SizePx := NormalizeToolbarIconSize(AIconSize);
  FDisplayCombo.ItemIndex := 0;
  for i := Low(DisplayIDs) to High(DisplayIDs) do
    if DisplayIDs[i] = Mode then
    begin
      FDisplayCombo.ItemIndex := i;
      Break;
    end;
  FIconSizeCombo.ItemIndex := 0;
  for i := Low(ToolbarIconSizes) to High(ToolbarIconSizes) do
    if ToolbarIconSizes[i] = SizePx then
    begin
      FIconSizeCombo.ItemIndex := i;
      Break;
    end;
end;

procedure TToolbarCustomizeForm.DoAppearanceChange(Sender: TObject);
begin
  RefreshPreview;
  UpdateButtons;
end;

function TToolbarCustomizeForm.SelectedAvailableID: string;
var
  Idx, CatIdx: Integer;
begin
  Result := '';
  Idx := FAvailList.ItemIndex;
  if (Idx < 0) or (Idx >= FAvailList.Items.Count) then Exit;
  CatIdx := PtrInt(FAvailList.Items[Idx].Data);
  if (CatIdx >= 0) and (CatIdx <= High(FCatalog)) then
    Result := FCatalog[CatIdx].ID;
end;

procedure TToolbarCustomizeForm.DoFilterChange(Sender: TObject);
begin
  RefreshAvailable(0);
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoAvailSelect(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoCurSelect(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoListKeyUp(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoCurKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Shift = []) and ((Key = VK_DELETE) or (Key = VK_BACK)) then
  begin
    DoRemove(Sender);
    Key := 0;
  end;
end;

procedure TToolbarCustomizeForm.DoCurMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Hit: Integer;
begin
  if Button <> mbLeft then Exit;
  Hit := FCurList.GetItemAt(X, Y);
  if (Hit >= 0) and (Hit < FDraft.Count) then
  begin
    FDragPending := True;
    FDragActive := False;
    FDragIndex := Hit;
    FDragStart := Point(X, Y);
  end
  else
  begin
    FDragPending := False;
    FDragActive := False;
    FDragIndex := -1;
  end;
end;

procedure TToolbarCustomizeForm.DoCurMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  Target: Integer;
begin
  if not (ssLeft in Shift) then
  begin
    if FDragActive then
      FCurList.Cursor := crDefault;
    FDragPending := False;
    FDragActive := False;
    FDragIndex := -1;
    Exit;
  end;
  if (not FDragPending) and (not FDragActive) then Exit;
  if not FDragActive then
  begin
    if (Abs(X - FDragStart.X) < DragThresholdPx) and
       (Abs(Y - FDragStart.Y) < DragThresholdPx) then
      Exit;
    FDragActive := True;
    FCurList.Cursor := crDrag;
  end;

  if FDraft.Count <= 1 then Exit;
  Target := FCurList.GetItemAt(X, Y);
  if Target < 0 then
  begin
    if Y <= 0 then
      Target := 0
    else if Y >= FCurList.ClientHeight then
      Target := FDraft.Count - 1
    else
      Exit;
  end;
  if (FDragIndex >= 0) and (Target <> FDragIndex) then
  begin
    FDragIndex := ToolbarMoveItem(FDraft, FDragIndex, Target);
    RefreshCurrent(FDragIndex);
    RefreshPreview;
    UpdateButtons;
  end;
end;

procedure TToolbarCustomizeForm.DoCurMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  if FDragActive then
    FCurList.Cursor := crDefault;
  FDragPending := False;
  FDragActive := False;
  FDragIndex := -1;
end;

procedure TToolbarCustomizeForm.DoAdd(Sender: TObject);
var
  ID: string;
  AvailIdx, NewIdx: Integer;
begin
  ID := SelectedAvailableID;
  if ID = '' then Exit;
  AvailIdx := FAvailList.ItemIndex;
  NewIdx := ToolbarInsertItem(FDraft, FCurList.ItemIndex, ID);
  RefreshAvailable(AvailIdx);
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoRemove(Sender: TObject);
var
  CurIdx, NextIdx, AvailIdx: Integer;
begin
  CurIdx := FCurList.ItemIndex;
  if (CurIdx < 0) or (CurIdx >= FDraft.Count) then Exit;
  AvailIdx := FAvailList.ItemIndex;
  NextIdx := ToolbarRemoveItem(FDraft, CurIdx);
  RefreshAvailable(AvailIdx);
  RefreshCurrent(NextIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoAddSeparator(Sender: TObject);
var
  NewIdx: Integer;
begin
  NewIdx := ToolbarInsertItem(FDraft, FCurList.ItemIndex, ToolbarSeparatorID);
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoMoveTop(Sender: TObject);
var
  NewIdx: Integer;
begin
  NewIdx := ToolbarMoveItem(FDraft, FCurList.ItemIndex, 0);
  if NewIdx < 0 then Exit;
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoMoveUp(Sender: TObject);
var
  CurIdx, NewIdx: Integer;
begin
  CurIdx := FCurList.ItemIndex;
  NewIdx := ToolbarMoveItem(FDraft, CurIdx, CurIdx - 1);
  if NewIdx < 0 then Exit;
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoMoveDown(Sender: TObject);
var
  CurIdx, NewIdx: Integer;
begin
  CurIdx := FCurList.ItemIndex;
  NewIdx := ToolbarMoveItem(FDraft, CurIdx, CurIdx + 1);
  if NewIdx < 0 then Exit;
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoMoveBottom(Sender: TObject);
var
  NewIdx: Integer;
begin
  NewIdx := ToolbarMoveItem(FDraft, FCurList.ItemIndex, FDraft.Count - 1);
  if NewIdx < 0 then Exit;
  RefreshCurrent(NewIdx);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoRestoreDefaults(Sender: TObject);
begin
  DefaultToolbarItems(FDraft);
  SelectAppearance(DefaultToolbarDisplay, DefaultToolbarIconSize);
  RefreshAvailable(0);
  if FDraft.Count > 0 then
    RefreshCurrent(0)
  else
    RefreshCurrent(-1);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoClear(Sender: TObject);
begin
  FDraft.Clear;
  RefreshAvailable(0);
  RefreshCurrent(-1);
  RefreshPreview;
  UpdateButtons;
end;

procedure TToolbarCustomizeForm.DoOK(Sender: TObject);
var
  Clean: TStringList;
begin
  Clean := TStringList.Create;
  try
    NormalizeToolbarItems(FDraft, Clean);
    if MatchesDefaultToolbarItems(Clean) then
    begin
      FSettings.ToolbarCustomized := False;
      FSettings.ToolbarItems.Clear;
    end
    else
    begin
      FSettings.ToolbarCustomized := True;
      FSettings.ToolbarItems.Assign(Clean);
    end;
  finally
    Clean.Free;
  end;
  FSettings.ToolbarDisplay := CurrentDisplayID;
  FSettings.ToolbarIconSize := CurrentIconSize;
  FSettings.Save;
  ModalResult := mrOk;
end;

procedure TToolbarCustomizeForm.DoCancel(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TToolbarCustomizeForm.Execute: Boolean;
begin
  Result := ShowModal = mrOk;
end;

end.
