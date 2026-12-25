# ÇDTP denge robotu: proje özeti

Bu dosyayı kendi yapay zekâ sohbetine yapıştır, projeyi baştan anlatmana gerek kalmaz. Bilgiler 14 Aralık 2026 itibarıyladır; robotta sonradan değişen bir şey varsa onu da yaz.

## Proje ne?

İki teker üstünde kendi dengesini sağlayan, ev içinde ilaç kutusu taşıyan robot (YTÜ ÇDTP). Şartnamedeki zorunlu modüller:

- **A. Denge:** 30 sn dengede durma, kontrollü hareket. Üçüncü teker ya da destek yasak.
- **B. Eldiven:** Kablosuz ileri, geri, sağ, sol, dur komutları.
- **C. Şarj istasyonu:** Robot son 30 cm'de istasyonu IR ile kendisi bulup yerleşir, şarj kendiliğinden başlar.
- **D. Telefon uygulaması:** Şarj ve eğim bilgisini gösterir, görevi kamerayla izler, rapor üretir.
- **E. Yük:** İlaç kutusunu düşürmeden taşıma.

## Parçalar

| Parça | Görevi |
|---|---|
| ESP32 DevKit | Ana kart. Pinleri 3,3 V ile çalışır, 5 V verilmez |
| 2 × A4988 | Motor sürücüleri. Vref 0,62 V ve 0,61 V, motor başına yaklaşık 0,78 A |
| 2 × 17HS4401 | Step motor, 200 adım/tur (tam adım) |
| MPU6050 | Eğim sensörü, I2C adresi 0x68. Robotta **ters takılı**, kod buna göre yazıldı. Yerini değiştirmeyin |
| 3S Li-ion pil | 9–12,6 V |
| LM2596 | 12 V'u ESP32 için 5,0 V'a düşürür |
| 2 × 100 µF kondansatör (en az 35 V) | Her sürücünün güç girişinde bir tane |
| 3 × FC-51 tipi IR kartı | Engel sensörü |

## Bağlantılar

Çizim: `Kod/tam_baglanti_semasi.png`. Kablo kablo liste: `Kod/BAGLANTI_TABLOSU.md`.

**Güç**

| Nereden | Nereye |
|---|---|
| Pil + | Ana anahtar → iki sürücünün VMOT'u ve LM2596 IN+ |
| Pil − | İki sürücünün VMOT yanındaki GND'si ve LM2596 IN− |
| LM2596 OUT+ (5,0 V) | ESP32 VIN |
| ESP32 GND | Ortak GND |
| ESP32 3V3 | Sürücülerin VDD'si, MPU6050 VCC, IR kartlarının VCC'si |
| Kondansatör | Uzun bacak (+) VMOT'a, çizgili bacak (−) yanındaki GND'ye |

Bütün GND'ler ortaktır. Bu ESP32'de tek sağlam GND pini var, o kullanılıyor.

**Sinyal**

| ESP32 pini | Nereye |
|---|---|
| GPIO26 / GPIO27 | Sağ sürücü STEP / DIR |
| GPIO32 / GPIO33 | Sol sürücü STEP / DIR |
| GPIO21 / GPIO22 | MPU6050 SDA / SCL |
| GPIO35 / GPIO16 / GPIO34 | Sol / orta / sağ IR OUT |

Sürücülerde RST ile SLP birbirine bağlı; EN, MS1, MS2, MS3 boş. Motor bobinleri: 1A–1B bir bobin, 2A–2B öbür bobin.

## Ne yaptık?

- **Gövde:** 3D baskı şasi tasarlandı (PLA, M3 vida). Son eklenen parçalar tek tablada: yeni jantlar, motor beşiği, öndeki ilaç tepsisi, IR kılavuzu. Dosya: `CDTP-Robot-Sasi-v2/TABLA_256x256/Tabla3_v3_jant_besik_sepet_kapak.3mf`. Montaj: `CDTP-Robot-Sasi-v2/MONTAJ.md`, bölüm 10.
- **ESP32 ve sinyal kabloları:** Motor pinlerinde GND'ye ya da 3,3 V'a kısa devre görülmedi.
- **Eğim sensörü:** Okunuyor. Robot dik tutulduğunda yaklaşık −6° gösteriyor, kod bunu başlangıç değeri olarak kullanıyor.
- **Motorlar:** Sağ motor 13 Aralık'ta iki yöne de döndü. Sol motor henüz doğrulanmadı.
- **Denge kodu:** `Kod/denge/denge.ino` yazıldı ve ESP32'ye yüklendi. Motorlarla henüz denenmedi, denge ayarları başlangıç değerinde.

## Denge kodu nasıl kullanılır?

Açılışta 2 saniye robotu kıpırdatma. Robot dik konumda yarım saniye kalınca **denge kendiliğinden başlar**, 35°'den fazla eğilirse durur. Komutlar seri monitörden (115200) yazılır ve ayarlar kaydedilir:

| Komut | Ne yapar |
|---|---|
| `t` | Motor testi: önce sağ, sonra sol motor 1 tur "ileri" |
| `sag` / `sol` | O motorun yönünü çevirir |
| `s` | Şu anki açıyı denge noktası yapar |
| `kp 45`, `ki 0`, `kd 1.2`, `kv 0.004` | Denge ayarları |
| `a` / `x` / `?` | Açıyı göster / dengeyi durdur-başlat / ayarları göster |

## Sıradaki işler

1. **Güç tarafını baştan kontrol edin.** Pil, regülatör ve sürücüler doğrulanmış sayılmaz. Pili takmadan önce:
   - Ölçü aletiyle pilin + ve − ucunu doğrulayın.
   - Kondansatörlerin yönüne ve sağlamlığına bakın; şüpheli olanı yenileyin.
   - VMOT ile GND arasında kısa devre olmadığını ölçün.
   - Önce yalnız LM2596'yı besleyip çıkışını 5,0 V yapın, sonra sürücüleri teker teker bağlayın.
2. Robotu yan yatırıp `t` ile motor testi yapın, ters dönen motoru `sag` ya da `sol` ile düzeltin.
3. Robotu elle tutarak dengeyi deneyin ve ayarlayın.
4. IR'ları tamamlayın: orta kart bağlı değil, sağ kartın ışığı yanmıyor ve kabloları söküldü.
5. İstasyonu bulmak için VS1838B ya da TSOP38238 alıcı gerekir. Eldeki FC-51 kartları yalnız engel görür, istasyonun 38 kHz sinyalini tanımaz.
6. Henüz yapılmayanlar: motor hattına sigorta (şartnamede zorunlu, şemada yok), şarj istasyonu ve robottaki şarj temasları. Eldiven ve telefon uygulaması bu özetin dışında.

## Dikkat

- Motor kablosunu pil bağlıyken takıp çıkarmayın, sürücü yanar.
- USB takılıyken LM2596 OUT+ → VIN kablosunu çıkarın, iki besleme çakışmasın.
- IR kartlarını 5 V'a değil 3,3 V'a bağlayın.
