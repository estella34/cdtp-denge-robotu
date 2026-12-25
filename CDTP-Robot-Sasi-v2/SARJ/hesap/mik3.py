from mik import kuvvet as f
import numpy as np
from functools import lru_cache
R=60
@lru_cache(None)
def ff(d,g): return f(g*1e-3,dy=d*1e-3,n=12)
def F(nr,p,faz,skin=1.7,ps=11.5):
    T=0
    for x in (np.arange(nr)-(nr-1)/2)*ps:
        for k in range(-3,4):
            s=k*p+faz; a=s/R; xs=R*np.sin(a); gx=skin+R*(1-np.cos(a)); d=abs(xs-x)
            if d<24 and gx<14: T+=ff(round(d),round(gx*2)/2)
    return T
for nr in (1,2,3):
    for p in (10.8,11.5,13,15): v=[F(nr,p,z) for z in np.linspace(0,p,7)]; print(f'robotta {nr}, istasyon araligi {p}: en az {min(v):.1f} ort {np.mean(v):.1f} en cok {max(v):.1f} N')
