import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../cekirdek/karar.dart';
import '../cekirdek/rapor.dart';
import '../cekirdek/takip.dart';
import '../gorunum/tema.dart';
import '../gorunum/yuz.dart';
import '../kamera/goruntu.dart';
import '../kamera/isaret.dart';
import '../kamera/oturum.dart';
import '../main.dart';
import '../robot/baglanti.dart';
import '../robot/kumanda.dart';
import 'sonuc.dart';

class TestEkrani extends StatefulWidget {
  const TestEkrani(this.ortak, this.gorev, {super.key, this.kumanda});
  final Kumanda? kumanda; // yalnız denemede dışarıdan verilir
  final Ortak ortak;
  final Gorev gorev;
  @override
  State<TestEkrani> createState() => _TestEkraniState();
}

class _TestEkraniState extends State<TestEkrani> with WidgetsBindingObserver {
  KameraOturumu? _k;
  String? _hata;
  Bulunan? _son;
  Takip _canli = Takip(); // test başlamadan önceki canlı yazı için
  Yon _yon = Yon.ileri;
  Rapor? _rapor; // son biten testin sonucu, yeni test başlayana kadar görünür
  String? _bilgi;
  Hareket _hareket = Hareket.yok;
  Karar? _karar;
  double _t0 = 0, _kutuGorulme = -9;
  DateTime? _bas;
  bool _gecis = false, _istasyon = false;
  final _iz = <Offset>[];
  Timer? _tik;

  // Şarja gitme: robot istasyonu kendisi bulur, eldiven ve telefon sürmez.
  late final Kumanda _kmd = widget.kumanda ?? Kumanda(_robot.adres);
  bool _yanasti = false, _yerlesti = false, _lamba = false;
  double _istek = -9;
  double? _durus; // motorların istasyonda durduğu an
  bool get _sarjli => widget.gorev == Gorev.sarj || widget.gorev == Gorev.tam;

  RobotBaglantisi get _robot => widget.ortak.robot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    _robot.dinleyen = (d) => _karar?.telemetri(_k?.simdi ?? 0, d.egim, d.sarj ?? (_sarjli ? _lamba : null));

