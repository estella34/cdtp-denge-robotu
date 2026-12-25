import 'dart:math' as m;
import 'package:flutter/material.dart';
import '../gorunum/tema.dart';
import '../kamera/goruntu.dart';
import '../kamera/isaret.dart';
import '../kamera/oturum.dart';
import '../main.dart';
import '../robot/baglanti.dart';
import '../robot/kumanda.dart';
import 'gelistirici.dart';

class AyarlarEkrani extends StatefulWidget {
  const AyarlarEkrani(this.ortak, {super.key});
  final Ortak ortak;
  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  late final _adres = TextEditingController(text: widget.ortak.robot.adres);
  String? _hata;

  @override
  void dispose() {
    _adres.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    var a = _adres.text.trim();
    if (!a.startsWith('http://')) a = 'http://$a';
    while (a.endsWith('/')) {
      a = a.substring(0, a.length - 1);
    }
    final u = Uri.tryParse(a);
    if (u == null || u.host.isEmpty) return setState(() => _hata = 'Adres şöyle olmalı: 192.168.4.1');
    FocusScope.of(context).unfocus();
    await widget.ortak.adresYaz(a);
    if (mounted) setState(() => _hata = null);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.ortak;
    return Sayfa(baslik: 'Ayarlar', cocuklar: [
      Cam(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Robotun adresi', style: Yazi.kalin)),
            ListenableBuilder(listenable: o.robot, builder: (_, _) => Text(o.robot.bagli ? 'Bağlı' : 'Cevap yok', style: Yazi.kalin.copyWith(color: o.robot.bagli ? Renk.gecti : Renk.kaldi))),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _adres,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: Yazi.govde,
            onSubmitted: (_) => _kaydet(),
            decoration: InputDecoration(
              filled: true,
              fillColor: Renk.cam,
              errorText: _hata,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 10),
          const Text('Robotun kendi Wi-Fi ağında 192.168.4.1 olarak kalır. Sahte robotla denerken bilgisayarın adresini yaz.', style: Yazi.kucuk),
          const SizedBox(height: 16),
          Row(children: [
            TextButton(onPressed: () => _adres.text = RobotBaglantisi.varsayilan, child: const Text('Varsayılana dön')),
            const SizedBox(width: 10),
            Expanded(child: AnaDugme('Kaydet', onTap: _kaydet)),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      Cam(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Mesafe ayarı', style: Yazi.kalin)),
            Text(o.odakOlculdu ? 'Yapıldı' : 'Yapılmadı', style: Yazi.kalin.copyWith(color: o.odakOlculdu ? Renk.gecti : Renk.karamel)),
          ]),
          const SizedBox(height: 6),
          Text(o.odakOlculdu ? 'Bu telefonun kamerası ölçüldü. Telefon değişirse yeniden ölç.' : 'Mesafenin doğru çıkması için bu telefonun kamerasını bir kez ölç.', style: Yazi.kucuk),
          const SizedBox(height: 16),
          AnaDugme('Kamerayı ölç', onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OlcumEkrani(o)));
            if (mounted) setState(() {});
          }),
        ]),
      ),
      const SizedBox(height: 16),
      Cam(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Geliştirici seçenekleri', style: Yazi.kalin),
          const SizedBox(height: 6),
          const Text('Robotu sür, motorları tek tek dene, sensörü sıfırla, hızları değiştir.', style: Yazi.kucuk),
          const SizedBox(height: 16),
          AnaDugme('Aç', onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GelistiriciEkrani(() => Kumanda(o.robot.adres))))),
        ]),
      ),
    ]);
  }
}

/// Görünen robot karelerinden en büyüğünün, 1 mm'sinin görüntüdeki payı. Her kare kendi gerçek boyuyla hesaplanır.
/// Kare karşıdan görünmüyorsa kenarları eşit çıkmaz; o ölçüm alınmaz.
double? kareOlcumu(Map<int, List<Offset>> kareler, double uzunKenar) {
  double? sonuc;
  var enBuyuk = 0.0;
  for (final MapEntry(key: no, value: k) in kareler.entries) {
    final boy = robotKareleri[no]?.$3;
    if (boy == null) continue;
    final kenar = [for (var i = 0; i < 4; i++) (k[i] - k[(i + 1) % 4]).distance];
    final ort = kenar.reduce((a, b) => a + b) / 4;
    if (ort <= enBuyuk || kenar.reduce(m.min) / kenar.reduce(m.max) <= .94) continue;
    enBuyuk = ort;
    sonuc = ort / boy / uzunKenar;
  }
  return sonuc;
}

