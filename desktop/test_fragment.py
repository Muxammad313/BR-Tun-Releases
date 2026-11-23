import base64,json,subprocess,tempfile,unittest
from pathlib import Path
from local_runtime import config_from_link,CORE
class FragmentTests(unittest.TestCase):
 def test_raw_json_and_link_both_apply_and_validate_in_actual_core(self):
  raw={'outbounds':[{'tag':'original','protocol':'trojan','settings':{'servers':[{'address':'example.com','port':443,'password':'example'}]},'streamSettings':{'network':'tcp','security':'tls','tlsSettings':{'serverName':'example.com'}}}]}
  links=['trojan://example@example.com:443?security=tls','xray://'+base64.urlsafe_b64encode(json.dumps(raw).encode()).decode()]
  for link in links:
   cfg=config_from_link(link,{'fragment':True,'fragPackets':'1-3','fragLength':'200-100','fragInterval':'0-10','noise':True,'noisePacket':'10-20','noiseDelay':'bad'})
   dialers=[o for o in cfg['outbounds'] if o.get('settings',{}).get('fragment')]
   self.assertEqual(len(dialers),1)
   self.assertEqual(dialers[0]['settings']['fragment']['length'],'100-200')
   self.assertEqual(dialers[0]['settings']['noises'][0]['delay'],'10-16')
   self.assertEqual(cfg['outbounds'][0]['streamSettings']['sockopt']['dialerProxy'],dialers[0]['tag'])
   if CORE.exists():
    with tempfile.TemporaryDirectory() as tmp:
     path=Path(tmp)/'config.json';path.write_text(json.dumps(cfg))
     run=subprocess.run([str(CORE),'run','-test','-c',str(path)],capture_output=True,timeout=15)
     self.assertEqual(run.returncode,0,run.stderr.decode(errors='replace'))
 def test_reality_does_not_enable_tls_fragmentation(self):
  cfg=config_from_link('vless://00000000-0000-4000-8000-000000000001@example.com:443?security=reality&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',{'fragment':True})
  self.assertFalse(any(o.get('settings',{}).get('fragment') for o in cfg['outbounds']))
if __name__=='__main__':unittest.main()
