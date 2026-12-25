# Telefon uygulaması: kurulum ve deneme

Durum (22.12.2026): 53 testin hepsi geçti; kare bulma da çizilmiş görüntülerde uygulamanın içinde çalışıyor. iPhone 13'e kuruldu ve açılıyor (22.12.2026, ücretsiz hesap: 7 gün sonra yeniden kurulmalı). **Kamerayla ve gerçek robotla henüz denenmedi.** Görünüş: `tasarim/yeni_tasarim.png`.

## Klasörler
- `uygulama/` Flutter uygulaması (iPhone ve Android)
- `isaretler/` yazdırılacak kareler (`ARUCO_YAZDIR.pdf`) ve robottaki yerleri (`YERLESIM.png`)
- `sahte_robot/` robot yokken yerine geçen küçük program
- `esp32/telemetri.h` robotun koduna eklenecek dosya
- `prototip/` aynı mantığın Python hâli ve denemeleri
- `tasarim/` ekranların önizlemesi

## 1. Gerekenler
- Flutter 3.50.1: kuruldu (`brew install --cask flutter`)
- Xcode: App Store'dan. iPhone'a uygulama kurmak ve OpenCV'yi derlemek için şart.
- CMake 4.5.2: kuruldu (`brew install cmake`). Kareleri bulan OpenCV'yi derler.

## 2. Çalışma klasörü
Derleme `~/cdtp_uygulama` içinde yapılır, çünkü buradaki yolda "ç" var ve derleyiciler takılabilir. Değişiklikler `uygulama/` klasörüne geri kopyalanır. Kamera ve ağ izinleri eklendi.

## 3. Test
```bash
cd ~/cdtp_uygulama && flutter analyze && flutter test
```

## 4. Robot olmadan deneme
Telefon ve Mac aynı Wi-Fi'da olsun. Mac'te:
```bash
python3 ~/Desktop/çdtp/Uygulama/sahte_robot/sahte_robot.py
```
Yazdığı adresi uygulamada Ayarlar > Robotun adresi'ne gir.

## 5. Robotla deneme
1. Robotta `Entegre/DengeKontrol_CDTP` kodu olmalı (22.12.2026'da yüklendi). Eski `Kod/denge` yüklenmez.
2. Telefonu `DengeRobotu` Wi-Fi'ına bağla. Sürüş, motor testi, sensör sıfırlama ve hız ayarları: ana ekranda sol üstteki oyun kolu simgesi (Geliştirici seçenekleri).
3. Ayarlar > Kamerayı ölç (telefon başına bir kez; uzaklığı ekranda gir, 100–150 cm iyi; robotun açık olması gerekmez).
4. Telefonu yan çevirip sabitle: robotun yanından, 1,5–2 m uzaktan, yerden 60–120 cm yukarıda, hafif aşağı bakacak. Işık bol olsun. Daha alçakta robotun yönü bazen ters ölçülüyor.

## Eksik kalanlar
- İlaç kutusu: 2,5 ya da 2 cm'lik kareler (sığan büyük olan; 2 cm'likte telefon en çok 1,5 m uzakta) (no 10 sağ, 11 sol, 12 ön yüz) hazır, yerleri ölçülmez; uygulama ilk gördüğü yeri öğrenir, 6 cm'den çok kayıp 1 saniye öyle kalırsa bütün testlerde "kaldı" der. Kutunun yüzü 4 cm'den darsa kare sığmaz, küçültmek gerekir. Kutu hiç görünmezse Bütünleşik kalır, diğer testlerde rapora yalnız "görünmedi" yazılır.
- Şarj ve pil bilgisi robottan ESP32'ye bağlı değil. Bağlanana kadar "bilinmiyor" yazar; Şarj ve Bütünleşik testleri başlamaz.
- Şarj istasyonu yapılmadı.
