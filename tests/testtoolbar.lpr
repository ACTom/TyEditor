program testtoolbar;

{$mode objfpc}{$H+}

{ 工具栏核心逻辑、图标集注册/回退、Lucide 字形映射完整性与设置读写的无头测试。 }

uses
  Interfaces, SysUtils, Classes, Controls, Menus, ImgList,
  tyControls.Icons.Lucide,
  ucommands, usettings, ukeybindings, utoolbar, utoolbaricons,
  utoolbarview, utoolbardlg, umenubuilder;

type
  TDummyIconPack = class(TToolbarIconPack)
  public
    function ID: string; override;
    function DisplayName: string; override;
    function ImageNameForCommand(ACommand: TMenuCmd): string; override;
    function CreateImageList(AOwner: TComponent; ASizePx: Integer): TCustomImageList; override;
  end;

var
  Failures: Integer = 0;

function TDummyIconPack.ID: string;
begin
  Result := 'dummy';
end;

function TDummyIconPack.DisplayName: string;
begin
  Result := 'Dummy';
end;

function TDummyIconPack.ImageNameForCommand(ACommand: TMenuCmd): string;
begin
  Result := ToolbarCommandIconKey(ACommand);
end;

function TDummyIconPack.CreateImageList(AOwner: TComponent;
  ASizePx: Integer): TCustomImageList;
begin
  Result := TImageList.Create(AOwner);
  Result.Width := ASizePx;
  Result.Height := ASizePx;
end;

procedure Check(ACond: Boolean; const AMessage: string);
begin
  if not ACond then
  begin
    Inc(Failures);
    WriteLn('FAIL: ', AMessage);
  end;
end;

procedure TestCommandMetadataAndIcons;
var
  Pack, Fallback, Custom: TToolbarIconPack;
  Cmd, Parsed: TMenuCmd;
  ID, Key, Glyph: string;
  Packs: TList;
begin
  Pack := FindToolbarIconPack(DefaultToolbarIconSet);
  Check(Pack <> nil, 'default lucide icon pack is registered');
  Check((Pack <> nil) and (Pack.ID = 'lucide'), 'default pack id is lucide');

  Fallback := FindToolbarIconPack('nonexistent-pack');
  Check(Fallback = Pack, 'unknown icon pack falls back to lucide');

  for Cmd := Succ(mcNone) to High(TMenuCmd) do
  begin
    ID := ShortcutCommandID(Cmd);
    Check(FindToolbarCommandByID(ID, Parsed) and (Parsed = Cmd),
      'command id round-trips: ' + ID);
    Key := ToolbarCommandIconKey(Cmd);
    Check(Key <> '', 'semantic icon key present: ' + ID);
    if Pack <> nil then
    begin
      Glyph := Pack.ImageNameForCommand(Cmd);
      Check(Glyph <> '', 'lucide glyph name present: ' + ID);
      Check(TyLucideCodepoint(Glyph) > 0,
        'lucide glyph exists in bundled font: ' + ID + ' -> ' + Glyph);
    end;
  end;

  Check(not IsKnownToolbarCommand(ShortcutCommandID(mcNone)), 'mcNone is rejected');
  Check(not IsKnownToolbarCommand('cmd_mcDoesNotExist'), 'unknown command is rejected');
  Check(not IsKnownToolbarCommand(''), 'empty id is rejected');
  Check(IsToolbarSeparator(ToolbarSeparatorID), 'separator id recognized');

  { 验证后续图标集扩展注册接口与大小写无关查找。 }
  Custom := TDummyIconPack.Create;
  RegisterToolbarIconPack(Custom);
  Check(FindToolbarIconPack('DUMMY') = Custom, 'custom icon pack can be resolved');
  Packs := TList.Create;
  try
    GetToolbarIconPacks(Packs);
    Check(Packs.Count = ToolbarIconPackCount, 'pack list matches count');
    Check(Packs.IndexOf(Pack) >= 0, 'lucide pack remains listed');
    Check(Packs.IndexOf(Custom) >= 0, 'custom pack is listed');
  finally
    Packs.Free;
  end;
end;

procedure TestDefaultAndEditingHelpers;
var
  Defaults, Raw, Clean, Resolved: TStringList;
  i, SepCount, Idx: Integer;
