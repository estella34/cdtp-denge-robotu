"""CDTP chassis, dimensions in mm. Run: python chassis.py

Dependencies: numpy, shapely>=2, trimesh, mapbox-earcut, ezdxf.
XY is the floor, +Y faces the dock. The axle is at Z=0.
The print meshes are laid flat. DXF files retain sketch coordinates.
"""
from pathlib import Path
import math
import numpy as np
import trimesh
import ezdxf
from shapely.geometry import box, Point, Polygon, LineString
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

OUT = Path(__file__).resolve().parent
INNER_WIDTH = 118.0
THICKNESS = 4.0
SLOT_CLEARANCE = 0.25  # per side
MOTOR_PITCH = 31.0
PILOT_BORE = 23.0
MOTOR_SCREW = 3.5
WHEEL_RADIUS = 45.0  # only for clearance calculation and preview
DECKS = (28, 65, 105)
RODS = [(-31,54),(31,54),(-29,113),(29,113)]
FASCIA_Y = (35, -39)  # front and rear sheets span y..y+THICKNESS
T = THICKNESS
H = INNER_WIDTH / 2
C = SLOT_CLEARANCE

def rect(x, y, w, h):
    return box(x-w/2, y-h/2, x+w/2, y+h/2)

def hole(x, y, d):
    return Point(x,y).buffer(d/2, quad_segs=30)

def slot(x, y, length, width, vertical=False):
    half = (length-width)/2
    dx, dy = (0,half) if vertical else (half,0)
    return LineString([(x-dx,y-dy),(x+dx,y+dy)]).buffer(width/2, quad_segs=12)

def rounded(x, y, w, h, r=3):
    return rect(x,y,w-2*r,h-2*r).buffer(r, quad_segs=12)

def subtract(profile, openings):
    result = orient(profile.difference(unary_union(openings)), sign=1.0)
    assert result.geom_type == "Polygon" and result.is_valid
    return result

def motor_holes():
    return [hole(0,0,PILOT_BORE)] + [
        hole(x*MOTOR_PITCH/2,y*MOTOR_PITCH/2,MOTOR_SCREW)
        for x in (-1,1) for y in (-1,1)]

def side():
    outline = Polygon([(-22,-23),(22,-23),(26,-17),(32,15),(43,28),
                       (43,125),(39,130),(-39,130),(-43,125),
                       (-43,28),(-32,15),(-26,-17)])
    openings = motor_holes() + [hole(y,z,4.6) for y,z in RODS]
    for z in DECKS:
        openings.extend(rect(y,z+T/2,14+2*C,T+2*C) for y in (-19,19))
    for y in FASCIA_Y:
        openings.extend(rect(y+T/2,z,T+2*C,10+2*C) for z in (81,118))
    openings.extend([rounded(0,45,53,16,4),rounded(0,86,49,25,4),
                     slot(0,118,40,7)])
    return subtract(outline,openings)

def tabbed(body, tabs):
    # Body ends are inset to avoid interference at sliding mating faces.
    return unary_union([body]+[rect(sign*(H+T/2-.35),v,T+.7,width)
                     for sign in (-1,1) for v,width in tabs])

def deck(level):
    body = tabbed(rect(0,0,2*H-.5,69),[(-19,14),(19,14)])
    if level == 0:
        cuts = [slot(x,y,15,3.8,True) for x in (-47,-39,39,47) for y in (-18,18)]
        cuts += [slot(x,y,16,3.8) for x in (-24,24) for y in (-30,30)]
    elif level == 1:
        cuts = [slot(x,y,15,3.4,True) for x in (-48,-36,-24,24,36,48) for y in (-18,0,18)]
        cuts += [slot(x,y,10,3.3) for x in (-8,8) for y in (-12.5,12.5)]
        cuts += [rounded(0,25,18,7,2)]
    else:
        cuts = [slot(x,y,17,3.5) for x in (-30,0,30) for y in (-28,28)]
    return subtract(body,cuts)

