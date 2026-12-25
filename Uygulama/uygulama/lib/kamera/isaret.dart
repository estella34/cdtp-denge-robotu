/// Kamera karesindeki ArUco karelerini bulur, robotun yerini hesaplar. Ekran takılmasın diye ayrı isolate'te çalışır.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui' show Offset;
import 'package:camera/camera.dart';
import 'package:opencv_dart/opencv.dart' as cv;
import '../cekirdek/takip.dart';

/// Karelerin robottaki yeri: merkez, dışarı bakan yön, renkli karenin kenarı (mm). prototip/robot_isaret.py ile aynı.
/// Eksenler: X sağ, Y ön, Z yukarı; sıfır noktası teker milinin ortası.
/// Hepsi robotta ölçüldü (2026-12-22). Z = yerden yükseklik - 32,5 (teker yarıçapı).
const robotKareleri = <int, (V3, V3, double)>{
  0: ([0, 40, 207.5], [0, 1, 0], 45),
  1: ([70, -10, 62.5], [1, 0, 0], 55),
  2: ([0, -55, 52.5], [0, -1, 0], 50),
  3: ([-70, -10, 62.5], [-1, 0, 0], 55),
};
/// İlaç kutusunun etiketleri: sağ, sol, ön.
const kutuEtiketleri = {10, 11, 12};
const istasyonNo = 20;

List<V3> koseler((V3, V3, double) k) {
  final (o, n, s) = k;
  const z = <double>[0, 0, 1];
  final r = capraz([-n[0], -n[1], -n[2]], z), h = s / 2;
  V3 p(double a, double b) => topla(topla(o, r, a * h), z, b * h);
  return [p(-1, 1), p(1, 1), p(1, -1), p(-1, -1)]; // sol üst, sağ üst, sağ alt, sol alt
}

class Bulunan {
  const Bulunan(this.t, this.poz, this.kutu, this.kareler, this.genislik, this.yukseklik);
  final double t;
  final Poz? poz;
  final Map<int, V3> kutu; // etiketlerin robota göre yeri
  final Map<int, List<Offset>> kareler; // görüntü pikseli
  final int genislik, yukseklik;
}

typedef Kare = (double t, TransferableTypedData y, int w, int h, int satir, double odak);

class KareBulucu {
  KareBulucu._(this._gonder, this._isolate, this._al);
  final SendPort _gonder;
  final Isolate _isolate;
  final ReceivePort _al;
  final _cikis = StreamController<Bulunan>.broadcast();
  bool _mesgul = false;
  int _ustUste = 0; // art arda işlenemeyen kare
  Stream<Bulunan> get sonuclar => _cikis.stream;

  static Future<KareBulucu> ac() async {
    final al = ReceivePort(), hazir = Completer<SendPort>();
    KareBulucu? b;
    al.listen((x) {
      if (x is SendPort) {
        hazir.complete(x);
      } else {
        final k = b;
        if (k == null) return;
        k._mesgul = false;
        if (x is Bulunan) {
          k._ustUste = 0;
          k._cikis.add(x);
        } else if (++k._ustUste == 20) {
          k._cikis.addError(StateError('Görüntü işlenemiyor: $x'));
        }
      }
    });
    final i = await Isolate.spawn(_calis, al.sendPort);
    return b = KareBulucu._(await hazir.future, i, al);
  }

  /// Önceki kare bitmediyse yenisi atlanır; gecikme birikmez.
  /// [odak]: odak uzaklığı / görüntü genişliği.
  void ver(CameraImage g, double t, double odak) {
    if (_mesgul) return;
    _mesgul = true;
    final p = g.planes.first; // YUV: ilk düzlem parlaklık
    final Kare i = (t, TransferableTypedData.fromList([p.bytes]), g.width, g.height, p.bytesPerRow, odak);
    _gonder.send(i);
  }

  void kapat() {
    _isolate.kill(priority: Isolate.immediate);
    _al.close();
    _cikis.close();
  }
}

void _calis(SendPort geri) {
  final al = ReceivePort();
  geri.send(al.sendPort);
  final isleyici = KareIsleyici();
  al.listen((x) {
    try {
      geri.send(isleyici.isle(x as Kare));
    } catch (e) {
      geri.send('$e'); // tek bozuk kare testi durdurmasın
    }
  });
}

class KareIsleyici {
  // cornerRefinementMethod 1: köşeyi pikselden ince bul
  final _bulucu = cv.ArucoDetector.create(
      cv.ArucoDictionary.predefined(cv.PredefinedDictionaryType.DICT_4X4_50), cv.ArucoDetectorParameters.empty()..cornerRefinementMethod = 1);

  /// Telefona göre "yukarı". Telefon sabit durduğu için kesin karelerden öğrenilir, tek kareli görüntülerde kullanılır.
  V3? _dik;

