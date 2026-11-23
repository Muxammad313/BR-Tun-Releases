"""BR Tun local desktop runtime. Binds loopback only; never sends keys to a bot.
Core traffic uses a system HTTP proxy, not a system-wide TUN VPN.
"""
import base64, ctypes, json, os, secrets, socket, subprocess, sys, tempfile, threading, time
import urllib.parse, urllib.request
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CORE = ROOT / 'desktop' / 'core' / ('xray.exe' if sys.platform == 'win32' else 'xray')
SING_CORE = ROOT / 'desktop' / 'core' / ('sing-box.exe' if sys.platform == 'win32' else 'sing-box')
STATE = Path(os.getenv('BRTUN_STATE', str(ROOT/'desktop'/'.runtime' if (ROOT.parent/'.env').exists() else (Path(os.getenv('LOCALAPPDATA', str(ROOT)))/'BRTun' if sys.platform == 'win32' else Path(os.getenv('XDG_STATE_HOME', str(Path.home()/'.local/state')))/'brtun'))))
PORT = int(os.getenv('BRTUN_PORT', '8765'))
TOKEN = secrets.token_urlsafe(32)
FLAGS = getattr(subprocess, 'CREATE_NO_WINDOW', 0)

def decode64(text):
    return base64.urlsafe_b64decode(text + '=' * (-len(text) % 4)).decode()

def _tune_range(value, lo, hi, fallback):
    import re
    match = re.fullmatch(r'\s*(\d+)\s*(?:-\s*(\d+))?\s*', str(value))
    if not match: return fallback
    a, b = sorted((int(match[1]), int(match[2] or match[1])))
    a, b = max(lo, min(hi, a)), max(lo, min(hi, b))
    return str(a) if a == b else f'{a}-{b}'


def tune_xray_transport(config, options):
    """Apply Xray's freedom dialer to the selected outbound, including raw JSON."""
    if not options.get('fragment') and not options.get('noise'): return config
    outs = config['outbounds']
    proxy = next((o for o in outs if o.get('tag') == 'proxy'), None)
    if proxy is None: raise ValueError('Не найден основной сервер Xray')
    stream = proxy.setdefault('streamSettings', {})
    freedom = {}
    # TLS Hello fragmentation is not compatible with REALITY.
    if options.get('fragment') and stream.get('security') == 'tls':
        packets = str(options.get('fragPackets', 'tlshello')).strip().lower()
        freedom['fragment'] = {
            'packets': 'tlshello' if packets == 'tlshello' else _tune_range(packets, 1, 100, 'tlshello'),
            'length': _tune_range(options.get('fragLength', '100-200'), 1, 1500, '100-200'),
            'interval': _tune_range(options.get('fragInterval', '10-20'), 0, 1000, '10-20'),
        }
    if options.get('noise'):
        freedom['noises'] = [{
            'type': 'rand',
            'packet': _tune_range(options.get('noisePacket', '10-20'), 1, 1500, '10-20'),
            'delay': _tune_range(options.get('noiseDelay', '10-16'), 1, 1000, '10-16'),
        }]
    if not freedom: return config
    tag = 'brtun-dialer'
    # Do not overwrite a provider's existing outbound with the same name.
    suffix = 0
    while any(o.get('tag') == tag for o in outs):
        suffix += 1
        tag = f'brtun-dialer-{suffix}'
    outs.append({'tag': tag, 'protocol': 'freedom', 'settings': freedom})
    stream.setdefault('sockopt', {})['dialerProxy'] = tag
    return config


