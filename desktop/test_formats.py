import base64,json,subprocess,tempfile,unittest
from pathlib import Path
from local_runtime import config_from_link,CORE,SING_CORE
from singbox_config import singbox_config
class FormatTests(unittest.TestCase):
    def test_xray_json_preserves_xhttp_and_multiple_outbounds(self):
        source={'outbounds':[{'tag':'chosen','protocol':'vless','settings':{'vnext':[{'address':'example.com','port':443,'users':[{'id':'00000000-0000-4000-8000-000000000001','encryption':'none'}]}]},'streamSettings':{'network':'xhttp','security':'tls','tlsSettings':{'serverName':'example.com'},'xhttpSettings':{'path':'/test'}}},{'tag':'direct','protocol':'freedom'}]}
        link='xray://'+base64.urlsafe_b64encode(json.dumps(source).encode()).decode()
        cfg=config_from_link(link)
        self.assertEqual(cfg['outbounds'][0]['streamSettings']['xhttpSettings']['path'],'/test')
        self.assertEqual(cfg['inbounds'][0]['listen'],'127.0.0.1')
        self.check(cfg,CORE,'xray')
    def check(self,cfg,core,engine):
        if not core.exists():self.skipTest('core missing')
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/'config.json';p.write_text(json.dumps(cfg))
            args=[str(core),'check','-c',str(p)] if engine=='singbox' else [str(core),'run','-test','-c',str(p)]
            result=subprocess.run(args,capture_output=True,timeout=15)
            self.assertEqual(result.returncode,0,result.stderr.decode(errors='replace'))
    def test_socks_and_legacy_shadowsocks(self):
        self.check(config_from_link('socks5://user:pass@example.com:1080'),CORE,'xray')
        legacy=base64.urlsafe_b64encode(b'aes-128-gcm:password@example.com:443').decode()
        self.check(config_from_link('ss://'+legacy),CORE,'xray')
    def test_singbox_protocols_validate_on_actual_core(self):
        for link in ['hysteria2://password@example.com:443?sni=example.com','tuic://00000000-0000-4000-8000-000000000001:password@example.com:443?sni=example.com','anytls://password@example.com:443?sni=example.com']:
            with self.subTest(link=link.split('://')[0]):self.check(singbox_config(link,secret='test-local-secret'),SING_CORE,'singbox')
    def test_wireguard_endpoint_checks(self):
        private=base64.b64encode(bytes([1])*32).decode();public=base64.b64encode(bytes([2])*32).decode()
        raw={'endpoints':[{'type':'wireguard','tag':'wg','system':False,'address':['10.0.0.2/32'],'private_key':private,'peers':[{'address':'example.com','port':51820,'public_key':public,'allowed_ips':['0.0.0.0/0']}]}]}
        link='singbox://'+base64.urlsafe_b64encode(json.dumps(raw).encode()).decode()
        self.check(singbox_config(link,secret='test-local-secret'),SING_CORE,'singbox')
    def test_clash_style_singbox_json(self):
        raw={'outbounds':[{'type':'vless','tag':'NL','server':'example.com','server_port':443,'uuid':'00000000-0000-4000-8000-000000000001','tls':{'enabled':True,'server_name':'example.com'}}]}
        link='singbox://'+base64.urlsafe_b64encode(json.dumps(raw).encode()).decode()
        self.check(singbox_config(link,secret='test-local-secret'),SING_CORE,'singbox')
        self.check(singbox_config(link,{'dns':'cloudflare','mux':True},secret='test-local-secret'),SING_CORE,'singbox')
if __name__=='__main__':unittest.main()
