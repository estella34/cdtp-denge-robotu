/// Raporlar telefonda saklanır. Her raporun özeti (SHA-256) içeriğinden, videosundan ve bir önceki raporun
/// özetinden hesaplanır: biri dosyayı sonradan değiştirirse ya da silerse özetler tutmaz.
library;

import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

String ozet(Map<String, dynamic> r) => sha256.convert(utf8.encode(jsonEncode({for (final e in r.entries) if (e.key != 'ozet') e.key: e.value}))).toString();

class Rapor {
  Rapor(this.veri);
  final Map<String, dynamic> veri;
  int get no => veri['no'] as int;
  bool get gecti => veri['gecti'] as bool;
  String get gorev => veri['gorev'] as String;
  String get neden => veri['neden'] as String;
  DateTime get tarih => DateTime.parse(veri['tarih'] as String);
  Map<String, dynamic> get olcum => veri['olcum'] as Map<String, dynamic>;
  String? get video => veri['video'] as String?;
  String get kisaOzet => '${(veri['ozet'] as String).substring(0, 4)} ${(veri['ozet'] as String).substring(4, 8)}'.toUpperCase();
}

class RaporDeposu {
  RaporDeposu(this.klasor);
  final Directory klasor;
  File _dosya(int no) => File('${klasor.path}/rapor_${no.toString().padLeft(3, '0')}.json');
  File dosya(Rapor r) => _dosya(r.no);
  File? video(Rapor r) => r.video == null ? null : File('${klasor.path}/${r.video}');

  Future<List<Rapor>> hepsi() async {
    if (!klasor.existsSync()) return [];
    final l = <Rapor>[];
    for (final f in klasor.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      try {
        l.add(Rapor(jsonDecode(await f.readAsString()) as Map<String, dynamic>));
      } on FormatException {
        continue; // bozuk dosya listede görünmez, zincir denetimi eksik numarayı yakalar
      }
    }
    return l..sort((a, b) => b.no.compareTo(a.no));
  }

  Future<Rapor> kaydet(Map<String, dynamic> icerik, {File? video}) async {
    await klasor.create(recursive: true);
    final once = await hepsi(), no = once.isEmpty ? 1 : once.first.no + 1;
    String? ad, vOzet;
    if (video != null && video.existsSync()) {
      ad = 'rapor_${no.toString().padLeft(3, '0')}.mp4';
      final v = await video.copy('${klasor.path}/$ad');
      vOzet = (await sha256.bind(v.openRead()).first).toString();
    }
    final r = <String, dynamic>{'no': no, ...icerik, 'video': ad, 'videoOzet': vOzet, 'onceki': once.isEmpty ? '' : once.first.veri['ozet']};
    // Diskten geri okununca aynı özet çıksın diye önce JSON'dan geçirilir.
    final d = jsonDecode(jsonEncode(r)) as Map<String, dynamic>;
    d['ozet'] = ozet(d);
    await _dosya(no).writeAsString(jsonEncode(d), flush: true);
    return Rapor(d);
  }

  /// Değiştirilmiş ya da eksik kayıt varsa false.
  Future<bool> saglam(Rapor r) async {
    if (ozet(r.veri) != r.veri['ozet']) return false;
    final v = video(r);
    if (v != null && (!v.existsSync() || (await sha256.bind(v.openRead()).first).toString() != r.veri['videoOzet'])) return false;
    if (r.no == 1) return r.veri['onceki'] == '';
    final f = _dosya(r.no - 1);
    if (!f.existsSync()) return false;
    try {
      return (jsonDecode(await f.readAsString()) as Map<String, dynamic>)['ozet'] == r.veri['onceki'];
    } on FormatException {
      return false;
    }
  }
}
