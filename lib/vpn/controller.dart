import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/settings.dart';
import 'engine.dart';
import 'models.dart';
import 'sub_parser.dart';
import 'sub_service.dart';
import 'local_bridge.dart';
import 'network_history.dart';

/// Состояние VPN для интерфейса: подписки, свои конфиги, выбранный сервер, пинги, журнал.
/// Всё хранится на устройстве — никакого входа и аккаунта.
class VpnController extends ChangeNotifier {
  VpnController({
    required VpnEngine engine,
    required SharedPreferences prefs,
    required SettingsStore settings,
  }) : _engine = engine,
       _p = prefs,
       _settings = settings {
    _engine.addListener(_onEngine);
    _load();
    history.restore(_p.getString('network_history'));
  }

  final VpnEngine _engine;
  final SharedPreferences _p;
  final SettingsStore _settings;
  final history = NetworkHistory();
  Timer? _historySave, _reconnect;
  bool _wantConnected = false;
  int _recoverAttempts = 0, _connectionGeneration = 0;
  int _selectionRevision = 0;
  Future<void> _selectionTask = Future<void>.value();

  void _saveHistorySoon() {
    _historySave ??= Timer(const Duration(seconds: 15), () {
      _historySave = null;
      if (!_disposed) _p.setString('network_history', history.encode());
    });
  }

  void _scheduleRecovery() {
    if (_disposed ||
        !_wantConnected ||
        _picking ||
        !_settings.autoRecover ||
        _recoverAttempts >= 3 ||
        _reconnect != null)
      return;
    final generation = _connectionGeneration;
    _recoverAttempts++;
    _reconnect = Timer(Duration(seconds: 2 * _recoverAttempts), () async {
      _reconnect = null;
      if (_disposed ||
          !_wantConnected ||
          generation != _connectionGeneration ||
          _engine.status != VpnStatus.disconnected)
        return;
      _picking = true;
      notifyListeners();
      try {
        final node = await _bestNode();
        if (!_disposed &&
            _wantConnected &&
            generation == _connectionGeneration &&
            node != null) {
          await _engine.connect(node, _opts);
        }
      } catch (_) {
        /* Retry at most three times; original engine error stays local. */
      } finally {
        _picking = false;
        notifyListeners();
        if (_engine.status == VpnStatus.disconnected) _scheduleRecovery();
      }
    });
  }

  Future<void> disconnect({bool clearJournal = false}) async {
    _wantConnected = false;
    _selectionRevision++;
    _picking = false;
    _switchingServer = false;
    _connectionGeneration++;
    _reconnect?.cancel();
    _reconnect = null;
    await _engine.disconnect();
    if (clearJournal) clearLogs();
  }

  final List<Subscription> subscriptions = [];
  final List<ServerNode> configs =
      []; // конфиги, добавленные вручную / из QR / из файла
  final Set<String> pinned = {};
  final Map<String, int?> pings = {};
  final Set<String> pinging = {};
  final List<LogLine> logs = [];
  ServerNode? selected;
  VpnStatus _last = VpnStatus.disconnected;
  bool _picking = false;
  bool _switchingServer = false;
  bool _disposed = false;
  String? lastError;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  /// История скорости за сеанс (для графика на главной) и общий трафик за сеанс, в байтах.
  final List<double> downHist = [];
  final List<double> upHist = [];
  double sessionDown = 0, sessionUp = 0;
  DateTime? _lastSample;

  // ---------- состояние ядра ----------

  void _onEngine() {
    final now = _engine.status;
    if (now != _last) {
      if (now == VpnStatus.connected) {
        downHist.clear();
        upHist.clear();
        sessionDown = 0;
        sessionUp = 0;
        _lastSample = DateTime.now();
        log('Подключено');
      }
      if (now == VpnStatus.disconnected && _last != VpnStatus.disconnected)
        log('Отключено');
      _last = now;
      if (now == VpnStatus.disconnected) _scheduleRecovery();
    }
    if (now == VpnStatus.connected) {
      final t = DateTime.now();
      final elapsed = _lastSample == null
          ? 0.0
          : t.difference(_lastSample!).inMilliseconds / 1000;
      if (elapsed >= .9) {
        _lastSample = t;
        downHist.add(_engine.downBps.toDouble());
        upHist.add(_engine.upBps.toDouble());
        // Suspend/resume gaps are not assumed to have constant traffic.
        final measured = elapsed.clamp(0.0, 5.0);
        sessionDown += _engine.downBps * measured;
        sessionUp += _engine.upBps * measured;
        history.recordTraffic(
          _engine.downBps * measured,
          _engine.upBps * measured,
        );
        _saveHistorySoon();
        if (uptime.inSeconds >= 30) _recoverAttempts = 0;
        if (downHist.length > 60) {
          downHist.removeAt(0);
          upHist.removeAt(0);
        }
      }
    }
    notifyListeners();
  }

