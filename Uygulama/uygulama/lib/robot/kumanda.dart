/// Robota komut gönderir ve ayrıntılı durumunu okur (robotun /api/state, /api/cmd ve /api/params adresleri).
library;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'baglanti.dart';

enum Kaynak { eldiven, telefon }

enum Is { kapali, bekliyor, dengede, yonTesti }

class RobotHali {
  const RobotHali({required this.is_, this.sensor = true, this.sifirlandi = true, this.kaydedilmedi = false, this.egim = 0, this.hiz = 0, this.not = '', this.eldiven, this.komut = 0, this.eHiz = 0, this.eDonus = 0, this.eDurum = 0, this.kaynak, this.irOrta, this.irSol, this.yanasma});
  factory RobotHali.json(Map<String, dynamic> j) => RobotHali(
        is_: Is.values[(j['state'] as num).toInt().clamp(0, 3)],
        sensor: j['mpu'] as bool,
        sifirlandi: j['gyroOk'] as bool,
        kaydedilmedi: j['unsaved'] as bool? ?? false,
        egim: (j['tilt'] as num).toDouble(),
        hiz: (j['speed'] as num).toDouble(),
        not: j['note'] as String? ?? '',
        eldiven: j['eldiven'] as bool?,
        komut: (j['eKomut'] as num?)?.toInt() ?? 0,
        eHiz: (j['eHiz'] as num?)?.toInt() ?? 0,
        eDonus: (j['eDonus'] as num?)?.toInt() ?? 0,
        eDurum: (j['eDurum'] as num?)?.toInt() ?? 0,
        irOrta: (j['ir'] as List?)?.elementAtOrNull(1) as bool?,
        irSol: (j['ir'] as List?)?.elementAtOrNull(0) as bool?,
        yanasma: (j['yanas'] as num?)?.toInt(),
        kaynak: switch (j['kaynak']) { 0 => Kaynak.eldiven, 1 => Kaynak.telefon, _ => null },
      );
  final Is is_;
  final bool sensor, sifirlandi, kaydedilmedi;
  final double egim, hiz;
  final String not;
  final bool? eldiven;
  final int komut;

  /// Elin eğimi, −100…100: ileri ve sağ artı.
  final int eHiz, eDonus;

  /// Eldivenin durumu; numaralar Entegre/Eldiven/protocol.h içindeki GloveState ile aynı.
  final int eDurum;

  /// Robotu kim sürüyor. null: robottaki kod eski, seçim yok.
  final Kaynak? kaynak;

  /// Robottaki iki IR istasyonu görüyor mu. null: robot bu bilgiyi göndermiyor.
  final bool? irOrta, irSol;

  /// Şarja gitmenin aşaması, 0 = gitmiyor. null: robottaki kodda bu özellik yok.
  final int? yanasma;
  bool get sarjaGidiyor => (yanasma ?? 0) > 0;

  /// Şarja gitmenin son durumu, robotun kendi yazısından.
  String? get sarjYazisi => switch (not) {
        final n when n.startsWith('Istasyon araniyor') => 'İstasyonu arıyor.',
        final n when n.startsWith('Istasyona donuyor') => 'İstasyona dönüyor.',
        final n when n.startsWith('Istasyona gidiyor') => 'İstasyona gidiyor.',
        final n when n.startsWith('Istasyona degdi') => 'Değdi, yaslanıyor.',
        final n when n.startsWith('Istasyona yaslandi') => 'Yaslandı, motorlar durdu.',
        final n when n.startsWith('Istasyona yerlesti') => 'Yerleşti. Lamba yanıyorsa şarj oluyor.',
        final n when n.startsWith('Tutmadi') => 'Tutmadı, yeniden deniyor.',
        final n when n.startsWith('Istasyona tutunamadi') || n.startsWith('Istasyona yaslanamadi') => 'İstasyona tutunamadı.',
        final n when n.startsWith('Istasyon bulunamadi') => 'İstasyonu bulamadı. IR ayarını ve istasyonun elektriğini kontrol et.',
        final n when n.startsWith('Orta IR hep') => 'Orta IR hep yanıyor, ayarını kıs.',
        final n when n.startsWith('Robot duruluyor') => 'Önce yerinde duruluyor.',
        final n when n.startsWith('Robot sabit duramadi') => 'Yerinde duramadı. İstasyondan 30 cm uzağa koy, yeniden dene.',
        final n when n.startsWith('60 cm') => '60 cm gitti, istasyona değmedi.',
        final n when n.startsWith('Sarja gitme 60') => '60 saniyede bitiremedi, durdu.',
        final n when n.startsWith('Sarja gitme iptal') => 'İptal edildi.',
        _ => null,
      };

