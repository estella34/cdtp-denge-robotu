// Robota giden komutlar: sıra, bırakınca durma, motor testi ve hız sınırı.
import 'dart:convert';
import 'package:cdtp_robot/robot/baglanti.dart';
import 'package:cdtp_robot/robot/kumanda.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<Map<String, String>> giden;
  late int hata;
  Kumanda yap() => Kumanda('http://r',
      istemci: MockClient((r) async {
        if (r.url.path == '/api/state') {
          return http.Response.bytes(utf8.encode('{"state":1,"mpu":true,"gyroOk":true,"unsaved":true,"tilt":84.9,"speed":0,"eldiven":true,"eKomut":4,"eHiz":-20,"eDonus":60,"eDurum":0,"kaynak":0,"note":"Azami hizda kaldi. Yere yatir, 1.00°"}'), 200);
        }
        if (r.url.path == '/api/params') return http.Response('[["driveSpeed",600,600,20,8000,0],["maxSpeed",1000,1000,100,15000,0]]', 200);
        if (hata > 0) {
          hata--;
          throw http.ClientException('koptu');
        }
        giden.add(r.bodyFields);
        return http.Response('ok', 200);
      }));
  setUp(() {
    giden = [];
    hata = 0;
  });

  test('durumu ve ayarları okur', () async {
    final k = yap();
    await k.oku();
    expect(k.hal!.is_, Is.bekliyor);
    expect(k.hal!.anlat.$1, 'Kendini kapattı');
    expect(k.ayarlar['driveSpeed']!.deger, 600);
    expect(eldivenYazisi(k.hal!.eldiven, k.hal!.komut), 'Eldiven bağlı · Sağ');
    k.dispose();
  });

  test('eldiven durumu okunur, eski robot göndermezse uydurulmaz', () {
    final d = Durum.json(jsonDecode('{"egim":0.1,"dengede":true,"pil":null,"sarj":null,"eldiven":false,"komut":0}') as Map<String, dynamic>);
    expect(eldivenYazisi(d.eldiven, d.komut), 'Eldiven bağlı değil');
    final e = Durum.json(jsonDecode('{"egim":0.1,"dengede":true,"pil":null,"sarj":null}') as Map<String, dynamic>);
    expect(eldivenYazisi(e.eldiven, e.komut), 'Eldiven bilinmiyor');
  });

  test('eldiven ne yapılacağını söyler', () async {
    final k = yap();
    await k.oku();
    expect(k.hal!.eldivenAnlat, ('Sağ', 'geri %20, sağa %60'));
    expect(k.hal!.kaynak, Kaynak.eldiven);
    (String, String) an(int d) => RobotHali(is_: Is.kapali, eldiven: true, eDurum: d).eldivenAnlat;
    expect(an(1).$2, contains('düğmesine kısa bas'));
    expect(an(11).$2, startsWith('Elini öne eğ'));
    expect(an(32).$1, 'Olmadı, bir daha');
    expect(const RobotHali(is_: Is.kapali, eldiven: false).eldivenAnlat.$1, 'Eldiven bağlı değil');
    k.dispose();
  });

  test('şarjdayken motorların durduğunu söyler', () {
    expect(const RobotHali(is_: Is.kapali, not: 'Sarjda, motorlar durdu').anlat.$1, 'Şarjda, motorlar durdu');
  });

  test('pil tahmini ölçüm gibi gösterilmez, voltaj gelince o kullanılır', () {
    Durum d(String pil, String t) => Durum.json(jsonDecode('{"egim":0.1,"dengede":true,"pil":$pil,"pilTahmin":$t,"sarj":true}') as Map<String, dynamic>);
    expect((d('null', '80').pil, d('null', '80').doluluk), (null, .8));
    expect(d('null', 'null').doluluk, isNull);
    expect(d('12.5', '80').doluluk, 1);
  });

  test('kimin süreceği robota gider', () async {
    final k = yap();
    await k.kaynakSec(Kaynak.telefon);
    expect(giden.last, {'c': 'kaynak', 'v': '1'});
    k.dispose();
  });

  group('dik tutarak ayarlama', () {
    const ara = Duration(milliseconds: 5);
    // Robotun taklidi: "zero" gelince eğim 0 olur, "save" gelince kayıtlı görünür.
    Future<(String, List<String>)> dene(double Function(int) egim, {bool sifirlandi = true, int durum = 0, bool kaydeder = true, int enCok = 40, double eski = -1}) async {
      final komutlar = <String>[];
      var n = 0;
      final k = Kumanda('http://r', istemci: MockClient((r) async {
        if (r.url.path == '/api/state') {
          final e = komutlar.contains('zero') ? 0.1 : egim(n++);
          final kayitsiz = komutlar.contains('zero') && !(kaydeder && komutlar.contains('save'));
          return http.Response(jsonEncode({'state': durum, 'mpu': true, 'gyroOk': sifirlandi, 'unsaved': kayitsiz, 'tilt': e, 'speed': 0, 'note': ''}), 200);
        }
        if (r.url.path == '/api/params') return http.Response('[["offset",$eski,-6,-30,30,0]]', 200);
        komutlar.add(r.bodyFields['c']!);
        return http.Response('ok', 200);
      }));
      final s = await k.dikAyarla(ara: ara, enCok: enCok, geriSayim: 1);
      expect(k.dikAdim, isNull);
      k.dispose();
      return (s, komutlar);
    }

    test('yatıktan kaldırılıp sabit tutulunca alır ve kaydeder', () async {
      final (s, k) = await dene((n) => n < 5 ? -44 : 6 + (n.isEven ? .2 : 0));
      expect(s, startsWith('Denge noktası kaydedildi'));
      expect(k, ['stop', 'zero', 'save']);
    });
    test('yatarken almaz', () async {
      final (s, k) = await dene((_) => -44);
      expect(s, startsWith('Sensör -45° ölçüyor'));
      expect(k, ['stop']);
    });
    test('eski ayar bozukken de çalışır: dikken 28 derece eğik sanıyor', () async {
      expect((await dene((n) => 28 + .1 * (n % 3), eski: -29)).$2, ['stop', 'zero', 'save']);
    });
    test('eski ayar bozukken yatarken 0 görünse de almaz', () async => expect((await dene((_) => -16, eski: -29)).$2, ['stop']));
    // 25.12.2026: robot öndeki kartona yaslıyken (ham 27°) "dik" sanılabiliyordu.
    test('bir yere yaslanmış, hiç oynamıyorsa almaz', () async => expect((await dene((n) => 5.31 + .01 * (n % 3), eski: 21.84)).$2, ['stop']));
    test('sallanırken almaz', () async => expect((await dene((n) => n.isEven ? 3 : -3)).$2, ['stop']));
    test('sensör sıfırlanmadan almaz', () async => expect((await dene((_) => 2, sifirlandi: false)).$2, ['stop']));
    test('robot başlatılırsa bırakır', () async => expect((await dene((_) => 2, durum: 1)).$2, ['stop']));
    test('kaydedilmediyse kaydedildi demez', () async => expect((await dene((n) => 2 + .1 * (n % 3), kaydeder: false)).$1, startsWith('Kaydedilemedi')));
  });

  test('kol bırakılınca son giden komutlar sıfırdır', () async {
    final k = yap()..kol(1, 0);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    k.birak();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(giden.first, {'c': 'joy', 'f': '0.70', 't': '0.00'});
    expect(giden.last, {'c': 'joy', 'f': '0.00', 't': '0.00'});
    final n = giden.length;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(giden.length, n);
    k.dispose();
  });

  test('sürerken ekrandan çıkılırsa da durur', () async {
    final k = yap()..kol(1, 0);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    k.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(giden.last['f'], '0.00');
  });

  test('dur komutu kaybolursa yeniden denenir', () async {
    hata = 2;
    final k = yap();
    expect(await k.dur(), isTrue);
    expect(giden, [{'c': 'stop'}]);
    k.dispose();
  });

  test('motor testinden önce robot durdurulur', () async {
    final k = yap();
    await k.motorTesti(2, ileri: false);
    expect(giden, [{'c': 'stop'}, {'c': 'motor', 'm': '2', 'v': '-1'}]);
    k.dispose();
  });

  test('sürüş hızı azami hızın 200 altında kalır', () async {
    final k = yap();
    await k.ayarOku();
    await k.ayarla('driveSpeed', 950);
    expect(giden.last, {'c': 'set', 'k': 'driveSpeed', 'v': '800.000'});
    await k.ayarla('maxSpeed', 900);
    expect(k.ayarlar['maxSpeed']!.deger, 1000);
    k.dispose();
  });

  test('IR ve şarja gitme durumu okunur, eski robot kodunda bilinmiyor kalır', () {
    final temel = {'state': 2, 'mpu': true, 'gyroOk': true, 'tilt': 0.0, 'speed': 0};
    final h = RobotHali.json({...temel, 'ir': [false, true, true], 'yanas': 3, 'note': 'Istasyona gidiyor'});
    expect((h.irOrta, h.irSol, h.sarjaGidiyor, h.sarjYazisi), (true, false, true, 'İstasyona gidiyor.'));
    final e = RobotHali.json({...temel, 'note': ''});
    expect((e.irOrta, e.yanasma, e.sarjaGidiyor, e.sarjYazisi), (null, null, false, null));
  });
}
