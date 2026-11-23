"""Package only the public client, never the bot environment or user profiles."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import os
import subprocess
import time
import urllib.request
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[1]
PYTHON_SHA256='9e35319bffedab8b36ad44d8f377cb4f1733bcec257a0b6d04d94f01486ddb38'
PYTHON_URL='https://www.python.org/ftp/python/3.13.17/python-3.13.17-embed-amd64.zip'

def build(archive,out,service=''):
    if hashlib.sha256(archive.read_bytes()).hexdigest()!=PYTHON_SHA256:raise ValueError('Official Python SHA-256 mismatch')
    version=json.loads((ROOT/'build/web/version.json').read_text())['version'].split('+')[0]
    name='BR-Tun-'+version+'-Windows-x64'
    stage=ROOT/'build'/('portable-'+str(time.time_ns()))/name
    stage.mkdir(parents=True)
    shutil.copytree(ROOT/'build/web',stage/'build/web')
    branding=stage/'branding';branding.mkdir()
    for filename in ('app-icon.ico','app-icon-master.png'):
        shutil.copy2(ROOT/'assets/branding'/filename,branding/filename)
    compiler=Path(os.environ.get('WINDIR',r'C:\Windows'))/'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    if compiler.exists():
        subprocess.run([str(compiler),'/nologo','/target:winexe','/reference:System.Windows.Forms.dll',
                        '/win32icon:'+str(branding/'app-icon.ico'),'/out:'+str(stage/'BR Tun.exe'),
                        str(ROOT/'desktop/PortableLauncher.cs')],check=True)
    desktop=stage/'desktop';desktop.mkdir()
    for source in (ROOT/'desktop').glob('*.py'):
        if not source.name.startswith(('test_', 'make_')):shutil.copy2(source,desktop/source.name)
    core=desktop/'core';core.mkdir()
    for filename in ['xray.exe','sing-box.exe','geoip.dat','geosite.dat','VERSION.txt','SINGBOX_VERSION.txt']:
        shutil.copy2(ROOT/'desktop/core'/filename,core/filename)
    shutil.copy2(ROOT/'desktop/core/LICENSE',core/'LICENSE-Xray.txt')
    tag=(core/'SINGBOX_VERSION.txt').read_text(encoding='utf-8-sig').strip()
    with urllib.request.urlopen('https://raw.githubusercontent.com/SagerNet/sing-box/'+tag+'/LICENSE',timeout=20) as response:(core/'LICENSE-sing-box.txt').write_bytes(response.read(100000))
    runtime=stage/'runtime';runtime.mkdir()
    with ZipFile(archive) as source:
        for item in source.infolist():
            destination=(runtime/item.filename).resolve()
            destination.relative_to(runtime.resolve())
            if not item.is_dir():destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(source.read(item))
    (runtime/'python313._pth').write_text('python313.zip\n.\n..\\desktop\n..\\\n',encoding='utf-8')
    (stage/'Start-BRTun.cmd').write_text('@echo off\r\ncd /d "%~dp0"\r\nstart "" "%~dp0runtime\\pythonw.exe" "%~dp0desktop\\launch.py"\r\n',encoding='ascii',newline='')
    (stage/'Stop-BRTun.cmd').write_text('@echo off\r\ncd /d "%~dp0"\r\n"%~dp0runtime\\python.exe" "%~dp0desktop\\stop.py"\r\n',encoding='ascii',newline='')
    if service:
        from shop_bridge import valid_service
        (stage/'service.json').write_text(json.dumps({'url':valid_service(service)}),encoding='utf-8')
    (stage/'README.txt').write_text('BR Tun '+version+' — Windows x64\n\nРаспакуйте архив полностью и откройте BR Tun.exe. Запасной запуск — Start-BRTun.cmd. Установка Python и запуск бота не нужны для подключения со своей VPN-подпиской. Требуется Windows 10/11 и Microsoft Edge.\n\nДобавьте подписку или конфиг, выберите сервер и нажмите подключение. Используется системный прокси, не TUN: программы, которые игнорируют его, могут идти напрямую. На остальных платформах этот архив не запускается.\n\nПокупка и поддержка доступны через BroVPN в Telegram.\n\nСторонние компоненты: Python 3.13.17 (https://www.python.org/downloads/release/python-31317/), Xray-core (https://github.com/XTLS/Xray-core), sing-box '+tag+' (https://github.com/SagerNet/sing-box/tree/'+tag+'). Лицензии компонентов находятся в runtime/LICENSE.txt и desktop/core/LICENSE-*.txt. Исходники ядер доступны по указанным официальным ссылкам.\n',encoding='utf-8')
    manifest={p.relative_to(stage).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(stage.rglob('*')) if p.is_file()}
    forbidden=[name for name in manifest if any(part in ('.env','.runtime','shop-device.bin','proxy.json','config.json','vpn_bot.db') for part in Path(name).parts)]
    if forbidden:raise ValueError('Private file in portable staging')
    (stage/'FILES_SHA256.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
    out.mkdir(parents=True,exist_ok=True);target=out/(name+'.zip')
    with ZipFile(target,'w',ZIP_DEFLATED,compresslevel=6) as output:
        for path in sorted(stage.rglob('*')):
            if path.is_file():output.write(path,path.relative_to(stage.parent))
    digest=hashlib.sha256(target.read_bytes()).hexdigest()
    target.with_suffix('.zip.sha256').write_text(digest+'  '+target.name+'\n',encoding='ascii')
    print(json.dumps({'archive':str(target),'bytes':target.stat().st_size,'sha256':digest,'staging':str(stage)},ensure_ascii=False))
    return target,stage

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--python-archive',required=True,type=Path);parser.add_argument('--out',required=True,type=Path);parser.add_argument('--service-url',default='')
    args=parser.parse_args();build(args.python_archive,args.out,args.service_url)
