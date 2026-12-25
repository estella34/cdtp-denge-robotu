# ÇDTP Denge Robotu — Kurulum, Kalibrasyon ve Telefon Uygulaması Kılavuzu

Bu proje, paylaştığınız `DengeKontrol.ino` dosyasının YTÜ ÇDTP iki tekerlekli denge robotu donanımına ve telefon uygulamasına uyarlanmış halidir.

## Dosya Yapısı

- `DengeKontrol_CDTP/DengeKontrol_CDTP.ino` — ESP32 denge + web API + dahili kumanda kodu
- `telefon-uygulamasi/` — Bağımsız mobil PWA kumanda uygulaması (`index.html`, `styles.css`, `app.js`, `manifest.json`, `icon.svg`)
- `KURULUM_VE_KULLANIM.md` — Bu kılavuz

---

## 1. Pin Tablosu (ÇDTP Şeması)

| ESP32 Pini | Bağlandığı Yer | Not |
|---|---|---|
| `GPIO26` | Sağ A4988 `STEP` | Motor 1 (M1) |
| `GPIO27` | Sağ A4988 `DIR` | Motor 1 (M1) |
| `GPIO32` | Sol A4988 `STEP` | Motor 2 (M2) — `OUT1` register düzeltmeli |
| `GPIO33` | Sol A4988 `DIR` | Motor 2 (M2) — `OUT1` register düzeltmeli |
| `GPIO21` | MPU6050 `SDA` | 3,3 V, ters takılı (`offset ≈ -6°`) |
| `GPIO22` | MPU6050 `SCL` | 3,3 V |
| `GPIO35` | Sol FC-51 `OUT` | Aktif-LOW, input-only (`INPUT`) |
| `GPIO16` | Orta FC-51 `OUT` | Bağlı değilken dalgalanmayı önlemek için `INPUT_PULLUP` |
| `GPIO34` | Sağ FC-51 `OUT` | Aktif-LOW, input-only (`INPUT`) |
| `BAT_ADC_PIN` | Opsiyonel voltaj bölücü | Şimdilik `-1` (kapalı). Bağlarsanız ör. `36` veya `39` yazın |

---

## 2. Orijinal `DengeKontrol.ino` Üzerinde Yapılan Önemli Değişiklikler

1. **Kritik GPIO32/33 Register Düzeltmesi:**  
   Orijinal kod `1UL << STEP2` ve yalnızca `GPIO_OUT_W1TS_REG` / `GPIO_OUT_W1TC_REG` kullanıyordu. Sol motor `GPIO32` ve `GPIO33`'e bağlandığında bu ifade ESP32'de tanımsız davranış yaratır (sol motor hiç çalışmaz veya yanlış pinleri etkiler). Yeni kodda `GPIO 0..31` için `OUT`, `GPIO 32..39` için `OUT1` register'ları ayrılmıştır.
2. **200 Adım/Tur (Tam Adım) Ölçeklemesi:**  
   `MS1/MS2/MS3` boş olduğu için varsayılan `stepsRev = 200` olarak ayarlandı ve tüm başlangıç kazançları/limitleri buna göre düşürüldü:
   - `kp = 500`, `kd = 80`, `kv = 6`, `kx = 4`
   - `offset = -6.0°`, `startMs = 500 ms`
   - `maxSpeed = 600 adım/sn`, `maxAccel = 2500 adım/sn²`
   - `driveSpeed = 150`, `driveAccel = 250`, `turnSpeed = 90`, `turnAccel = 300`
   - `wifiStop = 0` (Wi-Fi olmadan da 30 sn denge testi yapılabilir)
   - Motor test hızı ve yön testi hızı `stepsRev` ile orantılı hale getirildi.
3. **Telefon İçin Sürekli Sürüş Komutu (`C_JOY`):**  
   `POST /api/cmd` artık `c=joy&f=<[-1..1]>&t=<[-1..1]>` komutunu kabul ediyor. `450 ms` boyunca yeni paket gelmezse (bağlantı koparsa / parmak çekilirse) robot yumuşakça durur.
4. **Kendi Wi-Fi Ağını Açma (AP Modu):**  
   Varsayılan `#define WIFI_USE_AP 1` ile ESP32 kendi ağını açar:
   - Ağ adı: **`DengeRobotu`**
   - Şifre: **`SIFREN_BURAYA`**
   - PID Ayar Paneli: **`http://192.168.4.1/`**
   - Dahili Telefon Kumandası: **`http://192.168.4.1/app`**  
   *(Ev Wi-Fi'ına veya hotspot'a bağlamak isterseniz `WIFI_USE_AP` değerini `0` yapın.)*
5. **CORS & Telemetri Genişletmesi:**  
   `/api/state` yanıtına `ir`, `batV`, `batPct`, `joy` alanları ve tüm `/api/*` uç noktalarına CORS başlıkları eklendi.
6. **ESP32 Çekirdek 2.x / 3.x Uyumluluğu:**  
   `timerBegin` ve `NetworkClient`/`WiFiClient` makrolarla hem 2.x hem 3.x'te derlenecek şekilde ayarlandı.
7. **Seri Monitör Komutları (115200):**  
   `a` (açı/IR/pil), `x` (başla/dur), `s` (şu anki açıyı denge noktası yap), `t` (sırayla sağ/sol motor testi), `?` (ayarları yazdır), `kp <v>`, `kd <v>`, `kv <v>`, `kx <v>`, `save`.

