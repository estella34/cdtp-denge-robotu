import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt, numpy as np
from matplotlib.patches import Polygon, Rectangle, Wedge, Circle
plt.rcParams["font.family"]="Arial"
f,(a,b)=plt.subplots(2,1,figsize=(13,19),gridspec_kw=dict(height_ratios=[1.5,1]))
MAVI,BAKIR="#3566d6","#d58a4e"
def kart(ax,x,y,aci,verici):            # aci: 0 = asagi (-y), arti = saga; x,y kartin on kenari
    r=np.radians(aci); d=np.array([np.sin(r),-np.cos(r)]); n=np.array([np.cos(r),np.sin(r)]); o=np.array([x,y])
    if not verici: d=-d; d=np.array([np.sin(r),np.cos(r)]); n=np.array([np.cos(r),-np.sin(r)])
    yon=np.degrees(np.arctan2(d[1],d[0]))
    if verici: ax.add_patch(Wedge(o+d*.3,5.2,yon-20,yon+20,color="#ffd84d",alpha=.33,zorder=1))
    else: ax.add_patch(Wedge(o+d*.3,4.2,yon-20,yon+20,color="#7fb2ff",alpha=.28,zorder=1))
    ax.add_patch(Polygon([o+n*.7,o-n*.7,o-n*.7-d*3.2,o+n*.7-d*3.2],fc=MAVI,ec="k",zorder=5))
    for s,c in ((.36,"white"),(-.36,"black")):
        p=o+n*s
        ax.add_patch(Polygon([p+n*.24,p-n*.24,p-n*.24+d*.75,p+n*.24+d*.75],fc=c,ec="k",lw=1.4,zorder=6))
        if c=="white" and not verici:
            q=p+d*.15; ax.add_patch(Polygon([q+n*.33,q-n*.33,q-n*.33+d*.7,q+n*.33+d*.7],fc="#c62828",ec="k",zorder=7))
    return o-d*1.7
def yaz(ax,x,y,s,**k): ax.text(x,y,s,**{**dict(ha="center",va="center",fontsize=14,zorder=9),**k})
def ok(ax,s,p,q,c="#b71c1c",ha="center"): ax.annotate(s,p,q,fontsize=13,ha=ha,va="center",color=c,weight="bold",arrowprops=dict(arrowstyle="->",color=c,lw=2),zorder=10)
# USTTEN
a.set_xlim(-14,14); a.set_ylim(-19,9.5); a.set_aspect("equal"); a.axis("off")
yaz(a,0,9,"1) ÜSTTEN BAKIŞ",fontsize=20,weight="bold")
a.add_patch(Wedge((0,0),6.6,180,360,fc="#efe3d6",ec="none",zorder=0)); a.add_patch(Wedge((0,0),6.6,180,360,width=.4,fc=BAKIR,ec="k",zorder=3))
a.add_patch(Rectangle((-4,5.2),8,.5,fc="#555")); yaz(a,0,6.2,"ArUco panosu")
yaz(a,0,7.5,"ŞARJ İSTASYONU",fontsize=17,weight="bold",color="#6b3d12")
for x,y,g,s in ((0,-4.3,0,"ORTA"),(-3.7,-2.0,-40,"SOL"),(3.7,-2.0,40,"SAĞ")):
    m=kart(a,x,y,g,True); yaz(a,*m,s,color="white",fontsize=11,weight="bold",rotation={0:90,-40:50,40:-50}[g])