begin
  Defaults := TStringList.Create;
  Raw := TStringList.Create;
  Clean := TStringList.Create;
  Resolved := TStringList.Create;
  try
    DefaultToolbarItems(Defaults);
    Check(Defaults.Count = 29, 'default toolbar has 23 buttons and 6 separators');
    Check(MatchesDefaultToolbarItems(Defaults), 'default matches itself');

    SepCount := 0;
    for i := 0 to Defaults.Count - 1 do
      if IsToolbarSeparator(Defaults[i]) then
        Inc(SepCount)
      else
        Check(IsKnownToolbarCommand(Defaults[i]), 'default item valid: ' + Defaults[i]);
    Check(SepCount = 6, 'default toolbar contains 6 separators');

    { 规范化：去除空项、未知项与重复命令，但保留多个分隔符和顺序。 }
    Raw.Add(ShortcutCommandID(mcNew));
    Raw.Add('');
    Raw.Add('cmd_mcInvalid');
    Raw.Add(ToolbarSeparatorID);
    Raw.Add(ToolbarSeparatorID);
    Raw.Add(ShortcutCommandID(mcNew));
    Raw.Add(ShortcutCommandID(mcSave));
    NormalizeToolbarItems(Raw, Clean);
    Check(Clean.Count = 4, 'normalize filters invalid and duplicate commands');
    Check(Clean[0] = ShortcutCommandID(mcNew), 'normalize keeps first command');
    Check(Clean[1] = ToolbarSeparatorID, 'normalize keeps first separator');
    Check(Clean[2] = ToolbarSeparatorID, 'normalize keeps adjacent separator');
    Check(Clean[3] = ShortcutCommandID(mcSave), 'normalize keeps second command');

    { 未自定义时返回默认；显式自定义为空列表时保持为空。 }
    Raw.Clear;
    ResolveToolbarItems(False, Raw, Resolved);
    Check(MatchesDefaultToolbarItems(Resolved), 'uncustomized resolves to default');
    ResolveToolbarItems(True, Raw, Resolved);
    Check(Resolved.Count = 0, 'customized empty toolbar stays empty');

    { 模拟用户操作：在新建与保存间插分隔符、把查找移至最前、删除保存。 }
    Clean.Clear;
    Idx := ToolbarInsertItem(Clean, -1, ShortcutCommandID(mcNew));
    Check(Idx = 0, 'insert New at 0');
    Idx := ToolbarInsertItem(Clean, Idx, ShortcutCommandID(mcSave));
    Check(Idx = 1, 'insert Save at 1');
    Idx := ToolbarInsertItem(Clean, 0, ToolbarSeparatorID);
    Check(Idx = 1, 'insert separator between New and Save');
    Idx := ToolbarInsertItem(Clean, Clean.Count - 1, ShortcutCommandID(mcFind));
    Check(Idx = 3, 'append Find at 3');
    Idx := ToolbarInsertItem(Clean, 0, ShortcutCommandID(mcFind));
    Check((Idx = 3) and (Clean.Count = 4), 'duplicate command insert returns existing index');
    Idx := ToolbarMoveItem(Clean, 3, 0);
    Check((Idx = 0) and (Clean[0] = ShortcutCommandID(mcFind)), 'move Find to front');
    Idx := ToolbarRemoveItem(Clean, 3);
    Check((Idx = 2) and (Clean.Count = 3), 'remove trailing Save');
    Check(Clean[1] = ShortcutCommandID(mcNew), 'New stays at index 1');
    Check(Clean[2] = ToolbarSeparatorID, 'separator stays at index 2');
  finally
    Resolved.Free;
    Clean.Free;
    Raw.Free;
    Defaults.Free;
  end;
end;

procedure TestSettingsRoundTrip;
var
  TmpFile: string;
  S1, S2: TAppSettings;
