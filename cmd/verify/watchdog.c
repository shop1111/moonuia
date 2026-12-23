#include <windows.h>
#include <stdio.h>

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
