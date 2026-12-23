// Selection, Grid, Table and Scroll are container patterns, distinct from
// SelectionItem, GridItem and ScrollItem on their descendants.
void *moonuia_selection(void *r) {
  IUIAutomationElementArray *a = NULL;
  g_last_hr = IUIAutomationSelectionPattern_GetCurrentSelection((IUIAutomationSelectionPattern *)PTR(r),&a);
  return wrap(a,K_ARRAY);
}

void *moonuia_headers(void *r, int columns) {
  IUIAutomationElementArray *a = NULL;
  IUIAutomationTablePattern *p = (IUIAutomationTablePattern *)PTR(r);
  g_last_hr = columns ? IUIAutomationTablePattern_GetCurrentColumnHeaders(p,&a)
                      : IUIAutomationTablePattern_GetCurrentRowHeaders(p,&a);
  return wrap(a,K_ARRAY);
}

void *moonuia_cell(void *r, int row, int column) {
  IUIAutomationElement *e = NULL;
  g_last_hr = IUIAutomationGridPattern_GetItem((IUIAutomationGridPattern *)PTR(r),row,column,&e);
  return wrap(e,K_ELEM);
}

int32_t *moonuia_grid_size(void *r) {
  int32_t *size = moonbit_make_int32_array(2,0);
  IUIAutomationGridPattern *p = (IUIAutomationGridPattern *)PTR(r);
  g_last_hr = IUIAutomationGridPattern_get_CurrentRowCount(p,size);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationGridPattern_get_CurrentColumnCount(p,size+1);
  return size;
}

int32_t *moonuia_cell_position(void *r) {
  int32_t *pos = moonbit_make_int32_array(4,0);
  IUIAutomationGridItemPattern *p = (IUIAutomationGridItemPattern *)PTR(r);
  g_last_hr = IUIAutomationGridItemPattern_get_CurrentRow(p,pos);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationGridItemPattern_get_CurrentColumn(p,pos+1);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationGridItemPattern_get_CurrentRowSpan(p,pos+2);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationGridItemPattern_get_CurrentColumnSpan(p,pos+3);
  return pos;
}

void moonuia_scroll(void *r, int x, int y) {
  g_last_hr = IUIAutomationScrollPattern_Scroll((IUIAutomationScrollPattern *)PTR(r),x,y);
}

void moonuia_scroll_to(void *r, double x, double y) {
  g_last_hr = IUIAutomationScrollPattern_SetScrollPercent((IUIAutomationScrollPattern *)PTR(r),x,y);
}

double *moonuia_scroll_state(void *r) {
  double *state = moonbit_make_double_array(4,0.0);
  IUIAutomationScrollPattern *p = (IUIAutomationScrollPattern *)PTR(r);
  g_last_hr = IUIAutomationScrollPattern_get_CurrentHorizontalScrollPercent(p,state);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationScrollPattern_get_CurrentVerticalScrollPercent(p,state+1);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationScrollPattern_get_CurrentHorizontalViewSize(p,state+2);
  if (SUCCEEDED(g_last_hr)) g_last_hr = IUIAutomationScrollPattern_get_CurrentVerticalViewSize(p,state+3);
  return state;
}

void moonuia_transform(void *r, int resize, double a, double b) {
  IUIAutomationTransformPattern *p = (IUIAutomationTransformPattern *)PTR(r);
  g_last_hr = resize ? IUIAutomationTransformPattern_Resize(p,a,b)
                     : IUIAutomationTransformPattern_Move(p,a,b);
}
