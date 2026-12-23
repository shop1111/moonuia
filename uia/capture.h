// GDI screen pixels and in-memory Windows Imaging Component PNG encoding.
#include <wincodec.h>
#pragma comment(lib, "gdi32.lib")
#pragma comment(lib, "windowscodecs.lib")

static HRESULT last_win_error(void) {
  DWORD code = GetLastError();
  return code ? HRESULT_FROM_WIN32(code) : E_FAIL;
}

int32_t *moonuia_desktop_bounds(void) {
  int32_t *out = moonbit_make_int32_array(4,0);
  out[0] = GetSystemMetrics(SM_XVIRTUALSCREEN);
  out[1] = GetSystemMetrics(SM_YVIRTUALSCREEN);
  out[2] = GetSystemMetrics(SM_CXVIRTUALSCREEN);
  out[3] = GetSystemMetrics(SM_CYVIRTUALSCREEN);
  return out;
}

moonbit_bytes_t moonuia_capture(int x, int y, int width, int height) {
  BITMAPINFO info = {0};
  info.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  info.bmiHeader.biWidth = width;
  info.bmiHeader.biHeight = -height; // top down
  info.bmiHeader.biPlanes = 1;
  info.bmiHeader.biBitCount = 32;
  info.bmiHeader.biCompression = BI_RGB;
  HDC desktop = GetDC(NULL);
  HDC dest = desktop ? CreateCompatibleDC(desktop) : NULL;
  void *bits = NULL;
  HBITMAP bitmap = dest ? CreateDIBSection(desktop,&info,DIB_RGB_COLORS,&bits,NULL,0) : NULL;
  HGDIOBJ previous = bitmap ? SelectObject(dest,bitmap) : NULL;
  moonbit_bytes_t out;
  if (!previous || previous == HGDI_ERROR ||
      !BitBlt(dest,0,0,width,height,desktop,x,y,SRCCOPY | CAPTUREBLT) || !GdiFlush()) {
    g_last_hr = last_win_error();
    out = moonbit_make_bytes(0,0);
  } else {
    int size = width*height*4;
    out = moonbit_make_bytes_raw(size);
    memcpy(out,bits,size);
    for (int i=3; i<size; i+=4) out[i] = 255;
    g_last_hr = S_OK;
  }
  if (previous && previous != HGDI_ERROR) SelectObject(dest,previous);
  if (dest) DeleteDC(dest);
  if (bitmap) DeleteObject(bitmap);
  if (desktop) ReleaseDC(NULL,desktop);
  return out;
}

moonbit_bytes_t moonuia_encode_png(moonbit_bytes_t pixels, int w, int h) {
  IWICImagingFactory *factory = NULL;
  IWICBitmapEncoder *encoder = NULL;
  IWICBitmapFrameEncode *frame = NULL;
  IStream *stream = NULL;
  WICPixelFormatGUID format = GUID_WICPixelFormat32bppBGRA;
  HGLOBAL memory = NULL;
  STATSTG stat = {0};
  moonbit_bytes_t result = NULL;
  HRESULT hr = CoCreateInstance(&CLSID_WICImagingFactory,NULL,CLSCTX_INPROC_SERVER,
                                &IID_IWICImagingFactory,(void **)&factory);
  if (SUCCEEDED(hr)) hr = CreateStreamOnHGlobal(NULL,TRUE,&stream);
  if (SUCCEEDED(hr)) hr = IWICImagingFactory_CreateEncoder(factory,&GUID_ContainerFormatPng,NULL,&encoder);
  if (SUCCEEDED(hr)) hr = IWICBitmapEncoder_Initialize(encoder,stream,WICBitmapEncoderNoCache);
  if (SUCCEEDED(hr)) hr = IWICBitmapEncoder_CreateNewFrame(encoder,&frame,NULL);
  if (SUCCEEDED(hr)) hr = IWICBitmapFrameEncode_Initialize(frame,NULL);
  if (SUCCEEDED(hr)) hr = IWICBitmapFrameEncode_SetSize(frame,w,h);
  if (SUCCEEDED(hr)) hr = IWICBitmapFrameEncode_SetPixelFormat(frame,&format);
  if (SUCCEEDED(hr) && !IsEqualGUID(&format,&GUID_WICPixelFormat32bppBGRA)) hr = WINCODEC_ERR_UNSUPPORTEDPIXELFORMAT;
  if (SUCCEEDED(hr)) hr = IWICBitmapFrameEncode_WritePixels(frame,h,w*4,Moonbit_array_length(pixels),pixels);
  if (SUCCEEDED(hr)) hr = IWICBitmapFrameEncode_Commit(frame);
  if (SUCCEEDED(hr)) hr = IWICBitmapEncoder_Commit(encoder);
  if (SUCCEEDED(hr)) hr = IStream_Stat(stream,&stat,STATFLAG_NONAME);
  if (SUCCEEDED(hr) && stat.cbSize.QuadPart > INT32_MAX) hr = E_OUTOFMEMORY;
  if (SUCCEEDED(hr)) hr = GetHGlobalFromStream(stream,&memory);
  if (SUCCEEDED(hr)) {
    void *data = GlobalLock(memory);
    if (!data) hr = last_win_error();
    else {
      result = moonbit_make_bytes_raw((int32_t)stat.cbSize.QuadPart);
      memcpy(result,data,(size_t)stat.cbSize.QuadPart);
      GlobalUnlock(memory);
    }
  }
  if (frame) IWICBitmapFrameEncode_Release(frame);
  if (encoder) IWICBitmapEncoder_Release(encoder);
  if (stream) IStream_Release(stream);
  if (factory) IWICImagingFactory_Release(factory);
  g_last_hr = hr;
  return result ? result : moonbit_make_bytes(0,0);
}

void moonuia_write_png(moonbit_string_t path, moonbit_bytes_t bytes) {
  BSTR name = mbt_to_bstr(path);
  if (!name) { g_last_hr = E_OUTOFMEMORY; return; }
  HANDLE file = CreateFileW(name,GENERIC_WRITE,0,NULL,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,NULL);
  if (file == INVALID_HANDLE_VALUE) g_last_hr = last_win_error();
  else {
    DWORD written = 0, size = Moonbit_array_length(bytes);
    g_last_hr = WriteFile(file,bytes,size,&written,NULL) && written == size ? S_OK : last_win_error();
    if (!CloseHandle(file) && SUCCEEDED(g_last_hr)) g_last_hr = last_win_error();
    if (FAILED(g_last_hr)) DeleteFileW(name);
  }
  SysFreeString(name);
}
