#include <windows.h>
#include <stdio.h>

static POINT saved;
static int valid;
void save_cursor(void) { valid = GetCursorPos(&saved); }
void restore_cursor(int pid) {
  POINT now;
  DWORD owner = 0;
  if (!valid || !GetCursorPos(&now)) return;
  GetWindowThreadProcessId(WindowFromPoint(now), &owner);
  if (owner == (DWORD)pid) SetCursorPos(saved.x,saved.y);
}

// Run outside the COM apartment so a hung provider cannot block the watchdog.
static DWORD WINAPI watchdog(void *unused) {
  Sleep(90000);
  fputs("Desktop verification timed out after 90 seconds\n", stderr);
  TerminateProcess(GetCurrentProcess(), 124);
  return 0;
}

int verify_start(void) {
  setvbuf(stdout, NULL, _IONBF, 0);
  HANDLE thread = CreateThread(NULL, 0, watchdog, NULL, 0, NULL);
  if (!thread) return 0;
  CloseHandle(thread);
  return 1;
}
