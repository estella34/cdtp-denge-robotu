# ÇDTP robot - tam baglanti semasi (pil, anahtar, LM2596, ESP32, 2x A4988, 2 motor, kondansator, MPU6050, 3 IR)
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Circle, Rectangle
OUT = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..', 'tam_baglanti_semasi.png')
fig, ax = plt.subplots(figsize=(26, 19)); ax.set_xlim(0, 262); ax.set_ylim(-42, 176); ax.axis('off')
C = dict(v33='#ff6f00', gnd='#111111', v12='#e53935', pg='#444444', v5='#e53935')
def box(x0, y0, x1, y1, title, fc, sub=None, tc='white', ts=15):
    ax.add_patch(FancyBboxPatch((x0, y0), x1-x0, y1-y0, boxstyle='round,pad=0.4,rounding_size=1.2', fc=fc, ec='k', lw=2, zorder=3))
    ax.text((x0+x1)/2, (y0+y1)/2+(2 if sub else 0), title, ha='center', va='center', color=tc, fontsize=ts, weight='bold', zorder=5)
    if sub: ax.text((x0+x1)/2, (y0+y1)/2-3, sub, ha='center', va='center', color=tc, fontsize=10, alpha=.85, zorder=5)
def pin(x, y, lab, side, fc='#ffd600', lc='white', fs=10.5, empty=False):
    w, h = 2.6, 2.4
    if side in 'lr': ax.add_patch(Rectangle((x-(w if side == 'l' else 0), y-h/2), w, h, fc='#bdbdbd' if empty else fc, ec='k', lw=1, zorder=4))
    else: ax.add_patch(Rectangle((x-h/2, y-(0 if side == 't' else w)), h, w, fc='#bdbdbd' if empty else fc, ec='k', lw=1, zorder=4))
    off = {'l': (1.2, 0, 'left', 'center'), 'r': (-1.2, 0, 'right', 'center'), 't': (0, -1.4, 'center', 'top'), 'b': (0, 1.4, 'center', 'bottom')}[side]
    ax.text(x+off[0], y+off[1], lab, ha=off[2], va=off[3], color=lc, fontsize=fs, weight='bold', zorder=5)
def w(pts, c, lw=3.2, z=2, ls='-'):
    xs, ys = zip(*pts); ax.plot(xs, ys, color=c, lw=lw, zorder=z, solid_capstyle='round', ls=ls)
def dot(x, y, c): ax.add_patch(Circle((x, y), .9, fc=c, ec='k', lw=.8, zorder=6))
def note(x, y, s, c='#333', fs=10, ha='left', wt='normal'): ax.text(x, y, s, color=c, fontsize=fs, ha=ha, va='center', weight=wt, zorder=7)

ax.text(131, 173, 'ÇDTP robot – tam bağlantı şeması', ha='center', fontsize=24, weight='bold')
# ---------------- raylar
R33, RG = 165, 160
w([(8, R33), (252, R33)], C['v33'], 4); w([(8, RG), (249, RG)], C['gnd'], 4)
note(170, R33+2.2, '3,3 V hattı (yalnız ESP32\'nin 3V3 pininden beslenir)', C['v33'], 12, wt='bold')
note(170, RG-2.4, 'GND hattı (mantık toprağı)', C['gnd'], 12, wt='bold')
# ---------------- IR x3 (FC-51 tipi engel karti)
irs = [('IR SOL', 10, 35), ('IR ORTA', 40, 16), ('IR SAĞ', 70, 34)]
outy = {35: 102, 16: 110, 34: 118}
for name, x0, g in irs:
    box(x0, 140, x0+22, 154, name, '#424242', 'FC-51 · 32×14', ts=13)
    pin(x0+5, 154, 'VCC', 't', lc='k', fs=9); pin(x0+17, 154, 'GND', 't', lc='k', fs=9); pin(x0+11, 140, 'OUT', 'b', lc='k', fs=9)
    ax.texts[-3].set_position((x0+5, 158.6)); ax.texts[-2].set_position((x0+17, 158.6)); ax.texts[-1].set_position((x0+14.8, 136.6))
    w([(x0+5, 156.6), (x0+5, R33)], C['v33']); dot(x0+5, R33, C['v33'])
    w([(x0+17, 156.6), (x0+17, RG)], C['gnd']); dot(x0+17, RG, C['gnd'])
    w([(x0+11, 137.4), (x0+11, outy[g]), (92.4, outy[g])], '#8e24aa')
