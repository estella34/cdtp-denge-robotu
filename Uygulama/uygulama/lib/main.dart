import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cekirdek/rapor.dart';
import 'ekran/ana.dart';
import 'gorunum/tema.dart';
import 'robot/baglanti.dart';

/// Ekranların ortak kullandığı nesneler.
class Ortak {
  Ortak(this.robot, this.depo, this._ayar);
  final RobotBaglantisi robot;
  final RaporDeposu depo;
  final SharedPreferences _ayar;

  /// Kameranın odak uzaklığı / görüntünün uzun kenarı. 0,75 telefonların ana kamerası için iyi bir başlangıç;
  /// Ayarlar'daki 1,5 metre ölçümü bu telefona göre düzeltir.
  double get odak => _ayar.getDouble('odak') ?? .75;
  bool get odakOlculdu => _ayar.containsKey('odak');
  Future<void> odakYaz(double x) => _ayar.setDouble('odak', x);
  Future<void> adresYaz(String a) async {
    robot.adres = a;
    await _ayar.setString('adres', a);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ayar = await SharedPreferences.getInstance(), belge = await getApplicationDocumentsDirectory();
  final robot = RobotBaglantisi(ayar.getString('adres') ?? RobotBaglantisi.varsayilan)..basla();
  runApp(Uygulama(Ortak(robot, RaporDeposu(Directory('${belge.path}/raporlar')), ayar)));
}

class Uygulama extends StatelessWidget {
  const Uygulama(this.ortak, {super.key});
  final Ortak ortak;
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'ÇDTP Robot', debugShowCheckedModeBanner: false, theme: tema(), home: AnaEkran(ortak));
}
