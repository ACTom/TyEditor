# Testing and acceptance

## Automated tests

Configure the build environment first (`scripts/env.local.sh` or exported
variables), then:

```bash
./scripts/dev/run-tests.sh
```

The runner builds and executes:

| Test | What it covers |
| --- | --- |
| `tests/testabout` | About dialog metadata, links, localized release notes, credits and license text |
| `tests/testencoding` | Encoding detection and round trips |
| `tests/testfindasync` | Asynchronous find-in-files cancellation and filters |
| `tests/testmacplist.py` | Generated macOS document associations and Finder service |
| `tests/testplugins` | Package/manifest parsing, locales, process runtime, timeouts, malformed responses, PascalScript, install/uninstall, unsafe archives and user override |
| `tests/testtools` | External-tool storage round trip, placeholder expansion, stdin/stdout execution, large input, exit codes, timeout, cancellation and invalid configuration |
| `tests/testsyntax` | Lexer registration, rule validity, filename matching and Markdown rendering before and after parsing |
| `tests/testscrollbars` | Pixel precision across Int64 ranges, viewport changes and scroll events on both axes |
| `tests/testfindfiles` | Find-in-files engine with an explicit directory, mask and query |

`testplugins --bundled` runs only the four bundled PascalScript examples. It can
be cross-compiled and run under Wine or on another platform to verify the
plugins independently of the process-runtime fixtures:

```bash
lazbuild --os=win64 --cpu=x86_64 tests/testplugins.lpi
wine tests/testplugins.exe --bundled
```

`testfindfiles` is not a unit assertion suite; it prints a match count and
requires arguments. The runner invokes it as:

```bash
./tests/testfindfiles "$ROOT" '*.pas' TyEditor
```

Static checks:

```bash
python3 scripts/dev/check-translations.py
python3 scripts/dev/version.py --check TyEditor.lpi src/version.inc
./scripts/dev/check-hardcoded-paths.sh
```

The translation check expects `languages/tyeditor.zh_CN.json` to cover every
`Tr()` string found in the application sources. The hardcoded-path check rejects
machine-specific paths in build/package scripts.

## Manual acceptance

The following checklist is for Linux x86_64/Qt6 unless a platform-specific item
says otherwise.

### 1. Build and launch

1. `./scripts/build.sh` finishes without errors and produces
   `dist/linux-x86_64/TyEditor`.
2. Launch `dist/linux-x86_64/TyEditor`: a `TTyForm` window, title-bar menu, one
   Untitled tab and the status bar appear.
3. Type text: the title gets `*`, and line/column/line count update.
4. Double-click empty tab-bar space: a new Untitled tab opens.
5. Run the binary with two file arguments: both files open in the first
   instance (or new tabs).

### 2. Tabs and session

1. Create two tabs with unsaved text, then exit from the window close button.
   There should be no blocking save prompt.
2. Restart: both tabs, text, active tab, caret, selection and scroll position
   return.
3. Close one modified tab: Save/Discard/Cancel appears; Cancel keeps it.
4. Pin a tab and use Close Others/Close All: the pinned tab is skipped.
5. Reopen a closed tab with `Ctrl+Shift+T`.
6. Check `session.json` and `backups/` in the configuration directory.
7. Kill the process while running; restart and verify the crash-recovery prompt
   and snapshot restore.
8. With a saved session, disable session restore and restart. Verify that a
   single blank tab opens and accepts typed text. Repeat with a file argument
   and verify that the requested file becomes the active tab.
9. Enable session restore, leave a Markdown tab active and quit. Restart and
   open the document map with `F8`. Verify that the same tab is active and its
   Markdown highlighting appears in both panes.
10. On macOS, quit from the Dock with the Markdown tab active. Verify that
    `running.marker` is removed and the next launch restores that tab directly.

### 3. Encoding and EOL

