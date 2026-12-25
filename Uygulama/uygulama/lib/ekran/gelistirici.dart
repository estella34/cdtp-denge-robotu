import 'dart:math' as m;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../gorunum/tema.dart';
import '../robot/kumanda.dart';

/// Sürüş, eldiven testi, motor testi ve ayarlar. Dur her zaman altta durur.
class GelistiriciEkrani extends StatefulWidget {
  const GelistiriciEkrani(this.kumanda, {super.key});
  final Kumanda Function() kumanda;
  @override
  State<GelistiriciEkrani> createState() => _GelistiriciEkraniState();
}

/// robottaki adı, ekrandaki adı, bir basışta değişen miktar, ondalık
const _ayarlar = [
  ('driveSpeed', 'Sürüş hızı', 50.0, 0),
  ('driveAccel', 'Kalkış ivmesi', 50.0, 0),
  ('turnSpeed', 'Dönüş hızı', 30.0, 0),
  ('maxSpeed', 'Azami hız', 100.0, 0),
  ('maxAccel', 'Azami ivme', 250.0, 0),
  ('offset', 'Denge noktası (°)', .2, 1),
  ('kp', 'Kp', 25.0, 0),
  ('kd', 'Kd', 5.0, 0),
  ('kv', 'Kv', .5, 1),
  ('kx', 'Kx', .5, 1),
];

class _GelistiriciEkraniState extends State<GelistiriciEkrani> {
  late final Kumanda _k = widget.kumanda()..basla();
  late final _yasam = AppLifecycleListener(onInactive: _k.birak);

  @override
  void initState() {
    super.initState();
    _yasam;
  }

  @override
  void dispose() {
    _yasam.dispose();
    _k.dispose();
    super.dispose();
  }

