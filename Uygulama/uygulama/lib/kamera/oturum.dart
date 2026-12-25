/// Kamerayı ve kare bulucuyu birlikte açıp kapatır.
library;

import 'dart:async';
import 'package:camera/camera.dart';
import 'isaret.dart';

class KameraOturumu {
  KameraOturumu._(this.kamera, this.bulucu, this.odak);
  final CameraController kamera;
  final KareBulucu bulucu;
  final double odak;
  final _saat = Stopwatch()..start(); // telefonun saati değişse de süre bozulmaz
  double get simdi => _saat.elapsedMicroseconds / 1e6;

  static Future<KameraOturumu> ac(double odak) async {
    final hepsi = await availableCameras();
    if (hepsi.isEmpty) throw CameraException('kameraYok', 'Bu cihazda kamera yok');
    final arka = hepsi.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => hepsi.first);
    // 1080p: 5,5 cm'lik kare 2 metreden rahat bulunabiliyor. Ses kaydı istenmez, mikrofon izni gerekmez.
    final k = CameraController(arka, ResolutionPreset.veryHigh, enableAudio: false, imageFormatGroup: ImageFormatGroup.yuv420);
    try {
      await k.initialize();
      final o = KameraOturumu._(k, await KareBulucu.ac(), odak);
      await k.startImageStream(o._kare);
      return o;
    } catch (_) {
      await k.dispose();
      rethrow;
    }
  }

  void _kare(CameraImage g) => bulucu.ver(g, simdi, odak);

  Future<void> kaydaBasla() async {
    if (kamera.value.isStreamingImages) await kamera.stopImageStream();
    try {
      await kamera.startVideoRecording(onAvailable: _kare, enablePersistentRecording: false);
    } on CameraException {
      await kamera.startImageStream(_kare);
      rethrow;
    }
  }

  /// Kaydı bitirir, kareleri aramayı sürdürür: ardından yeni test başlatılabilir.
  Future<XFile> kaydiBitir() async {
    try {
      return await kamera.stopVideoRecording();
    } finally {
      if (!kamera.value.isStreamingImages) await kamera.startImageStream(_kare);
    }
  }

  Future<void> kapat() async {
    bulucu.kapat();
    await kamera.dispose();
  }
}

String kameraHatasi(Object e) => switch (e) {
      CameraException(code: 'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' || 'CameraAccessRestricted') =>
        'Kamera izni kapalı. Telefonun Ayarlar bölümünden ÇDTP Robot için kamerayı aç.',
      CameraException(:final description) => 'Kamera açılamadı: ${description ?? e.code}',
      _ => 'Kamera açılamadı: $e',
    };
