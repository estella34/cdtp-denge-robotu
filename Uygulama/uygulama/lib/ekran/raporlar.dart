import 'package:flutter/material.dart';
import '../cekirdek/rapor.dart';
import '../gorunum/tema.dart';
import '../gorunum/yuz.dart';
import '../main.dart';
import 'sonuc.dart';

class RaporlarEkrani extends StatefulWidget {
  const RaporlarEkrani(this.ortak, {super.key});
  final Ortak ortak;
  @override
  State<RaporlarEkrani> createState() => _RaporlarEkraniState();
}

class _RaporlarEkraniState extends State<RaporlarEkrani> {
  late final Future<List<Rapor>> _hepsi = widget.ortak.depo.hepsi();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Rapor>>(
        future: _hepsi,
        builder: (context, s) {
          final l = s.data;
          return Sayfa(baslik: 'Raporlar', cocuklar: [
            if (s.hasError)
              Text('Raporlar okunamadı: ${s.error}', style: Yazi.govde)
            else if (l == null)
              const Center(child: CircularProgressIndicator.adaptive())
            else if (l.isEmpty) ...const [
              SizedBox(height: 70),
              Center(child: RobotYuzu(ifade: Ifade.dikkat, pil: 1, genislik: 160)),
              SizedBox(height: 24),
              Text('Henüz rapor yok', textAlign: TextAlign.center, style: Yazi.baslik),
              SizedBox(height: 4),
              Text('Bir test yapınca raporu burada durur.', textAlign: TextAlign.center, style: Yazi.kucuk),
            ] else
              Cam(
                ic: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, r) in l.indexed) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, indent: 78, color: Renk.cizgi),
                    Basilir(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SonucEkrani(widget.ortak, r))),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(children: [
                          RobotYuzu(ifade: r.gecti ? Ifade.mutlu : Ifade.uzgun, pil: 1, genislik: 48),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(r.gorev, style: Yazi.kalin),
                              Text(r.neden, maxLines: 2, overflow: TextOverflow.ellipsis, style: Yazi.kucuk),
                              Text(tarihYazisi(r.tarih), style: Yazi.kucuk),
                            ]),
                          ),
                          const SizedBox(width: 10),
                          Text(r.gecti ? 'Geçti' : 'Kaldı', style: Yazi.kalin.copyWith(color: r.gecti ? Renk.gecti : Renk.kaldi)),
                          const Icon(Icons.chevron_right_rounded, color: Renk.soluk),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
          ]);
        },
      );
}
