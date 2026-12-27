"""Ability poses on a plain R15 block manikin.

blender -b --factory-startup --python-exit-code 1 -P assets/anim/build.py -- --hero Kakashi [--repack] [--render] [--jpeg] [--only TakeName ...]

poses/<Hero>.py defines TAKES = {name: (seconds, [(t, {joint: (x, y, z), 'rootY': studs}), ...])}.
Angles are degrees in Roblox joint space; a joint that is not named is zero.
--repack exports an edited assets/anim/<Hero>.blend without rebuilding it.
"""
from math import radians, cos
from pathlib import Path
import json
import runpy
import sys

import bpy
import numpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FPS = 30
JOINTS = ['Root', 'Waist', 'Neck', 'LeftShoulder', 'LeftElbow', 'LeftWrist', 'RightShoulder',
          'RightElbow', 'RightWrist', 'LeftHip', 'LeftKnee', 'LeftAnkle', 'RightHip', 'RightKnee', 'RightAnkle']
SKIN, CLOTH, DARK, FRONT = (.82, .82, .80, 1), (.36, .46, .62, 1), (.20, .24, .32, 1), (.95, .62, .20, 1)


def cube(name, parent, size, offset, color):
    mesh = bpy.data.meshes.new(name)
    half = [s / 2 for s in size]
    verts = [(x, y, z) for x in (-half[0], half[0]) for y in (-half[1], half[1]) for z in (-half[2], half[2])]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh.from_pydata(verts, [], faces)
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = offset
    ob.color = color
    return ob


