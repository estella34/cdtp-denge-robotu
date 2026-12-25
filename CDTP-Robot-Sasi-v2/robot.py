"""CDTP denge robotu sasi v2 - parametrik model (mm).
Calistir:  pip install numpy shapely trimesh manifold3d  &&  python robot.py
Eksenler: X = teker mili, +Y = robotun onu (yuz), Z = yukari. Mil merkezi Z=0.
"""
from pathlib import Path
import math, numpy as np, trimesh
import manifold3d as m3
from shapely.geometry import box, Point, Polygon, LineString
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from shapely.affinity import translate, scale

OUT = Path(__file__).resolve().parent

# ---------- olculer (degisirse burayi duzelt, tekrar calistir) ----------
WHEEL_D, WHEEL_W = 65.0, 26.0
MOTOR, MOTOR_L, MOTOR_PITCH, PILOT = 42.3, 40.0, 31.0, 22.8
SHAFT_D, SHAFT_FLAT, SHAFT_L = 5.0, 4.5, 24.0
TT_W, TT_T = 5.3, 3.66            # klasik sari teker: yassi delik
HUB_D, HUB_L = 15.2, 12.0         # sari tekerin silindir gobegine gecen bilezik (gobek ~14 mm, kelepce sikar)
SWITCH = (28.6, 22.2)             # KCD4 panel kesimi
SWITCH_ROUND = 12.3
EYE_D, EYE_PITCH = 16.6, 26.0     # HC-SR04 de girer
M3, NUT_W, NUT_T, NUT_C = 3.4, 5.8, 2.8, 3.3   # NUT_C: somun kose yaricapi + bosluk (normal M3 somun, 2.4 mm)

HI = 52.0        # iki yanagin ic yuzu x=+-52
T = 4.8          # yanak kalinligi
HW = HI-0.15     # kat yarim genisligi
YB, YF = -36.0, 38.0               # katlarin arka / on kenari
CH0, CH1 = -50.0, -37.0            # arka direk = kablo kanali
Z0, Z1, Z2, Z3 = 21.6, 51.0, 94.0, 128.0   # kat altlari
T0, TD = 3.4, 2.6
TOP = Z3+13
SY = {0: (32.0, -28.0), 1: (17.0, -13.0), 2: (17.0, -13.0), 3: (32.0, -28.0)}   # kat vidalarinin y konumu
SZ = {0: Z0+T0+6.0, 1: Z1-5.0, 2: Z2-5.0, 3: Z3+6.0}
FACE_X, FACE_Z, CHIN_X, CHIN_Z = 47.5, Z3+16.5, 37.0, Z2-5.0
DZ = Z2-104.0    # surat cizimi bu kadar kaydirilir
FACE_T, HAT_T = 2.0, 2.0

# ---------- yardimcilar ----------
def ext(poly, h):
    polys = [poly] if poly.geom_type == 'Polygon' else list(poly.geoms)
    rings = []
    for p in polys:
        p = p.buffer(0)
        for q in ([p] if p.geom_type == 'Polygon' else p.geoms):
            q = orient(q, 1.0)                       # dis kontur CCW, delikler CW
            rings.append(np.array(q.exterior.coords)[:-1])
            rings += [np.array(i.coords)[:-1] for i in q.interiors]
    return m3.Manifold.extrude(m3.CrossSection(rings), h)
def mat(man, cols, org=(0, 0, 0)):
    a = np.zeros((3, 4)); a[:, :3] = np.array(cols, float).T; a[:, 3] = org
    return man.transform(a)
def along_x(poly, x0, x1):  # poly (y,z)
    return mat(ext(poly, x1-x0), [(0,1,0),(0,0,1),(1,0,0)], (x0,0,0))
def along_y(poly, y0, y1):  # poly (x,z); y yonunde uzar
    return mat(ext(scale(poly,-1,1,origin=(0,0)), y1-y0), [(-1,0,0),(0,0,1),(0,1,0)], (0,y0,0))