    _kmd.basla();
    _tik = Timer.periodic(const Duration(milliseconds: 200), (_) => _tikla());
    _ac();
  }

  Future<void> _ac() async {
    try {
      final k = await KameraOturumu.ac(widget.ortak.odak);
      if (!mounted) {
        await k.kapat();
        return;
      }
      k.bulucu.sonuclar.listen(
        _geldi,
        onError: (Object e) {
          if (mounted && _karar == null) setState(() => _hata = '$e');
        },
      );
      setState(() => _k = k);
    } catch (e) {
      if (mounted) setState(() => _hata = kameraHatasi(e));
    }
  }

  void _geldi(Bulunan b) {
    if (!mounted) return;
    final karar = _karar;
    if (karar != null) {
      if (b.t < _t0) return; // testten önceki kare
      _hareket = karar.kare(b.t, b.poz, b.kutu);
      final p = izdusum(b, widget.ortak.odak);
      if (p != null && (_iz.isEmpty || (p - _iz.last).distance > b.genislik * .012)) _iz.add(p);
      _istasyon |= b.kareler.containsKey(istasyonNo);
    } else {
      if (b.poz case final p?) _canli.ekle(b.t, p);
      _hareket = _canli.hareket(b.t, _robot.durum?.egim);
    }
    if (b.kutu.isNotEmpty) _kutuGorulme = b.t;
    setState(() => _son = b);
    if (karar != null && karar.bitti) _bitir();
  }

  void _tikla() {
    if (!mounted) return;
    final k = _k, karar = _karar;
    if (k != null && karar != null) _yanasmayiIzle(karar, k.simdi);
    setState(() {});
    // Kamera kare vermeyi keserse test yine de biter.
    if (k != null && karar != null && k.simdi - _t0 > widget.gorev.sure + 2) _bitir();
  }

  void _yanasmayiIzle(Karar karar, double t) {
    final h = _kmd.hal, a = h?.yanasma;
    if (h == null || a == null || _yerlesti) return;
    if (a > 0) {
      _yanasti = true;
      karar.robotYanasir = true;
      if (a == 5) {
        _durus ??= t;
      } else {
        _durus = null;
        if (a < 4) _lamba = false; // istasyondan ayrıldı, yeniden deniyor
      }
    } else if (_yanasti && h.not.startsWith('Istasyona yerlesti')) {
      _yerlesti = true;
      karar.yerlesti(_durus ?? t);
    }
  }

  Future<void> _sarjaGit() async {
    final k = _k;
    if (k == null) return;
    _istek = k.simdi;
    if (!await _kmd.gonder('yanas', {'v': '1'})) _istek = -9;
    if (mounted) setState(() {});
  }

  void _lambaYandi() {
    final k = _k;
    if (k == null) return;
    _lamba = true;
    if (_robot.durum case final d?) _karar?.telemetri(k.simdi, d.egim, true);
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.paused || !mounted) return;
    // Arka planda kamera açık kalmasın.
    if (_karar != null) {
      _bitir(kapat: true);
    } else if (!_gecis) {
      if (ModalRoute.of(context) case final r?) Navigator.of(context).removeRoute(r);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tik?.cancel();
    _robot.dinleyen = null;
    if (_kmd.hal?.sarjaGidiyor ?? false) _kmd.gonder('yanas', {'v': '0'});
    _kmd.dispose();
    WakelockPlus.disable();
    _k?.kapat();
    super.dispose();
  }

  /// Test başlayamıyorsa nedeni, başlayabiliyorsa null.
  String? get _engel {
    final d = _robot.durum, k = _k;
    if (k == null) return 'Kamera açılıyor';
    if (d == null) return 'Robot bağlı değil. Telefonu robotun Wi-Fi ağına bağla.';
    if (!d.dengede) return 'Robot dengede değil. Önce ayağa kaldır.';
    if (_hareket == Hareket.yok) return 'Robotu kameraya göster.';
    if (_sarjli && _kmd.hal == null) return 'Robotun durumu okunuyor.';
    if (_sarjli && _kmd.hal!.yanasma == null) return 'Robottaki kod şarja gitmeyi bilmiyor. Yeni kodu yükle.';
    if (_sarjli && d.sarj == true) return 'Robot zaten şarjda. İstasyondan ayır.';
    if (widget.gorev == Gorev.tam && k.simdi - _kutuGorulme > 1.5) return 'İlaç kutusunun kareleri görünmüyor.';
    return null;
  }

  Future<void> _baslat() async {
    final k = _k;
    if (k == null || _gecis) return;
    setState(() => _gecis = true);
    try {
      await k.kaydaBasla();
      _t0 = k.simdi;
      _bas = DateTime.now();
      _iz.clear();
      _istasyon = false;
      _rapor = null;
      _bilgi = null;
      _karar = Karar(widget.gorev, yon: _yon);
      _yanasti = _yerlesti = _lamba = false;
      _durus = null;
      if (widget.gorev == Gorev.sarj) unawaited(_sarjaGit());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Video kaydı başlamadı, test başlatılmadı. $e')));
    }
    if (mounted) setState(() => _gecis = false);
  }

  /// Yön değişince süren test iptal olur: raporu yazılmaz, videosu silinir. Yenisi kırmızı düğmeyle başlar.
  Future<void> _yonSec(Yon y) async {
    if (_gecis || y == _yon) return;
    final surenVar = _karar != null, eski = _yon;
    setState(() {
      _yon = y;
      _rapor = null;
      _bilgi = null;
      _iz.clear();
      _karar = null;
      _gecis = surenVar;
    });
    if (!surenVar) return;
    _canli = Takip();
    try {
      final v = File((await _k!.kaydiBitir()).path);
      if (v.existsSync()) await v.delete();
      _bilgi = '${eski.ad} testi iptal edildi. Yeni test için kırmızıya bas.';
    } on CameraException catch (e) {
      _hata = kameraHatasi(e);
    }
    _gecis = false;
    if (mounted) setState(() {});
  }

  /// [kapat]: uygulama arka plana geçti, kamera ekranı yerini sonuca bırakır.
  Future<void> _bitir({bool kapat = false}) async {
    final karar = _karar, k = _k;
    if (karar == null || k == null || _gecis) return;
    _gecis = true;
    final s = karar.sonuc(), bitis = DateTime.now();
    _karar = null;
    _canli = Takip();
    if (_kmd.hal?.sarjaGidiyor ?? false) unawaited(_kmd.gonder('yanas', {'v': '0'}));
    if (mounted) setState(() {});
    File? video;
    try {
      video = File((await k.kaydiBitir()).path);
    } on CameraException {
      video = null; // rapor yine yazılır, "Video: kaydedilemedi" görünür
    }
    try {
      final r = await widget.ortak.depo.kaydet({
        'gorev': widget.gorev.ad,
        'yon': widget.gorev == Gorev.yon ? _yon.ad : null,
        'tarih': _bas!.toIso8601String(),
        'bitis': bitis.toIso8601String(),
        'gecti': s.gecti,
        'neden': s.neden,
        'olcum': s.olcum,
        'kutu': switch (karar.kutuYerinde) {
          true => 'Yerinde',
          false => 'Düştü',
          null => 'Görünmedi',
        },
        'sarj': _sarjli ? karar.sarjBasladi : null,
        if (_lamba) 'sarjOnay': true, // robotta şarj ölçümü yok, lambayı gören kullanıcı bastı
        'istasyon': _istasyon,
        'hareketler': [
          for (final (t, h) in karar.hareketler) {'saniye': double.parse((t - _t0).toStringAsFixed(1)), 'durum': h.yazi},
        ],
        'odak': widget.ortak.odak,
      }, video: video);
      if (video != null && video.existsSync()) await video.delete(); // kopyası raporun yanında
      if (!mounted) return;
      if (kapat) {
        await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => SonucEkrani(widget.ortak, r)));
        return;
      }
      setState(() {
        _rapor = r;
        _gecis = false;
      });
    } catch (e) {
      if (mounted) setState(() => _hata = 'Rapor kaydedilemedi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hata case final h?) return _hataEkrani(h);
    final yatay = MediaQuery.orientationOf(context) == Orientation.landscape, k = _k;
    final d = _robot.durum;
    return PopScope(
      canPop: _karar == null && !_gecis, // test sürerken yanlışlıkla çıkılmasın
      child: Scaffold(
        backgroundColor: Colors.black,
        body: TestGorunumu(
          yatay: yatay,
          kamera: k == null ? const ColoredBox(color: Colors.black) : KameraGoruntusu(k.kamera, son: _son, iz: _iz),
          hareket: _hareket,
          durum: d,
          gorev: widget.gorev,
          yon: _yon,
          yonSec: _gecis ? null : _yonSec,
          rapor: _rapor,
          raporAc: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SonucEkrani(widget.ortak, _rapor!))),
          sure: _karar == null ? null : k!.simdi - _t0,
          simdi: _karar?.simdi,
          kutu: _karar?.kutuYerinde,
          sarjBasladi: _karar?.sarjBasladi ?? false,
          engel: _gecis ? 'Bekle' : (_karar == null ? _engel : null),
          bilgi: _bilgi ?? _kimSuruyor,
          gidis: _gidis,
          eldiveneGec: _karar == null && widget.gorev != Gorev.denge && _kaynakTelefon ? () => _kmd.kaynakSec(Kaynak.eldiven) : null,
          sarjaGit: _sarjaGitilir ? _sarjaGit : null,
          lambaYandi: _lambaSorulur ? _lambaYandi : null,
          basla: _baslat,
          bitir: _bitir,
          kapat: _karar == null && !_gecis ? () => Navigator.of(context).pop() : null,
        ),
      ),
    );
  }

  /// Robotu bu testte kim sürüyor? Test başlamadan söylenir.
  String? get _kimSuruyor {
    if (_karar != null || widget.gorev == Gorev.denge) return null;
    if (widget.gorev == Gorev.sarj) return _kaynakTelefon ? 'Şu an telefon sürüyor, eldiven çalışmaz.' : 'Şu an eldiven sürüyor. İstasyona 30 cm kala kırmızıya bas, gerisini robot yapar.';
    if (_kaynakTelefon) return 'Şu an telefon sürüyor, eldiven çalışmaz.';
    return widget.gorev == Gorev.tam ? 'Eldivenle sür. İstasyona 30 cm kala “Şarja git”e bas, gerisini robot yapar.' : null;
  }

  bool get _kaynakTelefon => _kmd.hal?.kaynak == Kaynak.telefon;
  bool get _gidiyor => _kmd.hal?.sarjaGidiyor ?? false;
  bool get _sarjaGitilir => _karar != null && _sarjli && !_yerlesti && !_gidiyor && _k!.simdi - _istek > 1.5;
  bool get _lambaSorulur => _karar != null && _sarjli && !_lamba && _robot.durum?.sarj == null && (_yerlesti || (_kmd.hal?.yanasma ?? 0) >= 4);

  /// Şarja giderken ne oluyor?
  String? get _gidis {
    if (_karar == null || !_sarjli) return null;
    if (_lambaSorulur) return 'Şarj lambası yanıyor mu?';
    if (_yerlesti) return 'Yerleşti, motorlar durdu.';
    if (_gidiyor) return 'Robot kendisi gidiyor: ${_kmd.hal!.sarjYazisi ?? 'başlıyor.'}';
    return _yanasti ? _kmd.hal?.sarjYazisi : null;
  }

  Widget _hataEkrani(String h) => Scaffold(
    body: Zemin(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const RobotYuzu(ifade: Ifade.uzgun, egim: 11),
              const SizedBox(height: 28),
              Text(h, textAlign: TextAlign.center, style: Yazi.govde),
              const Spacer(),
              AnaDugme('Geri dön', onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Test ekranının görünüşü; kameradan ayrı durur ki kamerasız da denenebilsin.
class TestGorunumu extends StatelessWidget {
  const TestGorunumu({
    super.key,
    required this.yatay,
    required this.kamera,
    required this.hareket,
    required this.durum,
    required this.gorev,
    required this.yon,
    required this.yonSec,
    this.rapor,
    this.raporAc,
    this.bilgi,
    this.gidis,
    this.sarjaGit,
    this.lambaYandi,
    this.eldiveneGec,
    required this.sure,
    required this.simdi,
    required this.kutu,
    required this.sarjBasladi,
    required this.engel,
    required this.basla,
    required this.bitir,
    required this.kapat,
  });
  final bool yatay, sarjBasladi;
  final Widget kamera;
  final Hareket hareket;
  final Durum? durum;
  final Gorev gorev;
  final Yon yon;
  final ValueChanged<Yon>? yonSec;
  final Rapor? rapor;
  final VoidCallback? raporAc;
  final String? bilgi, gidis;
  final VoidCallback? sarjaGit, lambaYandi, eldiveneGec;
  final double? sure; // test sürmüyorsa null
  final (double, double)? simdi;
  final bool? kutu;
  final String? engel;
  final VoidCallback basla, bitir;
  final VoidCallback? kapat;

  /// Dikte 1,75 metreden yalnız 1,3 metrelik yer görünür, 1 metrelik yol zor sığar.
  String? get _uyari {
    if (sure != null) return gidis;
    final dik = !yatay && (gorev == Gorev.tam || (gorev == Gorev.yon && yon.duz));
    return engel ?? bilgi ?? (dik ? 'Telefonu yan tut. Dik tutunca 1 metrelik yol ekrana zor sığar.' : null);
  }

  /// Denetimler görüntünün üstünde değil dışında durur (dikte altta, yatayda sağda), robotun önü kapanmaz.
  /// Görüntünün üstünde yalnız durum çubuğu, test yokken de uyarı ve son sonuç vardır.
  @override
  Widget build(BuildContext context) {
    final goruntu = Stack(
      fit: StackFit.expand,
      children: [
        kamera,
        SafeArea(
          right: !yatay,
          bottom: false,
          left: false,
          minimum: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: _ust()),
              const Spacer(),
              if (_uyari case final u?)
                Center(
                  child: Cam(
                    koyu: true,
                    kose: 18,
                    ic: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(u, textAlign: TextAlign.center, style: Yazi.kucuk.copyWith(color: Renk.krem)),
                  ),
                ),
              if ((sure == null ? eldiveneGec : lambaYandi ?? sarjaGit) case final f?) ...[
                const SizedBox(height: 8),
                Center(
                  child: Basilir(
                    onTap: f,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      decoration: BoxDecoration(color: Renk.krem, borderRadius: BorderRadius.circular(18)),
                      child: Text(sure == null ? 'Eldivene geç' : lambaYandi != null ? 'Lamba yandı' : 'Şarja git', style: Yazi.kalin.copyWith(color: Renk.yazi)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (rapor case final r? when sure == null) ...[const SizedBox(height: 8), Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: _sonuc(r)))],
            ],
          ),
        ),
      ],
    );
    final kirmizi = KayitDugmesi(kayitta: sure != null, onTap: sure != null ? bitir : (engel == null ? basla : null));
    if (yatay) {
      return SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            Expanded(child: goruntu),
            SafeArea(
              left: false,
              right: false,
              minimum: const EdgeInsets.symmetric(vertical: 10),
              child: SizedBox(
                width: 116,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: 104,
                            child: Column(
                              children: [
                                _olcum(),
                                const SizedBox(height: 10),
                                _degerler(),
                                if (gorev == Gorev.yon) ...[const SizedBox(height: 12), _yonler(ikili: true)],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      kirmizi,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(child: goruntu),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Column(
              children: [
                if (gorev == Gorev.yon) ...[_yonler(ikili: false), const SizedBox(height: 8)],
                Row(
                  children: [
                    Expanded(child: _sigdir(Alignment.centerLeft, SizedBox(width: 116, child: _olcum()))),
                    const SizedBox(width: 12),
                    kirmizi,
                    const SizedBox(width: 12),
                    Expanded(child: _sigdir(Alignment.centerRight, SizedBox(width: 104, child: _degerler()))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sigdir(Alignment a, Widget w) => SizedBox(height: 80, child: FittedBox(fit: BoxFit.scaleDown, alignment: a, child: w));

  Widget _ust() {
    final sn = sure?.floor();
    final ifade = hareket == Hareket.yok || durum?.dengede == false ? Ifade.uzgun : (sn == null ? Ifade.mutlu : Ifade.dikkat);
    return Row(
      children: [
        if (kapat != null) ...[CamDugme(Icons.close_rounded, 'Kapat', koyu: true, onTap: kapat!), const SizedBox(width: 8)],
        Expanded(
          child: Cam(
            koyu: true,
            kose: 24,
            ic: const EdgeInsets.fromLTRB(10, 5, 14, 5),
            child: Row(
              children: [
                RobotYuzu(ifade: ifade, egim: durum?.egim ?? 0, pil: durum?.doluluk, sarj: durum?.sarj ?? false, genislik: 42),
                const SizedBox(width: 10),
                Expanded(child: Text(hareket.yazi, maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.kalin)),
                if (sn != null) ...[
                  const Icon(Icons.fiber_manual_record, size: 12, color: Renk.kalp),
                  const SizedBox(width: 5),
                  Text('${sn ~/ 60}:${(sn % 60).toString().padLeft(2, '0')}', style: Yazi.kalin),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _olcum() {
    final s = sure ?? 0;
    switch (gorev) {
      case Gorev.denge:
        return Olcek(ad: 'Ayakta', yazi: tr(s, 0), birim: 'sn', deger: s, son: 30, isaretler: const [0, 15, 30]);
      case Gorev.yon when !yon.duz:
        final x = (simdi?.$2 ?? 0) * (yon == Yon.sol ? 1 : -1);
        return Olcek(ad: 'Dönülen açı', yazi: tr(x, 0), birim: '°', deger: x, son: 150, hedef: const (70, 110), isaretler: const [0, 70, 110]);
      case Gorev.yon:
        final x = (simdi?.$1 ?? 0) * (yon == Yon.ileri ? 1 : -1);
        return Olcek(ad: 'Gidilen yol', yazi: tr(x, 2), birim: 'm', deger: x, son: 1.5, hedef: const (.8, 1.2), isaretler: const [0, .8, 1.2]);
      case Gorev.sarj:
        return _yazili('Şarj', sarjBasladi ? 'Başladı' : 'Bekleniyor');
      case Gorev.tam:
        return sarjBasladi ? _yazili('Şarj', 'Başladı') : _yazili('Gidilen yol', '${tr(simdi?.$1 ?? 0, 2)} m');
    }
  }

  Widget _yazili(String ad, String deger) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(ad, style: Yazi.kucuk),
      SizedBox(
        width: double.infinity,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(deger, style: Yazi.buyuk)),
      ),
    ],
  );

  Widget _degerler() => Column(
    children: [
      _deger('Eğim', durum == null ? '–' : '${tr(durum!.egim, 1)}°'),
      _deger('Şarj', switch (durum?.sarj) {
        true => 'Var',
        false => 'Yok',
        null => '–',
      }),
      _deger('Kutu', switch (kutu) {
        true => 'Yerinde',
        false => 'Düştü',
        null => '–',
      }),
    ],
  );

  Widget _deger(String ad, String x) => Row(
    children: [
      Text(ad, style: Yazi.kucuk),
      const SizedBox(width: 6),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(x, style: Yazi.kalin.copyWith(fontSize: 15)),
        ),
      ),
    ],
  );

  /// Dikte tek sıra, dar yan şeritte iki sıra.
  Widget _yonler({required bool ikili}) {
    Widget biri(Yon y) => Expanded(
      child: Basilir(
        secili: y == yon,
        onTap: yonSec == null ? null : () => yonSec!(y),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(color: y == yon ? Renk.krem : Renk.cam, borderRadius: BorderRadius.circular(12)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(y.ad, style: Yazi.kucuk.copyWith(fontWeight: FontWeight.w600, color: y == yon ? Renk.yazi : Renk.krem)),
          ),
        ),
      ),
    );
    Widget sira(List<Yon> l) => Row(
      children: [
        for (final (i, y) in l.indexed) ...[if (i > 0) const SizedBox(width: 6), biri(y)],
      ],
    );
    return ikili ? Column(children: [sira(const [Yon.ileri, Yon.geri]), const SizedBox(height: 6), sira(const [Yon.sol, Yon.sag])]) : sira(Yon.values);
  }

  /// Son testin sonucu; dokununca raporu açılır.
  Widget _sonuc(Rapor r) => Basilir(
    onTap: raporAc,
    child: Cam(
      koyu: true,
      kose: 20,
      ic: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Text(r.gecti ? 'Geçti' : 'Kaldı', style: Yazi.baslik.copyWith(fontSize: 22, color: r.gecti ? Renk.gecti : Renk.kaldi)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(r.neden, maxLines: 3, overflow: TextOverflow.ellipsis, style: Yazi.kucuk.copyWith(color: Renk.krem)),
          ),
          const SizedBox(width: 6),
          Text('Rapor', style: Yazi.kucuk.copyWith(color: Renk.karamel, fontWeight: FontWeight.w600)),
          const Icon(Icons.chevron_right_rounded, color: Renk.karamel),
        ],
      ),
    ),
  );
}

/// Sayı ve altında hedef aralığı işaretli çubuk. Hedefe girince çubuk yeşile döner.
class Olcek extends StatelessWidget {
  const Olcek({super.key, required this.ad, required this.yazi, required this.birim, required this.deger, required this.son, this.hedef, required this.isaretler});
  final String ad, yazi, birim;
  final double deger, son;
  final (double, double)? hedef;
  final List<double> isaretler;

  @override
  Widget build(BuildContext context) {
    final h = hedef, tamam = h == null ? deger >= son : deger >= h.$1 && deger <= h.$2;
    Widget cubuk(double sol, double en, Color r) => Positioned(
      left: sol,
      width: en,
      top: 0,
      height: 8,
      child: DecoratedBox(
        decoration: BoxDecoration(color: r, borderRadius: BorderRadius.circular(4)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ad, style: Yazi.kucuk),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: yazi,
              style: Yazi.buyuk.copyWith(height: 1.1, color: tamam ? Renk.gecti : Renk.krem, fontFeatures: const [FontFeature.tabularFigures()]),
              children: [TextSpan(text: birim == '°' ? birim : ' $birim', style: Yazi.kalin.copyWith(color: Renk.soluk))],
            ),
          ),
        ),
        const SizedBox(height: 5),
        LayoutBuilder(
          builder: (_, k) {
            final g = k.maxWidth;
            double x(double v) => (v / son).clamp(0.0, 1.0) * g;
            return SizedBox(
              height: 26,
              child: Stack(
                children: [
                  cubuk(0, g, Renk.cam),
                  if (h != null) cubuk(x(h.$1), x(h.$2) - x(h.$1), const Color(0x808ED6A0)),
                  if (deger > 0) cubuk(0, x(deger).clamp(8.0, g), tamam ? Renk.gecti : Renk.karamel),
                  for (final v in isaretler)
                    Positioned(
                      left: (x(v) - 14).clamp(0.0, g - 28),
                      width: 28,
                      top: 10,
                      height: 16,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: v == 0 ? Alignment.centerLeft : (v == son ? Alignment.centerRight : Alignment.center),
                        child: Text(tr(v, v == v.roundToDouble() ? 0 : 1), style: Yazi.kucuk.copyWith(fontSize: 12)),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
