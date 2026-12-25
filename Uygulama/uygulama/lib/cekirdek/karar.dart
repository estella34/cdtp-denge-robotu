/// Geçti / kaldı kararı. prototip/cekirdek.py ile aynı mantık; test/karar_test.dart ikisini karşılaştırır.
library;

import 'dart:math' as m;
import 'takip.dart';

enum Gorev {
  denge('Statik denge', '30 saniye devrilmeden dur', 30),
  yon('Yönlendirme', 'Komut verilen yöne git ya da dön', 30),
  sarj('Şarj etme', 'İstasyona yerleş, şarjı başlat', 60),
  tam('Bütünleşik görev', 'Kutuyu taşı, sonra şarja git', 180);

  const Gorev(this.ad, this.aciklama, this.sure);
  final String ad, aciklama;
  final int sure;
}

enum Yon {
  ileri('İleri'),
  geri('Geri'),
  sol('Sola'),
  sag('Sağa');

  const Yon(this.ad);
  final String ad;
  bool get duz => this == ileri || this == geri;
}

class Sonuc {
  const Sonuc(this.gecti, this.neden, this.olcum);
  final bool gecti;
  final String neden;
  final Map<String, num> olcum;
}

/// Kutunun boyu bilinmez. Her etiketin ilk görüldüğü yer (robota göre) öğrenilir; oradan 6 cm kayıp 1 saniye öyle
/// kalırsa kutu düştü sayılır. Robot dönünce başka yüz görünür: yeni etiket bilinenlerden 15 cm'den uzaktaysa kutu yerinde değildir.
class KutuTakibi {
  static const kayma = 60.0, yeni = 150.0, sure = 1.0, ilkSayi = 5;
  final _ilk = <int, V3>{};
  final _aday = <int, List<V3>>{};
  final _son = <(double, bool)>[];
  double? _bas;
  bool dustu = false;

  void ekle(double t, Map<int, V3> gorulen) {
    var kotu = 0, adet = 0;
    for (final MapEntry(key: no, value: p) in gorulen.entries) {
      final ilk = _ilk[no];
      if (ilk != null) {
        adet++;
        if (boy(topla(p, ilk, -1)) > kayma) kotu++;
        continue;
      }
      final l = _aday.putIfAbsent(no, () => [])..add(p);
      if (l.length < ilkSayi) continue;
      final o = orta(l);
      if (_ilk.isNotEmpty && _ilk.values.map((q) => boy(topla(o, q, -1))).reduce(m.min) > yeni) {
        adet++;
        kotu++;
        l.removeAt(0);
      } else {
        _ilk[no] = o;
      }
    }
    if (adet == 0) return;
    _son
      ..removeWhere((x) => x.$1 <= t - sure)
      ..add((t, kotu * 2 > adet));
    final k = _son.where((x) => x.$2).length, bas = _bas;
    if (k * 3 < _son.length * 2) {
      _bas = null;
    } else if (bas == null) {
      _bas = t;
    } else if (t - bas >= sure) {
      dustu = true;
    }
  }

  bool? durum(double t) => dustu ? false : (_ilk.isNotEmpty && _son.isNotEmpty && _son.last.$1 > t - 5 ? true : null);
}

String tr(num x, int h) {
  final s = x.toStringAsFixed(h).replaceAll('.', ',');
  return s.startsWith('-') && !s.contains(RegExp('[1-9]')) ? s.substring(1) : s; // "-0,00" yazmasın
}

class Karar {
  Karar(this.gorev, {this.yon = Yon.ileri});
  static const dustuDer = 30.0;
  final Gorev gorev;
  final Yon yon;
  final takip = Takip();
  final hareketler = <(double, Hareket)>[];
  final _sarj = <(double, bool)>[];
  final kutu = KutuTakibi();
  double? _t0, _veri, _egim;
  double _t = 0, _bosluk = 0;
  int _kare = 0, _gorunen = 0;
  bool dustu = false;

  /// Robot istasyona kendisi gidiyorsa yerleşme anını kameradan değil robottan (motorları durdurduğu an) alırız.
  bool robotYanasir = false;
  double? _yerlesti;
  void yerlesti(double t) => _yerlesti ??= t;

  /// true yerinde, false düştü, null görünmüyor.
  bool? get kutuYerinde => kutu.durum(_t);
  double get gecen => _t - (_t0 ?? _t);

  void telemetri(double t, double? egim, bool? sarj) {
    if (_veri case final v?) _bosluk = m.max(_bosluk, t - v);
    _veri = t;
    _egim = egim;
    if (egim != null && egim.abs() > dustuDer) dustu = true;
    if (sarj != null) _sarj.add((t, sarj));
  }

  /// [etiketler]: kutudaki etiketlerin robota göre yeri (mm).
  Hareket kare(double t, Poz? poz, Map<int, V3> etiketler) {
    _t0 ??= t;
    _t = t;
    _kare++;
    if (poz != null) {
      _gorunen++;
      takip.ekle(t, poz);
    }
    if (etiketler.isNotEmpty) kutu.ekle(t, etiketler);
    final h = takip.hareket(t, _egim);
    if (hareketler.isEmpty || hareketler.last.$2 != h) hareketler.add((t, h));
    return h;
  }