1. Open UTF-8 and UTF-8-with-BOM files; status bar encoding is correct.
2. Open UTF-16 LE/BE with BOM, GBK, Big5, Shift-JIS and EUC-KR files.
3. Reload a legacy file with the correct encoding from the status bar; text is
   readable and saving preserves the chosen encoding.
4. Convert a buffer to UTF-8 and save; verify with an external tool.
5. Change CRLF to LF/CR and inspect the saved file; open a mixed-EOL file and
   verify the status shows Mixed.

### 4. Find and replace

1. `Ctrl+F` pre-fills selected text or the current word.
2. Exercise case, whole-word, regex, wrap and selection-only options.
3. Find All lists matches; double-clicking a result jumps to it.
4. `Ctrl+H` replaces one or all matches; undo still works.
5. `Ctrl+Shift+F` searches a directory with a mask and subdirectories.
6. During a large search, the UI stays responsive; Stop prevents further
   results; results export to text/JSON.
7. `Ctrl+Shift+H` asks for confirmation before replacing in files and preserves
   per-file encoding/EOL.

### 5. Editing, bookmarks and macros

1. Test line duplicate/delete/move, indent/unindent, comment toggle, case
   changes, sort, deduplicate, trim, join/split and multi-caret.
2. Toggle comment in Pascal, SQL, PowerShell, LaTeX and YAML; verify the prefix
   matches the lexer.
3. Add and remove bookmarks, jump to the next and previous bookmark, and test
   the five groups. Jump and delete from the bookmark list, close and reopen
   it, then restart and verify persistence. On macOS, use Find in Files and
   Go to Line, open the list and immediately quit with the list shown or
   hidden. For a deterministic stress test, open the list and close the main
   form in one callback without processing events in between. Check for exit
   code 0 and no exception during Cocoa teardown.
4. Record a macro, play it once and N times, save/load JSON, and play a bound
   macro with `Ctrl+F9`.
5. Go to matching bracket and go to line.

### 6. Syntax highlighting

1. Open files for Java, TypeScript, TSX, Go, Rust, Kotlin, Swift, Objective-C,
   Scala, Dart, Ruby, Perl, PowerShell, R, SQL, YAML, TOML, Dockerfile,
   Makefile, CMake, Diff/Patch, GraphQL, Protobuf, Terraform, Nix, LaTeX, RST,
   AsciiDoc, Groovy, Julia, Haskell, Clojure, Elixir, Erlang, F#, VB.NET, Zsh
   and Fish.
2. Confirm the status bar language and filename-based selection.
3. Check keywords, types, constants, strings, comments, numbers and operators.
4. Switch language manually and disable highlighting; verify Plain text.
5. Open `Makefile`, `Dockerfile` and `CMakeLists.txt` by full filename.
6. Verify unknown extensions use Plain text and do not freeze the editor.

### 7. View and appearance

1. Toggle word wrap, whitespace, line numbers, folding, ruler, bookmark margin,
   minimap and micromap.
2. `F8` opens the read-only document map; scrolling it does not edit or change
   the primary buffer; closing it leaves the document intact.
3. Switch all seven editor color schemes and both light/dark palettes; syntax
   colors and selection/current-line colors update without restart.
4. Switch TyControls interface themes; main window and Find/Replace dialogs
   update.
5. Test zoom, full screen, always on top and tab pinning.

### 8. Plugins

Prerequisite: `python3` is still used by the process-runtime test fixtures
(`slow`, `badresponse` and `override`). The bundled plugins use PascalScript and
need no external interpreter; the PascalScript package must be installed in
Lazarus.

1. Open **Plugins**: Base64 Tools, Text Tools, Caesar Cipher and JSON Formatter
   are listed and enabled on every platform.
2. Select text and run **Base64 Encode**; selection is replaced. Run Decode on
   the result and verify the original text returns.
3. Run **Text Tools > Trim Trailing Spaces** on a document; line endings are
   preserved. Run **Caesar Cipher > Encrypt** then **Decrypt** on a selection and
   verify the original text returns.
