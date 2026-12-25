# Şarj istasyonu: sade plan (2026-12-23, henüz basılmadı ve denenmedi)

Montaj görseli: `SARJ_MONTAJ.png` · Baskı: `../CDTP-Robot-Sasi-v2/TABLA_256x256/Tabla4_sarj.3mf`

## Fikir
- Robotta ve istasyonda aynı mavi kart (FC-51) kullanılır. İstasyondakiler yalnız ışık verir, robottakiler yalnız ışığı görür.
- Robottaki kartların ŞEFFAF LED'i siyah bantla kapatılır: kart kendi ışığının yansımasını (duvarı) görmez, yalnız istasyonun ışığını görür.
- İstasyonda kod, Arduino, direnç yok: kartlara 5 V verilince şeffaf LED'leri sürekli yanar.
- Şartname "IR alıcı-verici sensörü" istiyor; mavi kart tam olarak budur.
- İstasyonun önü yuvarlak (yarıçap 6 cm). Neden: robot 90°'lik bölgenin yanından gelince düz duvara çapraz çarpardı; yuvarlak yüze hangi yönden gelirse gelsin dik değer.
- Bakır bantlar istasyonda, yaylı pimler robotta. Bantlar yatay ve üst üste (üst artı, alt eksi): robot yana kaysa da artı ile eksi karışmaz.
- İstasyon 5 V verir, robottaki şarj devresi 12,6 V yapıp pili doldurur. Robot ayrılınca 5 V kesilir, ışık söner.

## Almadan önce dene
1. Robot yatık, açık. Sağlam mavi kartın şeffaf LED'ini siyah bantla kapat; önüne el tutunca kartın sinyal ışığı YANMAMALI.
2. 30 cm'den TV kumandasını tutup bir tuşa bas: sinyal ışığı titremeli. Titremezse karttaki trimpotu biraz çevir.
Olmazsa B planı: robotta KY-022, istasyonda Arduino Nano + 940 nm LED (38 kHz).
Zayıf yanı: güneş ışığında da IR var, pencere önünde şaşırabilir.

## Alınacaklar
| Parça | Adet | Nerede |
|---|---|---|
| Mavi IR kartı (FC-51, eldekinin aynısı) | 4 | 3 istasyon, 1 robot (bozulanın yerine) |
| 3S 12,6 V şarj devresi, 5 V girişli (motorobit.com/3s-126v-2a-li-ion-lipo-pil-sarj-devresi) | 1 | robot |
| Yaylı pim P75 (gövde 1 mm, boy 16,5 mm, 3 A; örnek: robiz.net/p75e2) | 4 (paketle satılır) | robot |
| İletken bakır bant, 2 cm en | 30 cm | istasyon |
| Neodimyum mıknatıs 10×3 mm | 12 | 9 istasyon, 3 robot |
| 5'li Wago klemens (221-415) | 4 | robotta 2, istasyonda 2 (biri artı, biri eksi; istasyonda 5 girişin hepsi dolar) |
| Voltaj sensör modülü 0-25 V | 2 | robot, uygulamada pil ve şarj bilgisi (en son takılır) |
| 5 V 3 A USB adaptör, kesilecek kalın USB kablo | 1 | istasyon (şarj devresi ~2,1 A çeker) |
| M3×12 vida / M3 somun | 6 / 4 | robotta 2 vida 2 somun, istasyonda 4 vida 2 somun |

Pim başka boyda olursa deliği matkapla büyüt (delik 1,3 mm).

ALMA: TP4056, TP5100 (pil 3 hücreli), BMS (kullanıcıya göre pilde var; gözle doğrulanmadı), elektromıknatıs.
Sigorta robota takılı (kullanıcı söyledi; pilin artı kablosunda ve 5 A mı, doğrulanacak).

## Bağlantı (pil çıkıkken)
İstasyon: USB kablosunun kırmızısı → 3 mavi kartın VCC'si + üst bakır bant; siyahı → kartların GND'si + alt bakır bant. OUT boş. USB kablosundaki yeşil ve beyaz (veri) kesilip bantlanır. Kartları takmadan önce uçlar ölçülür: 5 V, kırmızı artı.

Robot, şarj için gereken en az iş:
| Parça | Ucu | Nereye |
|---|---|---|
| Mavi IR kartları | hepsi | DOKUNMA, takılı kalıyor (kullanıcı değiştiremiyor). Bozuk kart değişirken yalnız kart ucundaki 3 kablo yeni kartın aynı adlı uçlarına takılır |
| Şarj devresi | VIN / GND (giriş) | üst iki pim (artı) / alt iki pim (eksi) |
| | BAT (çıkış) | sigortanın anahtara giden ucu |
| | GND (çıkış) | pilin eksisi (ESP32'nin GND'si değil) |

Robot, uygulama bilgisi (voltaj sensör modülleri, en son takılır):
| Modül | Vidalı VCC | Vidalı GND | S |
|---|---|---|---|
| Pil ölçer | LM2596 IN+ (anahtardan sonraki 12 V) | LM2596 IN− | boş ADC1 ucu: VP (36) ya da VN (39) |
| Şarj ölçer | üst pimler (artı) | alt pimler (eksi) | öbürü |

