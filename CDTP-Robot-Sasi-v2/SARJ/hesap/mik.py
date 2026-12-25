import numpy as np
from math import pi
def kuvvet(g,R=5e-3,t=3e-3,Br=1.18,dy=0,n=26):
    """iki es disk (N35), yuzey yukleri; g: ara bosluk m"""
    r=(np.arange(n)+.5)/n*R; a=np.arange(40)/40*2*pi; X=(r[:,None]*np.cos(a)).ravel(); Y=(r[:,None]*np.sin(a)).ravel(); dA=np.repeat(r*R/n*2*pi/40,40); s=Br/(4e-7*pi)
    F=0
    for z1,q1 in ((0,1),(-t,-1)):
        for z2,q2 in ((g,-1),(g+t,1)):
            dx=X[:,None]-X[None]; d2=Y[:,None]+dy-Y[None]; dz=z2-z1; rr=(dx**2+d2**2+dz**2)**1.5
            F+=-q1*q2*1e-7*s*s*(dA[:,None]*dA[None]*dz/rr).sum()
    return F
for g in (.5,1,1.5,2.1,3,4,5): print(f'bosluk {g} mm: {kuvvet(g*1e-3):.1f} N, 14 mm yana kaymis {kuvvet(g*1e-3,dy=14e-3):.1f} N')
