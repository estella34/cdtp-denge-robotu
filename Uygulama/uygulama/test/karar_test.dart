// Python'daki sanal robotla üretilen izler burada yeniden oynatılır; iki taraf aynı kararı vermeli.
import 'dart:convert';
import 'dart:io';
import 'package:cdtp_robot/cekirdek/karar.dart';
import 'package:cdtp_robot/cekirdek/takip.dart';
import 'package:flutter_test/flutter_test.dart';

V3 v(dynamic x) => [for (final s in x as List) (s as num).toDouble()];

void main() {
  final dosyalar = Directory('test/veri').listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
  test('senaryolar yerinde', () => expect(dosyalar.length, 21));
  for (final f in dosyalar) {
    test(f.uri.pathSegments.last, () {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, yon = j['yon'] as String;
      final k = Karar(Gorev.values.byName(j['gorev'] as String), yon: yon.isEmpty ? Yon.ileri : Yon.values.byName(yon));
      for (final x in (j['iz'] as List).cast<Map<String, dynamic>>()) {
        final t = (x['t'] as num).toDouble();
        if (x.containsKey('egim')) {
          k.telemetri(t, (x['egim'] as num).toDouble(), x['sarj'] as bool?);
        } else {
          final p = x['poz'] as List?;
          final h = k.kare(t, p == null ? null : Poz(v(p[0]), v(p[1]), v(p[2])), {for (final e in ((x['kutu'] ?? const <String, dynamic>{}) as Map<String, dynamic>).entries) int.parse(e.key): v(e.value)});
          expect(h.name, x['h'], reason: 't=$t');
        }
      }
      final s = k.sonuc(), b = j['sonuc'] as Map<String, dynamic>;
      expect(k.bitti || t0Bitti(b), true);
      expect(s.gecti, j['gecti'], reason: s.neden);
      expect(s.neden, b['neden']);
    });
  }
}

/// Bazı senaryolar test bitmeden iz bitince durur ("şarj yok" gibi); onlarda yalnız karar karşılaştırılır.
bool t0Bitti(Map<String, dynamic> b) => b['gecti'] == false;
