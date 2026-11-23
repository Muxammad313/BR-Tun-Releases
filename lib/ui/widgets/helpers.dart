import 'package:flutter/material.dart';

String two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${two(d.day)}.${two(d.month)}.${d.year}';

String fmtDateTime(DateTime d) =>
    '${fmtDate(d)} ${two(d.hour)}:${two(d.minute)}';

/// Объём трафика: 0B, 512MB, 392,6GB.
String fmtBytes(int b) {
  if (b <= 0) return '0B';
  const gb = 1073741824;
  const mb = 1048576;
  if (b >= gb) return '${(b / gb).toStringAsFixed(1).replaceAll('.', ',')}GB';
  if (b >= mb) return '${(b / mb).toStringAsFixed(0)}MB';
  return '${(b / 1024).toStringAsFixed(0)}KB';
}

/// Цвет плашки протокола (как в V2Pro).
Color protoColor(String kind, {bool light = false}) => switch (kind) {
  'vless' => light ? const Color(0xFF4B515B) : const Color(0xFFC3C8CF),
  'vmess' => const Color(0xFF2DD4BF),
  'trojan' => const Color(0xFFFBBF24),
  'ss' => const Color(0xFF60A5FA),
  'hysteria2' || 'hy2' => const Color(0xFFFB923C),
  'tuic' => const Color(0xFFF97316),
  'wireguard' => const Color(0xFFA3E635),
  _ => const Color(0xFF94A3B8),
};

/// Скрывает адрес сервера: 1.***.***.9 или e***.com
String maskHost(String h) {
  if (h.isEmpty) return '';
  final ip = RegExp(r'^(\d+)\.\d+\.\d+\.(\d+)$').firstMatch(h);
  if (ip != null) return '${ip.group(1)}.***.***.${ip.group(2)}';
  final parts = h.split('.');
  if (parts.length < 2) return '${h[0]}***';
  return '${h[0]}***.${parts.last}';
}
