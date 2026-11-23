"""Recover this runtime's proxy and child only after its exact parent exits."""
import json
import os
import signal
import subprocess
import sys
import time


def birth(pid):
    try:
        if sys.platform.startswith('linux'):
            from pathlib import Path
            return Path(f'/proc/{int(pid)}/stat').read_text().rsplit(')', 1)[1].split()[19]
        return subprocess.check_output(['ps', '-p', str(int(pid)), '-o', 'lstart='],
                                       text=True, timeout=3).strip() or None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def watch(parent, started):
    while birth(parent) == started:
        time.sleep(1)
    from local_runtime import STATE, Runtime
    path = STATE / 'core-owner.json'
    if path.exists():
        saved = json.loads(path.read_text())
        pid = saved.get('pid', 0)
        try:
            if (saved.get('owner') == parent and saved.get('owner_birth') == started
                    and pid > 1 and birth(pid) == saved.get('birth') and os.getpgid(pid) == pid):
                os.killpg(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
    Runtime(recover_owner=parent)


if __name__ == '__main__':
    watch(int(sys.argv[1]), sys.argv[2])