def along_z(poly, z0, z1): return ext(poly, z1-z0).translate((0, 0, z0))
def cube(x0, x1, y0, y1, z0, z1): return along_z(box(x0, y0, x1, y1), z0, z1)
def c(x, y, d, n=12): return Point(x, y).buffer(d/2, quad_segs=n)
def slot(x, y, L, w, ang=0):
    h = (L-w)/2; a = math.radians(ang)
    return LineString([(x-h*math.cos(a), y-h*math.sin(a)), (x+h*math.cos(a), y+h*math.sin(a))]).buffer(w/2, quad_segs=8)
def bar(a, b, w): return LineString([a, b]).buffer(w/2, cap_style='flat')
def rr(x0, y0, x1, y1, r): return box(x0+r, y0+r, x1-r, y1-r).buffer(r, quad_segs=10)
def fillet(p, r): return p.buffer(r, quad_segs=8).buffer(-r, quad_segs=8)      # ic koseler
def heart(x, y, w):
    t = np.linspace(0, 2*np.pi, 90, endpoint=False)
    px = 16*np.sin(t)**3; py = 13*np.cos(t)-5*np.cos(2*t)-2*np.cos(3*t)-np.cos(4*t)
    return Polygon(np.c_[px, py]*w/32+(x, y)).buffer(0)
U = lambda l: m3.Manifold.batch_boolean(l, m3.OpType.Add)
mirx = lambda m: m.mirror((1, 0, 0))

# ---------- 1) yanak (sag, +X) ----------
def cheek():
    r = 28.5  # teker yaricapindan kucuk: hangi acida yatarsa yatsin yanak yere degmez
    motor = unary_union([Point(0,0).buffer(r, quad_segs=40).intersection(box(-26,-22,26,0.1)), box(-26,0,26,24)])
    flare = Polygon([(-26,2),(26,2),(YF,24),(YF,38),(CH0,38),(CH0,27)])
    post = [box(28.5,30,YF,TOP), box(CH0,30,CH1+.01,TOP)]
    bars = [box(CH1,Z1-.5,29,Z1+4.5), box(CH1,Z2-1,29,Z2+4), box(CH1,TOP-11,28,TOP-5)]
    pads = [c(y, SZ[k], 12.0) for k in SZ for y in SY[k]]
    pads += [box(CH1, SZ[3]-4, SY[3][1], SZ[3]+4)]
    pads += [box(y-6.2, SZ[k], y+6.2, (Z1,Z2)[k-1]+2) for k in (1,2) for y in SY[k]]
    brace = [bar((29,Z1+3),(CH1,Z2-2),4.2), bar((CH1,Z1+3),(29,Z2-2),4.2)]
    web = [heart(-5,121.5+DZ,25).buffer(1.6).difference(heart(-5,121.5+DZ,19)),
           bar((-5,130+DZ),(-5,141+DZ),4.4), bar((-5,104+DZ),(-5,114+DZ),4.4),
           bar((-37,122+DZ),(-15,124+DZ),4.5), bar((5,124+DZ),(28,122+DZ),4.5)]
    p = fillet(unary_union([motor, flare, *post, *bars, *pads, *brace, *web]), 2.5)
    p = p.buffer(-1.5).buffer(1.5, quad_segs=8)
    cut = [c(0,0,PILOT,30)] + [c(sy*MOTOR_PITCH/2, sz*MOTOR_PITCH/2, M3) for sy in (-1,1) for sz in (-1,1)]
    cut += [c(y, SZ[k], M3) for k in SZ for y in SY[k]]
    cut += [rr(-19,26.5,22,34.5,3)]                                   # hafifletme + kablo gecisi
    p = p.difference(unary_union(cut))
    body = along_x(p, HI, HI+T)
    # motor besigi: motorun on/arka yuzunu saran kaburgalar
    g = MOTOR/2+0.35
    ribs = []
    for s in (-1,1):
        a, b = sorted((s*g, s*(g+4.0)))
        prof = Polygon([(HI+.5,-13),(HI-6,-13),(HI-14,-5),(HI-14,Z0-.4),(HI+.5,Z0-.4)])
        ribs.append(along_y(prof, a, b))
    # kablo kanali (arka direk, U profil) ve 45 derece tirnaklar
    hwall, w = 9.0, 1.8
    walls = []
    for y0, s in ((CH0,1),(CH1-w,-1)):
        wall = cube(HI-hwall, HI+.5, y0, y0+w, 34, TOP)
        if s == -1:  # kat tarafinda kablo cikis pencereleri
            for z in (45, 65, 84, 110): wall -= cube(HI-hwall-1, HI-1.5, y0-1, y0+w+1, z-5, z+5)
        walls.append(wall)
        yi = y0+w if s == 1 else y0
        for z in (37, 56, 74, 92, 100, 120, 137):
            tri = Polygon([(HI-hwall,yi-s*.2),(HI-hwall,yi+s*2.9),(HI-hwall+.8,yi+s*2.9),(HI-hwall+3.8,yi-s*.2)])
            walls.append(along_z(tri, z-3, z+3))
    m = U([body, *ribs, *walls])
    # motor vidalari: 3.2 mm taban -> M3x6 dogrudan, M3x8 pulla kullanilir
    for sy in (-1,1):
        for sz in (-1,1): m -= along_x(c(sy*MOTOR_PITCH/2, sz*MOTOR_PITCH/2, 6.6), HI+3.2, HI+T+1)
    return m

