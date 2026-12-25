"""A4'e gercek boyda basilacak kareler. 300 dpi, iki sayfa -> isaretler/ARUCO_YAZDIR.pdf. Kullanim: python isaret_yap.py [onizleme.png]"""
import sys, cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
import guzel
from robot_isaret import bulucu
DPI = 300; mm = lambda v: round(v*DPI/25.4)
F = lambda b: ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf', b)
def sayfa(baslik, kartlar, notlar=()):
    s = Image.new('RGB', (mm(210), mm(297)), 'white'); d = ImageDraw.Draw(s)
    d.text((mm(15), mm(8)), 'Yazdırırken: "Gerçek boyut / %100", renkli. Sayfaya sığdır KAPALI olsun.', font=F(38), fill=0)
    d.line([(mm(15), mm(20)), (mm(115), mm(20))], fill=0, width=5)
    for i in range(11): d.line([(mm(15+10*i), mm(18)), (mm(15+10*i), mm(22))], fill=0, width=4)
    d.text((mm(118), mm(17.5)), 'Bu çizgi tam 10 cm olmalı', font=F(36), fill=0)
    d.text((mm(15), mm(27)), baslik, font=F(52), fill=(74, 42, 24))
    for x, y, yazi in notlar: d.text((mm(x), mm(y)), yazi, font=F(32), fill=(60, 60, 60), spacing=8)
    for no, kare, x, y, ad in kartlar:
        k = kare*8/6; im = cv2.resize(guzel.kart(no)[..., ::-1], (mm(k), mm(k)), interpolation=cv2.INTER_AREA)      # kenarda 1 hucre beyaz bosluk
        s.paste(Image.fromarray(im), (mm(x), mm(y))); d.rounded_rectangle([mm(x), mm(y), mm(x+k), mm(y+k)], mm(4), outline=(190, 200, 198), width=2)
        d.text((mm(x+k/2), mm(y+.7)), '↑ ön' if no == 4 else '↑ üst', font=F(24), fill=(150, 160, 158), anchor='ma')
        d.text((mm(x), mm(y+k+1.5)), ad, font=F(34), fill=0); d.text((mm(x), mm(y+k+5.5)), f'no {no} · {kare/10:g} cm'.replace('.', ','), font=F(28), fill=(90, 90, 90))
    return s
a = sayfa('1. YENİ KARELER: bu sayfayı bas', [(20, 55, 15, 40, 'ŞARJ İSTASYONU'), (4, 45, 110, 40, 'PİL ÜSTÜ (düz yatar)'),
    (10, 25, 15, 150, 'KUTU sağ yüz'), (11, 25, 65, 150, 'KUTU sol yüz'), (12, 25, 115, 150, 'KUTU ön yüz'),
    (10, 20, 15, 220, 'KUTU sağ yüz'), (11, 20, 65, 220, 'KUTU sol yüz'), (12, 20, 115, 220, 'KUTU ön yüz')],
    [(110, 112, 'Oku robotun önüne (yüzüne) baksın.\nYapıştırınca yerini ölç, uygulamaya ekleyelim;\no zamana kadar uygulama bunu kullanmaz.'),
     (15, 139, 'İLAÇ KUTUSU, orta boy: kart 3,3 cm. Kutuya sığıyorsa bunu kullan.'), (15, 209, 'İLAÇ KUTUSU, küçük boy: kart 2,7 cm. Telefonu 1,5 metreden uzağa koyma.'),
     (15, 262, 'İki boydan yalnız BİRİNİ yapıştır. Açık renkli kenarı kesme, kamera onsuz okuyamaz.')])
b = sayfa('2. ROBOTTA ZATEN YAPIŞIK: yalnız bozulursa bas', [(1, 55, 15, 40, 'SAĞ yan duvar'), (3, 55, 110, 40, 'SOL yan duvar'), (2, 50, 15, 140, 'ARKA'), (0, 45, 110, 140, 'ÖN (kepin üstü)')],
    [(15, 230, 'Bunların yeri ölçülüp uygulamaya girildi. Sökersen tam aynı yere yapıştır.')])
a.save('../isaretler/ARUCO_YAZDIR.pdf', resolution=DPI, save_all=True, append_images=[b])
if len(sys.argv) > 1:
    o = Image.new('RGB', (2480*2+40, 3508), 'gray'); o.paste(a, (0, 0)); o.paste(b, (2520, 0)); o.resize((1680, 1169)).save(sys.argv[1])
for ad, sy in (('1', a), ('2', b)):                                                              # basilan sayfayi geri oku
    q, i, _ = bulucu().detectMarkers(cv2.cvtColor(np.array(sy), cv2.COLOR_RGB2GRAY)); print('sayfa', ad, sorted((int(n), round(float(np.linalg.norm(k[0, 0]-k[0, 1]))*25.4/DPI, 1)) for n, k in zip(i.ravel(), q)))
