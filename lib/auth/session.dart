import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../vpn/controller.dart';

/// Вход в аккаунт (через код из бота), профиль и список серверов.
class SessionStore extends ChangeNotifier {
  SessionStore(this._p, this._vpn);

  /// Адрес сервера можно зашить при сборке: flutter build ... --dart-define=API_BASE=https://ваш-домен
  static const String defaultBase = String.fromEnvironment('API_BASE');

  final SharedPreferences _p;
  final VpnController _vpn;

  String baseUrl = '';
  String? token;
  Profile? profile;
  bool demo = false;
  bool busy = false;
  bool ready = false;

  bool get loggedIn => demo || (token != null && token!.isNotEmpty);

  String get platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      _ => 'web',
    };
  }

  ApiClient get _api => ApiClient(baseUrl, token: token);

  /// Вызывается при запуске: подхватывает сохранённый вход.
  Future<void> restore() async {
    baseUrl = _p.getString('baseUrl') ?? defaultBase;
    token = _p.getString('token');
    ready = true;
    notifyListeners();
    // Обновление данных идёт в фоне, чтобы приложение открывалось сразу.
    if (loggedIn) unawaited(refresh(silent: true));
  }

  /// Вход по коду. Бросает [ApiException], если код неверный или сервер недоступен.
  Future<void> login(String url, String code) async {
    busy = true;
    notifyListeners();
    try {
      final api = ApiClient(url);
      final (t, prof) = await api.login(code.trim(), platform: platform);
      baseUrl = api.baseUrl;
      token = t;
      await _p.setString('baseUrl', baseUrl);
      await _p.setString('token', t);
      profile = prof;
      demo = false;
      _vpn.log('Вход выполнен');
      await refresh(silent: true);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Обновляет профиль и серверы. При устаревшем токене выходит из аккаунта.
  Future<void> refresh({bool silent = false}) async {
    if (demo || token == null) return;
    try {
      final api = _api;
      final prof = await api.me();
      final servers = await api.servers();
      profile = prof;
      for (final server in servers) {
        if (server.link.isNotEmpty &&
            !_vpn.allNodes.any((n) => n.link == server.link))
          await _vpn.addInput(server.link);
      }
    } on ApiException catch (e) {
      if (e.unauthorized) {
        await _clear();
      } else {
        _vpn.log('Не удалось обновить данные: ${e.code}', level: 'warn');
        if (!silent) rethrow;
      }
    } finally {
      notifyListeners();
    }
  }

  void startDemo() {
    demo = true;
    _vpn.log('Демонстрационное подключение отключено: добавь свою подписку.');
    notifyListeners();
  }

  Future<void> logout() async {
    if (token != null && !demo) {
      try {
        await _api.logout();
      } catch (_) {}
    }
    await _clear();
    notifyListeners();
  }

  Future<void> _clear() async {
    token = null;
    profile = null;
    demo = false;
    await _p.remove('token');
    // Subscription data belongs to the local device, not an account.
  }
}
