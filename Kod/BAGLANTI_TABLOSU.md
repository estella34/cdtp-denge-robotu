# ÇDTP robot – bağlantı tablosu

Şema: `tam_baglanti_semasi.png` (çizen kod: `sema/tam_sema.py`).
Her satır **bir kablo**. Taktıkça başındaki kutuyu işaretle.

## 1. Güç (kalın kablo, pil bağlı değilken tak)

| ✓ | Nereden | Nereye | Not |
|---|---|---|---|
| ☐ | Pil **+** | Ana anahtar 1. ucu | |
| ☐ | Ana anahtar 2. ucu | **12 V hattı** (ortak nokta) | |
| ☐ | 12 V hattı | Sürücü 1 **VMOT** | |
| ☐ | 12 V hattı | Sürücü 2 **VMOT** | |
| ☐ | 12 V hattı | LM2596 **IN+** | |
| ☐ | Pil **−** | **güç GND** (ortak nokta) | |
| ☐ | güç GND | Sürücü 1 **GND** (VMOT'un yanındaki) | |
| ☐ | güç GND | Sürücü 2 **GND** (VMOT'un yanındaki) | |
| ☐ | güç GND | LM2596 **IN−** | |

## 2. Kondansatörler (100 µF 50 V, iki tane)

| ✓ | Uzun bacak (+) | Çizgili bacak (−) |
|---|---|---|
| ☐ | Sürücü 1 VMOT | Sürücü 1 GND (VMOT'un yanındaki) |
| ☐ | Sürücü 2 VMOT | Sürücü 2 GND (VMOT'un yanındaki) |

Sürücüye olabildiğince yakın olsun. Ters takılırsa ısınır, şişer.

## 3. Regülatör → ESP32

| ✓ | Nereden | Nereye | Not |
|---|---|---|---|
| ☐ | LM2596 **OUT+** | ESP32 **VIN** | Önce çıkışı ölçü aletiyle **5,0 V** yap, sonra tak |
| ☐ | LM2596 **OUT−** | ESP32 **GND** | |

USB ile program yüklerken OUT+ → VIN kablosunu çıkar (iki besleme çakışmasın).

## 4. Sürücüler (ince kablo)

| ✓ | ESP32 / hat | Sürücü 1 – SAĞ | ESP32 / hat | Sürücü 2 – SOL |
|---|---|---|---|---|
| ☐ | **GPIO26** | STEP | **GPIO32** | STEP |
| ☐ | **GPIO27** | DIR | **GPIO33** | DIR |
| ☐ | 3,3 V hattı | VDD | 3,3 V hattı | VDD |
| ☐ | GND hattı | GND (VDD'nin yanındaki) | GND hattı | GND (VDD'nin yanındaki) |
| ☐ | köprü | RST ↔ SLP | köprü | RST ↔ SLP |
| ☐ | boş | EN, MS1, MS2, MS3 | boş | EN, MS1, MS2, MS3 |

## 5. Motorlar (17HS4401)

| ✓ | Sürücü pini | Kablo rengi (çoğu 17HS4401) |
|---|---|---|
| ☐ | 1A | siyah |
| ☐ | 1B | yeşil |
| ☐ | 2A | kırmızı |
| ☐ | 2B | mavi |

Renkler motora göre değişebilir. Emin değilsen ölçü aletini direnç (Ω) ayarına al: **aynı bobinin iki ucu** arasında ~2 Ω çıkar, farklı bobinler arasında hiç çıkmaz. 1A–1B bir bobin, 2A–2B öbür bobin olmalı.
Motor ters dönerse kodda yönü çevir ya da **bir bobinin iki ucunu** (ör. 1A ↔ 1B) yer değiştir.
**Motor kablosunu pil bağlıyken asla takıp çıkarma**: sürücü yanar.

## 6. Gyro (MPU6050)

| ✓ | MPU6050 | Nereye |
|---|---|---|
| ☐ | VCC | 3,3 V hattı |
| ☐ | GND | GND hattı |
| ☐ | SDA | **GPIO21** |
| ☐ | SCL | **GPIO22** |

## 7. IR kartları (FC-51 tipi, 3 tane)

| ✓ | Kart | VCC | GND | OUT |
|---|---|---|---|---|
| ☐ | IR SOL | 3,3 V hattı | GND hattı | **GPIO35** |
| ☐ | IR ORTA | 3,3 V hattı | GND hattı | **GPIO16** (kartta "16" ya da "RX2" yazar) |
| ☐ | IR SAĞ | 3,3 V hattı | GND hattı | **GPIO34** |

34 ve 35 yalnız okuma yapan pinler; 16 da okuma için sorunsuz. Kartın pin sırası üstünde yazar, renge değil yazıya bak.

---

## Parçaların önemli değerleri

| Parça | Önemli değerler | Bizde |
|---|---|---|
| **Pil** (3S Li-ion) | Dolu 12,6 V, boş ~9 V. 9 V'un altına indirme | 12 V hattını besler |
| **LM2596** regülatör | Giriş 4,5–40 V, çıkış ayarlı 1,25–37 V, en çok ~2 A (soğutucusuz). Mavi trimpotla ayarlanır | 12 V → **5,0 V** |
| **ESP32** DevKit | VIN 5 V, pinler **3,3 V** (5 V verme!). Pin başına ~12 mA çek | Beyin |
| **A4988** sürücü | VMOT 8–35 V, VDD 3–5,5 V. Vref ayarı akımı belirler: akım = Vref × 1,25 (R100) | Vref 0,62 V ≈ 0,78 A |
| **17HS4401** motor | 1,8°/adım = 200 adım/tur, en çok 1,7 A, bobin ~1,5–2 Ω | Tam adım |
| **MPU6050** gyro | 3,3–5 V, I2C adresi 0x68 | Eğimi ölçer |
| **FC-51** IR | 3,3–5 V, 2–30 cm, engel varsa OUT = 0 V | Engel algılar |
| **Kondansatör** | 100 µF, 50 V elektrolitik, kutuplu | Sürücüleri sıçramadan korur |

## Sıra (ilk çalıştırma)

1. Pili **yalnız** LM2596'ya bağla, trimpotla çıkışı 5,0 V yap, pili çıkar.
2. Tüm kabloları tabloya göre tak (pil yok).
3. Kondansatörlerin yönünü bir kez daha kontrol et.
4. ESP32'yi USB'ye tak, programı yükle, USB'yi çıkar (ya da OUT+ → VIN kablosu takılı değilse USB kalabilir).
5. Ana anahtarı kapalı tutup pili tak, sonra anahtarı aç.
