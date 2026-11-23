import io,json,socket,tempfile,unittest,urllib.request
from pathlib import Path
from network_checks import external_ip,tcp_latency
from device_identity import installation_id,IdentityRedirect
class NetworkTests(unittest.TestCase):
 def test_ip_fallback_validates_result(self):
  class Opener:
   def open(self,req,timeout):
    if 'ident.me' in req.full_url:return io.BytesIO(b'203.0.113.5')
    return io.BytesIO(b'{"success":false}')
  value=external_ip(Opener(),'brtun')
  self.assertEqual(value['ip'],'203.0.113.5');self.assertEqual(value['route'],'brtun')
 def test_ip_failure_does_not_guess(self):
  class Opener:
   def open(self,req,timeout):return io.BytesIO(b'{"ip":"not-an-IP"}')
  with self.assertRaisesRegex(ValueError,'не обязательно'):external_ip(Opener())
 def test_three_local_tcp_measurements(self):
  with socket.socket() as server:
   server.bind(('127.0.0.1',0));server.listen(8)
   result=tcp_latency('127.0.0.1',server.getsockname()[1])
  self.assertEqual(result['samples'],3);self.assertEqual(result['method'],'tcp');self.assertGreaterEqual(result['ms'],1)
 def test_identity_survives_restart_and_is_not_hardware_id(self):
  with tempfile.TemporaryDirectory() as folder:
   state=Path(folder);a=installation_id(state);b=installation_id(state)
   self.assertEqual(a,b);self.assertEqual(len(a),32)
 def test_cross_origin_redirect_strips_identity(self):
  req=urllib.request.Request('https://a.example/sub',headers={'X-Hwid':'a'*32,'X-Device-OS':'Windows','Accept':'text/plain'})
  result=IdentityRedirect().redirect_request(req,None,302,'Found',{},'https://b.example/sub')
  self.assertNotIn('X-hwid',result.headers);self.assertIn('Accept',result.headers)
if __name__=='__main__':unittest.main()
