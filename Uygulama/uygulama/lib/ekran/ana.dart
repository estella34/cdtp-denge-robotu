import 'package:flutter/material.dart';
import '../cekirdek/karar.dart';
import '../gorunum/tema.dart';
import '../gorunum/yuz.dart';
import '../main.dart';
import '../robot/baglanti.dart';
import '../robot/kumanda.dart';
import 'ayarlar.dart';
import 'gelistirici.dart';
import 'raporlar.dart';
import 'test.dart';

const gorevIkon = {
  Gorev.denge: Icons.accessibility_new_rounded,
  Gorev.yon: Icons.near_me_rounded,
  Gorev.sarj: Icons.bolt_rounded,
  Gorev.tam: Icons.medication_rounded,
};

class AnaEkran extends StatefulWidget {
  const AnaEkran(this.ortak, {super.key});
  final Ortak ortak;
  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  Gorev _gorev = Gorev.denge;

  void _git(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final yatay = MediaQuery.orientationOf(context) == Orientation.landscape, alt = 96 + MediaQuery.paddingOf(context).bottom;
    final ust = Row(children: [
      CamDugme(Icons.sports_esports_rounded, 'Geliştirici seçenekleri', onTap: () => _git(GelistiriciEkrani(() => Kumanda(widget.ortak.robot.adres)))),
      const Spacer(),
      CamDugme(Icons.description_outlined, 'Raporlar', onTap: () => _git(RaporlarEkrani(widget.ortak))),
      const SizedBox(width: 10),
      CamDugme(Icons.tune_rounded, 'Ayarlar', onTap: () => _git(AyarlarEkrani(widget.ortak))),
    ]);
    final durum = ListenableBuilder(listenable: widget.ortak.robot, builder: (_, _) => DurumBolumu(widget.ortak.robot.durum));
    final liste = Cam(
      ic: EdgeInsets.zero,
      child: Column(children: [
        for (final g in Gorev.values) ...[
          if (g != Gorev.values.first) const Divider(height: 1, thickness: 1, indent: 68, color: Renk.cizgi),
          _satir(g),
        ],
      ]),
    );
    final dugme = DecoratedBox(
      decoration: BoxDecoration(gradient: yatay ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Color(0x001C100A), Renk.koyu])),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: EdgeInsets.fromLTRB(yatay ? 0 : 20, 20, yatay ? 0 : 20, 0),
          child: AnaDugme('Kamerayı aç', ikon: Icons.videocam_rounded, onTap: () => _git(TestEkrani(widget.ortak, _gorev))),
        ),
      ),
    );
    return Scaffold(
      body: Zemin(
        child: SafeArea(
          bottom: false,
          minimum: EdgeInsets.symmetric(horizontal: yatay ? 20 : 0),
          child: yatay
              ? Row(children: [
                  Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(vertical: 16), child: durum))),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(children: [
                      const SizedBox(height: 12),
                      ust,
                      Expanded(child: ListView(padding: const EdgeInsets.only(top: 12), children: [liste])),
                      dugme,
                    ]),
                  ),
                ])
              : Stack(children: [
                  ListView(padding: EdgeInsets.fromLTRB(20, 8, 20, alt), children: [ust, durum, const SizedBox(height: 24), liste]),
                  Positioned(left: 0, right: 0, bottom: 0, child: dugme),
                ]),
        ),
      ),
    );
  }

  Widget _satir(Gorev g) {
    final sec = g == _gorev;
    return Basilir(
        secili: sec,
        onTap: () => setState(() => _gorev = g),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: sec ? Renk.karamel : Renk.cam, borderRadius: BorderRadius.circular(11)),
              child: Icon(gorevIkon[g], size: 22, color: sec ? Renk.yazi : Renk.krem),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.ad, style: Yazi.kalin), Text(g.aciklama, style: Yazi.kucuk)])),
            AnimatedOpacity(opacity: sec ? 1 : 0, duration: const Duration(milliseconds: 180), child: const Icon(Icons.check_rounded, color: Renk.karamel)),
          ]),
        ),
      );
  }
}

/// Robotun yüzü, ne durumda olduğu ve canlı üç ölçüm. Bilinmeyen değer uydurulmaz.
class DurumBolumu extends StatelessWidget {
  const DurumBolumu(this.d, {super.key});
  final Durum? d;

  @override
  Widget build(BuildContext context) {
    final d = this.d;
    final (ifade, baslik) = d == null
        ? (Ifade.uzgun, 'Robotu bulamıyorum')
        : !d.dengede
            ? (Ifade.uzgun, 'Dengede değilim')
            : (Ifade.mutlu, d.sarj == true ? 'Şarj oluyorum' : 'Dengede duruyorum');
    return Column(children: [
      SizedBox(width: double.infinity, child: Center(child: RobotYuzu(ifade: ifade, egim: d?.egim ?? 0, pil: d?.doluluk, sarj: d?.sarj ?? false, genislik: 212))),
      const SizedBox(height: 18),
      Text(baslik, textAlign: TextAlign.center, style: Yazi.baslik),
      const SizedBox(height: 16),
      if (d == null)
        const Text('Telefonun Wi-Fi ayarından robotun ağına bağlan.', textAlign: TextAlign.center, style: Yazi.kucuk)
      else
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _olcum('Eğim', '${tr(d.egim.abs(), 1)}°', d.egim.abs() < .05 ? 'dik' : (d.egim > 0 ? 'öne' : 'arkaya')),
            const SizedBox(width: 10),
            _olcum('Pil', d.doluluk == null ? '–' : '${d.pil == null ? '~' : ''}%${(d.doluluk! * 100).round()}', d.pil != null ? '${tr(d.pil!, 1)} V' : d.pilTahmin != null ? 'şarj durumu' : 'bilinmiyor'),
            const SizedBox(width: 10),
            _olcum('Şarj', switch (d.sarj) { true => 'Var', false => 'Yok', null => '–' }, switch (d.sarj) { true => 'doluyor', false => 'takılı değil', null => 'bilinmiyor' }),
          ]),
        ),
      if (d != null) Padding(padding: const EdgeInsets.only(top: 14), child: EldivenSatiri(d.eldiven, eldivenYazisi(d.eldiven, d.komut))),
    ]);
  }

  Widget _olcum(String ad, String deger, String alt) => Expanded(
        child: Cam(
          kose: 20,
          ic: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad, style: Yazi.kucuk),
            FittedBox(fit: BoxFit.scaleDown, child: Text(deger, style: Yazi.baslik.copyWith(fontSize: 24, fontFeatures: const [FontFeature.tabularFigures()]))),
            Text(alt, style: Yazi.kucuk),
          ]),
        ),
      );
}
