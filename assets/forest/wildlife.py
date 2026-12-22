"""Blender 5.2. Author low-poly wildlife in studs, Y up, facing -Z.
Run from the repository root. No upload, no server geometry, no external texture.
"""
import json
import math
import struct
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

import bpy
from mathutils import Euler, Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'assets/madara/model'))
from export_runtime import AXES, encode, item, packed

INK, BONE, CREAM = '231D31', 'F6DFAC', 'FFF2CD'
SUN, RED, RUST = 'FFBD41', 'CB4D3C', '813139'
SIDES = (-1, 1)
HEAD, BODY = 'head0', 'body0'
palette = {}
fallback = []
objects = {}
xml = ET.Element('roblox', version='4')
library = item(xml, 'WildlifeMedia')


def material(rgb):
    key = '#' + rgb
    mat = bpy.data.materials.get(key)
    if not mat:
        mat = bpy.data.materials.new(key)
        mat.diffuse_color = [((x/255+.055)/1.055)**2.4 for x in bytes.fromhex(rgb)] + [1]
    return mat


def proxy(group, form, pos, size, color, rot):
    fallback.append([group, form, color, [round(v, 5) for v in size],
                     [round(x, 5) for x in (*pos, *(v for row in rot for v in row))]])


def solid(group, name, verts, faces, color, shade):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([AXES @ v for v in verts], [], faces)
    mesh.materials.append(material(color))
    if shade:
        mesh.materials.append(material(shade))
        for poly in mesh.polygons:
            if poly.normal.dot(Vector((-.32, -.45, .82))) < -.04:
                poly.material_index = 1
    ob = bpy.data.objects.new(name, mesh)
    folder.objects.link(ob)
    ob['Surface'] = group
    objects.setdefault(group, []).append(ob)


def shell(group, pos, size, color, shade=None, rot=(0,0,0), *, fb=True, n=8, flat=.69):
    # Wide rectangular crown, cut corners and a crisp, darker underside.
    r = Euler(rot, 'XYZ').to_matrix()
    if fb:
        proxy(group, 'Oval', pos, size, color, r)
    verts, faces = [], []
    for h, radius in ((-1,.54), (-.41,.98), (.43,1), (1,flat)):
        for i in range(n):
            a = (i+.5)*math.tau/n
            u = radius / math.cos(math.pi/n)
            v = (u*math.sin(a), h, u*math.cos(a))
            verts.append(Vector(pos)+r @ Vector(s*d*.5 for s,d in zip(size,v)))
    for i in range(n):
        j = (i+1)%n
        for k in range(0,3*n,n):
            faces.append((k+i,k+j,k+j+n,k+i+n))
    faces += [tuple(reversed(range(n))), tuple(range(3*n,4*n))]
    solid(group, 'Carapace', verts, faces, color, shade)


def span(group, a, b, width, end, color, shade=None, *, fb=True, depth=1, n=6):
    # All horns, plates, legs and ink marks taper towards their last ring.
    a, b = Vector(a), Vector(b)
    delta = b-a
    r = Vector((1,0,0)).rotation_difference(delta).to_matrix()
    if fb:
        d = (width+end)*.5
        proxy(group, 'Block', (a+b)/2, (delta.length,d,d*depth), color, r)
    verts = []
    for point,w in ((a,width),(b,end)):
        for i in range(n):
            t = (i+.5)*math.tau/n
            verts.append(point+r @ Vector((0,w*.5*math.cos(t),depth*w*.5*math.sin(t))))
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    for i in range(n):
        j = (i+1)%n
        faces.append((i,j,j+n,i+n))
    solid(group, 'Taper', verts, faces, color, shade)


