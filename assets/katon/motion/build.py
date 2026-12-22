"""Blender 5.2. Build the R15 gesture sheet, or export an edited sheet with -- --repack.

blender -b --python-exit-code 1 -P assets/katon/motion/build.py
blender -b assets/katon/motion/Katon-R15.blend --python-exit-code 1 -P assets/katon/motion/build.py -- --repack

One timeline marker starts each take. Key the joint empties (Roblox XYZ radians)
on whole frames. The next take starts one frame after the last pose. Repack
uses the same smoothstep ease as the sheet. Legs are free for the shared run.
"""
from math import radians, degrees
from pathlib import Path
import sys
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FPS = 100  # one frame per centisecond, including the fan release at .23
JOINTS = ['Waist', 'Neck'] + [s + j for s in ('Right', 'Left') for j in ('Shoulder', 'Elbow', 'Wrist')]


# Shoulder XYZ, elbow flexion, wrist pitch and roll in degrees. Mirror the left
# arm around the sagittal plane. The hand blocks meet under the mouth, keeping
# the emission point and gaze clear even in the heavy shoulder armour.
rest = (7, 0, 7, 8)
fold = (68.8, 46.8, -42.9, 68.2, -11, -30)
seal = (76.2, 47.5, -43.4, 71.9, -14, -29)
seal_high = (78.9, 51.4, -43.8, 79.1, -18, -27)
lip = (73.6, 58, -20.5, 95.2, -18, -30)
sky = (73, 55, -1, 96, -12, -20)
brace = (22, -12, 36, 53, 4, -10)
sweep = (-28, -6, 44, 22, -9, 7)


def pose(lean, head, right=seal, left=None, turn=0, roll=0):
    def arm(v, sign):
        x, y, z, e, p, r = (*v, 0, 0)[:6]
        return [(x, y*sign, z*sign), (e, 0, 0), (p, 0, r*sign)]
    return [(lean, turn, roll), (head, -turn, -roll*.75)] + arm(right, 1) + arm(left or right, -1)


idle = pose(-3, 1, rest)
seal_in = pose(-6, 1, fold)
inhale = pose(4, -3, seal_high)
exhale = pose(-15, 14, lip, brace, -7)
hold = pose(-11, 11, lip, (14, -9, 24, 59), -5)
ready = pose(-6, 5, seal)


def takes():
    # No artificial delay: the continuous casts already deal damage during entry.
    ball = [(0, idle), (6, seal_in), (13, inhale), (22, exhale), (41, hold)]
    for t in (75, 157, 239, 321):
        ball += [(t, pose(-14, 13, lip, brace, -6)), (t+41, hold)]
    yield 'SasukeFireball', ball + [(389, hold), (400, ready)]
    yield 'ItachiBlackFire', ball[:10] + [
        (279, pose(-6, 4, lip, fold, -3)), (300, pose(-21, 19, lip, sweep, -12, -5)),
        (323, exhale), (381, hold), (400, ready)]

    for name, count, force in [('PhoenixFlowers', 20, 4), ('DragonFlames', 10, 8)]:
        keys = [(0, idle), (6, seal_in)]
        for i in range(1, count + 1):
            turn = (1 if i % 2 else -1) * force
            lower = brace if name == 'DragonFlames' else seal
            keys += [(20*i-10, pose(-7, 6, lip, lower, -turn*.5)),
                     (20*i, pose(-7-force, 6+force, lip, lower, turn, .4*turn))]
        yield name, keys
    yield 'ItachiJump', [
        (0, idle), (8, pose(8, -9, fold, fold, 14)),
        (16, pose(1, -3, lip, (62, 39, -16, 63), 22)),
        (23, pose(-17, 15, lip, (88, -17, -5, 12, -11, -26), -12)),
        (33, pose(-8, 5, brace, (51, -10, 66, 15), -23, -6)), (50, idle)]

    # Four sky shots and a short independent insert for each optional boost.
    high = pose(14, 32, sky, brace, -8)
    fire_up = pose(23, 36, sky, sweep, -9)
    keys = [(0, idle), (9, seal_in), (19, inhale)]
    for t in (40, 140, 240, 340):
        keys += [(t-12, high), (t, fire_up), (t+25, high), (t+55, pose(7, 24, lip, brace, -4))]
    yield 'KirinPrepare', keys + [(422, ready), (450, idle)]
    yield 'KirinBoost', [(0, high), (23, pose(9, 31, sky, brace, -10)), (40, fire_up), (70, high)]

    for name, force in [('GreatFireLine', 13), ('GreatFireFront', 21)]:
        keys = [(0, idle), (6, seal_in), (12, inhale), (23, pose(-force, force, seal_high))]
        for t in (50, 150, 250, 350):
            keys += [(t, pose(-force+4, force-4, seal)), (t+35, pose(-force, force, seal_high))]
        yield name, keys + [(400, ready)]
    yield 'AshConceal', [
        (0, idle), (9, inhale), (23, pose(-19, 5, lip, brace, 23)),
        (48, pose(-24, 9, lip, sweep, -8)), (80, pose(-14, 7, lip, brace, -25)), (105, idle)]
    keys = [(0, idle), (6, seal_in), (12, pose(-17, 15, lip, sweep, 12, 8))]
    for t in (41, 105, 169, 233):
        keys += [(t, pose(-13, 12, lip, brace, -14, -7)), (t+32, pose(-17, 15, lip, sweep, 12, 8))]
    yield 'CastRanbu', keys + [(300, ready)]
    yield 'CastFireWard', [
        (0, idle), (5, pose(-6, 2, seal, fold, -9)), (13, pose(-41, 13, (19, 4, 9, 6, -35, 0), sweep, 18)),
        (20, pose(-35, 16, (17, 3, 12, 8, -31, 0), brace, 14)), (24, ready)]


