"""Additional outbound protocols for the official sing-box core."""
import base64,json,urllib.parse

def _decode(text):return json.loads(base64.urlsafe_b64decode(text+'='*(-len(text)%4)))
def singbox_config(link,options=None,secret=''):
    options=options or {};u=urllib.parse.urlsplit(link);q=dict(urllib.parse.parse_qsl(u.query));kind=u.scheme.lower()
    if kind=='singbox':
        raw=_decode(link.split('://',1)[1].split('#')[0])
        outbounds=raw.get('outbounds',[])
        endpoints=[dict(e) for e in raw.get('endpoints',[])]
        if not outbounds and not endpoints:raise ValueError('В JSON нет исходящих серверов sing-box')
        outbounds=[dict(o) for o in outbounds]
        proxy=next((o for o in outbounds+endpoints if o.get('tag')==raw.get('selected')),None) if raw.get('selected') else None
        proxy=proxy or next((o for o in outbounds+endpoints if o.get('type') not in ('direct','block','dns','selector','urltest')),None)
        for endpoint in endpoints:
            if endpoint.get('type')=='wireguard':endpoint['system']=False
        if proxy is None:raise ValueError('В JSON нет сервера для подключения')
        selected=proxy.get('tag') or 'proxy';proxy['tag']=selected
    elif kind=='wireguard':
        endpoints=[{'type':'wireguard','tag':'proxy','system':False,'address':q.get('address','').split(','),'private_key':urllib.parse.unquote(u.username or ''),'peers':[{'address':u.hostname,'port':u.port or 51820,'public_key':q.get('publickey',q.get('publicKey','')),'allowed_ips':q.get('allowedips','0.0.0.0/0,::/0').split(',')}]}]
        selected='proxy';outbounds=[]
    elif kind in ('hysteria2','hy2','tuic','anytls'):
        if not u.hostname:raise ValueError('Некорректный адрес сервера')
        proxy={'type':'hysteria2' if kind=='hy2' else kind,'tag':'proxy','server':u.hostname,'server_port':u.port or 443}
        proxy['tls']={'enabled':True,'server_name':q.get('sni',u.hostname),'insecure':q.get('insecure',q.get('allowInsecure','0')) in ('1','true')}
        if q.get('alpn'):proxy['tls']['alpn']=q['alpn'].split(',')
        if kind=='tuic':
            proxy['uuid']=urllib.parse.unquote(u.username or '')
            proxy['password']=urllib.parse.unquote(u.password or '')
            proxy['congestion_control']=q.get('congestion_control','bbr')
            proxy['udp_relay_mode']=q.get('udp_relay_mode','native')
        else:
            proxy['password']=urllib.parse.unquote(u.username or '')
            if u.password is not None:proxy['password']+=':'+urllib.parse.unquote(u.password)
            if q.get('obfs'):proxy['obfs']={'type':q['obfs'],'password':q.get('obfs-password','')}
        selected='proxy';outbounds=[proxy]
    else:raise ValueError('Протокол не поддерживается ядром sing-box')
    if options.get('fragment') or options.get('noise'):raise ValueError('Фрагментация и шумы доступны для протоколов Xray; отключи их для этого сервера')
    if not any(o.get('tag')=='direct' for o in outbounds):outbounds.append({'type':'direct','tag':'direct'})
    rules=[]
    if options.get('routing')=='smart':rules=[{'ip_is_private':True,'action':'route','outbound':'direct'},{'domain_suffix':['.ru','.su','.xn--p1ai'],'action':'route','outbound':'direct'}]
    config={'log':{'level':'warn'},'inbounds':[{'type':'mixed','tag':'local','listen':'127.0.0.1','listen_port':17890}], 'outbounds':outbounds,'route':{'rules':rules,'final':selected},'experimental':{'clash_api':{'external_controller':'127.0.0.1:17891','secret':secret}}}

    if options.get('dns','default')!='default':
        resolver={'cloudflare':'1.1.1.1','google':'8.8.8.8','adguard':'94.140.14.14'}.get(options['dns'])
        if resolver:
            config['dns']={'servers':[{'type':'udp','tag':'resolver','server':resolver,'detour':'direct'}],'final':'resolver'}
            config['route']['default_domain_resolver']='resolver'
    if options.get('mux'):
        if 'proxy' not in locals() or proxy.get('type') not in ('vless','vmess','trojan','shadowsocks'):
            raise ValueError('Mux не применяется к этому протоколу; отключи его в настройках')
        proxy['multiplex']={'enabled':True,'protocol':'h2mux'}
    if 'endpoints' in locals() and endpoints:config['endpoints']=endpoints
    return config
