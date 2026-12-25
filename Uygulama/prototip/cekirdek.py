"""Hareket tespiti ve gecti/kaldi karari. Uygulamadaki lib/cekirdek/{takip,karar}.dart ile AYNI mantik; once burada denenir.
Konum mm, kamera ekseninde. on/yukari = robotun one ve yukari bakan birim yonleri (kamera ekseninde)."""
import numpy as np
PENCERE, UC = 1.0, .25                      # hareket penceresi, uclarda ortalama (s)
GIT_MM, DON_DER = 70., 14.                  # 1 s icinde bu kadar degisirse hareket sayilir (denge sallantisi degil)
EGIK, DUSTU = 7., 30.                       # derece: toparlaniyor / devrildi
KAYIP = .7                                  # s: bu kadar gorunmezse "gorunmuyor"
BIRAK, BEKLE = .5, .3                       # harekette esik yariya iner; yeni durum bu kadar (s) surerse kabul edilir
class Takip:
    def __init__(s): s.o = []; s.son = 'dur'; s.aday = None      # o: (t, konum, on, yukari)
    def ekle(s, t, P, on, yuk): s.o.append((t, np.asarray(P, float), np.asarray(on, float), np.asarray(yuk, float)))
    def ort(s, t0, t1):
        q = [x for x in s.o if t0 <= x[0] <= t1]
        if not q: return None
        b = lambda v: v/max(np.linalg.norm(v), 1e-9)
        return np.median([x[1] for x in q], 0), b(np.sum([x[2] for x in q], 0)), b(np.sum([x[3] for x in q], 0))
    def hareket(s, t, egim=None):
        h = s.ham(t, egim)
        if h == s.son: s.aday = None
        elif s.aday is None or s.aday[1] != h: s.aday = (t, h)
        elif t-s.aday[0] >= BEKLE: s.son, s.aday = h, None
        return s.son
    def yerlesme(s, t):                     # t anindaki yerine ne zaman gelmisti
        b = s.ort(t-1, t+.1)
        if b is None: return t
        q = [x for x in s.o if x[0] <= t]
        for x in reversed(q):
            if np.linalg.norm(x[1]-b[0]) > 50: return x[0]
        return q[0][0]
    def ham(s, t, egim):
        if not s.o or t-s.o[-1][0] > KAYIP: return 'yok'
        a, b = s.ort(t-PENCERE-UC, t-PENCERE+UC), s.ort(t-UC, t)
        if a is None or b is None: return 'dur'
        aci = donus(a, b); d = float((b[0]-a[0])@(a[1]+b[1])/2)
        kg = BIRAK if s.son in ('ileri', 'geri') else 1; kd = BIRAK if s.son in ('sol', 'sag') else 1
        if abs(aci) > DON_DER*kd: return 'sol' if aci > 0 else 'sag'
        if abs(d) > GIT_MM*kg: return 'ileri' if d > 0 else 'geri'
        return 'toparlan' if egim is not None and abs(egim) > EGIK else 'dur'
def donus(a, b):                            # + = sola (yukaridan bakinca saat yonunun tersi)
    y = a[2]+b[2]; y = y/np.linalg.norm(y); u, v = a[1]-(a[1]@y)*y, b[1]-(b[1]@y)*y
    return float(np.degrees(np.arctan2(y@np.cross(u, v), u@v)))
class Kutu:
    """Kutunun boyu bilinmez. Her etiketin ilk goruldugu yer (robota gore) ogrenilir; oradan 6 cm kayip 1 s oyle kalirsa kutu dustu.
    Robot donunce baska yuz gorunur: yeni etiket bilinenlerden 15 cm'den uzaktaysa kutu zaten yerinde degildir."""
    KAYMA, YENI, SURE, ILK = 60., 150., 1., 5
    def __init__(s): s.ilk = {}; s.aday = {}; s.son = []; s.bas = None; s.dustu = False
    def ekle(s, t, gor):                    # gor: {no: robota gore yer}
        kotu = []
        for n, p in gor.items():
            p = np.asarray(p, float)
            if n in s.ilk: kotu.append(np.linalg.norm(p-s.ilk[n]) > s.KAYMA)
            else:
                s.aday.setdefault(n, []).append(p)
                if len(s.aday[n]) >= s.ILK:
                    m = np.median(s.aday[n], 0)
                    if s.ilk and min(np.linalg.norm(m-q) for q in s.ilk.values()) > s.YENI: kotu.append(True); s.aday[n].pop(0)
                    else: s.ilk[n] = m
        if not kotu: return
        s.son = [x for x in s.son if x[0] > t-s.SURE]+[(t, sum(kotu)*2 > len(kotu))]
        k = [x[1] for x in s.son]
        if sum(k)*3 < len(k)*2: s.bas = None
        elif s.bas is None: s.bas = t
        elif t-s.bas >= s.SURE: s.dustu = True
    def durum(s, t):                        # True yerinde, False dustu, None gorunmuyor
        if s.dustu: return False
        return True if s.ilk and s.son and s.son[-1][0] > t-5 else None
