unit utoolbarview;

{$mode objfpc}{$H+}

{ 主窗口与自定义预览区共用的工具栏视图封装，基于 TyControls 的 TTyToolBarEx。
  同时内置基于 TTyHintWindow 的悬浮提示管理，以规避 Lazarus Cocoa 后端在
  MouseMove 中误传 _KeyMsg.Msg 导致 LCL 原生 Hint 被持续取消的问题，并兼容
  禁用按钮与溢出浮层中的按钮提示。 }

interface

uses
  Classes, SysUtils, Types, Controls, ExtCtrls, Forms, Menus, ImgList,
  LCLIntf, LCLType,
  tyControls.ToolBar, tyControls.ToolBarEx, tyControls.Menu, tyControls.Hint,
  ucommands, ukeybindings, utoolbar, utoolbaricons, utranslation;

type
  TToolbarCommandEvent = procedure(ACommand: TMenuCmd) of object;
  TToolbarQueryStateEvent = procedure(ACommand: TMenuCmd;
    out AState: TToolbarCommandState) of object;

  { 持有 TTyToolBarEx、当前图标集生成的图像列表、动态按钮集合与悬停提示窗口。 }
  TToolbarView = class(TComponent)
  private
    FBar: TTyToolBarEx;
    FPopup: TTyPopupMenu;
    FIconPack: TToolbarIconPack;
    FIconSize: Integer;
    FImages: TCustomImageList;
    FButtons: TFPList;
    FPreviewMode: Boolean;
    FHintWin: TTyHintWindow;
    FHintTimer: TTimer;
    FHoverBtn: TTyToolButton;
    FShownBtn: TTyToolButton;
    FOnCommand: TToolbarCommandEvent;
    FOnQueryState: TToolbarQueryStateEvent;
    FOnCustomize: TNotifyEvent;
    FOnHide: TNotifyEvent;
    procedure BuildPopup;
    procedure ClearButtons;
    procedure EnsureIconPack(const AIconSetID: string; AIconSize: Integer);
    procedure ApplyAppearance(const ADisplay: string; AIconSize: Integer);
    function ButtonAtScreenPoint(const AScreenPt: TPoint): TTyToolButton;
    function CanShowHoverHint(ABtn: TTyToolButton): Boolean;
    procedure TrackHoverButton(ABtn: TTyToolButton);
    procedure ShowHoverHint(ABtn: TTyToolButton);
    procedure HideHintWindowOnly;
    procedure ButtonMouseEnter(Sender: TObject);
    procedure ButtonMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure BarMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure BarMouseLeave(Sender: TObject);
    procedure HintTimerTick(Sender: TObject);
    procedure PopupOpening(Sender: TObject);
    procedure ButtonClick(Sender: TObject);
    procedure CustomizeClick(Sender: TObject);
    procedure HideClick(Sender: TObject);
    function GetVisible: Boolean;
  public
    constructor Create(AOwner: TComponent; AParent: TWinControl;
      APreviewMode: Boolean = False); reintroduce;
    destructor Destroy; override;
    { 按条目标识列表、图标集、显示方式与图标尺寸重建全部工具栏按钮与分隔线。 }
    procedure Rebuild(const AItems: TStrings; const ACatalog: TToolbarCommandInfoArray;
      const AIconSetID: string; const ADisplay: string = DefaultToolbarDisplay;
      AIconSize: Integer = DefaultToolbarIconSize);
    { 快捷键或文案更新后刷新各按钮悬浮提示。 }
    procedure RefreshHints(const ACatalog: TToolbarCommandInfoArray);
    { 同步开关按钮按下态与命令启用态。 }
    procedure UpdateStates;
    { 立即隐藏当前悬浮提示并停止悬停定时器。 }
    procedure HideHoverHint;
    { 切换工具栏可见性；重新显示时保持停靠在指定顶部锚点控件（如标题栏）之下。 }
    procedure SetVisibleBelow(AVisible: Boolean; AAnchorTopControl: TControl);
    { 主题或明暗模式变化后触发工具栏及子按钮重绘。 }
    procedure InvalidateTheme;
    property Bar: TTyToolBarEx read FBar;
    property Visible: Boolean read GetVisible;
    property OnCommand: TToolbarCommandEvent read FOnCommand write FOnCommand;
    property OnQueryState: TToolbarQueryStateEvent read FOnQueryState write FOnQueryState;
    property OnCustomize: TNotifyEvent read FOnCustomize write FOnCustomize;
    property OnHide: TNotifyEvent read FOnHide write FOnHide;
  end;

