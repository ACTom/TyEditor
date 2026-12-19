unit uprintpreview;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, ExtCtrls, Printers,
  tyControls.Controller, tyControls.Form, tyControls.Panel, tyControls.ScrollBox,
  tyControls.TyLabel, tyControls.Button, tyControls.GlyphButtons, tyControls.ComboBox, tyControls.SpinEdit,
  uprintsetupdlg,
  uprint, usettings, utranslation;

type
  TPrintPreviewForm = class(TTyForm)
  private
    FSettings: TAppSettings;
    FFullLines: TStringList;
    FSelectionLines: TStringList;
    FFullStyles, FSelectionStyles: TPrintLineStyles;
    FSelectionFirstLine: Integer;
    FLayout: TPrintLayout;
    FDocument: TPrintDocument;
    FCurrent: Integer;
    FZoom: Integer;
    FBitmap: TBitmap;
    FSurface: TTyFormSurface;
    FTitleBar: TTyTitleBar;
    FImage: TImage;
    FScroll: TTyScrollBox;
    FPreviewHost: TTyPanel;
    FBar: TTyPanel;
    FSettingsPanel: TTyPanel;
    FSettingsScroll: TTyScrollBox;
    FSettingsFooter: TTyPanel;
    FPageLabel, FZoomLabel: TTyLabel;
    FOptions: TPrintSettingsControls;
    FPages: TTyComboBox;
    FFrom, FTo, FCopies: TTySpinEdit;
    FFitWidth, FUpdatingRange: Boolean;
    FBtnPrev, FBtnNext, FBtnZoomOut, FBtnZoomIn: TTyGlyphButton;
    FBtnFit, FBtnPrint, FBtnClose, FBtnDefaults: TTyButton;
    FOnPrint: TNotifyEvent;
    procedure BuildUI;
    procedure BuildSettingsPanel;
    procedure RangeChanged(Sender: TObject);
    procedure TemplatesChanged(Sender: TObject);
    procedure OptionsChanged(Sender: TObject);
    procedure RebuildLayout;
    procedure RenderPage;
    procedure DoPrev(Sender: TObject);
    procedure DoNext(Sender: TObject);
    procedure DoZoomOut(Sender: TObject);
    procedure DoZoomIn(Sender: TObject);
    procedure DoFitWidth(Sender: TObject);
    procedure DoScrollResize(Sender: TObject);
    procedure CenterPreview;
    procedure DoPrint(Sender: TObject);
    procedure DoClose(Sender: TObject);
    procedure DoFormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure DoRestoreDefaults(Sender: TObject);
    procedure UpdateControls;
  public
    constructor Create(AOwner: TComponent; ASource, ASelectionSource: TStrings;
      const AFullStyles, ASelectionStyles: TPrintLineStyles;
      ASelectionFirstLine: Integer; ASettings: TAppSettings;
      const ADocument: TPrintDocument; AOnPrint: TNotifyEvent);
    destructor Destroy; override;
    function PrintJob: TPrintJob;
    property Layout: TPrintLayout read FLayout;
    property Document: TPrintDocument read FDocument;
  end;

implementation

uses
  tyControls.GroupBox, tyControls.Icons.Lucide;

const
  SidebarMargin = 16;
  PrintBoxWidth = 368;

constructor TPrintPreviewForm.Create(AOwner: TComponent; ASource,
  ASelectionSource: TStrings; const AFullStyles,
  ASelectionStyles: TPrintLineStyles; ASelectionFirstLine: Integer;
  ASettings: TAppSettings; const ADocument: TPrintDocument; AOnPrint: TNotifyEvent);
