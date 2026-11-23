import 'dart:async';
import 'dart:math' as math;
import '../vpn/engine.dart';
import '../vpn/models.dart';
import '../vpn/controller.dart';
import '../vpn/sub_parser.dart';
import '../vpn/shop_client.dart';

/// In-memory presentation engine. It never opens sockets or platform channels.
class ShowcaseEngine extends VpnEngine {
  VpnStatus _status = VpnStatus.disconnected;
  Timer? _timer;
  int _seconds = 0;
  @override
  VpnStatus get status => _status;
  @override
  Duration get uptime => Duration(seconds: _seconds);
  @override
  int get downBps => _status == VpnStatus.connected
      ? (2200000 + math.sin(_seconds / 3) * 800000).round()
      : 0;
  @override
  int get upBps => _status == VpnStatus.connected ? 170000 : 0;
  @override
  Future<void> connect(ServerNode node, TuneOptions options) async {
    _status = VpnStatus.connecting;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (_status != VpnStatus.connecting) return;
    _status = VpnStatus.connected;
    _seconds = 0;
    notifyListeners();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _seconds++;
      notifyListeners();
    });
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _status = VpnStatus.disconnected;
    _seconds = 0;
    notifyListeners();
  }

  @override
  Future<int?> ping(ServerNode node, Duration timeout) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return 28 + node.name.length * 2;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class ShowcaseController extends VpnController {
  ShowcaseController({
    required super.engine,
    required super.prefs,
    required super.settings,
  });
  @override
  Future<void> onAppStart() async {}
  @override
  Future<int> addInput(String input, {String? name}) async =>
      throw const SubException('demo_only');
  @override
  Future<bool> refresh(Subscription sub) async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    sub.lastUpdate = DateTime.now();
    notifyListeners();
    return true;
  }

  @override
  Future<void> rename(Subscription sub, String name, String url) async {
    sub.name = name;
    notifyListeners();
  }

  @override
  Future<IpInfo?> ipInfo() async => null;
}

class ShowcaseShopClient extends ShopClient {
  @override
  Future<void> setup([String? address]) async {
    base = 'https://demo.invalid';
  }

  @override
  Future<Map<String, dynamic>> call(
    String path, {
    Map<String, dynamic>? body,
    String? idempotency,
  }) async {
    if (path == '/api/app/register') return {};
    if (path == '/api/app/me') return {'balance': 0, 'orders': []};
    if (path == '/api/app/config')
      return {
        'plans': [
          {
            'id': 'demo-month',
            'title': 'Пример · 1 месяц',
            'days': 30,
            'price': 199,
          },
          {
            'id': 'demo-year',
            'title': 'Пример · 1 год',
            'days': 365,
            'price': 1490,
          },
        ],
        'methods': [
          {'id': 'platega'},
        ],
        'trial_enabled': false,
      };
    throw const ShopException('demo_only');
  }

  @override
  Future<String> recovery() async => throw const ShopException('demo_only');
  @override
  Future<void> restore(String secret) async =>
      throw const ShopException('demo_only');
}
