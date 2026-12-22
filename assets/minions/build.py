"""Run from repository root with Blender 5.2 and Node 24 on PATH.

blender -b --python-exit-code 1 -P assets/minions/build.py -- --export --render
Add --save for editable scenes under build/minions. No external assets needed.
"""
import argparse
from math import cos, pi, sin
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT/'assets/roster'))
import atelier as a
from atelier import box, lock, panel, rod, stroke, tint
from build import setup, camera
from runtime import Package

H, T, W = 'Head', 'UpperTorso', 'LowerTorso'
SIDES = [(-1, 'Left'), (1, 'Right')]
INK, LINEN, OLIVE = '262D39', 'C3C6AB', '586A50'
STEM, LEAF, BUD = '385344', '668457', 'DAE9BA'


def shell(name, rings, colors, start=-6, end=6):
    """Open, faceted fabric wrapping the round head, in clock increments."""
    def point(i, ring):
        h,r = ring
        return r*sin(i*pi/6), h, -r*cos(i*pi/6)
    for i in range(start, end):
        for j, rgb in enumerate(colors):
            panel(H, name, [point(i,rings[j]),point(i,rings[j+1]),
                            point(i+1,rings[j+1]),point(i+1,rings[j])],rgb)


def face(plant):
    # Local tangent planes provide slanted lids with no texture dependencies.
    for s, _ in SIDES:
        def eye(outline, depth, col):
            def pt(x,y):
                v = Vector((s*(x+.265), y, -.57-depth))
                v.z += .46*x
                return v
            panel(H, 'Gaze', [pt(x,y) for x,y in outline], col)
        eye([(-.186,.011),(.023,.091),(.21,.082),(.138,-.071),(-.083,-.074)],.043,INK)
        eye([(-.122,.004),(.058,.055),(.151,.058),(.111,-.039),(-.067,-.052)],.05,
            'D3BB72' if plant else 'EEE9D8')
        eye([(-.059,.035),(.039,.044),(.037,-.058),(-.04,-.058)],.056,
            STEM if plant else INK)
        eye([(-.023,.024),(.019,.031),(.014,-.003),(-.024,-.008)],.061,'FEF7D8')
        if not plant:
            eye([(-.16,.050),(.033,.146),(.166,.144),(.044,.109)],.054,INK)


def alliance_head(ranged):
    face(False)
    shell('Mask',[(-.648,.601),(-.414,.675),(-.205,.678),(-.115,.67)],
          ['212835','313D51',INK])
    shell('Cloth',[(.112,.663),(.162,.68),(.446,.68)], [INK,'374457'])
    box(H,'Headband',(0,.293,-.653),(.824,.282,.077),'BCC3C3')
    panel(H,'Steel sheen',[(-.38,.416,-.696),(.066,.416,-.696),
                            (-.14,.172,-.696),(-.38,.172,-.696)],'D8DBD4')
    for s,_ in SIDES:
        for y in (.212,.364):
            stroke(H,'Pin',[(s*.334,y,-.699),(s*.375,y,-.699)],.035,INK)
    stroke(H,'Leaf',[(x,y+.285,-.704) for x,y in [
        (-.155,.096),(-.06,.064),(.051,.092),(.166,-.065),(-.052,-.073),
        (-.094,-.035),(-.077,.044),(.004,.064),(.053,.013),(.02,-.024),(-.015,-.017)]],.025,INK)
    # Ranged units bind their hair back. The front line has a windblown crop.
    dark, light = ('433934','6B5140') if ranged else ('232B37','384658')
    shell('Hair cap',[(.398,.69),(.586,.661),(.767,.416),(.80,.01)], [dark,light,light])
    shell('Nape',[(-.305,.61),(.24,.70),(.426,.685)], [dark,dark], 3,9)
    for s,_ in SIDES:
        lock(H,'Temple',(s*.589,.331,-.252),(s*.646,-.18,-.298),
             .22,.273,light,dark)
    if ranged:
        for i in range(-2,3):
            lock(H,'Tied fringe',(.23*i,.529,-.319),(.231*i+.173,.811+.059*i,.475),.466,.476,light,dark)
        rod(H,'Hair tie',(0,.515,.523),(0,.607,.802),.21,'BA804C')
        for s in (-1,0,1):
            lock(H,'Knot',(s*.111,.61,.823),(s*.48,.29-.29*(s==0),1.192),
                 .374,.404,light,dark)
    else:
        for i in range(10):
            u = i*pi/5
            lock(H,'Cut',(sin(u)*.336,.547,-cos(u)*.333),
                 (sin(u)*.901+.117,.657+.282*(i%3==0),-cos(u)*.837),
                 .536,.438,light,dark)
        lock(H,'Forelock',(.137,.647,-.276),(-.372,.31,-.811),.31,.24,light,dark)