def panel(front):
    body = tabbed(rect(0,100,2*H-.5,56),[(81,10),(118,10)])
    if front:
        # Pair of isolated pad wire slots; IR window and bracket slots.
        cuts = [slot(x,85,15,4,True) for x in (-21,21)]
        cuts += [rounded(0,96,23,11,2),slot(-17,97,9,3.4,True),
                 slot(17,97,9,3.4,True),hole(39,93,5.3)]
    else:
        # Modular emergency-switch carrier attaches to the outside.
        cuts = [rounded(-34,90,27,20,2),hole(-51,90,3.5),hole(-17,90,3.5)]
    return subtract(body,cuts)

def coupon():
    return subtract(rounded(0,0,46,46), motor_holes())

def switch_plate():
    return subtract(rounded(0,0,44,27,2),[hole(-17,0,3.5),hole(17,0,3.5),hole(0,0,12.3)])

def profiles():
    return {'01_motor_prova':coupon(), '02_yanak_2adet':side(),
            '03_batarya_tabla':deck(0),'04_elektronik_tabla':deck(1),
            '05_yuk_tabla':deck(2),'06_dock_panel':panel(True),
            '07_arka_panel':panel(False),'08_anahtar_adaptor':switch_plate()}

def mesh(poly):
    return trimesh.creation.extrude_polygon(poly,height=T,engine='earcut')

def placed(m, axes, origin):
    result=m.copy()
    transform=np.eye(4)
    transform[:3,:3]=np.asarray(axes).T
    transform[:3,3]=origin
    result.apply_transform(transform)
    return result

def assembly(parts):
    xy=np.eye(3)
    yz=[(0,1,0),(0,0,1),(1,0,0)]
    xz=[(1,0,0),(0,0,1),(0,-1,0)]
    names=list(parts)
    side_mesh=mesh(parts[names[1]])
    result={'yanak_sol':placed(side_mesh,yz,(-H-T,0,0)),
            'yanak_sag':placed(side_mesh,yz,(H,0,0))}
    for k,z in enumerate(DECKS,2):
        result[names[k]]=placed(mesh(parts[names[k]]),xy,(0,0,z))
    for k,y in enumerate(FASCIA_Y,5):
        result[names[k]]=placed(mesh(parts[names[k]]),xz,(0,y+T,0))
    result[names[7]]=placed(mesh(parts[names[7]]),xz,(-34,FASCIA_Y[1],90))
    return result

def export():
    parts=profiles()
    for d in ('STL','DXF'):
        (OUT/d).mkdir(exist_ok=True)
    for name,poly in parts.items():
        m=mesh(poly)
        m.apply_translation(-m.bounds[0])
        stl=OUT/'STL'/(name+'.stl')
        m.export(stl)
        reread=trimesh.load_mesh(stl)
        assert reread.is_volume and reread.body_count==1, name
        assert np.allclose(reread.extents,m.extents,atol=.001)
        doc=ezdxf.new()
        doc.units=4
        for ring in (poly.exterior,*poly.interiors):
            doc.modelspace().add_lwpolyline(list(ring.coords)[:-1],close=True)
        doc.saveas(OUT/'DXF'/(name+'.dxf'))
    objects=assembly(parts)
    # The only geometry below the axle belongs to the two cheeks.
    # Check both pitch directions over the complete requested tilt interval.
    points=np.vstack([m.vertices for m in objects.values()])
    minimum=min(float((WHEEL_RADIUS+points[:,2]*math.cos(a)+points[:,1]*math.sin(a)).min())
                for a in np.deg2rad(np.linspace(-10,10,401)))
    assert minimum>0
    print(f'Ground clearance at +/-10 degrees or within: {minimum:.2f} mm')
    print(f'Printed solid volume (before slicing): {sum(m.volume for m in objects.values())/1000:.1f} cm3')

if __name__=='__main__':
    export()
