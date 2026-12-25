"""Tek kare gorununce iki olasi yon cikar. Robotun dik durdugu bilgisiyle dogrusunu sec. (goruntu cizmez, koseleri gurultuyle izdusurur)"""
from robot_isaret import *
K = kamera(); rng = np.random.default_rng(7)
def gor(R, t, gur=.35):
    c, n = [], []
    for no, (o, d, s) in KARE.items():
        p = (R@koseler(no, KARE).T).T+t; m = R@np.array(o, float)+t; N = R@np.array(d, float)
        if (-m/np.linalg.norm(m))@N < np.cos(np.radians(68)): continue
        u = (K@p.T).T; c.append((u[:, :2]/u[:, 2:]+rng.normal(0, gur, (4, 2))).astype(np.float32)); n.append(no)
    return c, n
for h in (300, 600, 900, 1200):
    for uz in (2000, 2500):
        e, y, tek = 0, 0, 0; C = Cozucu(); aci = 0.
        for i in range(1500):
            aci += rng.normal(0, 6); R, t = konum(h, uz, 0, aci, 3*np.sin(i/3)); c, n = gor(R, t)
            if not n: continue
            a = coz(c, n, K); b = C.coz(c, n, K); tek += len(n) == 1; e += A(a[0][:, 1], R[:, 1]) > 25; y += A(b[0][:, 1], R[:, 1]) > 25
        print(f'yükseklik {h/1000} m, uzak {uz/1000} m | tek kareli %{tek/15:.0f} | ters yön: eski %{e/15:.1f} yeni %{y/15:.1f}')