def eyes(x,y,z,w, frog=False):
    for side in SIDES:
        p = (x*side,y,z)
        r = (.22, -.34*side, 0 if frog else .31*side)
        shell(HEAD,p,(w*1.23,w*.96,.54*w),INK,rot=r,fb=False,n=6)
        shell(HEAD,(side*x,y+.03,z-w*.11),(w,w*.75,w*.5),SUN,rot=r,n=6)
        slit = (.79,.19) if frog else (.25,.62)
        shell(HEAD,(side*x,y+.07*w,z-w*.33),(w*slit[0],w*slit[1],w*.17),INK,rot=r,n=4)
        shell(HEAD,(side*x+w*.14,y+w*.22,z-w*.38),(.13*w,)*3,CREAM,n=4,fb=False)


def toad():
    green, moss, lime = '87A74E', '3B624A', 'BED66C'
    shell(BODY,(0,1.24,.27),(3.48,2.38,3.28),moss,'274339')
    shell(BODY,(0,1.21,-.66),(2.74,2.04,2.07),BONE,'C79562')
    shell(HEAD,(0,2.18,-.73),(3.64,1.45,2.56),green,moss)
    shell(HEAD,(0,1.96,-1.21),(3.22,.22,1.98),INK)
    shell(HEAD,(0,1.75,-1.17),(3.21,.45,2.07),BONE,'CD9767')
    # Paired temple stripes and ochre back markings are visible in the lane view.
    for s in SIDES:
        shell(HEAD,(s,2.73,-1.08),(1.23,1.22,1.27),green,moss)
        span(HEAD,(1.02*s,3.35,-1.22),(1.11*s,2.78,.17),.34,.16,RED,RUST)
        span(HEAD,(1.43*s,2.57,-1.75),(1.71*s,2.04,-1.66),.36,.14,RED)
        shell('leg'+str(-s),(s*1.64,1.04,.86),(1.62,1.91,2.36),green,moss,(.38,0,s*.25))
        g = 'leg'+str(s)
        span(g,(1.24*s,1.74,-.66),(1.46*s,.25,-1.26),.98,.64,moss,'274339')
        for j in range(-1,2):
            span(g,(1.42*s,.26,-1.27),(s*1.49+j*.51,.18,-2.06+abs(j)*.17),.32,.21,lime,moss)
        for j in range(3):
            shell(BODY,(s*.69,2.51-j*.18,.52+j*.44),(.45,.28,.51),lime,moss,fb=j==1,n=6)
    eyes(1.03,2.94,-1.57,.95,True)
    # Knotted red cord and brass clasp around the shoulder.
    shell(BODY,(0,1.8,.15),(3.55,.45,3.17),RED,RUST)
    shell(BODY,(0,1.6,-1.73),(.69,.49,.26),SUN,'AD6739',n=6)
    for s in SIDES:
        span(BODY,(0,1.58,-1.82),(s*1.42,1.88,-1.26),.36,.26,RED,RUST)
        span(BODY,(0,1.54,-1.82),(s*.25,.97,-1.77),.18,.15,RUST)
        span(HEAD,(.36*s,2.45,-2.04),(.49*s,2.37,-2.02),.12,.05,INK,fb=False)
        span('leg'+str(-s),(s*2.04,1.96,.93),(s*1.83,1.87,.23),.24,.16,moss,fb=False)
        span('leg'+str(-s),(s*2.22,1.78,1.16),(s*2.32,1.4,.18),.24,.12,moss,fb=False)