begin
  RequireDerivedFormResource := False;
  inherited Create(AOwner);
  if (Application.MainForm <> nil) and
     (Application.MainForm.FormStyle = fsStayOnTop) then
    FormStyle := fsStayOnTop;
  FSettings := ASettings;
  FDocument := ADocument;
  FOnPrint := AOnPrint;
  FFullStyles := AFullStyles;
  FSelectionStyles := ASelectionStyles;
  FSelectionFirstLine := ASelectionFirstLine;
  FFullLines := TStringList.Create;
  FFullLines.Assign(ASource);
  if FFullLines.Count = 0 then FFullLines.Add('');
  FSelectionLines := nil;
  if ASelectionSource <> nil then
  begin
    FSelectionLines := TStringList.Create;
    FSelectionLines.Assign(ASelectionSource);
    if FSelectionLines.Count = 0 then
      FreeAndNil(FSelectionLines);
  end;
  FCurrent := 0;
  FZoom := 80;
  BorderIcons := [biSystemMenu, biMaximize];
  Position := poScreenCenter;
  SetBounds(0, 0, 1100, 780);
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 620;
  Resizable := True;
  Caption := Tr('Print Preview') + ' - ' + ADocument.Title;
  Controller := TyDefaultController;
  FBitmap := TBitmap.Create;
  BuildUI;
  ApplyChromeTheme(TyDefaultController);
  FOptions.Load(FSettings);
  RebuildLayout;
  OnShow := @DoFitWidth;
  OnClose := @DoFormClose;
end;

destructor TPrintPreviewForm.Destroy;
begin
  if FScroll <> nil then FScroll.OnResize := nil;
  FBitmap.Free;
  FLayout.Free;
  FSelectionLines.Free;
  FFullLines.Free;
  inherited;
end;

procedure TPrintPreviewForm.BuildUI;

  function BarButton(X: Integer; const AIcon, AHint: string;
    AClick: TNotifyEvent): TTyGlyphButton;
  begin
    Result := TTyGlyphButton.Create(Self);
    Result.Parent := FBar;
    Result.SetBounds(X, 11, 34, 32);
    Result.StyleOverride := 'padding: 0;';
    Result.Caption := AHint;
    Result.ShowCaption := False;
    Result.IconFont := TyLucideFont;
    Result.GlyphName := AIcon;
    Result.GlyphSize := 22;
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.OnClick := AClick;
  end;

begin
  FSurface := TTyFormSurface.Create(Self);
  FSurface.Parent := Self;
  FSurface.Align := alClient;

  FTitleBar := TTyTitleBar.Create(Self);
  FTitleBar.Parent := FSurface;
  FTitleBar.Align := alTop;
  FTitleBar.Caption := Caption;
  FTitleBar.ShowIcon := True;
  FTitleBar.TitleAlignment := taCenter;

  FSettingsPanel := TTyPanel.Create(Self);
  FSettingsPanel.Parent := FSurface;
  FSettingsPanel.Align := alRight;
  FSettingsPanel.Width := PrintBoxWidth + 2 * SidebarMargin;
  FSettingsPanel.StyleOverride := PrintPanelStyle;
  BuildSettingsPanel;

  FPreviewHost := TTyPanel.Create(Self);
  FPreviewHost.Parent := FSurface;
  FPreviewHost.Align := alClient;
  FPreviewHost.StyleOverride := PrintPanelStyle;

  FBar := TTyPanel.Create(Self);
  FBar.Parent := FPreviewHost;
  FBar.Align := alBottom;
  FBar.Height := 54;
  FBar.StyleOverride := PrintPanelStyle;

  FScroll := TTyScrollBox.Create(Self);
  FScroll.Parent := FPreviewHost;
  FScroll.Align := alClient;
  FScroll.StyleOverride := PrintPanelStyle + ' background: #808388;';
  FScroll.OnResize := @DoScrollResize;

  FImage := TImage.Create(Self);
  FImage.Parent := FScroll;
  FImage.Stretch := True;
  FImage.Proportional := True;

  FBtnPrev := BarButton(16, TyIconChevronLeft, Tr('Previous page'), @DoPrev);

  FPageLabel := TTyLabel.Create(Self);
  FPageLabel.Parent := FBar;
  FPageLabel.SetBounds(56, 15, 110, 24);
  FPageLabel.Alignment := taCenter;

  FBtnNext := BarButton(172, TyIconChevronRight, Tr('Next page'), @DoNext);

  FBtnZoomOut := BarButton(FBar.ClientWidth - 244, TyIconMinus, Tr('Zoom out'), @DoZoomOut);
  FBtnZoomOut.Anchors := [akTop, akRight];

  FZoomLabel := TTyLabel.Create(Self);
  FZoomLabel.Parent := FBar;
  FZoomLabel.SetBounds(FBar.ClientWidth - 204, 15, 50, 24);
  FZoomLabel.Anchors := [akTop, akRight];
  FZoomLabel.Alignment := taCenter;

  FBtnZoomIn := BarButton(FBar.ClientWidth - 148, TyIconPlus, Tr('Zoom in'), @DoZoomIn);
  FBtnZoomIn.Anchors := [akTop, akRight];

  FBtnFit := TTyButton.Create(Self);
  FBtnFit.Parent := FBar;
  FBtnFit.SetBounds(FBar.ClientWidth - 104, 11, 88, 32);
  FBtnFit.Anchors := [akTop, akRight];
  FBtnFit.Caption := Tr('Fit Width');
  FBtnFit.OnClick := @DoFitWidth;
