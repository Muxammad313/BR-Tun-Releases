"""Restore owned system-proxy settings if the BR Tun runtime exits unexpectedly."""
import ctypes
import sys
from local_runtime import Runtime
if __name__ == '__main__':
    parent = int(sys.argv[1])
    ctypes.windll.kernel32.OpenProcess.restype = ctypes.c_void_p
    ctypes.windll.kernel32.WaitForSingleObject.argtypes = [ctypes.c_void_p,ctypes.c_ulong]
    ctypes.windll.kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
    handle = ctypes.windll.kernel32.OpenProcess(0x00100000, False, parent)
    if not handle: sys.exit(2)
    if handle:
        ctypes.windll.kernel32.WaitForSingleObject(handle, 0xFFFFFFFF)
        ctypes.windll.kernel32.CloseHandle(handle)
    # Does not start a core or HTTP server; only restores an existing snapshot.
    Runtime(recover_owner=parent)