  /// Ne durumda ve kullanıcı ne yapmalı.
  (String, String) get anlat {
    if (!sensor) return ('Sensör bulunamadı', 'Pili çıkar, eğim sensörünün 4 kablosunu kontrol et.');
    if (is_ == Is.kapali && not.startsWith('Sarjda')) return ('Şarjda, motorlar durdu', 'İstasyondan ayırınca Başlat’a bas.');
    if (sarjaGidiyor) return ('Şarja gidiyor', sarjYazisi ?? 'Dokunma, kendisi gidiyor.');
    if (is_ == Is.dengede) return ('Dengede', kaynak == Kaynak.eldiven ? 'Elini eğerek sürebilirsin.' : 'Kolu iterek sürebilirsin.');
    if (is_ == Is.yonTesti) return ('Yön testi', 'Robotu eğ: tekerler eğildiği tarafa dönmeli.');
    if (not.startsWith('Azami hizda')) return ('Kendini kapattı', 'Tekerler çok hızlandı. Robotu iyice eğ, sonra dik tut.');
    if (is_ == Is.bekliyor) {
      if (not.startsWith('Dik duruyorsa')) return ('Denge noktası kaymış', 'Dur’a bas, sonra aşağıdan “Dik tutup kalibre et”i seç.');
      return egim.abs() < 8
          ? ('Dik ve sabit tut', '1 saniye oynatma: kendini kalibre edip başlar.')
          : ('Şimdi robotu dik tut', 'Tekerlerinin üstüne kaldır. Sabit tutunca kendini kalibre edip başlar.');
    }
    if (!sifirlandi) return ('Sensör sıfırlanıyor', 'Robotu eğik bırak, 5 saniye elleme.');
    return ('Motorlar kapalı', 'Başlat’a bas, sonra robotu dik tut.');
  }

  /// Alttaki düğmenin yazısı. Yalnız robot kapalı ve hazırken basılabilir, öbür hâllerde robotun durumunu söyler.
  (String, bool) get baslatDugmesi => switch (is_) {
        Is.dengede => ('Çalışıyor', false),
        Is.bekliyor => ('Dik tut', false),
        Is.yonTesti => ('Yön testi', false),
        Is.kapali => !sensor ? ('Sensör yok', false) : !sifirlandi ? ('Elleme', false) : ('Başlat', true),
      };

  /// Eldiven ne yapıyor ve kullanıcı ne yapmalı.
  (String, String) get eldivenAnlat {
    if (eldiven != true) return ('Eldiven bağlı değil', 'Eldiveni aç. Birkaç saniyede kendisi bağlanır.');
    if (eDurum >= 10 && eDurum < 40 && eDurum % 10 < 3) {
      final durus = const ['düz tut', 'öne eğ', 'sağa eğ'][eDurum % 10];
      return switch (eDurum ~/ 10) {
        1 => ('Yön öğretme ${eDurum % 10 + 1}/3', 'Elini $durus, sonra eldivenin düğmesine kısa bas.'),
        2 => ('Yön öğretme ${eDurum % 10 + 1}/3', 'Ölçüyor, elini oynatma.'),
        _ => ('Olmadı, bir daha', 'Elini daha belirgin $durus ve oynatma, düğmeye yeniden kısa bas.'),
      };
    }
    return switch (eDurum) {
      1 => ('Önce elini tanıt', 'Elini düz tut, eldivenin düğmesine kısa bas.'),
      2 => ('Ölçüyor', 'Elini oynatma.'),
      3 => ('Elini düzelt', 'Düzelince komut vermeye başlar.'),
      4 => ('Eldivenin sensörü okunamıyor', 'Eldiveni kapatıp aç, sonra düğmesine kısa bas.'),
      _ => (eldivenKomutlari[komut.clamp(0, 4)], komut == 0 ? 'Elini eğ, yönü burada gör.' : _oran),
    };
  }

  String get _oran => [
        if (eHiz != 0) '${eHiz > 0 ? 'ileri' : 'geri'} %${eHiz.abs()}',
        if (eDonus != 0) '${eDonus > 0 ? 'sağa' : 'sola'} %${eDonus.abs()}',
      ].join(', ');
}

class Ayar {
  const Ayar(this.deger, this.enAz, this.enCok);
  final double deger, enAz, enCok;
}

class Kumanda extends ChangeNotifier {
  Kumanda(this.adres, {http.Client? istemci}) : _istemci = istemci ?? http.Client();
  final String adres;
  final http.Client _istemci;
  final _saat = Stopwatch()..start();
  int _sonMs = -100000, _sifir = 0;
  RobotHali? _son;
  Timer? _zaman;
  bool _mesgul = false, _kapandi = false, _dongude = false, _tutuluyor = false;
  double _f = 0, _t = 0;
  Map<String, Ayar> ayarlar = const {};

