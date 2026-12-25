import bpy, sys, math, json, os
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view as w2c
S=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(S,'..','..','CDTP-Robot-Sasi-v2','')
arg=sys.argv[sys.argv.index('--')+1:]; PANEL=arg[0].split(','); SAMP=int(arg[1]); W,H=int(arg[2]),int(arg[3])
K=.01; G=-32.5
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def hexc(h):
    v=[int(h[i:i+2],16)/255 for i in (0,2,4)]; return [(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4) for c in v]+[1]
def mk(n,col,rough=.5,metal=0,coat=0,bump=None,emit=0,trans=0):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=hexc(col); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    b.inputs['Coat Weight'].default_value=coat; b.inputs['Transmission Weight'].default_value=trans
    if emit: b.inputs['Emission Color'].default_value=hexc(col); b.inputs['Emission Strength'].default_value=emit
    if bump:
        t=nt.nodes.new('ShaderNodeTexCoord'); w=nt.nodes.new('ShaderNodeTexWave' if bump[0]=='wave' else 'ShaderNodeTexNoise'); p=nt.nodes.new('ShaderNodeBump')
        nt.links.new(t.outputs['Object'],w.inputs['Vector']); w.inputs['Scale'].default_value=bump[1]
        if bump[0]=='wave': w.bands_direction='Z'
        p.inputs['Strength'].default_value=bump[2]; p.inputs['Distance'].default_value=.004
        nt.links.new(w.outputs[0],p.inputs['Height']); nt.links.new(p.outputs['Normal'],b.inputs['Normal'])
    return m
PLA=mk('pla','7B4A2C',.42,bump=('wave',48,.22)); KREM=mk('krem','EFE3D0',.5,bump=('wave',48,.12)); KBACK=mk('kback','F2E6D2',.7)
BEYAZ=mk('beyaz','F7F7F5',.35); SIYAH=mk('siyah','101010',.3); DIL=mk('dil','C8202C',.35); LAST=mk('lastik','141414',.75,bump=('noise',30,.2))
CELIK=mk('celik','B9BCC0',.28,1); MOT=mk('motor','1A1A1C',.45); BAKIR=mk('bakir','DB9468',.33,1,bump=('noise',9,.25)); ALTIN=mk('altin','E2B04A',.2,1); MIK=mk('mik','C9CCD1',.15,1)
PCBM=mk('pcbm','1450A8',.35,coat=.4); PCBY=mk('pcby','14623A',.35,coat=.4); PCBS=mk('pcbs','15181C',.35,coat=.4); PILM=mk('pil','1C6FC4',.25,coat=.5)
BANT=mk('bant','0C0C0D',.4); CAM=mk('cam','DDE8F2',.05,trans=.85); KOYU=mk('koyu','0A0508',.08); ISIK=mk('isik','35FF55',.3,emit=14); KART=mk('kart','FBFBF9',.6); MAVI=mk('mavi','2C6FB7',.5)
KIR=mk('kir','C41E24',.4); GRI=mk('gri','8A8D92',.5); SARI=mk('sari','E0B020',.4); YES=mk('yes','2E9B4B',.4)
rob=bpy.data.collections.new('robot'); ist=bpy.data.collections.new('ist'); oA=bpy.data.collections.new('ortamA'); oB=bpy.data.collections.new('ortamB')
for c in (rob,ist,oA,oB): sc.collection.children.link(c)
def add(o,c,m=None,bev=0,smooth=False):
    for k in list(o.users_collection): k.objects.unlink(o)
    c.objects.link(o)
    if m: o.data.materials.clear(); o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev*K; b.segments=3; b.limit_method='ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
    return o
def stl(f,fn,m,c=rob,mirror=False):
    bpy.ops.wm.stl_import(filepath=f); o=bpy.context.object
    o.matrix_world=Matrix()
    for v in o.data.vertices:
        x,y,z=fn(*v.co); v.co=((-x if mirror else x)*K,y*K,z*K)
    if mirror: o.data.flip_normals()
    o.data.update(); add(o,c,m)
    b=o.modifiers.new('w','WELD'); b.merge_threshold=.0002
    return o
