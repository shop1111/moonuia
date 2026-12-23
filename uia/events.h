// UIA can enter these callbacks on multiple arbitrary threads and can deliver
// late callbacks after removal. Only native, independently refcounted data is
// reachable from callbacks. Never enter the MoonBit runtime from a callback.
enum { EV_AUTO, EV_PROPERTY, EV_STRUCTURE, EV_FOCUS };

typedef struct {
  int id, detail, pid, control;
  DWORD thread;
  int64_t sequence;
  BSTR automation_id;
  VARIANT value;
  SAFEARRAY *runtime_id;
} event_record;

typedef struct {
  const void *vtbl;
  LONG refs;
  int kind, event_id, filter_pid;
  IUIAutomationElement *source; // accessed only by client thread during removal
  HANDLE ready;
  SRWLOCK lock;
  int closed, head, count, capacity;
  int64_t dropped;
  SAFEARRAY *last_id;
  event_record queue[];
} event_sink;

// Interface identifiers from the platform SDK. Each object implements a
// single handler interface and IUnknown with the same object identity.
static const IID sink_ids[] = {
  {0x146c3c17,0xf12e,0x4e22,{0x8c,0x27,0xf8,0x94,0xb9,0xb7,0x9c,0x69}},
  {0x40cd37d4,0xc756,0x4b0c,{0x8c,0x6f,0xbd,0xdf,0xee,0xb1,0x3b,0x50}},
  {0xe81d1b4e,0x11c5,0x42f8,{0x97,0x54,0xe7,0x03,0x6c,0x79,0xf0,0x54}},
  {0xc270f6b5,0x5c69,0x4290,{0x97,0x45,0x7a,0x7f,0x97,0x16,0x94,0x68}}
};

static void dispose_event(event_record *rec) {
  SysFreeString(rec->automation_id);
  VariantClear(&rec->value);
  if (rec->runtime_id) SafeArrayDestroy(rec->runtime_id);
}

static ULONG sink_release(event_sink *s) {
  LONG n = InterlockedDecrement(&s->refs);
  if (!n) {
    for (int i=0; i<s->count; ++i) dispose_event(&s->queue[(s->head+i)%s->capacity]);
    if (s->last_id) SafeArrayDestroy(s->last_id);
    if (s->ready) CloseHandle(s->ready);
    free(s);
  }
  return n;
}

#define SINK_METHODS(tag, type) \
static ULONG STDMETHODCALLTYPE tag##_add(type *self) { \
  return InterlockedIncrement(&((event_sink *)self)->refs); \
} \
static ULONG STDMETHODCALLTYPE tag##_release(type *self) { \
  return sink_release((event_sink *)self); \
} \
static HRESULT STDMETHODCALLTYPE tag##_query(type *self, REFIID id, void **out) { \
  if (!out) return E_POINTER; \
  *out = NULL; \
  if (!IsEqualIID(id, &IID_IUnknown) && !IsEqualIID(id, &sink_ids[((event_sink *)self)->kind])) return E_NOINTERFACE; \
  tag##_add(self); *out = self; return S_OK; \
}

SINK_METHODS(ev, IUIAutomationEventHandler)
SINK_METHODS(prop, IUIAutomationPropertyChangedEventHandler)
SINK_METHODS(tree, IUIAutomationStructureChangedEventHandler)
SINK_METHODS(focus, IUIAutomationFocusChangedEventHandler)

static volatile LONG64 delivery_order;

