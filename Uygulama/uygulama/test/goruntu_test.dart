// Python'un çizdiği görüntülerde kareler bulunuyor mu, konum gerçeğe yakın mı?
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as m;
import 'dart:typed_data';
import 'package:cdtp_robot/cekirdek/takip.dart';
import 'package:cdtp_robot/kamera/isaret.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv.dart' as cv;

void main() {
  final b = jsonDecode(File('test/goruntu/beklenen.json').readAsStringSync()) as Map<String, dynamic>;
  V3 v(dynamic x) => [for (final s in x as List) (s as num).toDouble()];
  double aci(V3 x, V3 y) => m.acos(nokta(x, y).clamp(-1.0, 1.0)) * 180 / m.pi;
  Bulunan bul(KareIsleyici i, String ad) {
    final im = cv.imread('test/goruntu/$ad.png', flags: cv.IMREAD_GRAYSCALE);
    return i.isle((1.0, TransferableTypedData.fromList([im.data]), im.cols, im.rows, im.cols, 1500 / 1920));
  }

  test('yüzlerce kare art arda işlenir, çökmez', () {
    final im = cv.imread('test/goruntu/yakin.png', flags: cv.IMREAD_GRAYSCALE), y = Uint8List.fromList(im.data), i = KareIsleyici();
    final s = Stopwatch()..start();
    for (var n = 0; n < 400; n++) {
      final cop = [for (var c = 0; c < 2000; c++) List.filled(50, c)]; // çöp toplayıcıyı çalıştır
      expect(cop.length, 2000);
      expect(i.isle((n / 30, TransferableTypedData.fromList([y]), im.cols, im.rows, im.cols, 1500 / 1920)).poz, isNotNull);
    }
    // ignore: avoid_print
    print('kare başına ${s.elapsedMilliseconds / 400} ms');
  });
  for (final ad in b.keys) {
    test(ad, () {
      final j = b[ad] as Map<String, dynamic>;
      final i = KareIsleyici();
      if (ad == 'capraz') bul(i, 'iki'); // telefon aynı yerdeyken önce iki kare görülmüş olsun
      final s = bul(i, ad);
      expect(s.kareler.keys, containsAll(j['nolar'] as List));
      final p = s.poz!, hata = boy(topla(p.yer, v(j['gercekYer']), -1));
      printOnFailure('yer hatası $hata mm, yön ${aci(p.on, v(j['gercekOn']))}°, dik ${aci(p.yukari, v(j['gercekYukari']))}°');
      // Tek görüntüde uzaklık %5'e kadar şaşabilir (uygulama 1 saniyelik ortancayı kullanır); yana kayma çok daha küçük olmalı.
      final g = v(j['gercekYer']);
      expect(hata, lessThan(boy(g) * .05));
      expect(boy([p.yer[0] - g[0], p.yer[1] - g[1], 0]), lessThan(20));
      expect(aci(p.on, v(j['gercekOn'])), lessThan(15));
      expect(aci(p.yukari, v(j['gercekYukari'])), lessThan(15));
      if (j['kutu'] == true) expect(s.kutu, isNotEmpty);
      const gercek = <int, V3>{10: [24, 66, 112], 11: [-24, 66, 112], 12: [0, 90, 112]};
      for (final e in s.kutu.entries) {
        expect(boy(topla(e.value, gercek[e.key]!, -1)), lessThan(40), reason: 'etiket ${e.key}: ${e.value}');
      }
    });
  }
}
