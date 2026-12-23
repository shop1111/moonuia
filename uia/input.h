// One SendInput call per gesture. Do not use clipboard state or attach input
// queues. Reject an unrelated foreground application and held modifiers.
static HRESULT input_target(IUIAutomationElement *e, BOOL keyboard, HWND *foreground) {
  if (!e) return E_POINTER;
  int pid = 0;
  BOOL enabled = FALSE, focused = FALSE;
  HRESULT hr = IUIAutomationElement_get_CurrentProcessId(e,&pid);
  if (SUCCEEDED(hr)) hr = IUIAutomationElement_get_CurrentIsEnabled(e,&enabled);
  if (SUCCEEDED(hr) && keyboard) hr = IUIAutomationElement_get_CurrentHasKeyboardFocus(e,&focused);
  if (FAILED(hr)) return hr;
  if (!enabled) return (HRESULT)0x80040200;
  if (keyboard && !focused) return HRESULT_FROM_WIN32(ERROR_INVALID_STATE);
  DWORD actual = 0;
  HWND hwnd = GetForegroundWindow();
  if (!hwnd || !GetWindowThreadProcessId(hwnd,&actual) || actual != (DWORD)pid) return E_ACCESSDENIED;
  int keys[] = { VK_CONTROL,VK_SHIFT,VK_MENU,VK_LWIN,VK_RWIN,VK_LBUTTON,VK_RBUTTON,VK_MBUTTON };
  for (int i=0; i<ARRAYSIZE(keys); ++i)
    if (GetAsyncKeyState(keys[i]) & 0x8000) return HRESULT_FROM_WIN32(ERROR_BUSY);
  *foreground = hwnd;
  return S_OK;
}

static INPUT keyboard_input(WORD code, DWORD flags) {
  INPUT event = {0};
  event.type = INPUT_KEYBOARD;
  if (flags & KEYEVENTF_UNICODE) event.ki.wScan = code;
  else event.ki.wVk = code;
  event.ki.dwFlags = flags;
  return event;
}

static DWORD key_flags(int vk) {
  switch (vk) {
    case VK_RCONTROL: case VK_RMENU: case VK_INSERT: case VK_DELETE:
    case VK_HOME: case VK_END: case VK_PRIOR: case VK_NEXT: case VK_LEFT:
    case VK_RIGHT: case VK_UP: case VK_DOWN: case VK_NUMLOCK: case VK_DIVIDE:
    case VK_LWIN: case VK_RWIN: case VK_APPS: case VK_SNAPSHOT:
      return KEYEVENTF_EXTENDEDKEY;
    default: return 0;
  }
}

void moonuia_keys(void *r, int32_t *keys) {
  HWND foreground;
  int n = Moonbit_array_length(keys);
  if (n < 1 || n > 16) { g_last_hr = E_INVALIDARG; return; }
  INPUT batch[32];
  for (int i=0; i<n; ++i) {
    DWORD flags = key_flags(keys[i]);
    batch[i] = keyboard_input((WORD)keys[i],flags);
    batch[2*n-1-i] = keyboard_input((WORD)keys[i],flags|KEYEVENTF_KEYUP);
  }
  g_last_hr = input_target(ELEM(r),TRUE,&foreground);
  if (FAILED(g_last_hr)) return;
  for (int i=0; i<n; ++i) {
    if (GetAsyncKeyState(keys[i]) & 0x8000) { g_last_hr = HRESULT_FROM_WIN32(ERROR_BUSY); return; }
  }
  if (foreground != GetForegroundWindow()) { g_last_hr = E_ACCESSDENIED; return; }
  SetLastError(0);
  int sent = (int)SendInput(2*n,batch,sizeof(INPUT));
  if (sent < 2*n) {
    g_last_hr = last_win_error();
    int held = sent <= n ? sent : 2*n-sent;
    if (held) SendInput(held,batch+2*n-held,sizeof(INPUT));
  }
}

void moonuia_type_text(void *r, moonbit_string_t text) {
  int n = Moonbit_array_length(text);
  if (n < 1 || n > 16384) { g_last_hr = E_INVALIDARG; return; }
  INPUT *batch = calloc(n*2,sizeof(INPUT));
  if (!batch) { g_last_hr = E_OUTOFMEMORY; return; }
  for (int i=0; i<n; ++i) {
    batch[i*2] = keyboard_input(text[i],KEYEVENTF_UNICODE);
    batch[i*2+1] = keyboard_input(text[i],KEYEVENTF_UNICODE|KEYEVENTF_KEYUP);
  }
  HWND foreground;
  g_last_hr = input_target(ELEM(r),TRUE,&foreground);
  if (SUCCEEDED(g_last_hr)) {
    SetLastError(0);
    int sent = (int)SendInput(2*n,batch,sizeof(INPUT));
    if (sent < 2*n) {
      g_last_hr = last_win_error();
      if (sent & 1) SendInput(1,batch+sent,sizeof(INPUT));
    }
  }
  free(batch);
}

