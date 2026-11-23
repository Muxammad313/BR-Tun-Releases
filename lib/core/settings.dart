import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vpn/range_util.dart';
import 'theme.dart';

/// Настройки приложения. Сохраняются на устройстве.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._p) {
    themeMode = AppThemeMode.values.firstWhere(
      (m) => m.name == _p.getString('theme'),
      orElse: () => AppThemeMode.dark,
    );
    accentId = _p.getString('accent') ?? 'silver';
    if ((_p.getInt('chromeStyleRevision') ?? 0) < 1) {
      if (accentId == 'violet') {
        accentId = 'silver';
        _p.setString('accent', accentId);
      }
      if (themeMode == AppThemeMode.darkBlue) {
        themeMode = AppThemeMode.dark;
        _p.setString('theme', 'dark');
      }
      _p.setInt('chromeStyleRevision', 1);
    }
    lang = _p.getString('lang') ?? 'auto';
    flat = _p.getBool('flat') ?? false;
    onboarded = _p.getBool('onboarded') ?? false;
    autoUpdate = _p.getBool('autoUpdate') ?? true;
    autoPing = _p.getBool('autoPing') ?? true;
    pingTimeout = _p.getInt('pingTimeout') ?? 6;
    routing = _p.getString('routing') ?? 'global';
    dns = _p.getString('dns') ?? 'default';
    mux = _p.getBool('mux') ?? false;
    fragment = _p.getBool('fragment') ?? false;
    verbose = _p.getBool('verbose') ?? false;
    haptics = _p.getBool('haptics') ?? true;
    fx = _p.getBool('fx') ?? true;
    autoRecover = _p.getBool('autoRecover') ?? false;
    proxyConsent = _p.getBool('proxyConsent') ?? false;
    swipeConnect = _p.getBool('swipeConnect') ?? true;
    noise = _p.getBool('noise') ?? false;
    fragPackets = normalizeFragPackets(
      _p.getString('fragPackets') ?? 'tlshello',
    );
    fragLength = normalizeRange(
      _p.getString('fragLength') ?? '100-200',
      lo: 1,
      hi: 1500,
      fallback: '100-200',
    );
    fragInterval = normalizeRange(
      _p.getString('fragInterval') ?? '10-20',
      lo: 0,
      hi: 1000,
      fallback: '10-20',
    );
    noisePacket = normalizeRange(
      _p.getString('noisePacket') ?? '10-20',
      lo: 1,
      hi: 1500,
      fallback: '10-20',
    );
    noiseDelay = normalizeRange(
      _p.getString('noiseDelay') ?? '10-16',
      lo: 1,
      hi: 1000,
      fallback: '10-16',
    );
  }

  final SharedPreferences _p;
  late AppThemeMode themeMode;
  late String accentId, lang, routing, dns;
  late bool flat,
      onboarded,
      autoUpdate,
      autoPing,
      mux,
      fragment,
      verbose,
      haptics,
      fx,
      autoRecover,
      proxyConsent,
      swipeConnect,
      noise;
  late String fragPackets, fragLength, fragInterval, noisePacket, noiseDelay;
  late int pingTimeout;
  bool pendingAdd = false; // открыть окно добавления сразу после онбординга

  void _save() => notifyListeners();
  void acceptProxy() {
    proxyConsent = true;
    _p.setBool('proxyConsent', true);
    _save();
  }

  void setTheme(AppThemeMode m) {
    themeMode = m;
    _p.setString('theme', m.name);
    _save();
  }

  void setAccent(String id) {
    accentId = id;
    _p.setString('accent', id);
    _save();
  }

  void setLang(String l) {
    lang = l;
    _p.setString('lang', l);
    _save();
  }

  void setRouting(String v) {
    routing = v;
    _p.setString('routing', v);
    _save();
  }

  void setDns(String v) {
    dns = v;
    _p.setString('dns', v);
    _save();
  }

  void setPingTimeout(int v) {
    pingTimeout = v;
    _p.setInt('pingTimeout', v);
    _save();
  }

  /// Параметры фрагментации Xray. Неверные значения исправляются автоматически.
  void setFragParams({String? packets, String? length, String? interval}) {
    if (packets != null) {
      fragPackets = normalizeFragPackets(packets);
      _p.setString('fragPackets', fragPackets);
    }
    if (length != null) {
      fragLength = normalizeRange(
        length,
        lo: 1,
        hi: 1500,
        fallback: fragLength,
      );
      _p.setString('fragLength', fragLength);
    }
    if (interval != null) {
      fragInterval = normalizeRange(
        interval,
        lo: 0,
        hi: 1000,
        fallback: fragInterval,
      );
      _p.setString('fragInterval', fragInterval);
    }
    _save();
  }

  /// Параметры шумов (для UDP-соединений).
  void setNoiseParams({String? packet, String? delay}) {
    if (packet != null) {
      noisePacket = normalizeRange(
        packet,
        lo: 1,
        hi: 1500,
        fallback: noisePacket,
      );
      _p.setString('noisePacket', noisePacket);
    }
    if (delay != null) {
      noiseDelay = normalizeRange(delay, lo: 1, hi: 1000, fallback: noiseDelay);
      _p.setString('noiseDelay', noiseDelay);
    }
    _save();
  }

  /// Возвращает фрагментацию и шумы к значениям по умолчанию (включённость не меняется).
  void resetFragParams() {
    setFragParams(packets: 'tlshello', length: '100-200', interval: '10-20');
    setNoiseParams(packet: '10-20', delay: '10-16');
  }

  void finishOnboarding() {
    onboarded = true;
    _p.setBool('onboarded', true);
    _save();
  }

  bool flag(String key) => switch (key) {
    'flat' => flat,
    'autoUpdate' => autoUpdate,
    'autoPing' => autoPing,
    'mux' => mux,
    'fragment' => fragment,
    'verbose' => verbose,
    'haptics' => haptics,
    'fx' => fx,
    'autoRecover' => autoRecover,
    'swipeConnect' => swipeConnect,
    'noise' => noise,
    _ => false,
  };

  void toggle(String key, bool v) {
    switch (key) {
      case 'flat':
        flat = v;
      case 'autoUpdate':
        autoUpdate = v;
      case 'autoPing':
        autoPing = v;
      case 'mux':
        mux = v;
      case 'fragment':
        fragment = v;
      case 'verbose':
        verbose = v;
      case 'haptics':
        haptics = v;
      case 'fx':
        fx = v;
      case 'autoRecover':
        autoRecover = v;
      case 'swipeConnect':
        swipeConnect = v;
      case 'noise':
        noise = v;
    }
    _p.setBool(key, v);
    _save();
  }

  Map<String, dynamic> toJson() => {
    'theme': themeMode.name,
    'accent': accentId,
    'lang': lang,
    'flat': flat,
    'autoUpdate': autoUpdate,
    'autoPing': autoPing,
    'pingTimeout': pingTimeout,
    'routing': routing,
    'dns': dns,
    'mux': mux,
    'fragment': fragment,
    'verbose': verbose,
    'haptics': haptics,
    'fx': fx,
    'autoRecover': autoRecover,
    'swipeConnect': swipeConnect,
    'noise': noise,
    'fragPackets': fragPackets,
    'fragLength': fragLength,
    'fragInterval': fragInterval,
    'noisePacket': noisePacket,
    'noiseDelay': noiseDelay,
  };

  /// Восстановление из резервной копии (неизвестные поля игнорируются).
  void restore(Map<String, dynamic> m) {
    final t = AppThemeMode.values.where((e) => e.name == m['theme']);
    if (t.isNotEmpty) setTheme(t.first);
    if (m['accent'] is String) setAccent(m['accent'] as String);
    if (m['lang'] is String) setLang(m['lang'] as String);
    if (m['routing'] is String) setRouting(m['routing'] as String);
    if (m['dns'] is String) setDns(m['dns'] as String);
    if (m['pingTimeout'] is int) setPingTimeout(m['pingTimeout'] as int);
    for (final k in const [
      'flat',
      'autoUpdate',
      'autoPing',
      'mux',
      'fragment',
      'verbose',
      'haptics',
      'fx',
      'autoRecover',
      'swipeConnect',
      'noise',
    ]) {
      if (m[k] is bool) toggle(k, m[k] as bool);
    }
    // Копии старых версий этих полей не содержат: тогда значения остаются прежними.
    setFragParams(
      packets: m['fragPackets'] is String ? m['fragPackets'] as String : null,
      length: m['fragLength'] is String ? m['fragLength'] as String : null,
      interval: m['fragInterval'] is String
          ? m['fragInterval'] as String
          : null,
    );
    setNoiseParams(
      packet: m['noisePacket'] is String ? m['noisePacket'] as String : null,
      delay: m['noiseDelay'] is String ? m['noiseDelay'] as String : null,
    );
  }
}
