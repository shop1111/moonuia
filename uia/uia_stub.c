// moonuia probe: Windows UI Automation (COM) client stub for the MoonBit C backend.
// Plain C via COBJMACROS; no C++ needed. Every COM pointer handed to MoonBit is
// wrapped in an external object whose finalizer calls Release exactly once.
#ifndef UNICODE
#define UNICODE
#endif
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <ole2.h>
#include <oleauto.h>
#include <psapi.h>
#include <UIAutomationClient.h>
#include <string.h>
#include "moonbit.h"

#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "oleaut32.lib")
#pragma comment(lib, "user32.lib")

// The header only declares these (EXTERN_C const IID ...); the definitions live in
// uiautomationcore.lib. Defining local copies avoids depending on that import lib.
static const CLSID moonuia_CLSID_CUIAutomation = {
  0xff48dba4, 0x60ef, 0x4201, {0xaa, 0x87, 0x54, 0x10, 0x3e, 0xef, 0x59, 0x4e}};
static const IID moonuia_IID_IUIAutomation = {
  0x30cbe57d, 0xd9d0, 0x452a, {0xab, 0x13, 0x7a, 0xc5, 0xac, 0x48, 0x25, 0xee}};

enum { K_ELEM, K_COND, K_WALKER, K_CACHE, K_ARRAY, K_PATTERN, K_COUNT };

typedef struct {
  IUnknown *p;
  int32_t kind;
} moonuia_ref;

static IUIAutomation *g_uia = NULL;
static int g_com_alive = 0;
static __declspec(thread) HRESULT g_last_hr = S_OK;
static int64_t g_created[K_COUNT], g_released[K_COUNT], g_zero[K_COUNT],
  g_null_final[K_COUNT], g_after_uninit[K_COUNT];

static void moonuia_ref_finalize(void *self) {
  moonuia_ref *r = (moonuia_ref *)self;
  if (r->p == NULL) {
    // Already released explicitly (or never held anything): nothing to do.
    g_null_final[r->kind]++;
    return;
  }
  if (!g_com_alive) {
    // COM is gone; calling Release now would touch freed proxies. Leak at exit.
    g_after_uninit[r->kind]++;
    r->p = NULL;
    return;
  }
  ULONG n = IUnknown_Release(r->p);
  r->p = NULL;
  g_released[r->kind]++;
  if (n == 0) g_zero[r->kind]++;
}

static moonuia_ref *wrap(void *p, int32_t kind) {
  moonuia_ref *r = (moonuia_ref *)moonbit_make_external_object(
    moonuia_ref_finalize, sizeof(moonuia_ref));
  r->p = (IUnknown *)p;
  r->kind = kind;
  if (p) g_created[kind]++;
  return r;
}

#define ELEM(r) ((IUIAutomationElement *)((moonuia_ref *)(r))->p)

static moonbit_string_t bstr_to_mbt(BSTR b) {
  int32_t n = b ? (int32_t)SysStringLen(b) : 0;
  moonbit_string_t s = moonbit_make_string(n, 0);
  if (n) memcpy(s, b, (size_t)n * sizeof(uint16_t));
  return s;
}

static BSTR mbt_to_bstr(moonbit_string_t s) {
  return SysAllocStringLen((const OLECHAR *)s, (UINT)Moonbit_array_length(s));
}

// ---------------------------------------------------------------- lifecycle

int32_t moonuia_init(int32_t mta) {
  // Without this, a DPI-unaware process gets BoundingRectangle values virtualized to
  // 96 DPI (e.g. scaled by 1/1.25 at 125%), which disagree with every other UIA tool.
  // Ignored (returns FALSE) if awareness was already set, e.g. by a manifest.
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  HRESULT hr = CoInitializeEx(NULL, mta ? COINIT_MULTITHREADED : COINIT_APARTMENTTHREADED);
  if (FAILED(hr)) return hr;
  g_com_alive = 1;
  hr = CoCreateInstance(&moonuia_CLSID_CUIAutomation, NULL, CLSCTX_INPROC_SERVER,
                        &moonuia_IID_IUIAutomation, (void **)&g_uia);
  return hr;
}

void moonuia_uninit(void) {
  if (g_uia) {
    IUIAutomation_Release(g_uia);
    g_uia = NULL;
  }
  if (g_com_alive) {
    CoUninitialize();
    g_com_alive = 0;
  }
}

