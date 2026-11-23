/// Приводит строку диапазона вида "100-200" или "50" к безопасному виду.
/// Меняет местами перепутанные границы, обрезает по [lo]..[hi],
/// а при мусоре возвращает [fallback].
String normalizeRange(
  String value, {
  required int lo,
  required int hi,
  required String fallback,
}) {
  final m = RegExp(r'^\s*(\d+)\s*(?:-\s*(\d+))?\s*$').firstMatch(value);
  if (m == null) return fallback;
  var a = int.tryParse(m.group(1)!) ?? lo;
  var b = m.group(2) == null ? a : (int.tryParse(m.group(2)!) ?? a);
  if (a > b) {
    final t = a;
    a = b;
    b = t;
  }
  a = a.clamp(lo, hi).toInt();
  b = b.clamp(lo, hi).toInt();
  return a == b ? '$a' : '$a-$b';
}

/// Какие пакеты фрагментировать: "tlshello" или диапазон номеров пакетов.
String normalizeFragPackets(String value) {
  if (value.trim().toLowerCase() == 'tlshello') return 'tlshello';
  return normalizeRange(value, lo: 1, hi: 100, fallback: 'tlshello');
}

/// Разбирает "a-b" на два числа для ползунков.
(int, int) splitRange(String value, int fallbackA, int fallbackB) {
  final m = RegExp(r'^\s*(\d+)\s*(?:-\s*(\d+))?\s*$').firstMatch(value);
  if (m == null) return (fallbackA, fallbackB);
  final a = int.tryParse(m.group(1)!) ?? fallbackA;
  final b = m.group(2) == null ? a : (int.tryParse(m.group(2)!) ?? a);
  return a <= b ? (a, b) : (b, a);
}