def kutu(x0,x1,y0,y1,z0,z1,m,c=rob,bev=.6):
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object
    for v in o.data.vertices: v.co=((x0+(v.co.x+.5)*(x1-x0))*K,(y0+(v.co.y+.5)*(y1-y0))*K,(z0+(v.co.z+.5)*(z1-z0))*K)
    return add(o,c,m,bev)
def sil(p0,p1,r,m,c=rob,bev=0,n=48):
    a,b=Vector(p0)*K,Vector(p1)*K; d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r*K,depth=d.length); o=bpy.context.object
    o.matrix_world=Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4()
    add(o,c,m,bev)
    for p in o.data.polygons: p.use_smooth=len(p.vertices)==4
    return o
def kure(p,r,m,c=rob):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=r*K,location=Vector(p)*K); return add(bpy.context.object,c,m,smooth=True)
def kablo(pts,m,r=.7,c=rob):
    cu=bpy.data.curves.new('k','CURVE'); cu.dimensions='3D'; cu.bevel_depth=r*K; cu.bevel_resolution=3
    s=cu.splines.new('NURBS'); s.points.add(len(pts)-1); s.use_endpoint_u=True; s.order_u=min(4,len(pts))
    for q,p in zip(s.points,pts): q.co=(*[v*K for v in p],1)
    o=bpy.data.objects.new('k',cu); c.objects.link(o); cu.materials.append(m); return o
def kare(no,mer,n,kenar,c,arka=3,alt=None,arkam=KBACK):
    """merkez, disa normal, koyu kare kenari; kart = kenar*8/6"""
    k=kenar*8/6/2; o=Vector(mer); n=Vector(n); z=Vector((0,0,1)); r=(-n).cross(z)
    zb=-k if alt is None else alt-o.z
    ps=[o+r*-k+z*zb,o+r*k+z*zb,o+r*k+z*k,o+r*-k+z*k]; vb=(zb+k)/(2*k)
    me=bpy.data.meshes.new('kare'); me.from_pydata([(p+n*.05)*K for p in ps],[],[(0,1,2,3)]); uv=me.uv_layers.new()
    for i,t in enumerate([(0,vb),(1,vb),(1,1),(0,1)]): uv.data[i].uv=t
    ob=bpy.data.objects.new('kare%d'%no,me); c.objects.link(ob)
    m=bpy.data.materials.new('a%d'%no); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.65
    t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'{S}/tex/k{no}.png'); m.node_tree.links.new(t.outputs['Color'],b.inputs['Base Color']); me.materials.append(m)
    if arka:
        q=[p-n*arka for p in ps]; A=[min(v[i] for v in ps+q) for i in range(3)]; B=[max(v[i] for v in ps+q) for i in range(3)]
        kutu(A[0],B[0],A[1],B[1],A[2],B[2],arkam,c,.4)
# ---------------- ROBOT ----------------
yk=lambda x,y,z:(56.8-z,x-6,59.5-y)
for mi in (False,True): stl(R+'STL/01_yanak_SAG.stl',yk,PLA,mirror=mi)
stl(R+'STL/03_kat0_motor_IMU.stl',lambda x,y,z:(x,y+1,z+21.6),PLA)
stl(R+'STL/05_kat2_KARTLAR.stl',lambda x,y,z:(x,1-y,96.6-z),PLA)
stl(R+'STL/06_ilac_sepeti.stl',lambda x,y,z:(x,y+1,z+128),PLA)
yz=stl(R+'STL/07_yuz.stl',lambda x,y,z:(x,z+38.2,117.25-y),PLA); yz.data.materials.append(DIL)
for p in yz.data.polygons:
    c=p.center/K
    if c.y>40.3 and 1.5<c.x<12.5 and 87.5<c.z<97.2: p.material_index=1
stl(R+'STL/08_hemsire_kepi.stl',lambda x,y,z:(x,z+40.2,156.75-y),PLA)
gz=stl(R+'STL/09_goz_2li.stl',lambda x,y,z:(x,z+37.8,116-y),BEYAZ); gz.data.materials.append(SIYAH)
for p in gz.data.polygons:
    if p.center.y/K>41.9: p.material_index=1