note(8, 90, 'IR kartlarının VCC\'si 3V3\'e (5 V DEĞİL):\nböylece OUT en çok 3,3 V verir,\nESP32 zarar görmez.\nOUT: önünde engel varsa 0 V (LOW).', '#8e24aa', 10.5)
# ---------------- ESP32
box(95, 40, 130, 130, 'ESP32', '#2b2b2b', 'DevKit (USB alttan)', ts=22)
pin(103, 130, '3V3', 't'); pin(122, 130, 'GND', 't')
for g, y in ((34, 118), (16, 110), (35, 102)): pin(95, y, f'GPIO{g}', 'l')
for g, y in ((21, 122), (22, 116), (26, 100), (27, 94), (32, 62), (33, 56)): pin(130, y, f'GPIO{g}', 'r')
pin(103, 40, 'VIN', 'b'); pin(122, 40, 'GND', 'b')
w([(103, 132.6), (103, R33)], C['v33']); dot(103, R33, C['v33'])
w([(122, 132.6), (122, RG)], C['gnd']); dot(122, RG, C['gnd'])
# ---------------- MPU6050
box(150, 125, 182, 151, 'GYRO', '#1a3a8f', 'MPU6050', ts=16)
for lab, y in (('VCC', 146), ('GND', 140.5), ('SDA', 135), ('SCL', 129.5)): pin(150, y, lab, 'l', fs=10)
w([(148, R33), (148, 146), (147.4, 146)], C['v33']); dot(148, R33, C['v33'])
w([(145, RG), (145, 140.5), (147.4, 140.5)], C['gnd']); dot(145, RG, C['gnd'])
w([(132.6, 122), (140, 122), (140, 135), (147.4, 135)], '#43a047')
w([(132.6, 116), (143, 116), (143, 129.5), (147.4, 129.5)], '#00897b')
# ---------------- surucu + motor
RB, GB, V3X, GX = 236, 243, 252, 248     # 12V hatti, guc GND, 3V3 inis, mantik GND inis
def driver(top, name, st_gpio, dir_gpio, gy_st, gy_dir, xr_st, xr_dir):
    y = [top-4-i*5.5 for i in range(8)]
    box(160, y[-1]-4, 190, top, '', '#1e6b40')
    ax.text(175, top+3, name, ha='center', fontsize=15, weight='bold')
    ax.text(175, (y[3]+y[4])/2, 'A4988', ha='center', va='center', color='white', fontsize=13, weight='bold', alpha=.9, zorder=5)
    for i, lab in enumerate(['EN', 'MS1', 'MS2', 'MS3', 'RST', 'SLP', 'STEP', 'DIR']):
        pin(160, y[i], lab, 'l', empty=i < 4, fs=10)
        if i < 4: note(156.6, y[i], 'boş', '#9e9e9e', 9, 'right')
    for i, lab in enumerate(['VMOT', 'GND', '2B', '2A', '1A', '1B', 'VDD', 'GND']): pin(190, y[i], lab, 'r', fs=10)
    w([(157.4, y[4]), (155, y[4]), (155, y[5]), (157.4, y[5])], '#7e57c2', 2.6); note(154, (y[4]+y[5])/2, 'köprü', '#7e57c2', 10, 'right', 'bold')
    w([(132.6, gy_st), (xr_st, gy_st), (xr_st, y[6]), (157.4, y[6])], '#fbc02d')
    w([(132.6, gy_dir), (xr_dir, gy_dir), (xr_dir, y[7]), (157.4, y[7])], '#fb8c00')
    note(xr_st+1, y[6]+1.6, f'STEP', '#b28704', 9); note(xr_dir+1, y[7]-1.8, f'DIR', '#e65100', 9)
    # guc
    w([(192.6, y[0]), (RB, y[0])], C['v12'], 4.5); dot(RB, y[0], C['v12'])
    w([(192.6, y[1]), (GB, y[1])], C['pg'], 4.5); dot(GB, y[1], C['pg'])
    cx = 202; w([(cx, y[0]), (cx, y[0]-1.9)], 'k', 2); w([(cx, y[1]), (cx, y[1]+1.9)], 'k', 2)
    ax.plot([cx-2.2, cx+2.2], [y[0]-1.9]*2, 'k', lw=3, zorder=6); ax.plot([cx-2.2, cx+2.2], [y[1]+1.9]*2, 'k', lw=3, zorder=6)
    dot(cx, y[0], C['v12']); dot(cx, y[1], C['pg'])
    note(cx-1, y[0]+2.6, 'C: 100 µF 50 V', '#000', 9)
    # motor
    mc = (220, (y[2]+y[5])/2)
    ax.add_patch(Circle(mc, 8.4, fc='#616161', ec='k', lw=2, zorder=3))
    ax.text(mc[0], mc[1]+1.6, 'MOTOR', ha='center', va='center', color='white', fontsize=11, weight='bold', zorder=5)
    ax.text(mc[0], mc[1]-2, '17HS4401', ha='center', va='center', color='white', fontsize=8.5, zorder=5)
    cols = ['#1e88e5', '#e53935', '#212121', '#43a047']
    for i, c in zip(range(2, 6), cols): w([(192.6, y[i]), (211.8, y[i])], c, 2.8)
    note(203, y[2]+1.7, 'bobin B (mavi-kırmızı)', '#555', 8.5, 'center'); note(203, y[5]-1.9, 'bobin A (siyah-yeşil)', '#555', 8.5, 'center')
    # mantik besleme
    w([(192.6, y[6]), (V3X, y[6])], C['v33'], 3); dot(V3X, y[6], C['v33'])
    w([(192.6, y[7]), (GX, y[7])], C['gnd'], 3); dot(GX, y[7], C['gnd'])
    return y
