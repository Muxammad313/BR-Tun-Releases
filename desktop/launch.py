import json, os, subprocess, sys, time, urllib.request, hashlib
from pathlib import Path
root=Path(__file__).resolve().parents[1]
url='http://127.0.0.1:8765'
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
def alive():
    try:
        with opener.open(url+'/api/local/info',timeout=1) as r:return json.load(r).get('app') == 'brtun'
    except Exception:return False
def main():
    if not (root/'build/web/index.html').exists():raise ValueError('Файлы приложения не найдены. Распакуйте архив целиком или переустановите BR Tun.')
    if alive():
        with opener.open(url+'/api/local/info',timeout=2) as response:current=json.load(response)
        expected=hashlib.sha256(str(root.resolve()).encode()).hexdigest()[:16]
        if current.get('runtime_revision')!='07413' or current.get('root_id')!=expected:
            headers={'X-BRTun-Token':current['token'],'Content-Type':'application/json'}
            with opener.open(urllib.request.Request(url+'/api/local/status',headers=headers),timeout=3) as response:status=json.load(response).get('status')
            if status!='disconnected':raise ValueError('Другая версия BR Tun уже подключена. Отключите соединение в ней и повторите запуск новой версии.')
            with opener.open(urllib.request.Request(url+'/api/local/shutdown',data=b'{}',headers=headers),timeout=8):pass
            for _ in range(30):
                if not alive():break
                time.sleep(.2)
            else:raise ValueError('Предыдущая версия ещё закрывается. Повторите запуск через несколько секунд.')
    if not alive():
        from local_runtime import STATE
        STATE.mkdir(parents=True,exist_ok=True,mode=0o700)
        with (STATE/'runtime.log').open('a') as log:
            subprocess.Popen([os.getenv('BRTUN_PYTHON',sys.executable),str(root/'desktop/local_runtime.py')],cwd=str(root),stdout=log,stderr=log,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0),start_new_session=sys.platform!='win32')
        for _ in range(40):
            if alive():break
            time.sleep(.25)
        else:raise ValueError('Не удалось запустить BR Tun. Закройте предыдущую копию и повторите запуск.')
    version=json.loads((root/'build/web/version.json').read_text(encoding='utf-8')).get('version','latest')
    app_url=url+'/?v='+version
    edge=next((Path(os.environ.get(k,''))/'Microsoft/Edge/Application/msedge.exe' for k in ('ProgramFiles(x86)','ProgramFiles') if (Path(os.environ.get(k,''))/'Microsoft/Edge/Application/msedge.exe').exists()),None)
    if sys.platform=='win32' and edge:subprocess.Popen([str(edge),'--app='+app_url,'--window-size=1440,1000'])
    else:
        import webbrowser
        webbrowser.open(app_url)

if __name__=='__main__':
    try:main()
    except Exception as error:
        message=str(error) if isinstance(error,ValueError) else 'Не удалось открыть BR Tun. Повторите запуск или обратитесь в поддержку.'
        if sys.platform=='win32':
            import ctypes
            ctypes.windll.user32.MessageBoxW(0,message,'BR Tun',0x30)
        else:print(message,file=sys.stderr)
        sys.exit(1)
