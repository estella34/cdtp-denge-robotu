"""Sanal robotla karar denemesi. Her senaryonun izini ../uygulama/test/veri/ altina yazar; Dart testi ayni izleri kullanir."""
import json, sys, pathlib, numpy as np
from cekirdek import *
rng = np.random.default_rng(5); U = np.array([0., -1, 0])
def yuru(ad, gorev, yon, plan, bek, kare_hz=12, dus=None, kutu=True, kutuDus=None, sarjT=None, kes=None, ayirt=1.):
    """plan: [(sure, ileri mm/s, donus derece/s)]"""
    k = Karar(gorev, yon); iz = []; x = np.array([0., 600, 2000.]); a = 0.; t = 0.; dt = 1/kare_hz; T = sum(p[0] for p in plan); sonraki = 0
    while t < T:
        q = t
        for s, v, w in plan:
            if q < s: break
            q -= s
        a += w*dt; f = np.array([np.cos(np.radians(a)), 0, np.sin(np.radians(a))]); x = x+f*v*dt
        sal = 18*np.sin(2*np.pi*.6*t)                                                             # denge sallantisi, ±18 mm
        e = 2*np.sin(2*np.pi*.6*t)+rng.normal(0, .3); e = round(e if dus is None or t < dus else 60., 2)
        if t >= sonraki and not (kes and kes[0] < t < kes[1]):
            sj = None if sarjT is None else bool(t >= sarjT); k.telemetri(t, e, sj); iz.append(dict(t=t, egim=e, sarj=sj)); sonraki = t+.5
        poz = None
        if rng.random() > .08:
            n = a+rng.normal(0, 4); poz = (x+f*sal+rng.normal(0, [4, 4, 14]), np.array([np.cos(np.radians(n)), 0, np.sin(np.radians(n))]), U)
        if poz is not None: poz = tuple(np.round(v, 5) for v in poz)
        yz = [n for n, g in ((10, np.sin(np.radians(a))), (11, -np.sin(np.radians(a))), (12, -np.cos(np.radians(a)))) if -.2 < g] or [10]
        kt = None if not kutu or rng.random() < .3 else {n: {10: np.array([24, 66, 90.]), 11: np.array([-24, 66, 90.]), 12: np.array([0, 90, 90.])}[n]+rng.normal(0, 8, 3)+(0 if kutuDus is None or t < kutuDus else np.array([0, 150, -100])) for n in yz}
        if kt is not None: kt = {n: np.round(v, 3) for n, v in kt.items()}
        h = k.kareEkle(t, poz, kt)
        iz.append(dict(t=t, poz=None if poz is None else [[float(c) for c in v] for v in poz], kutu=None if kt is None else {str(n): [float(c) for c in v] for n, v in kt.items()}, h=h))
        if k.bitti(): break
        t += dt
    s = k.sonuc(); ok = s['gecti'] == bek; print('OK  ' if ok else 'HATA', f'{ad:28s}', 'GEÇTİ' if s['gecti'] else 'KALDI', '|', s['neden'], '|', [h for _, h in k.h])
    p = pathlib.Path(__file__).resolve().parent.parent/'uygulama/test/veri'; p.mkdir(parents=True, exist_ok=True)
    (p/f'{ad}.json').write_text(json.dumps(dict(gorev=gorev, yon=yon, gecti=bek, sonuc=s, iz=iz), ensure_ascii=False)); return ok
tam = [(6, 0, 0), (4, 250, 0), (2, 0, 45), (6, 0, 0), (2, 250, 0), (5, 0, 0)]
ok = [yuru('denge_gecti', 'denge', '', [(35, 0, 0)], True), yuru('denge_devrildi', 'denge', '', [(35, 0, 0)], False, dus=12),
 yuru('denge_veri_koptu', 'denge', '', [(35, 0, 0)], False, kes=(10, 13)),
 yuru('ileri_1m', 'yon', 'ileri', [(2, 0, 0), (4, 250, 0), (6, 0, 0)], True), yuru('ileri_yavas_1m', 'yon', 'ileri', [(2, 0, 0), (8, 125, 0), (6, 0, 0)], True),
 yuru('ileri_kisa', 'yon', 'ileri', [(2, 0, 0), (2, 250, 0), (6, 0, 0)], False), yuru('ileri_uzun', 'yon', 'ileri', [(2, 0, 0), (6, 250, 0), (6, 0, 0)], False),
 yuru('ters_yon', 'yon', 'ileri', [(2, 0, 0), (4, -250, 0), (6, 0, 0)], False), yuru('geri_1m', 'yon', 'geri', [(2, 0, 0), (4, -250, 0), (6, 0, 0)], True),
 yuru('sola_90', 'yon', 'sol', [(2, 0, 0), (2, 0, 45), (6, 0, 0)], True), yuru('saga_90', 'yon', 'sag', [(2, 0, 0), (2, 0, -45), (6, 0, 0)], True), yuru('sola_istendi_saga', 'yon', 'sol', [(2, 0, 0), (2, 0, -45), (6, 0, 0)], False),
 yuru('hic_kipirdamadi', 'yon', 'ileri', [(31, 0, 0)], False),
 yuru('sarj_zamaninda', 'sarj', '', [(2, 0, 0), (2, 150, 0), (12, 0, 0)], True, sarjT=7), yuru('sarj_gec', 'sarj', '', [(2, 0, 0), (2, 150, 0), (14, 0, 0)], False, sarjT=13), yuru('sarj_yok', 'sarj', '', [(2, 0, 0), (2, 150, 0), (58, 0, 0)], False, sarjT=999),
 yuru('tam_gecti', 'tam', '', tam, True, sarjT=23), yuru('tam_kutu_dustu', 'tam', '', tam, False, sarjT=23, kutuDus=9), yuru('denge_kutu_dustu', 'denge', '', [(35, 0, 0)], False, kutuDus=11), yuru('ileri_kutusuz', 'yon', 'ileri', [(2, 0, 0), (4, 250, 0), (6, 0, 0)], True, kutu=False), yuru('tam_beklemedi', 'tam', '', [(1, 0, 0), (4, 250, 0), (2, 0, 45), (2, 250, 0), (5, 0, 0)], False, sarjT=11)]
print(f'{sum(ok)}/{len(ok)}'); sys.exit(not all(ok))
