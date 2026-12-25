# Robot + eldiven + telefon: birleştirme

- `DengeKontrol_CDTP/`: robotun ESP32 kodu (ekibin kodu + eldiven + uygulama bağlantısı)
- `Eldiven/`: eldivenin ESP32-C3 kodu. Ekibin yeni kodu (`glove-2-support` dalı, 20.12); robotun adresi yazıldı, eldiven no 2 seçildi, USB'den izlemek için `KOMUT` satırı eklendi
- `OLCULER.png`: ölçülecek yerler

Eldiven → robot: ESP-NOW, kanal 6. Telefon → robot: `DengeRobotu` Wi-Fi'ı, `http://192.168.4.1/durum`.

## 1. Yedek (yüklemeden ÖNCE, eski kod çalışırken)
1. Telefonu `DengeRobotu` ağına bağla (şifre `SIFREN_BURAYA`).
2. `http://192.168.4.1/api/params` sayfasının ekran görüntüsünü al. Ekibin bulduğu kp, kd, offset gibi ayarlar burada.

## 2. Robota yükle
1. **Pili çıkar**, sonra USB'yi bağla (iki besleme çakışmasın).
2. Arduino IDE ile `DengeKontrol_CDTP.ino` aç, kart **ESP32 Dev Module**, yükle. "Erase all flash" **kapalı** olsun, yoksa kayıtlı ayarlar silinir.
3. Seri monitörde (115200) `Eldiven alicisi: hazir | robot adresi 02:CD:79:00:00:01` yazmalı.

## 3. Eldivene yükle
1. `Eldiven.ino` aç, kart **ESP32C3 Dev Module**, **USB CDC On Boot: Enabled**, yükle.
2. Eldiveni tak, elini düz tut, düğmeye kısa bas, 1 saniye kıpırdatma. Işık yeşil olunca hazır.

2026-12-22'de 2. eldivene yüklendi (yedek: `Yedek/eldiven_2026-12-22/`). Robotun kodu da yeni pakete uyduruldu ve **yüklendi**. İkisi açılınca kendiliğinden bağlanıyor (USB'de denendi, bağlıyken kayıp paket yok). Robot yalnız bu eldiveni dinler (`ELDIVEN_MAC`); başka eldivene geçmek için panelden "eldiveni unut". Eldivenle sürüş pille denenmedi.

**Sürüm 3 (22.12, robota, eldivene ve bir telefona yüklendi):** eldiven ne beklediğini de yolluyor ("elini tanıt", "ölçüyor"...), uygulamada "Kim sürsün?" seçimi ve eldiven testi var. Robot, eldiven ve uygulama birlikte yüklenmeli; yalnız biri yüklenirse eldiven bağlanmaz.

| Işık (2. eldiven: kırmızı yerine mavi) | Anlamı |
|---|---|
| Mavi, saniyede 1 | Elini düz tut, düğmeye kısa bas |
| Mavi sabit | Ölçüyor, kıpırdatma |
| Yeşil | Hazır, DUR |
| Mavi + yeşil birlikte | Hareket komutu gidiyor |
| Mavi, saniyede 4 | Sensör hatası |

Eldiveni takan değişince yönleri yeniden öğret: kayıtlı yönler ele göredir. Küçük yana kaçmalar `Eldiven/suz.h` ile süzülür.

Eğim: 10°'ye kadar DUR; tam hız ileri 38°, geri 32°, tam dönüş 38°; az eğimde yavaş, çok eğimde hızlı (`suz.h`). Eldivenle dönüş, dönüş hızının yarısı (`ELDIVEN_DONUS`). Yön öğretme: düğmeyi 2 sn basılı tut; sırayla DUR (mavi), İLERİ (yeşil), SAĞ (ikisi) duruşunda düğmeye bas.

## 4. İlk deneme (robotu elinle koru)
**Dikkat:** robot artık açılınca BAŞLA'ya basmadan çalışır. **Yerde yatarken** aç ve 5 saniye elleme (elde tutulursa sensör sıfırlanamaz, motorlar başlamaz). Sonra tekerler yerdeyken dik tut, yarım saniye sonra motorlar döner. Kendini kapatırsa yere yatırıp yeniden dik tut.
1. Yalnız denge, 30 saniye. Eldiven kapalı.
2. Tekerler havadayken eldivenle ileri, geri, sol, sağ. Panelin "Kontrol ve testler" bölümünde "Eldiven" satırı komutu gösterir. Yön tersse panelden "İleri / geri" ya da "Sağa / sola" ayarını çevir (önce DUR).
3. Yerde ileri, sonra DUR. Hız 600 ile başlar (yaklaşık 0,6 m/sn). Önce kolu yarım it. Artırmak için önce "Azami hız"ı yükselt: sürüş hızı ondan en az 200 düşük kalmalı.
4. İyiyse DUR, sonra **Kaydet**.

