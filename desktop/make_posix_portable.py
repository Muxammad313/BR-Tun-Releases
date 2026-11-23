"""Assemble a verified Linux/GNOME client, with no bot files or credentials."""
import argparse
import copy
import hashlib
import io
import json
from pathlib import Path
import posixpath
import tarfile
import urllib.request
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
FILES = ('local_runtime.py', 'launch.py', 'stop.py', 'shop_bridge.py',
         'network_checks.py', 'speed_probe.py', 'singbox_config.py',
         'device_identity.py', 'posix_proxy.py', 'posix_guard.py', 'secure_store.py')


def build(cache, out):
    sources = json.loads((cache/'sources.json').read_text())
    for item in sources:
        if hashlib.sha256((cache/item['name']).read_bytes()).hexdigest() != item['sha256']:
            raise ValueError('Official release digest mismatch: '+item['name'])
    records = {item['repo']: item for item in sources}
    version = json.loads((ROOT/'build/web/version.json').read_text())['version'].split('+')[0]
    name = 'BR-Tun-'+version+'-Linux-x64-preview'
    out.mkdir(parents=True, exist_ok=True)
    target = out/(name+'.tar.gz')
    manifest = {}

    with tarfile.open(target, 'w:gz', compresslevel=6) as output:
        def add(relative, content, executable=False):
            if Path(relative).is_absolute() or '..' in Path(relative).parts:
                raise ValueError('Unsafe archive path')
            info = tarfile.TarInfo(name+'/'+relative)
            info.size = len(content)
            info.mode = 0o755 if executable else 0o644
            info.mtime = 1794787200
            output.addfile(info, io.BytesIO(content))
            manifest[relative] = hashlib.sha256(content).hexdigest()

        for path in sorted((ROOT/'build/web').rglob('*')):
            if path.is_file():
                add(path.relative_to(ROOT).as_posix(), path.read_bytes())
        for filename in FILES:
            add('desktop/'+filename, (ROOT/'desktop'/filename).read_bytes())
        add('branding/app-icon.png', (ROOT/'assets/branding/app-icon-master.png').read_bytes())
        add('Start-BRTun.sh', b'#!/bin/sh\nset -eu\nROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)\nexport BRTUN_PYTHON="$ROOT/runtime/bin/brtun-python"\nexec "$BRTUN_PYTHON" "$ROOT/desktop/launch.py"\n', True)
        add('Stop-BRTun.sh', b'#!/bin/sh\nset -eu\nROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)\nexec "$ROOT/runtime/bin/brtun-python" "$ROOT/desktop/stop.py"\n', True)
        add('runtime/bin/brtun-python', b'#!/bin/sh\nset -eu\nRUNTIME=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)\nexec "$RUNTIME/lib/ld-musl-x86_64.so.1" --library-path "$RUNTIME/lib" "$RUNTIME/bin/python3.13" "$@"\n', True)
        readme = '''BR Tun {version} — Linux x64, предварительная версия

Требования: рабочий стол GNOME, активный графический сеанс и браузер.
Python, Xray и sing-box входят в архив. Не запускайте приложение через sudo.

1. Полностью распакуйте архив в свою папку.
2. Откройте Start-BRTun.sh. Если менеджер файлов спрашивает, выберите запуск.
   Через терминал: sh Start-BRTun.sh
3. В открывшемся интерфейсе добавьте свою подписку и выберите сервер.
4. При первом подключении подтвердите изменение системного прокси.
5. Отключайтесь кнопкой приложения. Для полного завершения: sh Stop-BRTun.sh

Это системный HTTP-прокси, не TUN. Программы, игнорирующие настройки GNOME,
и произвольный UDP могут идти напрямую. KDE/Xfce не заявлены поддержанными.
При отключении восстанавливаются прежние настройки, если их не поменяли
другая программа или пользователь. Данные находятся в ~/.local/state/brtun.

Покупку и поддержку можно открыть в https://t.me/brovpnx_bot.
Покупки в приложении требуют настроенного сервиса и системного keyring
(secret-tool/libsecret); секрет восстановления не сохраняется открытым текстом.

Это предварительная сборка. Проверка на реальных GNOME-дистрибутивах
продолжается. Windows, iOS и macOS не запускают этот архив.

Компоненты и лицензии: BUILD_SOURCES.json, runtime/LICENSE*, desktop/core/LICENSE*.
Xray: https://github.com/XTLS/Xray-core
sing-box: https://github.com/SagerNet/sing-box
Python: https://github.com/astral-sh/python-build-standalone
'''.format(version=version)
        add('README.txt', readme.encode())
        add('BUILD_SOURCES.json', json.dumps(sources, indent=2).encode())
        with ZipFile(cache/records['XTLS/Xray-core']['name']) as xray:
            for filename in ('xray', 'geoip.dat', 'geosite.dat', 'LICENSE'):
                add('desktop/core/'+('LICENSE-Xray.txt' if filename == 'LICENSE' else filename),
                    xray.read(filename), filename == 'xray')
        with tarfile.open(cache/records['SagerNet/sing-box']['name']) as sing:
            executable = next(item for item in sing if item.isfile() and item.name.endswith('/sing-box'))
            add('desktop/core/sing-box', sing.extractfile(executable).read(), True)
        with tarfile.open(cache/records['library/alpine']['name']) as alpine:
            loader = next(item for item in alpine if item.isfile() and item.name in ('lib/ld-musl-x86_64.so.1', 'usr/lib/ld-musl-x86_64.so.1'))
            add('runtime/lib/ld-musl-x86_64.so.1', alpine.extractfile(loader).read(), True)
        add('runtime/lib/LICENSE-musl.txt', (cache/'LICENSE-musl.txt').read_bytes())
        libc_link = tarfile.TarInfo(name+'/runtime/lib/libc.musl-x86_64.so.1')
        libc_link.type = tarfile.SYMTYPE
        libc_link.linkname = 'ld-musl-x86_64.so.1'
        libc_link.mode = 0o755
        output.addfile(libc_link)
        tag = records['SagerNet/sing-box']['tag']
        with urllib.request.urlopen('https://raw.githubusercontent.com/SagerNet/sing-box/'+tag+'/LICENSE', timeout=20) as response:
            add('desktop/core/LICENSE-sing-box.txt', response.read(200000))
        add('desktop/core/VERSION.txt', records['XTLS/Xray-core']['tag'].encode())
        add('desktop/core/SINGBOX_VERSION.txt', tag.encode())
        with tarfile.open(cache/records['astral-sh/python-build-standalone']['name']) as python:
            for original in python:
                parts = Path(original.name).parts
                if not parts or parts[0] != 'python' or '..' in parts:
                    raise ValueError('Unsafe Python archive member')
                relative = Path('runtime', *parts[1:]).as_posix()
                if original.isfile():
                    add(relative, python.extractfile(original).read(), bool(original.mode & 0o111))
                elif original.isdir():
                    continue
                elif original.issym() or original.islnk():
                    resolved = posixpath.normpath(posixpath.join(posixpath.dirname(original.name), original.linkname)) if original.issym() else posixpath.normpath(original.linkname)
                    if original.linkname.startswith('/') or not resolved.startswith('python/'):
                        raise ValueError('Unsafe Python link')
                    member = copy.copy(original)
                    member.name = name+'/'+relative
                    member.uid = member.gid = 0
                    member.uname = member.gname = ''
                    if original.islnk():
                        member.linkname = name+'/runtime/'+str(Path(original.linkname).relative_to('python')).replace('\\', '/')
                    output.addfile(member)
                else:
                    raise ValueError('Unexpected Python archive member')
        add('FILES_SHA256.json', json.dumps(manifest, indent=2).encode())
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    target.with_suffix(target.suffix+'.sha256').write_text(digest+'  '+target.name+'\n')
    print(json.dumps({'archive': str(target), 'bytes': target.stat().st_size, 'sha256': digest}))
    return target


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--cache', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    build(args.cache, args.out)
