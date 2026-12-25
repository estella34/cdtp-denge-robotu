// Sahte kamera ve sahte robotla test ekranının gerçek akışı: başlat, yön değiştir (iptal), yeniden başlat, bitir.
import 'dart:async';
import 'dart:io';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:cdtp_robot/cekirdek/karar.dart';
import 'package:cdtp_robot/cekirdek/rapor.dart';
import 'package:cdtp_robot/ekran/test.dart';
import 'package:cdtp_robot/gorunum/tema.dart';
import 'package:cdtp_robot/main.dart';
import 'package:cdtp_robot/robot/baglanti.dart';
import 'package:cdtp_robot/robot/kumanda.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv.dart' as cv;
import 'package:shared_preferences/shared_preferences.dart';

class SahteKamera extends CameraPlatform {
  SahteKamera(this.klasor);
  final Directory klasor;
  StreamController<CameraImageData>? _akis;
  void Function(CameraImageData)? _kayit;
  final videolar = <File>[];
  bool get kaydediyor => _kayit != null;

  void kare(CameraImageData g) {
    _kayit?.call(g);
    _akis?.add(g);
  }

  @override
  Future<List<CameraDescription>> availableCameras() async => const [CameraDescription(name: 'arka', lensDirection: CameraLensDirection.back, sensorOrientation: 90)];
  @override
  Future<int> createCameraWithSettings(CameraDescription c, MediaSettings m) async => 1;
  @override
  Future<void> initializeCamera(int id, {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {}
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) => Stream.value(CameraInitializedEvent(id, 1920, 1080, ExposureMode.auto, false, FocusMode.auto, false));
  @override
  Stream<CameraErrorEvent> onCameraError(int id) => StreamController<CameraErrorEvent>().stream;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() => const Stream.empty();
  @override
  bool supportsImageStreaming() => true;
  @override
  Stream<CameraImageData> onStreamedFrameAvailable(int id, {CameraImageStreamOptions? options}) {
    if (_akis != null) throw PlatformException(code: 'zaten', message: 'görüntü zaten akıyor');
    return (_akis = StreamController(onCancel: () => _akis = null)).stream;
  }

  @override
  Future<void> prepareForVideoRecording() async {}
  @override
  Future<void> startVideoCapturing(VideoCaptureOptions o) async => _kayit = o.streamCallback;
  @override
  Future<XFile> stopVideoRecording(int id) async {
    _kayit = null;
    final f = File('${klasor.path}/v${videolar.length}.mp4')..writeAsStringSync('video');
    videolar.add(f);
    return XFile(f.path);
  }

  @override
  Widget buildPreview(int id) => const SizedBox.expand();
  @override
  Future<void> dispose(int id) async {}
}

class SahteBaglanti extends RobotBaglantisi {
  SahteBaglanti() : super(RobotBaglantisi.varsayilan);
  @override
  Durum? get durum => const Durum(1, true, null, null);
}

class SahteKumanda extends Kumanda {
  SahteKumanda() : super('http://yok');
  RobotHali h = const RobotHali(is_: Is.dengede, yanasma: 0, not: 'Istasyona yerlesti (eski denemeden)');
  final komutlar = <String>[];
  @override
  RobotHali? get hal => h;
  @override
  void basla() {}
  @override
  Future<bool> gonder(String komut, [Map<String, String> ek = const {}]) async {
    komutlar.add('$komut ${ek['v']}');
    return true;
  }
}

Future<(Ortak, SahteKamera, Directory, Future<void> Function(bool Function()))> kur(WidgetTester t) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(844, 390);
  addTearDown(t.view.reset);
  final k = Directory.systemTemp.createTempSync('cdtp_akis');
  addTearDown(() => k.deleteSync(recursive: true));
  SharedPreferences.setMockInitialValues({'odak': 1500 / 1920});
  t.binding.defaultBinaryMessenger.setMockMessageHandler('dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle', (_) async => const StandardMessageCodec().encodeMessage([null]));
  final kamera = SahteKamera(k);
  CameraPlatform.instance = kamera;
  final ortak = Ortak(SahteBaglanti(), RaporDeposu(Directory('${k.path}/raporlar')), await SharedPreferences.getInstance());
  final im = cv.imread('test/goruntu/sag.png', flags: cv.IMREAD_GRAYSCALE), y = Uint8List.fromList(im.data);
  final g = CameraImageData(
    format: const CameraImageFormat(ImageFormatGroup.yuv420, raw: 0),
    planes: [CameraImagePlane(bytes: y, bytesPerRow: im.cols)],
    width: im.cols,
    height: im.rows,
  );
  Future<void> aksin(bool Function() olana) async {
    for (var i = 0; i < 150; i++) {
      if (olana()) return;
      kamera.kare(g);
      ortak.robot.dinleyen?.call(ortak.robot.durum!);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 40));
    }
    fail('beklenen olmadı; ekranda: ${t.widgetList<Text>(find.byType(Text)).map((x) => x.data ?? x.textSpan?.toPlainText()).toList()}');
  }
  return (ortak, kamera, k, aksin);
}

