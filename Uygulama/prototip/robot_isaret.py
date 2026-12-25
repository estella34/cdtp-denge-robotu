"""ArUco karelerinin robottaki yeri (mm). Eksen: X = sag, Y = on (yuz), Z = yukari, mil merkezi 0 (robot.py ile ayni).
Kare: no -> (merkez, disari bakan yon, kenar). Hepsi robotta olculdu (2026-12-22); Z = yerden yukseklik - 32.5."""
import numpy as np, cv2
SOZLUK = cv2.aruco.getPredefinedDictionary(cv2.aruco.DICT_4X4_50)
KARE = {0: ((0, 40, 207.5), (0, 1, 0), 45),        # on: hemsire kepi
        1: ((70, -10, 62.5), (1, 0, 0), 55),        # sag yan duvar
        2: ((0, -55, 52.5), (0, -1, 0), 50),       # arka: iki arka direk, anahtarin alti
        3: ((-70, -10, 62.5), (-1, 0, 0), 55)}      # sol yan duvar
KUTU = {10: ((24, 66, 112), (1, 0, 0), 30), 11: ((-24, 66, 112), (-1, 0, 0), 30), 12: ((0, 90, 112), (0, 1, 0), 30)}   # yalniz deneme icin ornek kutu; uygulama kutunun boyunu bilmez
def koseler(no, kare=KARE):
    m, n, s = kare[no]; m, n = np.array(m, float), np.array(n, float); z = np.array([0, 0, 1.]); r = np.cross(-n, z); h = s/2
    return np.array([m-r*h+z*h, m+r*h+z*h, m+r*h-z*h, m-r*h-z*h])      # sol-ust, sag-ust, sag-alt, sol-alt
def kamera(f=1500, w=1920, h=1080): return np.array([[f, 0, w/2], [0, f, h/2], [0, 0, 1.]])
def konum(kam_yuk, uzak, x=0., aci=0., egim=0.):
    """Kamera (0,-uzak,kam_yuk)'te +Y'ye, robotun govdesine bakar. Robot x'te, aci (derece) kadar donuk. -> R,t (robot->kamera)"""
    a, e = np.radians(aci), np.radians(egim)
    Rz = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.]])
    Rx = np.array([[1, 0, 0], [0, np.cos(e), np.sin(e)], [0, -np.sin(e), np.cos(e)]])       # + = one egik
    Rw = Rz@Rx; C = np.array([0, -uzak, kam_yuk]); ile = np.array([0, 0, 90.])-C; ile /= np.linalg.norm(ile)
    sag = np.cross(ile, [0, 0, 1.]); sag /= np.linalg.norm(sag); Rc = np.stack([sag, np.cross(ile, sag), ile])
    return Rc@Rw, Rc@(np.array([x, 0, 0.])-C)
def ciz(R, t, K, w=1920, h=1080, bulanik=.8, gurultu=4, kare=KARE, rng=np.random.default_rng(1), kay=0, desen=None):
    im = np.full((h, w), 120, np.uint8); N = 480; kn = N//8
    for no in kare:
        m, n, s = kare[no]; pc = (R@np.array(m, float)+t)
        if (R@np.array(n, float))@pc >= 0: continue                                          # arkasi donuk
        kart = np.full((N, N), 255, np.uint8); kart[kn:-kn, kn:-kn] = cv2.aruco.generateImageMarker(SOZLUK, no, N-2*kn)
        if desen: kart = desen(no)                                                        # suslu kart, gri 480x480
        P = koseler(no, kare)@R.T+t; p = P@K.T; p = (p[:, :2]/p[:, 2:]).astype(np.float32)
        H = cv2.getPerspectiveTransform(np.float32([[kn, kn], [N-kn, kn], [N-kn, N-kn], [kn, N-kn]])-.5, p)
        # buyuk ornekle, kucult: gercekci kenar
        x0, y0 = np.floor(p.min(0)-60).astype(int); x1, y1 = np.ceil(p.max(0)+60).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, w), min(y1, h)
        if x1-x0 < 4 or y1-y0 < 4: continue
        S = np.array([[4, 0, -4*x0+1.5], [0, 4, -4*y0+1.5], [0, 0, 1.]])
        b = cv2.warpPerspective(kart, S@H, ((x1-x0)*4, (y1-y0)*4)); mk = cv2.warpPerspective(np.full_like(kart, 255), S@H, ((x1-x0)*4, (y1-y0)*4))
        b, mk = (cv2.resize(q, (x1-x0, y1-y0), interpolation=cv2.INTER_AREA).astype(float) for q in (b, mk))
        im[y0:y1, x0:x1] = np.clip(im[y0:y1, x0:x1]*(1-mk/255)+b*mk/255, 0, 255)
    if kay: im = cv2.blur(im, (kay, 1))
    im = cv2.GaussianBlur(im, (0, 0), bulanik); im = 40+im*.7                                 # soluk isik
    return np.clip(im+rng.normal(0, gurultu, im.shape), 0, 255).astype(np.uint8)