{ 从主菜单及可选附加菜单（macOS 应用菜单）采集去重后的内置命令列表。 }
function CollectToolbarCommands(AMainMenu: TMainMenu; AExtraMenu: TMenuItem;
  AShortcuts: TShortcutManager): TToolbarCommandInfoArray;
function FindToolbarCommandInfo(const ACatalog: TToolbarCommandInfoArray;
  ACommand: TMenuCmd; out AInfo: TToolbarCommandInfo): Boolean;
function FindToolbarCommandInfoByID(const ACatalog: TToolbarCommandInfoArray;
  const AID: string; out AInfo: TToolbarCommandInfo): Boolean;

implementation

const
  HintShowDelayMs = 400;
  HintReshowDelayMs = 80;
  HintLeaveDelayMs = 120;
  HintWatchdogMs = 150;
  HintMaxWidthPx = 360;
  HintOffsetYPx = 6;
  HintEdgeMarginPx = 4;

function ToolbarDisplayToTy(const ADisplay: string): TTyToolBarDisplay;
var
  Mode: string;
begin
  Mode := NormalizeToolbarDisplay(ADisplay);
  if Mode = ToolbarDisplayText then
    Result := tbdTextOnly
  else if Mode = ToolbarDisplayTextBeside then
    Result := tbdTextBesideIcon
  else if Mode = ToolbarDisplayTextUnder then
    Result := tbdTextUnderIcon
  else
    Result := tbdIconOnly;
end;

function StripMnemonic(const ACaption: string): string;
begin
  Result := StringReplace(ACaption, '&', '', [rfReplaceAll]);
end;

function CollectToolbarCommands(AMainMenu: TMainMenu; AExtraMenu: TMenuItem;
  AShortcuts: TShortcutManager): TToolbarCommandInfoArray;
var
  Seen: TStringList;
  Items: TToolbarCommandInfoArray;

  procedure Visit(AItem: TMenuItem; const AGroup: string);
  var
    CmdItem: TCommandMenuItem;
    Cmd: TMenuCmd;
    GroupName, CaptionText: string;
    Idx: Integer;
  begin
    if AItem = nil then Exit;
    if AItem is TCommandMenuItem then
    begin
      CmdItem := TCommandMenuItem(AItem);
      if (CmdItem.CommandSource = csBuiltin) and
         FindToolbarCommandByID(CmdItem.CommandID, Cmd) and
         (Seen.IndexOf(CmdItem.CommandID) < 0) then
      begin
        Seen.Add(CmdItem.CommandID);
        GroupName := CmdItem.CommandGroup;
        if GroupName = '' then
          GroupName := AGroup;
        if GroupName = '' then
          GroupName := Tr('Other');
        CaptionText := StripMnemonic(CmdItem.Caption);
        Idx := Length(Items);
        SetLength(Items, Idx + 1);
        Items[Idx].Command := Cmd;
        Items[Idx].ID := CmdItem.CommandID;
        Items[Idx].Caption := CaptionText;
        Items[Idx].Group := GroupName;
        if AShortcuts <> nil then
          Items[Idx].ShortCut := AShortcuts.CurrentShortcut(CmdItem.CommandID)
        else
          Items[Idx].ShortCut := CmdItem.ShortCut;
        Items[Idx].IsToggle := IsToggleToolbarCommand(Cmd);
      end;
    end;
    for Idx := 0 to AItem.Count - 1 do
      Visit(AItem.Items[Idx], AGroup);
  end;

var
  i: Integer;
begin
  Items := nil;
  Seen := TStringList.Create;
  try
    Seen.Sorted := True;
    Seen.Duplicates := dupIgnore;
    Seen.CaseSensitive := True;
    if AMainMenu <> nil then
      for i := 0 to AMainMenu.Items.Count - 1 do
        Visit(AMainMenu.Items[i], StripMnemonic(AMainMenu.Items[i].Caption));
    if AExtraMenu <> nil then
      Visit(AExtraMenu, Tr('Application'));
  finally
    Seen.Free;
  end;
  Result := Items;
end;

function FindToolbarCommandInfo(const ACatalog: TToolbarCommandInfoArray;
  ACommand: TMenuCmd; out AInfo: TToolbarCommandInfo): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(ACatalog) do
    if ACatalog[i].Command = ACommand then
    begin
      AInfo := ACatalog[i];
      Exit(True);
    end;
  AInfo := Default(TToolbarCommandInfo);
  Result := False;
