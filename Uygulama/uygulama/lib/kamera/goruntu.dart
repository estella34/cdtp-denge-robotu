/// Kamera görüntüsü, bulunan karelerin çerçevesi ve robotun yerdeki izi.
library;

import 'dart:io' show Platform;
import 'dart:math' as m;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import '../gorunum/tema.dart';
import 'isaret.dart';

/// Robotun yerini görüntü üzerinde gösteren nokta (piksel).
Offset? izdusum(Bulunan b, double odak) {
  final p = b.poz?.yer;
  if (p == null || p[2] <= 0) return null;
  final f = odak * m.max(b.genislik, b.yukseklik);
  return Offset(f * p[0] / p[2] + b.genislik / 2, f * p[1] / p[2] + b.yukseklik / 2);
}

class KameraGoruntusu extends StatelessWidget {
  const KameraGoruntusu(this.kamera, {super.key, this.son, this.iz = const []});
  final CameraController kamera;
  final Bulunan? son;
  final List<Offset> iz;

  /// İşlenen görüntü ekrandakine göre kaç derece dönük? iOS genelde çevrilmiş, Android ham verir.
  int _donukluk(bool yatay) {
    final b = son;
    if (b == null) return 0;
    if (!Platform.isAndroid) return (b.genislik > b.yukseklik) == yatay ? 0 : 90;
    final cihaz = switch (kamera.value.deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    return (kamera.description.sensorOrientation - cihaz + 360) % 360;
  }

  @override
  Widget build(BuildContext context) {
    final yatay = MediaQuery.orientationOf(context) == Orientation.landscape;
    final o = kamera.value.previewSize ?? const Size(1920, 1080);
    // Görüntünün tamamı gösterilir: robot kenardan çıkıyorsa kullanıcı bunu görsün.
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: FittedBox(
          child: SizedBox(
            width: yatay ? o.longestSide : o.shortestSide,
            height: yatay ? o.shortestSide : o.longestSide,
            child: CameraPreview(kamera, child: CustomPaint(painter: _Cizim(son, iz, _donukluk(yatay)))),
          ),
        ),
      ),
    );
  }
}

class _Cizim extends CustomPainter {
  _Cizim(this.son, this.iz, this.donuk);
  final Bulunan? son;
  final List<Offset> iz;
  final int donuk;

  @override
  void paint(Canvas c, Size s) {
    final b = son;
    if (b == null) return;
    final k = s.longestSide * .004;
    Offset ekran(Offset p) {
      final x = p.dx / b.genislik, y = p.dy / b.yukseklik;
      final (u, v) = switch (donuk) { 90 => (1 - y, x), 180 => (1 - x, 1 - y), 270 => (y, 1 - x), _ => (x, y) };
      return Offset(u * s.width, v * s.height);
    }

    final nokta = Paint()..color = Renk.karamel;
    for (final p in iz) {
      c.drawCircle(ekran(p), k * 1.2, nokta);
    }
    if (iz.isNotEmpty) c.drawCircle(ekran(iz.first), k * 2.2, Paint()..color = Colors.white);
    for (final MapEntry(:key, :value) in b.kareler.entries) {
      if (!robotKareleri.containsKey(key) && !kutuEtiketleri.contains(key) && key != istasyonNo) continue;
      c.drawPath(
          Path()..addPolygon([for (final p in value) ekran(p)], true),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = k
            ..strokeJoin = StrokeJoin.round
            ..color = robotKareleri.containsKey(key) ? Renk.karamel : Renk.gecti);
    }
  }

  @override
  bool shouldRepaint(_Cizim o) => true;
}