def snake(boss):
    base,shade,band = ('724883','3C2D58','DF9C46') if boss else ('398066','244749','AAD15F')
    h = .92 if boss else 0
    for j in range(12):
        w = 1.44-.09*j
        y = max(w*.48,2.31+h-j*.55)
        z = -1.12+j*.51
        g = 'coil'+str(j)
        color = band if j%3==1 else base
        shell(g,(0,y,z),(w,w+(.09 if j<5 else 0),1.33-j*.022),color,shade,(.55 if j<4 else 0,0,0))
        if j>=4:
            for s in SIDES:
                span(g,(0,y+.53*(w+.06),z-.26),(s*w*.43,y+w*.47,z+.1),w*.29,.06,shade,fb=False)
    shell(HEAD,(0,2.64+h,-1.79),(2.06,1.29,2.03),base,shade,flat=.83)
    shell(HEAD,(0,2.32+h,-2.14),(1.88,.44,1.64),INK)
    shell(HEAD,(0,2.18+h,-2.1),(1.85,.51,1.73),BONE,'BF986C')
    for s in SIDES:
        if boss:
            # Folded, ink-edged cobra hood with large eye marks on each lobe.
            shell('coil0',(s*1.05,2.83,-.96),(1.91,3.38,.81),shade,INK,(0,s*.32,-s*.49))
            shell('coil0',(s*1.26,3.22,-1.23),(1.3,2.4,.61),band,'A96642',(0,s*.32,-s*.49))
            shell('coil0',(s*1.41,3.41,-1.47),(.64,1.36,.27),INK,rot=(0,s*.32,-s*.49))
            span(HEAD,(s*.73,3.76,-1.46),(s*1.31,4.68,-.56),.53,.04,BONE,'BE8549')
        span(HEAD,(s*.52,2.42+h,-2.8),(s*.46,1.69+h,-2.65),.3,.03,CREAM,'D9BB8C')
        span(HEAD,(s*.14,2.86+h,-2.81),(s*1.11,3.12+h,-2.13),.14,.49,shade,INK)
        span(HEAD,(0,3.28+h,-2.24),(s*.67,3.3+h,-1.47),.23,.11,band)
        span(HEAD,(0,2.29+h,-3.16),(s*.2,2.34+h,-3.59),.09,.03,RED,fb=False)
    span(HEAD,(0,2.29+h,-2.86),(0,2.29+h,-3.23),.13,.1,RED,fb=False)
    eyes(.64,2.72+h,-2.68,.48)


def leech():
    for j in range(8):
        w = 1.43-.016*(j-2)**2
        g = 'segment'+str(j)
        y,z = w*.48+1.04*math.exp(-j*.65),-1.4+j*.49
        shell(g,(0,y,z),(w,w,1.23),'69344D' if j%2 else '96455B','47223C',(.64/(j+1),0,0))
        span(g,(-w*.33,y+.47*w,z),(w*.33,y+.47*w,z),.23,.23,'EC9065',fb=j%2==0)
    shell(HEAD,(0,1.68,-1.92),(1.83,.79,1.84),'DD705D',RUST,(math.pi/2,0,0))
    shell(HEAD,(0,1.68,-2.15),(1.48,.59,1.5),INK,rot=(math.pi/2,0,0))
    for j in range(9):
        a = j*math.tau/9
        def ray(r,z):
            return math.sin(a)*r,1.68+math.cos(a)*r,z
        span(HEAD,ray(.69,-2.37),ray(.16 if j%3==0 else .39,-2.57),.31,.03,BONE,'C37955',fb=j%3==0)


def centipede():
    for j in range(9):
        z,y,w = -1.75+j*.56,.55+1.1*math.exp(-j*.81),1.51-.009*j*j
        g = 'segment'+str(j)
        shell(g,(0,y,z),(w,1,.99),RED if not j else '453449',INK,(.72/(j+1),0,0))
        span(g,(0,y+.43,z-.16),(0,y+.68,z+.37),.52,.08,'DE7841',RUST,fb=j%2==0)
        for s in SIDES:
            if not j:
                span(HEAD,(s*.48,1.55,-2.04),(s*.22,1.34,-2.96),.38,.04,BONE,'C07749')
                span(HEAD,(s*.39,2.02,-1.96),(s*1.2,2.76,-2.57),.17,.06,RED)
            else:
                leg = g
                knee = (s*w*.87,.6,z+.18)
                span(leg,(s*w*.33,y,z),knee,.29,.2,'CE623B',RUST)
                span(leg,knee,(s*w*1.08,.05,z-.11),.24,.04,'E49843',RUST,fb=False)
    eyes(.39,1.79,-2.18,.39)


