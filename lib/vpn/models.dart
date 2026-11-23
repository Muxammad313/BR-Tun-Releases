/// Короткий стабильный хеш строки (FNV-1a) — нужен для постоянных id серверов.
String fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Id виртуального сервера «Автовыбор по пингу».
const String autoNodeId = '__auto__';

class ServerNode {
  const ServerNode({
    required this.id,
    required this.name,
    required this.cc,
    this.link = '',
    this.kind = '',
    this.protocol = '',
    this.host = '',
    this.port = 0,
    this.supported = true,
  });

  final String id;
  final String name;
  final String cc; // код страны (NL, DE …), пусто — неизвестно
  final String link; // исходная ссылка (vless://, vmess:// …)
  final String kind; // vless | vmess | trojan | ss | hysteria2 …
  final String protocol; // подпись вида «VLESS / TCP / REALITY»
  final String host;
  final int port;
  final bool supported; // умеет ли ядро этот протокол

  bool get isAuto => id == autoNodeId;

  ServerNode copyWith({String? name}) => ServerNode(
    id: id,
    name: name ?? this.name,
    cc: cc,
    link: link,
    kind: kind,
    protocol: protocol,
    host: host,
    port: port,
    supported: supported,
  );

  static const ServerNode auto = ServerNode(
    id: autoNodeId,
    name: 'auto',
    cc: '',
  );
}

class Subscription {
  Subscription({
    required this.id,
    required this.name,
    required this.url,
    List<ServerNode>? servers,
    this.expires,
    this.usedBytes = 0,
    this.totalBytes = 0,
    this.trafficAvailable,
    this.updateHours = 12,
    this.lastUpdate,
    this.supportUrl = '',
    this.announce = '',
  }) : servers = servers ?? [];

  final String id;
  String name;
  String url;
  List<ServerNode> servers;
  DateTime? expires;
  int usedBytes;
  int totalBytes; // 0 = безлимит только при наличии данных провайдера
  bool? trafficAvailable;
  bool get trafficKnown =>
      trafficAvailable ?? (usedBytes > 0 || totalBytes > 0);
  int updateHours;
  DateTime? lastUpdate;
  String supportUrl;
  String announce;
  bool expanded = true;
  bool loading = false;

  bool get unlimited => totalBytes <= 0;
}

class LogLine {
  LogLine(this.level, this.message, {this.source = 'app'})
    : time = DateTime.now();
  final String level; // info | warn | error
  final String source; // app | core
  final String message;
  final DateTime time;
}
