// Included once by uia_stub.c. Every returned range owns a COM reference.
#define RANGE(r) ((IUIAutomationTextRange *)PTR(r))
#define TEXT_PATTERN(r) ((IUIAutomationTextPattern *)PTR(r))

void *moonuia_document_range(void *p) {
  IUIAutomationTextRange *out = NULL;
  g_last_hr = PTR(p) ? IUIAutomationTextPattern_get_DocumentRange(TEXT_PATTERN(p), &out) : E_POINTER;
  return wrap(out, K_RANGE);
}

void *moonuia_range_point(void *p, int x, int y) {
  IUIAutomationTextRange *out = NULL;
  POINT pt = {x, y};
  g_last_hr = PTR(p) ? IUIAutomationTextPattern_RangeFromPoint(TEXT_PATTERN(p), pt, &out) : E_POINTER;
  return wrap(out, K_RANGE);
}

void *moonuia_range_child(void *p, void *e) {
  IUIAutomationTextRange *out = NULL;
  g_last_hr = PTR(p) && PTR(e) ? IUIAutomationTextPattern_RangeFromChild(TEXT_PATTERN(p), ELEM(e), &out) : E_POINTER;
  return wrap(out, K_RANGE);
}

void *moonuia_caret(void *p, int32_t *active) {
  IUIAutomationTextRange *out = NULL;
  BOOL flag = FALSE;
  g_last_hr = PTR(p) ? IUIAutomationTextPattern2_GetCaretRange((IUIAutomationTextPattern2 *)PTR(p), &flag, &out) : E_POINTER;
  active[0] = flag;
  return wrap(out, K_RANGE);
}

void *moonuia_ranges(void *p, int visible) {
  if (!PTR(p)) return invalid(K_RANGES);
  IUIAutomationTextRangeArray *out = NULL;
  g_last_hr = visible ? IUIAutomationTextPattern_GetVisibleRanges(TEXT_PATTERN(p), &out)
                      : IUIAutomationTextPattern_GetSelection(TEXT_PATTERN(p), &out);
  return wrap(out, K_RANGES);
}

int moonuia_ranges_len(void *a) {
  int n = 0;
  g_last_hr = PTR(a) ? IUIAutomationTextRangeArray_get_Length((IUIAutomationTextRangeArray *)PTR(a), &n) : S_OK;
  return n;
}

void *moonuia_range_at(void *a, int index) {
  IUIAutomationTextRange *out = NULL;
  g_last_hr = PTR(a) ? IUIAutomationTextRangeArray_GetElement((IUIAutomationTextRangeArray *)PTR(a), index, &out) : E_POINTER;
  return wrap(out, K_RANGE);
}

moonbit_string_t moonuia_range_text(void *r, int limit) {
  BSTR text = NULL;
  g_last_hr = PTR(r) ? IUIAutomationTextRange_GetText(RANGE(r), limit, &text) : E_POINTER;
  moonbit_string_t result = bstr_to_mbt(text);
  SysFreeString(text);
  return result;
}

void *moonuia_range_clone(void *r) {
  IUIAutomationTextRange *out = NULL;
  g_last_hr = PTR(r) ? IUIAutomationTextRange_Clone(RANGE(r), &out) : E_POINTER;
  return wrap(out, K_RANGE);
}

void *moonuia_range_find(void *r, moonbit_string_t needle, int backward, int fold) {
  if (!PTR(r)) return invalid(K_RANGE);
  IUIAutomationTextRange *out = NULL;
  BSTR text = mbt_to_bstr(needle);
  g_last_hr = text ? IUIAutomationTextRange_FindText(RANGE(r), text, backward, fold, &out) : E_OUTOFMEMORY;
  SysFreeString(text);
  return wrap(out, K_RANGE);
}

int moonuia_range_attr(void *r, int attr) {
  VariantClear(&g_var);
  g_last_hr = PTR(r) ? IUIAutomationTextRange_GetAttributeValue(RANGE(r), attr, &g_var) : E_POINTER;
  return g_var.vt;
}