def spider():
    plum = '634167'
    shell(BODY,(0,1.61,.82),(2.79,2.33,3.29),plum,'412A47')
    shell(HEAD,(0,1.26,-1),(2.04,1.46,1.9),'39293F',INK)
    for s in SIDES:
        for z in (-1,1):
            span(BODY,(s*.06,2.81,.81),(s*.81,2.64,.81+z*.95),.41,.21,'F05C45',RUST)
        for j in range(1,5):
            z = j*.78-1.93
            g = 'leg'+str(j*s)
            knee = (s*(2.22-.23*abs(z)),2.09,z*1.54)
            span(g,(.68*s,1.39,z*.76),knee,.55,.29,plum,INK)
            span(g,knee,(s*2.85,.04,z*2.06),.48,.07,INK)
            shell(g,knee,(.52,.52,.56),RED,RUST,n=5,fb=False)
        span(HEAD,(s*.46,1.16,-1.78),(s*.23,.44,-2.09),.35,.05,BONE,'C37955')
    eyes(.31,1.54,-1.92,.47)
    eyes(.76,1.63,-1.65,.28)

def tiger():
    coat, shade = 'E59442', 'A64E35'
    shell(BODY,(0,1.81,.15),(2.04,1.94,4.02),coat,shade)
    shell(BODY,(0,1.98,-1.14),(2.36,2.26,2.17),coat,shade)
    shell(HEAD,(0,2.46,-2),(2.45,2.07,1.98),coat,shade)
    for s in SIDES:
        shell(HEAD,(.86*s,3.32,-1.89),(.72,.83,.47),INK,n=6)
        shell(HEAD,(.86*s,3.37,-2.05),(.46,.48,.29),BONE,n=5,fb=False)
        span(HEAD,(.68*s,2.2,-2.53),(1.57*s,1.84,-2.39),1.01,.1,BONE,'BB7844')
        shell(HEAD,(.37*s,2.15,-2.93),(.88,.63,.56),CREAM,'D2925B')
        span(HEAD,(.55*s,2.11,-3.01),(.49*s,1.45,-3.08),.23,.03,BONE)
        span(HEAD,(.14*s,2.64,-3.02),(1.08*s,3.02,-2.63),.21,.18,INK)
        for j in range(2):
            span(HEAD,(1.29*s,2.69-j*.33,-2.22),(.8*s,2.45-j*.24,-2.86),.34,.07,INK,fb=False)
        for j in range(4):
            z = -.92+j*.84
            y = 3.12 if j<=1 else 2.78
            span(BODY,(s*.09,y,z),(s*1.01,y-.22,z+(-1)**j*.28),.32,.12,INK)
            span(BODY,(s*1.01,y-.22,z+(-1)**j*.28),(1.03*s,1.94,z),.21,.05,INK,fb=False)
        for k in SIDES:
            g = 'paw1' if k==-1 and s==1 else 'leg'+str(s*(1 if k<0 else 2))
            span(g,(s*.75,2.09,k*1.3),(s*.81,.36,k*1.33),1.27,.72,coat,shade)
            shell(g,(s*.79,.36,k*1.31-.26),(.87,.65,1.14),BONE,'C37C47')
    for j in range(3):
        span(HEAD,(-.58+j*.12,3.49-.15*j,-2.15-.31*j),(.58-j*.12,3.49-.15*j,-2.15-.31*j),.18,.18,INK)
    shell(HEAD,(0,2.43,-3.13),(.55,.29,.31),INK,n=5)
    eyes(.5,2.59,-2.95,.53)
    for s in SIDES:
        for j in range(3):
            span(HEAD,(s*.47,2.23-j*.09,-3.19),(s*1.31,2.18-j*.16,-3.12),.036,.012,INK,fb=False,n=4)
        for j in range(2):
            span(HEAD,(s*1.16,2.75+j*.31,-1.48),(s*.77,3.55,-1.81-j*.19),.13,.26,INK,fb=False)
    for j in range(7):
        span('tail'+str(j+1),(0,1.69+.033*j*j,1.58+.39*j),
             (0,1.69+.033*(j+1)**2,2.09+.39*j),.44,.38,INK if j%2==0 else coat)


