# ÇDTP Denge Robotu: Güncel Teknik Özet (25 Aralık 2026)

Bu dosya, "CDTP_Denge_Robotu_AI_Ozeti.md" dosyasının **yerine geçer**. O özet robot kodunun eski sürümüne göre yazılmıştı; eldiven, mobil uygulama ve yeni denge ayarları içinde yoktu. Buradaki sayılar robotun, eldivenin ve uygulamanın güncel kaynak kodundan alındı.

**Rapor yazan yapay zekâya:** En alttaki "Rapor yazım kuralları" bölümüne uy. Durumu "denenmedi" ya da "yapılmadı" olan hiçbir şeyi tamamlanmış gibi yazma.

---

## 0. Eski özete göre ne değişti?

| Konu | Eski özet | Güncel durum |
|---|---|---|
| Eldiven | Gelecek çalışma | **Entegre edildi**, robot eldivenle sürüldü. Sürüş hissi iyileştirilecek |
| Mobil uygulama | Web sayfası / PWA | **Flutter ile ayrı uygulama** yazıldı, iPhone'a kuruldu, robot bu uygulamadan sürüldü |
| Telefon kamerası | Kapsam dışı | **Uygulamanın içinde yazıldı** (ArUco ile takip, geçti/kaldı kararı, rapor). Gerçek robotla tam test kaydı henüz yok |
| Motor hattı sigortası | Yok | **Takıldı** (ekip beyanı; değeri rapora yazılacak) |
| Şarj istasyonu | 38 kHz alıcı (VS1838B/TSOP38238) | **Tasarım değişti:** FC-51 IR kartları + bakır plaka teması. Devre tasarlandı; kurulup denenmedi, yanaşma yazılımı yok |
| Pil voltaj ölçümü | Bağlı değil | Hâlâ bağlı değil |
| Denge ayarları | kp 500, kd 80, kv 6, kx 4 | **kp 380, kd 40, kv 7, kx 2** ve yumuşak hızlanma |
| İleri/geri ve sağ/sol yönü | Ters çalışıyordu | Yazılımda düzeltildi |

---

## 1. Proje özeti

YTÜ Çok Disiplinli Tasarım Projesi: iki teker üzerinde kendi dengesini sağlayan, ev içinde ilaç kutusu taşıyan, eldivenle yönlendirilen ve telefon uygulamasıyla izlenen robot.

| Modül | Şartnamenin istediği | Durum |
|---|---|---|
| **A. Denge** | Desteksiz 30 sn denge, kontrollü hareket | Çalışıyor. Motor titremesi var; 30 sn sonucu kayıt altına alınmalı |
| **B. Eldiven** | Kablosuz ileri, geri, sağ, sol, dur | Çalışıyor. Hassasiyeti iyileştirilecek |
| **C. Şarj istasyonu** | Son 30 cm'de IR ile kendisi yerleşir, şarj kendiliğinden başlar | Devre tasarlandı. Kurulum ve deneme yapılmadı, otonom yanaşma yazılmadı |
| **D. Mobil uygulama** | Şarj/eğim bilgisi, kamerayla takip, otomatik karar ve rapor | Yazıldı, telefona kuruldu. Eğim canlı geliyor; pil ve şarj bilgisi "bilinmiyor" |
| **E. Yük** | İlaç kutusunu düşürmeden taşıma | Taşıma tepsisi tasarlandı. Kutuyla görev sonucu kaydedilmedi |

---

## 2. Donanım ve pin haritası

| Bileşen | Özellik | ESP32 bağlantısı |
|---|---|---|
| ESP32 DevKit | Ana kart, çift çekirdek, 3,3 V mantık | LM2596 5,0 V → VIN (USB ile aynı anda bağlanmaz) |
| Sağ motor + A4988 (M1) | 17HS4401, 200 adım/tur, Vref ≈ 0,62 V (≈ 0,78 A) | STEP 26, DIR 27 |
| Sol motor + A4988 (M2) | 17HS4401, 200 adım/tur, Vref ≈ 0,61 V | STEP 32, DIR 33 |
| MPU6050 | İvmeölçer + jiroskop, gövdede ters takılı | SDA 21, SCL 22, 3,3 V |
| FC-51 IR kartları | 2 adet: biri ortada düz karşıya, biri solda 40° dönük; sağ boş | Orta 34, sol 16 |
| Güç | 3S Li-ion (9–12,6 V), LM2596, her sürücüde 100 µF kondansatör, ana anahtar, sigorta | Ortak GND |
| Pil ölçümü | Yazılımı hazır (`BAT_ADC_PIN = -1`) | Bağlı değil |
| Şarj algılama | Yazılımı hazır (`SARJ_PIN = -1`) | Bağlı değil |

