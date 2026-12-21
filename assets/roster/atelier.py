"""Costume construction in Roblox body-local coordinates. No runtime rig replacement."""
import math
import json
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, Euler
from math import sin, cos, pi

ROOT = Path(__file__).resolve().parents[2]
AXES = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
BODY = ['Head','UpperTorso','LowerTorso'] + [side + limb for side in ('Left','Right')
    for limb in ('UpperArm','LowerArm','Hand','UpperLeg','LowerLeg','Foot')]
INK = '1E1B2D'
H = 'Head'
_active = None
_parts = {}
_fallback = []
_colors = {}


def surface(key):
    global _active
    _active = key


def _mat(rgb):
    key = '#' + rgb.strip('#').upper()
    m = bpy.data.materials.get(key)
    if not m:
        m = bpy.data.materials.new(key)
        m.diffuse_color = [((x/255 + .055)/1.055)**2.4 if x > 10 else x/3294.6
                            for x in bytes.fromhex(key[1:])] + [1]
    return m


def tint(body, color):
    _colors[body] = color.strip('#').upper()
    mesh = bpy.data.objects[body].data
    mesh.materials.clear()
    mesh.materials.append(_mat(color))


def begin():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _parts.clear()
    _colors.clear()
    _fallback.clear()
    surface(None)
    with bpy.data.libraries.load(str(ROOT/'assets/madara/model/Madara-R15.blend')) as (_, out):
        out.objects = BODY[:]
    for ob in out.objects:
        group = bpy.data.collections.new(ob.name)
        bpy.context.scene.collection.children.link(group)
        group.objects.link(ob)
        ob.parent = None
        ob.data.materials.clear()
    # Reuse only geometry of the supplied standard blocks. Recreate preview materials.
    for m in list(bpy.data.materials):
        if not m.users:
            bpy.data.materials.remove(m)
    bpy.context.view_layer.update()


def _rotation(rot):
    return rot if isinstance(rot, Matrix) else Euler(tuple(math.radians(x) for x in rot),'XYZ').to_matrix()


def _proxy(body, name, shape, pos, size, color, rotation):
    def nums(v):
        return [round(x,5) for x in v]
    _fallback.append([_active or body, body, name, shape, color.strip('#'), nums(size),
                      nums([*pos, *[x for row in rotation for x in row]])])


def _solid(body, name, vertices, faces, color, shade=None):
    key = _active or body
    assert body in BODY
    obj = bpy.data.objects[body]
    verts = [AXES @ Vector(p) for p in vertices]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(_mat(color))
    if shade:
        mesh.materials.append(_mat(shade))
        for poly in mesh.polygons:
            if poly.normal.dot(Vector((-.3,-.42,.8))) < -.03:
                poly.material_index = 1
    ob = bpy.data.objects.new(name,mesh)
    bpy.data.collections[body].objects.link(ob)
    ob.location = obj.location
    ob['StudioBody'], ob['Surface'] = body, key
    if key in ('Blade','Nunchaku') or key.startswith('Face') and key != 'Face0':
        ob.hide_render = ob.hide_viewport = True
    _parts.setdefault(key,[]).append(ob)
    return ob


def box(body, name, pos, size, color, rot=(0,0,0), fb=False):
    r = _rotation(rot)
    if fb:
        _proxy(body,name,'Block',pos,size,color,r)
    pts = [Vector(pos)+r @ Vector((x*size[0]/2,y*size[1]/2,z*size[2]/2))
           for z in (-1,1) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]
    return _solid(body,name,pts,[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],color)


def ball(body, name, pos, size, color, rot=(0,0,0), fb=False):
    r = _rotation(rot)
    if fb:
        _proxy(body,name,'Ball',pos,size,color,r)
    n = 10
    pts = []
    for j in range(1,6):
        b = pi*(j/6-.5)
        for i in range(n):
            a = 2*pi*i/n
            pts.append((cos(b)*cos(a),cos(b)*sin(a),sin(b)))
    pts += [(0,0,-1),(0,0,1)]
    pts = [Vector(pos) + r @ Vector([x*s/2 for x,s in zip(p,size)]) for p in pts]
    faces = []
    for i in range(n):
        k = (i+1)%n
        faces += [(50,k,i),(51,i+40,k+40)]
        for j in range(0,40,10):
            faces.append((i+j,k+j,k+j+n,i+j+n))
    return _solid(body,name,pts,faces,color)


