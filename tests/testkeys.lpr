program testkeys;
{$mode objfpc}{$H+}

uses
  Interfaces, SysUtils, Classes, Menus, LCLProc, LCLType,
  ATSynEdit_Keymap, ATSynEdit_Commands,
  ucommands, usettings, ukeybindings, ueditorkeymap, umenubuilder;

var
  Failures: Integer = 0;

procedure Check(ACond: Boolean; const AMessage: string);
begin
  if not ACond then
  begin
    Inc(Failures);
    WriteLn('FAIL: ', AMessage);
  end;
end;

function AddCommand(AParent: TMenuItem; AOwner: TComponent;
  const AID, ACaption, AGroup: string; ASource: TCommandSource;
  ADefault: TShortCut): TCommandMenuItem;
begin
  Result := TCommandMenuItem.Create(AOwner);
  Result.Caption := ACaption;
  Result.CommandID := AID;
  Result.CommandGroup := AGroup;
  Result.CommandSource := ASource;
  Result.DefaultShortCut := ADefault;
  if ADefault <> 0 then
    Result.ShortCut := ADefault;
  AParent.Add(Result);
end;

function HasConflict(const AItems: TShortcutConflictArray;
  const AID: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(AItems) do
    if AItems[i].ID = AID then
      Exit(True);
  Result := False;
end;

type
  TMenuObserver = class
    Command: TMenuCmd;
    Group: Integer;
    procedure OnCommand(Sender: TObject);
    procedure OnGroup(Sender: TObject);
  end;

procedure TMenuObserver.OnCommand(Sender: TObject);
begin
  Command := TMenuCmd(TMenuItem(Sender).Tag);
end;

procedure TMenuObserver.OnGroup(Sender: TObject);
begin
  Group := TMenuItem(Sender).Tag;
end;

procedure CheckMenuDispatch(AOwner: TComponent; AObserver: TMenuObserver);
var
  Cmd: TMenuCmd;
  Item, Search: TMenuItem;
  ID: string;
  I, GroupCount: Integer;
begin
  for Cmd := Succ(mcNone) to High(TMenuCmd) do
  begin
    { These are added dynamically when the main form loads schemes/tools. }
    if Cmd in [mcImportScheme, mcExportScheme, mcEditScheme, mcManageTools,
      mcReloadTools] then Continue;
    ID := ShortcutCommandID(Cmd);
    Item := AOwner.FindComponent(ID) as TMenuItem;
    Check(Assigned(Item) and Assigned(Item.Parent), 'menu entry ' + ID);
    if Item = nil then Continue;
    Check((Item is TCommandMenuItem) and (TCommandMenuItem(Item).CommandID = ID),
      'shortcut ID ' + ID);
    AObserver.Command := mcNone;
    Item.Click;
    Check(AObserver.Command = Cmd, 'dispatch ' + ID);
  end;
  Item := AOwner.FindComponent(ShortcutCommandID(mcBookmarkList)) as TMenuItem;
  if (Item = nil) or (Item.Parent = nil) then Exit;
  Search := Item.Parent;
  GroupCount := 0;
  for I := 0 to Search.Count - 1 do
  begin
    Item := Search[I];
    if (Item is TCommandMenuItem) or (Item.Caption = '-') then Continue;
    Inc(GroupCount);
    AObserver.Group := 0;
    Item.Click;
    Check(AObserver.Group = GroupCount, 'dispatch bookmark group ' + IntToStr(GroupCount));
  end;
  Check(GroupCount = 5, 'all bookmark groups');
end;

procedure CheckPlatformMenu;
const
  Primary = {$IFDEF LCLCocoa}scMeta{$ELSE}scCtrl{$ENDIF};
var
  Owner: TComponent;
  Builder: TMenuBuilder;
  Observer: TMenuObserver;
  AboutItem: TMenuItem;
  Settings: TAppSettings;
  Manager: TShortcutManager;
begin
  Owner := TComponent.Create(nil);
  Observer := TMenuObserver.Create;
  Builder := TMenuBuilder.Create(Owner, @Observer.OnCommand, @Observer.OnGroup);
  Settings := TAppSettings.Create;
  Manager := TShortcutManager.Create(Settings);
  try
    Builder.Build;
    CheckMenuDispatch(Owner, Observer);
    AboutItem := Owner.FindComponent(ShortcutCommandID(mcAbout)) as TMenuItem;
    Manager.CaptureDefaults(Builder.MainMenu.Items);
    {$IFDEF LCLCocoa}
    Manager.CaptureDefaults(Builder.SettingsMenu);
    Check(Builder.SettingsMenu.Items[0] = AboutItem, 'About leads the application menu');
    Check(Manager.CurrentShortcut(mcPreferences) = ShortCut(VK_OEM_COMMA, [ssMeta]),
      'Cmd+comma opens preferences');
    Check(Manager.CurrentShortcut(mcRedo) = ShortCut(VK_Z, [ssMeta, ssShift]),
      'Cmd+Shift+Z redoes');
    Check(Manager.CurrentShortcut(mcSaveAs) = ShortCut(VK_S, [ssMeta, ssShift]),
      'Cmd+Shift+S saves as');
    Check(Manager.CurrentShortcut(mcZoomIn) = ShortCut(VK_OEM_PLUS, [ssMeta, ssShift]),
      'Cmd+plus zooms in');
    Check(ShortcutDisplay(Manager.CurrentShortcut(mcCopy)) = '⌘C',
      'Copy shows the Command modifier');
    Check(Length(Manager.Conflicts('', ShortCut(VK_Q, [ssMeta]))) = 0,
      'native Cmd+Q is free for Quit');
    Check(Length(Manager.Conflicts('', ShortCut(VK_H, [ssMeta]))) = 0,
      'native Cmd+H is free for Hide');
    Settings.Shortcuts.Values[ShortcutCommandID(mcComment)] :=
      ShortCutToText(ShortCut(VK_Q, [ssMeta]));
    Check(Manager.CurrentShortcut(mcComment) = Manager.DefaultShortcut(mcComment),
      'a saved override cannot shadow native Quit');
    {$ELSE}
    Check((AboutItem <> nil) and (AboutItem.Parent.Caption = '&Help'), 'About in Help');
    Check(Manager.CurrentShortcut(mcRedo) = ShortCut(VK_Y, [ssCtrl]), 'Ctrl+Y redoes');
    Check(Manager.CurrentShortcut(mcComment) = ShortCut(VK_Q, [ssCtrl]),
      'Ctrl+Q toggles comments');
    {$ENDIF}
    Check(Manager.CurrentShortcut(mcCopy) = (Primary or VK_C), 'platform copy');
    Check(Manager.CurrentShortcut(mcPaste) = (Primary or VK_V), 'platform paste');
    Check(Manager.CurrentShortcut(mcCut) = (Primary or VK_X), 'platform cut');
    Check(Manager.CurrentShortcut(mcSelectAll) = (Primary or VK_A), 'platform select all');
    Check(Manager.CurrentShortcut(mcUndo) = (Primary or VK_Z), 'platform undo');
    Check(Manager.CurrentShortcut(mcClose) = (Primary or VK_W), 'platform close tab');
    Check(Length(Manager.ValidateConflicts) = 0, 'menu defaults have no duplicates');
  finally
    Manager.Free;
    Settings.Free;
    Builder.Free;
    Observer.Free;
    Owner.Free;
  end;
end;

var
  Owner: TComponent;
  Root, Sub: TMenuItem;
  NewItem, OpenItem, PluginItem, ToolItem: TCommandMenuItem;
  Settings: TAppSettings;
  Manager: TShortcutManager;
  Conflicts: TShortcutConflictArray;
  EditorMap: TATKeymap;
  NewID, OpenID, PluginID, ToolID: string;
  NewKey, OpenKey, PluginKey, ToolKey: TShortCut;
begin
  CheckPlatformMenu;
  Owner := TComponent.Create(nil);
  Settings := TAppSettings.Create;
  Manager := TShortcutManager.Create(Settings);
  try
    NewID := ShortcutCommandID(mcNew);
    OpenID := ShortcutCommandID(mcOpen);
    PluginID := PluginShortcutID('sample.texttools', 'upper');
    ToolID := ToolShortcutID('tool-1234');
    NewKey := ShortCut(Ord('N'), [ssCtrl]);
    OpenKey := ShortCut(Ord('O'), [ssCtrl]);
    PluginKey := ShortCut(Ord('U'), [ssCtrl, ssAlt]);
    ToolKey := ShortCut(Ord('1'), [ssCtrl, ssAlt]);

    Check(NewID = 'cmd_mcNew', 'built-in id is backward compatible');
    Check(PluginID = 'plugin:sample.texttools:upper', 'plugin id namespace');
    Check(ToolID = 'tool:tool-1234', 'tool id namespace');

    Root := TMenuItem.Create(Owner);
    Sub := TMenuItem.Create(Owner);
    Root.Add(Sub);
    NewItem := AddCommand(Sub, Owner, NewID, '&New', '', csBuiltin, NewKey);
    OpenItem := AddCommand(Sub, Owner, OpenID, '&Open', '', csBuiltin, OpenKey);
    PluginItem := AddCommand(Sub, Owner, PluginID, 'Upper', 'Plugins — Demo',
      csPlugin, 0);
    ToolItem := AddCommand(Sub, Owner, ToolID, 'Format', 'Tools — Demo',
      csTool, 0);

    Manager.CaptureDefaults(Root, 'File');
    Check(Manager.DefaultShortcut(NewID) = NewKey, 'default New captured');
    Check(Manager.DefaultShortcut(OpenID) = OpenKey, 'default Open captured');
    Check(Manager.DefaultShortcut(PluginID) = 0, 'plugin has no default');
    Check(Manager.DefaultShortcut(ToolID) = 0, 'tool has no default');

    Settings.Shortcuts.Values[NewID] :=
      ShortCutToText(ShortCut(Ord('M'), [ssCtrl, ssShift]));
    Check(Manager.CurrentShortcut(NewID) = ShortCut(Ord('M'), [ssCtrl, ssShift]),
      'saved override read back');
    Check(not Manager.HasOverride(OpenID), 'Open has no override');

    Manager.SetShortcut(PluginID, PluginKey);
    Manager.SetShortcut(ToolID, ToolKey);
    Check(Manager.CurrentShortcut(PluginID) = PluginKey,
      'plugin override read back');
    Check(Manager.CurrentShortcut(ToolID) = ToolKey,
      'tool override read back');

    Conflicts := Manager.Conflicts(OpenID, PluginKey);
    Check(Length(Conflicts) = 1, 'plugin conflict count');
    Check(HasConflict(Conflicts, PluginID), 'plugin conflict listed');
    Check(Conflicts[0].Group = 'Plugins — Demo', 'plugin group kept');

    Manager.SetShortcut(NewID, OpenKey);
    Manager.SetShortcut(PluginID, OpenKey);
    Manager.SetShortcut(ToolID, OpenKey);
    Conflicts := Manager.Conflicts(NewID, OpenKey);
    Check(Length(Conflicts) = 3, 'all conflicts returned for New');
    Check(HasConflict(Conflicts, OpenID), 'Open conflict listed');
    Check(HasConflict(Conflicts, PluginID), 'plugin conflict listed too');
    Check(HasConflict(Conflicts, ToolID), 'tool conflict listed too');

    Conflicts := Manager.ValidateConflicts;
    Check(Length(Conflicts) = 4, 'all duplicate menu commands reported');

    Manager.SetShortcut(NewID, NewKey);
    Manager.SetShortcut(OpenID, OpenKey);
    Manager.SetShortcut(PluginID, PluginKey);
    Manager.SetShortcut(ToolID, ToolKey);
    Manager.Apply(Root);
    Check(NewItem.ShortCut = NewKey, 'apply restores built-in default');
    Check(OpenItem.ShortCut = OpenKey, 'apply keeps built-in default');
    Check(PluginItem.ShortCut = PluginKey, 'apply writes plugin override');
    Check(ToolItem.ShortCut = ToolKey, 'apply writes tool override');
    Check(NewItem.DefaultShortCut = NewKey, 'default is not overwritten');

    EditorMap := CreateManagedEditorKeymap;
    try
      Check(EditorMap.IndexOf(cCommand_Undo) < 0, 'editor undo key removed');
      Check(EditorMap.IndexOf(cCommand_Redo) < 0, 'editor redo key removed');
      Check(EditorMap.IndexOf(cCommand_TextDuplicateLine) < 0,
        'editor duplicate-line key removed');
      Check(EditorMap.IndexOf(cCommand_TextDeleteLine) < 0,
        'editor delete-line key removed');
      Check(EditorMap.IndexOf(cCommand_ClipboardCopy) < 0,
        'editor copy key removed');
      Check(EditorMap.IndexOf(cCommand_SelectAll) < 0,
        'editor select-all key removed');
      Check(EditorMap.IndexOf(cCommand_SelectWords) >= 0,
        'non-menu editor key retained');
      Check(EditorKeyConflictName(EditorMap, ShortCut(Ord('Y'), [ssCtrl])) = '',
        'removed old Ctrl+Y is not reported');
      Check(EditorKeyConflictName(EditorMap, scXControl or VK_L) <> '',
        'editor expand-selection shortcut is reported');
      Check(EditorKeyConflictName(EditorMap, 0) = '',
        'empty editor conflict query');
    finally
      EditorMap.Free;
    end;

    Manager.UnregisterSource(csPlugin);
    Conflicts := Manager.Conflicts(NewID, PluginKey);
    Check(Length(Conflicts) = 0, 'unregistered plugin no longer conflicts');
    Check(Manager.HasOverride(PluginID), 'plugin setting is retained');
    Manager.RegisterCommand(PluginID, 'Upper', 'Plugins — Demo', csPlugin, 0);
    Check(Manager.CurrentShortcut(PluginID) = PluginKey,
      'plugin setting restored after re-register');

    Manager.SetShortcut(NewID, 0);
    Check(Manager.CurrentShortcut(NewID) = 0,
      'empty override clears shortcut');
    Check(Settings.Shortcuts.Values[NewID] = 'none',
      'empty override stored as none');

    Manager.ResetShortcut(NewID);
    Check(Manager.CurrentShortcut(NewID) = NewKey,
      'reset restores default');

    Manager.ResetAll;
    Check(Settings.Shortcuts.Count = 0, 'reset all clears overrides');

    Check(Manager.Conflict(mcNew, 0) = mcNone,
      'empty shortcut never conflicts');

    Manager.SetShortcut(NewID, PluginKey);
    Check(Manager.Conflict(mcNew, PluginKey) = mcNone,
      'plugin-only conflict does not masquerade as a built-in command');
  finally
    Manager.Free;
    Settings.Free;
    Owner.Free;
  end;

  if Failures = 0 then
    WriteLn('RESULT ok')
  else
    WriteLn('RESULT failures=', Failures);
  if Failures <> 0 then
    Halt(1);
end.
