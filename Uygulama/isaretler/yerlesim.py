"""Karelerin robotta yapisacagi yer: yan, arka, on. Olculer mm, robot.py'den. -> YERLESIM.png (Chrome ile)"""
import cv2, base64, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent/'prototip')); import guzel
def kare(no, x, y, k, stil='yumusak'):
    im = base64.b64encode(cv2.imencode('.png', guzel.kart(no, stil))[1]).decode(); t = k*8/6
    return f'<clipPath id="c{no}{stil}{k}"><rect x="{x-t/2}" y="{-y-t/2}" width="{t}" height="{t}" rx="4"/></clipPath><image clip-path="url(#c{no}{stil}{k})" x="{x-t/2}" y="{-y-t/2}" width="{t}" height="{t}" href="data:image/png;base64,{im}"/><rect x="{x-t/2}" y="{-y-t/2}" width="{t}" height="{t}" rx="4" fill="none" stroke="#d8c4a6" stroke-width=".6"/>'
R = lambda x, y, w, h, c, r=3: f'<rect x="{x}" y="{-y-h}" width="{w}" height="{h}" rx="{r}" fill="{c}"/>'
T = lambda x, y, s, b=6.6, a='middle', c='#1E2326', w=500: f'<text x="{x}" y="{-y}" font-size="{b}" text-anchor="{a}" fill="{c}" font-weight="{w}">{s}</text>'
teker = lambda x, w: R(x, -33, w, 66, '#1E2326', 8)
# yan: sagdan bakis, on sagda (y ekseni yatay)
yan = f'<circle cx="0" cy="0" r="33" fill="#1E2326"/><circle cx="0" cy="0" r="19" fill="#7B4E32"/>'+R(-50, 38, 88, 103, '#7B4E32')+R(-50, 141, 88, 6, '#5E3922')+R(38, 92, 14, 55, '#8A5A3B')+R(36, 147, 14, 52, '#8A5A3B')+R(38, 58, 66, 7, '#6B4229')+R(43, 65, 48, 46, '#FFFFFF', 2)
arka = teker(-84, 22)+teker(62, 22)+R(-57, 38, 114, 103, '#7B4E32')+R(-57, 141, 114, 6, '#5E3922')+R(-30, 116, 60, 22, '#3a3f42')+T(0, 124, 'anahtar', 6.5, c='#fff')+R(-57, 147, 114, 48, '#8A5A3B')
on = teker(-84, 22)+teker(62, 22)+R(-57, 38, 114, 103, '#7B4E32')+R(-54, 82, 108, 64, '#8A5A3B', 14)+''.join(f'<circle cx="{x}" cy="-119" r="11" fill="#5E3922"/><circle cx="{x}" cy="-119" r="9" fill="#fff"/><circle cx="{x-1.5}" cy="-117.5" r="5.5" fill="#1E2326"/>' for x in (-13, 13))+'<path d="M-14-104A20 20 0 0 0 14-104" fill="none" stroke="#1E2326" stroke-width="3" stroke-linecap="round"/><path d="M2-98.5L11-100.500Q12.500-92 7-91.600Q2.500-91.500 2-98.500Z" fill="#E8303A"/>'+'<path d="M-53-141H53L60-168Q0-182-60-168Z" fill="#8A5A3B" stroke="#6d442a"/>'+R(-53, 141, 106, 5, '#5E3922', 0)+R(-45, 50, 90, 12, '#6B4229')
def grup(x, y, ad, ic, n): return f'<g transform="translate({x},{y})">{ic}{T(0, 218, ad, 11, w=800)}'+''.join(T(0, -47-10*i, s, 7.2) for i, s in enumerate(n))+'</g>'
def satir(y, st, b, n): return grup(150, y, 'Yan', yan+kare(1, -6, 94, b[1], st)+kare(10, 67, 88, b[4], st), n[0])+grup(385, y, 'Arka', arka+kare(2, 0, 76, b[2], st), n[1])+grup(610, y, 'Ön', on+kare(0, 0, 174, b[0], st), n[2])
bos = [[], [], []]; yeni = [45, 55, 50, 55, 30]
yaz = [['Yan duvarın ortası, 5,5 cm: sağa no 1, sola no 3', 'Kutununki kutu ölçülünce kesinleşecek (3 cm)'], ['İki arka direk, anahtarın altı', 'no 2, 5 cm'], ['Kepin üstü, no 0, 4,5 cm', 'Yüz ve öndeki sensörler açık kalsın']]
def sayfa(ad, h, ic): open(ad, 'w').write('<meta charset="utf-8"><style>body{margin:0}</style>'+f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 740 {h}" width="1480" font-family="system-ui"><rect width="740" height="{h}" fill="#EFE9E1"/>{ic}</svg>')
sayfa('YERLESIM.html', 300, satir(232, 'yumusak', yeni, yaz))