# ---------- katlar ----------
def boss_x(y, zdeck, up, x0=HW-10):
    """yan vida kulagi; somun yuvasi katin ters yonune acik"""
    s = 1 if up else -1
    a, b = sorted((zdeck-s*.2, zdeck+s*(12 if up else 9)))
    zc = zdeck+s*(6 if up else 5)
    m = cube(x0, HW, y-6, y+6, a, b)
    n0, n1 = sorted((zc-s*NUT_C, zdeck+s*20))
    m -= cube(HW-3.6-NUT_T, HW-3.6, y-NUT_W/2, y+NUT_W/2, n0, n1)
    return m, along_x(c(y, zc, M3), x0-5, HW+1)
def with_bosses(plate, zdeck, up, k):
    add, cut = [plate], []
    for y in SY[k]:
        b, h = boss_x(y, zdeck, up)
        add += [b, mirx(b)]; cut += [h, mirx(h)]
    return U(add) - U(cut)
def deck_outline(): return rr(-HW, YB, HW, YF, 3)

def deck0():
    p = deck_outline()
    cuts = [rr(-38,-17,-17,17,4), rr(17,-17,38,17,4)]                 # motor ustu hava
    for s in (-1,1):                                                  # motor basina 2 plastik kelepce
        cuts += [slot(s*x, y, 6.5, 3.2) for x in (25, 35) for y in (-24.2, 24.2)]
        cuts += [slot(s*27.5, y, 16, 3.4) for y in (-31, 31)]
        cuts += [slot(s*44.5, 0, 26, 3.4, 90), rr(s*8-4.5,-33,s*8+4.5,-17,2.5)]
    cuts += [rr(-11,-15.5,11,-11.5,1.8), rr(-11,12.5,11,21,3)]
    cuts += [slot(x, 31, 10, 3.4, 90) for x in (-8, 0, 8)]            # IR / dock montaji
    p = p.difference(unary_union(cuts))
    m = along_z(p, Z0, Z0+T0)
    m = with_bosses(m, Z0+T0, True, 0)
    # MPU6050 (GY-521) ayaklari: delik arasi 15.24, M3 kendinden dis acar
    for x in (-7.62, 7.62): m += along_z(c(x, 7, 6.4).difference(c(x, 7, 2.6)), Z0+T0-.1, Z0+T0+4)
    m += cube(-7, 7, -9.5, -7.5, Z0+T0-.1, Z0+T0+4)
    return m

def shelf(z, k, chin):
    """kat1 ve kat2 ayni delik duzeni: pil cirti (y=+-31) + iki adet 5x7 pertinaks (x=+-3, +-47.8)"""
    p = deck_outline(); cuts = []
    for sg in (-1, 1):
        for y, yc in ((29, 31), (-27, -30)):
            for x in (3, 35, 41.3, 47.8):
                if chin and y > 0 and x in (35, 41.3): continue       # cene vidasi kulagi
                cuts.append(slot(sg*x, y, 14, 3.4, 90))
            cuts.append(slot(sg*19, yc, 22, 4.2))                      # cirt / genis kelepce
            cuts.append(slot(sg*19, yc-9 if y > 0 else yc+9, 22, 3.4))
        cuts.append(slot(sg*47.8, 2, 12, 3.2, 90))
    for a, b in ((-39,-16),(-12,12),(16,39)): cuts.append(rr(a, -15.5, b, 16.5, 5))
    m = with_bosses(along_z(p.difference(unary_union(cuts)), z, z+TD), z, False, k)
    if chin:
        for x in (-CHIN_X, CHIN_X):
            b = cube(x-5.5, x+5.5, YF-9, YF, z-9, z+.2)
            b -= cube(x-NUT_W/2, x+NUT_W/2, YF-3.4-NUT_T, YF-3.4, z-20, CHIN_Z+NUT_C)
            m = (m + b) - along_y(c(x, CHIN_Z, M3), YF-12, YF+1)
    return m
