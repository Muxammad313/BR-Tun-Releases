import urllib.request,json
url='http://127.0.0.1:8765'
try:
    info=json.load(urllib.request.urlopen(url+'/api/local/info',timeout=2))
    if info.get('app') != 'brtun':raise SystemExit('This port is not BR Tun')
    req=urllib.request.Request(url+'/api/local/shutdown',data=b'{}',headers={'Content-Type':'application/json','X-BRTun-Token':info['token']})
    urllib.request.urlopen(req,timeout=8).close()
    print('BR Tun stopped; previous system proxy restored.')
except OSError:print('BR Tun is already stopped or unavailable.')
