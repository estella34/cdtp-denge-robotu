"""Olculecek yerlerin cizimi (mm, teker mili = 0). -> OLCULER.html, Chrome ile OLCULER.png"""
import cv2, base64, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent/'Uygulama/prototip')); import guzel
K, KOYU, OR, KREM, YAZ, OK = '#7B4E32', '#5E3922', '#8A5A3B', '#F7E8D0', '#1E2326', '#C2410C'
YER = -32.5
R = lambda x, y, w, h, c, r=3, e='': f'<rect x="{x}" y="{-y-h}" width="{w}" height="{h}" rx="{r}" fill="{c}" {e}/>'
T = lambda x, y, s, b=6.5, a='middle', c=YAZ, w=500: f'<text x="{x}" y="{-y}" font-size="{b}" text-anchor="{a}" fill="{c}" font-weight="{w}">{s}</text>'
L = lambda x1, y1, x2, y2, c=OK, w=.9, e='': f'<line x1="{x1}" y1="{-y1}" x2="{x2}" y2="{-y2}" stroke="{c}" stroke-width="{w}" {e}/>'
def no(n, x, y): return f'<circle cx="{x}" cy="{-y}" r="6.4" fill="{OK}"/>'+T(x, y-2.7, n, 7.6, c='#fff', w=800)
def kes(x1, y1, x2, y2): return L(x1, y1, x2, y2, OK, .6, 'stroke-dasharray="2.2 1.8"')
def olc(n, x1, y1, x2, y2, nx=None, ny=None):
    ok = 'marker-start="url(#o)" marker-end="url(#o)"'
    return L(x1, y1, x2, y2, OK, 1.1, ok)+no(n, (x1+x2)/2 if nx is None else nx, (y1+y2)/2 if ny is None else ny)
def kare(i, x, y, k):
    im = base64.b64encode(cv2.imencode('.png', guzel.kart(i, 'yumusak'))[1]).decode(); t = k*8/6
    return f'<image x="{x-t/2}" y="{-y-t/2}" width="{t}" height="{t}" href="data:image/png;base64,{im}"/>'
teker = lambda x: R(x, -32.5, 25, 65, YAZ, 7)
zemin = lambda a, b: L(a, YER, b, YER, '#9b8d7d', 1.2)
nokta = lambda x, y: f'<circle cx="{x}" cy="{-y}" r="1.8" fill="{OK}"/>'
g = lambda x, y, ad, ic: f'<g transform="translate({x},{y})">{T(0, 222, ad, 11, w=800)}{ic}</g>'
yan = (zemin(-112, 118)+f'<circle cx="0" cy="0" r="32.5" fill="{YAZ}"/><circle cx="0" cy="0" r="19" fill="{K}"/>'+R(-50, 38, 88, 103, K)+R(-50, 141, 88, 6, KOYU)
  +R(38, 92, 6, 55, OR)+R(38, 147, 6, 50, OR)+R(38, 58, 60, 7, KOYU)+R(44, 65, 46, 40, '#fff', 2)+kare(1, -6, 94, 55)
  +R(-54, 43, 3, 66, KREM, 1, 'stroke="#b79b75" stroke-width=".5"')+R(44, 142, 3, 60, KREM, 1, 'stroke="#b79b75" stroke-width=".5"')
  +T(-60, 113, 'no 2', 6, 'end')+T(52, 180, 'no 0', 6, 'start')
  +kes(0, -24, 0, 212)+nokta(0, 0)+nokta(-6, 94)+kes(-6, 94, -96, 94)+olc(4, -96, YER, -96, 94)
  +kes(-6, 94, -6, 152)+L(-22, 152, -6, 152, OK, 1.1, 'marker-end="url(#o)"')+L(16, 152, 0, 152, OK, 1.1, 'marker-end="url(#o)"')+no(5, -30, 152)
  +kes(-54, 44, -54, 8)+olc(8, -54, 12, 0, 12, -66, 12)
  +kes(47, 200, 47, 212)+olc(10, 0, 208, 47, 208, 60, 208)+kes(0, -24, 0, -40)+T(0, -48, 'teker ortası = mil', 6, w=700))
arka = (zemin(-108, 108)+teker(-83.8)+teker(58.8)+R(-57, 38, 114, 103, K)+R(-57, 141, 114, 6, KOYU)+R(-57, 147, 114, 46, OR)+R(-30, 116, 60, 20, '#3a3f42')+T(0, 123.500, 'anahtar', 6, c='#fff')
  +kare(2, 0, 76, 50)+nokta(0, 76)+kes(0, 76, 98, 76)+olc(7, 98, YER, 98, 76)
  +kes(-83.8, YER, -83.8, -56)+kes(83.8, YER, 83.8, -56)+olc(2, -83.8, -54, 83.8, -54)
  +kes(-58.8, 33, -58.8, 14)+olc(3, -83.8, 40, -58.8, 40, -94, 48))
