/// Robotun yüzü. Ölçüler şasideki yüz parçasından (robot.py, mm). Robot eğilince yüz de eğilir,
/// kepteki kalp pil kadar dolar.
library;

import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'tema.dart';

enum Ifade { mutlu, dikkat, uzgun }

class RobotYuzu extends StatelessWidget {
  const RobotYuzu({super.key, required this.ifade, this.egim = 0, this.pil, this.sarj = false, this.genislik = 200});
  final Ifade ifade;
  final double egim; // derece
  final double? pil; // 0–1; bilinmiyorsa kalp boş
  final bool sarj;
  final double genislik;

  @override
  Widget build(BuildContext context) {
    final sakin = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Robotun yüzü',
      image: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: egim.clamp(-35.0, 35.0)),
        duration: sakin ? Duration.zero : const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        builder: (_, e, _) => Transform.rotate(
          angle: e * m.pi / 180,
          alignment: const Alignment(0, 1.6),
          child: CustomPaint(size: Size(genislik, genislik * 102 / 132), painter: _Boya(ifade, pil, sarj)),
        ),
      ),
    );
  }
}

class _Boya extends CustomPainter {
  const _Boya(this.ifade, this.pil, this.sarj);
  final Ifade ifade;
  final double? pil;
  final bool sarj;

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 132);
    c.translate(66, 6);
    Paint dolu(Color r) => Paint()..color = r;
    Paint cizgi(Color r) => Paint()
      ..color = r
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;

    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-54, 30, 108, 61), const Radius.circular(14)), dolu(Renk.govde));

    // Kaşlar: her biri başlangıç, kıvrım, bitiş
    final kas = switch (ifade) {
      Ifade.mutlu => const [Offset(-23, 44), Offset(-14, 39), Offset(-6, 43.5), Offset(7, 42), Offset(15, 37), Offset(24, 41.5)],
      Ifade.dikkat => const [Offset(-23, 41), Offset(-14, 35), Offset(-6, 40), Offset(6, 40), Offset(14, 35), Offset(23, 41)],
      Ifade.uzgun => const [Offset(-24, 45), Offset(-15, 42), Offset(-6, 39), Offset(6, 39), Offset(15, 42), Offset(24, 45)],
    };
    for (final i in const [0, 3]) {
      c.drawPath(
          Path()
            ..moveTo(kas[i].dx, kas[i].dy)
            ..quadraticBezierTo(kas[i + 1].dx, kas[i + 1].dy, kas[i + 2].dx, kas[i + 2].dy),
          cizgi(Renk.kalp));
    }

    final bakis = switch (ifade) { Ifade.mutlu => const Offset(-1.8, 1.5), Ifade.dikkat => Offset.zero, Ifade.uzgun => const Offset(0, 3) };
    for (final x in const [-13.0, 13.0]) {
      final o = Offset(x, 59);
      c.drawCircle(o, 12.6, dolu(Renk.kalp));
      c.drawCircle(o, 10.2, dolu(Colors.white));
      c.drawCircle(o + bakis, 6.4, dolu(Renk.yazi));
      c.drawCircle(o + bakis + const Offset(2.5, -1.8), 2, dolu(Colors.white));
      c.drawCircle(Offset(x < 0 ? -38 : 38, 70), 5.5, dolu(Renk.yanak));
    }

    switch (ifade) {
      case Ifade.mutlu:
        c.drawPath(
            Path()
              ..moveTo(-14.6, 74.4)
              ..arcToPoint(const Offset(14.6, 74.4), radius: const Radius.circular(20), clockwise: false),
            cizgi(Renk.yazi));
        c.drawPath(
            Path()
              ..moveTo(1.6, 79.6)
              ..lineTo(11.8, 77.4)
              ..quadraticBezierTo(13.6, 86.4, 7.4, 86.8)
              ..quadraticBezierTo(2.4, 87, 1.6, 79.6)
              ..close(),
            dolu(Renk.kalp));
      case Ifade.dikkat:
        c.drawOval(Rect.fromCenter(center: const Offset(0, 78), width: 9.2, height: 10), dolu(Renk.yazi));
      case Ifade.uzgun:
        c.drawPath(
            Path()
              ..moveTo(-12, 82)
              ..arcToPoint(const Offset(12, 82), radius: const Radius.circular(17)),
            cizgi(Renk.yazi));
    }

    // Hemşire kepi
    c.drawPath(
        Path()
          ..moveTo(-53, 36.5)
          ..lineTo(53, 36.5)
          ..lineTo(60, 11)
          ..quadraticBezierTo(61, 9, 58, 8)
          ..quadraticBezierTo(30, 0, 0, 0)
          ..quadraticBezierTo(-30, 0, -58, 8)
          ..quadraticBezierTo(-61, 9, -60, 11)
          ..close(),
        dolu(Renk.kep));
    c.drawPath(Path()..addPolygon(const [Offset(-53, 36.5), Offset(53, 36.5), Offset(55.6, 27), Offset(-55.6, 27)], true), dolu(Renk.kalp));
    c.drawPath(Path()..addPolygon(const [Offset(-49.6, 34), Offset(49.6, 34), Offset(51, 29.4), Offset(-51, 29.4)], true), dolu(Renk.kep));
    for (final x in const [-42.0, -32.0, -22.0, 22.0, 32.0, 42.0]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 15), width: 5, height: 13), const Radius.circular(2.5)), dolu(Renk.krem));
    }

    // Kalp = pil
    final kalp = Path()
      ..moveTo(0, 22.5)
      ..cubicTo(-5, 18, -9.5, 14.6, -9.5, 10.2)
      ..cubicTo(-9.5, 7, -7.2, 5, -4.7, 5)
      ..cubicTo(-2.6, 5, -.9, 6.2, 0, 8)
      ..cubicTo(.9, 6.2, 2.6, 5, 4.7, 5)
      ..cubicTo(7.2, 5, 9.5, 7, 9.5, 10.2)
      ..cubicTo(9.5, 14.6, 5, 18, 0, 22.5)
      ..close();
    c.drawPath(kalp, dolu(const Color(0x55FBF1E3)));
    c.save();
    c.clipRect(Rect.fromLTRB(-10, 22.5 - 17.5 * (pil ?? 0), 10, 23));
    c.drawPath(kalp, dolu(Renk.kalp));
    c.restore();
    if (sarj) {
      c.drawPath(
          Path()..addPolygon(const [Offset(1.6, 6.5), Offset(-3.6, 14.6), Offset(-.4, 14.6), Offset(-1.6, 20), Offset(3.8, 11.8), Offset(.6, 11.8)], true),
          dolu(Colors.white));
    }
  }

  @override
  bool shouldRepaint(_Boya o) => o.ifade != ifade || o.pil != pil || o.sarj != sarj;
}
