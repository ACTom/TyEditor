program testsyntax;
{$mode objfpc}{$H+}
uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Interfaces, Classes, SysUtils, Forms, Graphics, ATSynEdit, ATSynEdit_LineParts,
  ec_SyntAnal, ec_proc_lexer, usyntaxdefs, usyntaxadapter;

function Check(ACond: Boolean; const AMessage: string): Boolean;
begin
  Result := ACond;
  if not Result then
    WriteLn('FAIL: ', AMessage);
end;

function FindRule(An: TecSyntAnalyzer; const AName: string): TecTokenRule;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to An.TokenRules.Count - 1 do
    if An.TokenRules[i].DisplayName = AName then
      Exit(An.TokenRules[i]);
end;

procedure CheckRestoredMarkdown(ALexer: TecSyntAnalyzer);
const
  Sample = '**restored**';
var
  Form: TForm;
  Editor: TATSynEdit;
  Adapter: TEditorSyntaxAdapter;
  Deadline: QWord;

  procedure CheckLine(ALine: Integer; AExpectBold: Boolean);
  var
    Parts: TATLineParts;
    ColorAfter, Color: TColor;
    Styles: TFontStyles;
  begin
    if not Check(Editor.DoCalcLineHiliteEx(ALine, Parts, clWhite, ColorAfter, False),
      'restored Markdown line exists') then Halt(6);
    if not Check((Parts[0].Len = Length(Sample)) and
      (((Parts[0].FontStyles and afsFontBold) <> 0) = AExpectBold),
      'restored Markdown must be readable before parsing and bold afterwards') then Halt(6);
    if not AExpectBold then
    begin
      Color := clWhite;
      Adapter.OnEditorCalcPosColor(Editor, 1, ALine, Color, True);
      if not Check(Color = clWhite, 'pending line must keep its background') then Halt(6);
      Styles := [fsItalic];
      Adapter.OnEditorCalcPosForeground(Editor, 1, ALine, Color, Styles);
      if not Check((Color = clNone) and (Styles = []), 'pending caret must have the default style') then Halt(6);
    end;
  end;

begin
  if not Check(ALexer <> nil, 'Markdown lexer is available') then Halt(6);
  Application.Initialize;
  Application.CreateForm(TForm, Form);
  Editor := TATSynEdit.Create(Form);
  Editor.Parent := Form;
  Adapter := TEditorSyntaxAdapter.Create(Form);
  Adapter.AddEditor(Editor);
  try
    Editor.Text := Sample;
    Adapter.Lexer := ALexer;
    Editor.DoEventChange(0);
    { The first paint can run before the parser's synchronized buffer update. }
    CheckLine(0, False);
    Deadline := GetTickCount64 + 5000;
    while ((Adapter.Buffer.Count = 0) or Adapter.IsParsingBusy) and
      (GetTickCount64 < Deadline) do
      CheckSynchronize(10);
    CheckLine(0, True);

    Editor.Text := Sample + LineEnding + Sample + LineEnding + Sample;
    CheckLine(1, False);
    CheckLine(2, False);
  finally
    Adapter.AddEditor(nil);
    Form.Free;
  end;
end;

var
  Manager: TecSyntaxManager;
  An: TecSyntAnalyzer;
  Names: array[0..8] of string = (
    'Java', 'TypeScript', 'Rust', 'SQL', 'YAML', 'Dockerfile',
    'Makefile', 'LaTeX', 'Fish');
  Files: array[0..7] of string = (
    'Main.java', 'app.ts', 'main.rs', 'query.sql', 'config.yml',
    'Makefile', 'Dockerfile', 'CMakeLists.txt');
  i, j: Integer;
  BaseLib: string;
begin
  BaseLib := IncludeTrailingPathDelimiter(ExtractFileDir(ExpandFileName(ParamStr(0)))) +
    '..' + PathDelim + 'data' + PathDelim + 'lexlib' + PathDelim + 'lib.lxl';
  Manager := TecSyntaxManager.Create(nil);
  try
    if not Check(FileExists(BaseLib), 'base lexer library missing') then
      Halt(1);
    Manager.LoadFromFile(BaseLib);
    RegisterExtendedLexers(Manager);
    if ParamStr(1) = '--extensions' then
    begin
      for i := 0 to Manager.AnalyzerCount - 1 do
        if not Manager.Analyzers[i].Deleted then
          WriteLn(Manager.Analyzers[i].Extentions);
      Exit;
    end;
    if not Check(Manager.AnalyzerCount >= 58, 'expected at least 58 lexers') then
      Halt(1);
    for i := 0 to Manager.AnalyzerCount - 1 do
    begin
      An := Manager.Analyzers[i];
      for j := 0 to An.TokenRules.Count - 1 do
        if not Check(not An.TokenRules[j].IsInvalid,
          'invalid token rule in ' + An.LexerName + ': ' + An.TokenRules[j].DisplayName) then
          Halt(3);
    end;
    for i := Low(Names) to High(Names) do
    begin
      An := Manager.FindAnalyzer(Names[i]);
      if not Check(An <> nil, 'missing lexer ' + Names[i]) then Halt(2);
      if not Check(An.TokenRules.Count > 0, 'no token rules for ' + Names[i]) then
        Halt(3);
      for j := 0 to An.TokenRules.Count - 1 do
        if not Check(not An.TokenRules[j].IsInvalid,
          'invalid token rule in ' + Names[i] + ': ' + An.TokenRules[j].DisplayName) then
          Halt(3);
      if not Check(FindRule(An, 'Number') <> nil, 'no number rule in ' + Names[i]) then
        Halt(3);
    end;
    An := Manager.FindAnalyzer('LaTeX');
    if not Check(FindRule(An, 'LaTeX command').Match('\section', 1) > 0,
      'LaTeX command rule does not match: ' + string(FindRule(An, 'LaTeX command').Expression)) then Halt(5);
    An := Manager.FindAnalyzer('SQL');
    if not Check(FindRule(An, 'Line comment').Match('-- comment', 1) > 0,
      'SQL comment rule does not match') then Halt(5);
    An := Manager.FindAnalyzer('Dockerfile');
    if not Check(FindRule(An, 'Keywords').Match('FROM alpine', 1) > 0,
      'Dockerfile keyword rule does not match') then Halt(5);
    for i := Low(Files) to High(Files) do
    begin
      An := Lexer_FindForFilename(Manager, Files[i]);
      if not Check(An <> nil, 'no filename match for ' + Files[i]) then Halt(4);
    end;
    try
      CheckRestoredMarkdown(Manager.FindAnalyzer('Markdown'));
    except
      on E: Exception do
      begin
        WriteLn('FAIL: restored Markdown: ', E.ClassName, ': ', E.Message);
        Halt(6);
      end;
    end;
  finally
    Manager.Free;
  end;

  WriteLn('RESULT ok');
end.