end;

function FindToolbarCommandInfoByID(const ACatalog: TToolbarCommandInfoArray;
  const AID: string; out AInfo: TToolbarCommandInfo): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(ACatalog) do
    if ACatalog[i].ID = AID then
    begin
      AInfo := ACatalog[i];
      Exit(True);
    end;
  AInfo := Default(TToolbarCommandInfo);
  Result := False;
end;

{ TToolbarView }

constructor TToolbarView.Create(AOwner: TComponent; AParent: TWinControl;
  APreviewMode: Boolean);
begin
  inherited Create(AOwner);
  FPreviewMode := APreviewMode;
  FIconSize := DefaultToolbarIconSize;
  FButtons := TFPList.Create;

  FBar := TTyToolBarEx.Create(Self);
  if not FPreviewMode then
    FBar.Name := 'MainToolBar';
  FBar.Parent := AParent;
  FBar.Align := alTop;
  FBar.Wrapable := False;
  FBar.Flat := True;
  FBar.StyleOverride := 'border-radius: 0;';
  FBar.ButtonSpacing := 2;
  FBar.Indent := 4;
  { 关闭 LCL 自动 Hint，避免在非 Cocoa 平台与本视图托管的 TTyHintWindow 重复弹出。 }
  FBar.ParentShowHint := False;
  FBar.ShowHint := False;
  FBar.OnMouseMove := @BarMouseMove;
  FBar.OnMouseLeave := @BarMouseLeave;
  ApplyAppearance(DefaultToolbarDisplay, DefaultToolbarIconSize);

  FHintTimer := TTimer.Create(Self);
  FHintTimer.Enabled := False;
  FHintTimer.Interval := HintShowDelayMs;
  FHintTimer.OnTimer := @HintTimerTick;

  if not FPreviewMode then
  begin
    BuildPopup;
    FBar.PopupMenu := FPopup;
  end;
end;

destructor TToolbarView.Destroy;
begin
  HideHoverHint;
  FreeAndNil(FHintTimer);
  FreeAndNil(FHintWin);
  ClearButtons;
  if FBar <> nil then
    FBar.Images := nil;
  FreeAndNil(FImages);
  FreeAndNil(FButtons);
  inherited Destroy;
end;

procedure TToolbarView.BuildPopup;
var
  Item: TMenuItem;
begin
  FPopup := TTyPopupMenu.Create(Self);
  FPopup.OnPopup := @PopupOpening;

  Item := TMenuItem.Create(FPopup);
  Item.Caption := Tr('Customize Toolbar...');
  Item.OnClick := @CustomizeClick;
  FPopup.Items.Add(Item);

  Item := TMenuItem.Create(FPopup);
  Item.Caption := Tr('Hide Toolbar');
  Item.OnClick := @HideClick;
  FPopup.Items.Add(Item);
end;

procedure TToolbarView.ClearButtons;
var
  i: Integer;
begin
  HideHoverHint;
  if FButtons = nil then Exit;
  { 仅释放由本视图创建的工具按钮，避免误删 TTyToolBarEx 内部维护的溢出箭头按钮。 }
  for i := FButtons.Count - 1 downto 0 do
    TObject(FButtons[i]).Free;
  FButtons.Clear;
end;

procedure TToolbarView.EnsureIconPack(const AIconSetID: string; AIconSize: Integer);
var
  Pack: TToolbarIconPack;
  SizePx: Integer;
begin
  Pack := FindToolbarIconPack(AIconSetID);
  SizePx := NormalizeToolbarIconSize(AIconSize);
  if (Pack = FIconPack) and (FIconSize = SizePx) and (FImages <> nil) then Exit;
  FBar.Images := nil;
  FreeAndNil(FImages);
  FIconPack := Pack;
  FIconSize := SizePx;
  if FIconPack <> nil then
  begin
    FImages := FIconPack.CreateImageList(Self, SizePx);
    FBar.Images := FImages;
  end;
end;

procedure TToolbarView.ApplyAppearance(const ADisplay: string; AIconSize: Integer);
var
  Mode: string;
  SizePx: Integer;
begin
  if FBar = nil then Exit;
  Mode := NormalizeToolbarDisplay(ADisplay);
  SizePx := NormalizeToolbarIconSize(AIconSize);
  FBar.Display := ToolbarDisplayToTy(Mode);
  FBar.IconSize := SizePx;
  FBar.ButtonHeight := ToolbarRecommendedButtonHeight(Mode, SizePx);
