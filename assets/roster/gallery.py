"""Blender orthographic costume sheets, loaded from actual production files."""
import bpy, math, sys
from mathutils import Matrix,Vector
from pathlib import Path
from types import SimpleNamespace
from datetime import datetime
root=Path.cwd()
out=root/'docs/art'
src=root/'assets/roster'
work=root/'build/roster'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
quick='test' in args
inked='clean' not in args
if quick or 'proof' in args:out=work
together=['OrangeNinja','Sasuke','Nagato','Obito','Guy','Neji','Itachi','Zabuza']
forms=['OrangeNinja','Sage','KCM','Rikudo']
params={'Front':(together,0,4),'Back':(together,180,5),'Top':(together,-19,49),'Forms':(forms,-30,8)}
out.mkdir(parents=True, exist_ok=True)
for key,(batch,az,el) in params.items():
    if any(x in params for x in args) and key not in args:continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    opt=SimpleNamespace(quick=quick)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 3 if opt.quick else 12
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.cycles.use_adaptive_sampling = False
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1


    def srgb(rgb):
        return tuple(x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4 for x in [c/255.0 for c in rgb])


    def rgba(rgb):
        return (*srgb(rgb), 1.)


    paper = (241, 237, 225)
    ink = (26, 29, 44)
    scene.world = bpy.data.worlds.new("Paper")
    scene.world.color = srgb(paper)
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs[0].default_value = rgba(paper)
    layers = {}
    materials = {}


    def collection(name):
        if name not in layers:
            cl = bpy.data.collections.new(name)
            scene.collection.children.link(cl)
            layers[name] = cl
        return layers[name]


    def ramp(t, stops):
        n = t.nodes.new("ShaderNodeValToRGB")
        r = n.color_ramp
        r.interpolation = "LINEAR"
        r.elements.remove(r.elements[1])
        for i, (pos, col) in enumerate(stops):
            element = r.elements[0] if i == 0 else r.elements.new(pos)
            element.position = pos
            element.color = (*col, 1.)
        return n


    def paint(rgb, shadow=False):
        key = "Ground" if shadow else "#%02x%02x%02x" % tuple(round(x) for x in rgb)
        if key in materials:
            return materials[key]
        mat = materials[key] = bpy.data.materials.new(key)
        mat.diffuse_color = rgba(rgb)
        mat.use_nodes = True
        t = mat.node_tree
        t.nodes.clear()
        shader = t.nodes.new("ShaderNodeEmission")
        shader.location = (450, 0)
        final = t.nodes.new("ShaderNodeOutputMaterial")
        final.location = (670, 0)
        t.links.new(shader.outputs[0], final.inputs["Surface"])
        if shadow:
            coord = t.nodes.new("ShaderNodeTexCoord")
            coord.location = (-600, 0)
            dist = t.nodes.new("ShaderNodeVectorMath")
            dist.operation = "DISTANCE"
            dist.inputs[1].default_value = (.5, .5, .5)
            dist.location = (-390, 0)
            t.links.new(coord.outputs["Generated"], dist.inputs[0])
            r = ramp(t, [(0, srgb((148, 137, 128))), (.28, srgb((177, 166, 154))), (.402, srgb((208, 195, 176))), (.49, srgb(paper))])
            t.links.new(dist.outputs["Value"], r.inputs[0])
            t.links.new(r.outputs[0], shader.inputs[0])
        else:
            geo = t.nodes.new("ShaderNodeNewGeometry")
            geo.location = (-750, 0)
            dot = t.nodes.new("ShaderNodeVectorMath")
            dot.operation = "DOT_PRODUCT"
            dot.location = (-550, 0)
            dot.inputs[1].default_value = Vector((-.35, -.55, .76)).normalized()
            t.links.new(geo.outputs["Normal"], dot.inputs[0])
            mapping = t.nodes.new("ShaderNodeMath")
            mapping.operation = "MULTIPLY_ADD"
            mapping.inputs[1].default_value = .5
            mapping.inputs[2].default_value = .5
            mapping.location = (-340, 0)
            t.links.new(dot.outputs["Value"], mapping.inputs[0])
            tone = srgb(rgb)
            stops = [(0, (.46,.49,.60)), (.53, (.72,.74,.84)), (.54, (.855,.86,.92)), (.78, (1.,.997,.989)), (1., (1.15,1.125,1.08))]
            r = ramp(t, [(p, [x*y for x,y in zip(tone, mul)]) for p, mul in stops])
            t.links.new(mapping.outputs[0], r.inputs[0])
            if opt.quick:
                t.links.new(r.outputs[0], shader.inputs[0])
            else:
                ambient = t.nodes.new("ShaderNodeAmbientOcclusion")
                ambient.location = (0, -245)
                ambient.inputs["Distance"].default_value = .24
                ambient.samples = 3
                mix = t.nodes.new("ShaderNodeMixRGB")
                mix.location = (265, 0)
                mix.blend_type = "MULTIPLY"
                mix.inputs[0].default_value = .29
                t.links.new(r.outputs[0], mix.inputs[1])
                t.links.new(ambient.outputs[0], mix.inputs[2])
                t.links.new(mix.outputs[0], shader.inputs[0])
        return mat
    scene.cycles.samples=7 if quick else 12
    scene.render.image_settings.file_format='JPEG'
    scene.render.image_settings.quality=96
    scene.render.filepath=str(out/('Roster-'+key+'.jpg'))
    scene.render.resolution_x=1520 if quick else 2840
    scene.render.resolution_y=round(scene.render.resolution_x*(.354 if len(batch)==4 else .706))
    cam=bpy.data.cameras.new('Lookbook')
    cam.type='ORTHO'
    cam.ortho_scale=22.29
    eye=bpy.data.objects.new('Lookbook',cam)
    collection('Studio').objects.link(eye)
    scene.camera=eye
    ray=Vector((0,-math.cos(math.radians(el)),math.sin(math.radians(el))))
    eye.location=ray*41
    rot=(-ray).to_track_quat('-Z','Y')
    eye.rotation_euler=rot.to_euler()
    groups={}
    for hero in batch:
        path=src/(hero+'-R15.blend')
        stamp=datetime.fromtimestamp(path.stat().st_mtime)
        print(key,hero,stamp,flush=True)
        with bpy.data.libraries.load(str(path),link=False) as (contents,loaded):loaded.objects=contents.objects
        group=collection(hero)
        objects=[]
        for ob in loaded.objects:
            if ob.type!='MESH':continue
            tag=ob.get('Surface','')
            if tag.startswith('Face') and tag!='Face0':continue
            if (ob.hide_render or ob.hide_viewport) and tag!='Blade':continue
            assert tag!='Nunchaku'
            ob.hide_render=ob.hide_viewport=False
            group.objects.link(ob)
            objects.append(ob)
        groups[hero]=objects
        if hero=='Zabuza':assert any(o.get('Surface')=='Blade' for o in objects)
    bpy.context.view_layer.update()
    for idx,hero in enumerate(batch):
        objs=groups[hero]
        dx=(idx%4-1.5)*5.25-(.31 if len(batch)==8 else 0)+(.2 if hero=='Zabuza' else 0)
        dy=(.5-idx//4)*7.14 if len(batch)==8 else -.139
        orient=Matrix.Rotation(math.radians(az),4,'Z')
        points=[]
        for ob in objs:
            m=orient@ob.matrix_world
            points.extend(m@v.co for v in ob.data.vertices)
        pp=[rot.inverted()@v for v in points]
        xmin,xmax=min(v.x for v in pp),max(v.x for v in pp)
        ymin,ymax=min(v.y for v in pp),max(v.y for v in pp)
        offset=rot@Vector((dx-(xmax+xmin)*.5,dy+1.638*math.cos(math.radians(el))+.08,0))
        print('BOUNDS',key,hero,round((xmax-xmin)*.5,3),round(ymin+(rot.inverted()@offset).y-dy,3),round(ymax+(rot.inverted()@offset).y-dy,3),flush=True)
        assert (xmax-xmin)/2<3.03
        assert ymin+(rot.inverted()@offset).y-dy>-3.67 and ymax+(rot.inverted()@offset).y-dy<3.67
        for ob in objs:
            ob.matrix_world=Matrix.Translation(offset)@orient@ob.matrix_world
            for i,mat in enumerate(ob.data.materials):
                assert mat.name[0]=='#'
                rgb=tuple(bytes.fromhex(mat.name[1:7]))
                ob.data.materials[i]=paint(rgb)
        shadow=bpy.data.meshes.new('Contact')
        shadow.from_pydata([(-1.62,-1.31,0),(1.62,-1.31,0),(1.62,1.31,0),(-1.62,1.31,0)],[],[(0,1,2,3)])
        mark=bpy.data.objects.new('Ground',shadow)
        collection('Studio').objects.link(mark)
        shadow.materials.append(paint(paper,shadow=True))
        mark.location=offset+Vector((.035,.056,-4.605))
    if inked:
        opt.clean=False
        opt.size=scene.render.resolution_x*.29
        if not opt.clean:
            scene.render.use_freestyle = True
            fs = bpy.context.view_layer.freestyle_settings
            ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Ink")
            ls.select_by_collection = True
            ls.collection = collection("Studio")
            ls.collection_negation = "EXCLUSIVE"
            ls.select_by_visibility = True
            ls.select_by_edge_types = True
            ls.select_silhouette = True
            ls.select_border = False
            ls.select_crease = False
            ls.select_external_contour = True
            ls.select_contour = True
            if ls.linestyle is None:
                ls.linestyle = bpy.data.linestyles.new("Ink")
            ls.linestyle.color = srgb(ink)
            ls.linestyle.alpha = .88
            ls.linestyle.thickness = max(1, opt.size*.00132)
            ls.linestyle.caps = "ROUND"
        ls.linestyle.thickness=.78 if quick else 1.49
        ls.linestyle.alpha=.98
        ls.select_silhouette=False
        ls.select_contour=False
    bpy.context.view_layer.update()
    bpy.ops.render.render(write_still=True)
