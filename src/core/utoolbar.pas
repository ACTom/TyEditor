unit utoolbar;

{$mode objfpc}{$H+}

{ 工具栏核心数据模型、默认布局（参考 Notepad++）、配置规范化与列表编排辅助函数。
  本单元不依赖具体 UI 控件，便于无头单元测试复用。 }

interface

uses
  Classes, SysUtils, TypInfo, ucommands, ukeybindings;

const
  { 工具栏竖线分隔符在配置中的持久化标识。 }
  ToolbarSeparatorID = '-';
  { 默认内置图标集标识，对应 utoolbaricons 中注册的 Lucide 图标集。 }
  DefaultToolbarIconSet = 'lucide';
  { 工具栏显示方式持久化标识，与 TyControls 的 --toolbar-display 令牌一致。 }
  ToolbarDisplayIcon = 'icon';
  ToolbarDisplayText = 'text';
  ToolbarDisplayTextBeside = 'text-beside-icon';
  ToolbarDisplayTextUnder = 'text-under-icon';
  DefaultToolbarDisplay = ToolbarDisplayIcon;
  { 工具栏默认图标逻辑像素尺寸及可选档位。 }
  DefaultToolbarIconSize = 16;
  ToolbarIconSizes: array[0..2] of Integer = (16, 20, 24);

type
  { 可放入工具栏的命令元数据，显示名称与分组在运行时从主菜单采集，避免重复维护译文。 }
  TToolbarCommandInfo = record
    Command: TMenuCmd;
    ID: string;
    Caption: string;
    Group: string;
    ShortCut: TShortCut;
    IsToggle: Boolean;
  end;

  TToolbarCommandInfoArray = array of TToolbarCommandInfo;

  { 单个工具栏命令按钮的运行时状态快照。 }
  TToolbarCommandState = record
    Enabled: Boolean;
    Checked: Boolean;
  end;

{ 判断条目标识是否为分隔符。 }
function IsToolbarSeparator(const AID: string): Boolean;
{ 将持久化命令标识（cmd_<enum>）解析回 TMenuCmd；mcNone 视为无效命令。 }
function FindToolbarCommandByID(const AID: string; out ACmd: TMenuCmd): Boolean;
{ 判断标识是否为可放置在工具栏上的合法命令（不含分隔符）。 }
function IsKnownToolbarCommand(const AID: string): Boolean;
{ 判断命令在工具栏上是否表现为开关按钮（tbsCheck）。 }
function IsToggleToolbarCommand(ACmd: TMenuCmd): Boolean;
{ 判断命令是否依赖当前活动编辑标签页。 }
function ToolbarCommandNeedsTab(ACmd: TMenuCmd): Boolean;
{ 返回命令对应的与具体图标库无关的语义图标键，供未来图片目录或其他图标集按名称映射。 }
function ToolbarCommandIconKey(ACmd: TMenuCmd): string;
{ 填充参考 Notepad++ 排布的默认工具栏条目列表。 }
procedure DefaultToolbarItems(AList: TStrings);
{ 过滤空串、未知命令与重复命令（分隔符允许在任意位置重复出现），结果写入 ADest。 }
procedure NormalizeToolbarItems(ASource, ADest: TStrings);
{ 根据是否已自定义输出最终生效的工具栏条目列表。 }
procedure ResolveToolbarItems(ACustomized: Boolean; AConfigured, ADest: TStrings);
{ 判断条目列表是否与默认布局逐项一致。 }
function MatchesDefaultToolbarItems(AList: TStrings): Boolean;
{ 规范化工具栏显示方式标识，非法或空值回退为仅图标（icon）。 }
function NormalizeToolbarDisplay(const AValue: string): string;
{ 规范化工具栏图标尺寸（仅接受 ToolbarIconSizes 档位），非法值回退为 16。 }
function NormalizeToolbarIconSize(AValue: Integer): Integer;
{ 根据显示方式与图标尺寸计算推荐的工具按钮逻辑高度。 }
function ToolbarRecommendedButtonHeight(const ADisplay: string; AIconSize: Integer): Integer;
{ 生成按钮悬浮提示文本，存在快捷键时附加括号说明。 }
function FormatToolbarHint(const ACaption: string; AShortCut: TShortCut): string;
{ 在 AAfterIndex 之后插入条目（越界时追加到末尾）。非分隔符重复时不重复插入并返回已有下标。 }
function ToolbarInsertItem(AList: TStrings; AAfterIndex: Integer; const AID: string): Integer;
{ 删除指定下标条目，返回删除后建议保持选中的下标（空列表返回 -1）。 }
function ToolbarRemoveItem(AList: TStrings; AIndex: Integer): Integer;
{ 将条目从 AFromIndex 移动到 AToIndex（自动夹紧范围），返回移动后的下标。 }
function ToolbarMoveItem(AList: TStrings; AFromIndex, AToIndex: Integer): Integer;