---

## 3. Güvenlik Kontrol Listesi (Pili Takmadan Önce!)

- [ ] **Kısa devre / duman gören pili kullanmayın.** Önce sağlam bir 3S Li-ion paket (veya akım sınırlı güç kaynağı) hazırlayın.
- [ ] **USB takılıyken `LM2596 OUT+ → ESP32 VIN` kablosunu sökün**, iki besleme çakışmasın.
- [ ] **Pil bağlıyken motor kablosunu takıp çıkarmayın**, A4988 anında yanar.
- [ ] Ölçü aletiyle `VMOT` ile `GND` arasında kısa devre olmadığını ve kondansatör yönünü (+ → `VMOT`, çizgili bacak − → `GND`) doğrulayın.
- [ ] Önce yalnızca LM2596'yı besleyip çıkışını **5,0 V** ayarlayın, ardından sürücüleri teker teker bağlayın.
- [ ] IR kartlarının **3,3 V** ile beslendiğinden emin olun.

---

## 4. İlk Çalıştırma ve Kalibrasyon Sırası

1. `DengeKontrol_CDTP/DengeKontrol_CDTP.ino` dosyasını Arduino IDE'de açın, kart olarak **ESP32 Dev Module** seçip yükleyin.
2. Açılışta robotu **2 saniye sabit tutun** (gyro sıfırlanır).
3. Telefonla **`DengeRobotu`** Wi-Fi ağına bağlanın (`SIFREN_BURAYA`), tarayıcıda **`http://192.168.4.1/`** adresini açın.
4. **Motor testi:** Robotu yan yatırın, *Kontrol ve testler* bölümünden `M1 +`, `M1 −`, `M2 +`, `M2 −` butonlarıyla iki motorun da döndüğünü doğrulayın. Ters dönen motor varsa `invM1` / `invM2` ayarını değiştirin.
5. **Gyro / ivme uyumu:** Robotu ileri-geri sallayın. *Gyro / ivme uyumu* **`uyumlu`** yazmalı. **`ters`** yazıyorsa `gyroSign` işaretini çevirin.
6. **Yön testi (tekerler havada):** *Yön testi* butonuna basın. Robotu öne eğdiğinizde tekerler öne, arkaya eğdiğinizde arkaya dönmeli. Ters ise iki motorun yönünü de çevirin (veya `angleSign` / `gyroSign` kontrol edin).
7. **Denge noktası (`offset`):** Motorlar kapalıyken robotu elinizde tam dengede tutup **`Şu anki açı = denge`** butonuna basın.
8. **Denge testi ve PID ayarı:**
   - Robotu elle destekleyerek **`BAŞLA`**ya basın.
   - Zayıf kalıp yatıyorsa **`kp`**'yi 50–100'er artırın.
   - Hızlı salınım / titreme varsa **`kd`**'yi artırın (çok yüksekse aşırı titreme yapar, biraz kısın).
   - Bir yöne yavaşça kaçıyorsa `offset`'i `±0,1°`–`±0,5°` ince ayarlayın (veya **`Otomatik bul`** kullanın) ve **`kv`** ekleyin.
   - İstenen ayarı bulunca **`Kaydet`** butonuna basın (kalıcı NVS hafızasına yazılır).

---

## 5. Telefon Uygulamasını Kullanma

İki seçeneğiniz var:

### Seçenek A — Doğrudan ESP32 Üzerinden (Kurulumsuz)
1. Telefonla **`DengeRobotu`** Wi-Fi ağına bağlanın.
2. Tarayıcıda **`http://192.168.4.1/app`** adresini açın.

### Seçenek B — Tam Özellikli Bağımsız Uygulama (`telefon-uygulamasi/`)
- Bilgisayarda veya telefonda **`telefon-uygulamasi/index.html`** dosyasını açabilirsiniz (HTTPS/HTTP bir yerel sunucudan açarsanız Chrome/Safari'de **"Ana Ekrana Ekle"** ile tam ekran uygulama gibi kurulur).
- IP kutusunda varsayılan **`192.168.4.1`** gelir.
- **Yön Tuşları** veya **Sanal Joystick** modlarını seçip basılı tutarak sürebilirsiniz.
- **Görev Kaydı ve Rapor** bölümünden görevi başlatıp bitirince **TXT Rapor** veya **CSV Log** indirebilirsiniz (ÇDTP Modül D).

---

## 6. Önemli Tavsiye: Mikroadım (1/8 veya 1/16)

Şu an A4988 sürücülerde `MS1 / MS2 / MS3` pinleri boş olduğu için motorlar **tam adımda (200 adım/tur)** çalışır. Tam adım denge robotunda düşük hızlarda sert tıkırtı ve titreşim üretir. İmkânınız olduğunda:
- **1/8 mikroadım:** `MS1 = 3.3V`, `MS2 = 3.3V`, `MS3 = boş/GND` → panelden `stepsRev = 1600`
- **1/16 mikroadım:** `MS1 = 3.3V`, `MS2 = 3.3V`, `MS3 = 3.3V` → panelden `stepsRev = 3200`

1/16'ya geçince `kp` ≈ `6000–8000`, `kd` ≈ `1000–1500`, `maxSpeed` ≈ `4000–6000` civarına yükselterek çok daha sessiz ve stabil denge elde edebilirsiniz.
