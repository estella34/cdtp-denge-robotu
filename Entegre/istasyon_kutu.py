src=open("ir_yerlesim.py").read()
exec(src[:src.index("# USTTEN")].replace("plt.subplots(2,1,figsize=(13,19),gridspec_kw=dict(height_ratios=[1.5,1]))","plt.subplots(2,1,figsize=(14,20),gridspec_kw=dict(height_ratios=[1.75,1]))"))
E="#8a4b12"; KUTU="#efe3d6"; EKSI="#b9763f"
# 1 USTTEN
a.set_xlim(-14,14); a.set_ylim(-14.5,10.5); a.set_aspect("equal"); a.axis("off")
yaz(a,0,10,"1) ÜSTTEN BAKIŞ",fontsize=21,weight="bold")
a.add_patch(Rectangle((-6,0),12,8.3,fc=KUTU,ec="k",lw=2,zorder=0)); yaz(a,0,7.4,"İSTASYON (kutu ya da kitap)",fontsize=17,weight="bold",color="#6b3d12")
for x,y,g,s in ((0,1.0,0,"ORTA"),(-3.9,1.2,-40,"SOL"),(3.9,1.2,40,"SAĞ")):
    m=kart(a,x,y,g,True); yaz(a,*m,s,color="white",fontsize=12,weight="bold",rotation={0:90,-40:50,40:-50}[g])
yaz(a,0,5.4,"kablolar arkadan çıkar",fontsize=13)
for x,s,c in ((-4.5,"+",BAKIR),(1.5,"−",EKSI)): a.add_patch(Rectangle((x,-.45),3,.45,fc=c,ec="k",zorder=8)); yaz(a,x+1.5,-1.1,s,fontsize=24,weight="bold")
ok(a,"40° sola",(-4.5,.9),(-9.5,3)); ok(a,"40° sağa",(4.5,.9),(9.5,3)); yaz(a,0,-3.3,"dümdüz",color="#b71c1c",weight="bold")
ok(a,"Bakır 3 cm",(-4.4,-.3),(-10,-1.2),E); ok(a,"arası 3 cm",(0,-.25),(9.5,-1.4),E)
a.add_patch(Rectangle((-7.2,-14.2),14.4,4.6,fc="#eadfd8",ec="k",zorder=0))
for x in (-9.6,7.4): a.add_patch(Rectangle((x,-14.2),2.2,5.4,fc="#333"))
for x,s,c in ((-4,"+",BAKIR),(2,"−",EKSI)):
    a.add_patch(Rectangle((x,-7.6),2,.4,fc=c,ec="k",zorder=8)); a.add_patch(Rectangle((x,-9.6),2,2,fc="#ddd",ec="k",zorder=7)); yaz(a,x+1,-8.6,s,fontsize=22,weight="bold")
for x,g,s in ((-5.4,-40,"SOL"),(5.4,40,"SAĞ")):
    m=kart(a,x,-9.9,g,False); yaz(a,*m,s,color="white",fontsize=12,weight="bold",rotation=-50 if g<0 else 50)
yaz(a,0,-12.9,"ROBOT",fontsize=17,weight="bold",color="#6b3d12")
ok(a,"Bakır 2 cm,\narkası sünger",(-3.9,-7.4),(-10.6,-5.6),E); ok(a,"arası 4 cm",(0,-7.9),(0,-5.4),E)
ok(a,"kırmızı: şeffaf LED,\nbantla kapat",(6.3,-9.4),(11,-6.2))
# 2 ONDEN
b.set_xlim(-14,14); b.set_ylim(-2.6,11); b.set_aspect("equal"); b.axis("off")
yaz(b,0,10.6,"2) ÖNDEN BAKIŞ (ikisine de karşıdan bakıyorsun)",fontsize=21,weight="bold")
b.plot([-14,14],[0,0],"k",lw=3); b.plot([-13.7,13.7],[6.5,6.5],"--",color="#b71c1c",lw=2,zorder=1)
yaz(b,0.1,7.6,"LED'ler\naynı\nyükseklikte",fontsize=12,color="#b71c1c",weight="bold")
def led(x,y,c,cc="k"): b.add_patch(Circle((x,y),.26,fc=c,ec=cc,lw=1.5,zorder=7))
b.add_patch(Rectangle((-13,0),11,6.0,fc=KUTU,ec="k",lw=2,zorder=2)); yaz(b,-7.5,8.6,"İSTASYON",fontsize=17,weight="bold",color="#6b3d12")
for x in (-11.4,-7.5,-3.6):
    b.add_patch(Rectangle((x-.7,6.02),1.4,.22,fc=MAVI,ec="k",zorder=6)); led(x-.35,6.5,"k"); led(x+.35,6.5,"w")
for x,s,c in ((-12,"+",BAKIR),(-6,"−",EKSI)): b.add_patch(Rectangle((x,1.5),3,3,fc=c,ec="k",zorder=4)); yaz(b,x+1.5,3,s,fontsize=30,weight="bold")
yaz(b,-7.5,-.9,"+ SOLDA",fontsize=17,weight="bold",color="#b71c1c")
b.add_patch(Rectangle((3,.8),9,8.6,fc="#eadfd8",ec="k",zorder=0))
for x in (1.7,12): b.add_patch(Rectangle((x,0),1.3,6.2,fc="#333",zorder=2))
yaz(b,7.5,8.6,"ROBOT",fontsize=17,weight="bold",color="#6b3d12")
for x in (3.9,11.1):
    b.add_patch(Rectangle((x-.7,6.02),1.4,.22,fc=MAVI,ec="k",zorder=6)); led(x-.35,6.5,"k"); led(x+.35,6.5,"#c62828")
for x,s,c in ((3.5,"−",EKSI),(9.5,"+",BAKIR)): b.add_patch(Rectangle((x,1.5),2,3,fc=c,ec="k",zorder=4)); yaz(b,x+1,3,s,fontsize=30,weight="bold")
yaz(b,7.5,-.9,"+ SAĞDA",fontsize=17,weight="bold",color="#b71c1c")
yaz(b,0,-2.1,"Robot dönüp istasyona bakınca + ile + karşı karşıya gelir.",fontsize=15)
f.tight_layout(); f.savefig("ISTASYON_KUTU.png",dpi=90,facecolor="white")