  VpnStatus get status {
    if (_switchingServer) return VpnStatus.reconnecting;
    if (_picking && _engine.status != VpnStatus.disconnecting) {
      return VpnStatus.connecting;
    }
    return _engine.status;
  }
  Duration get uptime => _engine.uptime;
  int get downBps => _engine.downBps;
  int get upBps => _engine.upBps;
  bool get busy =>
      status == VpnStatus.connecting ||
      status == VpnStatus.disconnecting ||
      status == VpnStatus.reconnecting;

  // ---------- хранение ----------

  List<ServerNode> get allNodes => [
    for (final s in subscriptions) ...s.servers,
    ...configs,
  ];
  List<ServerNode> get pinnedNodes =>
      allNodes.where((n) => pinned.contains(n.id)).toList();
  bool get hasAnything => subscriptions.isNotEmpty || configs.isNotEmpty;

  void _load() {
    final raw = _p.getString('data');
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      for (final s in (m['subs'] as List? ?? [])) {
        final j = s as Map<String, dynamic>;
        final sub = Subscription(
          id: '${j['id']}',
          name: '${j['name']}',
          url: '${j['url']}',
          expires: j['expires'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(j['expires'] as int),
          usedBytes: (j['used'] as int?) ?? 0,
          totalBytes: (j['total'] as int?) ?? 0,
          trafficAvailable: j['traffic_known'] as bool?,
          updateHours: (j['hours'] as int?) ?? 12,
          lastUpdate: j['last'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(j['last'] as int),
          supportUrl: '${j['support'] ?? ''}',
          announce: '${j['announce'] ?? ''}',
        );
        sub.expanded = (j['open'] as bool?) ?? true;
        for (final n in (j['servers'] as List? ?? [])) {
          final node = parseLink('${n['link']}', name: n['name'] as String?);
          if (node != null && !isSubscriptionPlaceholder(node))
            sub.servers.add(node);
        }
        subscriptions.add(sub);
      }
      for (final n in (m['configs'] as List? ?? [])) {
        final node = parseLink('${n['link']}', name: n['name'] as String?);
        if (node != null) configs.add(node);
      }
      pinned.addAll(((m['pinned'] as List?) ?? []).map((e) => '$e'));
      final sel = m['selected'] as String?;
      if (sel == autoNodeId) {
        selected = ServerNode.auto;
      } else {
        for (final n in allNodes) {
          if (n.id == sel) selected = n;
        }
      }
    } catch (e) {
      log('Не удалось прочитать сохранённые данные: $e', level: 'warn');
    }
    selected ??= hasAnything ? ServerNode.auto : null;
  }

  Map<String, dynamic> _dump() => {
    'subs': [
      for (final s in subscriptions)
        {
          'id': s.id,
          'name': s.name,
          'url': s.url,
          'used': s.usedBytes,
          'total': s.totalBytes,
          'traffic_known': s.trafficAvailable,
          'hours': s.updateHours,
          'support': s.supportUrl,
          'announce': s.announce,
          'open': s.expanded,
          'expires': s.expires?.millisecondsSinceEpoch,
          'last': s.lastUpdate?.millisecondsSinceEpoch,
          'servers': [
            for (final n in s.servers) {'link': n.link, 'name': n.name},
          ],
        },
    ],
    'configs': [
      for (final n in configs) {'link': n.link, 'name': n.name},
    ],
    'pinned': pinned.toList(),
    'selected': selected?.id,
  };

  Future<void> _save() => _p.setString('data', jsonEncode(_dump()));

  String exportBackup() => jsonEncode({
    'app': 'brtun',
    'v': 1,
    'data': _dump(),
    'settings': _settings.toJson(),
  });

  /// Восстановление из резервной копии. Бросает [SubException], если текст не похож на копию.
  Future<void> importBackup(String text) async {
    try {
      final m = jsonDecode(text.trim()) as Map<String, dynamic>;
      if (m['app'] != 'brtun' ||
          m['v'] != 1 ||
          m['data'] is! Map<String, dynamic>)
        throw const SubException('unrecognized');
      final data = m['data'] as Map<String, dynamic>;
      if (data['subs'] is! List ||
          data['configs'] is! List ||
          data['pinned'] is! List)
        throw const SubException('unrecognized');
      for (final entry in data['subs'] as List) {
        if (entry is! Map ||
            entry['id'] is! String ||
            entry['name'] is! String ||
            entry['url'] is! String ||
            entry['servers'] is! List)
          throw const SubException('unrecognized');
        for (final n in entry['servers'] as List) {
          if (n is! Map ||
              n['link'] is! String ||
              parseLink(n['link'] as String) == null)
            throw const SubException('unrecognized');
        }
      }
      for (final n in data['configs'] as List) {
        if (n is! Map ||
            n['link'] is! String ||
            parseLink(n['link'] as String) == null)
          throw const SubException('unrecognized');
      }
      await _p.setString('data', jsonEncode(data));
      subscriptions.clear();
      configs.clear();
      pinned.clear();
      selected = null;
      _load();
      final st = m['settings'];
      if (st is Map<String, dynamic>) _settings.restore(st);
      log('Данные восстановлены из резервной копии');
      notifyListeners();
    } on SubException {
      rethrow;
    } catch (_) {
      throw const SubException('unrecognized');
    }
  }

  // ---------- журнал ----------

  void log(String message, {String level = 'info', String source = 'app'}) {
    logs.add(LogLine(level, message, source: source));
    if (logs.length > 500) logs.removeAt(0);
    notifyListeners();
  }

  void clearLogs() {
    logs.clear();
    notifyListeners();
  }

  // ---------- выбор и закрепление ----------

  Future<void> select(ServerNode node) async {
    if (selected?.id == node.id) return;
    final reconnect = _wantConnected;
    final revision = ++_selectionRevision;
    selected = node;
    _save();
    if (!reconnect) {
      notifyListeners();
      return;
    }
    _connectionGeneration++;
    _reconnect?.cancel();
    _reconnect = null;
    _picking = true;
    _switchingServer = true;
    lastError = null;
    notifyListeners();
    _selectionTask = _selectionTask.then((_) async {
      if (_disposed || revision != _selectionRevision || !_wantConnected)
        return;
      try {
        log('Переключение сервера: отключение текущего туннеля');
        await _engine.disconnect();
        if (_disposed || revision != _selectionRevision || !_wantConnected)
          return;
        final target = node.isAuto ? await _bestNode() : node;
        if (_disposed ||
            revision != _selectionRevision ||
            !_wantConnected ||
            target == null)
          return;
        log('Подключение к «${target.name}»');
        await _engine.connect(target, _opts);
      } catch (e) {
        if (revision == _selectionRevision && _wantConnected) {
          lastError = 'Не удалось переключить сервер: $e';
          log(lastError!, level: 'error');
        }
      } finally {
        if (revision == _selectionRevision) {
          _picking = false;
          _switchingServer = false;
          notifyListeners();
        }
      }
    });
    await _selectionTask;
  }

  bool isPinned(ServerNode n) => pinned.contains(n.id);

  void togglePin(ServerNode n) {
    if (!pinned.remove(n.id)) pinned.add(n.id);
    _save();
    notifyListeners();
  }

  void toggleExpanded(Subscription s) {
    s.expanded = !s.expanded;
    _save();
    notifyListeners();
  }

  void setAllExpanded(bool v) {
    for (final s in subscriptions) {
      s.expanded = v;
    }
    _save();
    notifyListeners();
  }

  // ---------- добавление ----------

  /// Добавляет подписку (ссылка http/https) или конфиги (vless://, vmess:// …).
  /// Возвращает число добавленных серверов. Бросает [SubException].
  Future<int> addInput(String input, {String? name}) async {
    final t = normalizeSubscriptionUrl(input);
    final custom = (name ?? '').trim();
    final kind = detectInput(t);
    switch (kind) {
      case InputKind.empty:
        throw const SubException('empty');
      case InputKind.unknown:
        throw const SubException('unrecognized');
      case InputKind.subscription:
        if (subscriptions.any((s) => s.url == t))
          throw const SubException('dup');
        final res = await fetchSubscription(t);
        final sub = Subscription(
          id: fnv(t),
          name: custom.isNotEmpty ? custom : (res.title ?? Uri.parse(t).host),
          url: t,
        );
        _apply(sub, res);
        subscriptions.add(sub);
        selected ??= ServerNode.auto;
        log('Добавлена подписка «${sub.name}»: серверов ${sub.servers.length}');
        await _save();
        notifyListeners();
        return sub.servers.length;
      case InputKind.config:
      case InputKind.configs:
        final links = extractLinks(t);
        var added = 0;
        for (final l in links) {
          final node = parseLink(
            l,
            name: links.length == 1 && custom.isNotEmpty ? custom : null,
          );
          if (node != null && !configs.any((c) => c.id == node.id)) {
            configs.add(node);
            added++;
          }
        }
        if (added == 0) throw const SubException('dup');
        selected ??= ServerNode.auto;
        log('Добавлено конфигов: $added');
        await _save();
        notifyListeners();
        return added;
    }
  }

  /// Ссылки вида brotun://add/<ссылка-подписки> (из бота, с сайта, из QR).
  Future<int> handleDeepLink(Uri uri) async {
    var payload = uri.queryParameters['url'] ?? '';
    if (payload.isEmpty) {
      final s = uri.toString();
      final idx = s.indexOf('/add/');
      if (idx < 0) throw const SubException('unrecognized');
      payload = s.substring(idx + 5);
    }
    try {
      payload = Uri.decodeComponent(payload);
    } catch (_) {}
    return addInput(payload);
  }

  void _apply(Subscription sub, SubFetch r) {
    sub.servers = r.servers;
    sub.usedBytes = r.used;
    sub.totalBytes = r.total;
    sub.trafficAvailable = r.trafficAvailable;
    sub.expires = r.expire;
    if (r.updateHours != null && r.updateHours! > 0)
      sub.updateHours = r.updateHours!;
    if (r.support.isNotEmpty) sub.supportUrl = r.support;
    sub.announce = r.announce;
    sub.lastUpdate = DateTime.now();
    _fixSelection();
  }

  // ---------- обновление и удаление ----------

  Future<bool> refresh(Subscription sub) async {
    if (sub.loading) return true;
    sub.loading = true;
    notifyListeners();
    try {
      final res = await fetchSubscription(sub.url);
      _apply(sub, res);
      log('Подписка «${sub.name}» обновлена: серверов ${sub.servers.length}');
      await _save();
      return true;
    } catch (e) {
      log('Не удалось обновить «${sub.name}»: $e', level: 'error');
      return false;
    } finally {
      sub.loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    for (final s in List.of(subscriptions)) {
      await refresh(s);
    }
  }

  /// При запуске: обновляет подписки, у которых вышел срок автообновления, и проверяет пинг.
  Future<void> onAppStart() async {
    if (_settings.autoUpdate) {
      for (final s in List.of(subscriptions)) {
        final last = s.lastUpdate;
        if (last == null ||
            DateTime.now().difference(last) > Duration(hours: s.updateHours)) {
          await refresh(s);
        }
      }
    }
    if (_settings.autoPing && allNodes.isNotEmpty) await pingMany(allNodes);
  }

  Future<void> rename(Subscription s, String name, String url) async {
    s.name = name.trim().isEmpty ? s.name : name.trim();
    final u = url.trim();
    final changed = u.isNotEmpty && u != s.url;
    if (changed) s.url = u;
    await _save();
    notifyListeners();
    if (changed) await refresh(s);
  }

  void removeSubscription(Subscription s) {
    for (final n in s.servers) {
      pinned.remove(n.id);
      pings.remove(n.id);
    }
    subscriptions.remove(s);
    _fixSelection();
    log('Подписка «${s.name}» удалена');
    _save();
    notifyListeners();
  }

  Future<void> updateConfig(ServerNode previous, String input) async {
    final links = extractLinks(input);
    final replacement = links.length == 1 ? parseLink(links.single) : null;
    final index = configs.indexWhere((node) => node.id == previous.id);
    if (replacement == null || index < 0)
      throw const SubException('unrecognized');
    if (allNodes.any(
      (node) => node.id == replacement.id && node.id != previous.id,
    ))
      throw const SubException('dup');
    configs[index] = replacement;
    if (pinned.remove(previous.id)) pinned.add(replacement.id);
    if (selected?.id == previous.id) await select(replacement);
    await _save();
    notifyListeners();
  }

  void removeConfig(ServerNode n) {
    configs.removeWhere((c) => c.id == n.id);
    pinned.remove(n.id);
    pings.remove(n.id);
    _fixSelection();
    _save();
    notifyListeners();
  }

  void _fixSelection() {
    if (!hasAnything) {
      selected = null;
      return;
    }
    if (selected != null &&
        !selected!.isAuto &&
        !allNodes.any((n) => n.id == selected!.id))
      selected = ServerNode.auto;
  }

  // ---------- пинг ----------

  Future<void> pingMany(Iterable<ServerNode> nodes) async {
    final queue = nodes.toList();
    final parallel = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? 1
        : 6;
    for (var i = 0; i < queue.length; i += parallel) {
      await Future.wait(queue.skip(i).take(parallel).map(_pingOne));
      if (_disposed) return;
    }
  }

  Future<void> pingSub(Subscription s) => pingMany(s.servers);

  Future<void> _pingOne(ServerNode n) async {
    if (pinging.contains(n.id)) return;
    pinging.add(n.id);
    notifyListeners();
    final t = Duration(seconds: _settings.pingTimeout);
    int? ms;
    try {
      ms = await _engine
          .ping(n, t)
          .timeout(t + const Duration(seconds: 2), onTimeout: () => null);
    } catch (_) {
      ms = null;
    }
    pings[n.id] = ms;
    if (!_disposed) {
      history.recordPing(n.id, ms);
      _saveHistorySoon();
    }
    pinging.remove(n.id);
    if (_settings.verbose)
      log('Пинг «${n.name}»: ${ms == null ? 'нет ответа' : '$ms мс'}');
    notifyListeners();
  }

  /// Внешний IP и страна (через туннель, если он включён).
  Future<IpInfo?> ipInfo() async {
    try {
      if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
        final d = await LocalBridge.call('/api/local/ip', {});
        return IpInfo(
          ip: '${d['ip'] ?? ''}',
          country: '${d['country'] ?? ''}',
          cc: '${d['cc'] ?? ''}',
          city: '${d['city'] ?? ''}',
          isp: '${d['isp'] ?? ''}',
          route: '${d['route'] ?? ''}',
        );
      }
      final r = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (m['success'] == false) return null;
      return IpInfo(
        ip: '${m['ip'] ?? ''}',
        country: '${m['country'] ?? ''}',
        cc: '${m['country_code'] ?? ''}',
        city: '${m['city'] ?? ''}',
        isp:
            '${(m['connection'] is Map ? (m['connection'] as Map)['isp'] : '') ?? ''}',
      );
    } catch (_) {
      return null;
    }
  }

  // ---------- подключение ----------

  TuneOptions get _opts => TuneOptions(
    mux: _settings.mux,
    fragment: _settings.fragment,
    routing: _settings.routing,
    dns: _settings.dns,
    fragPackets: _settings.fragPackets,
    fragLength: _settings.fragLength,
    fragInterval: _settings.fragInterval,
    noise: _settings.noise,
    noisePacket: _settings.noisePacket,
    noiseDelay: _settings.noiseDelay,
  );

  Future<ServerNode?> _bestNode() async {
    final candidates = allNodes
        .where((n) => n.supported && n.link.isNotEmpty)
        .toList();
    if (candidates.isEmpty) return null;
    await pingMany(candidates);
    ServerNode? best;
    double? bestScore;
    for (final n in candidates) {
      final ms = pings[n.id];
      final score = history.summary(n.id).score ?? ms?.toDouble();
      if (ms != null &&
          score != null &&
          (bestScore == null || score < bestScore)) {
        best = n;
        bestScore = score;
      }
    }
    if (best == null) {
      log('Ни один сервер не ответил на пинг, пробуем первый', level: 'warn');
      return candidates.first;
    }
    log('Автовыбор: «${best.name}»');
    return best;
  }

  Future<void> toggle() async {
    if (busy) return;
    lastError = null;
    if (status == VpnStatus.connected) {
      try {
        await disconnect();
      } catch (e) {
        lastError = 'Не удалось отключиться: $e';
        log(lastError!, level: 'error');
      }
      return;
    }
    var node = selected;
    if (node == null) {
      log('Сервер не выбран', level: 'warn');
      return;
    }
    if (node.isAuto) {
      _picking = true;
      notifyListeners();
      try {
        node = await _bestNode();
      } finally {
        _picking = false;
        notifyListeners();
      }
      if (node == null) {
        lastError =
            'В подписке нет доступных серверов. Обнови её или проверь ссылку.';
        log(lastError!, level: 'error');
        return;
      }
    }
    log('Подключение к «${node.name}»');
    _wantConnected = true;
    final generation = ++_connectionGeneration;
    _recoverAttempts = 0;
    _picking = true;
    notifyListeners();
    try {
      await _engine.connect(node, _opts);
    } catch (e) {
      if (generation == _connectionGeneration && _wantConnected) {
        lastError = 'Не удалось подключиться: $e';
        log(lastError!, level: 'error');
      }
    } finally {
      if (generation == _connectionGeneration) {
        _picking = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnect?.cancel();
    _historySave?.cancel();
    _p.setString('network_history', history.encode());
    _engine.removeListener(_onEngine);
    _engine.dispose();
    super.dispose();
  }
}

class IpInfo {
  const IpInfo({
    required this.ip,
    required this.country,
    required this.cc,
    required this.city,
    required this.isp,
    this.route = '',
  });
  final String ip, country, cc, city, isp, route;
}
