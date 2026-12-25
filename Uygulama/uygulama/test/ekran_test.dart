// Ekranlar her boyda taşmadan çizilir, düğmeler doğru çalışır.
// Resimlerini almak için: GORSEL=/klasor flutter test test/ekran_test.dart (klasörde sahne.png ve sahne_dik.png varsa kamera görüntüsü yerine o çizilir)
import 'dart:io';
import 'dart:ui' as ui;
import 'package:cdtp_robot/cekirdek/karar.dart';
import 'package:cdtp_robot/cekirdek/rapor.dart';
import 'package:cdtp_robot/cekirdek/takip.dart';
import 'package:cdtp_robot/ekran/ana.dart';
import 'package:cdtp_robot/ekran/ayarlar.dart';
import 'package:cdtp_robot/ekran/gelistirici.dart';
import 'package:cdtp_robot/ekran/raporlar.dart';
import 'package:cdtp_robot/ekran/sonuc.dart';
import 'package:cdtp_robot/ekran/test.dart';
import 'package:cdtp_robot/gorunum/tema.dart';
import 'package:cdtp_robot/gorunum/yuz.dart';
import 'package:cdtp_robot/main.dart';
import 'package:cdtp_robot/robot/baglanti.dart';
import 'package:cdtp_robot/robot/kumanda.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final gorsel = Platform.environment['GORSEL'];

class SahteBaglanti extends RobotBaglantisi {
  SahteBaglanti(this.d) : super(RobotBaglantisi.varsayilan);
  final Durum? d;
  @override
  Durum? get durum => d;
  @override
  bool get bagli => d != null;
}

class SahteKumanda extends Kumanda {
  SahteKumanda(this._h) : super('http://yok') {
    ayarlar = {for (final (a, d) in const [('driveSpeed', 600.0), ('driveAccel', 600.0), ('turnSpeed', 510.0), ('maxSpeed', 1000.0), ('maxAccel', 2500.0), ('offset', -1.0), ('kp', 500.0), ('kd', 80.0), ('kv', 6.0), ('kx', 4.0)]) a: Ayar(d, -30, 9999)};
  }
  RobotHali? _h;
  final kollar = <(double, double)>[];
  int birakilan = 0;
  void degis(RobotHali h) {
    _h = h;
    notifyListeners();
  }

  @override
  RobotHali? get hal => _h;
  @override
  void basla() {}
  @override
  void kol(double ileri, double sag) => kollar.add((ileri, sag));
  @override
  void birak() => birakilan++;
}

const iyi = Durum(1.4, true, 11.9, false, eldiven: true, komut: 1), bilinmeyen = Durum(-.8, true, null, null);

Future<Ortak> ortak(Durum? d, [Directory? k]) async {
  SharedPreferences.setMockInitialValues({});
  return Ortak(SahteBaglanti(d), RaporDeposu(k ?? Directory('/yok')), await SharedPreferences.getInstance());
}

const boylar = {'iphone13': (Size(390, 844), 1.0), 'kucuk': (Size(320, 568), 1.0), 'buyukYazi': (Size(390, 844), 1.6), 'yatay': (Size(844, 390), 1.0), 'yatayKucuk': (Size(568, 320), 1.0)};

/// Ekranı her boyda çizer; taşma olursa test kalır.
Future<void> ciz(WidgetTester t, String ad, Widget Function(Size) w, {Iterable<String>? yalniz}) async {
  for (final b in yalniz ?? boylar.keys) {
    final (boy, yazi) = boylar[b]!;
    t.view
      ..devicePixelRatio = 2
      ..physicalSize = boy * 2
      ..padding = FakeViewPadding(top: boy.height > 600 ? 94 : 0, bottom: boy.height > 600 || b == 'yatay' ? 42 : 0, left: b == 'yatay' ? 94 : 0, right: b == 'yatay' ? 94 : 0);
    addTearDown(t.view.reset);
    final k = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: k,
      child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: tema(),
        builder: (c, x) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(yazi)), child: x!),
        home: w(boy),
      ),
    ));
    for (var i = 0; i < 4 || (i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 600));
    }
    expect(t.takeException(), isNull, reason: '$ad $b');
    for (final e in find.byType(KayitDugmesi).evaluate()) {
      final r = t.getRect(find.byWidget(e.widget));
      expect(r.top >= 0 && r.bottom <= boy.height, isTrue, reason: 'kırmızı düğme ekrandan taşıyor: $ad $b $r');
    }
    if (gorsel != null) {
      await t.runAsync(() async {
        final r = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final d = await r.toByteData(format: ui.ImageByteFormat.png);
        await File('$gorsel/${ad}_$b.png').writeAsBytes(d!.buffer.asUint8List());
      });
    }
  }
}

