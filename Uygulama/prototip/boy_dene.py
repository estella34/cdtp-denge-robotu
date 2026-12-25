import numpy as np, cv2
from robot_isaret import *
D = bulucu(); K = kamera(); rng = np.random.default_rng(3)
def oran(no, uzak, yan, yuk=600, n=12, kay=0):
    yon = {0: 180, 1: -90, 2: 0, 3: 90, 10: -90}[no]; g = 0
    for _ in range(n):
        R, t = konum(yuk, uzak, rng.uniform(-300, 300), yon+yan+rng.uniform(-3, 3)); im = ciz(R, t, K, rng=rng, kare={no: (KARE | KUTU)[no]}, kay=kay)
        _, i, _ = D.detectMarkers(im); g += i is not None and no in i
    return g/n
print('gorulme orani (karenin karsisindan / 50 derece yandan / hareket bulanikligi 9 px)')
for ad, no in (('yan 66', 1), ('arka 56', 2), ('kep 45', 0), ('kutu kupu 36', 10)):
    print(ad, {u/1000: tuple(round(oran(no, u, y, kay=k), 2) for y, k in ((0, 0), (50, 0), (0, 9))) for u in (1500, 2000, 2500, 3000)})
print('\nher yonden gorulme, 2 m:', end=' ')
son = {}
for a in range(0, 360, 15):
    g = 0
    for _ in range(6):
        R, t = konum(600, 2000, 0, a+rng.uniform(-3, 3)); _, i, _ = D.detectMarkers(ciz(R, t, K, rng=rng)); g += i is not None
    son[a] = g/6
print(son)
R, t = konum(1000, 2000, 0, -50); cv2.imwrite('/private/tmp/claude-501/s/553378714860/scratchpad/ornek.png', ciz(R, t, K, kare=KARE | KUTU)[300:800, 660:1260])