class Karar:
    """gorev: denge | yon | sarj | tam.  yon: ileri|geri|sol|sag"""
    def __init__(s, gorev, yon='ileri', sure=None):
        s.g, s.yon, s.tk = gorev, yon, Takip(); s.sure = sure or {'denge': 30, 'yon': 30, 'sarj': 60, 'tam': 180}[gorev]
        s.t0 = None; s.t = 0; s.dustu = False; s.h = []; s.sarj = []; s.gor = 0; s.kare = 0; s.kutu = Kutu(); s.veri = None; s.bosluk = 0
    def telemetri(s, t, egim, sarj):
        if s.veri is not None: s.bosluk = max(s.bosluk, t-s.veri)
        s.veri = t; s.egim = egim; s.dustu |= egim is not None and abs(egim) > DUSTU
        if sarj is not None: s.sarj.append((t, sarj))
    def kareEkle(s, t, poz=None, kutu=None):
        """poz: (P,on,yukari) | None; kutu: {etiket no: robota gore yeri (mm)} | None. -> hareket"""
        s.t0 = t if s.t0 is None else s.t0; s.t = t; s.kare += 1
        if poz is not None: s.gor += 1; s.tk.ekle(t, *poz)
        if kutu: s.kutu.ekle(t, kutu)
        h = s.tk.hareket(t, getattr(s, 'egim', None))
        if not s.h or s.h[-1][1] != h: s.h.append((t, h))
        return h
    def durus(s, t): return t-s.h[-1][0] if s.h and s.h[-1][1] in ('dur', 'toparlan') else 0.
    def bitti(s):
        t = s.t-(s.t0 or 0)
        if s.dustu or s.kutu.dustu or t >= s.sure: return True
        gitti = any(h in ('ileri', 'geri', 'sol', 'sag') for _, h in s.h)
        if s.g == 'yon': return gitti and s.durus(s.t) >= 3
        if s.g in ('sarj', 'tam'): return bool(s.sarj) and s.sarj[-1][1] and s.ilkSarj() is not None and s.t-s.ilkSarj() >= 1 and (s.g == 'sarj' or gitti)
        return False
    def ilkSarj(s):                          # test icinde yok -> var gecisi
        for (_, a), (t, b) in zip(s.sarj, s.sarj[1:]):
            if b and not a: return t
    def sonuc(s):
        sure = s.t-s.t0; a, b = s.tk.ort(s.t0, s.t0+1), s.tk.ort(s.t-1, s.t); o = dict(sure=round(sure, 1), gorunme=round(s.gor/max(s.kare, 1), 2))
        yol = float((b[0]-a[0])@a[1])/1000 if a and b else None; aci = donus(a, b) if a and b else None
        if yol is not None: o.update(yol=round(yol, 2), kayma=round(float(np.linalg.norm(b[0]-a[0]))/1000, 2), donus=round(aci))
        def r(g, n): return dict(gecti=g, neden=n, **o)
        if s.dustu: return r(False, 'Robot devrildi')
        if s.kutu.dustu: return r(False, 'İlaç kutusu yerinden oynadı ya da düştü')
        if s.veri is None or s.bosluk > 2 or s.t-s.veri > 2: return r(False, 'Robot verisi 2 saniyeden uzun kesildi')
        if yol is None or s.gor/s.kare < .6: return r(False, 'Robot kamerada yeterince görünmedi')
        if s.g == 'denge':
            if sure < s.sure-.5: return r(False, f'{sure:.0f} saniyede bitirildi, {s.sure} saniye gerekiyor')
            return r(o['kayma'] < .5, f'{sure:.0f} saniye devrilmeden durdu' if o['kayma'] < .5 else 'Devrilmedi ama yerinden çok uzaklaştı')
        if s.g == 'yon':
            if s.yon in ('ileri', 'geri'):
                m = yol if s.yon == 'ileri' else -yol
                if m <= 0.05: return r(False, 'Robot istenen yöne gitmedi')
                return r(.8 <= m <= 1.2, f'{m:.2f} m {s.yon} gitti (0,80–1,20 m olmalı)'.replace('.', ',', 1))
            m = aci if s.yon == 'sol' else -aci
            return r(70 <= m <= 110, f'{m:.0f}° döndü (70–110° olmalı)' if m > 0 else 'Robot ters yöne döndü')
        i = s.ilkSarj()
        if i is None: return r(False, 'Şarj başlamadı')
        bek = i-s.tk.yerlesme(i); o['sarjBekleme'] = round(bek, 1)
        if s.g == 'sarj': return r(bek <= 5, f'Yerleştikten {bek:.1f} saniye sonra şarj başladı (en çok 5)'.replace('.', ',', 1))
        k = s.kutu.durum(s.t); ks = [(t, h) for t, h in s.h]+[(s.t, 'son')]
        dur = [q[0]-p[0] for p, q in zip(ks, ks[1:]) if p[1] in ('dur', 'toparlan')]
        if k is None: return r(False, 'Robot telefona sırtını döndü, kutu görülemedi. Telefonun yerini değiştir' if b[1][2] > .3 else 'İlaç kutusu kamerada görünmedi')
        if sum(d >= 4.5 for d in dur) < 2: return r(False, 'Başta ve hedefte 5 saniye beklemedi')
        return r(bek <= 5, 'Kutu düşmeden taşındı, şarj başladı' if bek <= 5 else 'Şarj 5 saniyeden geç başladı')