- A4988'lerde RST–SLP köprülü; EN, MS1, MS2, MS3 boş. Motorlar **tam adımda** çalışır.
- Robotta ölçülen değerler: teker çapı **65 mm**, tekerler arası **165 mm**. Bir motor adımı yerde yaklaşık **1,02 mm**.
- Gövde: 3D baskı (PLA), M3 vida ve somun. Jantlar, motor beşiği ve öndeki ilaç tepsisi projeye özel tasarlandı.

---

## 3. Sistem mimarisi

```
Eldiven (ESP32-C3 + IMU) --ESP-NOW, kanal 6--> Robot (ESP32) <--Wi-Fi / HTTP--> Mobil uygulama (Flutter)
                                                  |                                 |
                                         MPU6050, 2 step motor              Telefon kamerası (ArUco)
```

- Robot kendi Wi-Fi ağını açar (`DengeRobotu`, 192.168.4.1). İnternet ya da modem gerekmez.
- Aynı anda telefon Wi-Fi'dan, eldiven ESP-NOW'dan bağlıdır; ikisi de kanal 6'yı kullanır.
- Uygulamadaki **"Kim sürsün?"** seçimi robotu eldivenin mi telefonun mu süreceğini belirler. Robot açılınca eldiven seçilidir. "Dur" her durumda çalışır.

---

## 4. Robot yazılımı (`Entegre/DengeKontrol_CDTP`)

### 4.1 Görevler
- **Çekirdek 1, `controlTask` (200 Hz, 5 ms):** sensör okuma, eğim hesabı, denge, eldiven komutları, güvenlik.
- **Çekirdek 0, `webTask`:** Wi-Fi ve HTTP arayüzü.
- **40 kHz donanım zamanlayıcısı (kesme):** iki motorun STEP/DIR darbeleri. GPIO 32–33 için ESP32'nin ikinci çıkış yazmacı (`GPIO_OUT1`) ayrıca kullanılır.
- Çekirdekler arası komutlar FreeRTOS kuyruğuyla, durum bilgisi kilitle (spinlock) aktarılır.

### 4.2 Eğim hesabı
- İvmeölçer ±4 g, jiroskop ±500 °/sn, iç filtre 44 Hz, I2C 100 kHz.
- Açılışta 400 örnekle (2 sn) jiroskop sıfırlanır. Robot bu sırada kıpırdarsa ölçüm kabul edilmez, tekrarlanır.
- Tamamlayıcı filtre: `açı = α·(açı + hız·dt) + (1−α)·ivme_açısı`. Dengedeyken **α = 0,998**, beklerken en çok 0,99.
- Tekerin hızlanması ivmeölçeri yanılttığı için ivme telafisi vardır (`accComp = 0,8`).
- Net eğim: `tilt = açı − offset`. Koddaki varsayılan offset −6,0°; robotta kayıtlı değer 24 Aralık okumasında **−1,0°**. Kalibrasyonla değişir.
- I2C hattı kilitlenirse yazılım kendisi çözer (yeniden başlatmalarda görülen "MPU bulunamadı" hatasının çözümü).

### 4.3 Denge denetleyicisi
Step motor torkla değil hızla sürüldüğü için denetleyici çıkışı **tekerlek ivmesidir**:

```
yatış  = atan(istenen_ivme / g)
tutma  = sınırla(istenen_ivme − kp·yatış + kv·(hız − istenen_hız) + kx·(konum − istenen_konum), ±kp·maxLean)
ivme   = sınırla(kp·tilt + kd·eğim_hızı + tutma, ±maxAccel)
hız    = sınırla(hız + ivme·dt, ±maxSpeed)
sağ motor = hız + dönüş        sol motor = hız − dönüş
```