def make_rig():
    """Roblox coordinates below the 'R15' empty, which maps (+X,+Y,+Z) to Blender (-X,+Z,+Y)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS

    def joint(name, parent, xyz):
        ob = bpy.data.objects.new(name, None)
        scene.collection.objects.link(ob)
        ob.empty_display_size = .15
        ob.parent = parent
        ob.location = xyz
        ob.rotation_mode = 'ZYX'  # mathutils ZYX applies Rx @ Ry @ Rz, as CFrame.Angles does
        return ob

    world = joint('R15', None, (0, 0, 0))
    world.rotation_euler = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))).to_euler('ZYX')
    root = joint('Root', world, (0, 0, 0))
    waist = joint('Waist', root, (0, .2, 0))
    neck = joint('Neck', waist, (0, 1.6, 0))
    cube('LowerTorso', root, (2, .4, 1), (0, 0, 0), DARK)
    cube('UpperTorso', waist, (2, 1.6, 1), (0, .8, 0), CLOTH)
    cube('Head', neck, (1.2, 1.2, 1.2), (0, .6, 0), SKIN)
    cube('Nose', neck, (.3, .3, .2), (0, .55, -.68), FRONT)  # shows which way the manikin faces
    for side, sign in (('Right', 1), ('Left', -1)):
        shoulder = joint(side + 'Shoulder', waist, (1.5 * sign, 1.35, 0))
        elbow = joint(side + 'Elbow', shoulder, (0, -.75, 0))
        wrist = joint(side + 'Wrist', elbow, (0, -.75, 0))
        cube(side + 'UpperArm', shoulder, (.95, .9, .95), (0, -.35, 0), CLOTH)
        cube(side + 'LowerArm', elbow, (.93, .75, .93), (0, -.38, 0), DARK)
        cube(side + 'Hand', wrist, (.9, .35, .9), (0, -.18, 0), SKIN)
        hip = joint(side + 'Hip', root, (.5 * sign, -.2, 0))
        knee = joint(side + 'Knee', hip, (0, -.9, 0))
        ankle = joint(side + 'Ankle', knee, (0, -.9, 0))
        cube(side + 'UpperLeg', hip, (.95, .92, .95), (0, -.45, 0), DARK)
        cube(side + 'LowerLeg', knee, (.93, .9, .93), (0, -.45, 0), CLOTH)
        cube(side + 'Foot', ankle, (.95, .3, 1.1), (0, -.15, -.08), DARK)
    cube('Floor', world, (7, .05, 7), (0, -2.33, 0), (.55, .55, .52, 1))


def curves():
    for name in JOINTS:
        action = bpy.data.objects[name].animation_data.action
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves


def build(takes, blend):
    make_rig()
    scene = bpy.context.scene
    planted = []
    start = 1
    for name, (seconds, keys) in takes.items():
        assert keys[0][0] == 0 and abs(keys[-1][0] - seconds) < 1e-6, name
        assert all(a[0] < b[0] for a, b in zip(keys, keys[1:])), name
        scene.timeline_markers.new(name, frame=start)
        # Interpolating the knee angle and pelvis height separately sinks
        # the feet between keys. Refit only marked two-foot support intervals.
        for (a, p), (b, q) in zip(keys, keys[1:]):
            if (not p or p.get('support')) and (not q or q.get('support')):
                planted.append((start+round(a*FPS), start+round(b*FPS)))
        for t, pose in keys:
            unknown = set(pose) - set(JOINTS) - {'rootY', 'support'}
            assert not unknown, f'{name}: {unknown}'
            frame = start + round(t * FPS)
            for joint in JOINTS:
                ob = bpy.data.objects[joint]
                ob.rotation_euler = tuple(map(radians, pose.get(joint, (0, 0, 0))))
                ob.keyframe_insert(data_path='rotation_euler', frame=frame)
            root = bpy.data.objects['Root']
            root.location = (0, pose.get('rootY', 0), 0)
            root.keyframe_insert(data_path='location', frame=frame)
        start += round(seconds * FPS) + 1
    scene.frame_end = start - 1
    # Zero-slope handles give the same smoothstep ease as the Katon sheet.
    for curve in curves():
        keys = curve.keyframe_points
        for i, k in enumerate(keys):
            k.interpolation = 'BEZIER'
            k.handle_left_type = k.handle_right_type = 'FREE'
            x, y = k.co
            k.handle_left = (x - (x - keys[max(i - 1, 0)].co.x) / 3, y)
            k.handle_right = (x + (keys[min(i + 1, len(keys) - 1)].co.x - x) / 3, y)
        curve.update()
    # Sample after setting the rotation handles. Do not bake an edited .blend
    # on --repack. The Y curve remains editable in the saved scene.
    hip = bpy.data.objects['RightHip']
    for first, last in planted:
        for frame in range(first + 1, last):
            scene.frame_set(frame)
            root.location.y = 1.8 * (cos(hip.rotation_euler.x) - 1)
            root.keyframe_insert(data_path='location', index=1, frame=frame)
    scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)


def ranges():
    scene = bpy.context.scene
    markers = sorted(scene.timeline_markers, key=lambda m: m.frame)
    for i, mark in enumerate(markers):
        end = markers[i + 1].frame - 1 if i + 1 < len(markers) else scene.frame_end
        yield mark.name, mark.frame, end


def export(hero):
    scene = bpy.context.scene
    takes = []
    for name, first, last in ranges():
        frames, heights = [], []
        for f in range(first, last + 1):
            scene.frame_set(f)
            frame = []
            for joint in JOINTS:
                m = bpy.data.objects[joint].rotation_euler.to_matrix()
                frame.append([[round(v, 6) for v in m.col[0]], [round(v, 6) for v in m.col[1]]])
            frames.append(frame)
            heights.append(round(bpy.data.objects['Root'].location.y, 4))
        takes.append({'name': name, 'frames': frames, 'rootY': heights})
    out = ROOT / 'build' / 'anim'
    out.mkdir(parents=True, exist_ok=True)
    (out / f'{hero}.json').write_text(json.dumps({'takes': takes}), encoding='utf-8')


def render(hero):
    """One sheet per take: columns are keys, rows are front, side and top."""
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.color_type = 'OBJECT'
    scene.display.shading.show_object_outline = True
    scene.display.shading.show_cavity = True
    scene.display.shading.background_type = 'VIEWPORT'
    scene.display.shading.background_color = (.78, .8, .83)
    scene.render.resolution_x, scene.render.resolution_y = 300, 340
    scene.view_settings.view_transform = 'Standard'
    cam = bpy.data.objects.new('Review', bpy.data.cameras.new('Review'))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = float(args[args.index('--scale') + 1]) if '--scale' in args else 6.2
    views = [(0, -12, .2), (-12, 0, .2), (-5, -7, 9)]  # front, side, game-camera-like top
    target = Vector((0, 0, .2))
    keyed = sorted({round(k.co.x) for c in curves() if c.data_path == 'rotation_euler' for k in c.keyframe_points})
    folder = ROOT / 'docs' / 'animations' / hero
    folder.mkdir(parents=True, exist_ok=True)
    shot = ROOT / 'build' / 'anim' / f'{hero}-shot.png'
    for name, first, last in ranges():
        if '--only' in args and name not in args[args.index('--only') + 1:]:
            continue
        rows = []
        for position in views:
            cam.location = position
            cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
            cells = []
            for f in [f for f in keyed if first <= f <= last]:
                scene.frame_set(f)
                scene.render.filepath = str(shot)
                bpy.ops.render.render(write_still=True)
                image = bpy.data.images.load(str(shot))
                pixels = numpy.array(image.pixels[:], dtype=numpy.float32)
                cells.append(pixels.reshape(image.size[1], image.size[0], 4))
                bpy.data.images.remove(image)
            rows.append(numpy.concatenate(cells, axis=1))
        sheet = numpy.concatenate(rows[::-1], axis=0)  # Blender images start at the bottom
        out = bpy.data.images.new(name, sheet.shape[1], sheet.shape[0], alpha=True)
        out.pixels[:] = sheet.ravel()
        compact = '--jpeg' in args
        out.filepath_raw = str(folder / (name + ('.jpg' if compact else '.png')))
        out.file_format = 'JPEG' if compact else 'PNG'
        out.save()
        bpy.data.images.remove(out)


args = sys.argv[sys.argv.index('--') + 1:]
hero = args[args.index('--hero') + 1]
blend = HERE / f'{hero}.blend'
if '--repack' in args:
    bpy.ops.wm.open_mainfile(filepath=str(blend))
else:
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(HERE / 'poses'))
    build(runpy.run_path(str(HERE / 'poses' / f'{hero}.py'))['TAKES'], blend)
export(hero)
if '--render' in args:
    render(hero)
print(f'{hero}: {len(list(ranges()))} takes')