end;

function TToolbarView.ButtonAtScreenPoint(const AScreenPt: TPoint): TTyToolButton;
var
  i: Integer;
  Btn: TTyToolButton;
  HostPt, LocalPt: TPoint;
begin
  Result := nil;
  if (FButtons = nil) or (FBar = nil) then Exit;
  for i := 0 to FButtons.Count - 1 do
  begin
    Btn := TTyToolButton(FButtons[i]);
    if (Btn.Style = tbsDivider) or (not Btn.Visible) or (Btn.Hint = '') then
      Continue;
    if (Btn.Parent = nil) or (not Btn.Parent.Visible) or (not Btn.Parent.HandleAllocated) then
      Continue;
    if not Btn.HandleAllocated then
      Continue;
    HostPt := Btn.Parent.ScreenToClient(AScreenPt);
    if not PtInRect(Btn.Parent.ClientRect, HostPt) then
      Continue;
    LocalPt := Btn.ScreenToClient(AScreenPt);
    if PtInRect(Btn.ClientRect, LocalPt) then
      Exit(Btn);
  end;
end;

function TToolbarView.CanShowHoverHint(ABtn: TTyToolButton): Boolean;
var
  HostForm: TCustomForm;
begin
  Result := False;
  if (csDestroying in ComponentState) or (FBar = nil) or
     (csDestroying in FBar.ComponentState) then
    Exit;
  if (ABtn = nil) or (ABtn.Hint = '') then Exit;
  if (Application = nil) or (not Application.Active) then Exit;
  if ((GetKeyState(VK_LBUTTON) and $80) <> 0) or
     ((GetKeyState(VK_MBUTTON) and $80) <> 0) or
     ((GetKeyState(VK_RBUTTON) and $80) <> 0) then
    Exit;
  HostForm := GetParentForm(FBar);
  if (HostForm = nil) or (not HostForm.Visible) or (not HostForm.Enabled) or
     (HostForm.WindowState = wsMinimized) then
    Exit;
  if (Screen.ActiveCustomForm <> nil) and
     (fsModal in Screen.ActiveCustomForm.FormState) and
     (Screen.ActiveCustomForm <> HostForm) then
    Exit;
  Result := True;
end;

procedure TToolbarView.TrackHoverButton(ABtn: TTyToolButton);
var
  WasVisible: Boolean;
begin
  if (FHintTimer = nil) or (csDestroying in ComponentState) then Exit;
  if ABtn = FHoverBtn then
  begin
    if (ABtn = nil) and (FShownBtn <> nil) then
      HideHoverHint;
    Exit;
  end;
  WasVisible := (FHintWin <> nil) and FHintWin.Visible;
  FHoverBtn := ABtn;
  if FHoverBtn = nil then
  begin
    if WasVisible then
    begin
      FHintTimer.Interval := HintLeaveDelayMs;
      FHintTimer.Enabled := True;
    end
    else
      FHintTimer.Enabled := False;
  end
  else if WasVisible then
  begin
    FHintTimer.Interval := HintReshowDelayMs;
    FHintTimer.Enabled := True;
  end
  else
  begin
    HideHintWindowOnly;
    FHintTimer.Interval := HintShowDelayMs;
    FHintTimer.Enabled := True;
  end;
end;

procedure TToolbarView.ShowHoverHint(ABtn: TTyToolButton);
var
  Text: string;
  R, Work: TRect;
  TopLeft: TPoint;
  HintW, HintH, X, Y: Integer;
  Mon: TMonitor;