begin
  TmpFile := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    Format('tyeditor-toolbar-test-%d.json', [GetProcessID]);
  try
    S1 := TAppSettings.Create;
    S2 := TAppSettings.Create;
    try
      Check(S1.ShowToolbar, 'toolbar shown by default');
      Check(not S1.ToolbarCustomized, 'toolbar uncustomized by default');
      Check(S1.ToolbarIconSet = DefaultToolbarIconSet, 'default icon set is lucide');
      Check(S1.ToolbarDisplay = DefaultToolbarDisplay, 'default display is icon');
      Check(S1.ToolbarIconSize = DefaultToolbarIconSize, 'default icon size is 16');
      Check(NormalizeToolbarDisplay('TEXT-UNDER-ICON') = ToolbarDisplayTextUnder,
        'normalize display trims and lowercases');
      Check(NormalizeToolbarDisplay('bogus') = ToolbarDisplayIcon,
        'invalid display falls back to icon');
      Check(NormalizeToolbarIconSize(20) = 20, 'valid icon size 20 accepted');
      Check(NormalizeToolbarIconSize(24) = 24, 'valid icon size 24 accepted');
      Check(NormalizeToolbarIconSize(99) = 16, 'invalid icon size falls back to 16');
      Check(ToolbarRecommendedButtonHeight(ToolbarDisplayTextUnder, 24) >
            ToolbarRecommendedButtonHeight(ToolbarDisplayIcon, 16),
        'stacked large icon mode grows recommended button height');
      S1.SaveToFile(TmpFile);
      S2.LoadFromFile(TmpFile);
      Check(S2.ShowToolbar, 'default show_toolbar round-trips');
      Check(not S2.ToolbarCustomized, 'uncustomized state round-trips');
      Check(S2.ToolbarIconSet = 'lucide', 'default toolbar_icon_set round-trips');
      Check(S2.ToolbarDisplay = 'icon', 'default toolbar_display round-trips');
      Check(S2.ToolbarIconSize = 16, 'default toolbar_icon_size round-trips');
    finally
      S2.Free;
      S1.Free;
    end;

    S1 := TAppSettings.Create;
    S2 := TAppSettings.Create;
    try
      S1.ShowToolbar := False;
      S1.ToolbarCustomized := True;
      S1.ToolbarIconSet := 'lucide';
      S1.ToolbarDisplay := ToolbarDisplayTextBeside;
      S1.ToolbarIconSize := 24;
      S1.ToolbarItems.Add(ShortcutCommandID(mcFind));
      S1.ToolbarItems.Add(ToolbarSeparatorID);
      S1.ToolbarItems.Add(ShortcutCommandID(mcNew));
      S1.SaveToFile(TmpFile);
      S2.LoadFromFile(TmpFile);
      Check(not S2.ShowToolbar, 'hidden show_toolbar round-trips');
      Check(S2.ToolbarCustomized, 'customized flag round-trips');
      Check(S2.ToolbarDisplay = ToolbarDisplayTextBeside, 'toolbar_display round-trips');
      Check(S2.ToolbarIconSize = 24, 'toolbar_icon_size round-trips');
      Check(S2.ToolbarItems.Count = 3, 'customized item count round-trips');
      Check((S2.ToolbarItems.Count = 3) and
            (S2.ToolbarItems[0] = ShortcutCommandID(mcFind)) and
            (S2.ToolbarItems[1] = ToolbarSeparatorID) and
            (S2.ToolbarItems[2] = ShortcutCommandID(mcNew)),
        'customized item order round-trips');
    finally
      S2.Free;
      S1.Free;
    end;

    S1 := TAppSettings.Create;
    S2 := TAppSettings.Create;
    try
      S1.ToolbarCustomized := True;
      S1.ToolbarItems.Clear;
      S1.SaveToFile(TmpFile);
      S2.LoadFromFile(TmpFile);
      Check(S2.ToolbarCustomized and (S2.ToolbarItems.Count = 0),
        'explicit empty toolbar_items round-trips');
    finally
      S2.Free;
      S1.Free;
    end;
  finally
    if FileExists(TmpFile) then
      DeleteFile(TmpFile);
  end;
end;

procedure TestMenuEntries;
var
  Owner: TComponent;
  Builder: TMenuBuilder;
  CustomizeItem: TComponent;
  Catalog: TToolbarCommandInfoArray;
  Info: TToolbarCommandInfo;
  Extra: TMenuItem;
begin
  Owner := TComponent.Create(nil);
  Builder := TMenuBuilder.Create(Owner, nil, nil);
  try
    Builder.Build;
    Check(Builder.ToolbarItem <> nil, 'View menu exposes Toolbar item');
    Check(Builder.ToolbarItem.Tag = Ord(mcToolbar), 'Toolbar item binds mcToolbar');
    CustomizeItem := Owner.FindComponent(ShortcutCommandID(mcCustomizeToolbar));
    Check(CustomizeItem is TCommandMenuItem, 'Customize Toolbar menu item registered');

    Extra := nil;
    {$IFDEF LCLCocoa}
    Extra := Builder.SettingsMenu;
    {$ENDIF}
    Catalog := CollectToolbarCommands(Builder.MainMenu, Extra, nil);
    Check(Length(Catalog) > 50, 'catalog collects built-in menu commands');
    Check(FindToolbarCommandInfo(Catalog, mcNew, Info) and (Info.Caption <> ''),
      'catalog includes mcNew with caption');
    Check(FindToolbarCommandInfo(Catalog, mcFind, Info) and (Info.Caption <> ''),
      'catalog includes mcFind with caption');
    Check(FindToolbarCommandInfo(Catalog, mcWrap, Info) and Info.IsToggle,
      'catalog marks mcWrap as toggle command');
    Check(FindToolbarCommandInfo(Catalog, mcToolbar, Info) and Info.IsToggle,
      'catalog marks mcToolbar as toggle command');
    Check(FindToolbarCommandInfo(Catalog, mcCustomizeToolbar, Info),
      'catalog includes mcCustomizeToolbar');
    Check(FormatToolbarHint('Find', 0) = 'Find', 'hint without shortcut');
  finally
    Builder.Free;
    Owner.Free;
  end;
end;

begin
  TestCommandMetadataAndIcons;
  TestDefaultAndEditingHelpers;
  TestSettingsRoundTrip;
  TestMenuEntries;
  if Failures = 0 then
    WriteLn('RESULT ok')
  else
  begin
    WriteLn('RESULT failures=', Failures);
    Halt(1);
  end;
end.