void main() {
  testWidgets('yön değişince süren test iptal olur, kırmızı yeniden başlatır', (t) async {
    final (ortak, kamera, k, aksin) = await kur(t);
    bool var_(Finder f) => f.evaluate().isNotEmpty;
    bool acik(String ad) => t.widgetList<KayitDugmesi>(find.byType(KayitDugmesi)).any((d) => d.onTap != null && (d.kayitta ? 'Testi bitir' : 'Testi başlat') == ad);
    final kirmizi = find.byType(KayitDugmesi);

    await t.pumpWidget(MaterialApp(theme: tema(), home: TestEkrani(ortak, Gorev.yon)));
    await aksin(() => acik('Testi başlat'));

    // ileri testi başlar, yarıda Geri seçilir
    await t.tap(kirmizi);
    await aksin(() => acik('Testi bitir'));
    expect(kamera.kaydediyor, isTrue);
    await t.tap(find.text('Geri'));
    await aksin(() => var_(find.textContaining('İleri testi iptal edildi')) && acik('Testi başlat'));
    expect(kamera.kaydediyor, isFalse);
    expect(kamera.videolar.single.existsSync(), isFalse, reason: 'iptal edilen testin videosu silinmeli');
    expect(Directory('${k.path}/raporlar').existsSync(), isFalse, reason: 'iptal edilen testin raporu olmamalı');

    // geri testi başlar, kırmızıyla bitirilir
    await t.tap(kirmizi);
    await aksin(() => acik('Testi bitir'));
    var n = 0;
    await aksin(() => ++n > 40); // robot yerinde duruyor
    await t.tap(kirmizi);
    await aksin(() => var_(find.text('Kaldı')) && acik('Testi başlat'));
    expect(find.text('Robot istenen yöne gitmedi'), findsOneWidget);
    final l = (await t.runAsync(ortak.depo.hepsi))!;
    expect(l.single.veri['yon'], 'Geri');
    expect(l.single.video, isNotNull);

    // ekrandan çıkmadan üçüncü test
    await t.tap(find.text('Sola'));
    await aksin(() => !var_(find.text('Kaldı')) && acik('Testi başlat'));
    await t.tap(kirmizi);
    await aksin(() => acik('Testi bitir'));
    expect(find.text('Dönülen açı'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
  });

  testWidgets('şarj testinde robot kendisi gider, motorlar durup lamba onaylanınca geçer', (t) async {
    final (ortak, _, _, aksin) = await kur(t);
    final r = SahteKumanda();
    bool var_(String y) => find.textContaining(y).evaluate().isNotEmpty;
    RobotHali hal(int asama, String not, [Is is_ = Is.dengede]) => RobotHali(is_: is_, yanasma: asama, not: not);
    await t.pumpWidget(MaterialApp(theme: tema(), home: TestEkrani(ortak, Gorev.sarj, kumanda: r)));
    await aksin(() => var_('Şu an eldiven sürüyor') && t.widgetList<KayitDugmesi>(find.byType(KayitDugmesi)).any((d) => d.onTap != null));
    await t.tap(find.byType(KayitDugmesi));
    await aksin(() => r.komutlar.contains('yanas 1'));
    expect(var_('Lamba yandı'), isFalse, reason: 'önceki denemenin yazısı yerleşti sayılmamalı');
    r.h = hal(3, 'Istasyona gidiyor');
    await aksin(() => var_('Robot kendisi gidiyor: İstasyona gidiyor.'));
    expect(var_('Lamba yandı'), isFalse);
    r.h = hal(5, 'Istasyona yaslandi, motorlar durdu', Is.kapali);
    await aksin(() => var_('Lamba yandı'));
    await t.tap(find.text('Lamba yandı'));
    var n = 0;
    await aksin(() => ++n > 35); // yerleşme kesinleşmeden test bitmez
    expect(var_('Geçti'), isFalse);
    r.h = hal(0, 'Istasyona yerlesti. Lamba yaniyorsa sarj oluyor', Is.kapali);
    await aksin(() => var_('Geçti'));
    final l = (await t.runAsync(ortak.depo.hepsi))!;
    expect((l.single.veri['sarj'], l.single.veri['sarjOnay']), (true, true));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
