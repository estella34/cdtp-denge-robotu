/// Robotun /durum adresini saniyede iki kez okur (şartname en az 1 Hz ister).
library;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Robotun eldivenden aldığı komut, robottaki numara sırasıyla.
const eldivenKomutlari = ['Dur', 'İleri', 'Geri', 'Sol', 'Sağ'];

/// Eldiven satırının yazısı. null: robot bu bilgiyi göndermiyor.
String eldivenYazisi(bool? bagli, int komut) => switch (bagli) {
      true => 'Eldiven bağlı · ${eldivenKomutlari[komut.clamp(0, 4)]}',
      false => 'Eldiven bağlı değil',
      null => 'Eldiven bilinmiyor',
    };

class Durum {
  const Durum(this.egim, this.dengede, this.pil, this.sarj, {this.eldiven, this.komut = 0, this.pilTahmin});
  factory Durum.json(Map<String, dynamic> j) =>
      Durum((j['egim'] as num).toDouble(), j['dengede'] as bool, (j['pil'] as num?)?.toDouble(), j['sarj'] as bool?,
          eldiven: j['eldiven'] as bool?, komut: (j['komut'] as num?)?.toInt() ?? 0, pilTahmin: (j['pilTahmin'] as num?)?.toInt());
  final double egim;
  final bool dengede;
  final double? pil; // volt; robotta ölçüm yoksa null
  final int? pilTahmin; // yüzde; robot süreden hesaplar, ölçüm değildir
  final bool? sarj; // robotta bağlantısı yoksa null
  final bool? eldiven;
  final int komut;
  /// 3S pil: 9,6 V boş, 12,5 V dolu sayılır. Yaklaşık değerdir.
  double? get doluluk => pil != null ? ((pil! - 9.6) / 2.9).clamp(0.0, 1.0) : pilTahmin == null ? null : pilTahmin! / 100;
}

class RobotBaglantisi extends ChangeNotifier {
  RobotBaglantisi(this._adres);
  static const varsayilan = 'http://192.168.4.1';
  String _adres;
  http.Client _istemci = http.Client();
  Durum? _son;
  final _saat = Stopwatch()..start();
  int _sonMs = -100000;
  Timer? _zaman;
  bool _mesgul = false;

  String get adres => _adres;
  bool get bagli => _saat.elapsedMilliseconds - _sonMs < 2000;
  Durum? get durum => bagli ? _son : null;

  /// Her yeni cevapta bir kez çağrılır; test ekranı kararı bununla besler.
  void Function(Durum)? dinleyen;

  set adres(String a) {
    _adres = a;
    _sonMs = -100000;
    notifyListeners();
  }

  void basla() => _zaman ??= Timer.periodic(const Duration(milliseconds: 500), (_) => _oku());
  void dur() {
    _zaman?.cancel();
    _zaman = null;
  }

  Future<void> _oku() async {
    if (_mesgul) return;
    _mesgul = true;
    try {
      final c = await _istemci.get(Uri.parse('$_adres/durum')).timeout(const Duration(milliseconds: 1500));
      if (c.statusCode == 200) {
        final d = Durum.json(jsonDecode(c.body) as Map<String, dynamic>);
        _son = d;
        _sonMs = _saat.elapsedMilliseconds;
        dinleyen?.call(d);
      }
    } catch (_) {
      // Kopan istek yeni bağlantıyı bekletmesin. "bagli" 2 saniye sonra kendiliğinden false olur.
      _istemci.close();
      _istemci = http.Client();
    } finally {
      _mesgul = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    dur();
    _istemci.close();
    super.dispose();
  }
}
