// Sarj istasyonu ve robottaki karsiliklari. Eksen robot.py ile ayni: X yan, +Y on, Z yukari, mil merkezi 0, yer -32.5.
// openscad -D 'parca="govde"' -o STL/x.stl sarj.scad      parca: temas, goz, sarjkart, govde, lamba, pano | montaj | cakisma
parca = "montaj"; $fn = 64; aci_robot = 0; kayma = 0;
YER = -32.5; YUZ = 44;                       // robotun temas yuzu
R = 60; DUV = 1.3; UST = 20;                 // istasyon: yuvarlak yuz, duvar, ust kenar
ZM = -2; ZU = 10; ZA = -14;                  // miknatis sirasi, ust pim (+), alt pim (-)
MD = 10.4; MH = 3.2; KAB = 0.8;              // miknatis yuvasi, onunde kalan kabuk
IC = 12.4; IN = 4;                           // istasyon miknatis araligi (derece), iki yandaki adet
KB = 32; KE = 14; LT = 6.5;                  // FC-51 kart boyu, eni, LED tasmasi
LA = 40; KR = 40.5; YUK = 10;                // lamba acisi, kart on kenari (merkezden), yan kartlarin yuksekligi
GA = 20; GX = 31; GY = 36;                   // robot gozu: aci, kart on ortasi
PANO = 40;                                   // ArUco panosunun on yuzu (merkezden geri)

module damla(d, h) { cylinder(d = d, h = h); rotate(45) translate([0, 0, 0]) cube([d/2, d/2, h]); }        // ucu +Y'ye bakan, desteksiz delik
module yatay(d, h) rotate([90, 0, 0]) damla(d, h);                                                           // -Y yonune, ucu +Z'ye
module dilim(a1, a2, r) polygon(concat([[0, 0]], [for (i = [0:24]) let (a = a1+(a2-a1)*i/24) [r*sin(a), -r*cos(a)]]));   // a=0: -Y
module yay(ri, ro, a) intersection() { difference() { circle(ro, $fn = 240); circle(ri, $fn = 240); } dilim(-a, a, 2*ro); }

// ---------- robot ----------
module temas() difference() {                                       // kat 0'in altina; pimler burada
  union() {
    translate([-22, YUZ-1.6, -19.5]) cube([44, 1.6, 41.1]);
    for (x = [-11.5, 0, 11.5]) translate([x, YUZ, ZM]) rotate([90, 0, 0]) cylinder(d = MD+2.2, h = KAB+MH);
    for (z = [ZU, ZA]) hull() for (x = [-9, 9]) translate([x, YUZ, z]) rotate([90, 0, 0]) cylinder(d = 5, h = 9);
    translate([-22, 25, 18.4]) cube([44, 19, 3.2]);
    for (x = [-22, 20.4]) translate([x, 0, 0]) rotate([90, 0, 90]) linear_extrude(1.6) polygon([[25, 21.6], [25, 18.4], [YUZ-1.8, -8], [YUZ, -8], [YUZ, 21.6]]);
  }
  for (x = [-11.5, 0, 11.5]) translate([x, YUZ-KAB, ZM]) rotate([90, 0, 0]) cylinder(d = MD, h = 20);
  for (z = [ZU, ZA], x = [-9, 9]) translate([x, YUZ+1, z]) rotate([90, 0, 0]) { cylinder(d = 1.3, h = 30, $fn = 24); cylinder(d = 1.8, h = 2.6, $fn = 24); }
  for (x = [-8, 8]) hull() for (y = [30, 32]) translate([x, y, 0]) cylinder(d = 3.4, h = 30);
  translate([-3, 27, 0]) cube([6, 11, 30]); for (z = [ZU, ZA], x = [-17, 0, 17]) translate([x, YUZ+1, z]) rotate([90, 0, 0]) cylinder(d = 7, h = 20); for (s = [-1, 1]) translate([s*16-2.5, 27.5, 0]) cube([5, 11, 30]);
}
module kartyeri(a, x, y) translate([x, y]) rotate(-a) children();    // yerel: kartin on kenari y=0, geriye -Y
module goz2() for (s = [-1, 1]) kartyeri(s*GA, s*GX, GY) children();
module goz() translate([0, 0, 25]) difference() {
  intersection() {
    union() {
      linear_extrude(1.4) { translate([-23, 26.5]) square([46, 8]);
        for (s = [-1, 1]) kartyeri(s*GA, s*GX, GY) { translate([-KE/2-1.5, -9]) square([KE+3, 9]);
          translate([s > 0 ? -KE/2-1.5 : KE/2-2.5, -KB-1.5]) square([4, KB+1.5]); translate([s > 0 ? -KE/2-1.5 : -1.5, -KB-1.5]) square([10, 6]); } }
      for (s = [-1, 1]) kartyeri(s*GA, s*GX, GY) linear_extrude(4) { translate([s > 0 ? -KE/2-1.5 : KE/2+.3, -KB-1.5]) square([1.2, KB]);
          translate([s > 0 ? KE/2+.3 : -KE/2-1.5, -9]) square([1.2, 7]); translate([s > 0 ? -KE/2-1.5 : -1.5, -KB-1.5]) square([10, 1.2]); }
    }
    translate([-41, 0, -1]) cube([82, 38, 20]);
  }
  for (x = [-8, 8]) hull() for (y = [30, 32]) translate([x, y, -1]) cylinder(d = 3.4, h = 9);
}
module sarjkart() difference() {                                    // ust sepetin arkasina, plastik kelepceyle; isik acik uctan gorunur
  cube([42.4, 21.4, 7]);
  translate([1.2, 1.2, 1]) cube([50, 19, 9]);
  for (x = [7:9:36]) translate([x, 3.5, -1]) cube([5.5, 14.4, 5]);
  for (x = [10, 29], y = [-1, 19]) translate([x, y, 1.6]) cube([3.4, 4, 3]);
}
// ---------- istasyon (merkez 0,0; robot -Y tarafindan gelir) ----------
module kulak(a) rotate(a) translate([0, -R+DUV, 0]) { translate([-4.5, -.4, 14]) cube([9, 10, UST-14]);
  translate([-4.5, 0, 0]) rotate([90, 0, 90]) linear_extrude(9) polygon([[-.4, 4.4], [-.4, 14.01], [9.6, 14.01]]); }
