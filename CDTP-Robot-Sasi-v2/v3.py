"""CDTP sasi v3 ekleri: basilan jant (sari tekerin lastigi takilir), motor besigi, elli ilac sepeti, pil kapagi.
Calistir:  python v3.py      ->  STL_v3/ + TABLA_256x256/Tabla3_v3 + cakisma kontrolu
v2 parcalarina dokunmaz; olculer robot.py'den gelir. Eksenler robot.py ile ayni (X mil, +Y on, Z yukari).
"""
import itertools, sys
from robot import *
from shapely import affinity

# ---------- v3 olculeri (olcunce burayi duzelt) ----------
FLANS = 3.0                 # motor ile yanak arasina giren besik kulagi; motor bu kadar ice kayar -> M3x10 vida
RIM_D, SEAT_W = 50.0, 25.0  # kullanici olctu: sari jant O50, lastik 25 mm genis (ic yuzu girintili)
LIP = 1.2                   # lastigi yanlardan tutan kenar
RIM_W = SEAT_W+2*LIP+.4
RIB_N, RIB_H = 30, .6       # boyuna kaburgalar: lastik gomulur, kaymaz (taban O50-2*RIB_H, tepe O50)
TIRE_D = 65.0
WGAP = 2.0                  # yanak dis yuzu ile jant arasi (kullanici: ~2 mm)
WX0 = HI+T+WGAP             # jantin ic yuzu (x)
MX = HI-FLANS               # motor on yuzu (x)
SHAFT_TIP = MX+SHAFT_L
G = 21.3                    # besik ic yari genisligi (motor 21.15): sikica oturur

# ---------- 1) jant: mil dogrudan girer, 45 derece vida disaridan sikilir ----------
def rim():
    """yerel: mil ekseni z, z=0 yanaga bakan yuz. Disk yanak tarafinda, kabin agzi disa acik -> vida disaridan sikilir."""
    R = RIM_D/2; ri = R-RIB_H-2.2
    def rib(a):   # lastigin ic yuzune gomulen boyuna kaburga
        pts = [(R-RIB_H-.3, -.7), (R, -.45), (R, .45), (R-RIB_H-.3, .7)]
        return Polygon([(u*math.cos(a)-v*math.sin(a), u*math.sin(a)+v*math.cos(a)) for u, v in pts])
    seat = unary_union([c(0,0,RIM_D-2*RIB_H,96)] + [rib(a) for a in np.arange(RIB_N)*2*math.pi/RIB_N])
    ring = along_z(seat.difference(c(0,0,2*ri,64)), 0, RIM_W)
    lip0 = along_z(c(0,0,RIM_D+2*LIP,64).difference(c(0,0,2*ri,64)), 0, LIP)
    lip1 = m3.Manifold.cylinder(LIP+.01, R, R+LIP, 128).translate((0,0,RIM_W-LIP)) - along_z(c(0,0,2*ri,64), RIM_W-LIP-1, RIM_W+1)
    disk = c(0,0,2*ri+.5,64).difference(c(0,0,16,48))
    disk = disk.difference(unary_union([Point(16.5*math.cos(a), 16.5*math.sin(a)).buffer(4.6, quad_segs=12) for a in np.arange(5)*2*math.pi/5+math.pi/2]))
    m = U([ring, lip0, lip1, along_z(disk, 0, 3.2), along_z(c(0,0,18,48), 0, 20)])
    # kaburgalar: disk ile gobek arasi
    for a in np.arange(5)*2*math.pi/5+math.pi/2+math.pi/5:
        m += along_z(bar((7.5*math.cos(a), 7.5*math.sin(a)), ((ri-.3)*math.cos(a), (ri-.3)*math.sin(a)), 2.4), 0, 8)
    dep = SHAFT_TIP-WX0                                                             # dipli delik: mil ucu dibe dayaninca iki teker esit (kullanici)
    m -= along_z(c(0, 0, SHAFT_D+.15, 40), -1, dep)                                    # mil yuvarlak, silikon/yapistiriciyla sabitlenir
    for a in np.arange(3)*2*math.pi/3:                                                # 3 yapistirici olugu: tutunur, fazlasi tasar
        m -= along_z(c((SHAFT_D/2)*math.cos(a), (SHAFT_D/2)*math.sin(a), 1.4, 12), -1, dep)
    m -= along_z(c(0, 0, 1.6, 12), dep-.1, 21)                                         # hava/yapistirici tahliye deligi (disari acilir)
    m -= m3.Manifold.cylinder(1.0, SHAFT_D/2+1.0, SHAFT_D/2, 48).translate((0,0,-.01))      # giris pahi
    return m

