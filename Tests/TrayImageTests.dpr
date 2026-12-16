program TrayImageTests;
{$APPTYPE CONSOLE}
{$R '..\Resources\Windows\MailNotesIcons.res'}
uses System.SysUtils,System.IOUtils,System.Types,Winapi.Windows,Vcl.Graphics,uWindowsTrayImage;
procedure Check(Value:Boolean;const S:string);begin if not Value then raise Exception.Create(S);end;
procedure CheckIcon(Icon:HICON;const Size:TSize);
var Info:TIconInfo;Bitmap:Winapi.Windows.TBitmap;
begin
 Check(Icon<>0,'Icon loads');FillChar(Info,SizeOf(Info),0);Check(GetIconInfo(Icon,Info),'Get icon info');
 try Check(GetObject(Info.hbmColor,SizeOf(Bitmap),@Bitmap)<>0,'Get actual bitmap');Check((Bitmap.bmWidth=Size.cx) and (Bitmap.bmHeight=Size.cy),'Exact physical icon pixels');
 finally if Info.hbmColor<>0 then DeleteObject(Info.hbmColor);if Info.hbmMask<>0 then DeleteObject(Info.hbmMask);end;
end;
procedure CheckGlyphAlpha(const Size:TSize;Badge:Integer);
var Base,Changed:HICON;A,B:TBitmap;CA,CB:COLORREF;
begin
 Base:=LoadTrayImage('MN_BASE_MONO',Size,0);Changed:=LoadTrayImage('MN_BASE_MONO',Size,Badge);
 A:=TBitmap.Create;B:=TBitmap.Create;
 try
  A.SetSize(Size.cx,Size.cy);B.SetSize(Size.cx,Size.cy);
  A.Canvas.Brush.Color:=$F0F0F0;B.Canvas.Brush.Color:=$F0F0F0;A.Canvas.FillRect(Rect(0,0,Size.cx,Size.cy));B.Canvas.FillRect(Rect(0,0,Size.cx,Size.cy));
  DrawIconEx(A.Canvas.Handle,0,0,Base,Size.cx,Size.cy,0,0,DI_NORMAL);DrawIconEx(B.Canvas.Handle,0,0,Changed,Size.cx,Size.cy,0,0,DI_NORMAL);
  for var Y:=0 to Size.cy-1 do for var X:=0 to Size.cx-1 do if (X<Size.cx div 2-2) or (Y<Size.cy div 2-2) then begin
   CA:=ColorToRGB(A.Canvas.Pixels[X,Y]);CB:=ColorToRGB(B.Canvas.Pixels[X,Y]);
   Check((Abs(Integer(GetRValue(CA))-Integer(GetRValue(CB)))<8) and
    (Abs(Integer(GetGValue(CA))-Integer(GetGValue(CB)))<8) and (Abs(Integer(GetBValue(CA))-Integer(GetBValue(CB)))<8),'Status badge must preserve glyph alpha outside its area');
  end;
 finally A.Free;B.Free;DestroyIcon(Base);DestroyIcon(Changed);end;
end;
var Size:TSize;Icon:HICON;Preview:TBitmap;CanvasX:Integer;
begin
 try
 Preview:=TBitmap.Create;try Preview.SetSize(640,150);Preview.Canvas.Brush.Color:=$F0F0F0;Preview.Canvas.FillRect(Rect(0,0,640,150));CanvasX:=8;
 for var Dpi in [96,120,144,192,240,288] do begin
  Size:=TrayImageSizeForDpi(Dpi);Check(Size.cx=MulDiv(16,Dpi,96),'DPI to taskbar pixels');
  for var Name in ['MN_BASE_MONO','MN_BASE_MONO_LIGHT','MN_BASE_COLOR','MN_UPDATE_MONO','MN_UPDATE_MONO_LIGHT','MN_UPDATE_COLOR'] do begin
   Icon:=LoadTrayImage(Name,Size,0);try CheckIcon(Icon,Size);finally DestroyIcon(Icon);end;
  end;
  CheckGlyphAlpha(Size,1);CheckGlyphAlpha(Size,2);
  for var Badge in [0,1,2] do begin
   Icon:=LoadTrayImage('MN_BASE_MONO',Size,Badge);
   try CheckIcon(Icon,Size);DrawIconEx(Preview.Canvas.Handle,CanvasX,8,Icon,Size.cx,Size.cy,0,0,DI_NORMAL);finally DestroyIcon(Icon);end;
   Icon:=LoadTrayImage('MN_BASE_MONO_LIGHT',Size,Badge);
   try CheckIcon(Icon,Size);Preview.Canvas.Brush.Color:=$303030;Preview.Canvas.FillRect(Rect(CanvasX,78,CanvasX+Size.cx+2,138));DrawIconEx(Preview.Canvas.Handle,CanvasX,82,Icon,Size.cx,Size.cy,0,0,DI_NORMAL);finally DestroyIcon(Icon);end;
   Inc(CanvasX,Size.cx+3);
  end;
 end;
 if ParamStr(1)<>'' then Preview.SaveToFile(ParamStr(1));
 finally Preview.Free;end;
 Size:=TrayImageSizeForDpi(192);Icon:=LoadTrayImage('MN_BASE_MONO',Size,0);Preview:=TBitmap.Create;
 try
  Preview.SetSize(Size.cx,Size.cy);Preview.Canvas.Brush.Color:=$FFFFFF;Preview.Canvas.FillRect(Rect(0,0,Size.cx,Size.cy));
  DrawIconEx(Preview.Canvas.Handle,0,0,Icon,Size.cx,Size.cy,0,0,DI_NORMAL);
  var Anthracite:=False;for var Y:=0 to Size.cy-1 do for var X:=0 to Size.cx-1 do if ColorToRGB(Preview.Canvas.Pixels[X,Y])=RGB(83,86,90) then Anthracite:=True;
  Check(Anthracite,'Monochrome ink must be anthracite');
 finally Preview.Free;DestroyIcon(Icon);end;
 Size:=CurrentTrayImageSize;Check((Size.cx>=16) and (Size.cy>=16),'Current taskbar size');
 WriteLn('PASS exact tray bitmaps at 100/125/150/200/250/300 percent, light/dark/color/update and warning/error states; live pixels ',Size.cx,'x',Size.cy);
 except on E:Exception do begin WriteLn(E.ClassName,': ',E.Message);Halt(1);end;end;
end.
