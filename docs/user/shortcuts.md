# Keyboard shortcuts

Menus show the active shortcuts. Open **Settings > Keyboard Shortcuts...** to
change them. On macOS, **About TyEditor**, **Preferences** and **Keyboard
Shortcuts** are in the **TyEditor** application menu.

The shortcut editor groups commands by menu. Built-in commands, enabled plugin
commands and enabled external tools are all listed. Plugin commands appear under
their plugin name and tools under their tool name.

Assigning a key that is already used by one or more commands shows every
conflict. Choose **Yes** to clear the conflicting assignments and use the key for
the selected command, or **No** to leave everything unchanged. Conflicts already
present in settings are marked with `⚠` when the dialog opens.

The editor owns the keys of non-menu actions such as caret movement and
word-wise selection. Assigning one of those keys to a menu command shows a
warning; the menu shortcut takes precedence if you continue. These editor-only
actions are not part of the shortcut editor.

## macOS defaults

The following shortcuts take precedence over the Windows and Linux defaults
listed below. Other commands use the keys in those tables.

| Shortcut | Action |
| --- | --- |
| `Cmd+N` / `Cmd+O` / `Cmd+R` | New / open / reload |
| `Cmd+S` / `Cmd+Shift+S` / `Cmd+Option+S` | Save / save as / save all |
| `Cmd+W` / `Cmd+Shift+T` | Close / reopen tab |
| `Cmd+P` / `Cmd+Shift+P` | Print / print preview |
| `Cmd+Z` / `Cmd+Shift+Z` | Undo / redo |
| `Cmd+X` / `Cmd+C` / `Cmd+V` / `Cmd+A` | Cut / copy / paste / select all |
| `Cmd+D` / `Cmd+Shift+L` / `Cmd+J` | Duplicate / delete / join lines |
| `Cmd+/` / `Cmd+B` / `Cmd+Shift+U` | Toggle comment / matching bracket / uppercase |
| `Cmd+F` / `Cmd+Option+F` | Find / replace |
| `Cmd+G` / `Cmd+Shift+G` | Find next / previous |
| `Cmd+Shift+F` / `Cmd+Option+Shift+F` | Find / replace in files |
| `⌘+` / `⌘−` / `⌘0` | Zoom in / out / reset |
| `Ctrl+Cmd+F` | Toggle full screen |
| `Cmd+,` / `Cmd+Option+K` | Preferences / keyboard shortcuts |
| `Cmd+Q` / `Cmd+H` / `Cmd+Option+H` | Quit / hide TyEditor / hide other apps |

macOS reserves the Quit and Hide shortcuts. The shortcut editor shows
Command (⌘), Shift (⇧), Option (⌥) and Control (⌃). On a US keyboard use
`Cmd+Shift+=` to zoom in. `Ctrl+L` converts text to lowercase and `Cmd+L`
extends the selection by a line.

## Files and tabs

| Shortcut | Action |
| --- | --- |
| `Ctrl+N` | New document |
| `Ctrl+O` | Open file |
| `Ctrl+S` | Save |
| `Ctrl+Shift+S` | Save all |
| `Ctrl+R` | Reload current file |
| `Ctrl+W` | Close current tab |
| `Ctrl+Shift+T` | Reopen the most recently closed tab |
| `Ctrl+P` | Print |
| `Ctrl+Shift+P` | Print preview |

Double-clicking empty space in the tab bar also creates a new document.

## Editing

| Shortcut | Action |
| --- | --- |
| `Ctrl+Z` / `Ctrl+Y` | Undo / redo |
| `Ctrl+X` / `Ctrl+C` / `Ctrl+V` | Cut / copy / paste |
| `Ctrl+A` | Select all |
| `Ctrl+D` | Duplicate line |
| `Ctrl+Shift+L` | Delete line |
| `Ctrl+Shift+Up` / `Ctrl+Shift+Down` | Move line up / down |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | Indent / unindent |
| `Ctrl+Q` | Toggle comment |
| `Ctrl+B` | Go to matching bracket |
| `Ctrl+Shift+U` / `Ctrl+L` | Uppercase / lowercase |
| `Ctrl+J` | Join lines |
| `Ctrl+Alt+Up` / `Ctrl+Alt+Down` | Add caret above / below |

## Search and navigation

| Shortcut | Action |
| --- | --- |
| `Ctrl+F` / `Ctrl+H` | Find / replace |
| `F3` / `Shift+F3` | Find next / previous |
| `Ctrl+Shift+F` / `Ctrl+Shift+H` | Find in files / replace in files |
| `Ctrl+G` | Go to line |
| `F12` | Show search results |
| `F2` | Toggle bookmark |
| `Ctrl+F2` / `Ctrl+Shift+F2` | Next / previous bookmark |
| `Ctrl+Alt+B` | Bookmark list |

## View

| Shortcut | Action |
| --- | --- |
| `F8` | Toggle read-only document map |
| `F11` | Toggle full screen |
| `Ctrl++` / `Ctrl+-` / `Ctrl+0` | Zoom in / out / reset |
| `Ctrl+Alt+G` | Pin current tab |
| `Ctrl+Alt+A` | Toggle always on top |
| `Ctrl+Alt+D` | Toggle dark theme |

## Macros and settings

| Shortcut | Action |
| --- | --- |
| `Ctrl+Alt+R` | Start/stop macro recording |
| `Ctrl+Alt+J` | Play macro |
| `Ctrl+F9` | Play bound macro |
| `Ctrl+Alt+M` | Open macro manager |
| `Ctrl+Alt+P` | Open Preferences |

## Text-editor defaults

TyEditor uses single-caret, non-virtual-space editing by default. `Ctrl+Alt+Up`
and `Ctrl+Alt+Down` explicitly add carets. Copy/cut with no selection does not
operate on the whole line; this is intentional and can be changed in
Preferences.

Menu commands take over the matching editor default key. For example, **Redo**
uses the menu shortcut and the editor's separate `Ctrl+Shift+Z` redo binding is
removed, so the old key no longer performs a hidden action. Editor actions that
have no menu item keep their normal keys.