void *moonuia_find_attribute(void *r, int attr, int vt, int number, double real,
                             moonbit_string_t text, int backward) {
  if (!PTR(r)) return invalid(K_RANGE);
  IUIAutomationTextRange *out = NULL;
  VARIANT v;
  VariantInit(&v);
  v.vt = (VARTYPE)vt;
  switch (vt) {
    case VT_I4: v.lVal = number; break;
    case VT_BOOL: v.boolVal = number ? VARIANT_TRUE : VARIANT_FALSE; break;
    case VT_R8: v.dblVal = real; break;
    case VT_BSTR:
      v.bstrVal = mbt_to_bstr(text);
      if (!v.bstrVal) { g_last_hr = E_OUTOFMEMORY; return wrap(NULL,K_RANGE); }
      break;
    default: g_last_hr = E_INVALIDARG; return wrap(NULL,K_RANGE);
  }
  g_last_hr = IUIAutomationTextRange_FindAttribute(RANGE(r),attr,v,backward,&out);
  VariantClear(&v);
  return wrap(out,K_RANGE);
}

int moonuia_range_compare(void *r, void *other, int endpoint, int target) {
  int result = 0;
  if (!PTR(r) || !PTR(other)) g_last_hr = E_POINTER;
  else if (endpoint < 0) g_last_hr = IUIAutomationTextRange_Compare(RANGE(r), RANGE(other), &result);
  else g_last_hr = IUIAutomationTextRange_CompareEndpoints(RANGE(r), endpoint, RANGE(other), target, &result);
  return result;
}

int moonuia_range_move(void *r, int endpoint, int unit, int count) {
  int moved = 0;
  if (!PTR(r)) g_last_hr = E_POINTER;
  else if (endpoint < 0) g_last_hr = IUIAutomationTextRange_Move(RANGE(r), unit, count, &moved);
  else g_last_hr = IUIAutomationTextRange_MoveEndpointByUnit(RANGE(r), endpoint, unit, count, &moved);
  return moved;
}

void moonuia_range_align(void *r, int endpoint, void *other, int target) {
  g_last_hr = PTR(r) && PTR(other) ? IUIAutomationTextRange_MoveEndpointByRange(RANGE(r), endpoint, RANGE(other), target) : E_POINTER;
}

void moonuia_range_expand(void *r, int unit) {
  g_last_hr = PTR(r) ? IUIAutomationTextRange_ExpandToEnclosingUnit(RANGE(r), unit) : E_POINTER;
}

void moonuia_range_selection(void *r, int mode) {
  if (!PTR(r)) { g_last_hr = E_POINTER; return; }
  switch (mode) {
    case 0: g_last_hr = IUIAutomationTextRange_Select(RANGE(r)); break;
    case 1: g_last_hr = IUIAutomationTextRange_AddToSelection(RANGE(r)); break;
    case 2: g_last_hr = IUIAutomationTextRange_RemoveFromSelection(RANGE(r)); break;
    default: g_last_hr = E_INVALIDARG;
  }
}

void moonuia_range_scroll(void *r, int top) {
  g_last_hr = PTR(r) ? IUIAutomationTextRange_ScrollIntoView(RANGE(r), top) : E_POINTER;
}

double *moonuia_range_bounds(void *r) {
  SAFEARRAY *sa = NULL;
  g_last_hr = PTR(r) ? IUIAutomationTextRange_GetBoundingRectangles(RANGE(r), &sa) : E_POINTER;
  double *data = copy_vector(sa, 1);
  if (sa) SafeArrayDestroy(sa);
  return data;
}

void *moonuia_range_container(void *r) {
  IUIAutomationElement *out = NULL;
  g_last_hr = PTR(r) ? IUIAutomationTextRange_GetEnclosingElement(RANGE(r), &out) : E_POINTER;
  return wrap(out, K_ELEM);
}

void *moonuia_range_children(void *r) {
  IUIAutomationElementArray *out = NULL;
  g_last_hr = PTR(r) ? IUIAutomationTextRange_GetChildren(RANGE(r), &out) : E_POINTER;
  return wrap(out, K_ARRAY);
}