- Modüllerin iğneli + ucu boş kalır; − ucu da boş kalabilir (vidalı GND ile aynı hat, robotta GND'ler ortak).
- IR'lar kodda sol 35, sağ 34; gerçekte nereye takılı olduğu bilinmiyor. ESP32 fotoğrafından ya da USB ile test ederek bulunacak, gerekirse KOD kabloya uydurulur.
- Gerilim okumak ADC1 ister: 32-39. 32/33 motorda, 34/35 büyük ihtimalle IR'da; geriye VP (36) ve VN (39) kalır. Kartta olup olmadıkları fotoğraftan bakılacak (2026-12-14'te VN bulunamamıştı). İkisi de yoksa çözüm aranacak.
- Ölçerler yalnız uygulamadaki pil/şarj bilgisi için; şarj onlarsız da çalışır.
- Şarj devresinin giriş GND'si ile çıkış GND'si aynı hat mı, ölç (elektriksiz, ~0 Ω olmalı); değilse şarj ölçer doğru okumaz.
- S ucunu ESP32'ye takmadan önce ölç: 3,3 V'u aşmamalı (pilde ~2,5 V, 5 V'ta ~1 V beklenir).
- Şarj olurken ESP32 KAPANMAZ (şarj bilgisini uygulamaya o gönderir); istasyona oturunca yalnız motorları durdururuz, kodla (henüz yazılmadı). USB ile pil aynı anda takılmaz kuralı kod yüklerken geçerli.
- İsteğe bağlı: iki A4988'in EN ucu → GPIO25, istasyonda motor akımını kesmek için. Önce onsuz denenir.

Bütün GND'ler ortak. İstasyonla robot arasında sabit kablo yok; GND'ler yanaşınca eksi pimden birleşir.

## Baskı (tek tabla, 6 parça)
- `Tabla4_sarj.3mf`: ayarlar dosyanın içinde (A1 0,4 uç, PLA, 0,28 mm, 2 duvar, %10 dolgu, desteksiz). Bambu Studio'da dilimlendi: 37 g, 1 sa 17 dk.
- Çizim: `CDTP-Robot-Sasi-v2/SARJ/sarj.scad` (OpenSCAD; ölçüler başta), tek tek parçalar `SARJ/STL/`, hesaplar `SARJ/hesap/`.

| Parça | Ne işe yarar |
|---|---|
| 1 istasyon gövdesi | yuvarlak ön yüz, 9 mıknatıs yuvası |
| 2 ArUco panosu | no 20 kartını tutar |
| 3 lamba tepsisi | istasyonun 3 IR kartı: biri öne, ikisi 40° yana |
| 4 temas plakası | robotun önü, en alt katın altı: 4 pim, 3 mıknatıs |
| 5 göz tutucu | robotun 2 IR kartı, 20° yana (eski 40°'lik kılavuzun yerine) |
| 6 şarj kartı kutusu | şarj devresini üst sepetin arkasına kelepçeyle bağlar, ışık açık uçtan görünür |

## Montaj sırası
1. Mıknatıslar: robottaki 3'ünün aynı yüzü öne, istasyondaki 9'unun onları ÇEKEN yüzü öne bakar. Yapıştırmadan önce tek tek dene, sonra içeriden yapıştır.
2. Pimler: plakaya önden sok, 2 mm dışarıda kalsın (cetvelle), arkadan bir damla yapıştır, kabloyu arkadaki uca lehimle. Üst ikisi birbirine, alt ikisi birbirine.
3. Robot: eski IR kılavuzunu sök. Yeni göz tutucu en alt katın üstüne, temas plakası altına gelir; ikisini aynı 2 vida sıkar (öndeki yarıklar, somun altta). Kartları yerine çift taraflı bantla yapıştır, kabloları değiştirme.
4. İstasyon: önce lamba tepsisini 2 vidayla (somunsuz, plastiğe diş açar) sonra 3 kartı bantla tak. Panoyu 2 vida + somunla arkaya tak.
5. Bakır: 1. bant yuvarlak yüzün üst kenarına, 2. bant onun 4 mm altına. Uçları yandan içeri kıvır, kabloyu içeride lehimle. Bantlar birbirine değmesin.
6. Tabanı çift taraflı bantla yere yapıştır. Bantlarda sürekli 5 V var: çarpmaz ama üstlerine metal değdirme.

## Bilgisayarda bakılanlar
- Robot 0° ve ±45°'den, 2 cm sağa/sola kaymış ve ±6° eğikken istasyona çarpmıyor (27 durum, çizim ölçüleriyle; gerçek robotta ölçülmedi).
- Yanaşma benzetimi: robot olduğu yerde döner, ışığı gördüğü aralığın ortasına yönelir, 5 cm ilerler, tekrar bakar. 3 lamba + 20° göz ile ortalama %95 oturuyor; kartların görme açısı bilinmediği için 27 olasılık denendi. Yanaşma kodu henüz yazılmadı, gerçekte denenmedi.
- Mıknatıslar hesapla 7-14 N tutuyor, pimler ~4 N geri itiyor.
- İlaç sepeti istasyonun üstünden geçer; istasyonun kartları en çok yerden 7,3 cm.
- `SARJ_ISTASYONU_GORSEL.png` ESKİ tasarım (düz yüz, pimler istasyonda); artık kullanılmaz.

## Şarj devresi ilk deneme (masada)
1. Çıkış pile, USB takılınca CR ışığı en geç 5 sn'de yanmalı; çekince 2 sn'de sönmeli.
2. USB takılı değilken VIN-GND arası 0 V olmalı.
3. Sunumda pil tam dolu olmasın: dolu pilde şarj ışığı yanmaz.
4. Eski adaptör ile bu devre pile aynı anda bağlanmaz. Eski adaptörün etiketi 12,6 V'u aşmamalı.