def lock(body,name,root,tip,width,depth,color,shade,fb=False):
    a, b = Vector(root), Vector(tip)
    axis = (b-a).normalized()
    x = axis.cross(Vector((0,0,1)) if abs(axis.z)<.95 else Vector((0,1,0))).normalized()
    z = x.cross(axis)
    if fb:
        r = Matrix((x,axis,z)).transposed()
        # CornerWedge's tip is at (+X,+Y,-Z) in its own axes.
        diag = Vector((width*.5,(b-a).length,-depth*.5))
        r = r @ diag.rotation_difference(Vector((0,1,0))).to_matrix()
        _proxy(body,name,'CornerWedge',a+r @ Vector((0,diag.y*.5,0)),(width,diag.y,depth),color,r)
    pts = [a+x*width*i/2+z*depth*j/2 for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))] + [b]
    return _solid(body,name,pts,[(0,1,2,3)]+[((i+1)%4,i,4) for i in range(4)],color,shade)


def rod(body,name,start,end,radius,color,fb=False):
    a, b = Vector(start), Vector(end)
    r = Vector((1,0,0)).rotation_difference(b-a).to_matrix()
    if fb:
        _proxy(body,name,'Cylinder',(a+b)/2,((b-a).length,radius*2,radius*2),color,r)
    pts = [p+r@Vector((0,radius*cos(i*pi/4),radius*sin(i*pi/4))) for p in (a,b) for i in range(8)]
    return _solid(body,name,pts,[tuple(reversed(range(8))),tuple(range(8,16))]+
                  [(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)],color)


def panel(body,name,points,color):
    return _solid(body,name,points,[tuple(range(len(points)))],color)


def disk(body,name,pos,rx,ry,color,fb=False):
    if fb:
        _proxy(body,name,'Ball',pos,(rx*2,ry*2,.024),color,Matrix.Identity(3))
    return panel(body,name,[(pos[0]+rx*cos(i*pi/8),pos[1]-ry*sin(i*pi/8),pos[2]) for i in range(16)],color)


def stroke(body,name,points,width,color,fb=False):
    for p,q in zip(points,points[1:]):
        a, b = Vector(p), Vector(q)
        v = b-a
        if v.length < .0001:
            continue
        if fb:
            _proxy(body,name,'Block',(a+b)/2,(v.length+width*.3,width,.014),color,
                   Vector((1,0,0)).rotation_difference(v).to_matrix())
        normal = Vector((-v.y,v.x,0)).normalized()*width/2
        if normal.length < .0001:
            normal = Vector((width/2,0,0))
        ext = v.normalized()*width*.23
        panel(body,name,[a+normal-ext,b+normal+ext,b-normal+ext,a-normal-ext],color)


def eye(side,iris,brow,style='normal',y=-.04):
    # Project the lid, iris and ink onto tangent planes, leaving space above for a hitai-ate.
    a = side*.433
    r = _rotation((0,-math.degrees(a),0))
    center = r @ Vector((0,y,-.631))
    def xy(x,h,d=0):
        return center + r @ Vector((x*side,h,-d))
    def line(name,pts,d,w,col):
        stroke(H,name,[xy(x,h,d) for x,h in pts],w,col)
    def spot(name,x,h,d,rx,ry,col,n=16):
        panel(H,name,[xy(x+rx*cos(i*2*pi/n),h+ry*sin(i*2*pi/n),d) for i in range(n)],col)
    pale = style == 'byakugan'
    if style == 'sage':
        spot('Pigment',0,.032,.0005,.205,.143,'DD5C2E')
    lid = [(-.157,.030),(-.08,.073),(.08,.097),(.172,.075),(.129,-.039),(.031,-.078),(-.105,-.06)]
    panel(H,'EyeWhite',[xy(x,h,.002) for x,h in lid],'FFF7EB')
    _proxy(H,'EyeWhite','Ball',center,(.335,.153,.044),'FFF7EB',r)
    spot('LimbalRing',0,.006,.005,.078,.080,'877B92' if pale else INK)
    spot('Iris',0,.006,.008,.067,.07,iris)
    _proxy(H,'Iris','Ball',xy(0,.004,.026),(.143,.144,.038),iris,r)
    if style == 'rinnegan':
        for i,rad in enumerate((.052,.041,.028,.018)):
            spot('Ripple',0,.006,.009+i*.0015,rad,rad,INK if i%2==0 else iris)
    if style == 'sharingan':
        for i in range(3):
            angle = i*2*pi/3
            spot('Tomoe',.047*sin(angle),.006+.047*cos(angle),.012,.012,.014,INK,8)
            line('Tail',[(.047*sin(angle),.006+.047*cos(angle)),
                         (.057*sin(angle+.42),.006+.057*cos(angle+.42))],.013,.008,INK)
    if style in ('mangekyo','eternal'):
        for i in range(3):
            angle = i*2*pi/3
            pts = [(.013,0),(.048,-.38),(.068,.18),(.05,.1),(.037,.65),(.022,1.6)]
            panel(H,'Pinwheel',[xy(rad*sin(angle+t),.006+rad*cos(angle+t),.012) for rad,t in pts],INK)
            if style == 'eternal':
                spot('InnerTomoe',.04*sin(angle),.006+.04*cos(angle),.014,.007,.012,'FF7B69',6)
    if not pale:
        rx, ry = {'sage':(.062,.017),'kcm':(.014,.057),'rinnegan':(.012,.012)}.get(style,(.028,.037))
        spot('Pupil',0,.006,.016,rx,ry,INK,12)
    spot('Catchlight',side*.028,.041,.018,.011,.011,'FFFFFF',8)
    line('Lid',lid[:4]+[(.20,.096)],.021,.027,INK)
    line('LowerLid',lid[3:]+[(-.147,-.007)],.021,.012,INK)
    line('Brow',[(-.174,.088),(-.064,.135),(.112,.177),(.184,.16)],.024,.037,brow)
    _proxy(H,'Brow','Block',xy(0,.128,.026),(.34,.042,.021),brow,r@_rotation((0,0,side*14)))