def scroll():
    axis = Vector((.83,.56,0)).normalized()
    base = Vector((0,.38,.981))
    def at(t):
        return base+axis*t
    rod(T,'Sealed scroll',at(-1.635),at(1.635),.414,'B5A67D')
    for s in (-1,1):
        for name,start,end,r,col in [('Rim',1.27,1.585,.44,'864938'),
                                     ('Spool',1.562,1.75,.204,'463331'),
                                     ('Cord',.195,.316,.442,INK)]:
            rod(T,name,at(start*s),at(end*s),r,col)


def vest(ranged):
    trim, pocket = '344539','809066'
    box(T,'Collar back',(0,.746,.459),(1.63,.485,.294),trim)
    box(T,'Binding',(0,-.012,-.503),(.123,1.56,.049),trim)
    stroke(T,'Zip',[(0,-.776,-.534),(0,.723,-.534)],.036,'A9AC93')
    box(W,'Harness',(0,.024,0),(2.036,.307,1.062),trim)
    box(W,'Buckle',(0,.012,-.551),(.341,.189,.071),'888B77')
    for s,_ in SIDES:
        x = s*.508
        box(T,'Raised collar',(s*.779,.772,0),(.332,.501,1.104),trim,(0,0,6*s))
        box(T,'Shoulder flap',(s*.623,.581,-.526),(.673,.285,.101),pocket,(0,0,6*s))
        box(T,'Canvas pocket',(x,-.097,-.546),(.737,.912,.22),pocket)
        for i in (-1,1):
            stroke(T,'Stitch',[(x+i*.128,.329,-.657),(x+i*.128,-.531,-.657)],.022,trim)
        box(T,'Webbing',(x,-.048,-.661),(.755,.123,.048),trim)
        panel(T,'Fold',[(x-.367,-.55,-.66),(x+.366,-.315,-.66),(x+.366,-.55,-.66)],OLIVE)
    if ranged:
        scroll()
    else:
        # Stamped unit patch at the back.
        for r,z,col in [(.454,.518,trim),(.385,.524,'965345')]:
            panel(T,'Patch',[(r*cos(i*pi/6),r*sin(i*pi/6),z) for i in range(12)],col)
        stroke(T,'Spiral',[(.021*i*cos(i*.582),.021*i*sin(i*.582),.53)
                            for i in range(1,16)],.051,'593936')


def kunai():
    body = 'RightHand'
    rod(body,'Grip',(0,-.06,.60),(0,-.06,-.51),.08,'333542')
    for i in range(8):
        def ring(n,r):
            return r*sin(n*pi/4),-.06+r*cos(n*pi/4),.68
        panel(body,'Ring',[ring(i,.181),ring(i+1,.181),ring(i+1,.093),ring(i,.093)],'526077')
    # A double bevel gives the blade a bright and a dark facet at combat distance.
    for s in (-1,1):
        for t in (-1,1):
            panel(body,'Kissaki',[(0,-.06,-.475),(.24*s,-.06,-.75),(0,-.06+.08*t,-.75)],
                  '526077')
            panel(body,'Edge',[(0,-.06,-1.62),(.24*s,-.06,-.75),(0,-.06+.08*t,-.75)],
                  'A8B4C3' if s*t>0 else '526077')


def alliance(ranged):
    for body in a.BODY:
        tint(body,'D9A982' if body==H else OLIVE if body==T else
             '242C3C' if body.endswith(('Hand','Foot')) else '313D51')
    alliance_head(ranged)
    vest(ranged)
    for s,side in SIDES:
        for limb,y,width,band,col in [('LowerLeg',-.198,1.009,.46,LINEN),
                                       ('LowerArm',-.274,1.016,.351,'525F65')]:
            part = side+limb
            box(part,'Wrap',(0,y,0),(width,band,1.018),col)
            for d in (-1,1):
                stroke(part,'Winding',[(-.469,y+d*.083,-.517),(.465,y+d*.083+s*.057,-.517)],
                       .031,'8B9077' if limb=='LowerLeg' else INK)
    box('RightUpperLeg','Bandolier',(0,-.08,0),(1.009,.36,1.045),INK)
    box('RightUpperLeg','Satchel',(.511,-.081,-.092),(.25,.688,.636),'685446')
    box('RightUpperLeg','Pouch lid',(.59,.124,-.094),(.177,.195,.656),'92785B')
    kunai()