module govde() difference() {
  union() {
    translate([0, 0, YER]) linear_extrude(UST-YER) yay(R-DUV, R, 64);
    rotate_yay();
    for (s = [-1, 1]) kulak(s*21);
    translate([0, 0, YER]) linear_extrude(1.4) { yay(R-8, R, 64);
      for (s = [-1, 1]) hull() { translate([s*50, -25]) circle(4); translate([s*32, PANO]) circle(4); } translate([-36, PANO-3]) square([72, 7.3]); for (s = [-1, 1]) translate([s*32-5, PANO]) square([10, 11]); }
    for (s = [-1, 1]) translate([s*32-5, PANO+1.7, YER]) cube([10, 2.6, 13]);
    for (s = [-1, 1]) translate([s*32+(s > 0 ? 3.4 : -5), PANO, YER]) rotate([90, 0, 90]) linear_extrude(1.6) polygon([[4, 0], [11, 0], [11, 1.4], [4, 13]]);
  }
  for (i = [-IN:IN]) rotate(i*IC) translate([0, -(R-KAB-10), ZM]) yatay(MD, 10);
  for (s = [-1, 1]) rotate(s*21) translate([0, -53.5, 0]) cylinder(d = 2.7, h = 30);
  for (s = [-1, 1]) translate([s*32, PANO+9, YER+8.5]) yatay(3.4, 12);
  for (i = [-3:3]) rotate(i*17) translate([-6.8, -R-1, YER+1.4]) cube([13.6, 6, 6]);          // alt pencereler: az filament, kablo cikisi
}
module rotate_yay() intersection() {                                                         // miknatis kusagi, alti 45 derece
  rotate_extrude($fn = 240) polygon([[R-.5, ZM-9.6], [R-DUV, ZM-9.6], [R-KAB-MH, ZM-6.9], [R-KAB-MH, ZM+6.4], [R-.5, ZM+6.4]]);
  translate([0, 0, -50]) linear_extrude(100) dilim(-57, 57, 200);
}
module lkart(a) rotate(a) translate([0, -KR]) children();             // yerel: kart on kenari y=0, geriye +Y
module cerceve(w, a, b) difference() { translate([-w/2, a]) square([w, b-a]); translate([-w/2+3, a+3]) square([w-6, b-a-6]); }
module lamba() translate([0, 0, UST]) difference() {
  union() {
    linear_extrude(1.4) { lkart(0) cerceve(17, 0, KB+1.5);
      for (s = [-1, 1]) { lkart(s*LA) cerceve(17, 1, 23.5); rotate(s*21) { translate([-4.5, -R+DUV+.6]) square([9, 10.5]); translate([-2.5, -50]) square([5, 20]); } } }
    lkart(0) for (s = [-1, 1]) translate([s*(KE/2+.9)-.6, 1, 0]) cube([1.2, 9, 3.6]);
    lkart(0) translate([-5, KB+.3, 0]) cube([10, 1.2, 3.6]);
    difference() { for (s = [-1, 1]) lkart(s*LA) for (y = [3, 19]) { translate([-6.8, y, 0]) cube([13.6, 1.6, 1.4+YUK]);
      for (t = [-1, 1]) translate([t*7.8-.8, y, 0]) cube([1.6, 1.6, 1.4+YUK+1.6]); }
      translate([-7.7, -KR, 1.4]) cube([15.4, KB+1.5, 30]); }
  }
  for (s = [-1, 1]) rotate(s*21) translate([0, -53.5, -1]) cylinder(d = 3.4, h = 9);
}
PZ = 34;                                                                // kart alt kenari (robot ekseninde z)
module pano() translate([0, PANO, 0]) rotate([90, 0, 0]) mirror([0, 0, 1]) union() {      // duz basilir
  linear_extrude(1.6) difference() {
    union() {
      for (s = [-1, 1]) { translate([s*32-5, YER+1.5]) square([10, 12]); translate([s*32-2.5, YER+1.5]) square([5, PZ+70.5-YER]); }
      translate([-34.5, PZ]) square([69, 5]); translate([-34.5, PZ+67]) square([69, 5]);
      for (s = [-1, 1]) hull() { translate([s*32, PZ+2]) circle(1.6); translate([-s*32, PZ+70]) circle(1.6); }
      for (s = [-1, 1]) hull() { translate([s*32, YER+14]) circle(1.6); translate([-s*32, PZ+2]) circle(1.6); }
    }
    for (s = [-1, 1]) translate([s*32, YER+8.5]) circle(d = 3.4);
  }
}
// ---------- temsili alinan parcalar (baski degil) ----------
module fc51() { color("royalblue") translate([-7, -32, 0]) cube([14, 32, 1.6]); color("royalblue") translate([-3.5, -22, 1.6]) cube([7, 7, 5]);
  color("white") translate([-4, 0, 4.3]) rotate([-90, 0, 0]) cylinder(d = 5, h = 6.5); color("black") translate([4, 0, 4.3]) rotate([-90, 0, 0]) cylinder(d = 5, h = 6.5); }