implementation

const
  CmdPrefix = 'cmd_';

function IsToolbarSeparator(const AID: string): Boolean;
begin
  Result := AID = ToolbarSeparatorID;
end;

function FindToolbarCommandByID(const AID: string; out ACmd: TMenuCmd): Boolean;
var
  NamePart: string;
  Val: Integer;
begin
  ACmd := mcNone;
  if (Length(AID) <= Length(CmdPrefix)) or
     (Copy(AID, 1, Length(CmdPrefix)) <> CmdPrefix) then
    Exit(False);
  NamePart := Copy(AID, Length(CmdPrefix) + 1, MaxInt);
  Val := GetEnumValue(TypeInfo(TMenuCmd), NamePart);
  if (Val <= Ord(mcNone)) or (Val > Ord(High(TMenuCmd))) then
    Exit(False);
  ACmd := TMenuCmd(Val);
  Result := True;
end;

function IsKnownToolbarCommand(const AID: string): Boolean;
var
  Cmd: TMenuCmd;
begin
  Result := FindToolbarCommandByID(AID, Cmd);
end;

function IsToggleToolbarCommand(ACmd: TMenuCmd): Boolean;
begin
  Result := ACmd in [
    mcWrap, mcWhitespace, mcNumbers, mcFolding, mcRuler, mcBookmarkMargin,
    mcSplitView, mcPinTab, mcMinimap, mcMicromap, mcFullScreen,
    mcAlwaysOnTop, mcThemeDark, mcResults, mcToolbar, mcMacroRecord
  ];
end;

function ToolbarCommandNeedsTab(ACmd: TMenuCmd): Boolean;
begin
  case ACmd of
    mcNone, mcNew, mcOpen, mcSaveAll, mcCloseAll, mcReopen, mcExit,
    mcFindInFiles, mcReplaceInFiles, mcExportResults,
    mcImportScheme, mcExportScheme, mcEditScheme,
    mcFullScreen, mcAlwaysOnTop, mcResults, mcThemeDark,
    mcToolbar, mcCustomizeToolbar,
    mcMacroRecord, mcMacroSave, mcMacroLoad, mcMacroManager,
    mcManageTools, mcReloadTools,
    mcAbout, mcPreferences, mcKeyboardShortcuts, mcPageSetup:
      Result := False;
  else
    Result := True;
  end;
end;