end;

procedure TPrintPreviewForm.BuildSettingsPanel;
const
  ButtonWidth = (PrintBoxWidth - 14) div 2;
  ContentWidth = PrintBoxWidth - 2 * PrintGroupInset;
  Col = (ContentWidth - 14) div 2;
  RightX = PrintGroupInset + Col + 14;
  CopiesX = PrintGroupInset + ContentWidth - 96;
var
  Heading: TTyPanel;
  Box: TTyGroupBox;
  L: TTyLabel;

  procedure AddLabel(X, Y, W: Integer; const ACaption: string);
  begin
    L := TTyLabel.Create(Self);
    L.Parent := Box;
    L.SetBounds(X, Y, W, 20);
    L.Caption := ACaption;
  end;

  function Spin(X, Y, W, AMax: Integer): TTySpinEdit;
  begin
    Result := TTySpinEdit.Create(Self);
    Result.Parent := Box;
    Result.SetBounds(X, Y, W, 30);
    Result.MinValue := 1;
    Result.MaxValue := AMax;
    Result.Value := 1;
  end;

begin
  FSettingsFooter := TTyPanel.Create(Self);
  FSettingsFooter.Parent := FSettingsPanel;
  FSettingsFooter.Align := alBottom;
  FSettingsFooter.Height := 54;
  FSettingsFooter.StyleOverride := PrintPanelStyle;

  FBtnPrint := TTyButton.Create(Self);
  FBtnPrint.Parent := FSettingsFooter;
  FBtnPrint.SetBounds(SidebarMargin, 11, ButtonWidth, 32);
  FBtnPrint.Caption := Tr('Print...');
  FBtnPrint.Enabled := (Printer <> nil) and Printer.CanPrint;
  if not FBtnPrint.Enabled then FBtnPrint.Caption := Tr('No printer');
  FBtnPrint.OnClick := @DoPrint;

  FBtnClose := TTyButton.Create(Self);
  FBtnClose.Parent := FSettingsFooter;
  FBtnClose.SetBounds(SidebarMargin + ButtonWidth + 14, 11, ButtonWidth, 32);
  FBtnClose.Caption := Tr('Close');
  FBtnClose.OnClick := @DoClose;

  Heading := TTyPanel.Create(Self);
  Heading.Parent := FSettingsPanel;
  Heading.Align := alTop;
  Heading.Height := 46;
  Heading.StyleOverride := PrintPanelStyle;
  L := TTyLabel.Create(Self);
  L.Parent := Heading;
  L.SetBounds(SidebarMargin, 12, PrintBoxWidth - 156, 22);
  L.Caption := Tr('Print settings');
  L.Font.Style := [fsBold];
  FBtnDefaults := TTyButton.Create(Self);
  FBtnDefaults.Parent := Heading;
  FBtnDefaults.SetBounds(SidebarMargin + PrintBoxWidth - 142, 8, 142, 30);
  FBtnDefaults.Caption := Tr('Restore Defaults');
  FBtnDefaults.OnClick := @DoRestoreDefaults;

  FSettingsScroll := TTyScrollBox.Create(Self);
  FSettingsScroll.Parent := FSettingsPanel;
  FSettingsScroll.Align := alClient;
  FSettingsScroll.StyleOverride := PrintPanelStyle;

  Box := TTyGroupBox.Create(Self);
  Box.Parent := FSettingsScroll;
  Box.SetBounds(SidebarMargin, 0, PrintBoxWidth, 118);
  Box.Caption := Tr('Pages and copies');
  AddLabel(PrintGroupInset, 18, ContentWidth - 110, Tr('Pages'));
  FPages := TTyComboBox.Create(Self);
  FPages.Parent := Box;
  FPages.SetBounds(PrintGroupInset, 40, ContentWidth - 110, 30);
  FPages.Items.Add(Tr('All pages'));
  FPages.Items.Add(Tr('Current page'));
  FPages.Items.Add(Tr('Page range'));
  FPages.ItemIndex := Ord(ppAll);
  AddLabel(CopiesX, 18, 96, Tr('Copies'));
  FCopies := Spin(CopiesX, 40, 96, 99);
  AddLabel(PrintGroupInset, 81, 58, Tr('From'));
  FFrom := Spin(PrintGroupInset + 62, 76, Col - 62, 1);
  AddLabel(RightX, 81, 58, Tr('To'));
  FTo := Spin(RightX + 62, 76, Col - 62, 1);
  FFrom.OnChange := @RangeChanged;
  FTo.OnChange := @RangeChanged;
  FPages.OnChange := @RangeChanged;
  FOptions := TPrintSettingsControls.Create(FSettingsScroll, SidebarMargin,
    Box.Top + Box.Height + 8, PrintBoxWidth, FSelectionLines <> nil);
  FOptions.OnChange := @OptionsChanged;
  FOptions.OnTemplates := @TemplatesChanged;
