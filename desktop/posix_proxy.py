"""User-session proxy integration. Does not create a TUN or require root."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


def command(args):
    result = subprocess.run(args, capture_output=True, text=True, timeout=8)
    if result.returncode:
        raise ValueError('Не удалось изменить прокси рабочего стола. Проверь разрешения и активный сеанс.')
    return result.stdout.strip()


def private_json(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=path.name, suffix='.tmp')
    try:
        with os.fdopen(fd, 'w', encoding='utf-8') as output:
            json.dump(data, output)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


class GnomeProxy:
    name = 'linux-gnome'
    required = (
        ('org.gnome.system.proxy', 'mode', "'manual'"),
        ('org.gnome.system.proxy.http', 'host', "'127.0.0.1'"),
        ('org.gnome.system.proxy.http', 'port', '17890'),
        ('org.gnome.system.proxy.https', 'host', "'127.0.0.1'"),
        ('org.gnome.system.proxy.https', 'port', '17890'),
        ('org.gnome.system.proxy', 'ignore-hosts', "['localhost', '127.0.0.0/8', '::1']"),
    )

    def __init__(self, runner=command):
        self.run = runner

    def capture(self):
        if self.run(['gsettings', 'get', 'org.gnome.system.proxy.http', 'use-authentication']) == 'true':
            raise ValueError('Текущий прокси использует авторизацию. BR Tun не будет заменять его настройки.')
        values = []
        for schema, key, installed in self.required:
            if self.run(['gsettings', 'writable', schema, key]) != 'true':
                raise ValueError('Прокси GNOME недоступен для изменения в этом сеансе.')
            values.append([schema, key, self.run(['gsettings', 'get', schema, key]), installed])
        return values

    def apply(self, values, restore=False):
        allowed = {(schema, key) for schema, key, _ in self.required}
        if len(values) != len(allowed) or {(v[0], v[1]) for v in values} != allowed:
            raise ValueError('Повреждена копия настроек прокси.')
        # Enable manual mode last, restore the old mode last as well.
        for schema, key, previous, installed in sorted(values, key=lambda v: v[1] == 'mode'):
            self.run(['gsettings', 'set', schema, key, previous if restore else installed])

    def owned(self, values):
        return all(self.run(['gsettings', 'get', schema, key]) == installed
                   for schema, key, _, installed in values)


class MacProxy:
    name = 'macos-networksetup'

    def __init__(self, runner=command):
        self.run = runner

    def _fields(self, kind, service):
        output = self.run(['/usr/sbin/networksetup', '-get' + kind, service])
        fields = dict(line.split(': ', 1) for line in output.splitlines() if ': ' in line)
        return {'enabled': fields.get('Enabled') == 'Yes',
                'host': fields.get('Server', ''), 'port': fields.get('Port', '0'),
                'authenticated': fields.get('Authenticated Proxy Enabled') == '1'}

    def capture(self):
        route = self.run(['/sbin/route', '-n', 'get', 'default'])
        match = re.search(r'^\s*interface:\s*(\S+)\s*$', route, re.M)
        if not match:
            raise ValueError('Не найден активный сетевой интерфейс macOS.')
        interface = match[1]
        listing = self.run(['/usr/sbin/networksetup', '-listnetworkserviceorder'])
        pairs = re.findall(r'^\(\d+\) (.+)\n\(Hardware Port:.*?Device: ([^)]+)\)', listing, re.M)
        service = next((name for name, device in pairs if device == interface), None)
        if not service:
            raise ValueError('Не найдена активная сетевая служба macOS.')
        auto = self.run(['/usr/sbin/networksetup', '-getautoproxyurl', service])
        discovery = self.run(['/usr/sbin/networksetup', '-getproxyautodiscovery', service])
        if 'Enabled: Yes' in auto or discovery.lower().endswith('on'):
            raise ValueError('Активна автоматическая настройка прокси. BR Tun не будет заменять её.')
        data = {'service': service, 'webproxy': self._fields('webproxy', service),
                'securewebproxy': self._fields('securewebproxy', service)}
        if any(data[key]['authenticated'] for key in ('webproxy', 'securewebproxy')):
            raise ValueError('Текущий прокси использует авторизацию. Его настройки сохранены без изменений.')
        return data

    def apply(self, values, restore=False):
        service = values['service']
        for kind in ('webproxy', 'securewebproxy'):
            value = values[kind]
            host, port = (value['host'], value['port']) if restore else ('127.0.0.1', '17890')
            if host and port.isdigit() and 0 < int(port) < 65536:
                self.run(['/usr/sbin/networksetup', '-set' + kind, service, host, port])
            enabled = value['enabled'] if restore else True
            self.run(['/usr/sbin/networksetup', '-set' + kind + 'state', service, 'on' if enabled else 'off'])

    def owned(self, values):
        return all(self._fields(kind, values['service']) == {
            'enabled': True, 'host': '127.0.0.1', 'port': '17890', 'authenticated': False
        } for kind in ('webproxy', 'securewebproxy'))


def backend():
    if sys.platform.startswith('linux') and shutil.which('gsettings'):
        return GnomeProxy()
    if sys.platform == 'darwin':
        return MacProxy()
    raise ValueError('Автоматический прокси доступен в GNOME и macOS. Эта среда рабочего стола не поддерживается.')


def recover(path, owner=None, adapter=None):
    path = Path(path)
    if not path.exists():
        return
    saved = json.loads(path.read_text(encoding='utf-8'))
    if owner is not None and saved.get('owner') != owner:
        return
    adapter = adapter or backend()
    if saved.get('backend') != adapter.name:
        raise ValueError('Копия настроек относится к другой системе.')
    if adapter.owned(saved['values']):
        adapter.apply(saved['values'], restore=True)
    # A changed proxy belongs to its user; never overwrite it on recovery.
    path.unlink(missing_ok=True)


def install(path, adapter=None):
    adapter = adapter or backend()
    values = adapter.capture()
    private_json(path, {'owner': os.getpid(), 'backend': adapter.name, 'values': values})
    try:
        adapter.apply(values)
        if not adapter.owned(values):
            raise ValueError('Рабочий стол не применил прокси. Соединение не включено.')
    except Exception:
        # A partially applied transaction still owns its captured settings here.
        try:
            adapter.apply(values, restore=True)
            Path(path).unlink(missing_ok=True)
        except Exception:
            pass  # Keep the snapshot for the recovery guard.
        raise