int32_t moonuia_last_hr(void) { return g_last_hr; }

int64_t moonuia_stat(int32_t which, int32_t kind) {
  switch (which) {
  case 0: return g_created[kind];
  case 1: return g_released[kind];
  case 2: return g_zero[kind];
  case 3: return g_null_final[kind];
  case 4: return g_after_uninit[kind];
  default: return -1;
  }
}

moonbit_string_t moonuia_hr_message(int32_t hr) {
  WCHAR *buf = NULL;
  DWORD n = FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_ALLOCATE_BUFFER |
                             FORMAT_MESSAGE_IGNORE_INSERTS,
                           NULL, (DWORD)hr, 0, (LPWSTR)&buf, 0, NULL);
  while (n > 0 && (buf[n - 1] == L'\r' || buf[n - 1] == L'\n' || buf[n - 1] == L' ')) n--;
  moonbit_string_t s = moonbit_make_string((int32_t)n, 0);
  if (n) memcpy(s, buf, n * sizeof(WCHAR));
  if (buf) LocalFree(buf);
  return s;
}

// ---------------------------------------------------------------- misc helpers

double moonuia_now_ms(void) {
  static LARGE_INTEGER freq;
  LARGE_INTEGER now;
  if (freq.QuadPart == 0) QueryPerformanceFrequency(&freq);
  QueryPerformanceCounter(&now);
  return (double)now.QuadPart * 1000.0 / (double)freq.QuadPart;
}

void moonuia_sleep_ms(int32_t ms) { Sleep((DWORD)ms); }

int64_t moonuia_private_bytes(void) {
  PROCESS_MEMORY_COUNTERS_EX pmc;
  pmc.cb = sizeof(pmc);
  if (!K32GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS *)&pmc, sizeof(pmc)))
    return -1;
  return (int64_t)pmc.PrivateUsage;
}

// Returns the PID of the launcher process (may differ from the real app PID for
// packaged apps such as the Windows 11 Notepad), or -GetLastError() on failure.
int32_t moonuia_spawn(moonbit_string_t cmdline) {
  int32_t n = Moonbit_array_length(cmdline);
  WCHAR *buf = (WCHAR *)malloc(((size_t)n + 1) * sizeof(WCHAR));
  memcpy(buf, cmdline, (size_t)n * sizeof(WCHAR));
  buf[n] = 0;
  STARTUPINFOW si;
  PROCESS_INFORMATION pi;
  memset(&si, 0, sizeof(si));
  si.cb = sizeof(si);
  BOOL ok = CreateProcessW(NULL, buf, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi);
  free(buf);
  if (!ok) return -(int32_t)GetLastError();
  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);
  return (int32_t)pi.dwProcessId;
}

// ---------------------------------------------------------------- elements

void *moonuia_root(void) {
  IUIAutomationElement *e = NULL;
  g_last_hr = g_uia ? IUIAutomation_GetRootElement(g_uia, &e) : E_POINTER;
  return wrap(e, K_ELEM);
}

void *moonuia_from_handle(int64_t hwnd) {
  IUIAutomationElement *e = NULL;
  g_last_hr = IUIAutomation_ElementFromHandle(g_uia, (UIA_HWND)(intptr_t)hwnd, &e);
  return wrap(e, K_ELEM);
}

int32_t moonuia_is_null(void *r) { return ((moonuia_ref *)r)->p == NULL; }

// Deterministic early release; the finalizer then sees NULL and does nothing.
void moonuia_release(void *r) {
  moonuia_ref *ref = (moonuia_ref *)r;
  if (ref->p && g_com_alive) {
    ULONG n = IUnknown_Release(ref->p);
    g_released[ref->kind]++;
    if (n == 0) g_zero[ref->kind]++;
  }
  ref->p = NULL;
}

// COM refcount as seen by AddRef/Release (diagnostic only).
int32_t moonuia_refcount(void *r) {
  IUnknown *p = ((moonuia_ref *)r)->p;
  if (!p) return 0;
  IUnknown_AddRef(p);
  return (int32_t)IUnknown_Release(p);
}

int32_t moonuia_same(void *a, void *b) {
  BOOL same = FALSE;
  if (!ELEM(a) || !ELEM(b)) return 0;
  g_last_hr = IUIAutomation_CompareElements(g_uia, ELEM(a), ELEM(b), &same);
  return same ? 1 : 0;
}

typedef HRESULT (*bstr_getter)(IUIAutomationElement *, BSTR *);

