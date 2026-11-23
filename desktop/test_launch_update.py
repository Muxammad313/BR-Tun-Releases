import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import launch
import local_runtime


def response(value):
    return io.BytesIO(json.dumps(value).encode())


class LaunchUpdateTests(unittest.TestCase):
    def make_root(self, temp):
        root = Path(temp)/'app'
        web = root/'build/web'
        web.mkdir(parents=True)
        (web/'index.html').write_text('app')
        (web/'version.json').write_text('{"version":"0.7.3"}')
        return root

    def test_running_connection_is_never_stopped_for_an_update(self):
        with tempfile.TemporaryDirectory() as temp:
            root = self.make_root(temp)
            with patch.object(launch, 'root', root), patch.object(launch, 'alive', return_value=True), patch.object(launch.opener, 'open', side_effect=[response({'token':'test','app':'brtun'}), response({'status':'connected'})]) as request, patch.object(launch.subprocess, 'Popen') as spawn:
                with self.assertRaisesRegex(ValueError, 'уже подключена'):
                    launch.main()
                self.assertEqual(request.call_count, 2)
                self.assertFalse(spawn.called)

    def test_idle_older_runtime_is_shutdown_before_starting_new_client(self):
        with tempfile.TemporaryDirectory() as temp:
            root = self.make_root(temp)
            state = Path(temp)/'state'
            with patch.object(launch, 'root', root), patch.object(launch, 'alive', side_effect=[True, False, False, True]), patch.object(launch.opener, 'open', side_effect=[response({'token':'test','app':'brtun'}), response({'status':'disconnected'}), response({'status':'stopped'})]) as request, patch.object(launch.subprocess, 'Popen') as spawn, patch.object(local_runtime, 'STATE', state), patch('webbrowser.open'):
                launch.main()
                self.assertEqual(request.call_args.args[0].full_url, 'http://127.0.0.1:8765/api/local/shutdown')
                self.assertGreaterEqual(spawn.call_count, 1)
                self.assertEqual(Path(spawn.call_args_list[0].args[0][1]), root/'desktop/local_runtime.py')

    def test_duplicate_runtime_cannot_share_the_same_local_port(self):
        first = local_runtime.RuntimeServer(('127.0.0.1', 0), local_runtime.Handler)
        try:
            with self.assertRaises(OSError):
                duplicate = local_runtime.RuntimeServer(first.server_address, local_runtime.Handler)
                duplicate.server_close()
        finally:
            first.server_close()


if __name__ == '__main__':
    unittest.main()
