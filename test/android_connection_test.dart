import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_v2ray/flutter_v2ray.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/vpn/android_probe.dart';
import 'package:brovpn/vpn/engine_v2ray.dart';
import 'package:brovpn/vpn/sub_parser.dart';

class NativeStub extends FlutterV2ray {
  NativeStub(void Function(V2RayStatus) status)
    : super(onStatusChanged: status);
  bool proxyOnlyRequested = true;
  Future<void>? stopGate;
  bool delayedStop = false;
  @override
  Future<void> initializeV2Ray({
    String notificationIconResourceType = 'mipmap',
    String notificationIconResourceName = 'ic_launcher',
  }) async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> startV2Ray({
    required String remark,
    required String config,
    List<String>? blockedApps,
    List<String>? bypassSubnets,
    bool proxyOnly = false,
    String notificationDisconnectButtonName = 'DISCONNECT',
  }) async {
    proxyOnlyRequested = proxyOnly;
    onStatusChanged(V2RayStatus(state: 'CONNECTED'));
  }

  @override
  Future<void> stopV2Ray() async {
    if (stopGate != null) await stopGate;
    if (!delayedStop) onStatusChanged(V2RayStatus());
  }
}

void main() {
  final node = parseLink(
    'vless://00000000-0000-4000-8000-000000000001@example.com:443?security=tls#Test',
  )!;

  test('a foreign VPN never blocks BR Tun shutdown', () {
    expect(
      androidTunnelStopped({
        'networkVisible': true,
        'ownNetworkVisible': false,
      }),
      isTrue,
    );
    expect(
      androidTunnelStopped({'networkVisible': true, 'ownNetworkVisible': true}),
      isFalse,
    );
    for (final field in [
      'serviceRunning',
      'vpnActive',
      'relayReady',
      'coreRunning',
    ]) {
      expect(androidTunnelStopped({field: true}), isFalse, reason: field);
    }
  });
  test(
    'failed shutdown releases the busy state and permits a fresh retry',
    () async {
      var stops = 0;
      final engine = V2RayEngine(
        clientFactory: (status) => NativeStub(status),
        verifyTunnel: () async {},
        waitStopped: () async {
          if (++stops == 2) throw StateError('native state unavailable');
        },
      );
      await engine.connect(node, const TuneOptions());
      await expectLater(engine.disconnect(), throwsStateError);
      expect(engine.status, VpnStatus.disconnected);
      await engine.connect(node, const TuneOptions());
      expect(engine.status, VpnStatus.connected);
      engine.dispose();
    },
  );
  testWidgets(
    'an unanswered stop command times out instead of freezing forever',
    (tester) async {
      late NativeStub native;
      final engine = V2RayEngine(
        clientFactory: (status) => native = NativeStub(status),
        verifyTunnel: () async {},
        waitStopped: () async {},
      );
      final start = engine.connect(node, const TuneOptions());
      await tester.pump();
      await start;
      native.stopGate = Completer<void>().future;
      final stopped = expectLater(engine.disconnect(), throwsStateError);
      await tester.pump(const Duration(seconds: 6));
      await stopped;
      expect(engine.status, VpnStatus.disconnected);
      native.stopGate = null;
      await engine.disconnect();
      engine.dispose();
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'device DNS is intercepted and HTTPS DNS follows the selected proxy',
    () {
      final raw = jsonEncode({
        'outbounds': [
          {'tag': 'provider-route', 'protocol': 'vless', 'settings': {}},
        ],
        'routing': {
          'rules': [
            {
              'type': 'field',
              'outboundTag': 'direct',
              'domain': ['domain:example.ru'],
            },
          ],
        },
      });
      final config = jsonDecode(tuneConfig(raw, const TuneOptions()));
      expect(config['dns']['servers'].first, 'https://1.1.1.1/dns-query');
      expect(config['routing']['rules'][0]['outboundTag'], 'provider-route');
      expect(config['routing']['rules'][1]['port'], '53');
      expect(
        config['outbounds'].where((o) => o['protocol'] == 'dns').length,
        1,
      );
      expect(config['routing']['rules'][2]['domain'], ['domain:example.ru']);
    },
  );
  test('Google DNS setting selects HTTPS resolvers', () {
    final config = jsonDecode(
      tuneConfig(
        jsonEncode({
          'outbounds': [
            {'tag': 'proxy', 'protocol': 'vless'},
          ],
        }),
        const TuneOptions(dns: 'google'),
      ),
    );
    expect(config['dns']['servers'].first, 'https://8.8.8.8/dns-query');
  });

  test(
    'native CONNECTED is not exposed before the actual Android tunnel check',
    () async {
      final check = Completer<void>();
      late NativeStub native;
      final engine = V2RayEngine(
        clientFactory: (status) => native = NativeStub(status),
        verifyTunnel: () => check.future,
      );
      final connection = engine.connect(node, const TuneOptions());
      await Future<void>.delayed(Duration.zero);
      expect(engine.status, VpnStatus.connecting);
      expect(native.proxyOnlyRequested, false);
      check.complete();
      await connection;
      expect(engine.status, VpnStatus.connected);
      await engine.disconnect();
      engine.dispose();
    },
  );
  test(
    'failed tunnel verification stops the core and never reports connected',
    () async {
      final engine = V2RayEngine(
        clientFactory: (status) => NativeStub(status),
        verifyTunnel: () async => throw StateError('missing TUN'),
      );
      await expectLater(
        engine.connect(node, const TuneOptions()),
        throwsStateError,
      );
      expect(engine.status, VpnStatus.disconnected);
      engine.dispose();
    },
  );
  test(
    'disconnect requires native shutdown even after a stopped broadcast',
    () async {
      late NativeStub native;
      final stopGate = Completer<void>();
      var stops = 0;
      final engine = V2RayEngine(
        clientFactory: (status) => native = NativeStub(status),
        verifyTunnel: () async {},
        waitStopped: () async {
          if (++stops > 1) await stopGate.future;
        },
      );
      await engine.connect(node, const TuneOptions());
      native.delayedStop = true;
      final stop = engine.disconnect();
      await Future<void>.delayed(Duration.zero);
      expect(engine.status, VpnStatus.disconnecting);
      await expectLater(
        engine.connect(node, const TuneOptions()),
        throwsStateError,
      );
      native.onStatusChanged(V2RayStatus());
      await Future<void>.delayed(Duration.zero);
      expect(engine.status, VpnStatus.disconnecting);
      stopGate.complete();
      await stop;
      expect(engine.status, VpnStatus.disconnected);
      engine.dispose();
    },
  );
  test('server switch waits for actual native service teardown', () async {
    final stopped = Completer<void>();
    var stops = 0;
    final engine = V2RayEngine(
      clientFactory: (status) => NativeStub(status),
      verifyTunnel: () async {},
      waitStopped: () async {
        if (++stops > 1) await stopped.future;
      },
    );
    await engine.connect(node, const TuneOptions());
    var completed = false;
    final task = engine.disconnect().then((_) {
      completed = true;
    });
    await Future<void>.delayed(Duration.zero);
    expect(completed, false);
    expect(engine.status, VpnStatus.disconnecting);
    await expectLater(
      engine.connect(node, const TuneOptions()),
      throwsStateError,
    );
    stopped.complete();
    await task;
    expect(completed, true);
    engine.dispose();
  });
}
