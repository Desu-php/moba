"""blender -b --python-exit-code 1 -P assets/roster/build.py -- [--save] [--export] [--render] [keys...]"""
from pathlib import Path
import sys
import math
import argparse
from importlib import import_module

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0,str(HERE))
import atelier as a

COSTUMES = {'OrangeNinja':'mist','Sasuke':'uchiha','Nagato':'war','Obito':'war',
            'Guy':'leaf','Neji':'leaf','Itachi':'uchiha','Zabuza':'mist',
            'Sage':'mist','KCM':'mist','Rikudo':'mist'}
SCRATCH = a.ROOT / 'build/roster'
SCRATCH.mkdir(parents=True,exist_ok=True)


def camera(scene, angle=0, elevation=3, scale=7.1, target=(0,0,-1.69)):
    phi,theta = math.radians(angle), math.radians(elevation)
    camera = scene.camera
    if not camera:
        camera = bpy.data.objects.new('Review',bpy.data.cameras.new('Review'))
        scene.collection.objects.link(camera)
        scene.camera = camera
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = scale
    view = Vector((math.sin(phi)*math.cos(theta),-math.cos(phi)*math.cos(theta),math.sin(theta)))
    camera.location = Vector(target)+view*32
    camera.rotation_euler = (-view).to_track_quat('-Z','Y').to_euler()


def setup(scene):
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.studio_light = 'paint.sl'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_specular_highlight = False
    scene.display.shading.show_object_outline = False
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = 'SCREEN'
    scene.display.shading.curvature_ridge_factor = .32
    scene.display.shading.curvature_valley_factor = .92
    scene.display.render_aa = '16'
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = scene.render.resolution_y = 850
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 95
    world = bpy.data.worlds.new('Parchment')
    scene.world = world
    world.color = (.87,.83,.75)
    camera(scene)


def blade_preview():
    # Preserve the weapon's grip-local mesh coordinates in the source scene.
    if 'Blade' not in a._parts:
        return
    rest = Matrix.Translation((1.04,1.03,.82)) @ Matrix.Rotation(.66,4,'Z') @ Matrix.Rotation(math.pi/2,4,'Y')
    to_world = Matrix.Translation(bpy.data.objects['UpperTorso'].location) @ a.AXES.to_4x4() @ rest @ a.AXES.to_4x4()
    pivot = bpy.data.objects.new('Hilt pivot',None)
    bpy.context.scene.collection.objects.link(pivot)
    pivot.matrix_world = to_world
    for ob in a._parts['Blade']:
        ob.matrix_world = to_world
        ob.hide_render = ob.hide_viewport = False


def make(key):
    a.begin()
    design = import_module(COSTUMES[key])
    if key in ('KCM','Rikudo','Sage'):
        design.OrangeNinja(key)
    else:
        getattr(design,key)()
    scene = bpy.context.scene
    scene['CostumeKey'] = key
    scene['Fallback'] = a.json.dumps(a._fallback,separators=(',',':'))
    for body in a.BODY:
        if body not in a._colors:
            print('Missing tint',key,body)
            a.tint(body,'222235')
    setup(scene)
    blade_preview()
    bpy.context.view_layer.update()
    print(key,'fallback',len(a._fallback),'parts',len(a._parts),
          'triangles',sum(len(f.vertices)-2 for obs in a._parts.values() for ob in obs if not ob.hide_render for f in ob.data.polygons))
    return scene


def main():
    p = argparse.ArgumentParser()
    for flag in ('save','render','export','repack'):
        p.add_argument('--'+flag,action='store_true')
    p.add_argument('--angle',type=float,default=0)
    p.add_argument('--height',type=float,default=3)
    p.add_argument('keys',nargs='*')
    args = p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    if args.export or args.repack:
        from runtime import Package
        package = Package()
        assert not args.keys, 'Export all skins together'
    for key in args.keys or COSTUMES:
        path = HERE / (key+'-R15.blend')
        if args.repack:
            bpy.ops.wm.open_mainfile(filepath=str(path))
            scene = bpy.context.scene
        else:
            scene = make(key)
        if args.save:
            bpy.context.preferences.filepaths.save_version=0
            bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)
        if args.export or args.repack:
            package.add(scene)
        if args.render:
            camera(scene,args.angle,args.height)
            scene.render.filepath = str(SCRATCH/(key+'.jpg'))
            bpy.ops.render.render(write_still=True)
    if args.export or args.repack:
        package.finish()


if __name__ == '__main__':
    main()