  /// Kolun en uçta vereceği hız, 0–1.
  double hizOrani = .7;
  RobotHali? get hal => _saat.elapsedMilliseconds - _sonMs < 2000 ? _son : null;

  final _ir = <(bool, bool)>[];

  /// Son 2 saniyede IR'ın istasyonu gördüğü okumaların payı, 0–1. Tek okuma sınırda zıpladığı için buna bakılır.
  double? irOran({required bool sol}) => _ir.length < 5 ? null : _ir.where((x) => sol ? x.$2 : x.$1).length / _ir.length;

  void basla() {
    _zaman ??= Timer.periodic(const Duration(milliseconds: 200), (_) => oku());
    oku();
  }

  void _haber() {
    if (!_kapandi) notifyListeners();
  }

  Future<void> oku() async {
    if (_mesgul || _kapandi) return;
    _mesgul = true;
    try {
      final c = await _istemci.get(Uri.parse('$adres/api/state')).timeout(const Duration(milliseconds: 1500));
      if (c.statusCode == 200) {
        _son = RobotHali.json(jsonDecode(utf8.decode(c.bodyBytes)) as Map<String, dynamic>);
        _sonMs = _saat.elapsedMilliseconds;
        _ir.add((_son!.irOrta ?? false, _son!.irSol ?? false));
        if (_ir.length > 10) _ir.removeAt(0);
      }
      if (ayarlar.isEmpty) await ayarOku();
    } catch (_) {
      // Cevap gelmezse "hal" 2 saniye sonra kendiliğinden null olur.
    } finally {
      _mesgul = false;
      _haber();
    }
  }

  Future<void> ayarOku() async {
    try {
      final c = await _istemci.get(Uri.parse('$adres/api/params')).timeout(const Duration(milliseconds: 1500));
      if (c.statusCode != 200) return;
      double s(Object? x) => (x! as num).toDouble();
      ayarlar = {for (final a in (jsonDecode(c.body) as List).cast<List<dynamic>>()) a[0] as String: Ayar(s(a[1]), s(a[3]), s(a[4]))};
      _haber();
    } catch (_) {}
  }