Tıkırtı (adım kaçırma) olursa "Azami ivme"yi 2500'den 1800'e indirip dene.

## Değişen ayarlar
| Ayar | Eski | Yeni | Neden |
|---|---|---|---|
| Sürüş hızı | 1090 (robotta kayıtlı) | 600 | 1090 azami hızı aşıyor, robot düşebilir |
| Sürüş ivmesi | 300 (robotta kayıtlı) | 800 | ileri/geri geç hızlanıyordu |
| Dönüş hızı | 510 (robotta kayıtlı) | aynı | sağ/sol iyi çalışıyor |
| Azami hız | 600 | 1000 | sürerken dengeye pay kalsın |
| kp, kd, kv, kx | 500, 80, 6, 4 | 380, 40, 7, 2 | eskisi hızlı ileriden geriye geçince düşüyordu |
| alpha, accComp | 0,996 / 0 | 0,998 / 0,8 | hızlanırken eğimi yanlış ölçmesin |
| maxAccel, maxLean | 2500, 6 | 3500, 8 | toparlanma payı |
| microStep | - | 1 | 1/8 kablosu (iki sürücüde MS1+MS2 → 3V3) takılınca 8 yapılır; kablosuz 8 YAPMA |

**KALDIĞIMIZ YER (22.12, pille denendi):** ileri yavaş, hareket stabil ve pürüzsüz değil, boşta dururken motor aşırı titriyor. Eldiven eskisinden iyi ama eli takip ediyormuş gibi hissettirmiyor.
Sıradaki, bu sırayla:
1. Titreme: 1/8 adım. İki sürücüde de MS1 + MS2 → 3V3 (pil çıkıkken), aynı anda `microStep` = 8.
2. Ölçüm: sürerken robotun eğimini, istenen ve gerçek hızını kaydet; yavaşlığın ve dengesizliğin nedenini tahminle değil bununla bul. (Bakılacak: düşme var mıydı, telefonla da aynı mı?)
3. İleri hız: sürüş hızı 600; eldivende az eğim bilerek yavaşlatıldı, bu da yavaş hissettiriyor olabilir. Titreme çözülünce ikisini yükselt.
4. Eldiven hissi: 10° ölü bölge ve yavaşlatma eğrisini azalt, ivme sensörünün ince ayarını yap (dururken 1 yerine 1,13 g okuyor).

**Yeni sürüş (22.12, robota yüklendi):** hız artık yumuşak artıyor, gereken eğim baştan veriliyor. Bilgisayar modelinde (40 farklı olası robot) ileriden geriye geçişte eski kod 38, yeni kod 0 kez düştü. Model: `benzetim/`. Çalıştırma: orada `python3 gercek.py <yeni .ino> <eski .ino>`, sonra `clang++ -O2 -std=c++20 gercek.cpp -o gercek && ./gercek`. Eski kod: `Yedek/kod_surusten_once_2026-12-22/`.
| Azami ivme, başlama açısı | 2500 / 5 | aynı | ekibin çalışan değerleri |
| İleri yönü | yüzün tersi | yüzün tarafı | ileri/geri ters çalışıyordu |
| Dönüş yönü | sağa deyince sola | sağa deyince sağa | sağ/sol ters çalışıyordu |
| Teker çapı / arası | 80 / 180 | 65 / 165 | robotta ölçüldü (22.12): 1 turda 20,5 cm; dıştan dışa 19,5 − lastik 3 |

Ekip bir ayarı elle değiştirip kaydettiyse o değer korunur, yenisi uygulanmaz. O yüzden yükledikten sonra panelden bu tabloyu kontrol et. kp, kd, kv, kx ve offset'e dokunulmadı.

## Robotta ölçülenler (22.12, cm)
Tekerler arası 165 robota yüklendi (22.12). Dönüş açısı gerçek robotta denenmedi.

| No | Ölçü | Durum |
|---|---|---|
| 1 | 20,5 (1 turda) | girildi (çap 65) |
| 2 / 3 | 19,5 / 3 | girildi (165) |
| 6 | 14 | uygulama koduna girildi |
| 8 / 10 | 5,5 / 4 | uygulama koduna girildi |
| 4 / 7 / 9 | 9,5 / 8,5 / 24 | yerden karenin ortasına; uygulama koduna girildi |
| 5 | 1 geride | uygulama koduna girildi |
| 11 | 10 cm'lik çizgi tam 10 cm | baskı gerçek boyda, kareler doğru |

Ölçüler tamam. Uygulama bu ölçülerle iki iPhone'a da kuruldu (22.12).

## Hâlâ eksik
- Otomatik şarj: istasyon, temas uçları ve yanaşma kodu yok.
- Pil ve şarj bilgisi ESP32'ye bağlı değil (`BAT_ADC_PIN`, `SARJ_PIN` = -1). Bağlanana kadar uygulamada Şarj ve Bütünleşik testleri başlamaz.