function ToolbarCommandIconKey(ACmd: TMenuCmd): string;
begin
  case ACmd of
    mcNone: Result := '';
    mcNew: Result := 'file-new';
    mcOpen: Result := 'file-open';
    mcSave: Result := 'file-save';
    mcSaveAs: Result := 'file-save-as';
    mcSaveAll: Result := 'file-save-all';
    mcReload: Result := 'file-reload';
    mcClose: Result := 'file-close';
    mcCloseOthers: Result := 'file-close-others';
    mcCloseAll: Result := 'file-close-all';
    mcReopen: Result := 'file-reopen';
    mcExit: Result := 'app-exit';
    mcPrint: Result := 'file-print';
    mcPrintPreview: Result := 'file-print-preview';
    mcPageSetup: Result := 'file-page-setup';
    mcUndo: Result := 'edit-undo';
    mcRedo: Result := 'edit-redo';
    mcCut: Result := 'edit-cut';
    mcCopy: Result := 'edit-copy';
    mcPaste: Result := 'edit-paste';
    mcDelete: Result := 'edit-delete';
    mcSelectAll: Result := 'edit-select-all';
    mcDupLine: Result := 'edit-duplicate-line';
    mcDelLine: Result := 'edit-delete-line';
    mcMoveUp: Result := 'edit-move-line-up';
    mcMoveDown: Result := 'edit-move-line-down';
    mcIndent: Result := 'edit-indent';
    mcUnindent: Result := 'edit-unindent';
    mcComment: Result := 'edit-comment';
    mcUncomment: Result := 'edit-uncomment';
    mcMatchBracket: Result := 'edit-match-bracket';
    mcUpper: Result := 'edit-case-upper';
    mcLower: Result := 'edit-case-lower';
    mcTitle: Result := 'edit-case-title';
    mcSortAsc: Result := 'edit-sort-asc';
    mcSortDesc: Result := 'edit-sort-desc';
    mcSortAscNoCase: Result := 'edit-sort-asc-nocase';
    mcSortDescNoCase: Result := 'edit-sort-desc-nocase';
    mcTrimTrailing: Result := 'edit-trim-trailing';
    mcRemoveDup: Result := 'edit-remove-duplicates';
    mcJoinLines: Result := 'edit-join-lines';
    mcSplitLine: Result := 'edit-split-line';
    mcAddCaretAbove: Result := 'edit-caret-above';
    mcAddCaretBelow: Result := 'edit-caret-below';
    mcFind: Result := 'search-find';
    mcReplace: Result := 'search-replace';
    mcFindNext: Result := 'search-find-next';
    mcFindPrev: Result := 'search-find-prev';
    mcFindInFiles: Result := 'search-in-files';
    mcReplaceInFiles: Result := 'search-replace-in-files';
    mcExportResults: Result := 'search-export-results';
    mcGotoLine: Result := 'search-goto-line';
    mcToggleBookmark: Result := 'bookmark-toggle';
    mcNextBookmark: Result := 'bookmark-next';
    mcPrevBookmark: Result := 'bookmark-prev';
    mcClearBookmarks: Result := 'bookmark-clear';
    mcBookmarkList: Result := 'bookmark-list';
    mcImportScheme: Result := 'scheme-import';
    mcExportScheme: Result := 'scheme-export';
    mcEditScheme: Result := 'scheme-edit';
    mcWrap: Result := 'view-word-wrap';
    mcWhitespace: Result := 'view-whitespace';
    mcNumbers: Result := 'view-line-numbers';
    mcFolding: Result := 'view-folding';
    mcMinimap: Result := 'view-minimap';
    mcMicromap: Result := 'view-micromap';
    mcZoomIn: Result := 'view-zoom-in';
    mcZoomOut: Result := 'view-zoom-out';
    mcZoomReset: Result := 'view-zoom-reset';
    mcFullScreen: Result := 'view-fullscreen';
    mcAlwaysOnTop: Result := 'view-always-on-top';
    mcRuler: Result := 'view-ruler';
    mcBookmarkMargin: Result := 'view-bookmark-margin';
    mcSplitView: Result := 'view-split-view';
    mcPinTab: Result := 'view-pin-tab';
    mcResults: Result := 'view-results';
    mcThemeDark: Result := 'view-theme-dark';
    mcToolbar: Result := 'view-toolbar';
    mcCustomizeToolbar: Result := 'settings-customize-toolbar';
    mcMacroRecord: Result := 'macro-record';
    mcMacroPlay: Result := 'macro-play';
    mcMacroPlayN: Result := 'macro-play-n';
    mcMacroSave: Result := 'macro-save';
    mcMacroLoad: Result := 'macro-load';
    mcMacroManager: Result := 'macro-manager';
    mcMacroPlayBound: Result := 'macro-play-bound';
    mcManageTools: Result := 'tools-manage';
    mcReloadTools: Result := 'tools-reload';
    mcCopyPath: Result := 'file-copy-path';
    mcAbout: Result := 'app-about';
    mcPreferences: Result := 'settings-preferences';
    mcKeyboardShortcuts: Result := 'settings-shortcuts';
  end;
end;

procedure DefaultToolbarItems(AList: TStrings);
const
  { 按 Notepad++ 经典工具栏顺序分组：文件 | 剪贴板 | 撤销重做 | 搜索 | 缩放 | 视图 | 宏。 }
  Defaults: array[0..28] of TMenuCmd = (
    mcNew, mcOpen, mcSave, mcSaveAll, mcClose, mcCloseAll, mcPrint,
    mcNone,
    mcCut, mcCopy, mcPaste,
    mcNone,
    mcUndo, mcRedo,
    mcNone,
    mcFind, mcReplace,
    mcNone,
    mcZoomIn, mcZoomOut,
    mcNone,
    mcWrap, mcWhitespace, mcSplitView,
    mcNone,
    mcMacroRecord, mcMacroPlay, mcMacroPlayN, mcMacroSave
  );
var
  i: Integer;
begin
  if AList = nil then Exit;
  AList.Clear;
  for i := 0 to High(Defaults) do
    if Defaults[i] = mcNone then
      AList.Add(ToolbarSeparatorID)
    else
      AList.Add(ShortcutCommandID(Defaults[i]));
end;

procedure NormalizeToolbarItems(ASource, ADest: TStrings);
var
  Seen: TStringList;
  i: Integer;
  Item: string;