def deck1(): return shelf(Z1, 1, False)
def deck2(): return shelf(Z2, 2, True)

TX, TYB, TYF, TH = 41.5, -28.0, 33.0, 23.0      # ilac sepeti ic olcusu 83 x 61
def tray():
    fl = deck_outline()
    cuts = []
    for x in np.arange(-33, 34, 16.5):
        for y in (-13, 17): cuts.append(rr(x-6.8, y-12.5, x+6.8, y+12.5, 5))
    m = along_z(fl.difference(unary_union(cuts+[rr(s*47.5-2.5,-19,s*47.5+2.5,22,2) for s in (-1,1)])), Z3, Z3+2)
    w = 1.6
    wall = box(-TX-w, TYB-w, TX+w, TYF+w).difference(box(-TX, TYB, TX, TYF))
    m += along_z(wall, Z3+.5, Z3+TH)
    holes = []
    for x in np.arange(-30, 31, 15): holes.append(along_y(rr(x-6, Z3+4, x+6, Z3+19.5, 5), -60, 60))
    for y in (-12, 2.5, 17): holes.append(along_x(rr(y-5.6, Z3+4, y+5.6, Z3+19.5, 5), -60, 60))
    m -= U(holes)
    xb = TX+w-.2
    for s in (1,-1):
        for y, h in ((32.0, TH), (-28.0, 12.0)):
            y0, y1 = (26, YF) if y > 0 else (-34, -22)
            b = cube(xb, HW, y0, y1, Z3, Z3+h)
            zc = SZ[3]
            # somun ustten degil icten/yandan: yarik kat arkasina/onune acik
            ny = (y0-1, y+NUT_C) if y > 0 else (y-NUT_C, y1+1)
            b -= cube(HW-3.4-NUT_T, HW-3.4, ny[0], ny[1], zc-NUT_W/2, zc+NUT_W/2)
            if y > 0:  # yuz + kep vidasi
                b -= cube(FACE_X-NUT_W/2, FACE_X+NUT_W/2, YF-3.4-NUT_T, YF-3.4, FACE_Z-NUT_C, Z3+h+1)
            m += b if s > 0 else mirx(b)
            h_ = along_x(c(y, zc, M3), 42, HW+1); m -= h_ if s > 0 else mirx(h_)
        m -= along_y(c(s*FACE_X, FACE_Z, M3), 25, YF+1)
        # arka anahtar sirt cantasi kulaklari
        b = cube(s*16-5.5, s*16+5.5, YB, TYB-.2, Z3, Z3+TH)
        b -= cube(s*16-NUT_W/2, s*16+NUT_W/2, YB+2.6, YB+2.6+NUT_T, Z3+16-NUT_C, Z3+TH+1)
        m = (m+b) - along_y(c(s*16, Z3+16, M3), YB-1, TYB+1)
    return m

