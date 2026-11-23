import json
from pathlib import Path
import subprocess
import tempfile
import types
import unittest
from unittest.mock import patch

import posix_proxy
import secure_store


class Gsettings:
    def __init__(self):
        self.values = {(schema, key): "'none'" if key == 'mode' else '8080' if key == 'port'
                       else "['localhost']" if key == 'ignore-hosts' else "'old-proxy'"
                       for schema, key, _ in posix_proxy.GnomeProxy.required}
        self.values[('org.gnome.system.proxy.http', 'use-authentication')] = 'false'
        self.writes = []
        self.fail = False

    def __call__(self, args):
        _, action, schema, key, *value = args
        if action == 'get':
            return self.values[schema, key]
        if action == 'writable':
            return 'true'
        if action == 'set':
            if self.fail and key == 'port' and value[0] == '17890':
                self.fail = False
                raise ValueError('session ended')
            self.values[schema, key] = value[0]
            self.writes.append((key, value[0]))


class PosixProxyTests(unittest.TestCase):
    def test_transaction_restores_exact_old_values(self):
        fake = Gsettings()
        before = dict(fake.values)
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)/'proxy.json'
            proxy = posix_proxy.GnomeProxy(fake)
            posix_proxy.install(path, proxy)
            self.assertEqual(fake.writes[-1], ('mode', "'manual'"))
            self.assertTrue(proxy.owned(json.loads(path.read_text())['values']))
            posix_proxy.recover(path, adapter=proxy)
            self.assertEqual(fake.values, before)
            self.assertFalse(path.exists())

    def test_does_not_restore_proxy_changed_by_user_or_another_app(self):
        fake = Gsettings()
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)/'proxy.json'
            proxy = posix_proxy.GnomeProxy(fake)
            posix_proxy.install(path, proxy)
            fake.values['org.gnome.system.proxy.http', 'host'] = "'different-vpn'"
            expected = dict(fake.values)
            posix_proxy.recover(path, adapter=proxy)
            self.assertEqual(fake.values, expected)

    def test_partial_install_rolls_back(self):
        fake = Gsettings()
        before = dict(fake.values)
        fake.fail = True
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)/'proxy.json'
            with self.assertRaises(ValueError):
                posix_proxy.install(path, posix_proxy.GnomeProxy(fake))
            self.assertEqual(fake.values, before)
            self.assertFalse(path.exists())

    def test_other_process_guard_cannot_restore_new_owner(self):
        fake = Gsettings()
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp)/'proxy.json'
            proxy = posix_proxy.GnomeProxy(fake)
            posix_proxy.install(path, proxy)
            posix_proxy.recover(path, owner=-999, adapter=proxy)
            self.assertTrue(path.exists())
            self.assertEqual(fake.values['org.gnome.system.proxy', 'mode'], "'manual'")

    def test_authenticated_existing_proxy_is_untouched(self):
        fake = Gsettings()
        fake.values['org.gnome.system.proxy.http', 'use-authentication'] = 'true'
        with tempfile.TemporaryDirectory() as temp:
            with self.assertRaises(ValueError):
                posix_proxy.install(Path(temp)/'proxy.json', posix_proxy.GnomeProxy(fake))
            self.assertFalse(fake.writes)

    def test_keyring_secret_goes_to_stdin_not_command_arguments(self):
        value = b'recovery-secret-for-the-test'
        response = types.SimpleNamespace(returncode=0, stdout='')
        with patch.object(secure_store.sys, 'platform', 'linux'), patch.object(secure_store.shutil, 'which', return_value='/bin/secret-tool'), patch.object(secure_store.subprocess, 'run', return_value=response) as run:
            reference = secure_store.keyring(value)
            self.assertNotIn(value, reference)
            args, kwargs = run.call_args
            self.assertNotIn(value.decode(), repr(args))
            self.assertEqual(kwargs['input'], value.decode())
            response.stdout = value.decode()+'\n'
            self.assertEqual(secure_store.keyring(reference, decrypt=True), value)

    def test_keyring_missing_fails_without_plaintext_fallback(self):
        with patch.object(secure_store.sys, 'platform', 'linux'), patch.object(secure_store.shutil, 'which', return_value=None):
            with self.assertRaisesRegex(ValueError, 'secure_storage_failed'):
                secure_store.keyring(b'private')


if __name__ == '__main__':
    unittest.main()
