import math,os,sys
from PIL import Image,ImageDraw,ImageFont
S=os.path.dirname(os.path.abspath(__file__)); A='/System/Library/Fonts/Supplemental/Arial Bold.ttf'
F=lambda b: ImageFont.truetype(A,b); W,H,B,G=1000,1100,96,14; KY=(28,24,22)
P=[('a','1  İstasyon',[('ArUco no 20',(690,215),(684,240),[(500,300)]),('IR verici (2 tane)',(685,385),(740,430),[(580,556)]),('Mıknatıs',(18,470),(110,512),[(343,646)]),
     ('Yaylı pim: elektrik buradan',(255,905),(440,900),[(439,664),(516,650)]),('V kenar: robotu ortalar',(560,985),(790,980),[(806,752)])]),
   ('b','2  Robotun önü',[('ArUco',(760,150),(752,172),[(624,178)]),('İlaç sepeti',(790,585),(850,630),[(756,672)]),('IR alıcı (2 tane)',(728,715),(722,742),[(655,765)]),
     ('Bakır şerit: artı ve eksi',(395,1030),(560,1024),[(467,892),(604,882)]),('Mıknatıs',(815,985),(870,980),[(676,852)])]),
   ('c','3  Yanaştı, şarj oluyor',[('Şarj ışığı',(120,205),(215,250),[(412,382)]),('Anahtar',(20,300),(110,344),[(252,402)]),('ArUco',(22,905),(100,900),[(272,742)]),
     ('İstasyon',(838,545),(885,592),[(768,686)]),('Sepet üstte kalır',(690,215),(790,260),[(662,590)])])]
im=Image.new('RGB',(3*W+2*G,H+B),'white')
for i,(k,bas,et) in enumerate(P):
    r=Image.open(f'{S}/cikti/{k}.png').convert('RGB'); kat=Image.new('L',(W,H),0); d=ImageDraw.Draw(r)
    for y,(m,tp,ok,he) in enumerate(et):
        for h in he:
            a=math.atan2(h[1]-ok[1],h[0]-ok[0]); L=22; ge=(h[0]-L*.8*math.cos(a),h[1]-L*.8*math.sin(a))
            uc=[h]+[(h[0]-L*math.cos(a+q),h[1]-L*math.sin(a+q)) for q in (-.42,.42)]
            d.line([ok,ge],fill='white',width=11); d.polygon(uc,fill='white',outline='white',width=6)
            d.line([ok,ge],fill=KY,width=5); d.polygon(uc,fill=KY)
        d.text(tp,m,font=F(36),fill=KY,stroke_width=5,stroke_fill='white')
        b=d.textbbox(tp,m,font=F(36),stroke_width=5); assert b[0]>=0 and b[2]<=W and b[3]<=H,(m,b)
    x=i*(W+G); im.paste(r,(x,B)); ImageDraw.Draw(im).text((x+24,22),bas,font=F(48),fill=KY)
im.save(sys.argv[1]); im.resize((1500,im.height*1500//im.width)).save(f'{S}/cikti/kucuk.png'); print(im.size)
