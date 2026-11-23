"""Network measurements; never substitutes a random latency or guessed address."""
import ipaddress,json,socket,statistics,time,urllib.request,urllib.parse

def external_ip(opener,route='system'):
    # DNS and IPv6 fallback can outlive urllib's per-socket timeout. Race
    # independent services and bound the UI's overall waiting time explicitly.
    import queue,threading
    results=queue.Queue()
    services=[('https://ifconfig.me/ip','plain'),('https://ident.me','plain'),('https://ipwho.is/','geo')]
    def query(url,kind):
        try:
            with opener.open(urllib.request.Request(url,headers={'User-Agent':'BRTun/0.4'}),timeout=4) as response:
                raw=response.read(65536).decode('utf-8',errors='replace')
            data={'ip':raw.strip()} if kind=='plain' else json.loads(raw)
            if data.get('success') is False:raise ValueError('Unavailable')
            address=str(data.get('ip',''));ipaddress.ip_address(address)
            results.put({'ip':address,'country':str(data.get('country','')),'cc':str(data.get('country_code','')),'city':str(data.get('city','')),'isp':str((data.get('connection') or {}).get('isp','')),'route':route,'source':urllib.parse.urlsplit(url).hostname})
        except Exception:results.put(None)
    for url,kind in services:threading.Thread(target=query,args=(url,kind),daemon=True).start()
    deadline=time.monotonic()+10
    for _ in services:
        try:value=results.get(timeout=max(.01,deadline-time.monotonic()))
        except queue.Empty:break
        if value is not None:return value
    raise ValueError('Сервисы проверки IP сейчас недоступны. Это не обязательно означает отсутствие интернета.')


def tcp_latency(host,port):
    if not host or not 1<=int(port)<=65535:raise ValueError('Некорректный адрес сервера')
    before_dns=time.perf_counter()
    addresses=socket.getaddrinfo(host,int(port),type=socket.SOCK_STREAM)
    dns_ms=round((time.perf_counter()-before_dns)*1000,1)
    addresses=sorted(addresses,key=lambda x:0 if x[0]==socket.AF_INET else 1)
    samples=[];working=None;deadline=time.monotonic()+5
    for _ in range(3):
        for address in ([working] if working else addresses[:2]):
            if time.monotonic()>=deadline:break
            family,typ,proto,_,target=address
            try:
                with socket.socket(family,typ,proto) as stream:
                    stream.settimeout(min(1.2,max(.1,deadline-time.monotonic())))
                    start=time.perf_counter();stream.connect(target)
                    elapsed=(time.perf_counter()-start)*1000
                samples.append(max(1,round(elapsed)));working=address;break
            except OSError:continue
    return {'ms':round(statistics.median(samples)) if samples else None,'method':'tcp','samples':len(samples),'dns_ms':dns_ms}