yaz(a,-9.6,-1.6,"40° yana",fontsize=15,weight="bold"); yaz(a,9.6,-1.6,"40° yana",fontsize=15,weight="bold"); yaz(a,3.8,-8.3,"dümdüz",fontsize=15,weight="bold")
ok(a,"ŞEFFAF LED: ışık saçar",(4.75,-2.6),(9.3,2.2)); ok(a,"Bakır",(-6.4,-.8),(-9.5,1.8),"#8a4b12")
# robot
a.add_patch(Rectangle((-7.2,-18.6),14.4,5.0,fc="#eadfd8",ec="k",zorder=0))
for x in (-9.6,7.4): a.add_patch(Rectangle((x,-18.6),2.2,5.6,fc="#333",zorder=2))
a.add_patch(Rectangle((-2,-12.0),4,.35,fc=BAKIR,ec="k",zorder=6)); a.add_patch(Rectangle((-1.6,-13.6),3.2,1.6,fc="#cbb",ec="k",zorder=4))
for x,g,s in ((-4.1,-40,"SOL"),(4.1,40,"SAĞ")):
    m=kart(a,x,-13.7,g,False); yaz(a,*m,s,color="white",fontsize=11,weight="bold",rotation=-50 if g<0 else 50)
yaz(a,0,-15.2,"orta boş",fontsize=13); yaz(a,0,-17.6,"ROBOT (önü yukarıda)",fontsize=17,weight="bold",color="#6b3d12")
ok(a,"SİYAH LED: ışığı görür",(4.25,-12.75),(10,-9.6)); ok(a,"ŞEFFAF LED:\nbantla kapat",(-4.3,-12.85),(-10.4,-10.4))
ok(a,"Bakır en önde",(0,-11.65),(-3.6,-9.6),"#8a4b12")
# YANDAN
b.set_xlim(-14,14); b.set_ylim(-2,14.5); b.set_aspect("equal"); b.axis("off")
yaz(b,0,14,"2) YANDAN BAKIŞ (robot tam yanaşmış)",fontsize=20,weight="bold")
b.plot([-14,14],[0,0],"k",lw=3)
b.add_patch(Rectangle((-9,3.2),6.6,8.5,fc="#eadfd8",ec="k")); b.add_patch(Circle((-5.7,3.25),3.25,fc="#444",ec="k",zorder=2)); yaz(b,-6,10,"ROBOT",fontsize=16,weight="bold")
b.add_patch(Rectangle((-2.4,.9),1.7,4.4,fc="#cbb",ec="k",zorder=3))
b.add_patch(Rectangle((.0,.4),.35,5,fc="#b99",ec="k")); b.add_patch(Rectangle((.35,.0),8,.5,fc="#b99",ec="k"))
for y,s in ((3.25,"+"),(.85,"−")):
    b.add_patch(Rectangle((-.35,y),.35,2,fc=BAKIR,ec="k",zorder=5)); b.add_patch(Rectangle((-.7,y+.5),.35,1,fc="#a85a1f",ec="k",zorder=5)); yaz(b,1.0,y+1,s,fontsize=20,weight="bold")
b.add_patch(Rectangle((-5.4,6.5),3.2,.25,fc=MAVI,ec="k",zorder=6)); b.add_patch(Rectangle((-2.2,6.4),.8,.5,fc="k",zorder=6))
b.add_patch(Rectangle((2.2,6.5),3.2,.25,fc=MAVI,ec="k",zorder=6)); b.add_patch(Rectangle((1.4,6.4),.8,.5,fc="w",ec="k",zorder=6)); b.add_patch(Rectangle((2.6,.5),2.4,6,fc="#efe3d6",ec="k"))
b.add_patch(Rectangle((8,0),.4,12,fc="#555")); yaz(b,9.9,11,"ArUco\npanosu"); yaz(b,4,9.4,"İSTASYON",fontsize=16,weight="bold")
b.plot([-13,12.5],[6.65,6.65],"--",color="#b71c1c",lw=2,zorder=4); yaz(b,11,7.4,"IR'lar aynı yükseklikte",color="#b71c1c",weight="bold",fontsize=13)
b.annotate("",(-12,0),(-12,6.65),arrowprops=dict(arrowstyle="<->",lw=2)); yaz(b,-13,3.2,"6-7\ncm",fontsize=14,weight="bold")
ok(b,"Bakırlar birbirine değer,\nIR'lar değmez",(-.35,5.3),(-.2,8.6),"#8a4b12")
f.tight_layout(); f.savefig("IR_YERLESIM.png",dpi=95,facecolor="white")
