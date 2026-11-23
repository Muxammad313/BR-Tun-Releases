import tempfile
import unittest
from pathlib import Path
import shop_bridge


class SecureGatewayTests(unittest.TestCase):
    def test_dpapi_round_trip_has_no_plaintext_file(self):
        with tempfile.TemporaryDirectory() as folder:
            state=Path(folder)
            first=shop_bridge.identity(state,'https://one.invalid')
            self.assertEqual(len(first),43)
            self.assertNotIn(first.encode(),(state/'shop-device.bin').read_bytes())
            self.assertEqual(shop_bridge.identity(state,'https://two.invalid'),first)
            self.assertEqual(shop_bridge.protect(shop_bridge.protect(b'private'),True),b'private')

    def test_local_service_only_accepts_https_without_credentials(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)/'app';root.mkdir()
            env=root.parent/'.env'
            for url in ['http://example.invalid','https://user:password@example.invalid','https://example.invalid/?secret=key']:
                env.write_text('WEBAPP_PUBLIC_URL='+url)
                with self.assertRaises(ValueError):shop_bridge.service_url(root)
            env.write_text('BOT_TOKEN=private\nWEBAPP_PUBLIC_URL=https://example.invalid\n')
            self.assertEqual(shop_bridge.service_url(root),'https://example.invalid')

    def test_redirects_and_non_shop_paths_are_rejected(self):
        with self.assertRaises(ValueError):shop_bridge.NoRedirect().redirect_request(None,None,302,'',{},'https://other.invalid')
        for value in ['/api/admin','/api/app/me?secret=key','/api/app/order/../admin','https://other.invalid/api/app/me']:
            self.assertIsNone(shop_bridge.ALLOWED.fullmatch(value))

if __name__=='__main__':unittest.main()
