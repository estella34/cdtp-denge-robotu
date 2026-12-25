# ÇDTP Denge Robotu – Şasi v2

![Genel görünüm](GORSEL/robot_genel.png)

## 1. Önce bunları bas ve dene (~1 saat, 14 g)
1. `STL/11a_teker_gobegi_SARI_TEKER_2adet.stl` – **bir tane** bas. Yassı uç tekerin deliğine, bilezik tekerin ortasındaki silindirin dışına geçmeli; öbür ucuna motor mili girmeli.
2. `STL/00_motor_prova.stl` – motorun 4 vida deliği ve ortadaki çıkıntısı oturmalı.

(Prova parçası, yuvarlak anahtar tutucu `10b` ve altıgen göbek `11b` tablalarda yok, sadece `STL/` klasöründe duruyor. Yedek parça da yok.)

| Ölç | Tasarımdaki değer | Farklıysa `robot.py` içinde |
|---|---|---|
| Tekerin ortasındaki silindirin çapı | ~14 mm (fotoğraftan), 13,5–15 arası uyar | `HUB_D` = ölçün + 1,2 |
| Tekerin yassı deliği | 5,3 × 3,7 mm | `TT_W`, `TT_T` |
| Motor mili | Ø5, bir yüzü düz (4,5 mm) | tam yuvarlaksa `SHAFT_FLAT = 5.0` |
| Pil paketi + BMS | en çok 100 × 58 × 30 mm | `Z2`, `Z3` |
| Anahtar | KCD4, 28,6 × 22,2 mm (10a) ya da Ø12 (10b) | `SWITCH` |
| İlaç kutusu tabanı | en çok 83 × 61 mm | `TX`, `TYB`, `TYF` |

## 2. Baskı – 2 tabla, yedeksiz (Bambu Lab A1, 256 × 256)
Parçaların toplam alanı 712 cm², tabla 655 cm²; bu yüzden tek tabla olmuyor. 1. tabla doldurulabildiği kadar dolduruldu.

![Tablalar](GORSEL/tabla_yerlesimi.png)

Her parçanın ölçüsü üzerinde yazılı: [Tabla 1 ölçülü](GORSEL/olculu_tabla1.png) · [Tabla 2 ölçülü](GORSEL/olculu_tabla2.png)

| Dosya | Ayar (ikisi de **PLA**, 0,2 mm, desteksiz) | Gramaj / süre* |
|---|---|---|
| `TABLA_256x256/Tabla1_saglam.3mf` | **4 duvar, %30 dolgu** | ~165 g / ~5 sa 50 dk |
| `TABLA_256x256/Tabla2_hafif.3mf` | **2 duvar, %12 dolgu** | ~52 g / ~2 sa 20 dk |

\* BambuStudio'da A1 + PLA Basic profiliyle dilimlendi. Robotun tamamı ~217 g.

- **PLA ve motor ısısı:** PLA 55–60 °C'de yumuşar, step motor da dururken bile ısınır. Sürücü akımını **0,8–1,0 A** ile başlat, ilk denemelerde 10 dakikada bir motora dokun. Elini tutamayacak kadar sıcaksa akımı düşür. Robotu güneşte ya da arabada bırakma.
- 3MF'lerde ayar yok, sadece yerleşim var. Duvar ve dolguyu elle gir, parçaların yerini değiştirme.
- **Renk:** Dil, yanaklar, kaşlar ve kepteki kalp kabartma; kırmızı ojeyle ya da akrilik kalemle boya. Göz bebeklerini siyah kalemle boya. (Yüz artık yüksek parçalarla aynı tablada, katta filament değiştirme numarası bu tablada kullanılmaz.)

## 3. Vidalar
![Vida haritası](GORSEL/vida_haritasi.png)

Robot **M3 vida ve somunla** birleşir, yapıştırma yok. Somunlar plastikteki yuvalara girer. Motorları ayrıca plastik kelepçe, tekerleri hem vida hem kelepçe tutar.