def bulucu():
    p = cv2.aruco.DetectorParameters(); p.cornerRefinementMethod = cv2.aruco.CORNER_REFINE_SUBPIX
    return cv2.aruco.ArucoDetector(SOZLUK, p)
def coz(kose, nolar, K, kare=KARE):
    """gorulen karelerden robotun konumu. -> (R,t) ya da None"""
    ks = [(int(n), k.reshape(4, 2)) for n, k in zip(np.ravel(nolar), kose) if int(n) in kare] if nolar is not None else []
    if not ks: return None
    O = np.concatenate([koseler(n, kare) for n, _ in ks]); I = np.concatenate([k for _, k in ks]).astype(np.float64)
    if len(ks) == 1: ok, r, t = cv2.solvePnP(O, I, K, None, flags=cv2.SOLVEPNP_IPPE)
    else: ok, r, t = cv2.solvePnP(O, I, K, None, flags=cv2.SOLVEPNP_SQPNP); r, t = cv2.solvePnPRefineLM(O, I, K, None, r, t)
    return (cv2.Rodrigues(r)[0], t.ravel()) if ok else None
def ikili(c, n, K, kare):
    O, I = koseler(n, kare), c.astype(float); _, r, t, e = cv2.solvePnPGeneric(O, I, K, None, flags=cv2.SOLVEPNP_IPPE)
    return [(cv2.Rodrigues(a)[0], b.ravel(), float(x)) for a, b, x in zip(r, t, np.ravel(e))]
A = lambda a, b: np.degrees(np.arccos(np.clip(a@b, -1, 1)))
class Cozucu:
    dik = None
    def coz(s, c, nolar, K, kare=KARE):
        """coz() gibi, ama tek kare gorununce iki olasi durustan robotun dik durdugunu secer"""
        ks = [(int(n), k.reshape(4, 2)) for n, k in zip(np.ravel(nolar), c) if int(n) in kare] if nolar is not None else []
        if not ks: return None
        n = [k[0] for k in ks]; c = [k[1] for k in ks]
        if len(n) > 1: R, t = coz(c, n, K, kare); emin = True
        else:
            q = ikili(c[0], n[0], K, kare)
            if s.dik is not None and len(q) > 1 and A(q[0][0][:, 2], q[1][0][:, 2]) > 8: q.sort(key=lambda x: A(x[0][:, 2], s.dik)); emin = False
            else: emin = len(q) < 2 or q[1][2] > 3*q[0][2]
            R, t = q[0][:2]
        if emin and kare is KARE: d = R[:, 2]; s.dik = d if s.dik is None else (lambda v: v/np.linalg.norm(v))(.95*s.dik+.05*d)
        return R, t

def kutuYerleri(c, nolar, K, R, t):
    """kutu etiketlerinin merkezi, robota gore (mm). Kucuk etiketin uzakligi kotu olculur: kutu robotun onunde (0,66,90) kabul edilir, uzaklik oradan."""
    uz = R@np.array([0, 66, 90.])+t; o = {}
    for n, k in zip(np.ravel(nolar), c):
        if int(n) in KUTU:
            p = k.reshape(4, 2).mean(0); b = np.array([(p[0]-K[0, 2])/K[0, 0], (p[1]-K[1, 2])/K[1, 1], 1.]); b /= np.linalg.norm(b); o[int(n)] = R.T@(b*(b@uz)-t)
    return o or None