int32_t *moonuia_clickable(void *r) {
  POINT pt = {0};
  BOOL valid = FALSE;
  g_last_hr = PTR(r) ? IUIAutomationElement_GetClickablePoint(ELEM(r),&pt,&valid) : E_POINTER;
  int32_t *out = moonbit_make_int32_array(valid ? 2 : 0,0);
  if (valid) {out[0] = pt.x; out[1] = pt.y;}
  return out;
}

int32_t *moonuia_cursor(void) {
  POINT pt = {0};
  g_last_hr = GetCursorPos(&pt) ? S_OK : last_win_error();
  int32_t *out = moonbit_make_int32_array(2,0);
  out[0] = pt.x;
  out[1] = pt.y;
  return out;
}

static INPUT mouse_input(DWORD flags, DWORD data) {
  INPUT event = {0};
  event.type = INPUT_MOUSE;
  event.mi.dwFlags = flags;
  event.mi.mouseData = data;
  return event;
}

static BOOL move_input(INPUT *out, int x, int y, HWND owner) {
  POINT point = {x,y};
  if (GetAncestor(WindowFromPoint(point),GA_ROOT) != owner) return FALSE;
  int w = GetSystemMetrics(SM_CXVIRTUALSCREEN), h = GetSystemMetrics(SM_CYVIRTUALSCREEN);
  int64_t dx = (int64_t)x - GetSystemMetrics(SM_XVIRTUALSCREEN);
  int64_t dy = (int64_t)y - GetSystemMetrics(SM_YVIRTUALSCREEN);
  if (dx < 0 || dy < 0 || dx >= w || dy >= h) return FALSE;
  *out = mouse_input(MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE |
                      MOUSEEVENTF_VIRTUALDESK | MOUSEEVENTF_MOVE_NOCOALESCE,0);
  out->mi.dx = (LONG)((dx*65536+32768)/w);
  out->mi.dy = (LONG)((dy*65536+32768)/h);
  return TRUE;
}

// Click count 0 means move only. A nonzero step count requests a drag.
void moonuia_mouse(void *r, int x, int y, int button, int clicks, int wheel,
                   int horizontal, int end_x, int end_y, int steps) {
  const DWORD down[] = {MOUSEEVENTF_LEFTDOWN,MOUSEEVENTF_RIGHTDOWN,MOUSEEVENTF_MIDDLEDOWN};
  const DWORD up[] = {MOUSEEVENTF_LEFTUP,MOUSEEVENTF_RIGHTUP,MOUSEEVENTF_MIDDLEUP};
  HWND foreground;
  g_last_hr = input_target(ELEM(r),FALSE,&foreground);
  if (FAILED(g_last_hr)) return;
  INPUT batch[132];
  int n = 0;
  if (!move_input(&batch[n++],x,y,foreground)) { g_last_hr = E_ACCESSDENIED; return; }
  if (steps) {
    batch[n++] = mouse_input(down[button],0);
    for (int i=1; i<=steps; ++i) {
      int px = (int)(x+((int64_t)end_x-x)*i/steps), py = (int)(y+((int64_t)end_y-y)*i/steps);
      if (!move_input(&batch[n++],px,py,foreground)) { g_last_hr = E_ACCESSDENIED; return; }
    }
    batch[n++] = mouse_input(up[button],0);
  } else if (wheel) {
    batch[n++] = mouse_input(horizontal ? MOUSEEVENTF_HWHEEL : MOUSEEVENTF_WHEEL,(DWORD)wheel);
  } else {
    for (int i=0; i<clicks; ++i) {
      batch[n++] = mouse_input(down[button],0);
      batch[n++] = mouse_input(up[button],0);
    }
  }
  if (foreground != GetForegroundWindow()) { g_last_hr = E_ACCESSDENIED; return; }
  SetLastError(0);
  int sent = (int)SendInput(n,batch,sizeof(INPUT));
  if (sent < n) {
    g_last_hr = last_win_error();
    if (sent>=2 && (steps || (clicks && !(sent&1)))) {
      INPUT release = mouse_input(up[button],0);
      SendInput(1,&release,sizeof(INPUT));
    }
  }
}

void moonuia_activate(void *r) {
  UIA_HWND hwnd = 0;
  g_last_hr = PTR(r) ? IUIAutomationElement_get_CurrentNativeWindowHandle(ELEM(r),&hwnd) : E_POINTER;
  if (FAILED(g_last_hr)) return;
  if (!hwnd || !IsWindow((HWND)(intptr_t)hwnd)) { g_last_hr = E_INVALIDARG; return; }
  HWND root = GetAncestor((HWND)(intptr_t)hwnd,GA_ROOT);
  if (IsIconic(root)) ShowWindowAsync(root,SW_RESTORE);
  if (!SetForegroundWindow(root)) g_last_hr = E_ACCESSDENIED;
}