/// Robottaki karelerden biri girilen uzaklıktan kaç piksel görünüyor? Kameranın odak uzaklığı buradan çıkar.
class OlcumEkrani extends StatefulWidget {
  const OlcumEkrani(this.ortak, {super.key});
  final Ortak ortak;
  @override
  State<OlcumEkrani> createState() => _OlcumEkraniState();
}

class _OlcumEkraniState extends State<OlcumEkrani> {
  static const gereken = 30;
  int _cm = 150;
  KameraOturumu? _k;
  String? _hata;
  Bulunan? _son;
  final _olcum = <double>[]; // karenin görüntüdeki boyu; uzaklık sonradan değişse de ölçüm geçerli kalır

  @override
  void initState() {
    super.initState();
    _ac();
  }

  Future<void> _ac() async {
    try {
      final k = await KameraOturumu.ac(widget.ortak.odak);
      if (!mounted) {
        await k.kapat();
        return;
      }
      k.bulucu.sonuclar.listen(_geldi, onError: (Object e) {
        if (mounted) setState(() => _hata = '$e');
      });
      setState(() => _k = k);
    } catch (e) {
      if (mounted) setState(() => _hata = kameraHatasi(e));
    }
  }

  void _geldi(Bulunan b) {
    if (!mounted) return;
    final o = kareOlcumu(b.kareler, m.max(b.genislik, b.yukseklik).toDouble());
    if (o != null) {
      _olcum.add(o);
      if (_olcum.length > gereken) _olcum.removeAt(0);
    }
    setState(() => _son = b);
  }

  Future<void> _kaydet() async {
    final s = [..._olcum]..sort();
    final o = _cm * 10 * s[s.length ~/ 2];
    if (o < .5 || o > 1.3) return setState(() => _hata = 'Ölçüm tutmadı. Kareye uzaklık gerçekten $_cm cm mi, kareler doğru boyda mı basıldı, kontrol et.');
    await widget.ortak.odakYaz(o);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _k?.kapat();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = _k, hazir = _olcum.length >= gereken;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        if (k != null) KameraGoruntusu(k.kamera, son: _son),
        SafeArea(
          minimum: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CamDugme(Icons.close_rounded, 'Kapat', koyu: true, onTap: () => Navigator.of(context).pop()),
            const Spacer(),
            Cam(
              koyu: true,
              kose: 34,
              ic: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Kamerayı ölç', style: Yazi.baslik),
                const SizedBox(height: 6),
                Text(_hata ?? 'Robotun üstündeki karelerden birini tam karşına al, arkadaki de olur. Telefonun merceğinden kareye olan uzaklığı ölç, aşağıya gir.',
                    style: Yazi.govde.copyWith(color: _hata == null ? Renk.soluk : Renk.kaldi)),
                const SizedBox(height: 12),
                UzaklikSecici(_cm, (x) => setState(() {
                      _cm = x;
                      _hata = null;
                    })),
                const SizedBox(height: 12),
                ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: _olcum.length / gereken, color: hazir ? Renk.gecti : Renk.karamel, backgroundColor: Renk.cam, minHeight: 10)),
                const SizedBox(height: 16),
                AnaDugme('Ölçümü kaydet', onTap: hazir ? _kaydet : null),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Kamera ile kare arasındaki uzaklık, 1 ve 10 cm'lik düğmelerle.
class UzaklikSecici extends StatelessWidget {
  const UzaklikSecici(this.cm, this.degisti, {super.key});
  final int cm;
  final ValueChanged<int> degisti;
  static const enAz = 50, enCok = 250;

  Widget _dugme(int fark) => Semantics(
        button: true,
        label: '${fark.abs()} santimetre ${fark < 0 ? 'azalt' : 'artır'}',
        excludeSemantics: true,
        child: Basilir(
          onTap: () => degisti((cm + fark).clamp(enAz, enCok)),
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Renk.cam, borderRadius: BorderRadius.circular(16)),
            child: Text('${fark < 0 ? '−' : '+'}${fark.abs()}', style: Yazi.kalin),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Row(children: [
        _dugme(-10),
        const SizedBox(width: 6),
        _dugme(-1),
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text('$cm cm', style: Yazi.baslik))),
        _dugme(1),
        const SizedBox(width: 6),
        _dugme(10),
      ]);
}
