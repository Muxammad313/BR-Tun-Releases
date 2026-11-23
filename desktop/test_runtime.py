import json
import subprocess
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from local_runtime import config_from_link, CORE, core_job
import sys, ctypes

class ConfigTests(unittest.TestCase):
    def test_vless_reality(self):
        cfg=config_from_link('vless://00000000-0000-4000-8000-000000000001@example.com:443?security=reality&sni=example.com&pbk=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA&sid=abcd&flow=xtls-rprx-vision')
        out=cfg['outbounds'][0]
        self.assertEqual(out['settings']['vnext'][0]['users'][0]['flow'],'xtls-rprx-vision')
        self.assertFalse('mux' in out)
        self.assertEqual(cfg['inbounds'][0]['listen'],'127.0.0.1')
    def test_tls_verification_and_password(self):
        cfg=config_from_link('trojan://hello%40world@example.com:443?security=tls&type=ws&path=%2Ftest')
        self.assertFalse(cfg['outbounds'][0]['streamSettings']['tlsSettings']['allowInsecure'])
        self.assertEqual(cfg['outbounds'][0]['settings']['servers'][0]['password'],'hello@world')
    def test_reject_unsupported_and_invalid(self):
        for link in ('hysteria2://x@example.com:443','vless://x@:443','vless://x@example.com:443?type=unknown'):
            with self.assertRaises(ValueError): config_from_link(link)
        self.assertIn('fragment', config_from_link('trojan://x@example.com:443',{'fragment':True})['outbounds'][-1]['settings'])
    @unittest.skipUnless(sys.platform == 'win32','Windows job object')
    def test_core_job_kills_child_when_closed(self):
        child=subprocess.Popen([sys.executable,'-c','import time;time.sleep(30)'])
        try:
            job=core_job(child)
            ctypes.windll.kernel32.CloseHandle(job)
            child.wait(timeout=5)
            self.assertIsNotNone(child.returncode)
        finally:
            if child.poll() is None:child.kill();child.wait()
    def test_core_accepts_generated_config(self):
        if not CORE.exists():self.skipTest('Core not installed')
        with TemporaryDirectory() as tmp:
            p=Path(tmp)/'config.json'
            p.write_text(json.dumps(config_from_link('vless://00000000-0000-4000-8000-000000000001@example.com:443?security=tls&sni=example.com')))
            r=subprocess.run([str(CORE),'run','-test','-c',str(p)],capture_output=True,timeout=15)
            self.assertEqual(r.returncode,0,r.stderr.decode(errors='replace'))
if __name__ == '__main__':unittest.main()