# ---------- 2) motor besigi ----------
def cradle():
    zb = -G-2.4
    clip = c(0,0,61,90)                                       # y-z: hangi aciyla yatarsa yatsin yere degmez (r<teker)
    base = along_x(box(-G-2.4, zb, G+2.4, -G).intersection(clip), -HI+.05, HI-.05)
    win = [rr(-38, -10, -20, 10, 4), rr(20, -10, 38, 10, 4), rr(-15, -11, 15, 11, 4)]        # konnektor + hafiflik
    base -= along_z(unary_union(win), zb-1, -G+1)
    walls = []
    for sy in (-1, 1):
        a, b = sorted((sy*G, sy*(G+2.4)))
        prof = box(18, zb+.1, 37, 0).difference(rr(22, -15, 33, -5, 3))                     # konnektor icin ic kisim bos
        for sx in (-1, 1):
            p = prof if sx > 0 else scale(prof, -1, 1, origin=(0, 0))
            walls.append(along_y(p, a, b))
    ears = []
    for s in (1, -1):
        p = box(-21.15, zb+.1, 21.15, 21.2)
        tear = unary_union([c(0, 0, PILOT+.6, 40), box(-(PILOT/2+.3), 0, PILOT/2+.3, 40)])       # ustu acik U: alttan itilince mil ve motor cikintisi gecer
        holes = [c(sy*MOTOR_PITCH/2, sz*MOTOR_PITCH/2, M3) for sy in (-1,1) for sz in (-1,1)]
        light = [Polygon([(-11, zb+3), (11, zb+3), (8, -14.5), (-8, -14.5)]).buffer(-.5)]
        p = p.difference(unary_union([tear, *holes, *light]))
        e = along_x(p, MX, HI-.05)
        ears.append(e if s > 0 else mirx(e))
    return U([base, *walls, *ears]) ^ along_x(c(0, 0, 61, 90), -HI-1, HI+1)          # hepsi r<30.5: yere degmez

# ---------- 3) elli ilac sepeti (kat1 ustu, pilin eski yeri) ----------
BXI, BYB, BYF = 40.0, 42.0, 86.0     # ic olcu: x +-40, y 42 .. 86  -> 80 x 44 mm, robotun ONUNDE
ZF = Z1                                # tepsi tabaninin alti = kat1'in yeri (kat1 takilmiyor)
OX0 = HI+T+.3; OX1 = OX0+3.2         # dis kolun yanaga dayanan plakasi (teker z<33'te, burasi bos)
FT = 2.4                               # taban kalinligi
SH_Y = YF+.2+FACE_T+.05                # yuzun on yuzu: omuz plakasi buraya dayanir
def hand(s):
    """yandan bakinca: yan duvarin ust kenarini kavrayan el (y-z). s=+1 sag."""
    zb = ZF+FT
    P = [scale(Point(64.0, zb+7.6).buffer(1, quad_segs=16), 6.0, 4.6)]                        # avuc
    for y in (60.5, 63.5, 66.5): P.append(LineString([(y, zb+6), (y+.4, zb+1.4)]).buffer(1.25, quad_segs=8))   # asagi sarkan parmaklar
    P.append(LineString([(68.5, zb+8.5), (72.5, zb+5.5)]).buffer(1.4, quad_segs=8))         # basparmak one
    return unary_union(P)