def gorilla():
    gray, fur, muzzle = '8B8291', '44394D', '786076'
    shell(BODY,(0,2.69,.22),(3.53,3.54,2.71),fur,INK,(-.32,0,0))
    shell(BODY,(0,3.54,.49),(4.47,2.62,2.52),gray,fur)
    shell(BODY,(0,2.83,-.94),(3.04,2.33,1.23),muzzle,fur)
    shell(HEAD,(0,4.37,-.84),(2.59,2.66,2.14),fur,INK)
    shell(HEAD,(0,4.47,-1.64),(2.19,1.69,1.02),INK)
    shell(HEAD,(0,3.87,-1.97),(1.97,1.29,1.24),muzzle,fur)
    shell(HEAD,(0,3.75,-2.44),(1.49,.24,.47),INK)
    shell(HEAD,(0,4.18,-2.38),(1.06,.59,.69),fur,INK)
    for j in range(-1,2):
        span(HEAD,(j*.5,5.52,-1.13),(j*.74,6.02-abs(j)*.26,.04),.65,.07,gray,fur)
    eyes(.49,4.62,-2.13,.45)
    for s in SIDES:
        shell(HEAD,(s*.23,4.2,-2.69),(.23,.19,.16),INK,n=5,fb=False)
        span(HEAD,(s*.04,4.75,-2.22),(s*1.23,5.13,-1.99),.34,.43,gray,fur)
        shell(HEAD,(s*1.24,4.42,-.89),(.55,.71,.42),muzzle,fur,n=6)
        span(HEAD,(s*.62,3.66,-2.51),(s*.55,4.18,-2.75),.34,.05,CREAM,'B88258')
        g = 'leg'+str(s)
        shell(g,(s*.91,1.29,.88),(1.6,2.43,1.79),fur,INK,(.37,0,0))
        shell(g,(s*.94,.42,.65),(1.37,.82,2.07),INK)
        g = 'arm'+str(s)
        shell(g,(s*2.1,3.38,-.23),(2.29,2.42,2.49),gray,fur)
        for j in range(3):
            span(g,(s*2.26,4.03,-.91+j*.63),(s*3.57,3.16,-.77+j*.69),1.15,.09,gray,fur,fb=j==1)
        span(g,(s*2.22,3.46,-.26),(s*2.83,1.42,-1.56),2.29,1.97,fur,INK)
        shell(g,(s*2.7,1.73,-1.39),(1.91,.79,1.87),RUST,INK,(.42,0,s*.17))
        shell(g,(s*2.71,1.87,-1.35),(1.99,.28,1.92),SUN,'A96940',(.42,0,s*.17))
        shell(g,(s*2.63,.78,-1.97),(1.83,1.52,1.69),INK)
        for j in range(-1,2):
            shell(g,(s*2.63+j*.5,.6,-2.58),(.56,1.13,.62),muzzle,fur,n=6)


