import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brovpn/main_demo.dart' show showcaseNodes;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'demo includes every catalog city with the correct offline country flag',
    () async {
      final catalog =
          jsonDecode(await rootBundle.loadString('assets/demo/countries.json'))
              as List<dynamic>;
      final nodes = showcaseNodes(catalog);
      expect(catalog.length, greaterThanOrEqualTo(24));
      expect(
        nodes.length,
        catalog.fold<int>(0, (n, c) => n + (c['cities'] as List).length),
      );
      expect(nodes.map((n) => n.id).toSet().length, nodes.length);
      expect(
        nodes.map((n) => n.cc).toSet(),
        catalog.map((c) => (c['id'] as String).toUpperCase()).toSet(),
      );
      for (final node in nodes) {
        expect(node.host.endsWith('.example.invalid'), isTrue);
        expect(node.cc.length, 2);
      }
    },
  );
}