def side_arm():
    """y-z: tepsi kulagindan yanagin disinda geriye-yukari, kat2 on vidasina. ~51 derece: desteksiz."""
    zb = ZF+FT; y2, z2 = SY[2][0], SZ[2]
    a = unary_union([LineString([(SH_Y+7.5, zb-1.0), (y2, z2)]).buffer(3.8, quad_segs=10), Point(y2, z2).buffer(5.5, quad_segs=16),
                     box(SH_Y+.5, ZF, SH_Y+13, zb)])
    a = a.intersection(box(-99, ZF, 99, 999))
    return a.difference(Point(y2, z2).buffer(M3/2, quad_segs=12))
def arm_yz():
    zb = ZF+FT
    a = LineString([(63.0, zb+10.5), (SH_Y+3.2, Z2-2.0)]).buffer(3.0, quad_segs=10)          # kol: avuctan omuza
    return a.intersection(box(SH_Y, -99, 199, 999))
def basket():
    w = 1.8; zb = ZF+FT; yb0 = SH_Y                                                     # arka duvar yuzun onunde
    fl = rr(-BXI-w, SH_Y, BXI+w, BYF+w, 3)                                             # tepsi yalniz yuzun 2 alt vidasina asili (kullanici)
    light = [rr(x-6.5, 48, x+6.5, 80, 3) for x in (-26, -9, 9, 26)]
    m = along_z(fl.difference(unary_union(light)), ZF, zb)
    side = box(yb0, ZF, BYF+w, zb+10).difference(unary_union([rr(y-7, zb+3, y+7, zb+7.5, 2) for y in (49, 78)]))
    for s in (-1, 1):
        x0, x1 = sorted((s*BXI, s*(BXI+w)))
        m += along_x(side, x0, x1)
        h0, h1 = sorted((s*(BXI+w-.05), s*(BXI+w+1.4)))
        m += along_x(hand(s), h0, h1)                                                     # el kabartmasi (yan dis yuz)
        a0, a1 = sorted((s*(BXI+.2), s*(BXI+w+2.0)))
        m += along_x(arm_yz(), a0, a1)                                                     # kol
        gus = Polygon([(SH_Y, Z2+1.5), (SH_Y, Z2-8.6), (SH_Y+14, Z2-22.6), (SH_Y+14, Z2+1.5)]).intersection(unary_union([arm_yz(), box(SH_Y, Z2-8.6, SH_Y+FT, Z2+1.5)]).convex_hull)
        m += along_x(gus, a0, a1)                                                          # omuz-kol arasi 45 derece dolgu: desteksiz basilir
        # omuz plakasi: yuzun alt kosesindeki vidaya (CHIN_X, CHIN_Z) baglanir; alt kenari 45 derece -> desteksiz
        sh = Polygon([(BXI+w+2.0, Z2-8.6), (BXI+w+2.0, Z2+1.5), (CHIN_X-5.5, Z2+1.5), (CHIN_X-5.5, Z2-3.0), (BXI+.2, Z2-8.6)])
        sh = sh.difference(c(CHIN_X, CHIN_Z, M3))
        sh = sh if s > 0 else scale(sh, -1, 1, origin=(0, 0))
        m += along_y(sh, SH_Y, SH_Y+FT)
    back = box(-BXI-w, ZF, BXI+w, zb+6)
    m += along_y(back, yb0, BYB)
    front = box(-BXI-w, ZF, BXI+w, zb+8).difference(unary_union([rr(-3, zb+1.5, 3, zb+6.5, 1), rr(-6.5, zb+1.0+1.5+.5, 6.5, zb+6.5-2.0, 1)]))   # arti isareti
    m += along_y(front, BYF, BYF+w)
    return m