module kartlar_ist() translate([0, 0, UST+1.4]) { lkart(0) rotate(180) fc51(); for (s = [-1, 1]) lkart(s*LA) translate([0, 0, YUK]) rotate(180) fc51(); }
module kartlar_rob() translate([0, 0, 26.4]) goz2() fc51();
module T(m, f) multmatrix(m) import(str("../", f), convexity = 8);
module robot() {
  T([[0,0,-1,56.8],[1,0,0,-6],[0,-1,0,59.5]], "STL/01_yanak_SAG.stl"); mirror([1,0,0]) T([[0,0,-1,56.8],[1,0,0,-6],[0,-1,0,59.5]], "STL/01_yanak_SAG.stl");
  T([[1,0,0,0],[0,1,0,1],[0,0,1,21.6]], "STL/03_kat0_motor_IMU.stl"); T([[1,0,0,0],[0,-1,0,1],[0,0,-1,96.6]], "STL/05_kat2_KARTLAR.stl");
  T([[1,0,0,0],[0,1,0,1],[0,0,1,128]], "STL/06_ilac_sepeti.stl"); T([[1,0,0,0],[0,0,1,38.2],[0,-1,0,117.25]], "STL/07_yuz.stl");
  T([[1,0,0,0],[0,0,1,40.2],[0,-1,0,156.75]], "STL/08_hemsire_kepi.stl"); T([[1,0,0,0],[0,1,0,0],[0,0,1,-23.7]], "STL_v3/14_motor_besigi.stl");
  T([[1,0,0,0],[0,1,0,64.03],[0,0,1,51]], "STL_v3/15_ilac_sepeti_eller.stl");
  for (s = [-1, 1]) scale([s, 1, 1]) { translate([60, 0, 0]) rotate([0, 90, 0]) cylinder(r = 32.5, h = 26); translate([12, -21, -21]) cube([40, 42, 42]); }
}
egim = 0; geri = -.1;  // robotun one (+) egimi, derece
module yanasmis() rotate(aci_robot) translate([kayma, -R-YUZ, 0]) rotate([-egim, 0, 0]) children();   // robot istasyonda: aci_robot derece yandan, kayma mm iskalayarak
if (parca == "temas") rotate([-90, 0, 0]) translate([0, -YUZ, 0]) temas();
if (parca == "goz") translate([0, 0, -25]) goz();
if (parca == "sarjkart") sarjkart();
if (parca == "govde") translate([0, 0, -YER]) govde();
if (parca == "lamba") translate([0, 0, -UST]) lamba();
if (parca == "pano") rotate([-90, 0, 0]) translate([0, -PANO, 0]) pano();
if (parca == "montaj") { yanasmis() { color("sienna") robot(); color("orange") temas(); color("orange") goz(); kartlar_rob(); } color("peru") govde(); color("orange") lamba(); color("orange") pano(); kartlar_ist(); }
if (parca == "istasyon") { color("peru") govde(); color("orange") lamba(); color("orange") pano(); kartlar_ist(); }
if (parca == "robotalti") { color("sienna", .5) robot(); color("orange") temas(); color("orange") goz(); kartlar_rob(); }
// cakisma denemeleri: hepsi bos cikmali
if (parca == "c1") intersection() { robot(); union() { translate([0, 0, -.05]) temas(); translate([0, 0, .05]) goz(); translate([0, 0, .1]) kartlar_rob(); } }
if (parca == "c2") intersection() { rotate(aci_robot) translate([0, geri, 0]) rotate(-aci_robot) yanasmis() { robot(); temas(); goz(); kartlar_rob(); } union() { govde(); lamba(); pano(); kartlar_ist(); } }
if (parca == "c3") intersection() { translate([0, 0, .05]) { lamba(); } union() { govde(); pano(); } }
if (parca == "c4") intersection() { translate([0, 0, .05]) kartlar_ist(); union() { govde(); lamba(); pano(); } }
if (parca == "c5") intersection() { translate([0, -.05, 0]) pano(); govde(); }
if (parca == "c6") intersection() { translate([0, 0, .05]) kartlar_rob(); goz(); }
// ---------- gorsel ----------
module bant() { color("#D98350") for (z = [[0, 20], [-24, -4]]) translate([0, 0, z[0]]) linear_extrude(z[1]-z[0]) yay(R, R+.4, 63.5); }
module mik_i() color("silver") for (i = [-IN:IN]) rotate(i*IC) translate([0, -(R-KAB-MH), ZM]) rotate([90, 0, 0]) cylinder(d = 10, h = 3);
module mik_r() color("silver") for (x = [-11.5, 0, 11.5]) translate([x, YUZ-KAB, ZM]) rotate([90, 0, 0]) cylinder(d = 10, h = 3);
module pimler() color("gold") for (z = [ZU, ZA], x = [-9, 9]) translate([x, YUZ+2, z]) rotate([90, 0, 0]) { cylinder(d1 = .6, d2 = 1.4, h = 1); cylinder(d = 1.3, h = 16.5); }
module kagit() color("ivory") translate([-36.6, PANO-.8, PZ-.5]) cube([73.2, .7, 73.2]);
module desen() color("#4A2A18") translate([0, PANO-.85, PZ+36.1]) rotate([90, 0, 0]) linear_extrude(.1) difference() { square(55, center = true); for (q = [[-1.5, 1.5], [-.5, .5], [.5, .5], [-1.5, -.5], [-1.5, -1.5], [.5, -1.5], [1.5, -1.5]]) translate(q*9.17) square(9.17, center = true); }
module ist_tam() { color("#8A5A38") govde(); color("#8A5A38") lamba(); color("#8A5A38") pano(); kartlar_ist(); bant(); mik_i(); kagit(); desen(); }
module rob_tam() { color("#6B4027") robot(); color("#E0A060") temas(); color("#E0A060") goz(); kartlar_rob(); pimler(); mik_r(); }
if (parca == "v1") ist_tam();
if (parca == "v2") rob_tam();
if (parca == "v3") { ist_tam(); rotate(25) translate([0, -R-YUZ, 0]) rob_tam(); }
if (parca == "v4") ist_tam();
