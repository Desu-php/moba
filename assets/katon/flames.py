"""Build editable Katon cels and repack their local Roblox surfaces.

Blender +Y is the direction of travel, +Z is up. Each piece uses one continuous
painted silhouette or a handful of intersecting sweeps, never per-face Parts.
Run with an open Katon.blend and -- --repack to export hand edits only.
"""
import bpy
import math
import sys
import importlib.util
sys.dont_write_bytecode = True
sys.path.insert(0,str(__import__('pathlib').Path(__file__).resolve().parent))
import embers
import struct
import xml.etree.ElementTree as ET
from mathutils import Vector
from math import pi, sin, cos, tau
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
scene = bpy.context.scene
V = Vector
UP, RIGHT, FWD = V((0,0,1)), V((1,0,0)), V((0,1,0))
INK, WINE, RED, VERM, AMBER, GOLD, HOT = '451725','9D1D23','E93717','FF641B','FF9C23','FFCF37','FFF19A'
colors = [INK,WINE,RED,VERM,AMBER,GOLD,HOT,'140F20','31223F','A686C7',
          '342F3B','665765','927973','CCAB89','690E25','D02133','FD4742','FF9270',
          '191E32','374258','A4BCD1']
objects = []

def face(indices, hue):
    faces.append(indices)
    paint.append(colors.index(hue))

def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for c in colors:
        mesh.materials.append(bpy.data.materials['#'+c])
    for p, idx in zip(mesh.polygons, paint):
        p.material_index = idx
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj['Katon'] = name
    objects.append(obj)
    verts.clear()
    faces.clear()
    paint.clear()

# Rings in arbitrary planes, explicitly shaded at the two shoulders and keel.
def sweep(points, axis1, axis2, palette, n=8, twist=0):
    start = len(verts)
    for i, (pt, r, h) in enumerate(points):
        for j in range(n):
            a = tau*j/n + twist*i
            verts.append(V(pt)+axis1*(r*cos(a))+axis2*(h*sin(a)))
        if i==0:
            continue
        k = start+(i-1)*n
        for j in range(n):
            a,b = k+j,k+(j+1)%n
            color = palette(i-1,j) if callable(palette) else palette[j%len(palette)]
            face((a,b,b+n,a+n),color)
    if points[0][1]>.001:
        face(tuple(reversed(range(start,start+n))), paint_color(palette,0))
    if points[-1][1]>.001:
        face(tuple(range(k+n,k+n*2)),paint_color(palette,len(points)-2))

def paint_color(palette,i):
    return palette(i,0) if callable(palette) else palette[0]

def jet(p, palette, n=8, twist=0):
    sweep([((x,y,z),w,h) for y,x,z,w,h in p],RIGHT,-UP,palette,n,twist)

def radial(angle):
    return RIGHT*cos(angle)+UP*sin(angle)

def wisp(angle, profile, shades, twist=.0, n=5):
    # (forward, lift, width, thickness) swept around the path of the flame.
    u = radial(angle)
    r = radial(angle+pi/2)
    pts = [(y*FWD+radial(angle+i*twist)*lift,w,h) for i,(y,lift,w,h) in enumerate(profile)]
    sweep(pts,r,u,shades,n)

def dragon():
    jet([(-2.4,0,0,.006,.004),(-1.4,0,.08,.32,.32),(-.64,0,0,.58,.59),
         (.2,0,.04,.62,.53),(.68,0,.02,.46,.33),(.99,0,.04,.43,.22),
         (1.37,0,.125,.39,.18),(1.49,0,.08,.24,.09)],
        [RED,VERM,AMBER,RED,VERM,GOLD,AMBER,VERM])
    # Angular lower jaw, dark open throat and four pairs of teeth.
    jet([(.15,0,-.17,.28,.12),(.72,0,-.42,.39,.094),(1.24,0,-.52,.31,.095),
         (1.42,0,-.49,.21,.045)],[WINE,RED,RED,AMBER,GOLD,AMBER],6)
    jet([(.37,0,-.17,.31,.04),(.84,0,-.28,.367,.14),(1.34,0,-.26,.274,.19)],[INK,WINE,INK,INK],4)
    for s in (-1,1):
        for j in range(3):
            y=1.27-.21*j
            sweep([((s*.31,y,-.01-.035*j),.079,.1),((s*.29,y-.048,-.34+.027*j),.002,.004)],
                  RIGHT,-FWD,[HOT,HOT,GOLD,HOT],4)
        # Swept horns, ink eye sockets, raised brow, incisive pale eye and nostril.
        for k in range(3):
            x=.35+.17*k
            jet([(-1.55+k*.32,s*(1.02+.14*k),.9-.54*k,.006,.005),
                 (-.72,s*.82,.67-.44*k,.128,.12),(-.18,s*.64,.47-.39*k,.2,.185),
                 (.57,s*.36,.24-.15*k,.11,.082)],[RED,VERM,AMBER,GOLD,AMBER,VERM],6)
        for off,col,w,z in [(0,INK,.135,.12),(.04,HOT,.062,.124)]:
            jet([(-.082,s*(.63+off),.407,.018,.02),(.29,s*(.58+off),.28,w,w),
                 (.752,s*(.41+off),z,.012,.01)],[col],5)
        jet([(-.54,s*.912,.81,.01,.01),(.1,s*.61,.499,.18,.11),(.69,s*.346,.21,.106,.087),
             (1.056,s*.21,.21,.008,.006)],[WINE,RED,AMBER,HOT,GOLD,VERM],6)
        jet([(1.17,s*.34,.245,.01,.01),(1.306,s*.269,.262,.069,.037),
             (1.44,s*.19,.217,.006,.004)],[INK],5)
    for j in range(10):
        v = .45*cos(4*j)
        wisp(tau*j/10,[(.12,.4,.14,.09),(-.43,.6,.26,.218),(-.78,.83,.264,.118),
              (-1.34,.61,.16,.138),(-1.74+v,.65,.11,.062),(-2.34+v,.25,.003,.002)],
             [AMBER,GOLD,VERM,RED,WINE],.12)
    finish("Dragon")