# ---------- surat ----------
def face(kind='gulen'):
    Y = YF+.2
    zc = 126.0
    ol = unary_union([rr(-54, 94, 54, 151, 14), rr(-54,140,-41,160.5,5), rr(41,140,54,160.5,5)])
    ol = fillet(ol, 3)
    cuts = [c(s*EYE_PITCH/2, zc, EYE_D, 24) for s in (-1,1)]
    cuts += [c(s*FACE_X, (FACE_Z-DZ), M3) for s in (-1,1)] + [c(s*CHIN_X, (CHIN_Z-DZ), M3) for s in (-1,1)]
    add = [c(s*EYE_PITCH/2, zc, 25.2, 24).difference(c(s*EYE_PITCH/2, zc, 20.6, 24)) for s in (-1,1)]
    add += [c(s*38, 115, 11, 20) for s in (-1,1)]                        # yanaklar
    arc = lambda R, zc_, a0, a1: [(R*math.sin(math.radians(a)), zc_-R*math.cos(math.radians(a))) for a in np.linspace(a0,a1,30)]
    if kind == 'gulen':
        smile = LineString(arc(20, 124.2, -47, 47)).buffer(1.6)
        cuts.append(smile)
        add.append(Polygon([(2,104.6),(11,106.6)]+[(6.8+4.6*math.cos(t)+.8, 102.6+4.0*math.sin(t)) for t in np.linspace(0.1,-math.pi-.1,20)]).buffer(.4))  # dil
        brows = [((-23,141),(-14,144),(-6,141.5)), ((7,143),(15,146),(24,143.5))]
    else:
        mus = []
        for s in (-1,1):
            pts = [(0,113.5),(s*6,115.5),(s*14,113),(s*21,108.5),(s*27,111.5),(s*29.5,116),(s*28,109),(s*21,103.8),(s*11,105),(s*3,108.5),(0,109.5)]
            mus.append(Polygon(pts).buffer(.9, quad_segs=6).buffer(1).buffer(-1))
        add.append(unary_union(mus))
        brows = [((-25,145.5),(-14,144.5),(-4,140.8)), ((25,145.5),(14,144.5),(4,140.8))]
    add += [LineString(b).buffer(1.7) for b in brows]
    base = ol.difference(unary_union(cuts))
    relief = unary_union(add).intersection(ol).intersection(box(-99,0,99,148)).difference(unary_union([q for q in cuts[:6]]))
    return (along_y(base, Y, Y+FACE_T) + along_y(relief, Y+FACE_T-.1, Y+FACE_T+1.2)).translate((0, 0, DZ))

def hat():
    Y = YF+.2+FACE_T
    p = Polygon([(-53,148.5),(53,148.5),(61,176)]+[(x, 176+9*math.cos(x/61*math.pi/2)) for x in np.linspace(60,-60,41)]+[(-61,176)])
    p = p.buffer(-3).buffer(3, quad_segs=8)
    band = p.intersection(box(-70,148,70,158.5)).difference(unary_union([c(s*FACE_X, (FACE_Z-DZ), 7.5) for s in (-1,1)]))
    cut = unary_union([c(s*FACE_X, (FACE_Z-DZ), M3) for s in (-1,1)]+[slot(s*x, 170, 13, 5, 90) for s in (-1,1) for x in (22,32,42)])
    rel = unary_union([heart(0,171,19), band.difference(band.buffer(-1.4))])
    return (along_y(p.difference(cut), Y, Y+HAT_T) + along_y(rel.difference(cut), Y+HAT_T-.1, Y+HAT_T+1.2)).translate((0, 0, DZ))

def eye(s=1):
    """HC-SR04 takilmayacaksa goz deligine bastirilan goz bebegi"""
    Y = YF+.2+FACE_T
    x, z = s*EYE_PITCH/2, 126.0
    m = along_y(c(x, z, 20.0, 24), Y, Y+1.6)
    m += along_y(c(x, z, EYE_D-.25, 24), Y-2.4, Y+.1)
    pup = c(x-s*1.8, z-1.5, 13, 20).difference(c(x-s*1.8+2.6, z+1.6, 4, 12))
    return (m + along_y(pup, Y+1.5, Y+2.8)).translate((0, 0, DZ))

# ---------- anahtar sirt cantasi ----------
def switch_bracket(kind='kcd4'):
    Y1 = YB-.2; Y0 = Y1-3; zt = Z3+8.5
    fl = rr(-22, zt-5, 22, Z3+TH, 3).difference(unary_union([c(s*16, Z3+16, M3) for s in (-1,1)]))
    m = along_y(fl, Y0, Y1)
    L = 30.0
    sh = box(-20, Y0-L, 20, Y0+.5)
    cy = Y0-1.6-SWITCH[1]/2-1.6
    hole = box(-SWITCH[0]/2, cy-SWITCH[1]/2, SWITCH[0]/2, cy+SWITCH[1]/2) if kind == 'kcd4' else c(0, cy, SWITCH_ROUND, 20)
    m += along_z(sh.difference(hole), zt-2.4, zt)
    g = Polygon([(Y0+.5, zt), (Y0-L, zt), (Y0-L, zt-5), (Y0+.5, zt-20)])
    m += along_x(g, 17.6, 20) + along_x(g, -20, -17.6)
    return m + along_y(rr(-22, zt-20, 22, zt+2, 3).difference(rr(-15, zt-17, 15, zt-5, 3)), Y0, Y1)