4. Run **JSON Formatter > Format JSON** and change the indentation/sort options;
   verify the option dialog and localized labels. Run it on invalid JSON and
   verify that the error message is shown.
5. Run **Base64 Tools > Decode** on invalid Base64 and verify the error message.
6. Install `dist/plugins/sample.base64-1.0.0.typlugin` through **Manage
   Plugins...**; verify user-override behavior, disable/enable, reload and
   uninstall. Confirm the security prompt for user plugins.
7. Verify a PascalScript package runs, reports a localized message and can be
   cancelled from the progress dialog.
8. Break a manifest or remove its `command`; **Plugin Errors** reports it and
   the rest of the plugin menu still works.
9. Set a small `timeout_ms` and a blocking process plugin; verify it is
   terminated and an error dialog appears. Verify the UI remains responsive
   during execution.
10. Verify unknown response actions do not crash the editor and `message`/`log`
    actions behave as documented. Verify zh_CN fallback for a package with only
    `en.json`.

### 9. External tools

1. Open **Tools**: it lists **Manage Tools...** and **Reload Tools**, plus
   **No tools configured** when the list is empty.
2. Create a tool with command `sort`, input **Selection**, output **Replace
   selection**. Select several lines, run it and verify they are sorted; run it
   with no selection and verify the explanatory error.
3. Create a tool with command `echo`, arguments `${file}`, `${line}`, `${col}`,
   `${encoding}` and `${eol}`, input **None**, output **Show in a window**.
   Verify the values, that the window is read-only, and that **Copy** works.
4. Create a tool with command `cat`, argument `${inputfile}`, input **Document**
   and output **Show in a window**; verify the document text appears.
5. Create a tool with command `sleep`, argument `5`, timeout 1 second: verify it
   is terminated and an error dialog appears. Repeat and press **Cancel**.
6. Create a tool with command `false`: verify the exit code and standard error
   are reported. Disable a tool and confirm it disappears from the menu; reorder
   tools and confirm the menu order follows.
7. Break `tools.json` and use **Reload Tools**: **Tool Errors** lists the
   problem, valid tools still load. Verify **Save before** saves a modified
   document. Verify insert/replace outputs mark the document modified.

### 10. Localization

1. Remove the configuration directory and start with `LANG=zh_CN.UTF-8`: the UI
   is Chinese with `language: auto`.
2. Start with `LANG=en_US.UTF-8`: the UI is English.
3. Preferences lists `auto`, English and Simplified Chinese; choosing one and
   restarting applies it.
4. Add `languages/tyeditor.ja.json` with one translation; Preferences discovers
   the new language automatically.
5. Check that new plugin, tool, print and settings strings are translated in the
   Chinese UI.

### 11. Platform and packaging

1. Build `win32` and `win64`; launch the `.exe` on Windows or Wine; check the
   icon, resources and opening a file from Explorer/command line.
2. Build the Windows installer with `ISCC`; install, verify the optional `.txt`
   association and that uninstalling keeps `%APPDATA%\TyEditor`.
3. Build `macos` (or `macos-x86_64` / `macos-aarch64`); open each `.app` on
   its matching architecture, verify `data/`, `languages/` and icons are inside
   `Contents/Resources/`; unsigned first launch may require Finder’s **Open**.
4. Build `linux-aarch64`; check `libQt6Pas.so*` is present and the binary starts
   with `$ORIGIN` RUNPATH on an aarch64 system.
5. Install the Linux desktop entry with `scripts/package/install-desktop.sh` and
   verify the menu entry and icon.


### 12. Printing

1. Open a long document with tabs and long lines; run **File > Print Preview**.
   Verify pagination, wrapping, line numbers, header/footer and margins.
2. Change font, font size, syntax highlighting, margins and page options in the
   preview's right-hand panel; verify the preview and page count update
   immediately. Change the same values in Preferences > Printing and verify a
   new preview uses them.
