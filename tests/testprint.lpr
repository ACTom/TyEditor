program testprint;
{$mode objfpc}{$H+}

uses
  Interfaces, SysUtils, Classes, Graphics, usettings, uprint;

var
  Failures: Integer = 0;
  Lines: TStringList;
  Options: TPrintOptions;
  Bmp: TBitmap;
  Layout: TPrintLayout;
  I, W, H: Integer;
  Job: TPrintJob;
  Doc: TPrintDocument;
  Dir: string;
  Settings: TAppSettings;
  TempFile: string;
  Stamp: TDateTime;
  Legacy: TStringList;

procedure Check(ACond: Boolean; const AMessage: string);
begin
  if not ACond then
  begin
    Inc(Failures);
    WriteLn('FAIL: ', AMessage);
  end;
end;

function HasInk(ALeft, ATop, ARight, ABottom: Integer): Boolean;
var
  X, Y: Integer;
begin
  for Y := ATop to ABottom - 1 do
    for X := ALeft to ARight - 1 do
      if ColorToRGB(Bmp.Canvas.Pixels[X, Y]) <> ColorToRGB(clWhite) then Exit(True);
  Result := False;
end;

begin
  Lines := TStringList.Create;
  Bmp := TBitmap.Create;
  try
    for I := 1 to 120 do
      Lines.Add(Format('Line %d: ', [I]) + StringOfChar('x', 140));
    Options := Default(TPrintOptions);
    Options.PaperSize := 'A4';
    GetPrintPageGeometry(Options, W, H);
    Check((W = 794) and (H = 1123), 'A4 portrait at 96 dpi');
    Options.PaperSize := 'Letter';
    Options.Landscape := True;
    GetPrintPageGeometry(Options, W, H);
    Check((W = 1056) and (H = 816), 'Letter landscape at 96 dpi');

    Job := MakePrintJob(ppAll, 7, 4, 2, 3, 2);
    Check((Job.FirstPage = 1) and (Job.LastPage = 7) and (Job.Copies = 2), 'all pages');
    Job := MakePrintJob(ppCurrent, 7, 4, 2, 3, 1);
    Check((Job.FirstPage = 4) and (Job.LastPage = 4), 'current page');
    Job := MakePrintJob(ppRange, 7, 4, 2, 9, 0);
    Check((Job.FirstPage = 2) and (Job.LastPage = 7) and (Job.Copies = 1), 'bounded range');
    Job := MakePrintJob(ppRange, 2, 1, 5, 6, 1);
    Check((Job.FirstPage = 2) and (Job.LastPage = 2), 'repaginated range');

    Stamp := EncodeDate(2026, 5, 6) + EncodeTime(9, 41, 0, 0);
    Dir := ExpandFileName('中文 folder %d');
    Doc := Default(TPrintDocument);
    Doc.Title := 'file%p.txt';
    Doc.FullPath := IncludeTrailingPathDelimiter(Dir) + Doc.Title;
    Doc.Encoding := 'UTF-8';
    Doc.Language := 'Pascal';
    Doc.LineEnding := 'LF';
    Doc.LineCount := 245;
    Check(ExpandPageText('%f %p/%n %% %? %', Doc, 2, 8, Stamp) =
      'file%p.txt 2/8 % %? %', 'expand tokens once and preserve unknown symbols');
    Check(ExpandPageText('%d %t', Doc, 1, 1, Stamp) =
      DateToStr(Stamp) + ' 09:41', 'fixed print timestamp');

    Check(ExpandPageText('%F|%D|%b|%e', Doc, 2, 8, Stamp) =
      Doc.FullPath + '|' + Dir + '|file%p|txt', 'file parts are not expanded recursively');
    Check(ExpandPageText('%c %l %r %L', Doc, 2, 8, Stamp) =
      'UTF-8 Pascal LF 245', 'document properties are independent of the page and selection');
    Doc.Title := 'archive.tar.gz';
    Check(ExpandPageText('%b|%e', Doc, 1, 1, Stamp) = 'archive.tar|gz', 'last extension');
    Doc.Title := '.gitignore';
    Check(ExpandPageText('%b|%e', Doc, 1, 1, Stamp) = '.gitignore|', 'hidden file');
    Doc := Default(TPrintDocument);
    Doc.Title := 'Untitled 1';
    Check(ExpandPageText('%F|%D|%b|%e', Doc, 1, 1, Stamp) =
      'Untitled 1||Untitled 1|', 'unsaved document does not leak a working directory');

    TempFile := GetTempFileName('', 'typr');
    Settings := TAppSettings.Create;
    try
      Legacy := TStringList.Create;
      try
        Legacy.Text := '{"print_header_text":"%f (%d)","print_footer_text":"%p / %n"}';
        Legacy.SaveToFile(TempFile);
      finally
        Legacy.Free;
      end;
      Settings.LoadFromFile(TempFile);
      Check((Settings.PrintHeaderText[pzLeft] = '%f (%d)') and
        (Settings.PrintFooterText[pzCenter] = '%p / %n') and
        (Settings.PrintHeaderText[pzCenter] = '') and (Settings.PrintFooterText[pzLeft] = ''),
        'existing templates keep their original alignment');
      Settings.PrintPaperSize := 'A3';
      Settings.PrintLandscape := True;
      Settings.PrintHeaderText[pzCenter] := 'Middle';
      Settings.PrintHeaderText[pzRight] := '%t';
      Settings.PrintFooterText[pzLeft] := 'Draft';
      Settings.PrintFooterText[pzRight] := '%%';
      Settings.SaveToFile(TempFile);
      FreeAndNil(Settings);
      Settings := TAppSettings.Create;
      Settings.LoadFromFile(TempFile);
      Options := PrintOptionsFromSettings(Settings);
      Check((Options.PaperSize = 'A3') and Options.Landscape and
        (Options.HeaderText[pzLeft] = '%f (%d)') and
        (Options.HeaderText[pzCenter] = 'Middle') and (Options.HeaderText[pzRight] = '%t') and
        (Options.FooterText[pzLeft] = 'Draft') and (Options.FooterText[pzCenter] = '%p / %n') and
        (Options.FooterText[pzRight] = '%%'), 'paper and six templates round-trip');
    finally
      Settings.Free;
      DeleteFile(TempFile);
    end;

    Options.PaperSize := 'A4';
    Options.Landscape := False;
    Options.LineNumbers := True;
    Options.WrapLines := True;
    Options.Header := True;
    Options.Footer := True;
    Options.SelectionOnly := False;
    Options.SyntaxHighlighting := False;
    Options.MarginLeft := 15;
    Options.MarginTop := 15;
    Options.MarginRight := 15;
    Options.MarginBottom := 15;
    Options.FontName := 'Courier New';
    Options.FontSize := 10;
    Options.TabSize := 4;

    Doc.Title := 'Test document';
    Bmp.SetSize(8, 8);
    Layout := TPrintLayout.Create(Lines, Options, Bmp.Canvas, 0, Lines.Count - 1,
      794, 1123);
    try
      Check(Layout.PageCount > 1, 'long document paginates');
      Check(Layout.PageWidth = 794, 'page width preserved');
      for I := 0 to Layout.PageCount - 1 do
        Layout.DrawPage(Bmp.Canvas, I, 0, 0, 1, 1, I + 1, Layout.PageCount, Doc);
    finally
      Layout.Free;
    end;
    Layout := MakePrintLayout(Lines, Options, 500, nil);
    try
      Check(Layout.PageCount > 1, 'selection starting at line 501 keeps its text');
    finally
      Layout.Free;
    end;
    Lines.Clear;
    Lines.Add(StringOfChar('M', 80));
    Options.LineNumbers := False;
    Options.WrapLines := False;
    Bmp.SetSize(1000, 600);
    Layout := TPrintLayout.Create(Lines, Options, Bmp.Canvas, 0, 0, 500, 300);
    try
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Check(HasInk(114, 114, 160, 150) and HasInk(480, 114, 520, 150) and
        HasInk(840, 114, 886, 150), 'left, center and right header');
      Check(HasInk(114, 440, 160, 486) and HasInk(480, 440, 520, 486) and
        HasInk(840, 440, 886, 486), 'left, center and right footer');
      Doc.FullPath := StringOfChar('M', 38);
      Options.HeaderText[pzLeft] := '%F';
      Options.HeaderText[pzCenter] := '';
      Options.HeaderText[pzRight] := '%p';
      Layout.SetTemplates(Options.HeaderText, Options.FooterText);
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Check(HasInk(530, 114, 600, 150) and HasInk(860, 114, 886, 150),
        'a long path can use the space before a short page number');
      Doc.FullPath := '';
      Options.HeaderText[pzLeft] := '%f';
      Options.HeaderText[pzCenter] := StringOfChar('M', 80);
      Options.HeaderText[pzRight] := StringOfChar('W', 80);
      Layout.SetTemplates(Options.HeaderText, Options.FooterText);
      Doc.Title := StringOfChar('X', 80);
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Doc.Title := 'Test';
      Check(HasInk(114, 114, 200, 150) and HasInk(460, 114, 540, 150) and
        HasInk(800, 114, 886, 150), 'long templates keep all three fields visible');
      Check(not HasInk(360, 114, 370, 150) and not HasInk(630, 114, 640, 150) and
        not HasInk(890, 114, 940, 150), 'long templates preserve column gaps and margins');
      Options.HeaderText := Default(TPrintTemplates);
      Options.FooterText := Default(TPrintTemplates);
      Options.HeaderText[pzRight] := '###';
      Options.FooterText[pzLeft] := '###';
      Layout.SetTemplates(Options.HeaderText, Options.FooterText);
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Check(not HasInk(114, 114, 540, 150) and HasInk(840, 114, 886, 150),
        'right-only header leaves file name blank');
      Check(HasInk(114, 440, 160, 486) and not HasInk(400, 440, 886, 486),
        'left-only footer leaves page count blank');
      Options.HeaderText[pzRight] := '';
      Options.FooterText[pzLeft] := '';
      Layout.SetTemplates(Options.HeaderText, Options.FooterText);
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Check(HasInk(114, 114, 160, 150) and HasInk(480, 440, 520, 486),
        'empty rows restore the original header and footer');
    finally
      Layout.Free;
    end;

    Options.Header := False;
    Options.FooterText[pzCenter] := '###';
    Bmp.SetSize(600, 400);
    Layout := TPrintLayout.Create(Lines, Options, Bmp.Canvas, 0, 0, 300, 200);
    try
      Layout.DrawPage(Bmp.Canvas, 0, 0, 0, 2, 2, 1, 1, Doc);
      Check(HasInk(120, 114, 160, 160), 'document is visible at double scale');
      Check(not HasInk(490, 114, 510, 160), 'unwrapped text respects the right margin');
      Check(HasInk(285, 240, 315, 286), 'footer centered at double scale');
    finally
      Layout.Free;
    end;
  finally
    Bmp.Free;
    Lines.Free;
  end;

  if Failures = 0 then
    WriteLn('RESULT ok')
  else
    WriteLn('RESULT failures=', Failures);
  if Failures <> 0 then
    Halt(1);
end.
