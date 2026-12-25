"""Yuvarlak yuzlu istasyon (yaricap R), merkez (0,0). Gercek yerlesim: 3 ya da 2 lamba, capraz ya da disa; robot gozleri (+-ex, 42), +-al."""
import numpy as np, itertools, sys
from concurrent.futures import ProcessPoolExecutor
D=np.pi/180; mm=lambda h: np.log(.5)/np.log(np.cos(h*D))
def lamba(tip,be,y0):
    if tip=='3capraz': return [(0,-y0,0),(11.8,-y0,-be),(-11.8,-y0,be)]
    if tip=='2capraz': return [(8,-y0,-be),(-8,-y0,be)]
    if tip=='3disa': return [(np.sin(s*be*D)*y0,-np.cos(s*be*D)*y0,s*be) for s in (-1,0,1)]
    return [(np.sin(s*be*D)*y0,-np.cos(be*D)*y0,s*be) for s in (-1,1)]
def kos(tip,al,be,y0,ex,R,h,hv,me,n=50,seed=0,adim=50,az0=45):
    rng=np.random.default_rng(seed); ok=[];gel=[];bas=[];sure=[]
    lam=[(np.array([x,y]),np.array([np.sin(a*D),-np.cos(a*D)])) for x,y,a in lamba(tip,be,y0)]
    for i in range(n):
        az=rng.uniform(-az0,az0)*D; d=rng.uniform(180,300)+R; f0=rng.uniform(-np.pi,np.pi)
        burun=np.array([d*np.sin(az),-d*np.cos(az)]); p=burun*(1+44/d)
        mk=rng.normal(0,3,2)*D; du=me*np.exp(rng.normal(0,.2,2)); t=0; th=f0; sonuc=False
        for tur in range(18):
            H=np.arange(-180,180,2)*D if tur==0 else th+np.arange(-70,71,2)*D
            t+=(360 if tur==0 else 210)/60; tah=[]
            for j,s in enumerate((-1,1)):
                f=np.c_[np.sin(H),np.cos(H)]; r=np.c_[np.cos(H),-np.sin(H)]; e=p+r*s*ex+f*42; a=H+s*al*D+mk[j]; b=np.c_[np.sin(a),np.cos(a)]; S=0
                for q,m in lam:
                    v=q-e; u=np.linalg.norm(v,axis=1); v=v/u[:,None]; S=S+np.clip((v*b).sum(1),0,1)**mm(h)*np.clip(-(v@m),0,1)**mm(hv)/u**2
                g=S>1/du[j]**2
                if g.any(): tah.append(np.angle(np.exp(1j*H[g]).mean())-s*al*D)
            if not tah: break
            th=np.angle(np.exp(1j*np.array(tah)).mean())+rng.normal(0,2)*D
            f=np.array([np.sin(th),np.cos(th)]); r=np.array([np.cos(th),-np.sin(th)]); m=-(p@f); lat=p@r
            L=m-(R+44); il=min(adim,L+3)
            if L<=adim:                                             # duz plaka, daireye teget noktada deger: aci = -robotun bakisi
                gel.append(abs(lat)); bas.append(abs(np.degrees(th))); sonuc=abs(lat)<20 and abs(np.degrees(th))<=55; t+=il/60; break
            p=p+f*il; t+=il/60
        ok.append(bool(sonuc)); sure.append(t)
    return np.mean(ok), np.percentile(gel,95) if gel else np.nan, np.percentile(bas,95) if bas else np.nan
HAL=list(itertools.product((15,20,30),(15,20,28),(500,700,900)))
def bir(a):
    r=np.array([kos(*a,*x) for x in HAL]); return a,r[:,0].mean(),r[:,0].min(),(r[:,0]>.97).mean(),np.nanmedian(r[:,1]),np.nanmax(r[:,2])
if __name__=='__main__':
    is_=[('3disa',al,be,y0,ex,R) for al,ex in ((20,28),(15,28),(40,37)) for be in (30,35,40) for y0,R in ((46,60),(48,60),(48,66))]+[('2disa',20,be,y0,28,60) for be in (20,25,30) for y0 in (30,48)]
    with ProcessPoolExecutor(10) as e: S=sorted(e.map(bir,is_),key=lambda x:-x[1])
    for a,*o in S: print(a,' '.join(f'{x:.2f}' for x in o))
