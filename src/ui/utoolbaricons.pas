unit utoolbaricons;

{$mode objfpc}{$H+}

{ 工具栏图标集抽象层与注册表。
  切换图标时以整套图标集为单位生效；当前仅内置 Lucide 一套（复用 TyControls 内嵌字体），
  后续扩展其他图标字体或目录位图集时，只需派生 TToolbarIconPack 并在 initialization 注册。 }

interface

uses
  Classes, SysUtils, ImgList,
  tyControls.Icons.Lucide,
  ucommands, utoolbar;

type
  { 单个工具栏图标集的提供者基类。 }
  TToolbarIconPack = class
  public
    { 写入 settings.json（toolbar_icon_set）的稳定标识。 }
    function ID: string; virtual; abstract;
    { 供未来设置界面展示的名称。 }
    function DisplayName: string; virtual; abstract;
    { 将内置命令映射到 CreateImageList 所返回列表中的图像名称。 }
    function ImageNameForCommand(ACommand: TMenuCmd): string; virtual; abstract;
    { 创建包含全部命令图标的图像列表，逻辑像素边长为 ASizePx；调用方负责释放（或交给 AOwner）。 }
    function CreateImageList(AOwner: TComponent; ASizePx: Integer): TCustomImageList; virtual; abstract;
  end;

  { 内置 Lucide 矢量图标集，直接复用 TyControls 的 TTyLucideImageList。 }
  TLucideToolbarIconPack = class(TToolbarIconPack)
  public
    function ID: string; override;
    function DisplayName: string; override;
    function ImageNameForCommand(ACommand: TMenuCmd): string; override;
    function CreateImageList(AOwner: TComponent; ASizePx: Integer): TCustomImageList; override;
  end;

{ 注册图标集并交由本单元托管生命周期；若已存在同 ID（忽略大小写）则替换旧实例。 }
procedure RegisterToolbarIconPack(APack: TToolbarIconPack);
{ 按 ID 查找图标集；未命中时回退至默认图标集（lucide），仍不存在时返回首个已注册图标集。 }
function FindToolbarIconPack(const AID: string): TToolbarIconPack;
{ 将所有已注册的 TToolbarIconPack 按注册顺序拷贝至 ADest（调用方不得释放元素）。 }
procedure GetToolbarIconPacks(ADest: TList);
{ 返回当前已注册的图标集数量。 }
function ToolbarIconPackCount: Integer;

implementation

var
  GPacks: TFPList = nil;

procedure EnsurePackList;
begin
  if GPacks = nil then
    GPacks := TFPList.Create;
end;

procedure ClearPackList;
var
  i: Integer;
begin
  if GPacks = nil then Exit;
  for i := GPacks.Count - 1 downto 0 do
    TToolbarIconPack(GPacks[i]).Free;
  FreeAndNil(GPacks);
end;

procedure RegisterToolbarIconPack(APack: TToolbarIconPack);
var
  i: Integer;
  Existing: TToolbarIconPack;
begin
  if APack = nil then Exit;
  EnsurePackList;
  for i := 0 to GPacks.Count - 1 do
  begin
    Existing := TToolbarIconPack(GPacks[i]);
    if Existing = APack then Exit;
    if SameText(Existing.ID, APack.ID) then
    begin
      Existing.Free;
      GPacks[i] := APack;
      Exit;
    end;
  end;
  GPacks.Add(APack);
end;

function FindToolbarIconPackExact(const AID: string): TToolbarIconPack;
var
  i: Integer;
  Pack: TToolbarIconPack;
begin
  Result := nil;
  if (GPacks = nil) or (AID = '') then Exit;
  for i := 0 to GPacks.Count - 1 do
  begin
    Pack := TToolbarIconPack(GPacks[i]);
    if SameText(Pack.ID, AID) then
      Exit(Pack);
  end;
end;

function FindToolbarIconPack(const AID: string): TToolbarIconPack;
begin
  Result := FindToolbarIconPackExact(AID);
  if Result = nil then
    Result := FindToolbarIconPackExact(DefaultToolbarIconSet);
  if (Result = nil) and (GPacks <> nil) and (GPacks.Count > 0) then
    Result := TToolbarIconPack(GPacks[0]);
end;

procedure GetToolbarIconPacks(ADest: TList);
var
  i: Integer;
begin
  if ADest = nil then Exit;
  ADest.Clear;
  if GPacks = nil then Exit;
  for i := 0 to GPacks.Count - 1 do
    ADest.Add(GPacks[i]);
end;

function ToolbarIconPackCount: Integer;
begin
  if GPacks = nil then
    Result := 0
  else
    Result := GPacks.Count;
end;

{ TLucideToolbarIconPack }

function TLucideToolbarIconPack.ID: string;
begin
  Result := DefaultToolbarIconSet;
end;

function TLucideToolbarIconPack.DisplayName: string;
begin
  Result := 'Lucide';
end;

