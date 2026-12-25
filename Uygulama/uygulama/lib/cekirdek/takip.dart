/// Robotun yerinden ve yönünden hareketini bulur. prototip/cekirdek.py ile aynı mantık.
/// Uzunluklar mm, eksenler kameranın eksenleri (x sağ, y aşağı, z ileri).
library;

import 'dart:math' as m;

typedef V3 = List<double>;
double nokta(V3 a, V3 b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
V3 topla(V3 a, V3 b, [double k = 1]) => [a[0] + k * b[0], a[1] + k * b[1], a[2] + k * b[2]];
V3 capraz(V3 a, V3 b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
double boy(V3 a) => m.sqrt(nokta(a, a));
V3 birim(V3 a) {
  final b = m.max(boy(a), 1e-9);
  return [a[0] / b, a[1] / b, a[2] / b];
}

double _orta(List<double> x) {
  final s = [...x]..sort();
  final n = s.length ~/ 2;
  return s.length.isOdd ? s[n] : (s[n - 1] + s[n]) / 2;
}

V3 orta(Iterable<V3> q) => [for (var i = 0; i < 3; i++) _orta([for (final v in q) v[i]])];

/// Robotun kamera eksenindeki yeri, öne ve yukarı bakan birim yönleri.
class Poz {
  const Poz(this.yer, this.on, this.yukari);
  final V3 yer, on, yukari;
}

enum Hareket {
  dur('Dengede duruyor'),
  ileri('İleri gidiyor'),
  geri('Geri gidiyor'),
  sol('Sola dönüyor'),
  sag('Sağa dönüyor'),
  toparlan('Toparlanıyor'),
  yok('Robot görünmüyor');

  const Hareket(this.yazi);
  final String yazi;
  bool get gidiyor => this == ileri || this == geri || this == sol || this == sag;
  bool get duruyor => this == dur || this == toparlan;
}

/// Artı = sola (yukarıdan bakınca saat yönünün tersi), derece.
double donus(Poz a, Poz b) {
  final y = birim(topla(a.yukari, b.yukari));
  final u = topla(a.on, y, -nokta(a.on, y)), v = topla(b.on, y, -nokta(b.on, y));
  return m.atan2(nokta(y, capraz(u, v)), nokta(u, v)) * 180 / m.pi;
}

class Takip {
  static const pencere = 1.0, uc = .25; // 1 saniyelik yer değişimine bakılır
  static const gitMm = 70.0, donDer = 14.0; // denge sallantısından büyük olmalı
  static const egik = 7.0, kayip = .7, birak = .5, bekle = .3;

  final _t = <double>[];
  final _p = <Poz>[];
  Hareket _son = Hareket.dur;
  (double, Hareket)? _aday;

  void ekle(double t, Poz p) {
    _t.add(t);
    _p.add(p);
  }

  Poz? ort(double t0, double t1) {
    final q = <Poz>[];
    for (var i = _t.length - 1; i >= 0 && _t[i] >= t0; i--) {
      if (_t[i] <= t1) q.add(_p[i]);
    }
    if (q.isEmpty) return null;
    return Poz(orta(q.map((x) => x.yer)), birim(q.map((x) => x.on).reduce(topla)), birim(q.map((x) => x.yukari).reduce(topla)));
  }

  /// Yeni durum .3 saniye sürerse kabul edilir; ekrandaki yazı zıplamaz.
  Hareket hareket(double t, double? egim) {
    final h = _ham(t, egim), a = _aday;
    if (h == _son) {
      _aday = null;
    } else if (a == null || a.$2 != h) {
      _aday = (t, h);
    } else if (t - a.$1 >= bekle) {
      _son = h;
      _aday = null;
    }
    return _son;
  }

  Hareket _ham(double t, double? egim) {
    if (_t.isEmpty || t - _t.last > kayip) return Hareket.yok;
    final a = ort(t - pencere - uc, t - pencere + uc), b = ort(t - uc, t);
    if (a == null || b == null) return Hareket.dur;
    final aci = donus(a, b), d = nokta(topla(b.yer, a.yer, -1), topla(a.on, b.on)) / 2;
    final kd = _son == Hareket.sol || _son == Hareket.sag ? birak : 1;
    final kg = _son == Hareket.ileri || _son == Hareket.geri ? birak : 1;
    if (aci.abs() > donDer * kd) return aci > 0 ? Hareket.sol : Hareket.sag;
    if (d.abs() > gitMm * kg) return d > 0 ? Hareket.ileri : Hareket.geri;
    return egim != null && egim.abs() > egik ? Hareket.toparlan : Hareket.dur;
  }

  /// t anındaki yerine ne zaman gelmişti?
  double yerlesme(double t) {
    final b = ort(t - 1, t + .1);
    if (b == null) return t;
    var ilk = t;
    for (var i = _t.length - 1; i >= 0; i--) {
      if (_t[i] > t) continue;
      ilk = _t[i];
      if (boy(topla(_p[i].yer, b.yer, -1)) > 50) return _t[i];
    }
    return ilk;
  }
}