static HRESULT get_name(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CurrentName(e, b); }
static HRESULT get_aid(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CurrentAutomationId(e, b); }
static HRESULT get_cls(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CurrentClassName(e, b); }
static HRESULT get_fw(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CurrentFrameworkId(e, b); }
static HRESULT get_cname(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CachedName(e, b); }
static HRESULT get_caid(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CachedAutomationId(e, b); }
static HRESULT get_ccls(IUIAutomationElement *e, BSTR *b) { return IUIAutomationElement_get_CachedClassName(e, b); }

static moonbit_string_t call_bstr(void *r, bstr_getter f) {
  BSTR b = NULL;
  if (!ELEM(r)) {
    g_last_hr = E_POINTER;
    return moonbit_make_string(0, 0);
  }
  g_last_hr = f(ELEM(r), &b);
  moonbit_string_t s = bstr_to_mbt(SUCCEEDED(g_last_hr) ? b : NULL);
  if (b) SysFreeString(b);
  return s;
}

// which: 0 name, 1 automation id, 2 class name, 3 framework id; cached = 1 reads the cache.
moonbit_string_t moonuia_elem_str(void *r, int32_t which, int32_t cached) {
  static const bstr_getter cur[] = {get_name, get_aid, get_cls, get_fw};
  static const bstr_getter cac[] = {get_cname, get_caid, get_ccls, get_fw};
  return call_bstr(r, cached ? cac[which & 3] : cur[which & 3]);
}

// which: 0 control type, 1 process id, 2 native window handle (low 32 bits sign-extended)
int64_t moonuia_elem_int(void *r, int32_t which, int32_t cached) {
  IUIAutomationElement *e = ELEM(r);
  if (!e) {
    g_last_hr = E_POINTER;
    return 0;
  }
  CONTROLTYPEID ct = 0;
  int pid = 0;
  UIA_HWND h = 0;
  switch (which) {
  case 0:
    g_last_hr = cached ? IUIAutomationElement_get_CachedControlType(e, &ct)
                       : IUIAutomationElement_get_CurrentControlType(e, &ct);
    return ct;
  case 1:
    g_last_hr = IUIAutomationElement_get_CurrentProcessId(e, &pid);
    return pid;
  case 2:
    g_last_hr = IUIAutomationElement_get_CurrentNativeWindowHandle(e, &h);
    return (int64_t)(intptr_t)h;
  }
  g_last_hr = E_INVALIDARG;
  return 0;
}

double *moonuia_elem_rect(void *r, int32_t cached) {
  RECT rc = {0, 0, 0, 0};
  double *out = moonbit_make_double_array(4, 0.0);
  IUIAutomationElement *e = ELEM(r);
  if (!e) {
    g_last_hr = E_POINTER;
    return out;
  }
  g_last_hr = cached ? IUIAutomationElement_get_CachedBoundingRectangle(e, &rc)
                     : IUIAutomationElement_get_CurrentBoundingRectangle(e, &rc);
  out[0] = rc.left;
  out[1] = rc.top;
  out[2] = rc.right - rc.left;
  out[3] = rc.bottom - rc.top;
  return out;
}

// SAFEARRAY(VT_I4) -> FixedArray[Int]
int32_t *moonuia_elem_runtime_id(void *r) {
  SAFEARRAY *sa = NULL;
  IUIAutomationElement *e = ELEM(r);
  if (!e) {
    g_last_hr = E_POINTER;
    return moonbit_make_int32_array(0, 0);
  }
  g_last_hr = IUIAutomationElement_GetRuntimeId(e, &sa);
  if (FAILED(g_last_hr) || sa == NULL) return moonbit_make_int32_array(0, 0);
  LONG lo = 0, hi = -1;
  SafeArrayGetLBound(sa, 1, &lo);
  SafeArrayGetUBound(sa, 1, &hi);
  int32_t n = (int32_t)(hi - lo + 1);
  int32_t *out = moonbit_make_int32_array(n < 0 ? 0 : n, 0);
  int *data = NULL;
  if (n > 0 && SUCCEEDED(SafeArrayAccessData(sa, (void **)&data))) {
    memcpy(out, data, (size_t)n * sizeof(int32_t));
    SafeArrayUnaccessData(sa);
  }
  SafeArrayDestroy(sa);
  return out;
}