# ---------- 5) IR yer kilavuzu (FC-51 tipi engel karti 32x14, bantla kat0'a) ----------
FC_L, FC_W, FC_OV = 32.0, 14.0, 6.5          # kart boyu/eni, kat0 on kenarindan tasma (LED'ler disarda)
FC_POS = {'orta': (0.0, YF+FC_OV, 0.0), 'sag': (36.5, YF+1.0, 40.0), 'sol': (-36.5, YF+1.0, -40.0)}   # kartin on-orta noktasi, saga aci
def fc_at(poly, k):
    x, y, a = FC_POS[k]; return affinity.translate(affinity.rotate(poly, -a, origin=(0, 0)), x, y)
def ir_guide():
    """kart yalniz sagdan-soldan raylarla ve arkadan alcak bir dayanakla konumlanir; gecme yok, ustten konur."""
    z0 = Z0+T0; tb = 1.2; R = 1.6; g = .3; hw = FC_W/2+g
    base, rails = [], []
    for k in FC_POS:
        L = FC_L+g
        for sx in (-1, 1):
            rails.append(fc_at(box(sx*hw, -L, sx*(hw+R), -FC_OV-1 if k == 'orta' else -3), k))   # yan raylar
        base.append(fc_at(box(-hw-R, -L-1.6, hw+R, -L), k))                                     # arka dayanak
        base.append(fc_at(box(-hw-R, -L, hw+R, -L+5), k)); base.append(fc_at(box(-hw-R, -L+14, hw+R, -L+19), k))   # kartin oturdugu 2 bant
    pl = unary_union(base+rails)
    bar = LineString([fc_at(Point(0, -FC_L+2.5), 'sol').coords[0], fc_at(Point(0, -FC_L+2.5), 'orta').coords[0], fc_at(Point(0, -FC_L+2.5), 'sag').coords[0]]).buffer(2.5)
    pl = unary_union([pl, bar]).intersection(box(-HW+1, YB, HW-1, YF))                   # yalniz kat0 ustunde
    m = along_z(pl, z0, z0+tb)
    m += along_z(unary_union(rails).intersection(box(-HW, YB, HW, YF)), z0, z0+tb+4.0)
    m += along_z(unary_union([b for b in base[0::3]]).intersection(box(-HW, YB, HW, YF)), z0, z0+tb+1.0)
    return m

# ---------- 4) pil kapagi (ust sepet) ----------
def lid(battery_up=0.5):
    w = 1.6; ztop = Z3+TH; zp = ztop+battery_up+2.0
    outer = box(-TX-w, TYB-w, TX+w, TYF+w)
    m = along_z(outer.difference(box(-TX, TYB, TX, TYF)), ztop, zp+.01)                     # duvarin ustune oturan cerceve
    sk = outer.buffer(.25+1.8, join_style=2).difference(outer.buffer(.25, join_style=2))
    sk = sk.difference(unary_union([box(TX-1, 24.5, 99, 99), box(-99, 24.5, -TX+1, 99),        # on yuz vidasi kulaklari
                                    box(-99, TYF, -40.5, 99), box(40.5, TYF, 99, 99),
                                    box(9.5, -99, 22.5, TYB), box(-22.5, -99, -9.5, TYB)]))    # anahtar kulaklari
    m += along_z(sk, ztop-6, zp+2.0)
    pl = outer.buffer(2.05, join_style=2)
    vents = [slot(x, y, 15, 4.2) for x in (-28, -10, 10, 28) for y in (-22, -14, 20, 28)]
    vents += [rr(-4, -6, 4, 10, 1.5), rr(-11, -2, 11, 6, 1.5)]                                # artı isareti
    m += along_z(pl.difference(unary_union(vents)), zp, zp+2.0)
    return m

def parts3():
    A = {'jant_sag': mat(rim(), [(0,1,0),(0,0,1),(1,0,0)], (WX0, 0, 0)), 'besik': cradle(), 'sepet_eller': basket()}
    A['jant_sol'] = mirx(A['jant_sag'])
    P = {'13_jant_LASTIK_ICIN_2adet': rim(), '14_motor_besigi': cradle(), '15_ilac_sepeti_eller': basket(), '18_IR_kilavuzu': ir_guide()}
    A['ir_kilavuzu'] = ir_guide()
    return A, P