stl(R+'STL/10a_anahtar_KCD4.stl',lambda x,y,z:(x,-36.2-z,y+133.75),PLA)
stl(R+'STL_v3/14_motor_besigi.stl',lambda x,y,z:(x,y,z-23.7),PLA)
stl(R+'STL_v3/15_ilac_sepeti_eller.stl',lambda x,y,z:(x,y+64.03,z+51),PLA)
stl(R+'STL_v3/18_IR_kilavuzu.stl',lambda x,y,z:(x,y+22.7,z+25),PLA)
for s in (1,-1):
    stl(R+'STL_v3/13_jant_LASTIK_ICIN_2adet.stl',lambda x,y,z:(z+58.8,x,y),PLA,mirror=s<0)
    # lastik: donel profil
    pr=[(25.1,60.2),(31.2,60.2),(32.2,61.4),(32.2,83.9),(31.2,85.1),(25.1,85.1)]; n=96
    vs=[(s*x*K,r*math.cos(2*math.pi*i/n)*K,r*math.sin(2*math.pi*i/n)*K) for i in range(n) for r,x in pr]
    q=len(pr); fs=[(i*q+j,i*q+(j+1)%q,((i+1)%n)*q+(j+1)%q,((i+1)%n)*q+j) for i in range(n) for j in range(q)]
    me=bpy.data.meshes.new('l'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('lastik',me); rob.objects.link(o); me.materials.append(LAST)
    bpy.context.view_layer.objects.active=o; me.validate(); o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(); bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    for i in range(52):
        a=2*math.pi*i/52
        for x0,x1,da in ((61.2,71.6,0),(73.6,84,math.pi/52)):
            o=kutu(-1.15,1.15,x0,x1,0,1.1,LAST,rob,0); o.matrix_world=Matrix.Rotation(a+da,4,'X')@Matrix.Translation((0,0,32.0*K))@Matrix(((0,s,0,0),(1,0,0,0),(0,0,1,0),(0,0,0,1)))
    # motor
    a,b=sorted((s*49,s*9.2)); a1,b1=(a,b)
    kutu(min(s*49,s*41),max(s*49,s*41),-21.1,21.1,-21.1,21.1,CELIK,rob,2.5); kutu(min(s*41,s*18),max(s*41,s*18),-21.1,21.1,-21.1,21.1,MOT,rob,2.5); kutu(min(s*18,s*9.2),max(s*18,s*9.2),-21.1,21.1,-21.1,21.1,CELIK,rob,2.5)
    sil((s*49,0,0),(s*73,0,0),2.5,CELIK)
# temas plakasi, bakir seritler, miknatislar
kutu(-50,50,38,44,-9,21.4,PLA,rob,1.5)
for s in (1,-1):
    a,b=sorted((s*8,s*36)); kutu(a,b,43.8,44.5,-6.5,19,BAKIR,rob,.2); sil((s*43,43.5,7),(s*43,44.7,7),5,MIK,bev=.3)
# IR kartlari (FC-51)
def fc51(M,c,bantli):
    def yer(o): o.matrix_world=M@o.matrix_world
    yer(kutu(-7,7,-32,-4,0,1.6,PCBM,c,.3)); yer(kutu(-4.5,4.5,-24,-15.5,1.6,5.6,PILM,c,.4)); yer(sil((0,-19.7,5.6),(0,-19.7,6.3),2.2,BEYAZ,c)); yer(kutu(-3,3,-13,-8,1.6,3.2,SIYAH,c,.2))
    for x,m in ((-3.3,CAM),(3.3,KOYU)):
        if bantli and m is CAM: m=BANT
        yer(sil((x,-6,4),(x,0,4),2.5,m,c)); yer(kure((x,0,4),2.5,m,c))
    yer(kutu(-4,4,-37,-31,1.6,4,SIYAH,c,.2))
for x,y,a in ((36.5,39,40),(-36.5,39,-40)): fc51(Matrix.Translation((x*K,(y+2)*K,26.3*K))@Matrix.Rotation(math.radians(-a),4,'Z'),rob,True)
# kartlar
kutu(-34,-6,-24,28,101,102.6,PCBS); kutu(-29,-11,4,28,102.6,106,CELIK); kutu(-33,-31,-22,24,102.6,111,SIYAH,rob,.2); kutu(-9,-7,-22,24,102.6,111,SIYAH,rob,.2)
kutu(4,40,-24,26,99,100.6,YES)
for y in (-14,10): kutu(12,27,y-10,y+10,109,110.6,PCBM if y<0 else PCBS); kutu(16,24,y-4,y+4,110.6,117,CELIK,rob,.3); kutu(12.5,14.5,y-10,y+10,100.6,109,SIYAH,rob,.2); kutu(24.5,26.5,y-10,y+10,100.6,109,SIYAH,rob,.2); sil((35,y,100.6),(35,y,112),4,SIYAH)
kutu(-40,-19,-32,11,30,31.6,PCBM); sil((-30,-10,31.6),(-30,-10,38),6.5,SIYAH); sil((-24,4,31.6),(-24,4,41),4,GRI); sil((-34,-26,31.6),(-34,-26,41),4,GRI)
kutu(-10,10,-14,2,31,32.6,PCBM)
RENK=[KIR,SIYAH,SARI,YES,MAVI,GRI,KIR,SIYAH,SARI,YES,MAVI,KIR]
import random; rnd=random.Random(5)
for i in range(16):
    x=rnd.choice((-33,-7))+rnd.uniform(-1,1); y=-20+i*2.7; e=(rnd.uniform(-38,38),rnd.uniform(-30,20),rnd.uniform(32,40))
    kablo([(x,y,111),(x+rnd.uniform(-8,8),y+rnd.uniform(-6,6),122),(x+rnd.uniform(-25,25),-30+rnd.uniform(-8,6),105),(e[0],-30,70),(e[0]+rnd.uniform(-8,8),e[1],55),e],RENK[i%12],.65)
for i in range(8):
    kablo([(-8,-18+i*4,111),(0,-18+i*4+rnd.uniform(-4,4),124),(13.5 if i%2 else 25.5,-20+i*5.5,118),(13.5 if i%2 else 25.5,-20+i*5.5,111)],RENK[(i+3)%12],.65)
for s in (1,-1):
    for j,m in enumerate((SIYAH,YES,KIR,MAVI)): kablo([(s*14,-21+j,-4+j*2),(s*14,-30-j,6),(s*(20+j*2),-33,40),(s*(22+j*2),-30,80),(20+j,-14*s,108)],m,.7)
# pil, anahtar, sarj devresi
for y in (-17,2.5,22):
    sil((-37,y,140),(37,y,140),9.4,PILM,bev=1)
kutu(-38,38,-26,31,131,141,PILM,rob,3); kablo([(38,2,142),(41,-6,152),(38,-20,154),(20,-32,150),(6,-44,140)],KIR,1); kablo([(38,6,142),(42,0,150),(41,-24,150),(36,-33,142)],SIYAH,1)
kutu(-15,15,-65.5,-41.5,136,138.4,SIYAH,rob,.5); o=kutu(-12,12,-62.5,-44.5,137,142.5,SIYAH,rob,1); o.matrix_world=Matrix.Translation((0,-53.5*K,139*K))@Matrix.Rotation(math.radians(8),4,'X')@Matrix.Translation((0,53.5*K,-139*K))
SX,SZ=35,133
kutu(SX-9,SX+9,-38.6,-37,SZ-19.5,SZ+19.5,PCBY,rob,.3); kutu(SX-6,SX+6,-43,-38.6,SZ-7,SZ+5,GRI,rob,.6); kutu(SX-4.5,SX+4.5,-41.8,-38.6,SZ-21,SZ-14,CELIK,rob,.5); kutu(SX-3,SX+3,-40,-38.6,SZ-12.5,SZ-8.5,SIYAH,rob,.2)
kutu(SX-6.5,SX-2.5,-40.6,-38.6,SZ+11.5,SZ+14.5,ISIK,rob,.3); kutu(SX+2.5,SX+6.5,-40,-38.6,SZ+11.5,SZ+14.5,BEYAZ,rob,.3)
kutu(SX-9,SX+9,-37,-30.5,SZ+2,SZ+16,PLA,rob,.5)
for d,m in ((-3,KIR),(3,SIYAH)): kablo([(SX+d,-38,SZ-18),(SX+d,-42,SZ-30),(47,-33+d*.4,85),(47,-30+d*.4,50),(47,-10+d*.4,30),(45,30+d*.4,27),(20*(1 if d<0 else -1),37,18)],m,1)
# ArUco (olculen yerler)
kare(0,(0,40,207.5),(0,1,0),45,rob); kutu(-13,13,36.9,39.6,158,180,KBACK,rob,.4)
for s,n in ((1,1),(-1,3)):
    kare(n,(s*70,-10,62.5),(s,0,0),55,rob,2.5,alt=34.2)
    for y in (-34,14): sil((s*56,y,88),(s*67.6,y,88),3,PLA)
kare(2,(0,-55,52.5),(0,-1,0),50,rob,2.5)
for x in (-22,22): sil((x,-52.6,78),(x,-36,78),3,PLA)
# ilac kutusu
kutu(-39,39,44.5,85.5,53.6,83.6,KART,rob,.5);
kare(12,(16,85.6,72.4),(0,1,0),15,rob,0); kutu(-26.5,-23.5,85.4,85.7,66.5,77.5,KIR,rob,0); kutu(-30.5,-19.5,85.4,85.8,70.5,73.5,KIR,rob,0)
kare(10,(39.2,65,66.6),(1,0,0),18,rob,0); kare(11,(-39.2,65,66.6),(-1,0,0),18,rob,0)
# ---------------- ISTASYON ----------------
Y0=50.5
kutu(-95,95,Y0,106,G,32.5,KREM,ist,3); kutu(-95,95,104,111,G,152,KREM,ist,2.5)
kutu(-51,51,Y0-.7,Y0+2,-7,16.5,SIYAH,ist,.8)
for x in (-29,-15,15,29):
    sil((x,Y0-1,5),(x,Y0-3.2,5),3.1,ALTIN,ist,.4); sil((x,Y0-3.2,5),(x,Y0-6,5),1.9,ALTIN,ist,.9)
for s in (1,-1):
    sil((s*43,Y0-1.6,5),(s*43,Y0,5),5,MIK,ist,.4)
    kutu(s*30-9,s*30+9,Y0-.6,Y0+3,19.3,29.7,SIYAH,ist,.8)
    fc51(Matrix.Translation((s*30*K,(Y0-1)*K,20.6*K))@Matrix.Rotation(math.radians(180+s*20),4,'Z'),ist,False)
    # V kenar
    p=[(s*89,Y0+4),(s*95,Y0+4),(s*121,-30),(s*116,-32)]; h0,h1=G,12
    vs=[(x*K,y*K,z*K) for z in (h0,h1) for x,y in p]; fs=[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    me=bpy.data.meshes.new('v'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('v',me); ist.objects.link(o); me.materials.append(KREM)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(); bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    b=o.modifiers.new('b','BEVEL'); b.width=1.5*K; b.segments=3
kutu(18,26,Y0-1,Y0-.6,10.7,12.1,KIR,ist,0); kutu(21.3,22.7,Y0-1,Y0-.6,7.4,15.4,KIR,ist,0); kutu(-26,-18,Y0-1,Y0-.6,10.7,12.1,BEYAZ,ist,0)
kare(20,(0,103.9,106),(0,-1,0),55,ist,0)
kablo([(94,96,-26),(108,96,-28),(150,98,-31),(230,100,-31),(420,104,-31),(700,104,-31)],BEYAZ,1.8,ist)
# ---------------- ORTAM ----------------
def zemin(c):
    o=kutu(-3000,3000,-3000,3000,G-10,G,GRI,c,0); m=bpy.data.materials.new('zemin'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
    t=nt.nodes.new('ShaderNodeTexCoord'); br=nt.nodes.new('ShaderNodeTexBrick'); br.offset=0; br.inputs['Scale'].default_value=1; br.inputs['Brick Width'].default_value=3; br.inputs['Row Height'].default_value=3; br.inputs['Mortar Size'].default_value=.012
    br.inputs['Color1'].default_value=hexc('B9B4AC'); br.inputs['Color2'].default_value=hexc('B3AEA6'); br.inputs['Mortar'].default_value=hexc('8E8A84'); nz=nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=1.4; nz.inputs['Detail'].default_value=9
    mx=nt.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='SOFT_LIGHT'; mx.inputs[0].default_value=.5
    nt.links.new(t.outputs['Object'],br.inputs['Vector']); nt.links.new(t.outputs['Object'],nz.inputs['Vector']); nt.links.new(br.outputs['Color'],mx.inputs[6]); nt.links.new(nz.outputs['Fac'],mx.inputs[7]); nt.links.new(mx.outputs[2],b.inputs['Base Color'])
    b.inputs['Roughness'].default_value=.32; o.data.materials.clear(); o.data.materials.append(m)
DUV=mk('duvar','E9E2D8',.85,bump=('noise',14,.12)); SUP=mk('sup','F4F1EC',.4)
zemin(oA); kutu(-3000,3000,112,130,G,3000,DUV,oA,0)
for a,b in ((-3000,-95.5),(95.5,3000)): kutu(a,b,104.5,112,G,G+55,SUP,oA,1.5)
zemin(oB); kutu(-3000,3000,-420,-400,G,3000,DUV,oB,0); kutu(-3000,3000,-400,-392,G,G+70,SUP,oB,1.5)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=hexc('E8EDF5'); w.node_tree.nodes['Background'].inputs[1].default_value=.55
def isik(p,h,e,b,col='FFF4E6'):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=b; l.color=hexc(col)[:3]; o=bpy.data.objects.new('l',l); sc.collection.objects.link(o)
    o.location=Vector(p)*K; o.rotation_euler=(Vector(h)*K-o.location).to_track_quat('-Z','Y').to_euler(); return o
CAMS={'a':((-150,-340,215),(6,42,40),47,None),'b':((185,400,52),(0,20,96),50,None),'c':((290,-370,205),(14,22,84),53,None)}
IS={'a':[((-420,-420,620),380,3.2),((420,-300,350),110,3)],'b':[((420,480,620),400,3.2),((-420,380,300),130,3)],'c':[((460,-420,640),400,3.2),((-420,-420,350),110,3)]}
NOK={'a':{'lamba':(30,48,24.6),'lamba2':(-30,48,24.6),'pim':(15,46,5),'miknatis':(-43,49,5),'aruco':(0,103,106),'kenar':(-108,-5,12)},
 'b':{'goz':(37,42,30),'goz2':(-37,42,30),'serit':(22,44.5,6),'serit2':(-22,44.5,6),'miknatis':(-43,44.7,7),'sepet':(43.8,78,57),'aruco':(0,40,207),'plaka':(48,44,-6)},
 'c':{'isik':(30.5,-40.6,146),'devre':(35,-40,133),'anahtar':(0,-54,142),'aruco2':(0,-55,52),'aruco1':(70,-10,62),'ist':(90,60,32),'pil':(-20,0,150)}}
sc.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='METAL'; pr.get_devices()
for d in pr.devices: d.use=True
cy=sc.cycles; cy.device='GPU'; cy.samples=SAMP; cy.use_denoising=True; cy.denoiser='OPENIMAGEDENOISE'
sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.view_settings.exposure=.5
sc.render.resolution_x=W; sc.render.resolution_y=H; sc.render.image_settings.file_format='PNG'
out={}
for p in PANEL:
    pos,he,mm,_=CAMS[p]; cd=bpy.data.cameras.new(p); cd.lens=mm; cd.sensor_width=36; cd.sensor_fit='HORIZONTAL'; o=bpy.data.objects.new(p,cd); sc.collection.objects.link(o)
    o.location=Vector(pos)*K; o.rotation_euler=(Vector(he)*K-o.location).to_track_quat('-Z','Y').to_euler(); sc.camera=o
    cd.dof.use_dof=True; cd.dof.focus_distance=(Vector(he)-Vector(pos)).length*K; cd.dof.aperture_fstop=11
    rob.hide_render=p=='a'; ist.hide_render=p=='b'; oA.hide_render=p=='b'; oB.hide_render=p!='b'
    L=[isik(q,he,e,b) for q,e,b in IS[p]]
    bpy.context.view_layer.update()
    out[p]={k:[w2c(sc,o,Vector(v)*K).x*W,(1-w2c(sc,o,Vector(v)*K).y)*H] for k,v in NOK[p].items()}
    sc.render.filepath=f'{S}/cikti/{p}.png'; bpy.ops.render.render(write_still=True)
    for l in L: bpy.data.objects.remove(l)
f=f'{S}/cikti/nokta.json'; old=json.load(open(f)) if os.path.exists(f) else {}; old.update(out); old['boy']=[W,H]; json.dump(old,open(f,'w'))
