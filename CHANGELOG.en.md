# Changelog

All notable changes to **TyEditor** are documented in this file. The project uses
3-part semantic versions (`MAJOR.MINOR.PATCH`).

> 中文版见 [CHANGELOG.md](CHANGELOG.md).

## [0.3.1] — 2026-12-20

- Print Preview now groups paper sizes, orientation, margin presets and custom
  margins. Print all pages, the current page or a range, set the copy count,
  and navigate with larger page and zoom icons.
- Headers and footers each have independent left, center and right fields.
  Expand **Placeholders** to see all 14 codes, including the full file path
  `%F`, directory `%D` and page number `%p`. Page Setup, Preferences and the
  preview share these settings.
- Fixed missing text and extra trailing lines when printing a selection.
  Long lines respect the margins, and choosing all pages after canceling
  a range now restores the full document.
- Fixed a crash on macOS when quitting TyEditor immediately after opening the
  bookmark list. Join Lines now joins the current and next lines without a
  selection and supports undoing a multi-line join in one step.
- Introduced a new orange-red marker icon. The About dialog now includes
  release notes in English and Chinese, acknowledgments and license details.

## [0.3.0] — 2026-12-13

- Added a toolbar with Lucide icons. Toggle it from the View menu or right-click
  it and choose Customize Toolbar to search for commands, add or remove buttons
  and separators, drag them into order, and preview the layout.
- Customize Toolbar and the Appearance preferences offer 16, 20, and 24 pixel
  icons. Show icons alone, text alone, or labels beside or below the icons.
  TyEditor remembers the layout and display settings between sessions.
- The F8 document map now uses ATSynEdit 2.30's line-change notifications.
  This release was built with TyControls at `894497a2`.

## [0.2.3] — 2026-12-09

- macOS now uses the bundled Dock icon from the first frame, fixing the brief
  size change during launch.
- Fixed the missing-parent-window error for `AppSizerPanel` that could appear
  on macOS when starting with session restore turned off.
- Quitting from the macOS Dock now saves the session and clears the running
  marker, so the next launch can restore tabs without a crash-recovery prompt.
- Fixed a crash when restoring a Markdown tab or opening the F8 document map.
  Both views display text immediately and apply highlighting as soon as the
  syntax data for each line is ready.
- Updated to TyControls `main` (`c297378d`). The editor and F8 document map
  keep 64-bit pixel positions and scale the thumb only when the document
  exceeds the scrollbar's range. Line and page scrolling retain their exact
  pixel steps even in large files.

## [0.2.2] — 2026-12-05

- The editor and F8 document map now use 64-bit pixel positions directly.
  Removing range scaling preserves single-pixel precision on both axes for
  large files. Builds require TyControls with `Int64` scrollbars.
- Finder now offers TyEditor as an alternative editor for text and source
  files under **Open With**. The macOS build combines the bundled lexer
  extensions with common text formats to register 179 extensions.
- Finder's **Services → Open with TyEditor** accepts multiple files, including
  files with unknown or missing extensions. Opening a file again selects its
  existing tab.
- Fixed the Dock icon growing on launch. Both READMEs now show a screenshot
  of TyEditor running on macOS.
- Both Windows installers now share one Inno Setup script. Release packaging
  checks for the x86 and native x64 installers and includes both in the
  SHA-256 manifest.

## [0.2.1] — 2026-12-03

- On macOS, About TyEditor now appears in the application menu. Common editing
  and file commands use ⌘ shortcuts. Custom shortcuts can no longer override
  the system shortcuts for quitting and hiding apps.
- Fixed a macOS startup crash and a distorted app icon in Finder's list view.
- The editor and F8 document map now use TyControls scrollbars that follow the
  active theme. Scrollbars and the status bar have square corners, and the
  document map title has more space to its left.
- Closing a tab now frees its editor. Line comments toggle across the whole
  selection and can be undone in one step.
- Builds require ATSynEdit 2.29 or later with custom scrollbar support. The
  macOS build scripts now work with the system versions of Bash and strip.

## [0.2.0] — 2026-11-06

The first feature release after 0.1.0: printing and print preview, a keyboard
shortcuts editor, plugins v1 and external tools, plus a redesigned Preferences
dialog. It also fixes Windows icons, Wayland modal windows and macOS icons.

### Added

- Printing, print preview and page setup: line numbers, word wrap, header and
  footer, page margins, print font, and printing the selection only.
