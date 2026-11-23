import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:brovpn/core/settings.dart';
import 'package:brovpn/vpn/engine.dart';
import 'package:brovpn/vpn/engine_v2ray.dart';
import 'package:brovpn/vpn/range_util.dart';

String _cfg({String security = 'tls'}) => jsonEncode({
  'outbounds': [
    {
      'tag': 'proxy',
      'protocol': 'vless',
      'settings': {},
      'streamSettings': {'network': 'tcp', 'security': security},
    },
  ],
});

Map<String, dynamic> _fragmentOut(String cfg) {
  final m = jsonDecode(cfg) as Map<String, dynamic>;
  return (m['outbounds'] as List).cast<Map<String, dynamic>>().firstWhere(
    (o) => o['tag'] == 'fragment',
  );
}

void main() {
  group('normalizeRange', () {
    test('меняет местами и обрезает границы', () {
      expect(
        normalizeRange('200-100', lo: 1, hi: 1500, fallback: 'x'),
        '100-200',
      );
      expect(
        normalizeRange('0-9999', lo: 1, hi: 1500, fallback: 'x'),
        '1-1500',
      );
    });
    test('одно число остаётся числом', () {
      expect(normalizeRange('50', lo: 1, hi: 1500, fallback: 'x'), '50');
    });
    test('мусор заменяется запасным значением', () {
      expect(normalizeRange('abc', lo: 1, hi: 10, fallback: '5-6'), '5-6');
      expect(normalizeRange('', lo: 1, hi: 10, fallback: '5-6'), '5-6');
    });
    test('пакеты: tlshello или диапазон', () {
      expect(normalizeFragPackets('TLSHello'), 'tlshello');
      expect(normalizeFragPackets('1-3'), '1-3');
      expect(normalizeFragPackets('что-то'), 'tlshello');
    });
  });

  group('tuneConfig', () {
    test('по умолчанию фрагментация такая же, как раньше', () {
      final out = _fragmentOut(
        tuneConfig(_cfg(), const TuneOptions(fragment: true)),
      );
      final f = (out['settings'] as Map)['fragment'] as Map;
      expect(f['packets'], 'tlshello');
      expect(f['length'], '100-200');
      expect(f['interval'], '10-20');
    });

    test('свои параметры попадают в конфиг', () {
      final out = _fragmentOut(
        tuneConfig(
          _cfg(),
          const TuneOptions(
            fragment: true,
            fragPackets: '1-3',
            fragLength: '50-100',
            fragInterval: '5-8',
          ),
        ),
      );
      final f = (out['settings'] as Map)['fragment'] as Map;
      expect(f['packets'], '1-3');
      expect(f['length'], '50-100');
      expect(f['interval'], '5-8');
    });

    test('неверные значения исправляются, а не ломают конфиг', () {
      final out = _fragmentOut(
        tuneConfig(
          _cfg(),
          const TuneOptions(
            fragment: true,
            fragPackets: 'бред',
            fragLength: '900-10',
            fragInterval: 'x',
          ),
        ),
      );
      final f = (out['settings'] as Map)['fragment'] as Map;
      expect(f['packets'], 'tlshello');
      expect(f['length'], '10-900');
      expect(f['interval'], '10-20');
    });

    test('шумы добавляются и привязываются к исходящему соединению', () {
      final cfg = tuneConfig(_cfg(), const TuneOptions(noise: true));
      final out = _fragmentOut(cfg);
      final settings = out['settings'] as Map;
      expect(settings.containsKey('fragment'), isFalse);
      final noise = (settings['noises'] as List).single as Map;
      expect(noise['type'], 'rand');
      expect(noise['packet'], '10-20');
      expect(noise['delay'], '10-16');
      final proxy =
          ((jsonDecode(cfg) as Map)['outbounds'] as List).first as Map;
      expect(proxy['streamSettings']['sockopt']['dialerProxy'], 'fragment');
    });

    test('без TLS фрагментация не включается', () {
      final cfg = tuneConfig(
        _cfg(security: 'none'),
        const TuneOptions(fragment: true),
      );
      final outs = (jsonDecode(cfg) as Map)['outbounds'] as List;
      expect(outs.any((o) => o is Map && o['tag'] == 'fragment'), isFalse);
    });

    test('при выключенных опциях ничего не добавляется', () {
      final cfg = tuneConfig(_cfg(), const TuneOptions());
      final outs = (jsonDecode(cfg) as Map)['outbounds'] as List;
      expect(outs.any((o) => o is Map && o['tag'] == 'fragment'), isFalse);
    });
  });

  group('SettingsStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('значения по умолчанию совпадают с прежним поведением', () async {
      final s = SettingsStore(await SharedPreferences.getInstance());
      expect(s.fragPackets, 'tlshello');
      expect(s.fragLength, '100-200');
      expect(s.fragInterval, '10-20');
      expect(s.noise, isFalse);
    });

    test('параметры сохраняются и проходят через резервную копию', () async {
      final s = SettingsStore(await SharedPreferences.getInstance());
      s.setFragParams(packets: '1-3', length: '50-100', interval: '5-8');
      s.toggle('noise', true);
      s.setNoiseParams(packet: '20-40', delay: '10-30');
      final backup = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;

      SharedPreferences.setMockInitialValues({});
      final s2 = SettingsStore(await SharedPreferences.getInstance());
      s2.restore(backup);
      expect(s2.fragPackets, '1-3');
      expect(s2.fragLength, '50-100');
      expect(s2.fragInterval, '5-8');
      expect(s2.noise, isTrue);
      expect(s2.noisePacket, '20-40');
      expect(s2.noiseDelay, '10-30');
    });

    test('старая резервная копия без новых полей ничего не ломает', () async {
      final s = SettingsStore(await SharedPreferences.getInstance());
      s.setFragParams(length: '60-90');
      s.restore({'theme': 'dark', 'mux': true});
      expect(s.fragLength, '60-90');
      expect(s.mux, isTrue);
    });

    test('сброс возвращает значения по умолчанию', () async {
      final s = SettingsStore(await SharedPreferences.getInstance());
      s.setFragParams(packets: '1-5', length: '10-20', interval: '1-2');
      s.resetFragParams();
      expect(s.fragPackets, 'tlshello');
      expect(s.fragLength, '100-200');
      expect(s.fragInterval, '10-20');
    });
  });
}
