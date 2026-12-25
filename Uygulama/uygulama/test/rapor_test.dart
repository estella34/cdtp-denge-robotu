import 'dart:io';
import 'package:cdtp_robot/cekirdek/rapor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory k;
  late RaporDeposu d;
  Map<String, dynamic> icerik(bool g) => {'gorev': 'Statik denge', 'gecti': g, 'neden': 'deneme', 'tarih': '2026-12-22T14:32:00.000', 'olcum': {'sure': 30.0}};
  setUp(() async {
    k = await Directory.systemTemp.createTemp('rapor');
    d = RaporDeposu(k);
  });
  tearDown(() => k.delete(recursive: true));

  test('kaydedilen rapor sağlam', () async {
    final v = File('${k.path}/v.tmp')..writeAsStringSync('video');
    final a = await d.kaydet(icerik(false), video: v), b = await d.kaydet(icerik(true));
    expect([a.no, b.no], [1, 2]);
    for (final r in await d.hepsi()) {
      expect(await d.saglam(r), true);
    }
  });
  test('kaldı yazısı geçtiye çevrilirse yakalanır', () async {
    final a = await d.kaydet(icerik(false)), f = d.dosya(a);
    f.writeAsStringSync(f.readAsStringSync().replaceFirst('"gecti":false', '"gecti":true'));
    expect(await d.saglam((await d.hepsi()).single), false);
  });
  test('video değişirse ve önceki rapor silinirse yakalanır', () async {
    final v = File('${k.path}/v.tmp')..writeAsStringSync('video');
    final a = await d.kaydet(icerik(false), video: v), b = await d.kaydet(icerik(true));
    d.video(a)!.writeAsStringSync('baska');
    expect(await d.saglam(a), false);
    d.dosya(a).deleteSync();
    expect(await d.saglam(b), false);
  });
}
