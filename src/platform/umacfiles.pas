unit umacfiles;

{$mode objfpc}{$H+}
{$modeswitch objectivec2}

interface

procedure RegisterFileService;

implementation

uses
  CocoaAll, SysUtils, Forms;

type
  PServiceError = ^NSString;

  TTyFileService = objcclass(NSObject)
    procedure OpenFilesInTyEditor(Board: NSPasteboard; UserData: NSString;
      Error: PServiceError); message 'openFilesInTyEditor:userData:error:';
  end;

procedure TTyFileService.OpenFilesInTyEditor(Board: NSPasteboard;
  UserData: NSString; Error: PServiceError);
var
  URLs: NSArray;
  Files: array of string;
  I: SizeInt;
begin
  try
    URLs := Board.readObjectsForClasses_options(NSArray.arrayWithObject(NSURL.classClass),
      NSDictionary.dictionaryWithObject_forKey(NSNumber.numberWithBool(True),
        NSPasteboardURLReadingFileURLsOnlyKey));
    if (URLs.count = 0) or (Application.MainForm = nil) then Exit;
    SetLength(Files, URLs.count);
    for I := 0 to High(Files) do
      Files[I] := NSURL(URLs.objectAtIndex(I)).path.UTF8String;

    { Finder's Open With arrives via the same LCL handler. It filters out
      directories and reuses tabs for files that are already open. }
    Application.Restore;
    NSApplication.sharedApplication.activateIgnoringOtherApps(True);
    Application.MainForm.IntfDropFiles(Files);
  except
    on E: Exception do
      if Error <> nil then
        Error^ := NSString.stringWithUTF8String(PChar(E.Message));
  end;
end;

procedure RegisterFileService;
begin
  { NSApplication retains its services provider. }
  NSApplication.sharedApplication.setServicesProvider(TTyFileService.alloc.init.autorelease);
end;

end.
