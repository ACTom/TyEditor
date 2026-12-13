program testabout;

{$mode objfpc}{$H+}

uses
  Interfaces, SysUtils, tyControls.Dialogs.About, uabout, utranslation, uutils;

procedure Check(ACondition: Boolean; const AMessage: string);
begin
  if not ACondition then
  begin
    WriteLn('FAIL: ', AMessage);
    Halt(1);
  end;
end;

procedure TestAbout;
var
  Dlg: TTyAboutDialog;
  LicenseText, EnglishNotes, EnglishCredits: string;
begin
  Dlg := TTyAboutDialog.Create(nil);
  try
    LoadTranslation('en');
    ConfigureAboutDialog(Dlg, 'en');
    Check((Dlg.Title = 'About TyEditor') and (Dlg.AppName = 'TyEditor'), 'application title');
    Check((Dlg.Version = TyEditorVersion) and (Dlg.Build <> ''), 'version and build');
    Check((Dlg.Developer <> '') and (Dlg.Copyright <> '') and
      (Dlg.Description <> '') and (Dlg.AppIcon.Width > 0), 'application details');
    Check((Pos('https://', Dlg.Homepage) = 1) and
      (Dlg.SupportURL = Dlg.Homepage + '/tree/main/docs/user') and
      (Dlg.IssueURL = Dlg.Homepage + '/issues/new'), 'project links');
    Check(ReadTextFileSafe(FindResourcePath('LICENSE'), LicenseText) and
      (LicenseText <> '') and (Dlg.LicenseText = LicenseText) and
      (Dlg.License = 'Apache License 2.0'), 'full license and short name');
    EnglishNotes := Dlg.ReleaseNotes;
    EnglishCredits := Dlg.Credits;
    Check((Pos(TyEditorVersion, EnglishNotes) > 0) and (Pos('## [', EnglishNotes) = 0),
      'current English release notes only');
    Check(Pos('TyControls', EnglishCredits) > 0, 'component credits');

    LoadTranslation('zh_CN');
    ConfigureAboutDialog(Dlg, 'zh_CN');
    Check(Dlg.Title = '关于 TyEditor', 'translated title without a menu accelerator');
    Check((Pos(TyEditorVersion, Dlg.ReleaseNotes) > 0) and
      (Pos('## [', Dlg.ReleaseNotes) = 0) and (Dlg.ReleaseNotes <> EnglishNotes),
      'current Chinese release notes only');
    Check((Pos('TyControls', Dlg.Credits) > 0) and (Dlg.Credits <> EnglishCredits),
      'translated credits');
  finally
    Dlg.Free;
  end;
end;

begin
  TestAbout;
  WriteLn('RESULT ok');
end.