  Future<void> _yap(Future<bool> is_, [String? tamam]) async {
    final oldu = await is_;
    if (!mounted || (oldu && tamam == null)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(oldu ? tamam! : 'Robot komutu almadı. Wi-Fi bağlantısını kontrol et.', style: Yazi.govde)));
  }

  Future<void> _dikAyarla() async {
    final sonuc = await _k.dikAyarla();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(sonuc, style: Yazi.govde)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Zemin(
          isik: Renk.orta,
          child: SafeArea(
            minimum: const EdgeInsets.only(bottom: 12),
            child: ListenableBuilder(
              listenable: _k,
              builder: (context, _) {
                final h = _k.hal, bagli = h != null, dengede = h?.is_ == Is.dengede;
                final (baslik, ne) = h == null
                    ? ('Robotu bulamıyorum', 'Telefonun Wi-Fi ayarından DengeRobotu ağına bağlan.')
                    : _k.dikAdim != null
                        ? ('Denge ayarlanıyor', _k.dikAdim!)
                        : h.anlat;
                return Column(children: [
                  Expanded(
                    child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: [
                      Align(alignment: Alignment.centerLeft, child: CamDugme(Icons.arrow_back_ios_new_rounded, 'Geri', onTap: () => Navigator.of(context).pop())),
                      const SizedBox(height: 12),
                      const Text('Geliştirici seçenekleri', style: Yazi.baslik),
                      const SizedBox(height: 14),
                      Cam(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(baslik, style: Yazi.kalin.copyWith(color: dengede ? Renk.gecti : (bagli && h.sensor ? Renk.karamel : Renk.kaldi)))),
                            if (bagli) Text('${tr1(h.egim.abs())}°', style: Yazi.baslik.copyWith(color: h.egim.abs() < 8 ? Renk.gecti : Renk.krem)),
                          ]),
                          const SizedBox(height: 4),
                          Text(ne, style: Yazi.kucuk),
                        ]),
                      ),
                      _bolum('Kim sürsün?', bagli && h.kaynak == null ? 'Seçmek için robota yeni kodu yükle.' : null),
                      if (h?.kaynak case final kaynak?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Row(children: [
                            _kaynak('Eldiven', Icons.back_hand_rounded, Kaynak.eldiven, kaynak),
                            const SizedBox(width: 10),
                            _kaynak('Telefon', Icons.sports_esports_rounded, Kaynak.telefon, kaynak),
                          ]),
                        ),
                      if (bagli && h.kaynak == Kaynak.eldiven) ...[
                        EldivenTesti(h),
                        const SizedBox(height: 12),
                        const Text('Bunu denemek için robotu başlatman gerekmez: robot yatarken tekerler dönmez, yönün yalnız burada görünür. Yönler yanlışsa eldivenin düğmesini 2 saniye basılı tut ve buradaki yazıyı izle.', style: Yazi.kucuk),
                      ] else ...[
                        Center(child: SurusKolu(acik: dengede, kol: _k.kol, birak: _k.birak)),
                        const SizedBox(height: 8),
                        Row(children: [
                          const Text('Hız', style: Yazi.kucuk),
                          Expanded(child: Slider(value: _k.hizOrani, min: .3, max: 1, divisions: 7, label: '%${(_k.hizOrani * 100).round()}', onChanged: (v) => setState(() => _k.hizOrani = v))),
                          Text('%${(_k.hizOrani * 100).round()}', style: Yazi.kucuk),
                        ]),
                      ],
                      _bolum('Şarj istasyonu', h != null && h.yanasma == null ? 'Bunun için robota yeni kodu yükle.' : 'Robotu istasyonun tam karşısına, 30 cm uzağa koy. İki IR’ın ayarını buradan izle.'),
                      if (h != null && h.irOrta != null) ...[
                        Row(children: [_ir('Orta IR', _k.irOran(sol: false) ?? (h.irOrta! ? 1 : 0)), const SizedBox(width: 10), _ir('Sol IR', _k.irOran(sol: true) ?? ((h.irSol ?? false) ? 1 : 0))]),
                        const SizedBox(height: 10),
                      ],
                      _satir((h?.sarjaGidiyor ?? false) ? 'Şarja gitmekten vazgeç' : 'Şarja git', h?.sarjYazisi ?? 'Robot dengedeyken bas. Kolu oynatırsan ya da Dur’a basarsan bırakır.',
                          h?.sarjaGidiyor ?? false
                              ? () => _yap(_k.gonder('yanas', {'v': '0'}))
                              : dengede && h?.yanasma == 0
                                  ? () => _yap(_k.gonder('yanas', {'v': '1'}), 'İstasyonu arıyor.')
                                  : null),
                      _bolum('Motor testi', 'Tekerleri havaya kaldır. Her basışta teker yarım saniye döner. Robot dengedeyken kapalıdır.'),
                      for (final (no, ad) in const [(1, 'Sağ motor'), (2, 'Sol motor')])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(children: [
                            Expanded(child: Text(ad, style: Yazi.govde)),
                            _kucuk('Geri', bagli && !dengede ? () => _yap(_k.motorTesti(no, ileri: false)) : null, etiket: '$ad geri'),
                            const SizedBox(width: 10),
                            _kucuk('İleri', bagli && !dengede ? () => _yap(_k.motorTesti(no, ileri: true)) : null, etiket: '$ad ileri'),
                          ]),
                        ),
                      _bolum('Sensör ve eldiven'),
                      _satir('Sensörü sıfırla', 'Robot eğik dursun, elleme. Yatması şart değil.', bagli && !dengede ? () => _yap(_k.sifirla(), 'Sıfırlanıyor. 3 saniye elleme, sonra Başlat’a bas.') : null),
                      _satir('Dik tutup kalibre et', _k.dikAdim ?? 'Bas, 5 saniye içinde robotu dik tut. O açıyı dik kabul eder ve kaydeder.', bagli && !dengede && _k.dikAdim == null ? _dikAyarla : null),
                      _satir('Yön testi', 'Tekerler havada. Robotu eğ, tekerler eğildiği tarafa dönsün.', bagli && !dengede ? () => _yap(_k.yonTesti()) : null),
                      _satir('Denge noktasını bul', 'Robot dengede ve yerinde dururken, 5 saniye.', dengede ? () => _yap(_k.gonder('find'), 'Ölçülüyor, 5 saniye dokunma.') : null),
                      _satir('Pil dolu', 'Pili tam doldurunca bas. Yüzde buradan başlar, çalışma ve şarj süresine göre değişir.', bagli ? () => _yap(_k.gonder('pildolu'), 'Pil %100 sayıldı.') : null),
                      _satir('Eldiveni unut', 'Açık olan ilk eldivenle yeniden eşleşir.', bagli ? () => _yap(_k.gonder('eldivenunut'), 'Eldiven unutuldu.') : null),
                      _bolum('Ayarlar', 'Hemen uygulanır. Robot kapanınca kaybolmasın diye kaydet.'),
                      if (_k.ayarlar.isEmpty) const Text('Robota bağlanınca görünür.', style: Yazi.kucuk),
                      for (final (ad, yazi, adim, hane) in _ayarlar)
                        if (_k.ayarlar[ad] case final a?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(children: [
                              Expanded(child: Text(yazi, style: Yazi.govde)),
                              _kucuk('−', bagli ? () => _yap(_k.ayarla(ad, a.deger - adim)) : null, etiket: '$yazi azalt'),
                              ConstrainedBox(constraints: const BoxConstraints(minWidth: 64), child: Text(a.deger.toStringAsFixed(hane).replaceAll('.', ','), textAlign: TextAlign.center, style: Yazi.kalin)),
                              _kucuk('+', bagli ? () => _yap(_k.ayarla(ad, a.deger + adim)) : null, etiket: '$yazi artır'),
                            ]),
                          ),
                      if (_k.ayarlar.isNotEmpty)
                        AnaDugme(h?.kaydedilmedi ?? false ? 'Ayarları robota kaydet' : 'Ayarlar kayıtlı',
                            onTap: h?.kaydedilmedi ?? false ? () => _yap(_k.gonder('save'), dengede ? 'Dur’a basınca kaydedilecek.' : 'Kaydedildi.') : null),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Row(children: [
                      if (h?.baslatDugmesi case (final yazi, final basilir)) ...[
                        Expanded(child: AnaDugme(yazi, onTap: basilir ? () => _yap(_k.gonder('start')) : null)),
                        const SizedBox(width: 12),
                      ],
                      // Bağlantı kopuk görünse de basılabilir: durdurma her zaman denenmeli.
                      Expanded(child: _Dur(onTap: () => _yap(_k.dur()))),
                    ]),
                  ),
                ]);
              },
            ),
          ),
        ),
      );

  /// [oran]: son 2 saniyede gördüğü okumaların payı.
  Widget _ir(String ad, double oran) {
    final (yazi, renk) = oran >= .8 ? ('Görüyor', Renk.gecti) : oran > .2 ? ('Gidip geliyor', Renk.karamel) : ('Görmüyor', Renk.krem);
    return Expanded(
      child: Semantics(
        label: '$ad $yazi',
        excludeSemantics: true,
        child: Cam(
          child: Row(children: [
            Icon(oran > .2 ? Icons.sensors_rounded : Icons.sensors_off_rounded, color: oran > .2 ? renk : Renk.soluk),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: Yazi.kucuk),
                FittedBox(fit: BoxFit.scaleDown, child: Text(yazi, style: Yazi.kalin.copyWith(color: renk))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  static String tr1(double x) => x.toStringAsFixed(1).replaceAll('.', ',');

  Widget _bolum(String ad, [String? not]) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ad, style: Yazi.kalin), if (not != null) Text(not, style: Yazi.kucuk)]),
      );

  Widget _kaynak(String yazi, IconData i, Kaynak k, Kaynak simdi) {
    final sec = k == simdi, renk = sec ? Renk.yazi : Renk.krem;
    return Expanded(
      child: Basilir(
        secili: sec,
        onTap: () => sec ? null : _yap(_k.kaynakSec(k)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(color: sec ? Renk.karamel : Renk.cam, borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, size: 20, color: renk),
            const SizedBox(width: 8),
            Flexible(child: Text(yazi, style: Yazi.kalin.copyWith(color: renk))),
          ]),
        ),
      ),
    );
  }

  Widget _kucuk(String yazi, VoidCallback? onTap, {required String etiket}) => Basilir(
        onTap: onTap,
        etiket: etiket,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: Renk.cam, borderRadius: BorderRadius.circular(14)),
          child: Center(widthFactor: 1, heightFactor: 1, child: ExcludeSemantics(child: Text(yazi, style: Yazi.kalin.copyWith(color: onTap == null ? Renk.soluk.withValues(alpha: .45) : Renk.krem)))),
        ),
      );

  Widget _satir(String ad, String not, VoidCallback? onTap) => Basilir(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ad, style: Yazi.govde), Text(not, style: Yazi.kucuk)])),
              const Icon(Icons.chevron_right_rounded, color: Renk.soluk),
            ]),
          ),
        ),
      );
}