// Generic VARIANT path: GetCurrentPropertyValue / GetCachedPropertyValue.
// Returns the VARTYPE; the converted value is fetched with the two helpers below.
static __declspec(thread) VARIANT g_var;

int32_t moonuia_prop_fetch(void *r, int32_t prop, int32_t cached) {
  VariantClear(&g_var);
  IUIAutomationElement *e = ELEM(r);
  if (!e) {
    g_last_hr = E_POINTER;
    return VT_EMPTY;
  }
  g_last_hr = cached ? IUIAutomationElement_GetCachedPropertyValue(e, (PROPERTYID)prop, &g_var)
                     : IUIAutomationElement_GetCurrentPropertyValue(e, (PROPERTYID)prop, &g_var);
  return g_var.vt;
}

moonbit_string_t moonuia_prop_as_string(void) {
  if (g_var.vt == VT_BSTR) return bstr_to_mbt(g_var.bstrVal);
  VARIANT tmp;
  VariantInit(&tmp);
  moonbit_string_t s;
  if (g_var.vt != VT_EMPTY && !(g_var.vt & VT_ARRAY) && g_var.vt != VT_UNKNOWN &&
      SUCCEEDED(VariantChangeType(&tmp, &g_var, 0, VT_BSTR)))
    s = bstr_to_mbt(tmp.bstrVal);
  else
    s = moonbit_make_string(0, 0);
  VariantClear(&tmp);
  return s;
}

int64_t moonuia_prop_as_int(void) {
  switch (g_var.vt) {
  case VT_I4: return g_var.lVal;
  case VT_BOOL: return g_var.boolVal ? 1 : 0;
  case VT_I8: return g_var.llVal;
  default: return 0;
  }
}

// ---------------------------------------------------------------- conditions

void *moonuia_cond_true(void) {
  IUIAutomationCondition *c = NULL;
  g_last_hr = IUIAutomation_CreateTrueCondition(g_uia, &c);
  return wrap(c, K_COND);
}

void *moonuia_cond_int(int32_t prop, int32_t value) {
  IUIAutomationCondition *c = NULL;
  VARIANT v;
  VariantInit(&v);
  v.vt = VT_I4;
  v.lVal = value;
  g_last_hr = IUIAutomation_CreatePropertyCondition(g_uia, (PROPERTYID)prop, v, &c);
  return wrap(c, K_COND);
}

void *moonuia_cond_str(int32_t prop, moonbit_string_t value) {
  IUIAutomationCondition *c = NULL;
  VARIANT v;
  VariantInit(&v);
  v.vt = VT_BSTR;
  v.bstrVal = mbt_to_bstr(value);
  g_last_hr = IUIAutomation_CreatePropertyCondition(g_uia, (PROPERTYID)prop, v, &c);
  VariantClear(&v);
  return wrap(c, K_COND);
}

void *moonuia_cond_and(void *a, void *b) {
  IUIAutomationCondition *c = NULL;
  g_last_hr = IUIAutomation_CreateAndCondition(
    g_uia, (IUIAutomationCondition *)((moonuia_ref *)a)->p,
    (IUIAutomationCondition *)((moonuia_ref *)b)->p, &c);
  return wrap(c, K_COND);
}

// ---------------------------------------------------------------- search

void *moonuia_find_first(void *r, int32_t scope, void *cond) {
  IUIAutomationElement *found = NULL;
  g_last_hr = IUIAutomationElement_FindFirst(
    ELEM(r), (enum TreeScope)scope, (IUIAutomationCondition *)((moonuia_ref *)cond)->p, &found);
  return wrap(found, K_ELEM);
}

void *moonuia_find_all(void *r, int32_t scope, void *cond, void *cache) {
  IUIAutomationElementArray *arr = NULL;
  IUIAutomationCondition *c = (IUIAutomationCondition *)((moonuia_ref *)cond)->p;
  if (cache && ((moonuia_ref *)cache)->p)
    g_last_hr = IUIAutomationElement_FindAllBuildCache(
      ELEM(r), (enum TreeScope)scope, c, (IUIAutomationCacheRequest *)((moonuia_ref *)cache)->p,
      &arr);
  else
    g_last_hr = IUIAutomationElement_FindAll(ELEM(r), (enum TreeScope)scope, c, &arr);
  return wrap(arr, K_ARRAY);
}

