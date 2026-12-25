import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
plt.rcParams["font.family"]="Arial"
f,a=plt.subplots(figsize=(15,15)); a.set_xlim(0,150); a.set_ylim(0,150); a.axis("off")
R,K,Y,G="#d32222","#222222","#e07b00","#1a7f37"
def box(x,y,w,h,t,c="#eef3fa",s=13):
    a.add_patch(FancyBboxPatch((x,y),w,h,boxstyle="round,pad=0,rounding_size=1.2",fc=c,ec="#445",lw=1.5,zorder=3))
    a.text(x+w/2,y+h/2,t,ha="center",va="center",fontsize=s,zorder=4)
def w(p,c): a.plot(*zip(*p),color=c,lw=3,zorder=2,solid_joinstyle="round")
def d(x,y,c): a.plot(x,y,"o",color=c,ms=9,zorder=5)
def t(x,y,s,c="k",z=12,**k): a.text(x,y,s,color=c,fontsize=z,zorder=6,**k)
# ISTASYON
t(3,145,"1) ŞARJ İSTASYONU",z=20,weight="bold")
box(3,113,24,20,"ADAPTÖR\nçıkış 12,6 V")
box(112,127,35,8,"+ BAKIR (3 cm)","#f0b98a"); box(112,111,35,8,"− BAKIR (3 cm)","#f0b98a")
w([(27,131),(112,131)],R); w([(27,115),(112,115)],K)
box(42,88,30,17,"REGÜLATÖR (LM2596)\n12,6 V → 5 V")
w([(36,131),(36,101),(42,101)],R); d(36,131,R)
w([(32,115),(32,92),(42,92)],K); d(32,115,K)
t(41,102,"IN+",R,10,ha="right"); t(41,93,"IN−",K,10,ha="right")
t(73,102,"OUT+ (5 V)",R,10); t(73,93,"OUT−",K,10)
for i,n in enumerate(["SOL","ORTA","SAĞ"]):
    x=93+i*19; box(x,80,16,9,f"IR {n}\nOUT boş","#dbe9ff",11)
    w([(x+4,101),(x+4,89)],R); w([(x+12,92),(x+12,89)],K); d(x+4,101,R); d(x+12,92,K)
    t(x+4,78,"VCC",R,9,ha="center"); t(x+12,78,"GND",K,9,ha="center")
w([(72,101),(135,101)],R); w([(72,92),(143,92)],K)
a.plot([0,150],[73,73],"--",color="#888")
# ROBOT
t(3,67,"2) ROBOT",z=20,weight="bold")
t(27,67.3,"Robot istasyona değince lamba yanar, ayrılınca söner",Y,12)
box(3,48,24,8,"+ BAKIR\n(2 cm)","#f0b98a"); box(3,11,24,8,"− BAKIR\n(2 cm)","#f0b98a")
w([(27,52),(122,52)],R); w([(27,15),(134,15),(134,25)],K)
box(28,27,24,13,"METAL SİNYAL\nLAMBASI 12-24 V","#ffe680",12)
w([(40,52),(40,40)],R); d(40,52,R); t(41.5,45,"lamba +",R,12)
w([(40,27),(40,15)],K); d(40,15,K); t(41.5,20,"lamba −",K,12)
box(54,48.5,18,7,"","#333"); a.add_patch(plt.Rectangle((67.5,48.5),2.4,7,fc="white",zorder=4))
t(63,59,"DİYOT 1N5822",ha="center",weight="bold"); t(68.7,44,"çizgili uç\nPİLE bakar",R,12,ha="center",va="center")
box(100,48.5,16,7,"SİGORTA","#fff3c4",12)
box(122,25,24,31,"PİL\n3S 12,6 V","#d9f2dd",15); t(123,52,"+",R,18,va="center"); t(123,28,"−",K,18,va="center")
d(86,52,R); w([(86,52),(86,40)],R); box(74,27,26,13,"ANA ANAHTAR\nve robotun geri kalanı","#e8e8e8",11); w([(86,27),(86,15)],K); d(86,15,K)
t(86,22.5,"  zaten bağlı, dokunma",K,11)
t(3,4,"Lamba bakır tarafında, diyottan ÖNCE. Diyotun çizgili ucu, sigorta ile anahtar arasındaki kabloya.",z=14,weight="bold")
f.savefig("SARJ_BAGLANTI_SON.png",dpi=110,bbox_inches="tight",facecolor="white")