def leaf(body, base, tip, width, col=LEAF, shade=STEM):
    # Fold along the midrib. A second crease carries the top light past the stem.
    u, v = Vector(base),Vector(tip)
    axis = v-u
    across = axis.cross(Vector((0,0,1))).normalized()*width
    front = across.cross(axis).normalized()
    p,q = u+axis*.43+across*.53,u+axis*.55-across*.47
    rib = u+axis*.46+front*width*.26
    for l,r,c in [(u,p,shade),(p,v,col),(v,q,shade),(q,u,shade)]:
        panel(body,'Leaf',[l,r,rib],c)
    panel(body,'Spine',[u,rib+front*.011,p.lerp(rib,.854)+front*.01],'91A474')


def bud(base,tip,r):
    # Five-sided pointed seed capsules with fluted seams and opening bracts.
    b, t = Vector(base),Vector(tip)
    axis = t-b
    x = axis.cross(Vector((0,0,1))).normalized()*r
    z = axis.normalized().cross(x)
    def ring(i):
        return b+axis*.42+x*cos(i*2*pi/5)+z*sin(i*2*pi/5)
    for i in range(5):
        p,q = ring(i),ring(i+1)
        panel(T,'Pod crown',[p,q,t],['DBBB73','CCA567','AB8751'][i%3])
        panel(T,'Pod hull',[p,q,b],STEM)
        panel(T,'Bract',[p,q,.75*p+.75*q-.5*b],LEAF)


def plant_head(ranged):
    shell('Pigment',[(-.60,.613),(-.343,.656),(.405,.656),(.592,.596)],['9EAE89']*3,0,6)
    stroke(H,'Bark',[(0,.369,-.644),(-.048,.117,-.663),(.042,-.086,-.663),
                     (-.013,-.339,-.644),(.048,-.535,-.549)],.025,'6A7B61')
    face(True)
    stroke(H,'Lip',[(-.199,-.246,-.622),(-.062,-.29,-.669),
                    (.108,-.274,-.653),(.228,-.214,-.625)],.032,STEM)
    for s,_ in SIDES:
        stroke(H,'Eye fold',[(s*.169,-.11,-.632),(s*.299,-.136,-.579),
                             (s*.492,-.074,-.434)],.019,'758B69')
    for i in range(9):
        u = i*2*pi/9
        x,z = sin(u),cos(u)
        lock(H,'Frond',(x*.318,.39,z*.312),
             (x*.78,.74+.216*(i%2),z*.72+.23),.468,.413,
             'AEC385' if ranged else 'BCCDB0', '748D62' if ranged else '809679')
    for s in (-1,0,1):
        lock(H,'Crown',(s*.203,.503,-.083),(s*.437,1.126-.24*abs(s),.457),
             .397,.443,LEAF if ranged else 'CCD7B7','819965')