def pack(key):
    node = item(library,key)
    mounts, surfaces = item(node,'Centers'), item(node,'Surfaces')
    total = 0
    for name, parts in sorted(objects.items()):
        triangles = []
        for ob in parts:
            mesh = ob.data
            mesh.calc_loop_triangles()
            for tri in mesh.loop_triangles:
                rgb = bytes.fromhex(mesh.materials[tri.material_index].name[1:])
                color = palette.setdefault(rgb, len(palette))
                pts = [AXES @ mesh.vertices[i].co for i in tri.vertices]
                normal = (pts[1]-pts[0]).cross(pts[2]-pts[0])
                assert normal.length > 1e-8
                triangles.append((pts,normal.normalized(),color))
        center, source = encode(triangles)
        assert struct.unpack_from('<H',source,2)[0] == len(triangles)
        packed(surfaces,name,source)
        item(mounts,name,','.join(f'{x:.6f}' for x in center))
        total += len(triangles)
    assert len(palette)<=64 and total<=3200 and len(fallback)<=55
    assert {row[0] for row in fallback}==set(objects)
    colors = list(palette)+[bytes(3)]*(64-len(palette))
    pixels = b''.join(colors[y//16*8+x//16]+b'\xff' for y in range(128) for x in range(128))
    packed(node,'Pixels',struct.pack('<HH',128,128)+pixels)
    item(node,'Fallback',json.dumps(fallback,separators=(',',':')))
    print(key,'triangles',total,'surfaces',len(objects),'proxy',len(fallback),flush=True)


def sheet(scene):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 12
    scene.cycles.max_bounces = 0
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = 'Standard'
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 95
    scene.render.resolution_x = 1728
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('Parchment')
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.89,.85,.76,1)
    scene.render.use_freestyle = True
    sets = bpy.context.view_layer.freestyle_settings.linesets
    lines = sets[0] if len(sets) else sets.new('Ink')
    lines.select_silhouette = True
    lines.select_contour = True
    lines.select_external_contour = True
    lines.select_crease = False
    lines.select_border = False
    if lines.linestyle is None:
        lines.linestyle = bpy.data.linestyles.new('Ink')
    lines.linestyle.color = (.028,.023,.048)
    lines.linestyle.thickness = 1.13
    for mat in bpy.data.materials:
        mat.use_nodes = True
        t = mat.node_tree
        t.nodes.clear()
        shader = t.nodes.new('ShaderNodeEmission')
        normal = t.nodes.new('ShaderNodeNewGeometry')
        sun = t.nodes.new('ShaderNodeVectorMath')
        sun.operation = 'DOT_PRODUCT'
        sun.inputs[1].default_value = (-.37,-.53,.76)
        t.links.new(normal.outputs['Normal'],sun.inputs[0])
        tint = t.nodes.new('ShaderNodeValToRGB')
        ramp = tint.color_ramp
        ramp.elements[0].color = tuple(v*.61 for v in mat.diffuse_color[:3])+(1,)
        ramp.elements[1].color = tuple(v*1.09 for v in mat.diffuse_color[:3])+(1,)
        ramp.elements.new(.34).color = tuple(v*.94 for v in mat.diffuse_color[:3])+(1,)
        t.links.new(sun.outputs['Value'],tint.inputs[0])
        t.links.new(tint.outputs[0],shader.inputs[0])
        t.links.new(shader.outputs[0],t.nodes.new('ShaderNodeOutputMaterial').inputs['Surface'])
    cam = bpy.data.objects.new('Study', bpy.data.cameras.new('Study'))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 37
    for title, elevation in [('Front',18),('Top',58)]:
        t = math.radians(elevation)
        cam.location = (0,-52*math.cos(t),52*math.sin(t))
        cam.rotation_euler = (math.pi/2-t,0,0)
        for i,group in enumerate(scene.collection.children):
            x = (i%4-1.5)*9.1
            y = (4.64 if i<4 else -4.64)/math.sin(t)
            scale = (1.48,1.08,1.36,.89,1.04,1.02,1,.94)[i]
            for ob in group.objects:
                ob.matrix_world = (Matrix.Translation((x,y,-1.74*scale)) @
                                   Matrix.Rotation(.39,4,'Z') @ Matrix.Scale(scale,4))
        scene.render.filepath = str(ROOT / 'docs/forest' / ('Wildlife-'+title+'.jpg'))
        bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for kind, builder in [('Leech',leech),('Centipede',centipede),('Toad',toad),('Spider',spider),
                      ('Tiger',tiger),('Viper',lambda:snake(False)),('CaveSerpent',lambda:snake(True)),('Gorilla',gorilla)]:
    folder = bpy.data.collections.new(kind)
    scene.collection.children.link(folder)
    objects.clear()
    palette.clear()
    fallback.clear()
    builder()
    pack(kind)
ET.indent(xml)
(ROOT/'src/client/Controllers/WildlifeMedia.rbxmx').write_bytes(ET.tostring(xml,encoding='utf-8'))
if '--gallery' in sys.argv:
    sheet(scene)