def mouth():
    stroke(H,'Nose',[(.018,-.153,-.632),(-.008,-.19,-.633),(.023,-.19,-.634)],.012,'A46450')
    stroke(H,'Mouth',[(.104,-.306,-.628),(.026,-.295,-.634),(-.061,-.298,-.632),(-.103,-.307,-.628)],.015,'512D34')
    stroke(H,'Lip',[(.03,-.345,-.627),(-.039,-.345,-.627)],.014,'BE8069')
    _proxy(H,'Mouth','Block',(0,-.30,-.635),(.18,.018,.018),'512D34',Matrix.Identity(3))


def band(color,symbol='leaf',slash=False,y=.29):
    # Round cloth, raised forged plate, rivets and engraved village emblem.
    ring = [(sin(i*pi/12),-cos(i*pi/12)) for i in range(25)]
    for i,(s,z) in enumerate(ring[:-1]):
        t,w = ring[i+1]
        for lo,hi,r,c in [(-.158,.158,.659,color),(-.177,-.157,.661,INK),(.158,.17,.661,INK)]:
            panel(H,'Headband',[(s*r,y+lo,z*r),(s*r,y+hi,z*r),(t*r,y+hi,w*r),(t*r,y+lo,w*r)],c)
    _proxy(H,'Band','Cylinder',(0,y,0),(.335,1.319,1.319),color,_rotation((0,0,90)))
    box(H,'Iron rim',(0,y,-.64),(.869,.327,.097),INK)
    box(H,'Steel',(0,y,-.686),(.828,.283,.048),'C1C7D2',fb=True)
    panel(H,'Glint',[(x,y+h,-.711) for x,h in ((-.4,.138),(.09,.138),(-.19,-.138),(-.4,-.138))],'DDE1E9')
    for s in (-1,1):
        for a in (-.082,.082):
            disk(H,'Rivet',(.352*s,y+a,-.715),.023,.023,'393D53')
    if symbol == 'leaf':
        pts = [(-.157,.095),(-.045,.063),(.035,.089),(.148,-.055),(.024,-.083),
               (-.03,-.078),(-.079,-.038),(-.081,.021),(-.039,.061),(.021,.059),(.052,.026),(.036,-.019),(0,-.019)]
        stroke(H,'Leaf',[(x,y+h,-.716) for x,h in pts],.023,INK)
    elif symbol == 'mist':
        for i in range(4):
            stroke(H,'Mist',[(x+(i-1.5)*.097,y+h,-.716) for x,h in ((.029,-.067),(-.005,-.012),(.004,.037),(-.029,.086))],.018,INK)
    if slash:
        stroke(H,'Gouge',[(-.408,y-.017,-.719),(.406,y+.014,-.719)],.026,INK,fb=True)


def sandals(color,skin):
    for side in ('Right','Left'):
        foot = side+'Foot'
        tint(foot,color)
        box(foot,'Sole',(0,-.116,-.038),(1.016,.086,1.11),INK)
        box(foot,'Open toe',(0,.012,-.515),(.70,.165,.092),skin,fb=True)
        box(foot,'Strap',(0,.12,-.50),(.96,.073,.121),color)
        for x in (-.215,-.079,.063,.216):
            stroke(foot,'Toes',[(x,-.06,-.564),(x,.066,-.564)],.013,'9E6754')