end;

function TPrintPreviewForm.PrintJob: TPrintJob;
begin
  Result := MakePrintJob(TPrintPages(FPages.ItemIndex), FLayout.PageCount,
    FCurrent + 1, FFrom.Value, FTo.Value, FCopies.Value);
end;

procedure TPrintPreviewForm.RangeChanged(Sender: TObject);
var
  Job: TPrintJob;
begin
  if FUpdatingRange or (FLayout = nil) then Exit;
  FUpdatingRange := True;
  try
    FFrom.Enabled := (FPages.ItemIndex = Ord(ppRange)) and (FLayout.PageCount > 1);
    FTo.Enabled := FFrom.Enabled;
    if (Sender = FTo) and (FTo.Value < FFrom.Value) then FFrom.Value := FTo.Value;
    Job := PrintJob;
    FFrom.MaxValue := FLayout.PageCount;
    FTo.MaxValue := FLayout.PageCount;
    FFrom.Value := Job.FirstPage;
    FTo.Value := Job.LastPage;
  finally
    FUpdatingRange := False;
  end;
end;

procedure TPrintPreviewForm.OptionsChanged(Sender: TObject);
begin
  FOptions.SaveTo(FSettings);
  RebuildLayout;
end;

procedure TPrintPreviewForm.TemplatesChanged(Sender: TObject);
begin
  FOptions.SaveTo(FSettings);
  FLayout.SetTemplates(FSettings.PrintHeaderText, FSettings.PrintFooterText);
  RenderPage;
end;

procedure TPrintPreviewForm.RebuildLayout;
var
  NewLayout: TPrintLayout;
  Options: TPrintOptions;
begin
  Options := PrintOptionsFromSettings(FSettings);
  if Options.SelectionOnly and (FSelectionLines <> nil) then
    NewLayout := MakePrintLayout(FSelectionLines, Options, FSelectionFirstLine,
      FSelectionStyles)
  else
    NewLayout := MakePrintLayout(FFullLines, Options, 0, FFullStyles);
  FreeAndNil(FLayout);
  FLayout := NewLayout;
  if FCurrent >= FLayout.PageCount then
    FCurrent := FLayout.PageCount - 1;
  if FCurrent < 0 then
    FCurrent := 0;
  FScroll.ScrollTo(FScroll.ScrollX, 0);
  RenderPage;
  UpdateControls;