def config_from_link(link, options=None):
    options = options or {}
    u = urllib.parse.urlsplit(link.strip())
    q = dict(urllib.parse.parse_qsl(u.query))
    kind = u.scheme.lower()
    if kind == 'xray':
        raw=json.loads(decode64(link.split('://',1)[1].split('#')[0]))
        outbounds=raw.get('outbounds',[])
        main=next((o for o in outbounds if o.get('protocol') not in ('freedom','blackhole','dns')),None)
        if main is None:raise ValueError('JSON не содержит сервера Xray')
        template=config_from_link('vless://00000000-0000-4000-8000-000000000001@example.com:443?security=tls',options)
        old_tag=main.get('tag');main['tag']='proxy'
        def replace_tag(value):
            if isinstance(value,dict):return {k:('proxy' if k in ('outboundTag','detour','tag') and v==old_tag and old_tag else replace_tag(v)) for k,v in value.items()}
            if isinstance(value,list):return [replace_tag(v) for v in value]
            return value
        template['outbounds']=outbounds
        if raw.get('dns'):template['dns']=raw['dns']
        if raw.get('routing'):
            template['routing']=replace_tag(raw['routing'])
            template['routing']['rules']=[{'type':'field','inboundTag':['api'],'outboundTag':'api'}]+template['routing'].get('rules',[])
        return tune_xray_transport(template, options)
    if kind == 'vmess':
        m = json.loads(decode64(link.split('://',1)[1]))
        host, port = m['add'], int(m['port'])
        user = {'id':m['id'], 'alterId':int(m.get('aid',0)), 'security':m.get('scy','auto'), 'email':'brtun'}
        settings = {'vnext':[{'address':host,'port':port,'users':[user]}]}
        q = {'type':m.get('net','tcp'), 'security':m.get('tls','none'), 'sni':m.get('sni') or m.get('host') or host, 'path':m.get('path','/'), 'host':m.get('host','')}
    elif kind in ('vless', 'trojan'):
        host, port = u.hostname, u.port or 443
        if not host or not u.username: raise ValueError('Некорректная ссылка сервера')
        credential = urllib.parse.unquote(u.username)
        if kind == 'vless':
            user = {'id':credential,'encryption':q.get('encryption','none'),'email':'brtun'}
            if q.get('flow'): user['flow'] = q['flow']
            settings = {'vnext':[{'address':host,'port':port,'users':[user]}]}
        else:
            settings = {'servers':[{'address':host,'port':port,'password':credential,'email':'brtun'}]}
    elif kind in ('socks','socks5'):
        host,port=u.hostname,u.port or 1080
        server={'address':host,'port':port}
        if u.username:server['users']=[{'user':urllib.parse.unquote(u.username),'pass':urllib.parse.unquote(u.password or '')}]
        settings={'servers':[server]};kind='socks'
    elif kind == 'ss':
        if '@' not in link.split('://',1)[1].split('#')[0].split('?')[0]:
            u=urllib.parse.urlsplit('ss://'+decode64(link.split('://',1)[1].split('#')[0].split('?')[0]))
        host, port = u.hostname, u.port or 443
        auth = urllib.parse.unquote(u.username or '')
        if u.password is not None: auth += ':' + urllib.parse.unquote(u.password)
        if ':' not in auth: auth = decode64(auth)
        method, password = auth.split(':',1)
        if q.get('plugin'): raise ValueError('Shadowsocks plugins пока не поддерживаются')
        settings = {'servers':[{'address':host,'port':port,'method':method,'password':password,'email':'brtun'}]}
        kind = 'shadowsocks'
    else:
        raise ValueError('Windows-ядро поддерживает VLESS, VMess, Trojan и Shadowsocks')
    if not (host and 0 < port < 65536): raise ValueError('Некорректный адрес сервера')
    network = q.get('type','tcp')
    if network not in ('tcp','raw','ws','grpc','httpupgrade','xhttp'): raise ValueError('Этот транспорт пока не поддерживается: ' + network)
    security = q.get('security', 'tls' if kind == 'trojan' else 'none')
    stream = {'network': network, 'security':security}
    if security == 'reality':
        stream['realitySettings'] = {'serverName':q.get('sni',host),'fingerprint':q.get('fp','chrome'),'publicKey':q.get('pbk',''),'shortId':q.get('sid',''),'spiderX':q.get('spx','/')}
    elif security == 'tls':
        stream['tlsSettings'] = {'serverName':q.get('sni',host),'fingerprint':q.get('fp','chrome'),'allowInsecure':False}
        if q.get('alpn'): stream['tlsSettings']['alpn'] = q['alpn'].split(',')
    elif security != 'none': raise ValueError('Неподдерживаемая защита транспорта')
    if network == 'ws': stream['wsSettings'] = {'path':q.get('path','/'),'headers':{'Host':q.get('host',host)}}
    if network == 'grpc': stream['grpcSettings'] = {'serviceName':q.get('serviceName','')}
    if network in ('xhttp','httpupgrade'): stream[network+'Settings'] = {'path':q.get('path','/'),'host':q.get('host',host)}
    proxy = {'tag':'proxy','protocol':kind,'settings':settings,'streamSettings':stream}
    if options.get('mux') and q.get('flow') != 'xtls-rprx-vision': proxy['mux'] = {'enabled':True,'concurrency':8}
    rules = [{'type':'field','inboundTag':['api'],'outboundTag':'api'}]
    if options.get('routing') == 'smart':
        rules += [{'type':'field','ip':['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16','127.0.0.0/8'],'outboundTag':'direct'}, {'type':'field','domain':['regexp:.*\\.ru$','regexp:.*\\.su$','regexp:.*\\.xn--p1ai$'],'outboundTag':'direct'}]
    dns = {'cloudflare':['1.1.1.1','1.0.0.1'],'google':['8.8.8.8','8.8.4.4'],'adguard':['94.140.14.14','94.140.15.15']}.get(options.get('dns'),['1.1.1.1'])
    config = {'log':{'loglevel':'warning'},'stats':{},'api':{'tag':'api','services':['StatsService']},'policy':{'levels':{'0':{'statsUserUplink':True,'statsUserDownlink':True}},'system':{'statsOutboundUplink':True,'statsOutboundDownlink':True}},'dns':{'servers':dns},'inbounds':[{'tag':'http','listen':'127.0.0.1','port':17890,'protocol':'http','settings':{}},{'tag':'api','listen':'127.0.0.1','port':17891,'protocol':'dokodemo-door','settings':{'address':'127.0.0.1'}}], 'outbounds':[proxy,{'tag':'direct','protocol':'freedom','settings':{}}], 'routing':{'domainStrategy':'AsIs','rules':rules}}
    return tune_xray_transport(config, options)

