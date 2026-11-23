"""Local checkout gateway. Windows DPAPI protects per-service recovery secrets."""
import sys
import base64
import ctypes
import hashlib
import json
from pathlib import Path
import re
import secrets
import threading
import urllib.parse
import urllib.request
import urllib.error

_lock = threading.Lock()
ALLOWED = re.compile(r'^/api/app/(config|register|me|trial|promo|order(?:/[a-f0-9]{32}(?:/check)?)?)$')


def service_url(root,state=None):
    for path in ([state/'service.json'] if state is not None else [])+[root/'service.json']:
        if path.exists():return valid_service(json.loads(path.read_text(encoding='utf-8'))['url'])
    path = root.parent/'.env'
    if not path.exists(): raise ValueError('service_not_configured')
    for line in path.read_text(encoding='utf-8-sig').splitlines():
        match = re.match(r'^\s*WEBAPP_PUBLIC_URL\s*=\s*(.*?)\s*$',line)
        if match:
            value=match[1].split(' #',1)[0].strip('"\' ').rstrip('/')
            return valid_service(value)
    raise ValueError('service_not_configured')

def valid_service(value):
    if not isinstance(value,str):raise ValueError('service_not_configured')
    parsed=urllib.parse.urlsplit(value)
    if parsed.scheme!='https' or not parsed.hostname or parsed.username or parsed.query or parsed.fragment:raise ValueError('service_not_configured')
    return value.rstrip('/')

def service_state(root,state,base):
    if (root.parent/'.env').exists() and not (state/'service.json').exists():return state
    return state/'services'/hashlib.sha256(base.encode()).hexdigest()


class Blob(ctypes.Structure):
    _fields_=[('size',ctypes.c_uint32),('data',ctypes.POINTER(ctypes.c_ubyte))]


def protect(raw, decrypt=False):
    if sys.platform != 'win32':
        from secure_store import keyring
        return keyring(raw, decrypt)
    memory=ctypes.create_string_buffer(raw)
    source=Blob(len(raw),ctypes.cast(memory,ctypes.POINTER(ctypes.c_ubyte)))
    output=Blob()
    api=ctypes.windll.crypt32.CryptUnprotectData if decrypt else ctypes.windll.crypt32.CryptProtectData
    api.argtypes=[ctypes.POINTER(Blob),ctypes.c_void_p,ctypes.c_void_p,ctypes.c_void_p,ctypes.c_void_p,ctypes.c_uint32,ctypes.POINTER(Blob)]
    if not api(ctypes.byref(source),None,None,None,None,1,ctypes.byref(output)):
        raise ValueError('secure_storage_failed')
    try:return ctypes.string_at(output.data,output.size)
    finally:
        ctypes.windll.kernel32.LocalFree.argtypes=[ctypes.c_void_p]
        ctypes.windll.kernel32.LocalFree(output.data)


def identity(state, base, restore=None):
    with _lock:
        state.mkdir(parents=True,exist_ok=True)
        # This gateway serves only the local project's configured bot. Its public
        # tunnel hostname can change, so identity must survive those changes.
        path=state/'shop-device.bin'
        if restore is not None:
            if not isinstance(restore,str) or not re.fullmatch(r'[A-Za-z0-9_-]{43}',restore):raise ValueError('invalid_recovery')
            value=restore
        elif path.exists():return protect(path.read_bytes(),True).decode('ascii')
        else:value=secrets.token_urlsafe(32)
        temporary=path.with_suffix('.tmp');temporary.write_bytes(protect(value.encode('ascii')));temporary.replace(path)
        return value


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):
        # Never forward bearer/recovery credentials to a redirected origin.
        raise ValueError('service_redirect_rejected')


def service_target(root,state,opener):
    base=service_url(root,state)
    # The desktop app and this bot share a PC. Checkout must not depend on
    # Cloudflare, its temporary hostname, or the active VPN's HTTP routing.
    if not (root.parent/'.env').exists() or (state/'service.json').exists():
        opener.add_handler(NoRedirect())
        return base,base,opener
    env=(root.parent/'.env').read_text(encoding='utf-8-sig')
    match=re.search(r'^\s*WEBAPP_PORT\s*=\s*["\']?(\d+)',env,re.M)
    port=int(match[1]) if match else 8081
    if not 1<=port<=65535:raise ValueError('service_not_configured')
    local='http://127.0.0.1:'+str(port)
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    try:
        with opener.open(local+'/api/app/config',timeout=3) as response:
            metadata=json.loads(response.read(100000))
        if metadata.get('app')!='brtun' and not all(key in metadata for key in ('brand','plans','methods')):raise ValueError('service_update_required')
    except urllib.error.HTTPError as error:
        if error.code in (404,405):raise ValueError('service_update_required') from None
        raise ValueError('backend_offline') from None
    except (OSError,ValueError) as error:
        if isinstance(error,ValueError) and str(error)=='service_update_required':raise
        raise ValueError('backend_offline') from None
    return base,local,opener

def verify_recovery(root,state,opener,value):
    base,target,opener=service_target(root,state,opener)
    try:
        with opener.open(urllib.request.Request(target+'/api/app/me',headers={'Authorization':'Bearer '+value}),timeout=15) as response:response.read(100)
    except (OSError,ValueError):raise ValueError('invalid_recovery') from None
    identity(service_state(root,state,base),base,restore=value)

def request_service(root,state,opener,data):
    base,target,opener=service_target(root,state,opener)
    path=str(data.get('path',''));method=str(data.get('method','GET')).upper()
    if not ALLOWED.fullmatch(path) or method not in ('GET','POST'):raise ValueError('invalid_shop_request')
    opener.add_handler(NoRedirect())
    secret=identity(service_state(root,state,base),base)
    headers={'User-Agent':'BRTun/0.7.3','Accept':'application/json','Content-Type':'application/json','Authorization':'Bearer '+secret}
    idem=data.get('idempotency_key')
    if idem:headers['Idempotency-Key']=str(idem)
    body=data.get('body',{})
    if path=='/api/app/register':body={'secret':secret}
    raw=json.dumps(body).encode() if method=='POST' else None
    try:
        with opener.open(urllib.request.Request(target+path,data=raw,headers=headers,method=method),timeout=25) as response:
            content=response.read(2_000_000);status=response.status
    except urllib.error.HTTPError as error:
        content=error.read(100_000);status=error.code
    try:value=json.loads(content)
    except (ValueError,UnicodeDecodeError):value={'error':'invalid_service_response'}
    return {'status':status,'data':value}