begin
  if not CanShowHoverHint(ABtn) then
  begin
    HideHoverHint;
    Exit;
  end;
  if FHintWin = nil then
  begin
    FHintWin := TTyHintWindow.Create(Self);
    FHintWin.AutoHide := False;
  end;
  Text := ABtn.Hint;
  R := FHintWin.CalcHintRect(HintMaxWidthPx, Text, nil);
  HintW := R.Right - R.Left;
  HintH := R.Bottom - R.Top;
  if (HintW <= 0) or (HintH <= 0) then
  begin
    HideHoverHint;
    Exit;
  end;
  TopLeft := ABtn.ClientToScreen(Point(0, 0));
  X := TopLeft.X;
  Y := TopLeft.Y + ABtn.Height + HintOffsetYPx;
  Mon := Screen.MonitorFromPoint(TopLeft);
  if Mon <> nil then
  begin
    Work := Mon.WorkareaRect;
    if X + HintW > Work.Right - HintEdgeMarginPx then
      X := Work.Right - HintEdgeMarginPx - HintW;
    if X < Work.Left + HintEdgeMarginPx then
      X := Work.Left + HintEdgeMarginPx;
    if Y + HintH > Work.Bottom - HintEdgeMarginPx then
      Y := TopLeft.Y - HintH - HintOffsetYPx;
    if Y < Work.Top + HintEdgeMarginPx then
      Y := Work.Top + HintEdgeMarginPx;
  end;
  FHintWin.ActivateWithBounds(Bounds(X, Y, HintW, HintH), Text);
  FHintWin.Invalidate;
  FHoverBtn := ABtn;
  FShownBtn := ABtn;
  if FHintTimer <> nil then
  begin
    FHintTimer.Interval := HintWatchdogMs;
    FHintTimer.Enabled := True;
  end;
end;

procedure TToolbarView.HideHintWindowOnly;
begin
  FShownBtn := nil;
  if (FHintWin <> nil) and FHintWin.Visible then
    FHintWin.Hide;
end;

procedure TToolbarView.HideHoverHint;
begin
  if FHintTimer <> nil then
    FHintTimer.Enabled := False;
  FHoverBtn := nil;
  HideHintWindowOnly;
end;

procedure TToolbarView.ButtonMouseEnter(Sender: TObject);
begin
  if (Sender is TTyToolButton) and (TTyToolButton(Sender).Style <> tbsDivider) then
    TrackHoverButton(TTyToolButton(Sender));
end;

procedure TToolbarView.ButtonMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  HideHoverHint;
end;

procedure TToolbarView.BarMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  TrackHoverButton(ButtonAtScreenPoint(Mouse.CursorPos));
end;

procedure TToolbarView.BarMouseLeave(Sender: TObject);
begin
  if (FHintTimer = nil) or (csDestroying in ComponentState) then Exit;
  if (FHoverBtn <> nil) or (FShownBtn <> nil) then
  begin
    FHintTimer.Interval := HintLeaveDelayMs;
    FHintTimer.Enabled := True;
  end;
end;

procedure TToolbarView.HintTimerTick(Sender: TObject);
var
  Btn: TTyToolButton;
begin
  Btn := ButtonAtScreenPoint(Mouse.CursorPos);
  if not CanShowHoverHint(Btn) then
  begin
    HideHoverHint;
    Exit;
  end;
  if (FHintWin <> nil) and FHintWin.Visible and
     (FShownBtn = Btn) and (FHintWin.Caption = Btn.Hint) then
  begin
    FHintTimer.Interval := HintWatchdogMs;
    Exit;
  end;
  ShowHoverHint(Btn);
end;

procedure TToolbarView.PopupOpening(Sender: TObject);
begin
  HideHoverHint;
end;

procedure TToolbarView.Rebuild(const AItems: TStrings;
  const ACatalog: TToolbarCommandInfoArray; const AIconSetID: string;
  const ADisplay: string; AIconSize: Integer);
var
  i: Integer;
  ItemID: string;
  Info: TToolbarCommandInfo;
  Btn: TTyToolButton;
begin
  EnsureIconPack(AIconSetID, AIconSize);
  FBar.DisableAlign;
  try
    ClearButtons;
    ApplyAppearance(ADisplay, AIconSize);
    if AItems <> nil then
    begin
      for i := 0 to AItems.Count - 1 do
      begin
        ItemID := AItems[i];
        if IsToolbarSeparator(ItemID) then
        begin
          Btn := TTyToolButton.Create(Self);
          Btn.Style := tbsDivider;
          Btn.TabStop := False;
          Btn.ParentShowHint := False;
          Btn.ShowHint := False;
          Btn.OnMouseMove := @BarMouseMove;
          if not FPreviewMode then
            Btn.PopupMenu := FPopup;
          Btn.Parent := FBar;
          FButtons.Add(Btn);
        end
        else if FindToolbarCommandInfoByID(ACatalog, ItemID, Info) then
        begin
          Btn := TTyToolButton.Create(Self);
          Btn.Tag := Ord(Info.Command);
          Btn.AutoSize := True;
          Btn.TabStop := False;
          if (not FPreviewMode) and Info.IsToggle then
            Btn.Style := tbsCheck
          else
            Btn.Style := tbsButton;
          Btn.Caption := Info.Caption;
          if FIconPack <> nil then
            Btn.ImageName := FIconPack.ImageNameForCommand(Info.Command);
          Btn.Hint := FormatToolbarHint(Info.Caption, Info.ShortCut);
          Btn.ParentShowHint := False;
          Btn.ShowHint := False;
          Btn.OnMouseEnter := @ButtonMouseEnter;
          Btn.OnMouseMove := @BarMouseMove;
          Btn.OnMouseLeave := @BarMouseLeave;
          Btn.OnMouseDown := @ButtonMouseDown;
          if not FPreviewMode then
          begin
            Btn.OnClick := @ButtonClick;
            Btn.PopupMenu := FPopup;
          end;
          Btn.Parent := FBar;
          FButtons.Add(Btn);
        end;
      end;
    end;
  finally
    FBar.EnableAlign;
  end;
  FBar.ReAlign;
  UpdateStates;
  FBar.Invalidate;