def mocks3():
    M = {}
    for s, n in ((1, 'sag'), (-1, 'sol')):
        shaft = along_x(c(0, 0, SHAFT_D, 30).intersection(box(-9, -9, 9, SHAFT_FLAT-SHAFT_D/2)), MX, SHAFT_TIP)
        a = cube(MX-MOTOR_L, MX, -21.15, 21.15, -21.15, 21.15) + along_x(c(0, 0, 22, 30), MX-.1, MX+2) + shaft
        M['motor_'+n] = a if s > 0 else mirx(a)
        t = along_x(c(0, 0, TIRE_D, 64).difference(c(0, 0, RIM_D+.2, 64)), WX0+LIP+.2, WX0+RIM_W-LIP-.2)
        M['lastik_'+n] = t if s > 0 else mirx(t)
    M['ilac_kutusu'] = cube(-BXI+.5, BXI-.5, BYB+.5, BYF-.5, ZF+FT+.1, ZF+FT+.1+25)
    for n in FC_POS:                                                                   # FC-51 karti + ustundeki parcalar (~11 mm)
        zk = Z0+T0+1.25
        M['ir_'+n] = along_z(fc_at(box(-FC_W/2, -FC_L, FC_W/2, 0), n), zk, zk+1.6) + along_z(fc_at(box(-FC_W/2+.5, -FC_L+3, FC_W/2-.5, -.5), n), zk+1.6, zk+11)
    return M

if __name__ == '__main__':
    A2, _ = parts()
    A2.pop('ir_tutucu'); A2.pop('kat1')                     # IR'lar bantla dogrudan kat0'a; kat1 takili degil
    A3, P3 = parts3(); M = mocks3()
    al = {**A2, **A3, **M}
    bad = 0
    for (n, a), (k, b) in itertools.combinations(al.items(), 2):
        if not ({n, k} & set(A3) or {n, k} & set(M)): continue
        v = (a ^ b).volume()
        if v > .5: bad += 1; print(f'CAKISMA {n} x {k}: {v:.1f} mm3', np.round((a ^ b).bounding_box(), 1))
    print('cakisma sayisi:', bad)
    pts = np.vstack([to_tm(m).vertices for n, m in al.items() if not n.startswith(('lastik', 'jant'))])
    for t in (0, 15, 30, 45):
        a = math.radians(t)
        z = min((TIRE_D/2 + pts[:, 2]*math.cos(a) + s*pts[:, 1]*math.sin(a)).min() for s in (1, -1))
        print(f'egim {t:2d} derece: govde-zemin boslugu {z:.1f} mm')
    print(f'jant ic yuzu x={WX0:.1f}, mil ucu x={SHAFT_TIP:.1f} -> mil janta {SHAFT_TIP-WX0:.1f} mm girer; yanak-jant boslugu {WGAP} mm')
    od = OUT/'STL_v3'; od.mkdir(exist_ok=True); tot = 0
    for n, m in P3.items():
        t = to_tm(m); t.apply_translation([-t.bounds[:, 0].mean(), -t.bounds[:, 1].mean(), -t.bounds[0, 2]]); t.export(od/f'{n}.stl')
        g = t.volume*1.24e-3*(2 if n.startswith('13') else 1); tot += g
        print(f'{n:28s} su_gecirmez={t.is_watertight} boyut={np.round(t.extents, 1)} ~{g:.0f} g (dolu)')
    print(f'toplam (tam dolu varsayimla, gercek daha az) ~{tot:.0f} g')
    asm = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if asm:
        asm.mkdir(exist_ok=True)
        for f in asm.glob('*.stl'): f.unlink()
        for n, m in al.items(): to_tm(m).export(asm/f'{n}.stl')