function TLucideToolbarIconPack.ImageNameForCommand(ACommand: TMenuCmd): string;
begin
  case ACommand of
    mcNone: Result := '';
    mcNew: Result := 'file-plus';
    mcOpen: Result := 'folder-open';
    mcSave: Result := 'save';
    mcSaveAs: Result := 'file-pen';
    mcSaveAll: Result := 'save-all';
    mcReload: Result := 'refresh-cw';
    mcClose: Result := 'file-x';
    mcCloseOthers: Result := 'files';
    mcCloseAll: Result := 'circle-x';
    mcReopen: Result := 'history';
    mcExit: Result := 'log-out';
    mcPrint: Result := 'printer';
    mcPrintPreview: Result := 'eye';
    mcPageSetup: Result := 'file-sliders';
    mcUndo: Result := 'undo-2';
    mcRedo: Result := 'redo-2';
    mcCut: Result := 'scissors';
    mcCopy: Result := 'copy';
    mcPaste: Result := 'clipboard-paste';
    mcDelete: Result := 'trash-2';
    mcSelectAll: Result := 'square-check-big';
    mcDupLine: Result := 'copy-plus';
    mcDelLine: Result := 'delete';
    mcMoveUp: Result := 'arrow-up';
    mcMoveDown: Result := 'arrow-down';
    mcIndent: Result := 'indent-increase';
    mcUnindent: Result := 'indent-decrease';
    mcComment: Result := 'message-square-code';
    mcUncomment: Result := 'message-square-off';
    mcMatchBracket: Result := 'braces';
    mcUpper: Result := 'case-upper';
    mcLower: Result := 'case-lower';
    mcTitle: Result := 'case-sensitive';
    mcSortAsc: Result := 'arrow-up-az';
    mcSortDesc: Result := 'arrow-down-za';
    mcSortAscNoCase: Result := 'arrow-up-narrow-wide';
    mcSortDescNoCase: Result := 'arrow-down-wide-narrow';
    mcTrimTrailing: Result := 'eraser';
    mcRemoveDup: Result := 'list-filter';
    mcJoinLines: Result := 'merge';
    mcSplitLine: Result := 'split';
    mcAddCaretAbove: Result := 'chevron-up';
    mcAddCaretBelow: Result := 'chevron-down';
    mcFind: Result := 'search';
    mcReplace: Result := 'replace';
    mcFindNext: Result := 'step-forward';
    mcFindPrev: Result := 'step-back';
    mcFindInFiles: Result := 'folder-search';
    mcReplaceInFiles: Result := 'replace-all';
    mcExportResults: Result := 'file-output';
    mcGotoLine: Result := 'locate-fixed';
    mcToggleBookmark: Result := 'bookmark';
    mcNextBookmark: Result := 'bookmark-plus';
    mcPrevBookmark: Result := 'bookmark-minus';
    mcClearBookmarks: Result := 'bookmark-x';
    mcBookmarkList: Result := 'list';
    mcImportScheme: Result := 'upload';
    mcExportScheme: Result := 'share';
    mcEditScheme: Result := 'palette';
    mcWrap: Result := 'wrap-text';
    mcWhitespace: Result := 'pilcrow';
    mcNumbers: Result := 'list-ordered';
    mcFolding: Result := 'fold-vertical';
    mcMinimap: Result := 'map';
    mcMicromap: Result := 'scroll-text';
    mcZoomIn: Result := 'zoom-in';
    mcZoomOut: Result := 'zoom-out';
    mcZoomReset: Result := 'rotate-ccw';
    mcFullScreen: Result := 'maximize-2';
    mcAlwaysOnTop: Result := 'picture-in-picture-2';
    mcRuler: Result := 'ruler';
    mcBookmarkMargin: Result := 'bookmark-check';
    mcSplitView: Result := 'columns-2';
    mcPinTab: Result := 'pin';
    mcResults: Result := 'panel-bottom';
    mcThemeDark: Result := 'moon';
    mcToolbar: Result := 'panel-top';
    mcCustomizeToolbar: Result := 'sliders-horizontal';
    mcMacroRecord: Result := 'circle-dot';
    mcMacroPlay: Result := 'play';
    mcMacroPlayN: Result := 'repeat';
    mcMacroSave: Result := 'file-down';
    mcMacroLoad: Result := 'file-up';
    mcMacroManager: Result := 'clapperboard';
    mcMacroPlayBound: Result := 'fast-forward';
    mcManageTools: Result := 'wrench';
    mcReloadTools: Result := 'rotate-cw';
    mcCopyPath: Result := 'clipboard';
    mcAbout: Result := 'info';
    mcPreferences: Result := 'settings';
    mcKeyboardShortcuts: Result := 'keyboard';
  end;
end;

function TLucideToolbarIconPack.CreateImageList(AOwner: TComponent;
  ASizePx: Integer): TCustomImageList;
var
  List: TTyLucideImageList;
  Unique: TStringList;
  Cmd: TMenuCmd;
  IconName: string;
begin
  List := TTyLucideImageList.Create(AOwner);
  if ASizePx > 0 then
    List.DefaultSize := ASizePx
  else
    List.DefaultSize := DefaultToolbarIconSize;
  Unique := TStringList.Create;
  try
    Unique.Sorted := True;
    Unique.Duplicates := dupIgnore;
    Unique.CaseSensitive := False;
    for Cmd := Low(TMenuCmd) to High(TMenuCmd) do
    begin
      IconName := ImageNameForCommand(Cmd);
      if IconName <> '' then
        Unique.Add(IconName);
    end;
    List.Names.Assign(Unique);
  finally
    Unique.Free;
  end;
  Result := List;
end;

initialization
  RegisterToolbarIconPack(TLucideToolbarIconPack.Create);

finalization
  ClearPackList;

end.
