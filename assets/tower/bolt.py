"""Blender 5.2, run from repository root. +X is flight, Y is lateral, Z is up."""
from pathlib import Path
import bpy
import math
from mathutils import Vector

root = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 60
scene.frame_start, scene.frame_end = 1, 55
scene.view_settings.view_transform = 'Standard'
scene.world = bpy.data.worlds.new('Slate')
scene.world.color = (.07,.095,.125)
inks = {}
for name, color in dict(Shadow=(.009,.05,.14), Body=(.02,.54,.94),
                        Core=(.96,1,1), Edge=(.36,.94,1)).items():
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color,1)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = nodes.new('ShaderNodeEmission')
    shader.inputs['Color'].default_value = (*color,1)
    mat.node_tree.links.new(shader.outputs[0], nodes['Material Output'].inputs[0])
    inks[name]=mat

def oval(name, tone, keys):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12)
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(inks[tone])
    for frame,x,y,z,length,width in keys:
        ob.location=(x,y,z)
        ob.scale=(length/2,width/2,width/2)
        ob.keyframe_insert(data_path='location',frame=frame)
        ob.keyframe_insert(data_path='scale',frame=frame)
    return ob

# Three nested tones, with a light leading edge. Paired streams curl round the axis.
flight = [
    oval('Mantle','Shadow',[(1,-.38,0,0,3.65,1.81),(13,-.5,0,0,4,1.95),(25,-.38,0,0,3.65,1.81)]),
    oval('Chakra','Body',[(1,-.06,0,.09,3.25,1.63),(13,-.2,0,.1,3.65,1.78),(25,-.06,0,.09,3.25,1.63)]),
    oval('Pearl','Core',[(1,.48,0,.22,2.25,1.33),(13,.35,0,.27,2.6,1.4),(25,.48,0,.22,2.25,1.33)]),
    oval('Wake','Body',[(1,-2.1,0,0,5.4,.84),(13,-2.6,0,0,6.8,.98),(25,-2.1,0,0,5.4,.84)])]
for side in [-1,1]:
    keys=[]
    for f in range(1,26,6):
        a=(f-1)*math.tau/24
        keys.append((f,-2.3+.34*math.sin(a),side*(.57+.17*math.cos(a)),.22+side*.5*math.sin(a),3.75+.65*math.cos(a),.27))
    flight.append(oval('Ribbon'+str(side),'Edge',keys))
hit = oval('Burst','Core',[(43,0,0,0,.35,.35),(46,0,0,0,2.35,2.35),(55,0,0,0,.03,.03)])
spark = oval('Petal','Edge',[(43,0,0,0,.1,.1),(46,1.2,0,0,2.08,.48),(50,2.08,0,0,1.1,.26),(55,2.7,0,0,.04,.04)])
charge = oval('Charge','Edge',[(1,0,0,0,1,1),(27,0,0,0,1.56,1.56),(33,0,0,0,1.86,1.86),(37,0,0,0,1,1)])
for ob in flight+[hit,spark,charge]:
    first,last=(1,25) if ob in flight else (43,55) if ob!=charge else (1,37)
    ob.hide_render=ob.hide_viewport=False
    for f,hidden in [(1,first>1),(first,False),(last+1,True)]:
        ob.hide_render=ob.hide_viewport=hidden
        for key in ['hide_render','hide_viewport']:
            ob.keyframe_insert(data_path=key, frame=f)
charge.location.y=3
charge.hide_render=True
charge.keyframe_insert(data_path='hide_render',frame=1)
charge.hide_viewport=True
charge.keyframe_insert(data_path='hide_viewport',frame=1)
for i in range(1,6):
    ob=spark.copy()
    scene.collection.objects.link(ob)
    pivot=bpy.data.objects.new('Ray',None)
    scene.collection.objects.link(pivot)
    pivot.rotation_euler.z=i*math.tau/6
    ob.parent=pivot
for label,frame in [('Pulse loop',1),('Contact',43)]:
    scene.timeline_markers.new(label,frame=frame)
bpy.ops.object.camera_add(location=(-1.85,-6,12))
camera=scene.camera=bpy.context.object
camera.rotation_euler=(Vector((-1.85,0,0))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type='ORTHO'
camera.data.ortho_scale=10
scene.render.engine='CYCLES'
scene.cycles.samples=2
scene.render.resolution_x,scene.render.resolution_y=640,360
scene.frame_set(9)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'TowerBolt.blend'),compress=True)

def sample(obj, start, end):
    frames=[]
    for frame in range(start,end+1,2):
        scene.frame_set(frame)
        values=[*obj.location,2*obj.scale.x,2*obj.scale.y]
        frames.append('{'+','.join(str(round(v,3)) for v in values)+'}')
    return '{'+','.join(frames)+'}'

rows=['--!strict','-- Blender 5.2, assets/tower/bolt.py. Forward, lateral, up, length, diameter.','return {']
for ob in flight+[hit,spark,charge]:
    start,end=(1,25) if ob in flight else (43,55) if ob!=charge else (1,37)
    rows.append('\t["'+ob.name+'"] = '+sample(ob,start,end)+',')
rows.append('}')
(root.parents[1]/'src/client/Controllers/Fx/TowerMotion.luau').write_text('\n'.join(rows)+'\n',encoding='utf8')
for f in (9,46):
    scene.frame_set(f)
    scene.render.filepath=str(root.parents[1]/'build'/f'TowerBolt{f}.png')
    bpy.ops.render.render(write_still=True)
