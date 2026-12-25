/// Görünüm: robotun kendisi gibi koyu kahve; kartlar buzlu cam, yazılar krem. Tek canlı şey robotun yüzü.
library;

import 'dart:math' as m;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class Renk {
  static const koyu = Color(0xFF1C100A), orta = Color(0xFF43271A), acik = Color(0xFF7A4A2D); // zemindeki geçiş
  static const krem = Color(0xFFFBF1E3), soluk = Color(0xFFD0B79F), karamel = Color(0xFFE8AC6B);
  static const govde = Color(0xFFA06A45), kep = Color(0xFF7F4D30), yanak = Color(0xFFCB8260), kalp = Color(0xFFFF4B4B); // yüz
  static const gecti = Color(0xFF8ED6A0), kaldi = Color(0xFFFF7A6B), yazi = Color(0xFF1C100A);
  static const cizgi = Color(0x24FBF1E3), cam = Color(0x1FFBF1E3);
}

ThemeData tema() => ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
          seedColor: Renk.acik, brightness: Brightness.dark, primary: Renk.karamel, onPrimary: Renk.yazi, surface: Renk.koyu, onSurface: Renk.krem, error: Renk.kaldi),
      scaffoldBackgroundColor: Renk.koyu,
      splashFactory: NoSplash.splashFactory,
      highlightColor: const Color(0x14FBF1E3),
      snackBarTheme: const SnackBarThemeData(backgroundColor: Renk.orta, contentTextStyle: Yazi.govde, behavior: SnackBarBehavior.floating),
    );

const _sayi = [FontFeature.tabularFigures()];

/// iPhone'un kendi yazı boyları (Large Title, Title, Headline, Body, Footnote). Yazı tipi telefonun kendisininki.
abstract final class Yazi {
  static const dev = TextStyle(fontSize: 52, height: 1.05, fontWeight: FontWeight.w800, letterSpacing: -1.4, color: Renk.krem, fontFeatures: _sayi);
  static const buyuk = TextStyle(fontSize: 34, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -.6, color: Renk.krem);
  static const baslik = TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.4, color: Renk.krem);
  static const kalin = TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w600, letterSpacing: -.2, color: Renk.krem, fontFeatures: _sayi);
  static const govde = TextStyle(fontSize: 17, height: 1.35, letterSpacing: -.2, color: Renk.krem);
  static const kucuk = TextStyle(fontSize: 14, height: 1.35, color: Renk.soluk, fontFeatures: _sayi);
}

/// Ekranın zemini: robotun arkasından vuran sıcak ışık.
class Zemin extends StatelessWidget {
  const Zemin({super.key, required this.child, this.isik = Renk.acik});
  final Widget child;
  final Color isik;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: const Alignment(0, -.72), radius: 1.25, colors: [isik, Color.lerp(isik, Renk.koyu, .55)!, Renk.koyu], stops: const [0, .45, 1]),
          ),
          child: SizedBox.expand(child: child),
        ),
      );
}

/// Buzlu cam kart.
class Cam extends StatelessWidget {
  const Cam({super.key, required this.child, this.kose = 26, this.ic = const EdgeInsets.all(16), this.koyu = false});
  final Widget child;
  final double kose;
  final EdgeInsets ic;
  final bool koyu; // kamera görüntüsünün üstünde yazı okunsun diye
  @override
  Widget build(BuildContext context) => ClipRSuperellipse(
        borderRadius: BorderRadius.circular(kose),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: koyu ? const Color(0xB82A1810) : Renk.cam,
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(kose), side: const BorderSide(color: Renk.cizgi)),
            ),
            child: Material(type: MaterialType.transparency, child: Padding(padding: ic, child: child)),
          ),
        ),
      );
}

/// Basınca hafifçe küçülür, telefon tık diye titrer.
class Basilir extends StatefulWidget {
  const Basilir({super.key, required this.onTap, required this.child, this.etiket, this.secili});
  final VoidCallback? onTap;
  final Widget child;
  final String? etiket;
  final bool? secili;
  @override
  State<Basilir> createState() => _BasilirState();
}

class _BasilirState extends State<Basilir> {
  bool _b = false;
  void _yaz(bool b) {
    if (widget.onTap != null || !b) setState(() => _b = b);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: widget.onTap != null,
        label: widget.etiket,
        selected: widget.secili,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _yaz(true),
          onTapUp: (_) => _yaz(false),
          onTapCancel: () => _yaz(false),
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onTap!();
                },
          child: AnimatedScale(scale: _b ? .96 : 1, duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 140), curve: Curves.easeOut, child: widget.child),
        ),
      );
}