def shuriken():
    for j in range(4):
        a=j*pi/2
        u=V((cos(a),sin(a),0))
        v=V((-sin(a),cos(a),0))
        sweep([(u*x+v*y,w,h) for x,y,w,h in [(.086,0,.18,.082),(.31,.04,.225,.08),
             (.91,-.035,.009,.005)]],v,UP,['374258','191E32','A4BCD1','191E32'],4)
        sweep([(u*x+v*y,w,w*.8) for x,y,w in [(.31,.072,.06),(.58,.145,.174),
              (.78,.28,.142),(.82,.59,.089),(.66,.82,.04),(.38,1,.002)]],
              (u-v).normalized(),UP,[RED,AMBER,HOT,VERM,WINE],5,.23)
    finish('Shuriken')

def create():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global scene, verts, faces, paint
    scene = bpy.context.scene
    verts, faces, paint = [], [], []
    for c in colors:
        mat = bpy.data.materials.new('#'+c)
        mat.use_nodes=True
        val=tuple((v/255)**2.2 for v in bytes.fromhex(c))+(1.,)
        mat.diffuse_color=val
        nt=mat.node_tree
        emission=nt.nodes.new('ShaderNodeEmission')
        emission.inputs[0].default_value=val
        nt.links.new(emission.outputs[0],nt.nodes['Material Output'].inputs[0])
    dragon()
    shuriken()
    plates=embers.setup(scene)
    cam=bpy.data.objects.new('Katon',bpy.data.cameras.new('Plates'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.data.type='ORTHO'
    cam.data.ortho_scale=12
    cam.location=(0,0,16)
    for i,p in enumerate(plates):
        p.location=(-4+4*(i%3),2.85-2.95*(i//3),0)
        p.scale=(2.03,1.32,1) if i==1 else (1.52,1.52,1)
    objects[0].location=(-1.55,-3,0)
    objects[0].rotation_euler=(1.18,0,-1.56)
    objects[1].location=(2.2,-3,0)
    for k in range(1,66,4):
        objects[1].rotation_euler.z=tau*(k-1)/16
        objects[1].keyframe_insert('rotation_euler',frame=k)
    scene.frame_start,scene.frame_end=1,64
    scene.render.fps=20
    scene.frame_set(1)
    scene.render.engine='CYCLES'
    scene.cycles.samples=4
    scene.cycles.use_denoising=False
    scene.world=bpy.data.worlds.new('Ink')
    scene.world.use_nodes=True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.01,.02,.04,1)
    scene.view_settings.view_transform='Standard'
    scene.render.resolution_x,scene.render.resolution_y=1200,960
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='JPEG'
    scene.render.image_settings.quality=95
    scene.render.filepath='//Katon.jpg'
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.type='MATERIAL'
            area.spaces.active.shading.light='FLAT'
            area.spaces.active.overlay.show_overlays=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Katon.blend'))

def pack():
    (ROOT/"build").mkdir(exist_ok=True)
    # Reuse the same binary encoder as the costumes, without their bone transforms.
    spec=importlib.util.spec_from_file_location('costume', ROOT/'assets/madara/model/export_runtime.py')
    encoder=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(encoder)
    xml=ET.Element('roblox',version='4')
    root=encoder.item(xml,'KatonMedia')
    surfaces=encoder.item(root,'Surfaces')
    for ob in sorted(scene.objects,key=lambda o:o.name):
        if 'Katon' not in ob: continue
        mesh=ob.data
        mesh.calc_loop_triangles()
        tris=[]
        for tri in mesh.loop_triangles:
            rgb=bytes.fromhex(mesh.materials[tri.material_index].name[1:7])
            color=encoder.PALETTE.setdefault(rgb,len(encoder.PALETTE))
            points=[]
            for idx in tri.vertices:
                x,y,z=mesh.vertices[idx].co
                points.append(V((x,z,-y)))
            normal=(points[1]-points[0]).cross(points[2]-points[0])
            if normal.length>.0000001:
                tris.append((points,normal.normalized(),color))
        _,data=encoder.encode(tris)
        encoder.packed(surfaces,ob['Katon'],data)
        print(ob.name,struct.unpack_from('<HH',data))
    assert 0<len(encoder.PALETTE)<=64
    swatches=list(encoder.PALETTE)+[bytes(3)]*(64-len(encoder.PALETTE))
    pixels=b''.join(swatches[y//16*8+x//16]+b'\xff' for y in range(128) for x in range(128))
    encoder.packed(root,'Pixels',struct.pack('<HH',128,128)+pixels)
    bpy.ops.render.render(write_still=True)
    for name,sheet in zip(['Breath','Fallout','Aura'],embers.bake(scene,ROOT)):
        encoder.packed(root,name,sheet.tobytes())
    ET.indent(xml)
    # Preview work stays isolated. This folder is not mounted by Rojo.
    (ROOT/'build/KatonMedia.rbxmx').write_bytes(ET.tostring(xml,encoding='utf-8'))

if '--repack' not in sys.argv:
    create()
pack()