end;

procedure TToolbarView.RefreshHints(const ACatalog: TToolbarCommandInfoArray);
var
  i: Integer;
  Btn: TTyToolButton;
  Info: TToolbarCommandInfo;
begin
  HideHoverHint;
  if FButtons = nil then Exit;
  for i := 0 to FButtons.Count - 1 do
  begin
    Btn := TTyToolButton(FButtons[i]);
    if Btn.Style = tbsDivider then Continue;
    if FindToolbarCommandInfo(ACatalog, TMenuCmd(Btn.Tag), Info) then
    begin
      Btn.Caption := Info.Caption;
      Btn.Hint := FormatToolbarHint(Info.Caption, Info.ShortCut);
    end;
  end;
end;

procedure TToolbarView.UpdateStates;
var
  i: Integer;
  Btn: TTyToolButton;
  State: TToolbarCommandState;
begin
  if FPreviewMode or (FButtons = nil) or (not Assigned(FOnQueryState)) then Exit;
  for i := 0 to FButtons.Count - 1 do
  begin
    Btn := TTyToolButton(FButtons[i]);
    if Btn.Style = tbsDivider then Continue;
    State.Enabled := True;
    State.Checked := False;
    FOnQueryState(TMenuCmd(Btn.Tag), State);
    if Btn.Enabled <> State.Enabled then
      Btn.Enabled := State.Enabled;
    if (Btn.Style = tbsCheck) and (Btn.Down <> State.Checked) then
      Btn.Down := State.Checked;
  end;
end;

procedure TToolbarView.SetVisibleBelow(AVisible: Boolean;
  AAnchorTopControl: TControl);
begin
  if FBar = nil then Exit;
  if not AVisible then
    HideHoverHint;
  if AVisible and (AAnchorTopControl <> nil) then
    FBar.Top := AAnchorTopControl.Top + AAnchorTopControl.Height;
  FBar.Visible := AVisible;
  if AVisible and (AAnchorTopControl <> nil) then
    FBar.Top := AAnchorTopControl.Top + AAnchorTopControl.Height;
end;

procedure TToolbarView.InvalidateTheme;
var
  i: Integer;
begin
  HideHoverHint;
  if FBar = nil then Exit;
  FBar.Invalidate;
  for i := 0 to FButtons.Count - 1 do
    TTyToolButton(FButtons[i]).Invalidate;
end;

procedure TToolbarView.ButtonClick(Sender: TObject);
var
  Cmd: TMenuCmd;
begin
  HideHoverHint;
  if FPreviewMode or (not (Sender is TTyToolButton)) then Exit;
  Cmd := TMenuCmd(TTyToolButton(Sender).Tag);
  if Assigned(FOnCommand) then
    FOnCommand(Cmd);
  { 强制以权威状态回刷，避免 tbsCheck 先行翻转后与取消/失败的操作状态不一致。 }
  UpdateStates;
end;

procedure TToolbarView.CustomizeClick(Sender: TObject);
begin
  HideHoverHint;
  if Assigned(FOnCustomize) then
    FOnCustomize(Self);
end;

procedure TToolbarView.HideClick(Sender: TObject);
begin
  HideHoverHint;
  if Assigned(FOnHide) then
    FOnHide(Self);
end;

function TToolbarView.GetVisible: Boolean;
begin
  Result := (FBar <> nil) and FBar.Visible;
end;

end.
