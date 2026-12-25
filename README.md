# ÇDTP Denge Robotu

YTÜ Çok Disiplinli Tasarım Projesi: iki teker üzerinde kendi dengesini sağlayan, ev içinde ilaç kutusu taşıyan robot. Eldivenle ya da telefon uygulamasıyla sürülür.

## Ne nerede?

| Klasör | İçinde ne var? |
|---|---|
| `Entegre/DengeKontrol_CDTP` | **Robotun güncel kodu** (ESP32) |
| `Entegre/Eldiven` | Eldivenin kodu |
| `Entegre/benzetim` | Denge ve istasyona yanaşma için bilgisayar modeli |
| `Uygulama/uygulama` | **Telefon uygulaması** (Flutter). Kurulum: `Uygulama/KURULUM.md` |
| `Kod` | Pin ve motor testleri, bağlantı şeması |
| `CDTP-Robot-Sasi-v2` | 3D baskı şasisi ve montaj (`MONTAJ.md`) |
| `CDTP_Denge_Robotu_Kodlari` | Ekibin ilk robot kodu |
| `CDTP_GUNCEL_OZET.md` | Teknik özet |

## Robota yüklemeden önce

1. `Entegre/DengeKontrol_CDTP/DengeKontrol_CDTP.ino` içinde `SIFREN_BURAYA` yazan iki yere kendi şifreni yaz (en az 8 karakter). Gerçek şifreler bilerek konmadı.
2. **Pili çıkar.** USB ve pil aynı anda takılı olmasın.
3. Yükle:

```bash
arduino-cli compile -b esp32:esp32:esp32 Entegre/DengeKontrol_CDTP
arduino-cli upload -b esp32:esp32:esp32:UploadSpeed=115200 -p PORT Entegre/DengeKontrol_CDTP
```

## Durum (25 Aralık 2026)

- Robot dengede duruyor; uygulamadan ve eldivenle sürüldü.
- Her kalkışta kendini kalibre etme, sürerken denge noktasını bulma ve şarjda motorları durdurma yazıldı, robotta henüz denenmedi.
- İstasyona kendi gitme modelde çalışıyor, gerçek robotta henüz başarılmadı.
- Takılı IR kartları: orta GPIO34, sol GPIO16. Eski şemalarda farklı yazabilir.
- Pil yüzdesi ölçülmüyor, çalışma ve şarj süresinden hesaplanıyor.
