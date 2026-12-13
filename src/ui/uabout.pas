unit uabout;

{$mode objfpc}{$H+}

interface

uses
  tyControls.Dialogs.About;

procedure ConfigureAboutDialog(ADialog: TTyAboutDialog; const ALanguage: string);

implementation

uses
  SysUtils, StrUtils, uutils, utranslation;

const
  ProjectURL = 'https://github.com/ACTom/TyEditor';

function ReadReleaseNotes(const AFileName, AWordSeparator: string): string;
var
  Text, Heading: string;
  StartPos, EndPos: SizeInt;
begin
  Result := '';
  if not ReadTextFileSafe(FindResourcePath(AFileName), Text) then Exit;
  // Match the running version even if the changelog has newer entries.
  Text := LineEnding + AdjustLineBreaks(Text);
  Heading := LineEnding + '## [' + TyEditorVersion + ']';
  StartPos := Pos(Heading, Text);
  if StartPos = 0 then Exit;
  Inc(StartPos, Length(Heading));
  EndPos := PosEx(LineEnding + '## ', Text, StartPos);
  if EndPos = 0 then EndPos := Length(Text) + 1;

  // The dialog displays plain text. Let its memo wrap the bullet points.
  Result := 'TyEditor ' + TyEditorVersion + TrimRight(Copy(Text, StartPos, EndPos - StartPos));
  Result := StringReplace(Result, LineEnding + '  ', AWordSeparator, [rfReplaceAll]);
  Result := StringReplace(Result, LineEnding + '- ', LineEnding + '• ', [rfReplaceAll]);
  Result := StringReplace(Result, '`', '', [rfReplaceAll]);
end;

function AboutCredits: string;
begin
  Result := Tr('Thank you to everyone who contributes code, tests TyEditor and reports issues.') +
    LineEnding + LineEnding +
    Tr('Development tools') + ' — Lazarus, Free Pascal' + LineEnding +
    Tr('Interface and graphics') + ' — TyControls, BGRABitmap, Lucide' + LineEnding +
    Tr('Text editing') + ' — ATSynEdit, ATSynEdit_Ex, ATFlatControls' + LineEnding +
    Tr('Syntax highlighting') + ' — EControl' + LineEnding +
    Tr('Character encoding') + ' — EncConv' + LineEnding +
    Tr('Plugin runtime') + ' — RemObjects Pascal Script' + LineEnding + LineEnding +
    Tr('See THIRD_PARTY_NOTICES.md for third-party licenses and attribution.');
end;

procedure ConfigureAboutDialog(ADialog: TTyAboutDialog; const ALanguage: string);
var
  IconPath, LicenseText, Notes: string;
begin
  ADialog.Title := Tr('About TyEditor');
  ADialog.AppName := 'TyEditor';
  ADialog.Developer := 'ACTom';
  ADialog.Version := TyEditorVersion;
  ADialog.Build := StringReplace({$I %DATE%}, '/', '-', [rfReplaceAll]);
  ADialog.Description := Tr('A lightweight, multi-tab text editor for Linux, Windows and macOS.');
  ADialog.Copyright := '© 2026 TyEditor contributors';
  ADialog.Homepage := ProjectURL;
  ADialog.SupportURL := ProjectURL + '/tree/main/docs/user';
  ADialog.IssueURL := ProjectURL + '/issues/new';

  Notes := '';
  if SameText(ALanguage, 'zh_CN') then
    Notes := ReadReleaseNotes('CHANGELOG.md', '');
  if Notes = '' then
    Notes := ReadReleaseNotes('CHANGELOG.en.md', ' ');
  ADialog.ReleaseNotes := Notes;
  ADialog.Credits := AboutCredits;
  ADialog.License := 'Apache License 2.0';
  ReadTextFileSafe(FindResourcePath('LICENSE'), LicenseText);
  ADialog.LicenseText := LicenseText;

  // Cocoa uses the bundle's Dock icon and can leave Application.Icon empty.
  IconPath := FindResourcePath('data/icons/tyeditor-128.png');
  if IconPath <> '' then
    try
      ADialog.AppIcon.LoadFromFile(IconPath);
    except
      ADialog.AppIcon.Clear;
    end;
end;

end.