on = (zemin(-108, 108)+teker(-83.8)+teker(58.8)+R(-57, 38, 114, 103, K)+R(-54, 82, 108, 64, OR, 14)
  +''.join(f'<circle cx="{x}" cy="-119" r="11" fill="{KOYU}"/><circle cx="{x}" cy="-119" r="9" fill="#fff"/><circle cx="{x-1.5}" cy="-117.5" r="5.5" fill="{YAZ}"/>' for x in (-13, 13))
  +f'<path d="M-14-104A20 20 0 0 0 14-104" fill="none" stroke="{YAZ}" stroke-width="3" stroke-linecap="round"/><path d="M2-98.5L11-100.5Q12.5-92 7-91.6Q2.5-91.500 2-98.500Z" fill="#E8303A"/>'
  +f'<path d="M-53-141H53L60-168Q0-182-60-168Z" fill="{OR}"/>'+R(-45, 51, 90, 12, KOYU)
  +R(-61, 60, 4, 68, KREM, 1, 'stroke="#b79b75" stroke-width=".5"')+R(57, 60, 4, 68, KREM, 1, 'stroke="#b79b75" stroke-width=".5"')+T(-66, 110, 'no 3', 6, 'end')+T(66, 110, 'no 1', 6, 'start')
  +kare(0, 0, 172, 45)+nokta(0, 172)+kes(0, 172, 98, 172)+olc(9, 98, YER, 98, 172)
  +kes(-61, 60, -61, 26)+kes(61, 60, 61, 26)+olc(6, -61, 29, 61, 29, 0, 29))
tur = (T(0, 118, 'Robot KAPALIYKEN elle düz it', 6.6, w=700)+zemin(-150, 150)
  +''.join(f'<circle cx="{x}" cy="0" r="32.5" fill="{YAZ}" opacity="{o}"/><circle cx="{x}" cy="0" r="18" fill="{K}" opacity="{o}"/>'+R(x-4, YER, 8, 11, '#FFD54A', 1, f'opacity="{o}"') for x, o in ((-105, .45), (105, 1)))
  +f'<path d="M-62-52Q0-84 62-52" fill="none" stroke="{YAZ}" stroke-width="1.6" marker-end="url(#s)"/>'+T(0, 82, 'tam 5 tur', 8, w=800)+T(0, 44, 'bant yine altta', 5.8)
  +kes(-105, YER, -105, -52)+kes(105, YER, 105, -52)+olc(1, -105, -49, 105, -49))
kt = (R(-50, 0, 100, 70, '#fff', 2, 'stroke="#c9b79c" stroke-width="1"')+'<path d="M-50-70L-22-98H78L50-70Z" fill="#fbf6ee" stroke="#c9b79c"/><path d="M50 0V-70L78-98V-28Z" fill="#efe6d8" stroke="#c9b79c"/>'
  +kare(12, 0, 35, 30)+olc('12', -50, -13, 50, -13)+olc('13', -62, 0, -62, 70)+olc('14', 57, -5, 84, 22, 82, 4)+T(0, 118, 'İlaç kutusu', 6.6, w=700))
bas = (kare(1, 0, 40, 55)+kes(-27.5, 12, -27.5, -12)+kes(27.5, 12, 27.5, -12)+olc('11', -27.5, -9, 27.5, -9)+T(0, 118, 'Çıktıdaki koyu kare', 6.6, w=700)+T(0, 106, '(cetvelle kontrol)', 5.8))
list_ = [('1','5 turda gittiği yol','~102 cm'),('2','Teker dıştan dışa','~16,8 cm'),('3','Lastik genişliği','~2,5 cm'),('4','no 1 / no 3 ortası, yerden','~12,7 cm'),('5','no 1 / no 3 ortası, milden geriye','~0,6 cm'),
 ('6','no 1 ile no 3 arası (dıştan dışa)','~12 cm'),('7','no 2 ortası, yerden','~10,9 cm'),('8','no 2, milden geriye','~5,3 cm'),('9','no 0 ortası, yerden','~20,5 cm'),('10','no 0, milden öne','~4,6 cm'),
 ('11','Koyu kare kenarı','no 1/3: 5,5 · no 2: 5 · no 0: 4,5 · kutu: 3 cm'),('12','Kutu eni','?'),('13','Kutu yüksekliği','?'),('14','Kutu derinliği','?')]
def tablo(x0, y0):
    o = ''
    for i, (n, a, d) in enumerate(list_):
        x, y = x0+(i//7)*365, y0+(i % 7)*17
        o += no(n, x, -y)+f'<text x="{x+13}" y="{y+2.6}" font-size="7.6" fill="{YAZ}" font-weight="600">{a}</text><text x="{x+350}" y="{y+2.6}" font-size="7.4" fill="#6b5a48" text-anchor="end">{d}</text>'
    return o
W, H = 780, 760
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="1560" font-family="system-ui"><defs>'
  f'<marker id="o" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="5.5" markerHeight="5.5" orient="auto-start-reverse"><path d="M0 0L10 5L0 10Z" fill="{OK}"/></marker>'
  f'<marker id="s" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5" markerHeight="5" orient="auto"><path d="M0 0L10 5L0 10Z" fill="{YAZ}"/></marker></defs>'
  f'<rect width="{W}" height="{H}" fill="#F3EDE5"/>'+g(135, 262, 'YAN (ön taraf sağda)', yan)+g(400, 262, 'ARKA', arka)+g(650, 262, 'ÖN', on)
  +f'<g transform="translate(185,500)">{tur}</g><g transform="translate(445,505)">{kt}</g><g transform="translate(670,505)">{bas}</g>'
  +f'<text x="30" y="594" font-size="9.5" font-weight="800" fill="{YAZ}">Yanındaki sayı çizimdeki değer: seninki farklıysa seninkini yaz. Ölçerken robotu dik tut.</text>'+tablo(36, 616)+'</svg>')
open('OLCULER.html', 'w').write('<meta charset="utf-8"><style>body{margin:0}</style>'+svg)
