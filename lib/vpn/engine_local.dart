import 'dart:async';
import 'engine.dart';
import 'models.dart';
import 'local_bridge.dart';

/// Real Windows system proxy through the local Xray runtime. Never simulates VPN.
class LocalProxyEngine extends VpnEngine {
  VpnStatus _status = VpnStatus.disconnected;
  Duration _uptime = Duration.zero;
  int _down = 0, _up = 0;
  Timer? _timer;
  bool _polling = false;
  bool _disposed = false;
  LocalProxyEngine() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
    _poll();
  }
  @override
  VpnStatus get status => _status;
  @override
  Duration get uptime => _uptime;
  @override
  int get downBps => _down;
  @override
  int get upBps => _up;
  void _apply(Map<String, dynamic> data) {
    if (_disposed) return;
    _status = data['status'] == 'connected'
        ? VpnStatus.connected
        : VpnStatus.disconnected;
    _uptime = Duration(seconds: (data['uptime'] as num?)?.toInt() ?? 0);
    _down = (data['down'] as num?)?.toInt() ?? 0;
    _up = (data['up'] as num?)?.toInt() ?? 0;
    notifyListeners();
  }

  Future<void> _poll() async {
    if (_polling ||
        _status == VpnStatus.connecting ||
        _status == VpnStatus.disconnecting)
      return;
    _polling = true;
    try {
      final data = await LocalBridge.call('/api/local/status');
      if (_status != VpnStatus.connecting && _status != VpnStatus.disconnecting)
        _apply(data);
    } catch (_) {
      if (!_disposed && _status == VpnStatus.connected) {
        _status = VpnStatus.disconnected;
        notifyListeners();
      }
    } finally {
      _polling = false;
    }
  }

  @override
  Future<void> connect(ServerNode node, TuneOptions opts) async {
    _status = VpnStatus.connecting;
    notifyListeners();
    try {
      _apply(
        await LocalBridge.call('/api/local/connect', {
          'link': node.link,
          'options': {
            'mux': opts.mux,
            'fragment': opts.fragment,
            'fragPackets': opts.fragPackets,
            'fragLength': opts.fragLength,
            'fragInterval': opts.fragInterval,
            'noise': opts.noise,
            'noisePacket': opts.noisePacket,
            'noiseDelay': opts.noiseDelay,
            'routing': opts.routing,
            'dns': opts.dns,
          },
        }),
      );
    } catch (_) {
      _status = VpnStatus.disconnected;
      if (!_disposed) notifyListeners();
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    _status = VpnStatus.disconnecting;
    notifyListeners();
    try {
      _apply(await LocalBridge.call('/api/local/disconnect', {}));
    } catch (_) {
      _status = VpnStatus.connected;
      if (!_disposed) notifyListeners();
      rethrow;
    }
  }

  @override
  Future<int?> ping(ServerNode node, Duration timeout) async {
    if (node.host.isEmpty || node.port <= 0) return null;
    try {
      final d = await LocalBridge.call('/api/local/ping', {
        'host': node.host,
        'port': node.port,
      }).timeout(timeout);
      return (d['ms'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