def core_job(process):
    """Windows closes this non-inheritable job handle on runtime exit, killing its core."""
    if sys.platform != 'win32': return None
    from ctypes import wintypes
    class Limits(ctypes.Structure):
        _fields_=[('process_time',ctypes.c_longlong),('job_time',ctypes.c_longlong),('flags',wintypes.DWORD),('min_ws',ctypes.c_size_t),('max_ws',ctypes.c_size_t),('process_limit',wintypes.DWORD),('affinity',ctypes.c_size_t),('priority',wintypes.DWORD),('scheduling',wintypes.DWORD)]
    class Counters(ctypes.Structure):
        _fields_=[(name,ctypes.c_ulonglong) for name in ('read_ops','write_ops','other_ops','read_bytes','write_bytes','other_bytes')]
    class Extended(ctypes.Structure):
        _fields_=[('limits',Limits),('io',Counters),('process_memory',ctypes.c_size_t),('job_memory',ctypes.c_size_t),('peak_process',ctypes.c_size_t),('peak_job',ctypes.c_size_t)]
    kernel=ctypes.windll.kernel32
    kernel.CreateJobObjectW.restype=ctypes.c_void_p
    kernel.SetInformationJobObject.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p,wintypes.DWORD]
    kernel.AssignProcessToJobObject.argtypes=[ctypes.c_void_p,ctypes.c_void_p]
    kernel.CloseHandle.argtypes=[ctypes.c_void_p]
    handle=kernel.CreateJobObjectW(None,None)
    info=Extended();info.limits.flags=0x2000
    if not handle or not kernel.SetInformationJobObject(handle,9,ctypes.byref(info),ctypes.sizeof(info)) or not kernel.AssignProcessToJobObject(handle,int(process._handle)):
        if handle: kernel.CloseHandle(handle)
        raise RuntimeError('Не удалось включить защиту процесса Xray')
    return handle