  Future<bool> gonder(String komut, [Map<String, String> ek = const {}]) async {
    try {
      final c = await _istemci.post(Uri.parse('$adres/api/cmd'), body: {'c': komut, ...ek}).timeout(const Duration(milliseconds: 1500));
      return c.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Dur komutu kaybolmasın: robot alana kadar 3 kez dener.
  Future<bool> dur() async {
    birak();
    for (var i = 0; i < 3; i++) {
      if (await gonder('stop')) return true;
    }
    return false;
  }

  /// Robotu eldiven mi telefon mu sürsün. Robot açılınca hep eldivendir.
  Future<bool> kaynakSec(Kaynak k) async {
    birak();
    final oldu = await gonder('kaynak', {'v': '${k.index}'});
    await oku();
    return oldu;
  }

  /// Motorlar yalnız robot durmuşken tek tek döner (0,6 sn). 1 = sağ, 2 = sol.
  Future<bool> motorTesti(int motor, {required bool ileri}) async => await gonder('stop') && await gonder('motor', {'m': '$motor', 'v': ileri ? '1' : '-1'});

  Future<bool> yonTesti() async => await gonder('stop') && await gonder('dirtest');
  Future<bool> sifirla() async => await gonder('stop') && await gonder('gyro');

  /// Dik tutarak ayarlama sürerken kullanıcıya söylenecek; sürmüyorsa null.
  String? dikAdim;

  /// Robotu elde dik tutup o açıyı denge noktası yapar ve kaydeder. Sonucu söyler.
  /// Önce durdurur: beklerken dik tutulursa robot motorları çalıştırır.
  /// Kaldırmaya zaman tanır, sonra açı 2 saniye 1 dereceden az oynayınca kendisi alır; iki el robotta kalabilir.
  /// Eski denge noktasına güvenmez: o bozuksa robot yatarken kendini dik sanır. Sensörün ham açısına bakar.
  Future<String> dikAyarla({Duration ara = const Duration(milliseconds: 200), int sabit = 10, int enCok = 150, int geriSayim = 5}) async {
    if (dikAdim != null) return 'Zaten ayarlanıyor.';
    void adim(String? s) {
      dikAdim = s;
      _haber();
    }

    const kopuk = 'Robot cevap vermedi. Wi-Fi bağlantısını kontrol et.';
    adim('Robotu iki elinle dik tut.');
    try {
      if (!await dur()) return kopuk;
      await Future<void>.delayed(ara);
      await ayarOku();
      final eski = ayarlar['offset'];
      if (eski == null) return kopuk;
      for (var s = geriSayim; s > 0; s--) {
        adim('Robotu dik tut: $s');
        await Future<void>.delayed(ara * 5);
        if (_kapandi) return '';
      }
      double? uzak;
      final son = <double>[];
      var sonOkuma = -1;
      for (var i = 0; i < enCok; i++) {
        await Future<void>.delayed(ara);
        if (_kapandi) return '';
        await oku();
        final h = hal;
        if (h == null) return kopuk;
        if (h.is_ != Is.kapali) return 'İptal edildi: ayarlarken Başlat’a basma.';
        if (!h.sensor) return 'Eğim sensörü bulunamadı.';
        if (!h.sifirlandi) return 'Önce robotu eğik bırak, 5 saniye elleme. Sonra yeniden dene.';
        if (_sonMs == sonOkuma) continue; // yeni ölçüm gelmedi, eskisini iki kez sayma
        sonOkuma = _sonMs;
        final ham = h.egim + eski.deger;
        // Robot 30 dereceden uzağını denge noktası kabul etmez; yatarken de alınmamış olur.
        if (ham < eski.enAz || ham > eski.enCok) {
          uzak = ham;
          son.clear();
          adim('Dik değil: sensör ${ham.round()}° ölçüyor.');
          continue;
        }
        uzak = null;
        son.add(ham);
        if (son.length > sabit) son.removeAt(0);
        final oynama = son.reduce((a, b) => a > b ? a : b) - son.reduce((a, b) => a < b ? a : b);
        // Hiç oynamıyorsa elde değildir: öne yaslanıp yatarken alınan açı robotu bozuyordu.
        final yerde = son.length >= sabit && oynama < .05;
        adim(yerde ? 'Robot bir yere yaslanmış. Kaldırıp iki elinle dik tut.' : oynama < 1 ? 'Tam böyle tut, oynatma.' : 'Biraz daha sabit tut.');
        if (son.length < sabit || oynama >= 1 || yerde) continue;
        if (!await gonder('zero')) return kopuk;
        await Future<void>.delayed(ara * 2);
        if (!await gonder('save')) return kopuk;
        await Future<void>.delayed(ara * 3);
        await oku();
        await ayarOku();
        if (hal == null) return kopuk;
        if (hal!.egim.abs() > 3 || hal!.kaydedilmedi) return 'Kaydedilemedi, yeniden dene.';
        return 'Denge noktası kaydedildi. Dik tutarken Başlat’a bas.';
      }
      return uzak == null
          ? 'Sabit tutulamadı, yeniden dene.'
          : 'Sensör ${uzak.round()}° ölçüyor. Robot gerçekten dikse sensör kartı yerinden oynamış, düzelt.';
    } finally {
      adim(null);
    }
  }

  /// Sürüş hızı azami hızın 200 altında kalmalı: robot dengesini o payla toplar.
  double sinirla(String ad, double v) {
    final a = ayarlar[ad]!, surus = ayarlar['driveSpeed']?.deger, azami = ayarlar['maxSpeed']?.deger;
    var x = v.clamp(a.enAz, a.enCok).toDouble();
    if (ad == 'driveSpeed' && azami != null && x > azami - 200) x = azami - 200;
    if (ad == 'maxSpeed' && surus != null && x < surus + 200) x = surus + 200;
    return x;
  }

  Future<bool> ayarla(String ad, double v) async {
    final x = sinirla(ad, v), a = ayarlar[ad]!;
    if (!await gonder('set', {'k': ad, 'v': x.toStringAsFixed(3)})) return false;
    ayarlar = {...ayarlar, ad: Ayar(x, a.enAz, a.enCok)};
    _haber();
    return true;
  }

  /// Kolun yeri: ileri ve sağ artı, −1…1. Robot 0,45 sn komut almazsa kendisi durur.
  void kol(double ileri, double sag) {
    _f = ileri;
    // İleri giderken dönüş yumuşar: iki hız aynı tekerde toplanıyor.
    _t = sag * (1 - .5 * ileri.abs());
    _tutuluyor = true;
    _dongu();
  }

  void birak() {
    if (!_tutuluyor) return;
    _tutuluyor = false;
    _f = _t = 0;
    _sifir = 2;
  }

  /// Komutlar sırayla gider; böylece geç kalan bir "ileri", "dur"un arkasından varamaz.
  Future<void> _dongu() async {
    if (_dongude) return;
    _dongude = true;
    while (_tutuluyor || _sifir > 0) {
      if (!_tutuluyor) _sifir--;
      await gonder('joy', {'f': (_f * hizOrani).toStringAsFixed(2), 't': (_t * hizOrani).toStringAsFixed(2)});
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    _dongude = false;
    if (_kapandi) _istemci.close();
  }

  @override
  void dispose() {
    _kapandi = true;
    _zaman?.cancel();
    birak();
    if (!_dongude) _istemci.close();
    super.dispose();
  }
}