  Bulunan isle(Kare x) {
    final (t, veri, w, h, satir, odak) = x;
    var y = veri.materialize().asUint8List();
    if (satir != w) {
      final d = Uint8List(w * h);
      for (var r = 0; r < h; r++) {
        d.setRange(r * w, (r + 1) * w, y, r * satir);
      }
      y = d;
    } else if (y.length != w * h) {
      y = Uint8List.sublistView(y, 0, w * h);
    }
    final im = cv.Mat.fromList(h, w, cv.MatType.CV_8UC1, y);
    final (kose, no, red) = _bulucu.detectMarkers(im);
    final bulunan = <int, List<Offset>>{};
    // kose[i] üzerinde for ile gezilmez: paket (dartcv4 2.3.3) o sırada bellek temizlenirse çöküyor. Önce kopyalanır.
    final koseler = kose.copyToList();
    for (var i = 0; i < no.length; i++) {
      bulunan[no[i]] = [for (final p in koseler[i]) Offset(p.x, p.y)];
    }
    im.dispose();
    kose.dispose();
    no.dispose();
    red.dispose();
    final f = odak * m.max(w, h);
    final r = _coz(bulunan, robotKareleri, f, w, h);
    if (r != null && r.kesin) {
      final o = _dik;
      _dik = o == null ? r.yukari : birim(topla([for (final c in o) c * .95], r.yukari, .05));
    }
    final kutu = <int, V3>{};
    if (r != null) {
      // Küçük etiketin görüntüdeki yeri iyi, uzaklığı kötü ölçülür (2 metrede 12 cm şaşabiliyor). Uzaklık robottan alınır:
      // kutu tepsinin üstünde, robotun önünde kabul edilir. Düşen kutu görüntüde yine yerinden oynamış görünür.
      final tepsi = topla(_carp(r.r, const [0, 66, 90]), r.t);
      for (final no in kutuEtiketleri) {
        final k = bulunan[no];
        if (k == null) continue;
        final o = (k[0] + k[1] + k[2] + k[3]) / 4, bakis = birim([(o.dx - w / 2) / f, (o.dy - h / 2) / f, 1]);
        final uzak = nokta(bakis, tepsi), d = topla([for (final c in bakis) c * uzak], r.t, -1);
        kutu[no] = [for (var c = 0; c < 3; c++) r.r[c] * d[0] + r.r[3 + c] * d[1] + r.r[6 + c] * d[2]];
      }
    }
    return Bulunan(t, r == null ? null : Poz(r.t, r.on, r.yukari), kutu, bulunan, w, h);
  }

  _Cozum? _coz(Map<int, List<Offset>> b, Map<int, (V3, V3, double)> tanim, double f, int w, int h) {
    final o = <double>[], g = <double>[];
    for (final MapEntry(:key, :value) in b.entries) {
      final k = tanim[key];
      if (k == null) continue;
      for (final (i, p) in koseler(k).indexed) {
        o.addAll(p);
        g.addAll([value[i].dx, value[i].dy]);
      }
    }
    if (o.isEmpty) return null;
    final n = o.length ~/ 3;
    final om = cv.Mat.fromList(n, 3, cv.MatType.CV_64FC1, o), gm = cv.Mat.fromList(n, 2, cv.MatType.CV_64FC1, g);
    final km = cv.Mat.fromList(3, 3, cv.MatType.CV_64FC1, [f, 0.0, w / 2, 0.0, f, h / 2, 0.0, 0.0, 1.0]), dm = cv.Mat.zeros(4, 1, cv.MatType.CV_64FC1);
    V3 oku(cv.Mat a) => [for (var i = 0; i < 3; i++) a.at<double>(i, 0)];
    try {
      if (n > 4) {
        final (ok, rv, tv) = cv.solvePnP(om, gm, km, dm, flags: cv.SOLVEPNP_SQPNP);
        // Birden çok kare varsa sonuç tektir; bir tur daha düzeltilir (rv ve tv yerinde güncellenir).
        if (ok) cv.solvePnP(om, gm, km, dm, rvec: rv, tvec: tv, useExtrinsicGuess: true);
        final s = ok ? _Cozum(rodrigues(oku(rv)), oku(tv), true) : null;
        rv.dispose();
        tv.dispose();
        return s;
      }
      // Tek kare: aynı görüntüye uyan iki duruş vardır. Robot dik durduğu için "yukarı"sı bildiğimize yakın olan doğrudur.
      final (adet, rl, tl, hata) = cv.solvePnPGeneric(om, gm, km, dm, flags: cv.SOLVEPNP_IPPE);
      final q = [for (var i = 0; i < adet; i++) (hata.at<double>(i, 0), _Cozum(rodrigues(oku(rl[i])), oku(tl[i]), false))];
      rl.dispose();
      tl.dispose();
      hata.dispose();
      if (q.isEmpty) return null;
      final ilk = q.first.$2, dik = _dik;
      if (q.length == 1) return ilk;
      final ikinci = q[1].$2;
      if (dik != null && nokta(ilk.yukari, ikinci.yukari) < _cos8) return nokta(ilk.yukari, dik) >= nokta(ikinci.yukari, dik) ? ilk : ikinci;
      return _Cozum(ilk.r, ilk.t, q[1].$1 > 3 * q[0].$1);
    } finally {
      for (final a in [om, gm, km, dm]) {
        a.dispose();
      }
    }
  }
}

const _cos8 = 0.99027; // cos 8°: iki duruşun "yukarı"sı bundan yakınsa ayırt etmeye yaramaz

/// r: dönme matrisi (satır satır), t: yer. kesin: ikinci bir olasılık yok.
class _Cozum {
  const _Cozum(this.r, this.t, this.kesin);
  final List<double> r;
  final V3 t;
  final bool kesin;
  V3 get on => [r[1], r[4], r[7]];
  V3 get yukari => [r[2], r[5], r[8]];
}

V3 _carp(List<double> r, V3 v) => [for (var i = 0; i < 3; i++) r[3 * i] * v[0] + r[3 * i + 1] * v[1] + r[3 * i + 2] * v[2]];

List<double> rodrigues(V3 v) {
  final a = boy(v);
  if (a < 1e-9) return [1, 0, 0, 0, 1, 0, 0, 0, 1];
  final [x, y, z] = birim(v);
  final c = m.cos(a), s = m.sin(a), d = 1 - c;
  return [c + x * x * d, x * y * d - z * s, x * z * d + y * s, y * x * d + z * s, c + y * y * d, y * z * d - x * s, z * x * d - y * s, z * y * d + x * s, c + z * z * d];
}
