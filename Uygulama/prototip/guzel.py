"""Robotun renklerinde (koyu kahve + krem), yumusak hatli kareler. Desen ayni (kamera ayni numarayi okur), yalniz renk ve hucre sekli degisir."""
import sys; from robot_isaret import *
R = lambda h: tuple(int(h[i:i+2], 16) for i in (4, 2, 0))      # '14636A' -> BGR
M = 60; N = 8*M                                              # hucre, kart (kenarda 1 hucre bosluk)
def kalp_maske(b):
    y, x = np.mgrid[0:b, 0:b]; x = (x-b/2+.5)/(b*.40); y = -(y-b*.47)/(b*.40); return ((x*x+y*y-1)**3-x*x*y**3 <= 0)
KAHVE, KREM = '4A2A18', 'F6E8D3'                             # robot kahverengi filamentle basildi (kullanici, 2026-12-22)
def kart(no, stil='yumusak', koyu=KAHVE, acik=KREM):
    d = cv2.aruco.generateImageMarker(SOZLUK, no, 6)[1:5, 1:5] > 0; ss = 1
    if stil == 'klasik': koyu, acik = '000000', 'FFFFFF'
    m = np.zeros((N, N), np.uint8); m[M:-M, M:-M] = 255                      # koyu alan
    ic = np.zeros((N, N), np.uint8)
    for r in range(4):
        for c in range(4):
            if d[r, c]:
                y, x = (r+2)*M, (c+2)*M
                if stil == 'kalp': ic[y:y+M, x:x+M] = kalp_maske(M)*255
                else: ic[y:y+M, x:x+M] = 255
    if stil == 'yumusak':                                                    # hucre koselerini yuvarla, komsular birlesik kalir
        ic = ((cv2.GaussianBlur(ic, (0, 0), M*.20) > 122)*255).astype(np.uint8)
    a = cv2.GaussianBlur(cv2.subtract(m, ic), (0, 0), .8)[..., None]/255.
    return (np.array(R(koyu))*a+np.array(R(acik))*(1-a)).astype(np.uint8)
gri = lambda *a, **k: cv2.cvtColor(kart(*a, **k), cv2.COLOR_BGR2GRAY)
if __name__ == '__main__':
    stil, koyu = sys.argv[1], sys.argv[2]; D = bulucu(); W, H = 800, 700; K = kamera(1500, W, H); g = {1: gri(1, stil, koyu)}; rng = np.random.default_rng(4)
    for boy in (30, 35, 40, 45, 50):
        s = []
        for uz in (1000, 1500, 2000, 2500):
            for kay in (0, 5):
                ok = 0
                for i in range(16):
                    t = konum(900, uz, rng.uniform(-20, 20), -90+(50 if i % 2 else 0)+rng.uniform(-5, 5)); im = ciz(*t, K, W, H, kare={1: ((60, -6, 94), (1, 0, 0), boy)}, rng=rng, kay=kay, desen=g.get)
                    _, n, _ = D.detectMarkers(im); ok += n is not None and 1 in n
                s.append(f'{ok*100//16:3d}')
        print(f'{stil:8s} {koyu} {boy/10} cm | 1m {s[0]}/{s[1]} | 1,5m {s[2]}/{s[3]} | 2m {s[4]}/{s[5]} | 2,5m {s[6]}/{s[7]}', flush=True)