- The print preview is split into a page area and a settings panel. Changing the
  font, size, line numbers, wrapping, header, footer, selection or margins
  re-flows the preview immediately; both the whole document and the selection
  are kept so they can be switched at any time. Pages are centred horizontally
  in the preview area, and the bottom toolbar spans only the preview area.
- Syntax-highlighted printing: colours and bold/italic styles are taken from the
  EControl lexer, and light syntax colours are adapted to a white background.
- Keyboard shortcuts editor: every command can be rebound, with conflict
  replacement, per-entry and global reset, and persistence. Plugin and external
  tool commands share the same command registry, and editor key bindings stay in
  sync with menu shortcuts.
- Plugins v1: `.typlugin` packages with a manifest, process and PascalScript
  runtimes, a JSON request/response boundary, install/enable/reload/uninstall,
  plugin options, translations and compatibility checks. Plugins run in the
  background and report failures without disturbing the editor.
- Four built-in PascalScript example plugins: Base64, Text Tools, Caesar and
  JSON Formatter. Reloading a plugin keeps the current interface language.
- External tools: commands configured in `tools.json`, placeholders such as
  `${file}` and `${line}`, background execution with cancellation and timeouts,
  the selection or document on standard input, and standard output handling.
  The tool manager and dynamic Tools menu are separate from plugins.
- Drag files onto the main window to open them: one file opens one tab, several
  files open several tabs, an already open file switches to its tab, and
  non-file content is ignored.
- 58 built-in syntax lexers: 19 EControl lexers and 39 TyEditor language
  definitions, selected automatically by file extension.
- On macOS, Preferences and Keyboard Shortcuts are placed in the application
  menu instead of a top-level Settings menu.

### Changed

- The version is now 0.2.0. macOS builds are no longer universal: `macos-x86_64`
  and `macos-aarch64` are built separately, with matching build targets.
- Preferences were redesigned with category navigation and scrollable pages, a
  Printing category and Restore Defaults. The default search page was removed;
  Find and Find in Files remember their own last options. The backup directory
  shows the actual default path. The TyEditor colour scheme was renamed to
  GitHub with migration of the old setting. Save Settings Now was removed, and
  Copy File Path moved to the File menu.
- The About dialog now shows only the name, version, a short description,
  copyright and licence. Third-party notices are still included in the release
  packages.
- The built-in example plugins moved from Python to PascalScript so they run on
  every supported platform again; the External Formatter example, which
  duplicated external tools, was removed.
- Windows icons and resources now use Lazarus's standard mechanism:
  `ResourceType=res` and `Icon=0` in the project, with `TyEditor.ico` in the
  project root. The hand-written `.rc` file and the `RESCOMP` requirement were
  removed.
- The macOS icon follows the Big Sur grid: 824/1024 content, rounded mask, a
  slight shadow and Retina ICNS types.
- The dependency documentation now requires Lazarus 4.8 or later.

### Fixed

- On Wayland (KDE Plasma / KWin), opening or closing a modal dialog made the
  main window disappear and reappear centred on screen. Wayland has no
  client-side always-on-top request, but LCL clears and restores `fsStayOnTop`
  around every modal window, and the Qt6 implementation does that with
  `setWindowFlags`, which destroys and recreates the native `xdg_toplevel`. The
  widgetset no longer uses `fsStayOnTop` on Wayland; X11, Windows and macOS
  behave as before.
- Windows i386 cross builds could not find the dependency source directories.
- Building with the Lazarus 4.8 release failed: the code now uses its FileUtil
  directory signatures, a duplicate unit entry in the project file was removed,
  and Linux tests use Qt6 consistently.
- After reloading a plugin, its name, description and command titles fell back
  to English.
- Built-in example plugins failed only when their process was started on
  Windows and similar platforms; their manifests now declare Linux only, and
  the plugin manager shows them as incompatible and disabled.
- The print preview's bottom toolbar spanned the whole window and its buttons
  moved around; the toolbar now covers only the preview area and the buttons are
  fixed at the bottom of the settings panel.

### Build

- Added a release packaging script that bundles the Linux, Windows and both
  macOS architectures and writes `dist/SHA256SUMS`.
- Added Windows x86_64, Linux aarch64 and separate macOS architecture build
  targets, with cross-compilation notes.

## [0.1.0] — 2026-10-18

The first public release: tabbed editing, session restore, encoding detection
and conversion, find and replace, find in files, macros, bookmarks, folding,
syntax highlighting, seven editor colour schemes and a Windows installer.
