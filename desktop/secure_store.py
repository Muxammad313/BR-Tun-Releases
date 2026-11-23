"""Opaque references on disk; purchase recovery keys stay in the OS keyring."""
import hashlib
import re
import shutil
import subprocess
import sys

PREFIX = b'brtun-keyring-v1:'


def keyring(raw, decrypt=False):
    if sys.platform != 'linux' or not shutil.which('secret-tool'):
        raise ValueError('secure_storage_failed')
    if decrypt:
        if not raw.startswith(PREFIX):
            raise ValueError('secure_storage_failed')
        reference = raw[len(PREFIX):].decode('ascii')
    else:
        reference = hashlib.sha256(raw).hexdigest()
    if not re.fullmatch(r'[a-f0-9]{64}', reference):
        raise ValueError('secure_storage_failed')
    args = ['secret-tool', 'lookup', 'application', 'net.brovpn.brtun', 'key', reference] if decrypt else [
        'secret-tool', 'store', '--label=BR Tun recovery key', 'application', 'net.brovpn.brtun', 'key', reference]
    try:
        result = subprocess.run(args, input=None if decrypt else raw.decode('ascii'),
                                capture_output=True, text=True, timeout=15)
        if result.returncode or (decrypt and not result.stdout.strip()):
            raise ValueError('secure_storage_failed')
        return result.stdout.strip().encode('ascii') if decrypt else PREFIX + reference.encode('ascii')
    except (OSError, subprocess.SubprocessError, UnicodeError):
        raise ValueError('secure_storage_failed') from None