/// Ekranın tek ana düğmesi.
class AnaDugme extends StatelessWidget {
  const AnaDugme(this.yazi, {super.key, required this.onTap, this.ikon});
  final String yazi;
  final IconData? ikon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final renk = onTap == null ? Renk.soluk : Renk.yazi;
    return Basilir(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(color: onTap == null ? Renk.cam : Renk.krem, borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (ikon != null) ...[Icon(ikon, color: renk, size: 22), const SizedBox(width: 8)],
          Flexible(child: Text(yazi, textAlign: TextAlign.center, style: Yazi.kalin.copyWith(color: renk))),
        ]),
      ),
    );
  }
}

/// Eldivenin robota bağlı olup olmadığı ve o an verdiği komut.
class EldivenSatiri extends StatelessWidget {
  const EldivenSatiri(this.bagli, this.yazi, {super.key});
  final bool? bagli;
  final String yazi;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(bagli == true ? Icons.back_hand_rounded : Icons.do_not_touch_rounded, size: 18, color: bagli == true ? Renk.gecti : Renk.soluk),
        const SizedBox(width: 8),
        Flexible(child: Text(yazi, style: Yazi.kucuk.copyWith(color: bagli == true ? Renk.gecti : Renk.soluk))),
      ]);
}

/// Yuvarlak cam düğme (geri, raporlar, ayarlar).
class CamDugme extends StatelessWidget {
  const CamDugme(this.ikon, this.etiket, {super.key, required this.onTap, this.koyu = false});
  final bool koyu;
  final IconData ikon;
  final String etiket;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Basilir(
        onTap: onTap,
        etiket: etiket,
        child: Cam(koyu: koyu, kose: 22, ic: EdgeInsets.zero, child: SizedBox.square(dimension: 44, child: Icon(ikon, color: Renk.krem, size: 22))),
      );
}

/// iPhone kamerasındaki gibi kayıt düğmesi: beyaz halka içinde kırmızı daire; kayıtta küçülüp kare olur.
class KayitDugmesi extends StatelessWidget {
  const KayitDugmesi({super.key, required this.kayitta, required this.onTap});
  final bool kayitta;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Basilir(
        onTap: onTap,
        etiket: kayitta ? 'Testi bitir' : 'Testi başlat',
        child: AnimatedOpacity(
          opacity: onTap == null ? .35 : 1,
          duration: const Duration(milliseconds: 200),
          child: Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Renk.krem, width: 4)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: kayitta ? 30 : 60,
              height: kayitta ? 30 : 60,
              decoration: BoxDecoration(color: Renk.kalp, borderRadius: BorderRadius.circular(kayitta ? 8 : 30)),
            ),
          ),
        ),
      );
}

/// Yüzün çevresinde dolan halka: süre, yol ya da sonuç.
class Halka extends StatelessWidget {
  const Halka({super.key, required this.oran, required this.renk, required this.child, this.boy = 230, this.kalin = 12});
  final double oran, boy, kalin;
  final Color renk;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: oran.clamp(0.0, 1.0)),
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 900),
        curve: Curves.easeOutCubic,
        builder: (_, o, c) => CustomPaint(painter: _HalkaBoya(o, renk, kalin), child: SizedBox.square(dimension: boy, child: Center(child: c))),
        child: child,
      );
}

class _HalkaBoya extends CustomPainter {
  const _HalkaBoya(this.oran, this.renk, this.kalin);
  final double oran, kalin;
  final Color renk;
  @override
  void paint(Canvas c, Size s) {
    final r = (Offset.zero & s).deflate(kalin / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kalin
      ..strokeCap = StrokeCap.round
      ..color = Renk.cam;
    c.drawArc(r, 0, 2 * m.pi, false, p);
    if (oran > 0) c.drawArc(r, -m.pi / 2, 2 * m.pi * oran, false, p..color = renk);
  }

  @override
  bool shouldRepaint(_HalkaBoya o) => o.oran != oran || o.renk != renk;
}

/// Büyük başlıklı alt ekran (Raporlar, Ayarlar).
class Sayfa extends StatelessWidget {
  const Sayfa({super.key, required this.baslik, required this.cocuklar});
  final String baslik;
  final List<Widget> cocuklar;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Zemin(
          isik: Renk.orta,
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              Align(alignment: Alignment.centerLeft, child: CamDugme(Icons.arrow_back_ios_new_rounded, 'Geri', onTap: () => Navigator.of(context).pop())),
              const SizedBox(height: 16),
              Text(baslik, style: Yazi.buyuk),
              const SizedBox(height: 20),
              ...cocuklar,
            ]),
          ),
        ),
      );
}