def plant(ranged):
    for body in a.BODY:
        tint(body,'DAE2CC' if body.endswith(('Head','UpperTorso','UpperArm','UpperLeg')) else 'C0CDB6')
    plant_head(ranged)
    box(T,'Throat',(0,.781,0),(1.254,.291,.975),STEM)
    box(W,'Bark',(0,.044,0),(2.051,.281,1.046),'93A785')
    for s,side in SIDES:
        # The forked mantle frames the head without following either elbow.
        leaf(T,(s*.162,-.63,-.266),(s*1.275,1.746,.141),.895)
        leaf(T,(s*.418,.045,.274),(s*.782,1.581,.803),.966,'85A26F',STEM)
        leaf(T,(s*.166,-.681,-.64),(s*.834,.804,-.645),.416,'80996D','517254')
        for k in range(3):
            y=.4-k*.316
            stroke(T,'Midrib',[(0,y-.169,-.524),(s*.32,y,-.534),(s*.87,y+.127,-.536)],
                   .052,'98AB82')
        for k in range(3):
            leaf(W,(s*(.304+.253*k),.14,-.537),(s*(.163+.253*k),-.207,-.587),.211,'A3B280','788D65')
        for limb in ['LowerArm','LowerLeg']:
            part = side+limb
            box(part,'Rind',(0,-.319,0),(1.009,.202,1.019),'778F6B')
            for k in range(2):
                x=s*(.13+k*.203)
                stroke(part,'Roots',[(x,-.331,-.521),(x-.132*s,-.134,-.523),
                                     (x+.003*s,.116,-.518)],.046,'7A946C')
            leaf(part,(s*.328,-.424,-.593),(s*.521,.274,-.592),.216,'AEC385','829970')
            leaf(part,(s*.219,-.391,.531),(s*.489,.226,.549),.327,'AEC385','829970')
        if ranged:
            leaf(T,(s*.241,.32,.613),(s*.66,1.676,.94),.825)
            bud((s*.46,.136,.833),(s*1.461,1.836,1.04),.552)
            leaf(T,(s*.38,-.61,.489),(s*1.284,.924,1.4),.91)
        else:
            arm = side+'LowerArm'
            for n in range(2):
                lock(arm,'Thorn',(s*(.315+n*.133),.055,n*.507-.32),
                     (s*(.569+n*.196),-1.476+n*.387,-1.077+n*.399),.351,.471,LEAF,STEM)
            for j in range(3):
                leaf(T,(0,-.562+j*.435,.517),(s*.96,.055+j*.461,.759),.448)
    if ranged:
        bud((0,-.425,.952),(0,1.314,1.703),.58)
        rod('RightHand','Root',(0,-.06,.61),(0,-.06,-.54),.175,'577559')
        lock('RightHand','Thorn',(0,-.06,-.54),(0,-.06,-1.65),.441,.441,BUD,'829970')


def sheet(paths, proof=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    setup(scene)
    camera(scene,0,0,21.1,(0,0,0))
    for index, path in enumerate(paths):
        with bpy.data.libraries.load(str(path)) as (content, data):
            data.objects = content.objects
        for body in data.objects:
            if body.type == "MESH":
                scene.collection.objects.link(body)
        bpy.context.view_layer.update()
        for obj in data.objects:
            if obj.type!='MESH':
                continue
            rest=Matrix.Translation((0,0,1.687)) @ obj.matrix_world
            for row, (angle, elevation) in enumerate([(-27,8),(151,48)]):
                mesh=obj if row==0 else obj.copy()
                if row:
                    scene.collection.objects.link(mesh)
                mesh.matrix_world = (
                    Matrix.Translation((5.09*(index-1.5),0,3.36-row*6.36))
                    @ Matrix.Rotation(elevation*pi/180,4,'X')
                    @ Matrix.Rotation(angle*pi/180,4,'Z') @ rest)
    scene.display.shading.show_object_outline=False
    scene.render.resolution_x=1300 if proof else 2160
    scene.render.resolution_y=840 if proof else 1396
    scene.render.filepath=str(ROOT/('build/minions/proof.jpg' if proof else 'docs/art/Minions.jpg'))
    bpy.ops.render.render(write_still=True)


def main():
    flags = argparse.ArgumentParser()
    for name in ('export','render','save','proof'):
        flags.add_argument('--'+name,action='store_true')
    args = flags.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bundle = Package()
    bundle.root.find('./Properties/string').text = 'MinionMedia'
    paths = []
    for team, make in [('Alliance',alliance), ('WhiteZetsu',plant)]:
        for ranged in (False,True):
            key = team+('Ranged' if ranged else 'Melee')
            a.begin()
            make(ranged)
            scene=bpy.context.scene
            scene['CostumeKey']=key
            scene['Fallback']='[]'
            setup(scene)
            bpy.context.view_layer.update()
            assert set(a._colors)==set(a.BODY)
            assert len(a._parts)<=10
            assert 'RightHand' in a._parts or not ranged
            if args.export:
                bundle.add(scene)
                # The lightweight fallback is native Luau, so omit the empty roster field.
                entry = bundle.root.findall('Item')[-1]
                fallback = next(v for v in entry.findall('Item') if v.findtext('Properties/string')=='Fallback')
                entry.remove(fallback)
            if args.render or args.save or args.proof:
                path=ROOT/'build/minions'/(key+'-R15.blend')
                path.parent.mkdir(exist_ok=True,parents=True)
                bpy.context.preferences.filepaths.save_version=0
                bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)
                paths.append(path)
    if args.export:
        ET.indent(bundle.xml)
        (ROOT/'src/client/Controllers/MinionMedia.rbxmx').write_bytes(ET.tostring(bundle.xml,encoding='utf-8'))
    if args.render or args.proof:
        sheet(paths,args.proof)


if __name__=='__main__':
    main()