- **Yumuşak hızlanma:** istenen hız birden değil, ivmesi de sınırlanarak (jerk sınırı) artar. Hızlanma için gereken eğim denetleyiciye baştan verilir.
- Dönüş, dengenin ihtiyaç duyduğu hız payını kullanamaz.

| Ayar | Değer | Not |
|---|---|---|
| kp / kd / kv / kx | 380 / 40 / 7 / 2 | |
| maxSpeed | 1000 adım/sn | ≈ 1,0 m/sn |
| maxAccel | 3500 adım/sn² | |
| maxLean | 8° | |
| driveSpeed | 600 adım/sn | ≈ 0,6 m/sn |
| driveAccel | 800 adım/sn² | |
| turnSpeed | varsayılan 200; robotta kayıtlı 510 adım/sn | Kayıtlı değer 22 Aralık yedeğinden |

Ayarlar ESP32'nin kalıcı belleğinde (NVS) saklanır ve uygulamadan değiştirilebilir.

### 4.4 Neden bu ayarlar?
Eski ayarlarda hızlı ileriden geriye geçince robot düşüyordu. Bilgisayar benzetiminde 40 farklı olası robotun eski kodla **38'i**, yeni kodla **0'ı** düştü. Bu bir **benzetim** sonucudur; gerçek robotta ileri hareketin hâlâ yavaş ve titreşimli olduğu görüldü, yani model gerçeği tam yansıtmadı.

### 4.5 Durumlar ve güvenlik
- Durumlar: kapalı, dik tutulmayı bekliyor, dengede, yön testi.
- **Kendiliğinden başlama:** jiroskop sıfırlandıktan sonra eğim 5°'nin altında ve dönme hızı 30 °/sn'nin altında 0,5 sn kalırsa motorlar başlar. "Dur"a basılırsa kendiliğinden başlamaz.
- Eğim 35°'yi geçerse motorlar durur.
- 0,7 sn azami hızda kalırsa durur; yeniden başlaması için önce yatırılıp sonra dik tutulmalıdır.
- Sensörden 100 ms veri gelmezse ya da veri 200 ms donarsa durur.
- Telefondan 450 ms, eldivenden 300 ms komut gelmezse robot yumuşakça durur ve dengede kalır.

---

## 5. Eldiven (`Entegre/Eldiven`)

| Özellik | Değer |
|---|---|
| Kart | ESP32-C3 SuperMini |
| Sensör | IMU (ivmeölçer + jiroskop), SDA 5, SCL 7 |
| Kullanıcı arayüzü | 1 düğme (GPIO 6), 2 renk durum ışığı |
| Haberleşme | ESP-NOW, 40 ms'de bir (25 Hz) 14 baytlık paket |
| Eğim hesabı | 100 Hz tamamlayıcı filtre |

- **Oransal komut:** yalnız yön değil, elin eğimine göre −100…+100 hız ve dönüş gönderir.
- 10°'ye kadar **dur**. Tam hız ileri 38°, geri 32°; tam dönüş 38°. Az eğimde yavaş, çok eğimde hızlı olacak biçimde eğri uygulanır.
- **Kalibrasyon:** her açılışta el düz tutulup düğmeye kısa basılır. Düğmeye 2 sn basınca kişiye özel yön öğretme başlar (düz, ileri, sağ).
- Eli sağa yatırırken oluşan küçük ileri/geri kaçmalar süzülür.
- **Güvenlik:** paket sürümü ve sıra numarası denetlenir; robot yalnız eşleştiği eldiveni dinler; bağlantı kurulunca el önce düz konuma gelmeden hareket başlamaz.
- **Deneme sonucu:** robot eldivenle sürüldü, önceki sürüme göre daha iyi. Robotun eli takip etme hissi henüz yeterli değil. Kullanılan eldivenin ivme sensörünün ince ayarı yapılmadı.

---

## 6. Mobil uygulama (Modül D) (`Uygulama/uygulama`)

Flutter ile yazıldı (iOS ve Android için ortak kod). İki iPhone'a kuruldu (güncel sürüm birinde, ötekinde önceki sürüm var); Android'de denenmedi. Eski özetteki PWA/web kumandanın yerine bu uygulama kullanılıyor.