  bool get bitti {
    if (dustu || kutu.dustu || gecen >= gorev.sure) return true;
    final gitti = hareketler.any((x) => x.$2.gidiyor);
    if (gorev == Gorev.yon) return gitti && hareketler.last.$2.duruyor && _t - hareketler.last.$1 >= 3;
    if (gorev == Gorev.denge) return false;
    final i = _ilkSarj;
    if (robotYanasir && _yerlesti == null) return false;
    return i != null && _sarj.last.$2 && _t - i >= 1 && (gorev == Gorev.sarj || gitti);
  }

  /// Test sırasında şarjın "yok"tan "var"a geçtiği an.
  double? get _ilkSarj {
    double? an;
    for (var i = 1; i < _sarj.length; i++) {
      if (!_sarj[i].$2 || _sarj[i - 1].$2) continue;
      an = _sarj[i].$1;
      if (!robotYanasir) break; // robot yanaşırken değip ayrılabilir: son temas sayılır
    }
    return an;
  }

  /// Başlangıçtan beri robotun baktığı yöne gidilen yol (m) ve dönüş (derece).
  (double, double)? get simdi {
    final t0 = _t0;
    if (t0 == null) return null;
    final a = takip.ort(t0, t0 + 1), b = takip.ort(_t - .5, _t);
    if (a == null || b == null) return null;
    return (nokta(topla(b.yer, a.yer, -1), a.on) / 1000, donus(a, b));
  }

  bool get sarjBasladi => _ilkSarj != null;

  Sonuc sonuc() {
    final o = <String, num>{'sure': _yuvarla(gecen, 1), 'gorunme': _yuvarla(_gorunen / m.max(_kare, 1), 2)};
    final t0 = _t0 ?? 0.0, a = takip.ort(t0, t0 + 1), b = takip.ort(_t - 1, _t);
    Sonuc r(bool g, String n) => Sonuc(g, n, o);
    double yol = 0, aci = 0;
    if (a != null && b != null) {
      final f = topla(b.yer, a.yer, -1);
      yol = nokta(f, a.on) / 1000;
      aci = donus(a, b);
      o.addAll({'yol': _yuvarla(yol, 2), 'kayma': _yuvarla(boy(f) / 1000, 2), 'donus': aci.round()});
    }
    if (dustu) return r(false, 'Robot devrildi');
    if (kutu.dustu) return r(false, 'İlaç kutusu yerinden oynadı ya da düştü');
    final v = _veri;
    if (v == null || _bosluk > 2 || _t - v > 2) return r(false, 'Robot verisi 2 saniyeden uzun kesildi');
    if (a == null || b == null || _gorunen / _kare < .6) return r(false, 'Robot kamerada yeterince görünmedi');
    switch (gorev) {
      case Gorev.denge:
        if (gecen < gorev.sure - .5) return r(false, '${tr(gecen, 0)} saniyede bitirildi, ${gorev.sure} saniye gerekiyor');
        return o['kayma']! < .5 ? r(true, '${tr(gecen, 0)} saniye devrilmeden durdu') : r(false, 'Devrilmedi ama yerinden çok uzaklaştı');
      case Gorev.yon when yon.duz:
        final x = yon == Yon.ileri ? yol : -yol;
        if (x <= .05) return r(false, 'Robot istenen yöne gitmedi');
        return r(x >= .8 && x <= 1.2, '${tr(x, 2)} m ${yon.name} gitti (0,80–1,20 m olmalı)');
      case Gorev.yon:
        final x = yon == Yon.sol ? aci : -aci;
        return x > 0 ? r(x >= 70 && x <= 110, '${tr(x, 0)}° döndü (70–110° olmalı)') : r(false, 'Robot ters yöne döndü');
      case Gorev.sarj || Gorev.tam:
        final i = _ilkSarj;
        if (i == null) return r(false, 'Şarj başlamadı');
        if (robotYanasir && _yerlesti == null) return r(false, 'Robot istasyona yerleşemedi');
        if (robotYanasir && !_sarj.last.$2) return r(false, 'Şarj başladı ama sürmedi');
        final bek = m.max(0.0, i - (_yerlesti ?? takip.yerlesme(i)));
        o['sarjBekleme'] = _yuvarla(bek, 1);
        if (gorev == Gorev.sarj) return r(bek <= 5, 'Yerleştikten ${tr(bek, 1)} saniye sonra şarj başladı (en çok 5)');
        if (kutuYerinde == null) return r(false, b.on[2] > .3 ? 'Robot telefona sırtını döndü, kutu görülemedi. Telefonun yerini değiştir' : 'İlaç kutusu kamerada görünmedi');
        var uzun = 0;
        for (var j = 0; j < hareketler.length; j++) {
          final son = j + 1 < hareketler.length ? hareketler[j + 1].$1 : _t;
          if (hareketler[j].$2.duruyor && son - hareketler[j].$1 >= 4.5) uzun++;
        }
        if (uzun < 2) return r(false, 'Başta ve hedefte 5 saniye beklemedi');
        return bek <= 5 ? r(true, 'Kutu düşmeden taşındı, şarj başladı') : r(false, 'Şarj 5 saniyeden geç başladı');
    }
  }
}

/// Dart 'İ' harfini iki karaktere çevirir; fazladan nokta silinir.
String kucukHarf(String s) => s.toLowerCase().replaceAll('\u0307', '');

double _yuvarla(double x, int h) => double.parse(x.toStringAsFixed(h));