Widget testEkrani(Size s, Gorev g, {Yon yon = Yon.ileri, ValueChanged<Yon>? yonSec, Rapor? rapor, String? bilgi, double? sure, (double, double)? simdi, bool? kutu, String? engel, VoidCallback? basla, VoidCallback? bitir, String? gidis, VoidCallback? sarjaGit, VoidCallback? lamba, VoidCallback? eldivene}) => Scaffold(
      backgroundColor: Colors.black,
      body: TestGorunumu(
        yatay: s.width > s.height,
        kamera: Center(
          child: AspectRatio(key: kameraKutusu, aspectRatio: s.width > s.height ? 16 / 9 : 9 / 16, child: Image.file(sahne(s.width > s.height), fit: BoxFit.cover)),
        ),
        hareket: sure == null ? Hareket.dur : Hareket.ileri,
        durum: iyi,
        gorev: g,
        yon: yon,
        yonSec: yonSec ?? (_) {},
        rapor: rapor,
        raporAc: () {},
        bilgi: bilgi,
        gidis: gidis,
        sarjaGit: sarjaGit,
        lambaYandi: lamba,
        eldiveneGec: eldivene,
        sure: sure,
        simdi: simdi,
        kutu: kutu,
        sarjBasladi: false,
        engel: engel,
        basla: basla ?? () {},
        bitir: bitir ?? () {},
        kapat: sure == null ? () {} : null,
      ),
    );

File sahne(bool yatay) {
  final f = File('$gorsel/sahne${yatay ? '' : '_dik'}.png');
  return gorsel != null && f.existsSync() ? f : File('test/goruntu/sag.png');
}

const kameraKutusu = ValueKey('kamera');

Map<String, dynamic> kayit(bool gecti, String neden) => {
      'gecti': gecti, 'gorev': 'Yönlendirme', 'neden': neden, 'tarih': '2026-12-22T14:32:05', 'yon': 'İleri', 'kutu': gecti ? 'Yerinde' : 'Düştü', 'sarj': null, //
      'olcum': {'sure': 9.2, 'yol': .98, 'kayma': .99, 'donus': 3},
    };