### 6.1 Ekranlar
- **Ana ekran:** bağlantı, canlı eğim, pil ve şarj durumu, eldiven durumu, görev seçimi.
- **Test ekranı:** kamera görüntüsü, robotun izi, hareket ve yön yazısı, sayaç, "Testi başlat/bitir".
- **Sonuç ve raporlar:** geçti/kaldı, nedeni, ölçümler, paylaşma.
- **Ayarlar:** robot adresi ve kamera mesafe ayarı (1,5 m'den tek ölçüm).
- **Geliştirici seçenekleri:** sürüş kolu, eldiven/telefon seçimi, canlı eldiven testi, motor testi, yön testi, sensör sıfırlama, "Dik tutup kalibre et", denge ayarları.

### 6.2 Robotla haberleşme

| Adres | Görev |
|---|---|
| `GET /durum` | Eğim, denge, pil, şarj, eldiven bilgisi. **Saniyede 2 kez** okunur (şartname en az 1 Hz ister) |
| `GET /api/state` | Ayrıntılı durum (geliştirici ekranında saniyede 5 kez) |
| `GET /api/params` | Denge ayarları |
| `POST /api/cmd` | Başlat, dur, sür, ayarla, kaydet, kalibrasyon |

Robotun ölçmediği bilgi uydurulmaz: pil ve şarj ucu bağlı olmadığı için uygulama **"bilinmiyor"** yazar. Bu yüzden Şarj ve Bütünleşik testleri şu an başlatılamaz.

### 6.3 Kamerayla takip
- Robotun üzerinde 4 ArUco işareti var (DICT_4X4_50): üst 4,5 cm, sağ ve sol 5,5 cm, arka 5 cm. Yerleri robotta ölçülüp koda girildi.
- İlaç kutusu için 3 cm'lik üç etiket (sağ, sol, ön) tasarlandı.
- 1080p görüntü OpenCV ile telefonda işlenir. İşaretlerin köşelerinden robotun üç boyutlu yeri ve yönü bulunur (`solvePnP`).
- Hareket sınıfları: dengede duruyor, ileri, geri, sola dönüyor, sağa dönüyor, toparlanıyor, görünmüyor.
- Karar 1 saniyelik yer değişimine bakar: 7 cm'den fazla ilerleme ya da 14°'den fazla dönüş hareket sayılır. Yazının zıplamaması için yeni durum 0,3 sn sürmelidir.

### 6.4 Otomatik geçti/kaldı kararı

| Görev | Süre | Geçme koşulu |
|---|---|---|
| Statik denge | 30 sn | Devrilmeden durur, başladığı yerden 0,5 m'den az uzaklaşır |
| Yönlendirme, ileri/geri | en çok 30 sn | Doğru yönde 0,80–1,20 m |
| Yönlendirme, sağ/sol | en çok 30 sn | Doğru yönde 70–110° |
| Şarj etme | en çok 60 sn | Yerleştikten sonra en geç 5 sn içinde şarj başlar |
| Bütünleşik | en çok 180 sn | Kutu düşmez, başta ve hedefte beklenir, şarj en geç 5 sn'de başlar |

Şu durumlarda test kalır: eğim 30°'yi geçerse, kutu yerinden 6 cm'den fazla oynayıp öyle kalırsa, robot verisi 2 sn'den uzun kesilirse ya da robot görüntülerin %60'ından azında görünürse.

### 6.5 Değiştirilemez rapor
Her test zaman damgası, ölçümler, karar ve videoyla telefonda saklanır. Raporun **SHA-256 özeti** içeriğinden, videosundan ve bir önceki raporun özetinden hesaplanır. Kayıt sonradan değiştirilirse uygulama bunu gösterir.

### 6.6 Doğrulama durumu
- Bilgisayarda 61 otomatik testin **61’i geçti** (25 Aralık 2026).
- Gerçek robotla: canlı eğim, sürüş, motor testi ve ayar değiştirme **çalıştı**.
- Kamerayla gerçek robot üzerinde tam test ve rapor kaydı: **henüz yapılmadı**. "Dik tutup kalibre et" özelliğinin robottaki sonucu da kaydedilmedi.

---

## 7. Şarj istasyonu (Modül C): tasarım, henüz kurulmadı

**Enerji yolu:** 3S pil adaptörü (çıkışı 12,6 V olmalı, etiketi doğrulanacak) → istasyondaki iki bakır plaka → robottaki iki bakır plaka → 1N5822 diyot → sigorta → pil.

- Plakalar **yan yana**: istasyonda 3 cm geniş, 3 cm aralıklı; robotta 2 cm geniş, 4 cm aralıklı. Fark, yanaşma hatasına pay bırakır.
- **Diyot**, robot dolaşırken plakalarda pil gerilimi bulunmasını engeller. Gerilim düşümü yüzünden pil tam dolmaz.
- **Şarj göstergesi:** robottaki 12–24 V sinyal lambası plakalara paralel bağlıdır. Robot temas edince yanar, ayrılınca söner; yazılımla yakılamaz. Lamba plakalarda gerilim olduğunu gösterir, pile giden akımı ölçmez.
- **IR:** istasyonda 3 FC-51 kartı yalnız verici (orta düz, yanlar 40° dışa), robotta 2 FC-51 kartı yalnız alıcı olarak kullanılacak; robottakilerin verici LED'i kapatılacak. İstasyon kartları LM2596 ile 5 V'tan beslenir.
- 38 kHz alıcı **kullanılmıyor**. FC-51 modülasyonsuz çalıştığı için ortam ışığından etkilenebilir; 30 cm'den algılama henüz denenmedi.

**Eksikler:** devrenin kurulması, 30 cm IR denemesi, otonom yanaşma yazılımı, şarjda motorların kendiliğinden durması, pilin koruma kartının (BMS) doğrulanması.

---

## 8. Test durumu

| Konu | Sonuç |
|---|---|
| Kendi dengesinde durma | Çalıştı (süre kaydı eklenmeli) |
| Uygulamadan ileri, geri, sağ, sol | Çalıştı; yön terslikleri düzeltildi |
| Eldivenle sürüş | Çalıştı; hassasiyet iyileştirilecek |
| Eldiven–robot otomatik bağlanma | Çalıştı; masa başı denemede kayıp paket görülmedi |
| Kamerayla görev değerlendirme | Gerçek robotla denenmedi |
| İlaç kutusuyla taşıma | Sonuç kaydı yok |
| Şarj ve otonom yanaşma | Denenmedi |

**Bilinen sorunlar**
1. Dururken ve yön değiştirirken motor titriyor. En olası neden tam adım kullanımı.
2. İleri/geri hareket yavaş.
3. Eldiven, el hareketini yeterince doğal takip etmiyor.

**Sıradaki işler**
1. Sürücülerde MS1 ve MS2'yi 3,3 V'a bağlayıp 1/8 adıma geçmek ve yazılımda `microStep = 8` yapmak (ikisi aynı anda).
2. Sürüş sırasında robottan ölçüm alıp hız ve denge ayarlarını buna göre yapmak.
3. Şarj istasyonunu kurmak, IR'ı 30 cm'den denemek, yanaşma yazılımını yazmak.
4. Pil gerilim bölücüsünü ve şarj algılama ucunu bağlamak.
5. Kamerayla görev testlerini gerçek robotta kaydetmek.

---

## 9. Rapora ekipçe eklenecekler

- [ ] Ekip üyeleri ve her birinin katkısı (şartnamede zorunlu)
- [ ] Sigorta değeri, pil kapasitesi, BMS bilgisi, adaptör etiketi (V / A)
- [ ] 30 sn denge denemesinin sonucu, tarihi ve videosu
- [ ] Robot, eldiven, uygulama ekranı ve istasyon fotoğrafları
- [ ] Maliyet tablosu

---

## Rapor yazım kuralları (yapay zekâ için)

- Akademik ve sade Türkçe kullan. Teknik değerleri bu dosyadan al, yenisini uydurma.
- "Çalıştı" yazanları gerçekleştirilen iş olarak; "denenmedi", "yapılmadı" ya da "tasarım" yazanları tasarım veya gelecek çalışma olarak anlat.
- Benzetim sonucunu gerçek robot sonucu gibi sunma.
- Eksik bilgiye `[DOLDURULACAK]` yaz.
- Eski özetle çelişen her yerde bu dosyayı esas al.
