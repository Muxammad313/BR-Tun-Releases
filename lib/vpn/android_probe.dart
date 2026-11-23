import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

/// An Xray process alone is not proof that Android has created the TUN route.
Future<void> verifyAndroidTunnel() async {
  const channel = MethodChannel('brtun.android/diagnostics');
  var active = false;
  for (var attempt = 0; attempt < 32; attempt++) {
    final info = await channel.invokeMapMethod<String, dynamic>(
      'vpnDiagnostics',
    );
    if (info?['tunnelExecutable'] != true) {
      throw StateError('Компонент Android-туннеля не установлен. Обнови APK.');
    }
    final failure = info?['error'];
    if (failure == 'vpn_permission_required') {
      throw StateError(
        'Android не выдал разрешение на VPN. Подтверди системный запрос.',
      );
    }
    if (failure == 'proxy_core_start_failed' ||
        failure == 'vpn_establish_failed' ||
        failure == 'tunnel_relay_start_failed' ||
        failure == 'tunnel_relay_exited') {
      throw StateError(
        'Android не запустил передачу трафика через VPN. Код: $failure',
      );
    }
    if (info?['vpnActive'] == true &&
        info?['relayReady'] == true &&
        info?['coreRunning'] == true) {
      active = true;
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  if (!active) throw StateError('Android не включил системный VPN-туннель.');
  // Independent HTTPS endpoints prevent a single blocked connectivity host
  // from rejecting an otherwise working route. The numeric endpoint also
  // distinguishes working TCP from broken device DNS.
  Future<bool> check(String url, int status, {String? marker}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    client.findProxy = (_) => 'DIRECT';
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close();
      if (response.statusCode != status) return false;
      if (marker == null) {
        await response.drain<void>();
        return true;
      }
      final text = await response.transform(const Utf8Decoder()).join();
      return text.contains(marker);
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  final ready = Completer<void>();
  var finished = 0;
  final probes = [
    check('https://www.gstatic.com/generate_204', 204),
    check('https://cp.cloudflare.com/generate_204', 204),
  ];
  for (final probe in probes) {
    probe.timeout(const Duration(seconds: 9), onTimeout: () => false).then((
      ok,
    ) {
      finished++;
      if (ok && !ready.isCompleted) ready.complete();
      if (finished == probes.length && !ready.isCompleted)
        ready.completeError(
          StateError(
            'VPN-туннель создан, но сервер не передаёт интернет-трафик. Попробуй другой сервер.',
          ),
        );
    });
  }
  await ready.future;
}

/// Only BR Tun's service and network belong to this stop operation.
/// A different VPN may remain active and must never keep this barrier waiting.
bool androidTunnelStopped(Map<String, dynamic> state) =>
    state['serviceRunning'] != true &&
    state['vpnActive'] != true &&
    state['relayReady'] != true &&
    state['coreRunning'] != true &&
    state['ownNetworkVisible'] != true;

/// Require a quiet interval after BR Tun is gone, not after every VPN is gone.
Future<void> waitAndroidTunnelStopped() async {
  if (!Platform.isAndroid) return;
  const channel = MethodChannel('brtun.android/diagnostics');
  var quietSamples = 0;
  for (var i = 0; i < 60; i++) {
    final state = await channel
        .invokeMapMethod<String, dynamic>('vpnDiagnostics')
        .timeout(const Duration(seconds: 2));
    if (state != null && androidTunnelStopped(state)) {
      if (++quietSamples >= 5) return;
    } else {
      quietSamples = 0;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('Android не подтвердил закрытие BR Tun. Повтори остановку.');
}