void main() {
  setUpAll(() async {
    // Deneme yazı tipi gerçeğinden çok geniş; telefondakine yakın olsun diye Roboto yüklenir.
    final f = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    Future<ByteData> oku(String a) async => ByteData.sublistView(await File('$f/$a').readAsBytes());
    await (FontLoader('Roboto')..addFont(oku('Roboto-Regular.ttf'))..addFont(oku('Roboto-Medium.ttf'))..addFont(oku('Roboto-Bold.ttf'))..addFont(oku('Roboto-Black.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(oku('MaterialIcons-Regular.otf'))).load();
  });

  testWidgets('ana ekran her boyda sığar', (t) async {
    final o = await ortak(iyi), p = await ortak(null), q = await ortak(bilinmeyen);
    await ciz(t, 'ana', (_) => AnaEkran(o));
    await ciz(t, 'ana_kopuk', (_) => AnaEkran(p), yalniz: ['iphone13', 'kucuk']);
    await ciz(t, 'ana_bilinmeyen', (_) => AnaEkran(q), yalniz: ['iphone13']);
    expect(find.text('bilinmiyor'), findsNWidgets(2));
    final v = await ortak(const Durum(.4, true, null, true, pilTahmin: 80));
    await ciz(t, 'ana_tahmin', (_) => AnaEkran(v), yalniz: ['iphone13']);
    expect(find.text('~%80'), findsOneWidget);
    expect(find.text('şarj durumu'), findsOneWidget);
  });

  testWidgets('yön kamera ekranında seçilir, yalnız Yönlendirmede vardır', (t) async {
    Yon? secilen;
    await ciz(t, 'yon_sec', (s) => testEkrani(s, Gorev.yon, yonSec: (y) => secilen = y));
    await t.tap(find.text('Geri'));
    await t.pumpAndSettle();
    expect(secilen, Yon.geri);
    await ciz(t, 'yan_tut', (s) => testEkrani(s, Gorev.yon), yalniz: ['iphone13']);
    expect(find.textContaining('Telefonu yan tut'), findsOneWidget);
    await ciz(t, 'yan_tut', (s) => testEkrani(s, Gorev.yon), yalniz: ['yatay']);
    expect(find.textContaining('Telefonu yan tut'), findsNothing);
    await ciz(t, 'yon_sec_yok', (s) => testEkrani(s, Gorev.denge), yalniz: ['iphone13']);
    expect(find.text('Geri'), findsNothing);
  });

  testWidgets('biten testin sonucu kamera ekranında görünür', (t) async {
    Rapor r(bool g, String n) => Rapor({'no': 1, 'gecti': g, 'neden': n, 'gorev': 'Yönlendirme'});
    await ciz(t, 'test_sonuc', (s) => testEkrani(s, Gorev.yon, rapor: r(true, '0,98 m ileri gitti (0,80–1,20 m olmalı)')));
    expect(find.text('Geçti'), findsOneWidget);
    await ciz(t, 'test_sonuc_kaldi', (s) => testEkrani(s, Gorev.tam, rapor: r(false, 'Robot telefona sırtını döndü, kutu görülemedi. Telefonun yerini değiştir'), engel: 'İlaç kutusunun kareleri görünmüyor.'));
    await ciz(t, 'test_iptal', (s) => testEkrani(s, Gorev.yon, yon: Yon.geri, bilgi: 'İleri testi iptal edildi. Yeni test için kırmızıya bas.'));
    expect(find.textContaining('iptal'), findsOneWidget);
  });

  testWidgets('test ekranı her görevde ve her boyda sığar', (t) async {
    await ciz(t, 'test_bekliyor', (s) => testEkrani(s, Gorev.denge, engel: 'Robotun yanındaki kareyi kameraya göster'));
    await ciz(t, 'test_yol', (s) => testEkrani(s, Gorev.yon, sure: 7.4, simdi: (.74, 0), kutu: true));
    await ciz(t, 'test_hedefte', (s) => testEkrani(s, Gorev.yon, sure: 9.4, simdi: (1.01, 0), kutu: true), yalniz: ['iphone13']);
    await ciz(t, 'test_donus', (s) => testEkrani(s, Gorev.yon, yon: Yon.sol, sure: 5, simdi: (0, 84), kutu: true), yalniz: ['kucuk', 'yatay']);
    await ciz(t, 'test_sarj', (s) => testEkrani(s, Gorev.sarj, sure: 12, simdi: (.4, 0)));
    await ciz(t, 'test_sarj_lamba', (s) => testEkrani(s, Gorev.sarj, sure: 22, simdi: (.4, 0), gidis: 'Şarj lambası yanıyor mu?', lamba: () {}));
    expect(find.text('Lamba yandı'), findsOneWidget);
    await ciz(t, 'test_sarj_git', (s) => testEkrani(s, Gorev.tam, sure: 40, simdi: (.4, 0), gidis: 'İstasyonu bulamadı. IR ayarını ve istasyonun elektriğini kontrol et.', sarjaGit: () {}));
    expect(find.text('Şarja git'), findsOneWidget);
    await ciz(t, 'test_sarj_once', (s) => testEkrani(s, Gorev.sarj, bilgi: 'Şu an eldiven sürüyor. İstasyona 30 cm kala kırmızıya bas, gerisini robot yapar.'));
    await ciz(t, 'test_sarj_telefon', (s) => testEkrani(s, Gorev.sarj, bilgi: 'Şu an telefon sürüyor, eldiven çalışmaz.', eldivene: () {}));
    expect(find.text('Eldivene geç'), findsOneWidget);
    await ciz(t, 'test_tam', (s) => testEkrani(s, Gorev.tam, sure: 62, simdi: (.4, 0), kutu: false));
  });

  testWidgets('test sürerken görüntünün üstünde yalnız durum çubuğu vardır', (t) async {
    for (final g in Gorev.values) {
      for (final b in boylar.keys) {
        await ciz(t, 'acik_${g.name}', (s) => testEkrani(s, g, sure: 7, simdi: (.74, 40), kutu: true), yalniz: [b]);
        final k = t.getRect(find.byKey(kameraKutusu)), e = Offset.zero & boylar[b]!.$1;
        expect(k.left >= 0 && k.right <= e.right + .1 && k.top >= 0 && k.bottom <= e.bottom + .1, isTrue, reason: '$b $k');
        final kapali = [for (final x in find.byType(Cam).evaluate()) t.getRect(find.byWidget(x.widget)).intersect(k)].where((r) => r.width > 0 && r.height > 0);
        final alt = kapali.fold(k.top, (m, r) => r.bottom > m ? r.bottom : m), oran = (alt - k.top) / k.height;
        final alan = kapali.fold(0.0, (m, r) => m + r.width * r.height) / (k.width * k.height);
        if (g == Gorev.yon) debugPrint('OLCUM $b: görüntü ${k.width.round()}x${k.height.round()}, ekranın %${(100 * k.width * k.height / (e.width * e.height)).round()}i; kapalı alan %${(100 * alan).round()}, üstten %${(100 * oran).round()}');
        expect(oran, lessThan(.25), reason: '$b: durum çubuğu görüntünün üst çeyreğinden aşağı inmemeli');
        expect(t.getRect(find.byType(KayitDugmesi)).overlaps(k), isFalse, reason: '$b: kırmızı düğme görüntünün üstünde');
      }
    }
  });

  testWidgets('kayıt düğmesi: engel varken basılmaz, sonra başlatır, kayıtta bitirir', (t) async {
    var basla = 0, bitir = 0;
    Future<void> bas({String? engel, double? sure, required String etiket}) async {
      await ciz(t, 'dugme', (s) => testEkrani(s, Gorev.denge, engel: engel, sure: sure, basla: () => basla++, bitir: () => bitir++), yalniz: ['kucuk']);
      await t.tap(find.bySemanticsLabel(etiket));
      await t.pumpAndSettle();
    }

    await bas(engel: 'Robot görünmüyor', etiket: 'Testi başlat');
    expect((basla, bitir), (0, 0));
    await bas(etiket: 'Testi başlat');
    expect((basla, bitir), (1, 0));
    await bas(sure: 3, etiket: 'Testi bitir');
    expect((basla, bitir), (1, 1));
  });

  testWidgets('geliştirici seçenekleri her boyda sığar', (t) async {
    await ciz(t, 'gelistirici', (_) => GelistiriciEkrani(() => SahteKumanda(const RobotHali(is_: Is.dengede, egim: .4, kaydedilmedi: true, kaynak: Kaynak.telefon))));
    await ciz(t, 'gelistirici_eldiven', (_) => GelistiriciEkrani(() => SahteKumanda(const RobotHali(is_: Is.bekliyor, egim: 78, kaynak: Kaynak.eldiven, eldiven: true, komut: 1, eHiz: 55, eDonus: 20))));
    expect(find.text('Başlat'), findsNothing);
    expect(find.text('Dik tut'), findsOneWidget);
    expect(find.byType(SurusKolu), findsNothing);
    await ciz(t, 'gelistirici_tanit', (_) => GelistiriciEkrani(() => SahteKumanda(const RobotHali(is_: Is.kapali, kaynak: Kaynak.eldiven, eldiven: true, eDurum: 1))), yalniz: ['iphone13']);
    expect(find.text('Önce elini tanıt'), findsOneWidget);
    expect(find.text('Başlat'), findsOneWidget);
    await ciz(t, 'gelistirici_kapali', (_) => GelistiriciEkrani(() => SahteKumanda(const RobotHali(is_: Is.kapali, sifirlandi: false))), yalniz: ['iphone13']);
    expect(find.text('Sensör sıfırlanıyor'), findsOneWidget);
    expect(find.text('Elleme'), findsOneWidget);
    await ciz(t, 'gelistirici_sarj', (_) => GelistiriciEkrani(() => SahteKumanda(const RobotHali(is_: Is.dengede, kaynak: Kaynak.telefon, irOrta: true, irSol: false, yanasma: 3, not: 'Istasyona gidiyor'))));
    expect(find.text('Şarja gidiyor'), findsOneWidget);
    // Sürüş kolu parmağı yakaladığı için liste elle değil, konumu değiştirilerek kaydırılır.
    final liste = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var i = 0; i < 40 && find.text('Şarja gitmekten vazgeç').evaluate().isEmpty; i++) {
      liste.jumpTo(liste.pixels + 60);
      await t.pump();
    }
    expect(find.text('Görüyor', skipOffstage: false), findsOneWidget);
    expect(find.text('Görmüyor', skipOffstage: false), findsOneWidget);
    expect(find.text('Şarja gitmekten vazgeç', skipOffstage: false), findsOneWidget);
    await ciz(t, 'gelistirici_kopuk', (_) => GelistiriciEkrani(() => SahteKumanda(null)), yalniz: ['iphone13']);
    await t.pumpWidget(const SizedBox());
  });

  test('kamera ölçümü her kareyle aynı sonucu verir, eğik ve yabancı kareyi almaz', () {
    List<Offset> kare(double a, [double? b]) => [Offset.zero, Offset(a, 0), Offset(a, b ?? a), Offset(0, b ?? a)];
    // Odak .75, uzun kenar 1920, uzaklık 125 cm: kare = .75 * 1920 * boy / 1250 piksel.
    for (final (no, boy) in [(0, 45.0), (1, 55.0), (2, 50.0), (3, 55.0)]) {
      expect(1250 * kareOlcumu({no: kare(.75 * 1920 * boy / 1250)}, 1920)!, closeTo(.75, 1e-9));
    }
    expect(kareOlcumu({2: kare(60, 50)}, 1920), isNull);
    expect(kareOlcumu({10: kare(60), 20: kare(60)}, 1920), isNull);
  });

  testWidgets('kamera ölçümünde uzaklık elle seçilir, sınırı aşmaz', (t) async {
    var cm = 150;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 290, child: StatefulBuilder(builder: (_, yenile) => UzaklikSecici(cm, (x) => yenile(() => cm = x)))))));
    for (final d in ['−10', '−10', '−1', '−1', '−1', '−1', '−1']) {
      await t.tap(find.text(d));
      await t.pumpAndSettle();
    }
    expect(cm, 125);
    expect(find.text('125 cm'), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      await t.tap(find.text('−10'));
      await t.pumpAndSettle();
    }
    expect(cm, 50);
  });

  testWidgets('kol itilince sürer, bırakınca durur; dengede değilken çalışmaz', (t) async {
    final k = SahteKumanda(const RobotHali(is_: Is.dengede));
    await ciz(t, 'kol', (_) => GelistiriciEkrani(() => k), yalniz: ['iphone13']);
    final g = await t.startGesture(t.getCenter(find.byType(SurusKolu)));
    await g.moveBy(const Offset(0, -100));
    await t.pump();
    expect(k.kollar.last.$1, closeTo(1, .01));
    expect(k.kollar.last.$2, 0);
    if (gorsel == null) expect(t.getTopLeft(find.text('Geliştirici seçenekleri')).dy, greaterThan(0), reason: 'liste kaymamalı');
    await g.up();
    await t.pump();
    expect(k.birakilan, 1);
    final n = k.kollar.length;
    k.degis(const RobotHali(is_: Is.kapali));
    await t.pump();
    await t.drag(find.byType(SurusKolu), const Offset(0, -20), warnIfMissed: false);
    expect(k.kollar.length, n);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('uygulama simgesi çizilir', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1024, 1024);
    addTearDown(t.view.reset);
    final k = GlobalKey();
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: k,
        child: const DecoratedBox(
          decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.35), radius: .95, colors: [Color(0xFFFFF6E8), Color(0xFFF3DDBE), Color(0xFFE2BE92)])),
          child: Center(child: RobotYuzu(ifade: Ifade.mutlu, pil: 1, genislik: 800)),
        ),
      ),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    if (gorsel == null) return;
    await t.runAsync(() async {
      final r = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      await File('$gorsel/simge.png').writeAsBytes((await r.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });

  testWidgets('sonuç, raporlar ve ayarlar her boyda sığar', (t) async {
    final k = Directory.systemTemp.createTempSync('cdtp_ekran');
    addTearDown(() => k.deleteSync(recursive: true));
    final o = await ortak(iyi, k), bos = await ortak(null);
    final l = (await t.runAsync(() async => [
          await o.depo.kaydet(kayit(true, '0,98 m ileri gitti (0,80–1,20 m olmalı)')),
          await o.depo.kaydet(kayit(false, 'İlaç kutusu yerinden oynadı ya da düştü')),
        ]))!;
    await ciz(t, 'sonuc_gecti', (_) => SonucEkrani(o, l[0]));
    await t.scrollUntilVisible(find.textContaining('kilitli'), 200, scrollable: find.byType(Scrollable).first); // yatayda aşağıda kalır
    await ciz(t, 'sonuc_kaldi', (_) => SonucEkrani(o, l[1]));
    await ciz(t, 'raporlar', (_) => RaporlarEkrani(o));
    expect(find.text('Kaldı'), findsOneWidget);
    expect(find.text('Geçti'), findsOneWidget);
    await ciz(t, 'raporlar_bos', (_) => RaporlarEkrani(bos), yalniz: ['iphone13', 'yatay']);
    await ciz(t, 'ayarlar', (_) => AyarlarEkrani(o));
  });
}
