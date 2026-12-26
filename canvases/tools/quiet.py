"""Runs a program, and all that it starts, on a second Windows desktop that is never shown, so that its windows come up in nobody's way.

    python quiet.py PROGRAM ARGUMENTS...
"""
import ctypes
import ctypes.wintypes as w
import msvcrt
import subprocess
import sys


class Startup(ctypes.Structure):
    _fields_ = [("cb", w.DWORD), ("a", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR), ("x", w.DWORD), ("y", w.DWORD), ("cx", w.DWORD), ("cy", w.DWORD), ("chars_x", w.DWORD),
                ("chars_y", w.DWORD), ("fill", w.DWORD), ("flags", w.DWORD), ("show", w.WORD), ("cb2", w.WORD), ("b", ctypes.c_void_p), ("stdin", w.HANDLE), ("stdout", w.HANDLE), ("stderr", w.HANDLE)]


class Started(ctypes.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


def run(args):
    user, kernel = ctypes.WinDLL("user32", use_last_error=True), ctypes.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.restype = w.HANDLE
    user.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
    kernel.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    kernel.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    if not user.CreateDesktopW("quiet", None, None, 0, 0x10000000, None):
        raise ctypes.WinError(ctypes.get_last_error())
    s, p, code = Startup(), Started(), w.DWORD()
    s.cb, s.desktop, s.flags = ctypes.sizeof(s), "quiet", 0x100
    handles = [msvcrt.get_osfhandle(f.fileno()) for f in (sys.stdin, sys.stdout, sys.stderr)]
    for h in handles:
        kernel.SetHandleInformation(w.HANDLE(h), 1, 1)
    s.stdin, s.stdout, s.stderr = handles
    if not kernel.CreateProcessW(None, ctypes.create_unicode_buffer(subprocess.list2cmdline(args)), None, None, True, 0x08000000, None, None, ctypes.byref(s), ctypes.byref(p)):
        raise ctypes.WinError(ctypes.get_last_error())
    print("on the quiet desktop: process", p.pid, flush=True)
    kernel.WaitForSingleObject(p.process, 0xFFFFFFFF)
    kernel.GetExitCodeProcess(p.process, ctypes.byref(code))
    return code.value


if __name__ == "__main__":
    sys.exit(run(sys.argv[1:]))