int32_t moonuia_array_len(void *a) {
  int len = 0;
  IUIAutomationElementArray *arr = (IUIAutomationElementArray *)((moonuia_ref *)a)->p;
  if (!arr) return 0;
  g_last_hr = IUIAutomationElementArray_get_Length(arr, &len);
  return len;
}

void *moonuia_array_get(void *a, int32_t i) {
  IUIAutomationElement *e = NULL;
  IUIAutomationElementArray *arr = (IUIAutomationElementArray *)((moonuia_ref *)a)->p;
  g_last_hr = arr ? IUIAutomationElementArray_GetElement(arr, i, &e) : E_POINTER;
  return wrap(e, K_ELEM);
}

void *moonuia_cache_request(int32_t *props, int32_t scope) {
  IUIAutomationCacheRequest *req = NULL;
  g_last_hr = IUIAutomation_CreateCacheRequest(g_uia, &req);
  if (SUCCEEDED(g_last_hr)) {
    int32_t n = Moonbit_array_length(props);
    for (int32_t i = 0; i < n && SUCCEEDED(g_last_hr); i++)
      g_last_hr = IUIAutomationCacheRequest_AddProperty(req, (PROPERTYID)props[i]);
    if (SUCCEEDED(g_last_hr))
      g_last_hr = IUIAutomationCacheRequest_put_TreeScope(req, (enum TreeScope)scope);
  }
  return wrap(req, K_CACHE);
}

// ---------------------------------------------------------------- tree walker

void *moonuia_control_walker(void) {
  IUIAutomationTreeWalker *w = NULL;
  g_last_hr = IUIAutomation_get_ControlViewWalker(g_uia, &w);
  return wrap(w, K_WALKER);
}

// which: 0 parent, 1 first child, 2 next sibling
void *moonuia_walk(void *w, void *r, int32_t which) {
  IUIAutomationTreeWalker *tw = (IUIAutomationTreeWalker *)((moonuia_ref *)w)->p;
  IUIAutomationElement *out = NULL;
  switch (which) {
  case 0: g_last_hr = IUIAutomationTreeWalker_GetParentElement(tw, ELEM(r), &out); break;
  case 1: g_last_hr = IUIAutomationTreeWalker_GetFirstChildElement(tw, ELEM(r), &out); break;
  case 2: g_last_hr = IUIAutomationTreeWalker_GetNextSiblingElement(tw, ELEM(r), &out); break;
  default: g_last_hr = E_INVALIDARG;
  }
  return wrap(out, K_ELEM);
}

// ---------------------------------------------------------------- patterns

void *moonuia_pattern(void *r, int32_t pattern_id) {
  IUnknown *p = NULL;
  g_last_hr = ELEM(r) ? IUIAutomationElement_GetCurrentPattern(ELEM(r), (PATTERNID)pattern_id, &p)
                      : E_POINTER;
  return wrap(p, K_PATTERN);
}

int32_t moonuia_invoke(void *pat) {
  IUIAutomationInvokePattern *p = (IUIAutomationInvokePattern *)((moonuia_ref *)pat)->p;
  return g_last_hr = p ? IUIAutomationInvokePattern_Invoke(p) : E_POINTER;
}

int32_t moonuia_value_set(void *pat, moonbit_string_t s) {
  IUIAutomationValuePattern *p = (IUIAutomationValuePattern *)((moonuia_ref *)pat)->p;
  if (!p) return g_last_hr = E_POINTER;
  BSTR b = mbt_to_bstr(s);
  g_last_hr = IUIAutomationValuePattern_SetValue(p, b);
  SysFreeString(b);
  return g_last_hr;
}

moonbit_string_t moonuia_value_get(void *pat) {
  IUIAutomationValuePattern *p = (IUIAutomationValuePattern *)((moonuia_ref *)pat)->p;
  BSTR b = NULL;
  g_last_hr = p ? IUIAutomationValuePattern_get_CurrentValue(p, &b) : E_POINTER;
  moonbit_string_t s = bstr_to_mbt(SUCCEEDED(g_last_hr) ? b : NULL);
  if (b) SysFreeString(b);
  return s;
}

int32_t moonuia_window_close(void *pat) {
  IUIAutomationWindowPattern *p = (IUIAutomationWindowPattern *)((moonuia_ref *)pat)->p;
  return g_last_hr = p ? IUIAutomationWindowPattern_Close(p) : E_POINTER;
}

// A wrapper holding NULL, used where the API takes an optional COM object.
void *moonuia_null(int32_t kind) { return wrap(NULL, kind); }