class _Dur extends StatelessWidget {
  const _Dur({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Basilir(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: Renk.kalp, borderRadius: BorderRadius.circular(40)),
          child: Text('Dur', style: Yazi.kalin.copyWith(color: Renk.yazi, fontWeight: FontWeight.w800)),
        ),
      );
}

/// Eldivenin algıladığı yön, canlı. Nokta elin eğimini, yanan ok komutu gösterir.
class EldivenTesti extends StatelessWidget {
  const EldivenTesti(this.h, {super.key});
  final RobotHali h;

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.sizeOf(context), boy = m.min(250.0, m.min(s.width - 40, s.height * .55)), nokta = boy * .2;
    final hazir = h.eldiven == true && h.eDurum == 0;
    final (baslik, ne) = h.eldivenAnlat;
    final yer = hazir ? Offset(h.eDonus / 100, -h.eHiz / 100) : Offset.zero, v = yer.distance > 1 ? yer / yer.distance : yer;
    Widget ok(Alignment a, IconData i, String ad, int komut) {
      final yanik = hazir && h.komut == komut, renk = yanik ? Renk.gecti : Renk.soluk;
      return Align(
        alignment: a,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, color: renk, size: yanik ? 34 : 28),
            Text(ad, textScaler: TextScaler.noScaling, style: Yazi.kucuk.copyWith(color: renk, fontWeight: yanik ? FontWeight.w800 : null)),
          ]),
        ),
      );
    }

    return Column(children: [
      ExcludeSemantics(
        child: Container(
          width: boy,
          height: boy,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Renk.cam, border: Border.all(color: hazir ? Renk.gecti : Renk.cizgi)),
          child: Stack(children: [
            ok(Alignment.topCenter, Icons.keyboard_arrow_up_rounded, 'İleri', 1),
            ok(Alignment.bottomCenter, Icons.keyboard_arrow_down_rounded, 'Geri', 2),
            ok(Alignment.centerLeft, Icons.keyboard_arrow_left_rounded, 'Sol', 3),
            ok(Alignment.centerRight, Icons.keyboard_arrow_right_rounded, 'Sağ', 4),
            Center(
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 180),
                offset: v * (boy / 2 * .5 / nokta),
                child: Container(width: nokta, height: nokta, decoration: BoxDecoration(shape: BoxShape.circle, color: hazir ? Renk.gecti : Renk.soluk)),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Text(baslik, textAlign: TextAlign.center, style: Yazi.baslik.copyWith(color: hazir ? Renk.krem : Renk.karamel)),
      const SizedBox(height: 4),
      Text(ne, textAlign: TextAlign.center, style: Yazi.govde),
    ]);
  }
}

/// Parmakla itilen sürüş kolu: yukarı ileri, sağa sağ. Bırakınca ortaya döner ve robot durur.
class SurusKolu extends StatefulWidget {
  const SurusKolu({super.key, required this.acik, required this.kol, required this.birak});
  final bool acik;
  final void Function(double ileri, double sag) kol;
  final VoidCallback birak;
  @override
  State<SurusKolu> createState() => _SurusKoluState();
}

class _SurusKoluState extends State<SurusKolu> {
  Offset _yer = Offset.zero; // −1…1
  int? _parmak;

  @override
  void didUpdateWidget(SurusKolu o) {
    super.didUpdateWidget(o);
    if (o.acik && !widget.acik && _parmak != null) {
      _parmak = null;
      _yer = Offset.zero;
      widget.birak();
    }
  }

  void _it(Offset p, double yari) {
    var v = (p - Offset(yari, yari)) / (yari * .62);
    if (v.distance > 1) v = v / v.distance;
    setState(() => _yer = v);
    // Ortadaki küçük oynamalar ve hafif yana kaçma sayılmaz.
    double olu(double x) => x.abs() < .15 ? 0 : (x - .15 * x.sign) / .85;
    widget.kol(olu(-v.dy), olu(v.dx));
  }

  void _birak(PointerEvent e) {
    if (e.pointer != _parmak) return;
    setState(() {
      _parmak = null;
      _yer = Offset.zero;
    });
    widget.birak();
  }

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.sizeOf(context), boy = m.min(250.0, m.min(s.width - 40, s.height * .55)), topuz = boy * .34;
    Widget ok(Alignment a, IconData i) => Align(alignment: a, child: Padding(padding: const EdgeInsets.all(8), child: Icon(i, color: Renk.soluk, size: 28)));
    return Semantics(
      label: 'Sürüş kolu',
      enabled: widget.acik,
      child: Opacity(
        opacity: widget.acik ? 1 : .45,
        child: RawGestureDetector(
          // Kol itilirken liste kaymasın.
          gestures: widget.acik ? {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})} : const {},
          child: Listener(
            onPointerDown: (e) {
              if (!widget.acik || _parmak != null) return;
              _parmak = e.pointer;
              HapticFeedback.lightImpact();
              _it(e.localPosition, boy / 2);
            },
            onPointerMove: (e) {
              if (e.pointer == _parmak) _it(e.localPosition, boy / 2);
            },
            onPointerUp: _birak,
            onPointerCancel: _birak,
            child: Container(
              width: boy,
              height: boy,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Renk.cam, border: Border.all(color: Renk.cizgi)),
              child: Stack(children: [
                ok(Alignment.topCenter, Icons.keyboard_arrow_up_rounded),
                ok(Alignment.bottomCenter, Icons.keyboard_arrow_down_rounded),
                ok(Alignment.centerLeft, Icons.keyboard_arrow_left_rounded),
                ok(Alignment.centerRight, Icons.keyboard_arrow_right_rounded),
                Center(
                  child: Transform.translate(
                    offset: _yer * (boy / 2 * .62),
                    child: Container(width: topuz, height: topuz, decoration: const BoxDecoration(shape: BoxShape.circle, color: Renk.karamel)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