y1 = driver(118, 'SÜRÜCÜ 1 – SAĞ MOTOR', 26, 27, 100, 94, 141, 137)
y2 = driver(64, 'SÜRÜCÜ 2 – SOL MOTOR', 32, 33, 62, 56, 141, 137)
w([(V3X, R33), (V3X, y2[6])], C['v33'], 3); dot(V3X, R33, C['v33'])
w([(GX, RG), (GX, y2[7])], C['gnd'], 3); dot(GX, RG, C['gnd'])
# ---------------- LM2596
box(85, -22, 125, 2, 'LM2596', '#0d47a1', 'regülatör 12 V → 5,0 V', ts=16)
pin(103, 2, 'OUT+', 't', lc='white', fs=9); pin(122, 2, 'OUT−', 't', lc='white', fs=9)
pin(125, -4, 'IN+', 'r', fs=10); pin(125, -14, 'IN−', 'r', fs=10)
w([(103, 37.4), (103, 25)], C['v5'], 3.2); w([(103, 17), (103, 4.6)], C['v5'], 3.2)
ax.add_patch(Rectangle((100.6, 17), 4.8, 8, fc='white', ec=C['v5'], lw=2, ls='--', zorder=4))
note(99, 21, '5,0 V\nUSB ile program\nyüklerken bu\nkabloyu çıkar', C['v5'], 10, 'right', 'bold')
w([(122, 37.4), (122, 4.6)], C['gnd'], 3.2)
note(105, -27, 'ÖNCE pile bağla, vidasını çevirip çıkışı 5,0 V yap, SONRA ESP32\'ye bağla!', C['v5'], 11, 'center', 'bold')
# ---------------- pil + anahtar
box(200, -36, 230, -18, 'BATARYA', '#1565c0', '3S Li-ion · 9–12,6 V', ts=15)
pin(230, -23, '+', 'r', lc='white', fs=14); pin(200, -31, '−', 'l', lc='white', fs=14)
w([(232.6, -23), (RB, -23), (RB, -15)], C['v12'], 4.5)
ax.plot([RB, RB+3.8], [-15, -7.5], 'k', lw=3.5, zorder=6); dot(RB, -15, 'k'); dot(RB, -7, 'k')
note(RB-2, -11, 'ana anahtar', 'k', 11, 'right', 'bold')
w([(RB, -7), (RB, y1[0])], C['v12'], 4.5)
w([(127.6, -4), (RB, -4)], C['v12'], 4); dot(RB, -4, C['v12'])
w([(197.4, -31), (192, -31)], C['pg'], 4.5); dot(192, -31, C['pg'])
w([(192, -31), (192, -14), (127.6, -14)], C['pg'], 4)
w([(192, -31), (192, -39), (GB, -39), (GB, y1[1])], C['pg'], 4.5)
ax.text(RB-1.3, 12, '12 V hattı', color=C['v12'], fontsize=11, weight='bold', rotation=90, ha='right', va='center')
ax.text(GB+.8, 12, 'güç GND (pil −)', color=C['pg'], fontsize=10, weight='bold', rotation=90, ha='left', va='center')
# ---------------- notlar
ax.add_patch(FancyBboxPatch((2, -41), 72, 37, boxstyle='round,pad=0.6', fc='#fff8e1', ec='#f9a825', lw=1.5, zorder=1))
ax.text(4, -6, 'Okuma kuralları', fontsize=12.5, weight='bold', va='top')
ax.text(4, -10.5, '• Yalnız NOKTA olan yerler bağlı; kesişen\n   çizgiler bağlı değil.\n'
                  '• Kalın kırmızı = 12 V, kalın gri = pilin eksisi.\n'
                  '• 12 V hattı ESP32\'nin hiçbir pinine gitmez.\n'
                  '• Sürücüdeki iki GND kart içinde birbirine\n   bağlı; LM2596\'nın IN− ve OUT−\'u da öyle.\n'
                  '   Bu yüzden tüm GND\'ler ortaktır.\n'
                  '• C (kondansatör): uzun bacak VMOT\'a,\n   gövdedeki çizgili bacak GND\'ye.\n• Pil en son takılır, ilk çıkarılır.', fontsize=10.5, va='top', linespacing=1.35)
plt.savefig(OUT, dpi=85, bbox_inches='tight'); print('ok', OUT)
