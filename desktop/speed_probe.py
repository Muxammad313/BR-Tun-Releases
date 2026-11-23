"""Bounded download measurement through the selected core, with two services."""
import secrets
import threading
import time
import urllib.request
import urllib.parse

SOURCES=('https://speed.cloudflare.com/__down?bytes=25000000','https://proof.ovh.net/files/10Mb.dat')

class SpeedProbe:
    def __init__(self,sources=SOURCES):
        self.sources=sources;self.lock=threading.Lock();self.cancelled=threading.Event();self.guard=None
        self.data={'id':None,'state':'idle','mbps':0,'bytes':0}
    def start(self,opener,route):
        with self.lock:
            if self.data['state']=='running':return dict(self.data)
            self.cancelled=threading.Event();self.winner=None;self.pending=len(self.sources)
            self.data={'id':secrets.token_hex(12),'state':'running','mbps':0,'bytes':0,'route':route,'source':None}
            identifier=self.data['id'];stop=self.cancelled
            self.guard=threading.Timer(13,self.expire,args=(identifier,));self.guard.daemon=True;self.guard.start()
        for url in self.sources:threading.Thread(target=self.run,args=(identifier,stop,opener,url),daemon=True).start()
        return self.status(identifier)
    def expire(self,identifier):
        with self.lock:
            if self.data['id']==identifier and self.data['state']=='running':
                self.cancelled.set();self.data.update(state='error',error='speed_service_unavailable')
    def run(self,identifier,stop,opener,url):
        try:
            request=urllib.request.Request(url,headers={'User-Agent':'BRTun/0.7','Cache-Control':'no-cache','Accept-Encoding':'identity'})
            with opener.open(request,timeout=3) as response:
                if response.status!=200:raise ValueError('speed_service_unavailable')
                started=time.monotonic();read=getattr(response,'read1',response.read);chunk=read(65536)
                if not chunk:raise ValueError('empty_speed_response')
                with self.lock:
                    if self.data['id']!=identifier or self.data['state']!='running' or self.winner is not None:return
                    self.winner=url;self.data['source']=urllib.parse.urlsplit(url).hostname
                received=0
                while chunk and not stop.is_set():
                    received+=len(chunk);elapsed=max(.001,time.monotonic()-started)
                    with self.lock:
                        if self.data['id']!=identifier or self.data['state']!='running':return
                        self.data.update(bytes=received,mbps=round(received*8/elapsed/1_000_000,2),elapsed=round(elapsed,2))
                    if elapsed>=8 or received>=25_000_000:break
                    chunk=read(min(65536,25_000_000-received))
                with self.lock:
                    if self.data['id']==identifier and self.data['state']=='running':
                        self.data['state']='done';self.guard.cancel()
        except Exception:
            with self.lock:
                if self.data['id']==identifier and self.winner==url and self.data['state']=='running':
                    self.data.update(state='error',error='speed_service_unavailable');self.guard.cancel()
        finally:
            with self.lock:
                if self.data['id']==identifier:
                    self.pending-=1
                    if self.pending==0 and self.data['state']=='running':
                        self.data.update(state='error',error='speed_service_unavailable');self.guard.cancel()
    def status(self,identifier):
        with self.lock:
            if identifier!=self.data['id']:raise ValueError('unknown_speed_probe')
            return dict(self.data)
    def cancel(self,identifier):
        with self.lock:
            if identifier!=self.data['id']:raise ValueError('unknown_speed_probe')
            if self.data['state']=='running':self.cancelled.set();self.data['state']='cancelled';self.guard.cancel()
            return dict(self.data)