end;

procedure TPrintPreviewForm.RenderPage;
begin
  if (FLayout = nil) or (FLayout.PageCount = 0) then Exit;
  if FCurrent < 0 then FCurrent := 0;
  if FCurrent >= FLayout.PageCount then FCurrent := FLayout.PageCount - 1;
  DrawPrintPreviewPage(FLayout, FCurrent, FBitmap, FCurrent + 1,
    FLayout.PageCount, FDocument);
  FImage.Picture.Bitmap.Assign(FBitmap);
  CenterPreview;
end;

procedure TPrintPreviewForm.UpdateControls;
begin
  if FLayout = nil then Exit;
  FPageLabel.Caption := Format(Tr('Page %d of %d'),
    [FCurrent + 1, FLayout.PageCount]);
  FZoomLabel.Caption := Format('%d%%', [FZoom]);
  FBtnPrev.Enabled := FCurrent > 0;
  FBtnNext.Enabled := FCurrent < FLayout.PageCount - 1;
  FBtnZoomOut.Enabled := FZoom > 25;
  FBtnZoomIn.Enabled := FZoom < 200;
  RangeChanged(nil);
end;

procedure TPrintPreviewForm.DoPrev(Sender: TObject);
begin
  if FCurrent > 0 then
  begin
    Dec(FCurrent);
    FScroll.ScrollTo(FScroll.ScrollX, 0);
    RenderPage;
    UpdateControls;
  end;
end;

procedure TPrintPreviewForm.DoNext(Sender: TObject);
begin
  if (FLayout <> nil) and (FCurrent < FLayout.PageCount - 1) then
  begin
    Inc(FCurrent);
    FScroll.ScrollTo(FScroll.ScrollX, 0);
    RenderPage;
    UpdateControls;
  end;
end;

procedure TPrintPreviewForm.DoZoomOut(Sender: TObject);
begin
  FFitWidth := False;
  FZoom := Max(25, FZoom - 10);
  CenterPreview;
  UpdateControls;
end;

procedure TPrintPreviewForm.DoZoomIn(Sender: TObject);
begin
  FFitWidth := False;
  FZoom := Min(200, FZoom + 10);
  CenterPreview;
  UpdateControls;
end;

procedure TPrintPreviewForm.DoFitWidth(Sender: TObject);
begin
  FFitWidth := True;
  FScroll.ScrollTo(0, FScroll.ScrollY);
  CenterPreview;
  UpdateControls;
end;

procedure TPrintPreviewForm.DoScrollResize(Sender: TObject);
begin
  if FLayout = nil then Exit;
  CenterPreview;
  UpdateControls;
end;

procedure TPrintPreviewForm.CenterPreview;
var
  W, H: Integer;
begin
  if (FLayout = nil) or (FScroll.ClientWidth <= 0) then Exit;
  if FFitWidth then
    FZoom := EnsureRange((FScroll.ClientWidth - 32) * 100 div FLayout.PageWidth, 25, 200);
  W := Round(FLayout.PageWidth * FZoom / 100);
  H := Round(FLayout.PageHeight * FZoom / 100);
  FImage.SetBounds(Max(16, (FScroll.ClientWidth - W) div 2) - FScroll.ScrollX,
    16 - FScroll.ScrollY, W, H);
  FScroll.UpdateScrollRange;
end;

procedure TPrintPreviewForm.DoPrint(Sender: TObject);
begin
  if (not FBtnPrint.Enabled) or (not Assigned(FOnPrint)) then Exit;
  FSettings.Save;
  FOnPrint(Self);
end;

procedure TPrintPreviewForm.DoClose(Sender: TObject);
begin
  Close;
end;

procedure TPrintPreviewForm.DoFormClose(Sender: TObject;
  var CloseAction: TCloseAction);
begin
  FSettings.Save;
end;

procedure TPrintPreviewForm.DoRestoreDefaults(Sender: TObject);
begin
  FOptions.RestoreDefaults;
  FPages.ItemIndex := Ord(ppAll);
  FCopies.Value := 1;
  OptionsChanged(Self);
end;

end.
