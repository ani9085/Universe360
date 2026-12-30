"""검사 창을 사용자의 바탕 화면이 아닌 따로 만든 바탕 화면에서 띄운다(윈도우).

같은 컴퓨터로 다른 일을 하는 동안 검사 창이 앞을 가리거나 글쇠를 빼앗지 않는다.
쓰는 법: GODOT="$(pwd)/tools/aside.sh" tools/smoke_split.sh 이름
이 실행기가 끝나거나 꺼지면 띄운 게임도 함께 꺼진다.
"""
import ctypes
import subprocess
import sys
from ctypes import wintypes as w

NAME = "dear_universe_check"
k = ctypes.WinDLL("kernel32", use_last_error=True)
u = ctypes.WinDLL("user32", use_last_error=True)


class Startup(ctypes.Structure):
    _fields_ = [("cb", w.DWORD), ("r1", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR), ("x", w.DWORD), ("y", w.DWORD), ("xs", w.DWORD), ("ys", w.DWORD),
                ("xc", w.DWORD), ("yc", w.DWORD), ("fill", w.DWORD), ("flags", w.DWORD), ("show", w.WORD), ("r2", w.WORD), ("r3", ctypes.c_void_p),
                ("stdin", w.HANDLE), ("stdout", w.HANDLE), ("stderr", w.HANDLE)]


class Made(ctypes.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


class Limits(ctypes.Structure):
    _fields_ = [("t1", ctypes.c_int64), ("t2", ctypes.c_int64), ("flags", w.DWORD), ("a", ctypes.c_size_t), ("b", ctypes.c_size_t), ("c", w.DWORD),
                ("d", ctypes.c_size_t), ("e", w.DWORD), ("f", w.DWORD), ("io", ctypes.c_uint64 * 6), ("m", ctypes.c_size_t * 4)]


def main(command):
    u.CreateDesktopW.restype = w.HANDLE
    u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
    k.GetStdHandle.restype = w.HANDLE
    k.CreateJobObjectW.restype = w.HANDLE
    k.SetInformationJobObject.argtypes = [w.HANDLE, ctypes.c_int, ctypes.c_void_p, w.DWORD]
    k.AssignProcessToJobObject.argtypes = [w.HANDLE, w.HANDLE]
    k.ResumeThread.argtypes = [w.HANDLE]
    k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    k.SetHandleInformation.argtypes = [w.HANDLE, w.DWORD, w.DWORD]
    if not u.CreateDesktopW(NAME, None, None, 0, 0x10000000, None):
        raise ctypes.WinError(ctypes.get_last_error())
    start = Startup(cb=ctypes.sizeof(Startup), desktop="WinSta0\\" + NAME, flags=0x100)
    for slot, number in (("stdin", -10), ("stdout", -11), ("stderr", -12)):
        handle = k.GetStdHandle(w.DWORD(number & 0xFFFFFFFF))
        k.SetHandleInformation(handle, 1, 1)
        setattr(start, slot, handle)
    job = k.CreateJobObjectW(None, None)
    limits = Limits(flags=0x2000)          # 이 실행기가 사라지면 게임도 끈다
    k.SetInformationJobObject(job, 9, ctypes.byref(limits), ctypes.sizeof(limits))
    made = Made()
    line = ctypes.create_unicode_buffer(subprocess.list2cmdline(command))
    if not k.CreateProcessW(None, line, None, None, True, 0x4, None, None, ctypes.byref(start), ctypes.byref(made)):
        raise ctypes.WinError(ctypes.get_last_error())
    k.AssignProcessToJobObject(job, made.process)
    k.ResumeThread(made.thread)
    while k.WaitForSingleObject(made.process, 200) == 258:
        pass
    code = w.DWORD()
    k.GetExitCodeProcess(made.process, ctypes.byref(code))
    return code.value


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