# ---------- IR alici tutucu (kat0 on kenari) ----------
IR_ANG, IR_W, IR_D, IR_H = 40.0, 7.4, 5.8, 10.0     # cipla 3 bacakli alici: TSOP382xx / VS1838B
IR_POS = {'sol': (-14.0, 29.0, -IR_ANG, 5.5), 'orta': (0.0, 27.5, 0.0, 12.5), 'sag': (14.0, 29.0, IR_ANG, 5.5)}   # mercek x, y, aci, tunel boyu
def ir_at(m, k):  # yerel: mercek (0,0), +Y bakis yonu
    x, y, a, _ = IR_POS[k]; return m.rotate((0, 0, -a)).translate((x, y, 0))
def ir_mount():
    """3 IR alici, onlerinde tunel: orta +-18 derece, yanlar ~5..75 derece gorur; boylece yon ayirt edilir."""
    z = Z0+T0; t = 1.2; zb = z+2.4
    base = unary_union([rr(-30, 26, 30, 36, 3), rr(-15, 21, 15, 37, 2)]).difference(unary_union([slot(x, 31, 4, M3) for x in (-25.5, 25.5)]))
    body, cut = [along_z(base, z, zb)], []
    for k, (_, _, _, L) in IR_POS.items():
        body.append(ir_at(cube(-IR_W/2-t, IR_W/2+t, -IR_D, L, z, zb+IR_H), k))
        cut.append(ir_at(cube(-IR_W/2, IR_W/2, -IR_D-6, 0, zb, zb+IR_H+1), k))            # alici arkadan / ustten girer
        cut.append(ir_at(cube(-2, 2, -.5, L+3, zb+1.4, zb+IR_H-1.4), k))                  # tunel
    cut += [along_z(c(sg*25.5, 31, 7.4), zb, zb+20) for sg in (-1, 1)]                     # vida basi boslugu
    return U(body) - U(cut)

# ---------- teker baglantilari (yerel: mil ekseni z) ----------
def d_bore(d=SHAFT_D+.15, f=SHAFT_FLAT+.12):
    return c(0,0,d,24).intersection(box(-9,-9,9,f-d/2))
def coupler(kind):
    """motor tarafi z=0. 16 mm bilezik + teker tarafi; M3 somunlu setuskur milin duz yuzune basar"""
    m = along_z(c(0,0,17,30), 0, 14)
    if kind == 'tt':
        R = 18.0                                                   # 45 derece koni: desteksiz basilir
        m += m3.Manifold.cylinder(R-8.5, 8.5, R, 96).translate((0,0,5)) + along_z(c(0,0,2*R,40), 14.4, 17.5)
        m -= along_z(unary_union([slot(13.6*math.cos(a), 13.6*math.sin(a), 5.6, 3.0, math.degrees(a)) for a in np.arange(math.pi/10, 2*math.pi, math.pi/5)]), 4, 19)
        # yassi uc: donmeyi iletir
        post = c(0,0,TT_W-.1,24).intersection(box(-9,-(TT_T-.08)/2,9,(TT_T-.08)/2))
        m += along_z(post, 17.4, 17.5+14)
        # yarikli bilezik: gobegin disini sarar, plastik kelepce sikar -> egilme yukunu yassi uctan alir
        ro = HUB_D/2+2.0
        cup = c(0,0,2*ro,40).difference(c(0,0,HUB_D,40)).difference(unary_union([bar((0,0),(20*math.cos(a),20*math.sin(a)),2.4) for a in np.arange(6)*math.pi/3]))
        cup = along_z(cup, 17.4, 17.5+HUB_L) - along_z(c(0,0,40,40).difference(c(0,0,2*ro-1.4,40)), 17.5+6, 17.5+10)
        m += cup
        m -= along_z(d_bore(), -1, 15.5)
    else:
        hexa = Polygon([(11.85/2/math.cos(math.pi/6)*math.cos(a), 11.85/2/math.cos(math.pi/6)*math.sin(a)) for a in np.arange(0, 2*math.pi-.01, math.pi/3)])
        m += along_z(hexa, 13.9, 23)
        m -= along_z(d_bore(), -1, 18.5)
        m -= along_z(c(0,0,3.4), 18, 24)
    yf = SHAFT_FLAT-SHAFT_D/2
    m -= along_y(c(0, 5, 3.2), 0, 12) + along_y(c(0, 5, 6.6), 9.7, 22)      # M3x8 bas boslugu
    m -= along_z(c(0, 0, SHAFT_D+.25, 24), -1, 3) + m3.Manifold.cylinder(.8, SHAFT_D/2+.8, SHAFT_D/2, 48)   # yuvarlak giris + pah
    m -= cube(-NUT_W/2, NUT_W/2, yf+1.5, yf+1.5+NUT_T, -1, 5+NUT_C)
    return m

