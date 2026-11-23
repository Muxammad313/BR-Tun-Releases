import 'dart:async';
import 'dart:convert';

import 'package:flutter_v2ray/flutter_v2ray.dart';

import 'engine.dart';
import 'models.dart';
import 'android_probe.dart';
import 'range_util.dart';

/// Применяет настройки (Mux, фрагментация, маршрутизация, DNS) к готовой конфигурации Xray.
/// Если что-то пошло не так — возвращает исходную конфигурацию без изменений.
String tuneConfig(String cfg, TuneOptions o) {
  try {
    final m = jsonDecode(cfg) as Map<String, dynamic>;
    final outs = (m['outbounds'] as List?) ?? [];
    Map<String, dynamic>? proxy;
    for (final x in outs) {
      if (x is Map<String, dynamic> && x['tag'] == 'proxy') proxy = x;
    }
    proxy ??= outs.isNotEmpty && outs.first is Map<String, dynamic>
        ? outs.first as Map<String, dynamic>
        : null;

    if (proxy != null) {
      final text = jsonEncode(proxy);
      // Mux несовместим с xtls-rprx-vision.
      if (o.mux && !text.contains('xtls-rprx-vision')) {
        proxy['mux'] = {'enabled': true, 'concurrency': 8};
      }
      final ss = proxy['streamSettings'];
      final fragOn =
          o.fragment && ss is Map<String, dynamic> && ss['security'] == 'tls';
      final noiseOn = o.noise && ss is Map<String, dynamic>;
      if (fragOn || noiseOn) {
        final freedom = <String, dynamic>{};
        if (fragOn) {
          freedom['fragment'] = {
            'packets': normalizeFragPackets(o.fragPackets),
            'length': normalizeRange(
              o.fragLength,
              lo: 1,
              hi: 1500,
              fallback: '100-200',
            ),
            'interval': normalizeRange(
              o.fragInterval,
              lo: 0,
              hi: 1000,
              fallback: '10-20',
            ),
          };
        }
        if (noiseOn) {
          // Шумы Xray относятся к UDP-транспорту; обычный TCP не меняется.
          freedom['noises'] = [
            {
              'type': 'rand',
              'packet': normalizeRange(
                o.noisePacket,
                lo: 1,
                hi: 1500,
                fallback: '10-20',
              ),
              'delay': normalizeRange(
                o.noiseDelay,
                lo: 1,
                hi: 1000,
                fallback: '10-16',
              ),
            },
          ];
        }
        outs.removeWhere((x) => x is Map && x['tag'] == 'fragment');
        outs.add({
          'tag': 'fragment',
          'protocol': 'freedom',
          'settings': freedom,
        });
        final sock =
            (ss['sockopt'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        sock['dialerProxy'] = 'fragment';
        ss['sockopt'] = sock;
      }
    }

    if (o.routing == 'smart') {
      final hasDirect = outs.any((x) => x is Map && x['tag'] == 'direct');
      if (!hasDirect)
        outs.add({'tag': 'direct', 'protocol': 'freedom', 'settings': {}});
      final routing =
          (m['routing'] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final rules = (routing['rules'] as List?) ?? [];
      rules.insertAll(0, [
        {
          'type': 'field',
          'outboundTag': 'direct',
          'domain': [
            'regexp:.*\\.ru\$',
            'regexp:.*\\.su\$',
            'regexp:.*\\.xn--p1ai\$',
            'domain:vk.com',
            'domain:vk-cdn.net',
            'domain:userapi.com',
            'domain:yandex.com',
            'domain:yandex.net',
            'domain:yastatic.net',
          ],
        },
        {
          'type': 'field',
          'outboundTag': 'direct',
          'ip': ['10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16'],
        },
      ]);
      routing['rules'] = rules;
      routing.putIfAbsent('domainStrategy', () => 'IPIfNonMatch');
      m['routing'] = routing;
    }
    m['outbounds'] = outs;

    // Resolve device DNS through HTTPS over the selected proxy. UDP DNS
    // forwarding alone fails on servers that do not relay UDP.
    if (proxy != null) {
      final proxyTag = proxy['tag'] as String? ?? 'brtun-proxy';
      proxy['tag'] = proxyTag;
      final dnsServers = switch (o.dns) {
        'google' => ['https://8.8.8.8/dns-query', 'https://8.8.4.4/dns-query'],
        'adguard' => [
          'https://94.140.14.14/dns-query',
          'https://94.140.15.15/dns-query',
        ],
        _ => ['https://1.1.1.1/dns-query', 'https://8.8.8.8/dns-query'],
      };
      final dns = Map<String, dynamic>.from((m['dns'] as Map?) ?? {});
      dns['servers'] = dnsServers;
      dns['tag'] = 'brtun-dns-query';
      dns['queryStrategy'] = 'UseIPv4';
      m['dns'] = dns;
      outs.removeWhere((x) => x is Map && x['tag'] == 'brtun-dns');
      outs.add({'tag': 'brtun-dns', 'protocol': 'dns', 'settings': {}});
      final routing = Map<String, dynamic>.from((m['routing'] as Map?) ?? {});
      final rules = List<dynamic>.from((routing['rules'] as List?) ?? []);
      rules.insertAll(0, [
        {
          'type': 'field',
          'inboundTag': ['brtun-dns-query'],
          'outboundTag': proxyTag,
        },
        {
          'type': 'field',
          'port': '53',
          'network': 'tcp,udp',
          'outboundTag': 'brtun-dns',
        },
      ]);
      routing['rules'] = rules;
      m['routing'] = routing;
    }

    return jsonEncode(m);
  } catch (_) {
    return cfg;
  }
}

/// Настоящее ядро (Xray) для Android: поднимает системный VPN и гонит трафик через ссылку сервера.
/// Работает через библиотеку flutter_v2ray (VpnService + Xray-core).
class V2RayEngine extends VpnEngine {
  V2RayEngine({
    FlutterV2ray Function(void Function(V2RayStatus))? clientFactory,
    Future<void> Function()? verifyTunnel,
    Future<void> Function()? waitStopped,
  }) {
    _verifyTunnel = verifyTunnel ?? verifyAndroidTunnel;
    _waitStopped = waitStopped ?? waitAndroidTunnelStopped;
    _v2 =
        clientFactory?.call(_onStatus) ??
        FlutterV2ray(onStatusChanged: _onStatus);
    _init = _v2.initializeV2Ray();
  }

  late final FlutterV2ray _v2;
  late final Future<void> Function() _verifyTunnel;
  late final Future<void> Function() _waitStopped;
  Completer<void>? _connected;
  Future<void>? _stopTask;
  bool _verifying = false, _expectedRunning = false, _nativeStopping = false;
  int _generation = 0;
  late final Future<void> _init;

  VpnStatus _status = VpnStatus.disconnected;
  Duration _uptime = Duration.zero;
  int _down = 0, _up = 0;
  Timer? _timeout;

  @override
  VpnStatus get status => _status;
  @override
  Duration get uptime => _uptime;
  @override
  int get downBps => _down;
  @override
  int get upBps => _up;

  void _set(VpnStatus s) {
    _status = s;
    notifyListeners();
  }

  Duration _parseDuration(String s) {
    final parts = s.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    if (parts.length == 3)
      return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
    if (parts.length == 2)
      return Duration(minutes: parts[0], seconds: parts[1]);
    return Duration.zero;
  }

  void _onStatus(V2RayStatus s) {
    switch (s.state.toUpperCase()) {
      case 'CONNECTED':
        if (!_expectedRunning) return;
        if (_status == VpnStatus.connected) {
          _uptime = _parseDuration(s.duration);
          _down = s.downloadSpeed;
          _up = s.uploadSpeed;
          notifyListeners();
        } else if (!_verifying) {
          _verifying = true;
          final generation = _generation;
          () async {
            try {
              await _verifyTunnel().timeout(const Duration(seconds: 25));
              if (!_expectedRunning || generation != _generation) return;
              _timeout?.cancel();
              _uptime = Duration.zero;
              _set(VpnStatus.connected);
              if (_connected?.isCompleted == false) _connected!.complete();
            } catch (e) {
              if (generation != _generation) return;
              _expectedRunning = false;
              if (_connected?.isCompleted == false)
                _connected!.completeError(e);
              await _v2.stopV2Ray();
              _set(VpnStatus.disconnected);
            } finally {
              if (generation == _generation) _verifying = false;
            }
          }();
        }
      case 'CONNECTING':
        if (_expectedRunning) _set(VpnStatus.connecting);
      default:
        if (!_expectedRunning || _status == VpnStatus.connected || _verifying) {
          _timeout?.cancel();
          _down = 0;
          _up = 0;
          _uptime = Duration.zero;
          if (_expectedRunning && _connected?.isCompleted == false)
            _connected!.completeError(
              StateError('Android-туннель остановился при подключении.'),
            );
          _expectedRunning = false;
          _set(
            _nativeStopping ? VpnStatus.disconnecting : VpnStatus.disconnected,
          );
        }
    }
  }

  String _configuration(ServerNode node) {
    if (node.link.startsWith('xray://')) {
      final payload = node.link.substring(7).split('#').first;
      final raw =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(payload))),
              )
              as Map<String, dynamic>;
      final defaults =
          jsonDecode(
                FlutterV2ray.parseFromURL(
                  'vless://00000000-0000-4000-8000-000000000001@127.0.0.1:443?security=none',
                ).getFullConfiguration(),
              )
              as Map<String, dynamic>;
      final outbounds = (raw['outbounds'] as List)
          .whereType<Map<String, dynamic>>()
          .toList();
      final proxy = outbounds.firstWhere(
        (o) => !['freedom', 'blackhole', 'dns'].contains(o['protocol']),
      );
      outbounds.remove(proxy);
      outbounds.insert(0, proxy);
      defaults['outbounds'] = outbounds;
      if (raw['dns'] != null) defaults['dns'] = raw['dns'];
      if (raw['routing'] != null) defaults['routing'] = raw['routing'];
      return jsonEncode(defaults);
    }
    if (node.link.startsWith('singbox://') ||
        [
          'hysteria2',
          'hy2',
          'tuic',
          'anytls',
          'wireguard',
        ].contains(node.kind)) {
      throw StateError(
        'Этот формат сейчас подключается через sing-box в Windows-версии. Android-ядро Xray его не поддерживает.',
      );
    }
    return FlutterV2ray.parseFromURL(node.link).getFullConfiguration();
  }

  @override
  Future<void> connect(ServerNode node, TuneOptions opts) async {
    if (_nativeStopping || _status != VpnStatus.disconnected)
      throw StateError('Предыдущий туннель ещё не остановлен.');
    if (node.link.isEmpty || !node.supported)
      throw StateError('Сервер не поддерживается Android-ядром.');
    final generation = ++_generation;
    var startRequested = false;
    _set(VpnStatus.connecting);
    try {
      await _init.timeout(const Duration(seconds: 10));
      await _closeNative();
      if (generation != _generation) return;
      _set(VpnStatus.connecting);
      final configuration = _configuration(node);
      if (!await _v2.requestPermission())
        throw StateError('Разрешение на VPN не выдано');
      if (generation != _generation) return;
      _expectedRunning = true;
      _verifying = false;
      _connected = Completer<void>();
      final connected = _connected!.future;
      // Attach the error consumer before platform callbacks can fire.
      final completion = connected.timeout(const Duration(seconds: 30));
      startRequested = true;
      await Future.wait<void>([
        _v2.startV2Ray(
          remark: node.name,
          config: tuneConfig(configuration, opts),
          proxyOnly: false,
          bypassSubnets: null,
          notificationDisconnectButtonName: 'Отключить',
        ),
        completion,
      ], eagerError: true);
    } catch (e) {
      if (generation == _generation) {
        _expectedRunning = false;
        try {
          if (startRequested) await _closeNative();
        } finally {
          _set(VpnStatus.disconnected);
        }
      }
      rethrow;
    }
  }

  Future<void> _closeNative() async {
    if (_stopTask != null) return _stopTask!;
    _nativeStopping = true;
    final task = () async {
      await _v2.stopV2Ray().timeout(
        const Duration(seconds: 5),
        onTimeout: () =>
            throw StateError('Android не ответил на команду остановки BR Tun.'),
      );
      // Actual service, relay, core and Android network state are authoritative.
      // An old broadcast alone must never authorize a replacement tunnel.
      await _waitStopped().timeout(
        const Duration(seconds: 8),
        onTimeout: () =>
            throw StateError('Android не подтвердил закрытие BR Tun.'),
      );
    }();
    _stopTask = task;
    try {
      await task;
    } finally {
      _stopTask = null;
      _nativeStopping = false;
    }
  }

  @override
  Future<void> disconnect() async {
    final generation = ++_generation;
    _expectedRunning = false;
    _verifying = false;
    _timeout?.cancel();
    if (_connected?.isCompleted == false) {
      _connected!.completeError(StateError('Подключение отменено.'));
    }
    _set(VpnStatus.disconnecting);
    // Also clean up a native service left behind by a failed verification.
    try {
      await _closeNative();
    } finally {
      // An error must return control to the user instead of leaving a busy button.
      if (generation == _generation) _set(VpnStatus.disconnected);
    }
  }

  @override
  Future<int?> ping(ServerNode node, Duration timeout) async {
    if (node.link.isEmpty || !node.supported) return null;
    try {
      await _init;
      final cfg = _configuration(node);
      final ms = await _v2
          .getServerDelay(
            config: cfg,
            url: 'https://cp.cloudflare.com/generate_204',
          )
          .timeout(timeout);
      return ms > 0 ? ms : null;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }
}