static HRESULT enqueue_event(event_sink *s, IUIAutomationElement *sender, int id,
                             int detail, VARIANT *value, SAFEARRAY *child_id) {
  event_record rec = {0};
  rec.id = id;
  rec.detail = detail;
  rec.thread = GetCurrentThreadId();
  if (sender) IUIAutomationElement_get_CachedProcessId(sender, &rec.pid);
  if (s->filter_pid && s->filter_pid != rec.pid) return S_OK;
  if (sender) {
    IUIAutomationElement_get_CachedControlType(sender, &rec.control);
    IUIAutomationElement_get_CachedAutomationId(sender, &rec.automation_id);
    if (!child_id) {
      VARIANT v;
      VariantInit(&v);
      if (SUCCEEDED(IUIAutomationElement_GetCachedPropertyValue(sender, UIA_RuntimeIdPropertyId, &v))
          && v.vt == (VT_ARRAY|VT_I4)) {
        rec.runtime_id = v.parray;
        v.vt = VT_EMPTY;
      }
      VariantClear(&v);
    }
  }
  if (child_id) SafeArrayCopy(child_id, &rec.runtime_id);
  // Do not carry apartment-bound interfaces, provider buffers or BYREF values.
  if (value && (value->vt == VT_BOOL || value->vt == VT_I4 || value->vt == VT_I8 ||
                value->vt == VT_R8 || value->vt == VT_BSTR)) VariantCopy(&rec.value, value);
  AcquireSRWLockExclusive(&s->lock);
  if (s->closed) {
    ReleaseSRWLockExclusive(&s->lock);
    dispose_event(&rec);
    return S_OK;
  }
  if (s->count == s->capacity) {
    dispose_event(&s->queue[s->head]);
    s->head = (s->head+1)%s->capacity;
    s->count--;
    s->dropped++;
  }
  rec.sequence = InterlockedIncrement64(&delivery_order);
  s->queue[(s->head+s->count)%s->capacity] = rec;
  s->count++;
  SetEvent(s->ready);
  ReleaseSRWLockExclusive(&s->lock);
  return S_OK;
}

static HRESULT STDMETHODCALLTYPE on_event(IUIAutomationEventHandler *h, IUIAutomationElement *e, EVENTID id) {
  return enqueue_event((event_sink *)h,e,id,0,NULL,NULL);
}
static HRESULT STDMETHODCALLTYPE on_prop(IUIAutomationPropertyChangedEventHandler *h, IUIAutomationElement *e, PROPERTYID id, VARIANT value) {
  return enqueue_event((event_sink *)h,e,20004,id,&value,NULL);
}
static HRESULT STDMETHODCALLTYPE on_tree(IUIAutomationStructureChangedEventHandler *h, IUIAutomationElement *e, enum StructureChangeType type, SAFEARRAY *child) {
  return enqueue_event((event_sink *)h,e,20002,type,NULL,child);
}
static HRESULT STDMETHODCALLTYPE on_focus(IUIAutomationFocusChangedEventHandler *h, IUIAutomationElement *e) {
  return enqueue_event((event_sink *)h,e,20005,0,NULL,NULL);
}

static const IUIAutomationEventHandlerVtbl ev_vtbl = {ev_query,ev_add,ev_release,on_event};
static const IUIAutomationPropertyChangedEventHandlerVtbl prop_vtbl = {prop_query,prop_add,prop_release,on_prop};
static const IUIAutomationStructureChangedEventHandlerVtbl tree_vtbl = {tree_query,tree_add,tree_release,on_tree};
static const IUIAutomationFocusChangedEventHandlerVtbl focus_vtbl = {focus_query,focus_add,focus_release,on_focus};

static HRESULT detach_handler(IUnknown *handler) {
  event_sink *s = (event_sink *)handler;
  AcquireSRWLockExclusive(&s->lock);
  if (s->closed) { ReleaseSRWLockExclusive(&s->lock); return S_OK; }
  s->closed = 1;
  ReleaseSRWLockExclusive(&s->lock);
  HRESULT hr;
  switch (s->kind) {
    case EV_AUTO: hr = IUIAutomation_RemoveAutomationEventHandler(g_uia,s->event_id,s->source,(IUIAutomationEventHandler *)s); break;
    case EV_PROPERTY: hr = IUIAutomation_RemovePropertyChangedEventHandler(g_uia,s->source,(IUIAutomationPropertyChangedEventHandler *)s); break;
    case EV_STRUCTURE: hr = IUIAutomation_RemoveStructureChangedEventHandler(g_uia,s->source,(IUIAutomationStructureChangedEventHandler *)s); break;
    default: hr = IUIAutomation_RemoveFocusChangedEventHandler(g_uia,(IUIAutomationFocusChangedEventHandler *)s);
  }
  if (s->source) IUIAutomationElement_Release(s->source);
  s->source = NULL;
  return hr;
}

