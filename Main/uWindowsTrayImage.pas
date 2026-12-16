unit uWindowsTrayImage;
interface
{$IFDEF MSWINDOWS}
uses Winapi.Windows,System.Types;
function TrayImageSizeForDpi(Dpi:UINT):TSize;
function CurrentTrayImageSize:TSize;
function LoadTrayImage(const ResourceName:string;const Size:TSize;Badge:Integer=0):HICON;
{$ENDIF}
implementation
{$IFDEF MSWINDOWS}
uses System.SysUtils,Winapi.GDIPAPI,Winapi.GDIPOBJ;
type
 TWindowDpi=function(Wnd:HWND):UINT;stdcall;
 TSystemDpi=function:UINT;stdcall;
 TMetricDpi=function(Index:Integer;Dpi:UINT):Integer;stdcall;
function TrayImageSizeForDpi(Dpi:UINT):TSize;
var Metric:TMetricDpi;
begin
 if (Dpi<96) or (Dpi>768) then Dpi:=96;
 @Metric:=GetProcAddress(GetModuleHandle('user32.dll'),'GetSystemMetricsForDpi');
 if Assigned(Metric) then begin Result.cx:=Metric(SM_CXSMICON,Dpi);Result.cy:=Metric(SM_CYSMICON,Dpi);end
 else begin Result.cx:=MulDiv(16,Dpi,96);Result.cy:=Result.cx;end;
 if Result.cx<16 then Result.cx:=16;if Result.cy<16 then Result.cy:=16;
end;
function CurrentTrayImageSize:TSize;
var WindowDpi:TWindowDpi;SystemDpi:TSystemDpi;Taskbar:HWND;Dpi:UINT;
begin
 Dpi:=96;Taskbar:=FindWindow('Shell_TrayWnd',nil);
 @WindowDpi:=GetProcAddress(GetModuleHandle('user32.dll'),'GetDpiForWindow');
 @SystemDpi:=GetProcAddress(GetModuleHandle('user32.dll'),'GetDpiForSystem');
 if (Taskbar<>0) and Assigned(WindowDpi) then Dpi:=WindowDpi(Taskbar)
 else if Assigned(SystemDpi) then Dpi:=SystemDpi;
 Result:=TrayImageSizeForDpi(Dpi);
end;
function LoadTrayImage(const ResourceName:string;const Size:TSize;Badge:Integer):HICON;
var Base,Composite:HICON;Token:ULONG_PTR;Input:TGdiplusStartupInput;Image,Paper:TGPBitmap;Graphics:TGPGraphics;
 Brush:TGPSolidBrush;Pen:TGPPen;Scale,Diameter,X,Y:Single;
 Info:TBitmapInfo;Pixels:Pointer;DIB:HBITMAP;DC:HDC;Old:HGDIOBJ;
 Pixel:PByte;Alpha,Red,Green,Blue:Integer;
begin
 Base:=LoadImage(HInstance,PChar(ResourceName),IMAGE_ICON,Size.cx,Size.cy,LR_DEFAULTCOLOR);Result:=Base;
 if (Base=0) or not ((Badge in [1,2]) or ResourceName.Contains('_MONO')) then Exit;
 FillChar(Input,SizeOf(Input),0);Input.GdiplusVersion:=1;if GdiplusStartup(Token,@Input,nil)<>Ok then Exit;
 Image:=nil;Paper:=nil;Graphics:=nil;Brush:=nil;Pen:=nil;Composite:=0;DIB:=0;DC:=0;Old:=0;
 try
  // GDI+ FromHICON loses the 32-bit alpha channel on some resource frames.
  // Draw into a transparent top-down DIB and retain its premultiplied alpha.
  FillChar(Info,SizeOf(Info),0);Info.bmiHeader.biSize:=SizeOf(TBitmapInfoHeader);
  Info.bmiHeader.biWidth:=Size.cx;Info.bmiHeader.biHeight:=-Size.cy;Info.bmiHeader.biPlanes:=1;Info.bmiHeader.biBitCount:=32;Info.bmiHeader.biCompression:=BI_RGB;
  DIB:=CreateDIBSection(0,Info,DIB_RGB_COLORS,Pixels,0,0);if DIB=0 then Exit;
  DC:=CreateCompatibleDC(0);if DC=0 then Exit;Old:=SelectObject(DC,DIB);
  FillChar(Pixels^,Size.cx*Size.cy*4,0);DrawIconEx(DC,0,0,Base,Size.cx,Size.cy,0,0,DI_NORMAL);
  if ResourceName.Contains('_MONO') then for var I:=0 to Size.cx*Size.cy-1 do begin
    Pixel:=PByte(NativeUInt(Pixels)+NativeUInt(I*4));Alpha:=PByte(NativeUInt(Pixel)+3)^;
    if Alpha=0 then Continue;
    Blue:=Pixel^*255 div Alpha;Green:=PByte(NativeUInt(Pixel)+1)^*255 div Alpha;Red:=PByte(NativeUInt(Pixel)+2)^*255 div Alpha;
    if (Red<110) and (Green<110) and (Blue<110) and (Abs(Red-Green)<16) and (Abs(Green-Blue)<16) then begin
      Pixel^:=(90*Alpha+127) div 255;PByte(NativeUInt(Pixel)+1)^:=(86*Alpha+127) div 255;PByte(NativeUInt(Pixel)+2)^:=(83*Alpha+127) div 255;
    end;
  end;
  Image:=TGPBitmap.Create(Size.cx,Size.cy,Size.cx*4,PixelFormat32bppPARGB,PByte(Pixels));Paper:=TGPBitmap.Create(Size.cx,Size.cy,PixelFormat32bppARGB);
  Graphics:=TGPGraphics.Create(Paper);Graphics.Clear(0);Graphics.SetSmoothingMode(SmoothingModeAntiAlias);
  Graphics.DrawImage(Image,0,0,Size.cx,Size.cy);
  if Badge in [1,2] then begin
  Scale:=Size.cx/16;Diameter:=8*Scale;X:=Size.cx-Diameter;Y:=Size.cy-Diameter;
  if Badge=1 then Brush:=TGPSolidBrush.Create($FFE3A027) else Brush:=TGPSolidBrush.Create($FFBB4747);
  Graphics.FillEllipse(Brush,X,Y,Diameter,Diameter);
  Pen:=TGPPen.Create($FFFFFFFF,1.15*Scale);Pen.SetStartCap(LineCapRound);Pen.SetEndCap(LineCapRound);
  if Badge=1 then begin
   Graphics.DrawLine(Pen,X+4*Scale,Y+2*Scale,X+4*Scale,Y+4.4*Scale);
   Graphics.DrawLine(Pen,X+4*Scale,Y+6*Scale,X+4*Scale,Y+6.05*Scale);
  end else begin
   Graphics.DrawLine(Pen,X+2.6*Scale,Y+2.6*Scale,X+5.4*Scale,Y+5.4*Scale);
   Graphics.DrawLine(Pen,X+5.4*Scale,Y+2.6*Scale,X+2.6*Scale,Y+5.4*Scale);
  end;
  end;
  if Paper.GetHICON(Composite)=Ok then begin Result:=Composite;DestroyIcon(Base);end;
 finally Pen.Free;Brush.Free;Graphics.Free;Paper.Free;Image.Free;if Old<>0 then SelectObject(DC,Old);if DC<>0 then DeleteDC(DC);if DIB<>0 then DeleteObject(DIB);GdiplusShutdown(Token);end;
end;
{$ENDIF}
end.
