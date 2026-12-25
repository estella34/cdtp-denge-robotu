"""Uygulamanin kare bulmasini denemek icin goruntu ve gercek konum uretir -> test/goruntu/"""
import json, pathlib
from robot_isaret import *
import guzel
K = kamera(); D = bulucu(); h = pathlib.Path(__file__).resolve().parent.parent/"uygulama/test/goruntu"; h.mkdir(parents=True, exist_ok=True); rng = np.random.default_rng(3); o = {}
for ad, aci, uzak, egim in (("sag", -90, 2000, 3), ("sol", 90, 2000, -3), ("arka", 0, 2000, 0), ("on", 180, 1500, 0), ("capraz", -50, 2000, 2), ("yakin", -120, 1500, 0), ("iki", -130, 2000, 0)):
    R, t = konum(900, uzak, 0, aci, egim)
    for deneme in range(1, 6):                                                            # gurultu yuzunden on kare ~20 goruntude 2 kez secilemiyor: gorunene kadar yeniden ciz
        im = ciz(R, t, K, kare=KARE | KUTU, rng=rng, desen=guzel.gri); c, i, _ = D.detectMarkers(im); p, k = coz(c, i, K), coz(c, i, K, KUTU)
        if p is not None: break
    cv2.imwrite(str(h/f"{ad}.png"), im)
    if deneme > 1: print(ad, deneme, ". denemede bulundu")
    o[ad] = dict(gercekYer=t.ravel().tolist(), gercekOn=R[:, 1].tolist(), gercekYukari=R[:, 2].tolist(), nolar=sorted(int(x) for x in i.ravel()), yer=p[1].tolist(), kutu=k is not None)
    print(ad, o[ad]["nolar"], np.round(p[1]-t.ravel(), 1))
(h/"beklenen.json").write_text(json.dumps(o))