void *moonuia_subscribe(void *r, int kind, int id, int scope, int32_t *props,
                        int capacity, int filter_pid, void *cache) {
  if (!g_uia || !PTR(r) || !PTR(cache)) return invalid(K_SUB);
  if (!g_mta) { g_last_hr = RPC_E_WRONG_THREAD; return wrap(NULL,K_SUB); }
  static const void *vtables[] = {&ev_vtbl,&prop_vtbl,&tree_vtbl,&focus_vtbl};
  event_sink *s = calloc(1, sizeof(*s) + sizeof(event_record)*(size_t)capacity);
  if (!s) { g_last_hr = E_OUTOFMEMORY; return wrap(NULL,K_SUB); }
  s->refs = 1;
  s->kind = kind;
  s->vtbl = vtables[kind];
  s->event_id = id;
  s->capacity = capacity;
  s->filter_pid = filter_pid;
  s->ready = CreateEventW(NULL,TRUE,FALSE,NULL);
  if (!s->ready) {
    g_last_hr = HRESULT_FROM_WIN32(GetLastError());
    sink_release(s);
    return wrap(NULL,K_SUB);
  }
  IUIAutomationCacheRequest *req = (IUIAutomationCacheRequest *)PTR(cache);
  IUIAutomationElement *e = ELEM(r);
  switch (kind) {
    case EV_AUTO: g_last_hr = IUIAutomation_AddAutomationEventHandler(g_uia,id,e,scope,req,(IUIAutomationEventHandler *)s); break;
    case EV_PROPERTY: g_last_hr = IUIAutomation_AddPropertyChangedEventHandlerNativeArray(g_uia,e,scope,req,(IUIAutomationPropertyChangedEventHandler *)s,props,Moonbit_array_length(props)); break;
    case EV_STRUCTURE: g_last_hr = IUIAutomation_AddStructureChangedEventHandler(g_uia,e,scope,req,(IUIAutomationStructureChangedEventHandler *)s); break;
    default: g_last_hr = IUIAutomation_AddFocusChangedEventHandler(g_uia,req,(IUIAutomationFocusChangedEventHandler *)s);
  }
  if (FAILED(g_last_hr)) { sink_release(s); return wrap(NULL,K_SUB); }
  if (kind != EV_FOCUS) { IUIAutomationElement_AddRef(e); s->source = e; }
  return wrap(s,K_SUB);
}

void moonuia_unsubscribe(void *r) {
  HRESULT hr = PTR(r) ? detach_handler(PTR(r)) : S_OK;
  moonuia_release(r);
  g_last_hr = hr;
}

int64_t moonuia_dropped(void *r) {
  event_sink *s = (event_sink *)PTR(r);
  if (!s) { g_last_hr = E_POINTER; return 0; }
  AcquireSRWLockShared(&s->lock);
  int64_t count = s->dropped;
  ReleaseSRWLockShared(&s->lock);
  g_last_hr = S_OK;
  return count;
}

// One reader on the registering thread. Reset the event under the producer's lock.
moonbit_string_t moonuia_next_event(void *r, int timeout, int32_t *fields, int64_t *order) {
  event_sink *s = (event_sink *)PTR(r);
  g_last_hr = S_OK;
  if (!s) g_last_hr = E_POINTER;
  else {
    DWORD status = WaitForSingleObject(s->ready,(DWORD)timeout);
    if (status == WAIT_OBJECT_0) {
      AcquireSRWLockExclusive(&s->lock);
      event_record rec = s->queue[s->head];
      s->head = (s->head+1)%s->capacity;
      if (--s->count == 0) ResetEvent(s->ready);
      ReleaseSRWLockExclusive(&s->lock);
      order[0] = rec.sequence;
      fields[0] = rec.id;
      fields[1] = rec.detail;
      fields[2] = rec.pid;
      fields[3] = rec.control;
      fields[4] = rec.value.vt;
      fields[5] = rec.thread;
      VariantClear(&g_var);
      g_var = rec.value;
      if (s->last_id) SafeArrayDestroy(s->last_id);
      s->last_id = rec.runtime_id;
      moonbit_string_t result = bstr_to_mbt(rec.automation_id);
      SysFreeString(rec.automation_id);
      return result;
    }
    if (status == WAIT_FAILED) g_last_hr = HRESULT_FROM_WIN32(GetLastError());
  }
  return moonbit_make_string(0,0);
}

int32_t *moonuia_event_id(void *r) {
  event_sink *s = (event_sink *)PTR(r);
  g_last_hr = s ? S_OK : E_POINTER;
  return copy_vector(s ? s->last_id : NULL,0);
}
