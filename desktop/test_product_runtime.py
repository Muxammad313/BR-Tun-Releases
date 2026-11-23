import io
import json
from pathlib import Path
import tempfile
import threading
import time
import unittest
from unittest.mock import Mock,patch
from types import SimpleNamespace
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
import urllib.request
import local_runtime
import shop_bridge
from speed_probe import SpeedProbe

class ProductRuntimeTests(unittest.TestCase):
    def test_slow_core_statistics_do_not_block_status_or_timer(self):
        runtime=object.__new__(local_runtime.Runtime)
        runtime.lock=threading.RLock();runtime.process=Mock();runtime.process.poll.return_value=None
        runtime.engine='xray';runtime.started=time.monotonic()-12;runtime._sample=time.monotonic()-2
        runtime._totals=(0,0);runtime.down=runtime.up=0;runtime.error=None
        entered=threading.Event();release=threading.Event()
        def slow(*a,**kw):entered.set();release.wait(2);return SimpleNamespace(stdout=b'{"stat":[]}')
        with patch.object(local_runtime.subprocess,'run',side_effect=slow):
            thread=threading.Thread(target=runtime.sample_stats);thread.start();self.assertTrue(entered.wait(1))
            start=time.monotonic();value=runtime.status();elapsed=time.monotonic()-start
            release.set();thread.join(2)
        self.assertLess(elapsed,.2);self.assertGreaterEqual(value['uptime'],12)

    def test_public_service_keys_are_scoped_but_local_bot_key_is_stable(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)/'app';root.mkdir();state=root/'state';state.mkdir()
            a=shop_bridge.service_state(root,state,'https://one.invalid')
            b=shop_bridge.service_state(root,state,'https://two.invalid')
            self.assertNotEqual(a,b)
            (root.parent/'.env').write_text('WEBAPP_PUBLIC_URL=https://one.invalid')
            self.assertEqual(shop_bridge.service_state(root,state,'https://one.invalid'),state)
            self.assertEqual(shop_bridge.service_state(root,state,'https://two.invalid'),state)
            (state/'service.json').write_text('{"url":"https://two.invalid"}')
            self.assertEqual(shop_bridge.service_url(root,state),'https://two.invalid')
            self.assertNotEqual(shop_bridge.service_state(root,state,'https://two.invalid'),state)

    def test_checkout_reaches_local_bot_even_if_external_opener_is_broken(self):
        requests=[]
        class Handler(BaseHTTPRequestHandler):
            def log_message(self,*args):pass
            def do_GET(self):
                requests.append(self.path);data={'app':'brtun'} if self.path=='/api/app/config' else {'balance':0}
                raw=json.dumps(data).encode();self.send_response(200);self.send_header('Content-Length',str(len(raw)));self.end_headers();self.wfile.write(raw)
        server=ThreadingHTTPServer(('127.0.0.1',0),Handler);thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        try:
            with tempfile.TemporaryDirectory() as folder:
                root=Path(folder)/'app';root.mkdir();state=root/'state'
                (root.parent/'.env').write_text('WEBAPP_PUBLIC_URL=https://expired-tunnel.invalid\nWEBAPP_PORT='+str(server.server_address[1]))
                broken=Mock();broken.open.side_effect=OSError('external tunnel unavailable')
                result=shop_bridge.request_service(root,state,broken,{'path':'/api/app/me','method':'GET'})
                self.assertEqual(result['status'],200);self.assertEqual(result['data']['balance'],0);broken.open.assert_not_called()
                self.assertEqual(requests,['/api/app/config','/api/app/me'])
        finally:server.shutdown();server.server_close();thread.join(2)

    def test_speed_probe_counts_downloaded_bytes_and_finishes(self):
        class Response(io.BytesIO):
            status=200
        opener=Mock();opener.open.side_effect=lambda *a,**kw:Response(b'x'*100000)
        probe=SpeedProbe();job=probe.start(opener,'brtun')
        deadline=time.monotonic()+2
        while probe.status(job['id'])['state']=='running' and time.monotonic()<deadline:time.sleep(.01)
        value=probe.status(job['id'])
        self.assertEqual(value['state'],'done');self.assertEqual(value['bytes'],100000);self.assertGreater(value['mbps'],0);self.assertEqual(value['route'],'brtun')
        with self.assertRaises(ValueError):probe.status('another-job')

if __name__=='__main__':unittest.main()