| Nerede | Vida | Adet |
|---|---|---|
| Motor → yanak | **M3×6** (en çok M3×8 + pul; uzunu motorun dibine dayanır) | 8 |
| Katlar → yanak | M3×12 veya M3×15 + normal M3 somun | 16 |
| Yüz alt, yüz üst + kep, anahtar tutucu | M3×12 + normal M3 somun | 6 |
| Teker göbeği | M3×8 + M3 somun | 2 |
| IR tutucu → kat 0 | M3×12 + normal M3 somun | 2 |
| MPU6050 | M3×6 (plastiğe kendisi diş açar) | 2 |

Listedeki **fiberli somunlar yuvaya sığmaz** (4 mm kalın). 26 normal M3 somun (2,4 mm) al. Somunu yuvaya bir damla yapıştırıcıyla sabitlersen düşmez.

## 4. Montaj sırası
![Montaj adımları](GORSEL/montaj_adimlari.png)

Her adımın büyük hali: `GORSEL/montaj/adim_1.png` … `adim_8.png`

![Patlatılmış görünüm](GORSEL/patlatilmis_montaj.png)

1. Motorları yanakların iç yüzündeki yuvaya oturt, konnektör **arkaya** baksın, 4'er M3×6 ile sık.
2. **Kat 0**'ı motorların üstüne koy, iki yanağa vidala. Her motoru kat 0'daki yarıklardan geçen **2 plastik kelepçeyle** kata bağla. Bir turun çevresi ~190 mm, yani **250 mm'lik kelepçe** al (listedeki 150 mm yetişmez; ya da ikisini uç uca tak).
3. MPU6050'yi ortadaki ayaklara (pinleri **yukarı** baksın), LM2596'yı yanına bağla. IR tutucuyu kat 0'ın ön kenarına vidala (bölüm 6).
4. **Kat 1 (pil):** pil paketi ve BMS, yarıklardan geçen cırt bant ya da geniş kelepçeyle. Hücreleri ezecek kadar sıkma. Pili 5 mm kadar öne kaydırmak ağırlığı ortalar.
5. **Kat 2 (kartlar):** iki 5×7 pertinaks (ESP32 + sürücüler) yan yana, altında 5 mm yükseltici. A4988 ve DRV8825 aynı boyda, ikisi de sığar.
6. Sepeti, yüzü, kepi ve anahtar tutucuyu tak. HC-SR04 takacaksan pinlerini söküp kabloyu lehimle, yoksa kartlara değer.
7. **Tekerleri en son tak** (aşağıda), çünkü motor vidalarının önünü kapatırlar.

**Kat çıkarma:** Kat 1 (pil) için 4 yan vidayı sök, kat çekmece gibi öne gelir. Kat 2 (kartlar) için önce yüzü çıkar (4 vida). İki katın delik düzeni aynı, pil ile kartların yerini değiştirebilirsiniz.

**Kablo:** Arka direklerin içi kanal, kablo tırnakların arasından bastırılarak girer, her katta çıkış penceresi var. Güç kablolarını bir direkten, sinyal kablolarını diğerinden geçir; parazit azalır.

## 5. Tekeri takma
![Teker göbeği](GORSEL/teker_gobegi.png)

Sarı tekerde vida girişi yok; tekeri motora bu basılan göbek bağlar.
1. M3 somunu göbekteki yuvaya koy, göbeği motor miline geçir. Vida milin **düz yüzüne** gelsin, M3×8 ile sık.
2. Tekerin **silindirli (çukur) yüzü motora** baksın. Yassı ucu yassı deliğe, yarıklı bileziği silindirin dışına geçir.
3. Bileziğin oluğuna 2,5–3 mm'lik plastik kelepçe tak ve penseyle iyice sık. Boşluk kalırsa silindire önce 1–2 tur elektrik bandı sar.
4. Flanştaki yarıklardan ve tekerin kollarından 2–3 ince kelepçe daha geçir; teker dışarı çıkamaz.
5. Kelepçe uçlarını kes, tekeri elle çevirip yalpa yapmadığına bak.