begin
  if ADest = nil then Exit;
  ADest.Clear;
  if ASource = nil then Exit;
  Seen := TStringList.Create;
  try
    Seen.Sorted := True;
    Seen.Duplicates := dupIgnore;
    Seen.CaseSensitive := True;
    for i := 0 to ASource.Count - 1 do
    begin
      Item := Trim(ASource[i]);
      if Item = '' then Continue;
      if IsToolbarSeparator(Item) then
        ADest.Add(ToolbarSeparatorID)
      else if IsKnownToolbarCommand(Item) and (Seen.IndexOf(Item) < 0) then
      begin
        Seen.Add(Item);
        ADest.Add(Item);
      end;
    end;
  finally
    Seen.Free;
  end;
end;

procedure ResolveToolbarItems(ACustomized: Boolean; AConfigured, ADest: TStrings);
begin
  if ADest = nil then Exit;
  if ACustomized then
    NormalizeToolbarItems(AConfigured, ADest)
  else
    DefaultToolbarItems(ADest);
end;

function MatchesDefaultToolbarItems(AList: TStrings): Boolean;
var
  Defaults: TStringList;
  i: Integer;
begin
  if AList = nil then Exit(False);
  Defaults := TStringList.Create;
  try
    DefaultToolbarItems(Defaults);
    if AList.Count <> Defaults.Count then Exit(False);
    for i := 0 to Defaults.Count - 1 do
      if AList[i] <> Defaults[i] then
        Exit(False);
    Result := True;
  finally
    Defaults.Free;
  end;
end;

function NormalizeToolbarDisplay(const AValue: string): string;
var
  S: string;
begin
  S := LowerCase(Trim(AValue));
  if (S = ToolbarDisplayIcon) or
     (S = ToolbarDisplayText) or
     (S = ToolbarDisplayTextBeside) or
     (S = ToolbarDisplayTextUnder) then
    Result := S
  else
    Result := DefaultToolbarDisplay;
end;

function NormalizeToolbarIconSize(AValue: Integer): Integer;
var
  i: Integer;
begin
  for i := 0 to High(ToolbarIconSizes) do
    if ToolbarIconSizes[i] = AValue then
      Exit(AValue);
  Result := DefaultToolbarIconSize;
end;

function ToolbarRecommendedButtonHeight(const ADisplay: string; AIconSize: Integer): Integer;
var
  Mode: string;
  SizePx: Integer;
begin
  Mode := NormalizeToolbarDisplay(ADisplay);
  SizePx := NormalizeToolbarIconSize(AIconSize);
  if Mode = ToolbarDisplayText then
    Result := 28
  else if Mode = ToolbarDisplayTextUnder then
  begin
    Result := SizePx + 28;
    if Result < 46 then Result := 46;
  end
  else
  begin
    Result := SizePx + 12;
    if Result < 28 then Result := 28;
  end;
end;

function FormatToolbarHint(const ACaption: string; AShortCut: TShortCut): string;
var
  KeyText: string;
begin
  Result := ACaption;
  if AShortCut <> 0 then
  begin
    KeyText := ShortcutDisplay(AShortCut);
    if KeyText <> '' then
      Result := ACaption + ' (' + KeyText + ')';
  end;
end;

function ToolbarInsertItem(AList: TStrings; AAfterIndex: Integer; const AID: string): Integer;
var
  Existing, InsertPos: Integer;
begin
  if (AList = nil) or (AID = '') then Exit(-1);
  if (not IsToolbarSeparator(AID)) and (not IsKnownToolbarCommand(AID)) then
    Exit(-1);
  if not IsToolbarSeparator(AID) then
  begin
    Existing := AList.IndexOf(AID);
    if Existing >= 0 then
      Exit(Existing);
  end;
  if (AAfterIndex >= 0) and (AAfterIndex < AList.Count) then
    InsertPos := AAfterIndex + 1
  else
    InsertPos := AList.Count;
  AList.Insert(InsertPos, AID);
  Result := InsertPos;
end;

function ToolbarRemoveItem(AList: TStrings; AIndex: Integer): Integer;
begin
  if (AList = nil) or (AIndex < 0) or (AIndex >= AList.Count) then
    Exit(-1);
  AList.Delete(AIndex);
  if AList.Count = 0 then
    Result := -1
  else if AIndex < AList.Count then
    Result := AIndex
  else
    Result := AList.Count - 1;
end;

function ToolbarMoveItem(AList: TStrings; AFromIndex, AToIndex: Integer): Integer;
begin
  if (AList = nil) or (AFromIndex < 0) or (AFromIndex >= AList.Count) then
    Exit(-1);
  if AToIndex < 0 then
    AToIndex := 0
  else if AToIndex >= AList.Count then
    AToIndex := AList.Count - 1;
  if AFromIndex <> AToIndex then
    AList.Move(AFromIndex, AToIndex);
  Result := AToIndex;
end;

end.
