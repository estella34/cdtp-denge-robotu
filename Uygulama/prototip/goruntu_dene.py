"""Uctan uca: goruntu ciz -> kareleri bul -> konum -> karar. (cizimdeki donus: + = yukaridan saat yonunun tersi = SOL)"""
import sys, numpy as np
from robot_isaret import *; from cekirdek import *
import guzel, functools, os
UZAK = float(os.environ.get('UZAK', 2000)); BOY = [float(x) for x in os.environ.get('BOY', '45,55,50,55,30').split(',')]   # on, sag, arka, sol, kutu
for _n, _b in enumerate(BOY[:4]): KARE[_n] = (*KARE[_n][:2], _b)
for _n in KUTU: KUTU[_n] = (*KUTU[_n][:2], BOY[4])
desen = functools.cache(lambda n: guzel.gri(n))
D = bulucu(); K = kamera(); HEP = KARE | KUTU; HZ = 6
def oyna(ad, gorev, yon, plan, a0, bek, kutuDus=None, sarjT=None, x0=0.):
    rng = np.random.default_rng(int(os.environ.get('TOHUM', 2))); C = Cozucu(); k = Karar(gorev, yon); x = np.array([x0, 0.]); a = a0; t = 0.; T = sum(p[0] for p in plan); yok = 0
    while t < T and not k.bitti():
        q = t
        for s, v, w in plan:
            if q < s: break
            q -= s
        a += w/HZ; f = np.array([-np.sin(np.radians(a)), np.cos(np.radians(a))]); x = x+f*v/HZ; e = 2*np.sin(3.8*t)
        R, tt = konum(900, UZAK, 0, a, e); R0, t0 = konum(900, UZAK, 0, 0); ex = R0@np.array([1., 0, 0]); ey = R0@np.array([0, 1., 0]); tt = tt+ex*x[0]+ey*(x[1]+0)
        kare = KARE | ({} if kutuDus and t > kutuDus else KUTU) if gorev == 'tam' else KARE
        im = ciz(R, tt, K, rng=rng, kare=kare, desen=desen, kay=round(10000/UZAK) if v or w else 0); c, i, _ = D.detectMarkers(im); poz = C.coz(c, i, K); kt = None
        if poz is not None: kt = kutuYerleri(c, i, K, *poz)
        yok += poz is None; k.telemetri(t, e, None if sarjT is None else t >= sarjT); k.kareEkle(t, (poz[1], poz[0][:, 1], poz[0][:, 2]) if poz else None, kt); t += 1/HZ
    s = k.sonuc(); ok = s['gecti'] == bek; print('OK  ' if ok else 'HATA', f'{ad:22s}', s['neden'], '| görünmeyen kare', yok, '|', [h for _, h in k.h], flush=True); return ok
tam = [(6, 0, 0), (4, 250, 0), (2, 0, 45), (6, 0, 0), (2, 150, 0), (5, 0, 0)]
tam2 = [(s, v, -w) for s, v, w in tam]
L = [('yandan ileri', 'yon', 'ileri', [(2, 0, 0), (4, 250, 0), (5, 0, 0)], -90, True, None, None, -500), ('yandan geri', 'yon', 'geri', [(2, 0, 0), (4, -250, 0), (5, 0, 0)], -90, True, None, None, 500),
     ('kameraya doğru ileri', 'yon', 'ileri', [(2, 0, 0), (4, 250, 0), (5, 0, 0)], 180, True), ('sola 90', 'yon', 'sol', [(2, 0, 0), (2, 0, 45), (5, 0, 0)], -90, True), ('sağa 90', 'yon', 'sag', [(2, 0, 0), (2, 0, -45), (5, 0, 0)], -90, True),
     ('bütünleşik', 'tam', '', tam2, -90, True, None, 23, -500), ('bütünleşik kutu düştü', 'tam', '', tam2, -90, False, 8, 23, -500), ('bütünleşik sırtı dönük', 'tam', '', tam, -90, False, None, 23, -500)]
sys.exit(not all([oyna(*L[int(i)]) for i in sys.argv[1:]]))
