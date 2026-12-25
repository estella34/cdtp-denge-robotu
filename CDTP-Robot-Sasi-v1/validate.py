"""Check the 28 printed-part pairs for positive-volume intersections.

For two perpendicular extrusions, clip each sketch to the other part's
thickness. Material collides if the resulting projections on their common
in-plane axis overlap over an open interval. Face contact is permitted.
"""
import itertools
import shapely
from shapely.geometry import box
from shapely.affinity import translate
from chassis import profiles, assembly, DECKS, FASCIA_Y, H, T

def occupied_ranges(part, other):
    poly, axes, _, _ = part
    _, _, normal, (lo,hi) = other
    axis=axes.index(normal)
    belt=box(lo,-1000,hi,1000) if axis==0 else box(-1000,lo,1000,hi)
    clipped=poly.intersection(belt)
    result=[]
    for item in shapely.get_parts(clipped):
        if item.area>1e-8:
            b=item.bounds
            result.append((b[1-axis],b[3-axis]))
    return result

def check():
    p=list(profiles().values())
    parts=[(p[1],(1,2),0,(-H-T,-H)),(p[1],(1,2),0,(H,H+T))]
    parts += [(p[i],(0,1),2,(z,z+T)) for i,z in enumerate(DECKS,2)]
    parts += [(p[i],(0,2),1,(y,y+T)) for i,y in enumerate(FASCIA_Y,5)]
    parts += [(translate(p[7],xoff=-34,yoff=90),(0,2),1,(FASCIA_Y[1]-T,FASCIA_Y[1]))]
    for (i,a),(j,b) in itertools.combinations(enumerate(parts),2):
        if a[2]==b[2]:
            collides=min(a[3][1],b[3][1])-max(a[3][0],b[3][0])>1e-7 and a[0].intersection(b[0]).area>1e-7
        else:
            collides=any(min(u[1],v[1])-max(u[0],v[0])>1e-7
                for u in occupied_ranges(a,b) for v in occupied_ranges(b,a))
        assert not collides, (i,j)
    print('28 printed-part pairs passed.')

if __name__=='__main__':
    check()
