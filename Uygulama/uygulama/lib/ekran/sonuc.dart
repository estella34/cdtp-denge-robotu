import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../cekirdek/karar.dart';
import '../cekirdek/rapor.dart';
import '../gorunum/tema.dart';
import '../gorunum/yuz.dart';
import '../main.dart';

String tarihYazisi(DateTime t) {
  String i(int x) => x.toString().padLeft(2, '0');
  return '${i(t.day)}.${i(t.month)}.${t.year} ${i(t.hour)}:${i(t.minute)}:${i(t.second)}';
}

/// Raporun satırları; ekranda ve paylaşılan metinde aynıdır.
List<(String, String)> satirlar(Rapor r) {
  final o = r.olcum, yon = r.veri['yon'] as String?;
  String m(Object? x) => x == null ? 'Ölçülemedi' : '${tr(x as num, 2)} m';
  final d = o['donus'] as num?;
  return [
    ('Görev', yon == null ? r.gorev : '${r.gorev}, ${kucukHarf(yon)}'),
    ('Başlangıç', tarihYazisi(r.tarih)),
    ('Süre', '${tr(o['sure'] as num, 1)} sn'),
    ('Öne doğru yol', m(o['yol'])),
    ('Başlangıca uzaklık', m(o['kayma'])),
    ('Dönüş', d == null ? 'Ölçülemedi' : d == 0 ? '0°' : '${d.abs()}° ${d > 0 ? 'sola' : 'sağa'}'),
    if (r.veri['kutu'] case final String k) ('İlaç kutusu', k),
    if (r.veri['sarj'] case final bool s) ('Şarj', s ? (r.veri['sarjOnay'] == true ? 'Başladı, lambayı kullanıcı onayladı' : 'Başladı') : 'Başlamadı'),
    ('Video', r.video == null ? 'Kaydedilemedi' : 'Kaydedildi'),
  ];
}

class SonucEkrani extends StatefulWidget {
  const SonucEkrani(this.ortak, this.rapor, {super.key});
  final Ortak ortak;
  final Rapor rapor;
  @override
  State<SonucEkrani> createState() => _SonucEkraniState();
}

class _SonucEkraniState extends State<SonucEkrani> {
  late final Future<bool> _saglam = widget.ortak.depo.saglam(widget.rapor);

  Future<void> _paylas() async {
    final r = widget.rapor, v = widget.ortak.depo.video(r);
    final yazi = ['Test raporu ${r.no}: ${r.gecti ? 'GEÇTİ' : 'KALDI'}', r.neden, for (final (a, b) in satirlar(r)) '$a: $b', 'Özet: ${r.veri['ozet']}'].join('\n');
    await SharePlus.instance.share(ShareParams(text: yazi, files: [XFile(widget.ortak.depo.dosya(r).path), if (v != null && v.existsSync()) XFile(v.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.rapor, renk = r.gecti ? Renk.gecti : Renk.kaldi;
    return Scaffold(
      body: Zemin(
        isik: r.gecti ? Renk.acik : const Color(0xFF7A2E25),
        child: SafeArea(
          bottom: false,
          child: Stack(children: [
            ListView(padding: EdgeInsets.fromLTRB(20, 8, 20, 100 + MediaQuery.paddingOf(context).bottom), children: [
              Align(alignment: Alignment.centerLeft, child: CamDugme(Icons.close_rounded, 'Kapat', onTap: () => Navigator.of(context).pop())),
              Center(
                child: Halka(oran: 1, renk: renk, child: RobotYuzu(ifade: r.gecti ? Ifade.mutlu : Ifade.uzgun, egim: r.gecti ? 0 : 11, pil: 1, genislik: 158)),
              ),
              const SizedBox(height: 18),
              Text(r.gecti ? 'Geçti' : 'Kaldı', textAlign: TextAlign.center, style: Yazi.dev),
              const SizedBox(height: 4),
              Text(r.neden, textAlign: TextAlign.center, style: Yazi.govde.copyWith(color: Renk.soluk)),
              const SizedBox(height: 26),
              Cam(
                ic: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(children: [
                  for (final (i, (a, b)) in satirlar(r).indexed) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, color: Renk.cizgi),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: Yazi.govde.copyWith(color: Renk.soluk)), const SizedBox(width: 14), Expanded(child: Text(b, textAlign: TextAlign.right, style: Yazi.kalin))]),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              FutureBuilder<bool>(future: _saglam, builder: (_, s) => Muhur(s.hasError ? false : s.data, r)),
            ]),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Color(0x001C100A), Renk.koyu])),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 16),
                  child: Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 0), child: AnaDugme('Raporu paylaş', ikon: Icons.ios_share_rounded, onTap: _paylas)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// [saglam] null ise denetim sürüyor.
class Muhur extends StatelessWidget {
  const Muhur(this.saglam, this.rapor, {super.key});
  final bool? saglam;
  final Rapor rapor;
  @override
  Widget build(BuildContext context) {
    final bozuk = saglam == false, renk = bozuk ? Renk.kaldi : Renk.krem;
    return Cam(
      child: Row(children: [
        Icon(bozuk ? Icons.lock_open_rounded : Icons.lock_rounded, color: renk),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(switch (saglam) { null => 'Rapor ${rapor.no} denetleniyor', true => 'Rapor ${rapor.no} kilitli', false => 'Rapor ${rapor.no} sonradan değiştirilmiş' }, style: Yazi.kalin.copyWith(color: renk)),
            Text(bozuk ? 'Kayıt, video ya da bir önceki rapor ilk hâliyle uyuşmuyor' : 'Sonuç elle değiştirilemez, özeti ${rapor.kisaOzet}', style: Yazi.kucuk),
          ]),
        ),
      ]),
    );
  }
}
