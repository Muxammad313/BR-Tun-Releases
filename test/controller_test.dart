import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/vpn/controller.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/vpn/models.dart';
import 'package:brovpn/vpn/sub_parser.dart';

class TestEngine extends VpnEngine {
  @override
  VpnStatus get status => VpnStatus.disconnected;
  @override
  Duration get uptime => Duration.zero;
  @override
  int get downBps => 0;
  @override
  int get upBps => 0;
  @override
  Future<void> connect(ServerNode n, TuneOptions o) async =>
      throw StateError('test core unavailable');
  @override
  Future<void> disconnect() async {}
  @override
  Future<int?> ping(ServerNode n, Duration t) async => 12;
}

class RecoveryEngine extends TestEngine {
  VpnStatus current = VpnStatus.disconnected;
  int connections = 0;
  @override
  VpnStatus get status => current;
  @override
  Future<void> connect(ServerNode n, TuneOptions o) async {
    connections++;
    current = VpnStatus.connected;
    notifyListeners();
  }

  @override
  Future<void> disconnect() async {
    current = VpnStatus.disconnected;
    notifyListeners();
  }

  void drop() {
    current = VpnStatus.disconnected;
    notifyListeners();
  }
}

class SwitchingEngine extends RecoveryEngine {
  final events = <String>[];
  Completer<void>? stopGate;
  @override
  Future<void> connect(ServerNode n, TuneOptions o) async {
    events.add('connect:${n.name}');
    await super.connect(n, o);
  }

  @override
  Future<void> disconnect() async {
    events.add('stop');
    await stopGate?.future;
    await super.disconnect();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late VpnController c;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    c = VpnController(
      engine: TestEngine(),
      prefs: p,
      settings: SettingsStore(p),
    );
  });
  tearDown(() => c.dispose());
  const key =
      'vless://00000000-0000-4000-8000-000000000001@example.com:443?security=tls#Test';
  test(
    'rapid server selection stops old tunnel and connects only latest choice',
    () async {
      final p = await SharedPreferences.getInstance(),
          settings = SettingsStore(p),
          engine = SwitchingEngine();
      final controller = VpnController(
        engine: engine,
        prefs: p,
        settings: settings,
      );
      await controller.addInput(key);
      await controller.addInput(
        key
            .replaceAll('example.com', 'second.example')
            .replaceAll('#Test', '#Second'),
      );
      await controller.addInput(
        key
            .replaceAll('example.com', 'third.example')
            .replaceAll('#Test', '#Third'),
      );
      await controller.select(controller.configs.first);
      await controller.toggle();
      engine.stopGate = Completer<void>();
      final statuses = <VpnStatus>{};
      controller.addListener(() => statuses.add(controller.status));
      final second = controller.select(controller.configs[1]);
      expect(controller.status, VpnStatus.reconnecting);
      expect(controller.busy, isTrue);
      await Future<void>.delayed(Duration.zero);
      final third = controller.select(controller.configs[2]);
      engine.stopGate!.complete();
      await Future.wait([second, third]);
      expect(engine.events, ['connect:Test', 'stop', 'stop', 'connect:Third']);
      expect(controller.selected!.name, 'Third');
      expect(statuses.toList(), [VpnStatus.reconnecting, VpnStatus.connected]);
      expect(controller.busy, isFalse);
      controller.dispose();
      settings.dispose();
    },
  );
  testWidgets(
    'opt-in recovery reconnects once and manual stop cancels retries',
    (tester) async {
      final p = await SharedPreferences.getInstance(),
          settings = SettingsStore(p);
      settings.toggle('autoRecover', true);
      final engine = RecoveryEngine(),
          controller = VpnController(
            engine: engine,
            prefs: p,
            settings: settings,
          );
      await controller.addInput(key);
      controller.select(controller.configs.first);
      await controller.toggle();
      expect(engine.connections, 1);
      engine.drop();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(engine.connections, 2);
      engine.drop();
      await controller.disconnect(clearJournal: true);
      await tester.pump(const Duration(seconds: 12));
      expect(engine.connections, 2);
      expect(controller.logs, isEmpty);
      controller.dispose();
      settings.dispose();
    },
  );
  test('imports config and deduplicates', () async {
    await c.addInput(key);
    expect(c.configs.length, 1);
    await expectLater(c.addInput(key), throwsA(isA<SubException>()));
    expect(c.configs.length, 1);
  });
  test('invalid backup preserves existing data', () async {
    await c.addInput(key);
    await expectLater(
      c.importBackup('{"app":"brtun","v":1,"data":{}}'),
      throwsA(isA<SubException>()),
    );
    expect(c.configs.length, 1);
  });
  test('backup roundtrip preserves selection and favorites', () async {
    await c.addInput(key);
    final node = c.configs.first;
    c.select(node);
    c.togglePin(node);
    final backup = c.exportBackup();
    await c.importBackup(backup);
    expect(c.selected?.id, node.id);
    expect(c.pinned.contains(node.id), isTrue);
  });
  test('engine failure is visible instead of false connected state', () async {
    await c.addInput(key);
    c.select(c.configs.first);
    await c.toggle();
    expect(c.lastError, contains('test core unavailable'));
    expect(c.status, VpnStatus.disconnected);
  });
  test('removing final config clears selection', () async {
    await c.addInput(key);
    c.removeConfig(c.configs.first);
    expect(c.selected, isNull);
    expect(c.hasAnything, isFalse);
  });
}