def coupon():
    """once bunu bas: motor delikleri, M3 somun yuvasi"""
    p = rr(-23,-23,23,23,4).difference(unary_union([c(0,0,PILOT,30)]+[c(a*15.5,b*15.5,M3) for a in (-1,1) for b in (-1,1)]))
    m = along_z(p, 0, 3.2)
    return m

# ---------- montaj + disa aktarma ----------
def to_tm(m):
    q = m.to_mesh(); return trimesh.Trimesh(np.array(q.vert_properties)[:, :3], np.array(q.tri_verts), process=True)
FLIP = [(1,0,0),(0,-1,0),(0,0,-1)]
def parts():
    ck = cheek()
    A = {'yanak_sag': ck, 'yanak_sol': mirx(ck), 'kat0': deck0(), 'kat1': deck1(), 'kat2': deck2(), 'sepet': tray(),
         'yuz': face('gulen'), 'kep': hat(), 'goz_sag': eye(1), 'goz_sol': eye(-1), 'anahtar': switch_bracket('kcd4'), 'ir_tutucu': ir_mount()}
    face_up = [(1,0,0),(0,0,1),(0,-1,0)]                # +Y -> yukari
    ry = lambda a: mat(a, [(1,0,0),(0,0,1),(0,-1,0)])   # on yuz yukari
    back = lambda a: mat(a, [(1,0,0),(0,0,-1),(0,1,0)]) # -Y yukari
    P = {'01_yanak_SAG': mat(ck, [(0,0,-1),(1,0,0),(0,-1,0)]),
         '02_yanak_SOL': mat(mirx(ck), [(0,0,1),(1,0,0),(0,1,0)]),
         '03_kat0_motor_IMU': A['kat0'], '04_kat1_PIL': mat(A['kat1'], FLIP), '05_kat2_KARTLAR': mat(A['kat2'], FLIP),
         '06_ilac_sepeti': A['sepet'], '07_yuz': ry(A['yuz']), '08_hemsire_kepi': ry(A['kep']),
         '09_goz_2li': ry(A['goz_sag']+A['goz_sol']), '10a_anahtar_KCD4': back(A['anahtar']), '10b_anahtar_yuvarlak': back(switch_bracket('yuvarlak')),
         '11a_teker_gobegi_SARI_TEKER_2adet': coupler('tt'), '11b_teker_gobegi_HEX12_gerekmez': coupler('hex'), '12_IR_tutucu': A['ir_tutucu'], '00_motor_prova': coupon()}
    return A, P

if __name__ == '__main__':
    A, P = parts(); (OUT/'STL').mkdir(exist_ok=True); tot = 0
    for n, m in P.items():
        t = to_tm(m); t.apply_translation([-t.bounds[:, 0].mean(), -t.bounds[:, 1].mean(), -t.bounds[0, 2]])
        t.export(OUT/'STL'/f'{n}.stl')
        print(f'{n:32s} su_gecirmez={t.is_watertight} parca={t.body_count} boyut={np.round(t.extents,1)} hacim={t.volume/1000:.1f}cm3')