def make_rig():
    # Reuse only the neutral R15 blocks. The three basis columns map Roblox
    # (+X,+Y,+Z) to Blender (-X,+Z,+Y); rotations then stay in Roblox local axes.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    axes = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
    scene.render.fps = FPS
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.color_type = 'OBJECT'
    scene.display.shading.show_object_outline = True
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = 'WORLD'
    scene.render.resolution_x, scene.render.resolution_y = 560, 700
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'Standard'

    def joint(name, parent, xyz):
        ob = bpy.data.objects.new(name, None)
        scene.collection.objects.link(ob)
        ob.empty_display_type = 'PLAIN_AXES'
        ob.empty_display_size = .14
        ob.parent = parent
        ob.location = xyz
        ob.rotation_mode = 'ZYX'  # mathutils ZYX applies Rx @ Ry @ Rz
        return ob

    root = joint('R15', None, (0, 0, 0))
    root.rotation_euler = axes.to_euler('ZYX')
    waist = joint('Waist', root, (0, -2.186, 0))
    owners = {'Head': joint('Neck', waist, (0, 1.6, 0)), 'UpperTorso': waist, 'LowerTorso': root}
    for s, sign in [('Right', 1), ('Left', -1)]:
        shoulder = joint(s+'Shoulder', waist, (sign, 1.363, 0))
        elbow = joint(s+'Elbow', shoulder, (.5*sign, -.7285, 0))
        wrist = joint(s+'Wrist', elbow, (0, -.7345, 0))
        owners.update({s+'UpperArm': shoulder, s+'LowerArm': elbow, s+'Hand': wrist})
        owners.update({s+k: root for k in ('UpperLeg', 'LowerLeg', 'Foot')})
    bpy.context.view_layer.update()
    with bpy.data.libraries.load(str(ROOT/'assets/roster/Sasuke-R15.blend')) as (_, lib):
        lib.objects = list(owners)
    for ob in lib.objects:
        scene.collection.objects.link(ob)
        parent = owners[ob.name]
        ob.parent = parent
        ob.matrix_parent_inverse = parent.matrix_world.inverted()
        ob.data.materials.clear()
        ob.color = ((.95, .56, .22, 1) if ob.name.endswith('Hand') or ob.name == 'Head' else
                    (.22, .34, .56, 1) if ob.name.endswith('Arm') else (.07, .11, .2, 1))
    cam = bpy.data.objects.new('Review', bpy.data.cameras.new('Review'))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = 8
    cam.location = (-5, -10, .65)
    cam.rotation_euler = (Vector((0, -.3, -1.95)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    return scene


def curves():
    for name in JOINTS:
        for layer in bpy.data.objects[name].animation_data.action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves


def build():
    scene = make_rig()
    start = 1
    for name, keys in takes():
        assert all(a[0] < b[0] for a, b in zip(keys, keys[1:])), name
        scene.timeline_markers.new(name, frame=start)
        for t, angles in keys:
            for j, xyz in zip(JOINTS, angles, strict=True):
                ob = bpy.data.objects[j]
                ob.rotation_euler = tuple(map(radians, xyz))
                ob.keyframe_insert(data_path='rotation_euler', frame=start+t)
        start += keys[-1][0]+1
    scene.frame_end = start-1
    for curve in curves():
        keys = curve.keyframe_points
        for i, k in enumerate(keys):
            k.interpolation = 'BEZIER'
            k.handle_left_type = k.handle_right_type = 'FREE'
            x, y = k.co
            k.handle_left = (x - (x-keys[max(i-1, 0)].co.x)/3, y)
            k.handle_right = (x + (keys[min(i+1, len(keys)-1)].co.x-x)/3, y)
        curve.update()
    scene.frame_set(23)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Katon-R15.blend'), compress=True)


def export():
    scene = bpy.context.scene
    frames = sorted({round(key.co.x) for fc in curves() for key in fc.keyframe_points})
    markers = sorted(scene.timeline_markers, key=lambda m: m.frame)
    poses, clips = {}, []
    for i, mark in enumerate(markers):
        end = markers[i+1].frame-1 if i+1 < len(markers) else scene.frame_end
        keys = []
        for f in frames:
            if not mark.frame <= f <= end:
                continue
            scene.frame_set(f)
            values = tuple(round(degrees(a)*10) for j in JOINTS for a in bpy.data.objects[j].rotation_euler)
            assert max(map(abs, values)) < 1800
            keys.extend([f-mark.frame, poses.setdefault(values, len(poses)+1)])
        assert keys[0] == 0 and keys[-2] == end-mark.frame
        clips.append('\t'+mark.name+' = {'+', '.join(map(str, keys))+'},')
    rows = ['--!strict', '-- Generated by assets/katon/motion/build.py. Angles in tenths of a degree.',
            'local joints = {'+', '.join('"'+j+'"' for j in JOINTS)+'}', 'local poses = {']
    rows += ['\t{'+', '.join(map(str, p))+'},' for p in poses]
    rows += ['}', '-- Alternating centiseconds and pose indices.',
             'local clips: {[string]: {number}} = {', *clips, '}',
             'return {joints = joints, poses = poses, clips = clips}', '']
    (ROOT/'build').mkdir(exist_ok=True)
    (ROOT/'build/KatonClips.luau').write_text('\n'.join(rows), encoding='utf-8', newline='\n')
    print(f'Katon: {len(markers)} takes, {len(frames)} keys, {len(poses)} distinct poses')


if '--repack' not in sys.argv:
    build()
export()
