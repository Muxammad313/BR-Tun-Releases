import 'package:flutter/foundation.dart';

import 'models.dart';

enum VpnStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
  reconnecting,
}

/// Настройки туннеля, которые применяются при подключении.
class TuneOptions {
  const TuneOptions({
    this.mux = false,
    this.fragment = false,
    this.routing = 'global',
    this.dns = 'default',
    this.fragPackets = 'tlshello',
    this.fragLength = '100-200',
    this.fragInterval = '10-20',
    this.noise = false,
    this.noisePacket = '10-20',
    this.noiseDelay = '10-16',
  });
  final bool mux, fragment, noise;
  final String fragPackets; // tlshello | диапазон пакетов, например 1-3
  final String fragLength; // длина фрагмента, байт: "от-до"
  final String fragInterval; // пауза между фрагментами, мс: "от-до"
  final String noisePacket; // размер шумового пакета, байт: "от-до"
  final String noiseDelay; // пауза после шума, мс: "от-до"
  final String routing; // smart | global
  final String dns; // default | cloudflare | google | adguard
}

/// Интерфейс VPN-ядра. На Android работает Xray ([V2RayEngine]),
/// Windows использует локальный прокси; остальные платформы явно отмечены как неподдержанные.
abstract class VpnEngine extends ChangeNotifier {
  VpnStatus get status;
  Duration get uptime;
  int get downBps;
  int get upBps;
  Future<void> connect(ServerNode node, TuneOptions opts);
  Future<void> disconnect();
  Future<int?> ping(ServerNode node, Duration timeout);
}

/// Explicitly unavailable platforms must never show fabricated VPN statistics.
class UnavailableVpnEngine extends VpnEngine {
  @override
  VpnStatus get status => VpnStatus.disconnected;
  @override
  Duration get uptime => Duration.zero;
  @override
  int get downBps => 0;
  @override
  int get upBps => 0;
  @override
  Future<void> connect(ServerNode node, TuneOptions opts) async =>
      throw UnsupportedError('platform_unavailable');
  @override
  Future<void> disconnect() async {}
  @override
  Future<int?> ping(ServerNode node, Duration timeout) async => null;
}