## 6. IR sensörleri
![IR sensör yeri](GORSEL/IR_sensor_yeri.png)

- **Doğru parça:** Çıplak, 3 bacaklı **VS1838B ya da TSOP38238**, 3 adet. Bunlar istasyondaki 38 kHz'lik IR sinyalini tanır.
- **Olmaz:** Mavi **FC-51** modülü. O bir engel sensörüdür, kendi ışığının yansımasına bakar; tutucuya da sığmaz. KY-022 modülünün üstündeki alıcı doğru tiptir ama kartıyla birlikte sığmaz.
- **Yer:** Kat 0'ın ön kenarı, yerden ~65 mm. Sol ve sağ alıcı 40° dışa bakar. Hesapta 30° ve 40°'de kör nokta yok; 50°'den sonra ortadaki ile yanlar arasında boşluk açılıyor, 90°'de robot 18°–45° arası sapmayı hiç görmüyor.
- **Takma:** Alıcıyı arkadan yuvaya it, merceği tünele baksın, arkasına sıcak silikon sık. Bacakları geriye kıvır.
- **Mantık** (30 cm'den, bilgisayarda ışın izleyerek hesaplandı):

| İstasyon nerede | Gören alıcı | Robot |
|---|---|---|
| 20°–70° solda | sadece sol | sola dön |
| ±10° içinde | orta | düz git |
| 20°–70° sağda | sadece sağ | sağa dön |
| hiçbiri görmüyor | – | yavaşça dönüp ara |

- **Işık sızması:** Beyaz PLA kızılötesini biraz geçirir. Parçayı siyah bas ya da dışını siyah elektrik bandıyla kapla.
- **İstasyon:** 38 kHz'de yanıp sönen IR LED, yerden ~65 mm yüksekte. Sürekli yanan LED'i alıcılar görmez.

## 7. Bilgisayarda kontrol edilenler (`kontrol.py`)
- Basılan parçalar ile motor, teker, pil ve kartların temsili modelleri arasında çakışma yok.
- 45° yatmaya kadar gövde yere değmiyor (en az 2,6 mm); düz dururken boşluk 10,5 mm.
- Ağırlık merkezi pil alttayken milin 40 mm, üstteyken 44 mm üstünde. Devrilme hızı neredeyse aynı (102 ve 105 ms), yani denge açısından fark küçük. Robot kapalıyken devrilmeli; şartnamenin ±10° pasif kararlılık testini gerçek robotta ayrıca dene.
- Robotun toplam ağırlığı tahmini ~1,2 kg.

Kart, pil, anahtar ve teker ölçüleri **tipik değer ya da fotoğraf tahminidir**, gerçek parçalardan ölçülmedi. Baskı ve yük testi yapılmadı. En çok zorlanan parça teker göbeğidir; kırılırsa `STL/` klasöründen tekrar basın (~40 dk, 9 g).

## 8. Eksikler
- **Şarj istasyonu gövdesi ve robottaki şarj temasları** tasarlanmadı (şartnamede zorunlu).
- **İlaç kutusu** sepette kayarsa denge bozulur. Boşluğu süngerle doldurun ya da kutunun ölçüsüne göre sepeti daraltın.
- Listede görünmeyen küçük parçalar: 24 adet M3×12, 26 normal M3 somun, 2 adet M3×8, kartlar için 5 mm yükseltici, 250 mm kelepçe, pil için cırt bant.
- IR alıcılar, IR LED ve 38 kHz sürücü listenin ikinci sayfasında; "Denge Prototipi" sayfasında yok, alındı mı bakın.

## 9. Ölçü değiştirme
`robot.py` başındaki değerleri düzelt, sonra:

    pip install numpy scipy shapely trimesh manifold3d matplotlib networkx lxml
    python robot.py && python kontrol.py && python tabla.py 256 256

## 10. v3 ekleri (Tabla 3)
![v3 robot](GORSEL/v3_robot_on.png)

Dosya: `TABLA_256x256/Tabla3_v3_jant_besik_sepet_kapak.3mf` (tek tabla). Parçalar tek tek: `STL_v3/`. Kod: `v3.py`.

| Parça | Ne işe yarar |
|---|---|
| 13 jant ×2 | Sarı jantın yerine geçer, **eski tekerin lastiği** takılır. Mil janta doğrudan 14 mm girer ve dibe dayanır (silikonla sabitlenir, vida yok); eski göbek (11a) artık gerekmez. Teker ile yanak arası 2 mm. |
| 14 motor beşiği | İki motoru alttan ve önden-arkadan sarar. Kulakları motor ile yanak arasına girer, motor vidaları içinden geçer; alttaki açılma biter. Kulakların üstü U şeklinde açık: alttan itilirken mile takılmaz. |
| 15 elli ilaç sepeti | Robotun **önünde** tepsi. Kutu konunca ağırlık öne kayar, robot dengesini kendi düzeltir. Yalnız yüzün alt iki vidasına asılır, robotun içine ve yan duvarlara hiç değmez: kollar yüzün alt iki vidasına bağlanır, eller tepsiyi tutar. IR'ların 2 cm üstünde; görüşü yalnız 20°'nin üstünde keser, istasyona bakışı açık. |
| 18 IR kılavuzu | 3 IR kartını (32×14, FC-51 tipi) yerine oturtur: yalnız sağdan-soldan raylar + arkada alçak dayanak, geçme yok. Kat 0'ın ön kenarına bantlanır; orta kart düz, yanlar 40° dışa bakar, LED'ler kenardan taşar. ![IR yeri](GORSEL/v3_ir_kilavuzu.png) |

**Jant ölçüsü:** Sarı jant ölçüldü: lastik oturan yer Ø50, lastik 25 mm genişlik. Jantın yüzeyinde 30 boyuna kaburga var, lastiğin girintili iç yüzü bunlara gömülür ve kaymaz. Değişirse `v3.py` başındaki `RIM_D, SEAT_W` değerlerini düzelt, `python v3.py` çalıştır.

![Teker kesiti](GORSEL/v3_jant_kesit.png)

**Bambu ayarı:** PLA, destek yok. Jantlar için nesneye özel ayar: **5 duvar, %40 dolgu**. Diğerleri: 3 duvar, %15 dolgu. Tabla 3 dilimlendi: yaklaşık 3 sa, 75 g PLA.

**Vidalar (v3):**
| Nerede | Vida | Adet |
|---|---|---|
| Yanak → beşik kulağı → motor (M3×6'ların yerine) | **M3×10** | 8 |
| Yüzün alt iki vidası (kol omuzları da araya girer; tepsiyi tek başına bunlar taşır, sıkıca sık) | M3×14 (yoksa M3×12) | 2 |

**Montaj:**
1. Tekerleri ve eski göbekleri çıkar, motorların 4'er vidasını sök.
2. Motorları beşiğe oturt; konnektörler alt ya da yan pencerelere gelsin. Beşiği motorlarla birlikte alttan yanakların arasına it.
3. Her motoru **M3×10** ile yanaktan, beşik kulağından geçirerek sık.
4. Jant: mili ve jantın deliğini temizle, deliğe ve mile ince silikon (daha sağlamı: iki bileşenli epoksi) sür. Jantı **disk yanağa bakacak şekilde** mile, mil ucu deliğin dibine dayanana kadar it; fazlası dış taraftaki küçük delikten çıkar, sil. Delik dipli olduğu için iki teker de yan duvardan tam 2 mm uzakta durur. Kuruyunca lastiği jantın üstüne geçir.
5. Sepet: yüzün alt iki vidasını sök. Kol omuzlarını yüzün önüne koy, vidaları omuz → yüz → çene kulağı sırasıyla geri tak ve sıkıca sık.
6. IR kılavuzunu kat 0'ın ön kenarına çift taraflı bantla yapıştır, kartları raylarının arasına koy.