class Runtime:
    def __init__(self, recover_owner=None):
        self.recover_owner = recover_owner
        self.job = None
        self.lock = threading.RLock(); self.process = None; self.started = 0
        self.engine='xray'
        self.error = None; self.down = self.up = 0; self._totals = (0,0); self._sample = 0
        STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.snapshot = STATE / 'proxy.json'
        self.recover_proxy()
    def _notify_proxy(self):
        if sys.platform == 'win32':
            ctypes.windll.Wininet.InternetSetOptionW(0,39,0,0)
            ctypes.windll.Wininet.InternetSetOptionW(0,37,0,0)
    def recover_proxy(self):
        if sys.platform != 'win32':
            from posix_proxy import recover
            recover(self.snapshot, self.recover_owner)
            return
        if not self.snapshot.exists(): return
        import winreg
        saved = json.loads(self.snapshot.read_text())
        if self.recover_owner is not None and saved.get('owner') != self.recover_owner: return
        old = saved.get('values',saved)
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER,r'Software\Microsoft\Windows\CurrentVersion\Internet Settings',0,winreg.KEY_ALL_ACCESS) as key:
            # Never overwrite a proxy that the user changed independently.
            try: current = winreg.QueryValueEx(key,'ProxyServer')[0]
            except FileNotFoundError: current = None
            if current == saved.get('installed_proxy','127.0.0.1:10809'):
                for name,value in old.items():
                    if value is None:
                        try: winreg.DeleteValue(key,name)
                        except FileNotFoundError: pass
                    else: winreg.SetValueEx(key,name,0,value[1],value[0])
        self.snapshot.unlink(missing_ok=True); self._notify_proxy()
    def set_proxy(self):
        if sys.platform != 'win32':
            from posix_proxy import install
            install(self.snapshot)
            return
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER,r'Software\Microsoft\Windows\CurrentVersion\Internet Settings',0,winreg.KEY_ALL_ACCESS) as key:
            old = {}
            for name in ('ProxyEnable','ProxyServer','ProxyOverride'):
                try: old[name] = list(winreg.QueryValueEx(key,name))
                except FileNotFoundError: old[name] = None
            temporary = self.snapshot.with_suffix('.tmp')
            with temporary.open('w') as f:
                json.dump({'owner':os.getpid(),'installed_proxy':'127.0.0.1:17890','values':old},f);f.flush();os.fsync(f.fileno())
            temporary.replace(self.snapshot)
            winreg.SetValueEx(key,'ProxyServer',0,winreg.REG_SZ,'127.0.0.1:17890')
            winreg.SetValueEx(key,'ProxyOverride',0,winreg.REG_SZ,'localhost;127.*;<local>')
            winreg.SetValueEx(key,'ProxyEnable',0,winreg.REG_DWORD,1)
        self._notify_proxy()
    def stop(self):
        with self.lock:
            if self.process:
                self.process.terminate()
                try: self.process.wait(timeout=5)
                except subprocess.TimeoutExpired: self.process.kill(); self.process.wait()
                self.process = None
            if self.job:
                ctypes.windll.kernel32.CloseHandle(self.job);self.job=None
            self.recover_proxy(); self.started = 0; self.down = self.up = 0
            (STATE/'config.json').unlink(missing_ok=True)
            (STATE/'core-owner.json').unlink(missing_ok=True)
    def connect(self, link, options):
        with self.lock:
            self.stop(); self.error = None
            self.engine='singbox' if urllib.parse.urlsplit(link).scheme in ('singbox','hysteria2','hy2','tuic','anytls','wireguard') else 'xray'
            executable=SING_CORE if self.engine=='singbox' else CORE
            if not executable.exists(): raise ValueError('Нужное ядро не установлено. Запусти установщик в desktop.')
            for port in (17890,17891):
                with socket.socket() as probe:
                    try: probe.bind(('127.0.0.1',port))
                    except OSError: raise ValueError(f'Порт {port} занят другим приложением')
            path = STATE/'config.json'
            if self.engine=='singbox':
                from singbox_config import singbox_config
                config=singbox_config(link,options,TOKEN)
            else:config=config_from_link(link,options)
            if sys.platform == 'win32':
                path.write_text(json.dumps(config))
            else:
                from posix_proxy import private_json
                private_json(path,config)
            try:
                check_args=[str(executable),'check','-c',str(path)] if self.engine=='singbox' else [str(executable),'run','-test','-c',str(path)]
                check = subprocess.run(check_args,capture_output=True,creationflags=FLAGS,timeout=15)
                if check.returncode: raise ValueError('Xray отклонил конфигурацию. Проверь параметры ключа и транспорт.')
                self.process = subprocess.Popen([str(executable),'run','-c',str(path)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,creationflags=FLAGS,start_new_session=sys.platform != 'win32')
                if sys.platform != 'win32':
                    from posix_proxy import private_json
                    from posix_guard import birth
                    private_json(STATE/'core-owner.json', {'owner':os.getpid(),'owner_birth':birth(os.getpid()),'pid':self.process.pid,'birth':birth(self.process.pid)})
                self.job = core_job(self.process)
                # Verify remote connectivity through the proxy before changing Windows settings.
                opener = urllib.request.build_opener(urllib.request.ProxyHandler({'https':'http://127.0.0.1:17890'}))
                time.sleep(.5)
                with opener.open('https://www.gstatic.com/generate_204',timeout=15) as response:
                    if response.status not in (200,204): raise ValueError('Узел не прошёл проверку соединения')
                self.set_proxy(); self.started = time.monotonic(); self._totals = (0,0); self._sample = time.monotonic()
            except Exception:
                self.stop(); raise
    def sample_stats(self):
        # Slow core CLI calls never hold the lock needed by status/UI requests.
        with self.lock:
            process=self.process;engine=self.engine
            if not self.started or time.monotonic()-self._sample<.8:return
        try:
            if engine=='singbox':
                req=urllib.request.Request('http://127.0.0.1:17891/connections',headers={'Authorization':'Bearer '+TOKEN})
                with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(req,timeout=2) as res:data=json.load(res)
                totals=(int(data.get('downloadTotal',0)),int(data.get('uploadTotal',0)))
            else:
                out=subprocess.run([str(CORE),'api','statsquery','--server=127.0.0.1:17891','-pattern=outbound>>>proxy>>>traffic','-reset=false'],capture_output=True,creationflags=FLAGS,timeout=2)
                stats={x['name']:int(x.get('value',0)) for x in json.loads(out.stdout).get('stat',[])}
                totals=(stats.get('outbound>>>proxy>>>traffic>>>downlink',0),stats.get('outbound>>>proxy>>>traffic>>>uplink',0))
            with self.lock:
                if self.process is not process or not self.started:return
                now=time.monotonic();elapsed=max(.001,now-self._sample)
                self.down,self.up=[max(0,int((a-b)/elapsed)) for a,b in zip(totals,self._totals)]
                self._totals,self._sample=totals,now
        except Exception:
            with self.lock:
                if self.process is process:self.down=self.up=0;self._sample=time.monotonic()
    def status(self):
        with self.lock:
            if self.process and self.process.poll() is not None:
                self.error='Ядро остановилось; прежние настройки сети восстановлены';self.stop()
            return {'status':'connected' if self.started else 'disconnected','uptime':int(time.monotonic()-self.started) if self.started else 0,'down':self.down,'up':self.up,'error':self.error,'core_ready':CORE.exists(),'mode':'system_proxy'}

runtime = None
from speed_probe import SpeedProbe
speed_probe=SpeedProbe()
class RuntimeServer(ThreadingHTTPServer):
    allow_reuse_address = False
    def server_bind(self):
        if sys.platform == 'win32':
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()

class Handler(SimpleHTTPRequestHandler):
    def __init__(self,*args,**kwargs): super().__init__(*args,directory=str(ROOT/'build'/'web'),**kwargs)
    def log_message(self,*args): pass
    def end_headers(self):
        self.send_header('Cache-Control','no-store'); self.send_header('X-Content-Type-Options','nosniff'); super().end_headers()
    def safe_origin(self):
        return self.headers.get('Host') == f'127.0.0.1:{PORT}' and self.headers.get('Origin',f'http://127.0.0.1:{PORT}') == f'http://127.0.0.1:{PORT}'
    def reply(self,data,status=200):
        raw=json.dumps(data,ensure_ascii=False).encode();self.send_response(status);self.send_header('Content-Type','application/json; charset=utf-8');self.send_header('Content-Length',str(len(raw)));self.end_headers();self.wfile.write(raw)
    def do_GET(self):
        if not self.safe_origin(): return self.reply({'error':'Origin rejected'},403)
        if self.path == '/api/local/info':
            import hashlib
            return self.reply({'app':'brtun','token':TOKEN,'core_ready':CORE.exists(),'mode':'system_proxy','runtime_revision':'07413','root_id':hashlib.sha256(str(ROOT.resolve()).encode()).hexdigest()[:16],'version':json.loads((ROOT/'build/web/version.json').read_text())['version']})
        if self.path == '/api/local/status':
            if self.headers.get('X-BRTun-Token') != TOKEN: return self.reply({'error':'Unauthorized'},403)
            return self.reply(runtime.status())
        if self.path.startswith('/api/'): return self.reply({'error':'Not found'},404)
        super().do_GET()
    def do_POST(self):
        if not self.safe_origin() or self.headers.get('X-BRTun-Token') != TOKEN: return self.reply({'error':'Unauthorized'},403)
        try:
            length=int(self.headers.get('Content-Length','0'))
            if not 0 < length <= 1024*1024: return self.reply({'error':'Invalid body size'},400)
            data=json.loads(self.rfile.read(length))
            if self.path == '/api/local/connect': runtime.connect(str(data['link']),data.get('options',{})); return self.reply(runtime.status())
            if self.path == '/api/local/disconnect': runtime.stop(); return self.reply(runtime.status())
            if self.path == '/api/local/shutdown':
                runtime.stop(); self.reply({'status':'stopped'}); threading.Thread(target=self.server.shutdown,daemon=True).start(); return
            if self.path == '/api/local/subscription':
                url=str(data['url']); u=urllib.parse.urlsplit(url)
                if u.scheme not in ('http','https') or not u.hostname or u.username: raise ValueError('Нужна HTTP(S) ссылка на подписку')
                opener=urllib.request.build_opener(urllib.request.ProxyHandler({'http':'http://127.0.0.1:17890','https':'http://127.0.0.1:17890'}) if runtime.started else urllib.request.ProxyHandler())
                client=str(data.get('client','BRTun/0.4'))
                if client not in ('Happ/4.1.1','v2rayNG/1.10.26','Hiddify/2.5.7','BRTun/0.3','BRTun/0.4'):raise ValueError('Unknown subscription format')
                from device_identity import installation_id,IdentityRedirect
                opener.add_handler(IdentityRedirect())
                headers={'User-Agent':client,'Accept':'application/json, text/plain, */*'}
                if data.get('send_device_id') is True:headers.update({'X-Hwid':installation_id(STATE),'X-Device-OS':{'win32':'Windows','darwin':'macOS'}.get(sys.platform,'Linux'),'X-Device-Model':'BR Tun Desktop'})
                with opener.open(urllib.request.Request(url,headers=headers),timeout=20) as r:
                    body=r.read(4_000_001)
                    if r.headers.get('Content-Encoding','').lower()=='gzip':
                        import gzip,io
                        body=gzip.GzipFile(fileobj=io.BytesIO(body)).read(4_000_001)
                    if len(body)>4_000_000: raise ValueError('Подписка слишком большая')
                    return self.reply({'body':body.decode('utf-8',errors='replace'),'headers':dict(r.headers)})
            if self.path == '/api/local/service':
                from shop_bridge import service_url,valid_service
                if data.get('url'):
                    value=valid_service(data['url'])
                    (STATE/'service.json').write_text(json.dumps({'url':value}),encoding='utf-8')
                return self.reply({'url':service_url(ROOT,STATE)})
            if self.path == '/api/local/shop-secret':
                from shop_bridge import service_url,identity,service_state,verify_recovery
                base=service_url(ROOT,STATE)
                if data.get('action')=='restore':
                    value=str(data.get('secret',''))
                    # Validate the recovery key against its service before replacing local identity.
                    import re
                    if not re.fullmatch(r'[A-Za-z0-9_-]{43}',value):raise ValueError('invalid_recovery')
                    verify_recovery(ROOT,STATE,urllib.request.build_opener(),value)
                    return self.reply({'ok':True})
                if data.get('action')!='reveal':raise ValueError('invalid_shop_request')
                return self.reply({'secret':identity(service_state(ROOT,STATE,base),base)})
            if self.path == '/api/local/shop':
                from shop_bridge import request_service
                opener=urllib.request.build_opener(urllib.request.ProxyHandler({'http':'http://127.0.0.1:17890','https':'http://127.0.0.1:17890'}) if runtime.started else urllib.request.ProxyHandler())
                return self.reply(request_service(ROOT,STATE,opener,data))
            if self.path == '/api/local/ip':
                from network_checks import external_ip
                opener=urllib.request.build_opener(urllib.request.ProxyHandler({'http':'http://127.0.0.1:17890','https':'http://127.0.0.1:17890'}) if runtime.started else urllib.request.ProxyHandler())
                return self.reply(external_ip(opener,'brtun' if runtime.started else 'system'))
            if self.path == '/api/local/ping':
                from network_checks import tcp_latency
                return self.reply(tcp_latency(str(data['host']),int(data['port'])))
            if self.path == '/api/local/speed/start':
                opener=urllib.request.build_opener(urllib.request.ProxyHandler({'http':'http://127.0.0.1:17890','https':'http://127.0.0.1:17890'}) if runtime.started else urllib.request.ProxyHandler())
                return self.reply(speed_probe.start(opener,'brtun' if runtime.started else 'system'))
            if self.path == '/api/local/speed/status':return self.reply(speed_probe.status(str(data['id'])))
            if self.path == '/api/local/speed/cancel':return self.reply(speed_probe.cancel(str(data['id'])))
            return self.reply({'error':'Not found'},404)
        except (ValueError,KeyError,TypeError) as e: return self.reply({'error':str(e)},400)
        except Exception: return self.reply({'error':'Не удалось выполнить операцию. Проверь интернет и доступность сервера.'},502)

def main():
    global runtime
    server=RuntimeServer(('127.0.0.1',PORT),Handler)
    runtime=Runtime()
    if sys.platform == 'win32':
        subprocess.Popen([os.getenv('BRTUN_PYTHON',sys.executable),str(ROOT/'desktop'/'proxy_guard.py'),str(os.getpid())],creationflags=FLAGS,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    else:
        from posix_guard import birth
        subprocess.Popen([os.getenv('BRTUN_PYTHON',sys.executable),str(ROOT/'desktop'/'posix_guard.py'),str(os.getpid()),str(birth(os.getpid()))],start_new_session=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        import signal
        def leave(*_):
            threading.Thread(target=server.shutdown,daemon=True).start()
        signal.signal(signal.SIGTERM,leave)
        signal.signal(signal.SIGINT,leave)
    def watch():
        while True:
            time.sleep(1)
            try: runtime.status();runtime.sample_stats()
            except Exception: pass
    threading.Thread(target=watch,daemon=True).start()
    print(f'BR Tun: http://127.0.0.1:{PORT}',flush=True)
    try: server.serve_forever()
    finally: runtime.stop();server.server_close()
if __name__ == '__main__': main()
