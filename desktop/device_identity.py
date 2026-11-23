"""Random installation identity, persistent and unrelated to hardware serials."""
import os,secrets,threading,urllib.request,urllib.parse
_lock=threading.Lock()
def installation_id(state):
    with _lock:
        state.mkdir(parents=True,exist_ok=True)
        path=state/'device-id'
        if path.exists():
            value=path.read_text().strip()
            if len(value)==32 and all(c in '0123456789abcdef' for c in value):return value
            raise ValueError('ID установки повреждён; восстановите файл device-id из резервной копии')
        value=secrets.token_hex(16)
        with path.open('x',encoding='ascii') as f:f.write(value)
        return value
class IdentityRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        result=super().redirect_request(req,fp,code,msg,headers,newurl)
        if result and urllib.parse.urlsplit(req.full_url)[:2]!=urllib.parse.urlsplit(newurl)[:2]:
            for key in list(result.headers):
                if key.lower().startswith('x-hwid') or key.lower().startswith('x-device'):del result.headers[key]
        return result