3. Select lines 101 through 180, ending at the start of line 181. Turn on
   **Selection only** and check the first and last lines, line numbers and
   highlighting. Compare with direct printing of the selection.
4. Set A4 landscape, choose **Narrow** and change only the top margin. Check
   that **Custom** appears and that **Fit Width** follows a window resize.
5. Fill the left, center and right header fields with `%f`, `TyEditor` and `%d`.
   Set the corresponding footer fields to `%t`, `%p / %n` and `%%`. Check the
   alignment on page 2 and try a long file name. Clear the left header only
   and check that the file name disappears. Clear the entire row to restore
   the default. Verify the groups and both rows in English and Chinese in
   Page Setup, Preferences and the preview at its minimum size. Expand
   **Placeholders**, check that all 14 codes are visible, then collapse the
   list. Check that the page and zoom icons are centered and that the minus
   and plus signs share a baseline. Try `%F` opposite a short page number and
   compare `%D` with the containing folder. For an unsaved tab, verify that
   `%F` shows the tab title and `%D` is blank.
6. Choose **Current page**, then **Page range** from 2 to 3 and two copies.
   Check the native dialog, cancel, then shrink the document using
   **Selection only**. Ensure the range stays within the new page count.
7. Reopen the preview and check that the paper and templates persist while
   the job resets to all pages and one copy. Cancel **File > Print** and
   verify the editor is usable. Without a printer the preview should still
   work and direct printing should display an explanatory message.

### 13. Shortcuts and Preferences

1. Open **Settings > Keyboard Shortcuts...**; verify commands are grouped by
   menu, with plugin commands and enabled tools in their own groups.
2. Assign a new combination, close and reopen the dialog, then restart TyEditor
   and verify the menu shows the saved combination.
3. Try to assign a shortcut already used by several commands; verify every
   conflict is listed. Cancel the replacement prompt, then repeat and confirm
   that all conflicting assignments are cleared.
4. Edit `settings.json` by hand to give two commands the same shortcut, reopen
   the dialog and verify both rows show `⚠`.
5. Use **Reset Selected** and **Reset All** and verify defaults return.
6. Cancel the dialog after changing a shortcut and verify the previous value is
   restored.
7. Verify a plugin command shortcut survives **Reload Plugins** and a restart.
   Disable the plugin and verify the setting is retained; enable it again and
   verify the shortcut is restored.
8. Verify an external tool shortcut survives **Reload Tools**. Disable the tool
   and verify the shortcut returns when it is enabled again.
9. Set a menu command to a key used by a non-menu editor action and verify the
   warning appears; the menu shortcut should take precedence.
10. Open Preferences and switch all five categories; verify the pages scroll
    when the window is small, and that backup folder shows the effective default
    path.
11. Change search options in Find/Replace and Find in Files, close both dialogs,
    restart TyEditor and verify the last-used options are restored.
12. On macOS, verify **Preferences...** (`Cmd+,`) and **Keyboard Shortcuts...**
    (`Cmd+Alt+K`) appear in the application menu and no top-level Settings menu
    is shown.
13. On macOS, test the packaged app with Finder's **Open With** menu for
    `.txt`, `.lpr` and `.tfvars`. Quit the app, select a `Makefile` and a
    file with an unknown suffix, and choose **Services → Open with TyEditor**.
    Repeat with the app running and check that each file has a single tab.
    Include spaces, Unicode and `#` in a filename.
14. On macOS, keep the packaged app in the Dock, quit it, then launch it from
    the Dock with the pointer moved away. Watch the blue square from the first
    bounce until the main window appears. Its margins should stay constant and
    match the adjacent icons. To catch a one-frame change, set a symbolic
    breakpoint on `-[NSApplication setApplicationIconImage:]` before launching
    the bundle executable. TyEditor should reach its main window with zero hits.
