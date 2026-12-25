"""Cakisma, zemin boslugu, agirlik ve kutle merkezi kontrolu. python kontrol.py"""
import itertools, math, sys, numpy as np
from robot import *
GX = HI+SHAFT_L-15.5    # gobek parcasinin basladigi x
def cyl(d, x0, x1, y=0, z=0): return along_x(c(y, z, d, 30), x0, x1)
def mocks(pil_kati=1):
    zp, ze = (Z1, Z2) if pil_kati == 1 else (Z2, Z1)
    M = {}
    for s, n in ((1,'sag'),(-1,'sol')):
        a = cube(HI-MOTOR_L, HI, -21.15, 21.15, -21.15, 21.15) + cyl(22, HI-.1, HI+2) + cyl(5, HI, HI+SHAFT_L)
        a += cube(HI-MOTOR_L, HI-MOTOR_L+9, -28, -21, -8, 8)                  # konnektor arkaya baksin
        M['motor_'+n] = a if s > 0 else mirx(a)
        w = cyl(WHEEL_D, GX+17.6+5, GX+17.6+5+WHEEL_W) - cyl(46, 70, GX+17.6+5+21) + cyl(14, GX+17.6, GX+40)
        M['teker_'+n] = w if s > 0 else mirx(w)
    zt = Z0+T0
    M['mpu6050'] = cube(-10.5, 10.5, -7, 9.5, zt+4.05, zt+8)
    M['lm2596'] = cube(-43+7, 7, -33.5, -12, zt+.1, zt+14) if False else cube(17, 38.5, -20, 23, zt+.1, zt+14)
    for s, n in ((-1,'esp32'),(1,'surucu')):
        M['pertinaks_'+n] = cube(s*25.2-25, s*25.2+25, -34, 36, ze+TD+5, ze+TD+6.6)
        M[n] = (cube(-26-14, -26+14, -25, 27, ze+TD+15, ze+TD+20) if n == 'esp32' else
                U([cube(26-8, 26+8, y-10, y+10, ze+TD+15, ze+TD+27) for y in (-14, 16)]))
    M['batarya'] = U([along_x(c(y, zp+TD+10.2, 18.6, 16), -35, 35) for y in (-18.8, 0, 18.8)])
    M['bms'] = cube(-25, 25, -10, 10, zp+TD+20, zp+TD+24)
    M['hcsr04'] = cube(-22.7, 22.7, 34.2-.6, 36.0-.2, 116+DZ, 136+DZ) + U([along_y(c(s*13, 126+DZ, 16, 20), 35.7, 48) for s in (-1,1)])
    M['ilac_kutusu'] = cube(-40, 40, -10, 15, Z3+2.1, Z3+2+55)
    for n in IR_POS: M['ir_'+n] = ir_at(cube(-3, 3, -5.4, -.1, Z0+T0+2.5, Z0+T0+10.5), n)
    yc = YB-3.2-1.6-SWITCH[1]/2-1.6
    M['anahtar_kcd4'] = cube(-15.2, 15.2, yc-12.5, yc+12.5, Z3+8.6, Z3+13) + cube(-14, 14, yc-11, yc+11, Z3-18, Z3+8.6)
    for s, n in ((1,'sag'),(-1,'sol')):
        k = coupler('tt'); k = mat(k, [(0,1,0),(0,0,1),(1,0,0)], (GX, 0, 0)); M['gobek_'+n] = k if s > 0 else mirx(k)
    return M
def kont(al):
    bad = 0
    for (n, a), (k, b) in itertools.combinations(al.items(), 2):
        if n == 'yuz' and k.startswith('goz') or {n, k} & {'goz_sag','goz_sol'} and 'hcsr04' in (n, k): continue  # goz VEYA sensor
        if k.startswith('gobek') and n.startswith(('motor','teker')): continue
        v = (a ^ b).volume()
        if v > .5: bad += 1; print(f'CAKISMA {n} x {k}: {v:.1f} mm3', np.round((a^b).bounding_box(), 1))
    print('  cakisma sayisi:', bad); return bad
W = dict(motor_sag=275, motor_sol=275, teker_sag=38, teker_sol=38, mpu6050=3, lm2596=12, pertinaks_esp32=10, pertinaks_surucu=10, esp32=10,
         surucu=12, batarya=145, bms=10, hcsr04=9, ilac_kutusu=30, anahtar_kcd4=15, ir_sol=1, ir_orta=1, ir_sag=1, gobek_sag=7, gobek_sol=7)
if __name__ == '__main__':
    A, P = parts()
    for kat in (2, 1):
        M = mocks(kat); al = {**A, **M}
        print('pil kat', kat)
        bad = kont(al)
    # cekmece testi: kat one dogru cekilirken bir seye takiliyor mu?
    for load, off in ((['kat1','batarya','bms'], []), (['kat2','pertinaks_esp32','pertinaks_surucu','esp32','surucu'], ['yuz','kep','goz_sag','goz_sol','hcsr04'])):
        mv = U([al[n] for n in load]); rest = U([m for n, m in al.items() if n not in load+off])
        hit = max((mv.translate((0, d, 0)) ^ rest).volume() for d in range(0, 100, 2))
        print(f'{load[0]} one cekme ({"yuz takili" if not off else "yuz sokulu"}): en buyuk carpisma {hit:.2f} mm3')
    pts = np.vstack([to_tm(m).vertices for n, m in al.items() if not n.startswith(('teker',))])
    for t in (0, 10, 30, 45):
        z = min(min((WHEEL_D/2+pts[:,2]*math.cos(a)+s*pts[:,1]*math.sin(a)).min() for s in (1,-1)) for a in [math.radians(t)])
        print(f'egim {t:2d} derece: govde-zemin boslugu {z:.1f} mm')
    print('\npil yeri karsilastirmasi (pil+BMS ile kartlar yer degistirir):')
    for kat in (1, 2):
        M = mocks(kat); rho = 1.24e-3*.85; tot = mz = my = J = 0; pr = 0
        for n, m in {**A, **M}.items():
            if n.startswith(('teker', 'gobek')): continue          # teker govdeyle devrilmez
            t = to_tm(m); g = t.volume*rho if n in A else W[n]; pr += g if n in A else 0
            cm = np.array(m.bounding_box()).reshape(2, 3).mean(0) if n in M else t.center_mass
            e = t.extents if n in M else np.zeros(3)
            tot += g; mz += g*cm[2]; my += g*cm[1]; J += g*(cm[1]**2+cm[2]**2+(e[1]**2+e[2]**2)/12)
        tot += 120; mz += 120*60; my += -120*10; J += 120*(60**2+30**2)
        h = mz/tot; tau = math.sqrt(J/(tot*9810*h)); tq = tot*1e-3*9.81*h*1e-3*math.sin(math.radians(10))*100
        print(f'  pil kat {kat}: govde {tot:.0f} g, agirlik merkezi milin {h:.1f} mm ustu / {my/tot:+.1f} mm one, devrilme zaman sabiti {tau*1000:.0f} ms, 10 derecede devirme momenti {tq:.1f} N.cm')
    print(f'baski (gobekler haric) ~{pr:.0f} g')
