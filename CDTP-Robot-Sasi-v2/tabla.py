"""Parcalari en az sayida tablaya dizer. python tabla.py [en] [boy]"""
import sys, itertools, trimesh
from robot import *
from scipy.signal import fftconvolve
BX, BY = (float(sys.argv[1]), float(sys.argv[2])) if len(sys.argv) > 2 else (256., 256.)
GAP, EDGE = 2.5, 3.0
COPIES = {'11a': 2}                            # yedek yok
ATLA = ('00', '10b', '11b')                    # prova ve yedekler tablaya girmez (STL klasorunde durur)
STRONG = ('01', '02', '03', '04', '11a', '07', '10a')      # 1. tabla: 4 duvar, %30 dolgu; tabla dolana kadar dolduruldu
def rot(p, k): return p.rotate((0, 0, 90*k))
def mask(m, g):
    cs = m.project().offset(g/2, m3.JoinType.Round); b = cs.bounds()
    from matplotlib.path import Path as MP
    w, h = int(math.ceil(b[2]-b[0]))+1, int(math.ceil(b[3]-b[1]))+1
    X, Y = np.meshgrid(b[0]+np.arange(w), b[1]+np.arange(h), indexing='ij'); r = np.zeros((w, h), bool)
    for c_ in cs.to_polygons(): r ^= MP(np.vstack([c_, c_[:1]])).contains_points(np.c_[X.ravel(), Y.ravel()], radius=1e-9).reshape(w, h)
    from scipy.ndimage import binary_dilation
    return binary_dilation(r), b
def pack(items, bx, by, trials=600, seed=0):
    """silueti kullanan sol-alt yerlestirme; en az tabla sayisini arar"""
    rng = np.random.default_rng(seed); best = None
    cache = {n: [(rot(m, k), *mask(rot(m, k), GAP)) for k in range(4)] for n, m in items}
    W, H = int(bx-2*EDGE+GAP), int(by-2*EDGE+GAP)
    base = sorted(items, key=lambda t: -cache[t[0]][0][1].sum())
    for t in range(trials):
        order = base if t == 0 else [base[i] for i in np.argsort(np.arange(len(base))+rng.normal(0, 2.0, len(base)))]
        plates, res = [], []
        for n, m in order:
            for pi in range(len(plates)+1):
                new = pi == len(plates)
                if new:
                    g = np.zeros((W, H), bool)
                    plates.append(g)
                g = plates[pi]; cand = None
                for k in rng.permutation(4):
                    q, r, b = cache[n][k]
                    if r.shape[0] > W or r.shape[1] > H: continue
                    free = fftconvolve(g.astype(float), r[::-1, ::-1].astype(float), 'valid') < .5
                    if not free.any(): continue
                    ii = np.argwhere(free); u, v = ii[:, 0], ii[:, 1]
                    sc = (u*4+v, v*4+u, (u+v)*.35+np.maximum(u/W, v/H)*200, u+v+sum(r.shape))[t % 4]
                    i = ii[sc.argmin()]
                    if cand is None or sc.min() < cand[0]: cand = (sc.min(), i, q, r, b)
                if cand:
                    _, i, q, r, b = cand; g[i[0]:i[0]+r.shape[0], i[1]:i[1]+r.shape[1]] |= r
                    res.append((pi, n, q.translate((i[0]-b[0]+EDGE-GAP/2, i[1]-b[1]+EDGE-GAP/2, 0)))); break
                if new: return None
        key = (len(plates), plates[-1].sum())
        if best is None or key < best[0]: best = (key, res)
        if len(plates) == 1: break
    return best
if __name__ == '__main__':
    _, P = parts(); items = []
    for n, m in P.items():
        if n.startswith(ATLA): continue
        m = m.translate((0, 0, -m.bounding_box()[2]))
        for i in range(COPIES.get(n[:3], 1)): items.append((n+(f'_{i+1}' if n[:3] in COPIES else ''), m))
    st = [x for x in items if x[0].startswith(STRONG)]; li = [x for x in items if not x[0].startswith(STRONG)]
    dis = lambda m: sum(Polygon(q).area for q in m.project().to_polygons() if Polygon(q).exterior.is_ccw)   # delikler dolu sayilir
    print(f'parcalarin dis alani {sum(dis(m) for _, m in items)/100:.0f} cm2, tabla {BX*BY/100:.0f} cm2')
    groups = []
    for nm, g in (('saglam', st), ('hafif', li)):
        r = pack(g, BX, BY); print(nm, 'icin tabla sayisi:', r[0][0]); groups.append((nm, r))
    out = OUT/f'TABLA_{BX:.0f}x{BY:.0f}'; out.mkdir(exist_ok=True); no = 0
    for nm, (key, res) in groups:
        for pi in range(key[0]):
            no += 1; sc = trimesh.Scene(); ms = []
            for q, n, m in res:
                if q == pi: t = to_tm(m); sc.add_geometry(t, node_name=n, geom_name=n); ms.append((n, t, m))
            for (a, _, ma), (b, _, mb) in itertools.combinations(ms, 2): assert (ma.project() ^ mb.project()).area() < 1e-6, (a, b)
            allm = trimesh.util.concatenate([t for _, t, _ in ms]); lo, hi = allm.bounds
            assert lo[0] >= 0 and lo[1] >= 0 and hi[0] <= BX and hi[1] <= BY and abs(lo[2]) < 1e-3
            f = out/f'Tabla{no}_{nm}'; allm.export(f'{f}.stl'); sc.export(f'{f}.3mf')
            print(f.name, np.round(allm.bounds[:, :2], 1).tolist(), [n for n, _, _ in ms])
