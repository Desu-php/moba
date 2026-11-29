"""Build Nagato's war costume in the neutral R15 pose. Run with Blender --background --python."""
import base64
import math
import struct
from pathlib import Path

import bpy
import zstandard
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets" / "nagato"
ART.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
# Coordinates are in Roblox studs, facing -Z, with the head pivot at the origin.
BONES = {"Head": (0, 0, 0), "UpperTorso": (0, -1.386, 0), "LowerTorso": (0, -2.386, 0)}
for side, sign in (("Left", -1), ("Right", 1)):
    for bone, x, y in (("UpperArm", 1.5, -1.217), ("LowerArm", 1.5, -1.81),
                       ("Hand", 1.5, -2.436), ("UpperLeg", .5, -3.007),
                       ("LowerLeg", .5, -3.787), ("Foot", .5, -4.436)):
        BONES[side + bone] = (x * sign, y, 0)

COLORS = {
    "skin": "d8c6b9", "ear": "b49890", "lip": "a5847f", "ink": "382e36",
    "crack": "74646a", "crease": "a08d87", "lid": "53444e",
    "sclera": "54495d", "iris": "c0a9d3", "ring": "63526e",
    "hair": "893a42", "hairLight": "a64b50", "hairShade": "6f303d",
    "hairDark": "582d39", "cloth": "723b3e", "clothLight": "854648",
    "clothShade": "62333a", "clothDark": "4e2d34", "lining": "b7a08c",
    "under": "3f3740", "nail": "c9b0a8"
}
palette = list(COLORS)
materials = {}
for key, value in COLORS.items():
    rgb = [int(value[i:i+2], 16)/255 for i in (0, 2, 4)]
    material = bpy.data.materials.new(key)
    material.diffuse_color = [((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in rgb] + [1]
    materials[key] = material

groups = {k: [] for k in BONES}
joint = "Head"
def surface(name, verts, faces, color):
    groups[joint].append((name, verts, faces, color))

def loft(name, rows, color, count=24, folds=0, exponent=1):
    # Each row specifies height, radii in X/Z and cross-section centre X/Z.
    verts = []
    for y, rx, rz, x, z in rows:
        for i in range(count):
            a = 2*math.pi*i/count
            rib = 1+folds*(.72*math.cos(7*a+.23)+.28*math.cos(3*a-.6))
            dx, dz = math.sin(a), -math.cos(a)
            verts.append((x+rx*math.copysign(abs(dx)**exponent,dx)*rib, y,
                          z+rz*math.copysign(abs(dz)**exponent,dz)*rib))
    faces = []
    for j in range(len(rows)-1):
        for i in range(count):
            a=j*count+i; b=j*count+(i+1)%count
            faces.extend(((a,b,b+count),(a,b+count,a+count)))
    # Keep cap normals off the fabric and skin. Caps are tucked inside the next R15 segment.
    top=len(verts)
    verts.extend(verts[:count]+verts[-count:])
    for i in range(1,count-1):
        faces.extend(((top,top+i+1,top+i),(top+count,top+count+i,top+count+i+1)))
    surface(name,verts,faces,color)

def ell(name, center, radii, color, tilt=0, count=16):
    x,y,z=center; rx,ry,rz=radii
    rows=[]
    for j in range(11):
        a=math.pi*(.002+.996*j/10)
        h=ry*math.cos(a)
        rows.append((y+h,rx*math.sin(a),rz*math.sin(a),x+tilt*h,z))
    loft(name,rows,color,count)

def strand(name, points, widths, depths, color, axis=(1,0,0), count=8):
    # Tapered elliptical sweeps for hair clumps, anatomical ridges and ink strokes.
    if name.startswith(("Swept fringe","Nape layer","Fine strand")):
        curve=[]; w=[]; d=[]
        for i in range(len(points)-1):
            a,b=Vector(points[i]),Vector(points[i+1])
            prev=Vector(points[max(0,i-1)]); nxt=Vector(points[min(len(points)-1,i+2)])
            curve.extend((a,(a+b)*.5+(a-prev+b-nxt)*.0625))
            w.extend((widths[i],(widths[i]+widths[i+1])*.5))
            d.extend((depths[i],(depths[i]+depths[i+1])*.5))
        points=curve+[points[-1]]; widths=w+[widths[-1]]; depths=d+[depths[-1]]
    el = []
    for i,p in enumerate(points):
        tangent=(Vector(points[min(len(points)-1,i+1)])-Vector(points[max(0,i-1)])).normalized()
        across=Vector(axis)-tangent*Vector(axis).dot(tangent)
        if across.length<.001:
            across=tangent.orthogonal()
        across.normalize()
        depth=tangent.cross(across).normalized()
        for k in range(count):
            a=2*math.pi*k/count
            el.append(tuple(Vector(p)+across*widths[i]*math.cos(a)+depth*depths[i]*math.sin(a)))
    faces=[]
    for j in range(len(points)-1):
        for k in range(count):
            a=j*count+k; b=j*count+(k+1)%count
            faces.extend(((a,b,b+count),(a,b+count,a+count)))
    for i in range(1,count-1):
        faces.extend(((0,i+1,i),((len(points)-1)*count,(len(points)-1)*count+i,(len(points)-1)*count+i+1)))
    surface(name,el,faces,color)

def line(name, pts, radius, color):
    sizes=[radius*(.22 if i in (0,len(pts)-1) else 1) for i in range(len(pts))]
    strand(name,pts,sizes,sizes,color,count=6)

# The face has a broad temple, shallow orbital plane, narrower jaw and pointed chin.
face_rows=[(.57,.25,.26,0,.02),(.46,.43,.39,0,.01),(.29,.48,.42,0,0),
           (.10,.475,.423,0,-.007),(-.08,.455,.418,0,-.008),
           (-.21,.423,.394,0,-.018),(-.36,.35,.339,0,-.038),
           (-.48,.246,.255,0,-.076),(-.55,.116,.145,0,-.12),(-.57,.035,.055,0,-.13)]
loft("Jaw and cheek planes",face_rows,"skin",40,exponent=.78)
def cheek(x,y):
    for high,low in zip(face_rows,face_rows[1:]):
        if low[0]<=y<=high[0]:
            t=(y-low[0])/(high[0]-low[0])
            rx,rz,cx,cz=[low[i]+(high[i]-low[i])*t for i in range(1,5)]
            return cz-rz*(max(.001,1-abs((x-cx)/rx)**(2/.78)))**(.78/2)
    return -.3
def face_line(name,xy,r,c,offset=.01):
    line(name,[(x,y,cheek(x,y)-offset) for x,y in xy],r,c)
for s in (-1,1):
    ell("Ear",(.444*s,-.06,.012),(.096,.165,.079),"skin",.12*s)
    ell("Ear hollow",(.503*s,-.065,-.027),(.035,.09,.034),"ear")
    # An almond-shaped eyelid, with the concentric iris clipped inside its silhouette.
    eye_x=.214*s
    def eye_patch(name,lower,upper,color,push):
        pts=[]
        for j in range(2):
            for i in range(19):
                t=i/18
                x=s*(.066+.297*t); mid=.025+.034*t
                y=mid+(upper if j==0 else lower)*math.sin(math.pi*t)**.82
                pts.append((x,y,cheek(x,y)-push))
        faces=[]
        for i in range(18): faces.extend(((i,i+1,i+20),(i,i+20,i+19)))
        surface(name,pts,faces if s>0 else [tuple(reversed(f)) for f in faces],color)
    eye_patch("Lash outline",-.063,.073,"ink",.013)
    eye_patch("Reanimated sclera",-.047,.051,"sclera",.020)
    for ix,(radius,mat) in enumerate(((.075,"ring"),(.068,"iris"),(.052,"ring"),(.046,"iris"),(.032,"ring"),(.026,"iris"),(.013,"ink"))):
        cy=.045; push=.025+ix*.002
        pts=[(eye_x,cy,cheek(eye_x,cy)-push)]
        for i in range(40):
            a=2*math.pi*i/40
            dx=radius*math.cos(a); x=eye_x+dx
            t=(s*x-.066)/.297; mid=.025+.034*t
            cap=.047*math.sin(math.pi*max(0,min(1,t)))**.82
            y=max(mid-cap,min(mid+cap,cy+radius*math.sin(a)))
            pts.append((x,y,cheek(x,y)-push))
        surface("Rinnegan "+mat,pts,[(0,(i+1)%40+1,i+1) for i in range(40)],mat)
    face_line("Upper eyelid crease",[(s*x,y) for x,y in ((.075,.105),(.14,.14),(.23,.16),(.31,.15),(.367,.109))],.009,"crease")
    face_line("Tense brow",[(s*x,y) for x,y in ((.062,.145),(.12,.171),(.225,.204),(.306,.211),(.375,.19))],.021,"hairShade",.015)
    face_line("Lower eye hollow",[(s*x,y) for x,y in ((.108,-.037),(.17,-.073),(.246,-.082),(.315,-.047))],.009,"crease")
# Nose bridge with a small pyramidal tip and nostril wings.
loft("Bridge and tip",[(.20,.018,.018,0,-.408),(.101,.036,.047,0,-.422),
     (-.061,.043,.078,0,-.438),(-.143,.068,.082,0,-.46),(-.182,.071,.047,0,-.454),
     (-.195,.031,.027,0,-.434)],"skin",16)
for s in (-1,1):
    ell("Nostril wing",(s*.057,-.165,-.434),(.042,.031,.039),"skin",count=12)
    line("Nostril",[(s*.031,-.183,-.477),(s*.058,-.184,-.473),(s*.077,-.177,-.461)],.009,"lip")
face_line("Mouth", [(-.151,-.312),(-.092,-.299),(-.037,-.294),(0,-.299),(.049,-.292),(.101,-.294),(.152,-.302)],.009,"ink")
face_line("Lower lip", [(-.09,-.328),(-.027,-.339),(.035,-.337),(.092,-.323)],.012,"lip")
for i,path in enumerate((
    [(-.424,.245),(-.385,.194),(-.403,.154),(-.364,.116)], 
    [(-.422,.002),(-.347,-.051),(-.359,-.109),(-.301,-.156),(-.311,-.217),(-.249,-.277)],
    [(-.359,-.109),(-.389,-.126),(-.398,-.155)],
    [(-.311,-.217),(-.263,-.219),(-.246,-.242)],
    [(.432,.005),(.366,-.035),(.374,-.081),(.315,-.143),(.335,-.187),(.291,-.235)],
    [(.315,-.143),(.279,-.128),(.255,-.154)],
    [(.203,-.418),(.161,-.397),(.124,-.414),(.098,-.389)])):
    face_line("Edo fissure "+str(i),path,.0075,"crack",.011)

# A layered cap, then ribbons following the skull and turning into long pointed ends.
loft("Scalp",[(.663,.085,.10,0,.034),(.63,.29,.28,0,.042),(.53,.463,.433,0,.028),
     (.37,.531,.483,0,.035),(.22,.538,.471,0,.052),(.14,.537,.445,0,.086),(-.07,.504,.399,0,.136)],
     "hair",32)
for i in range(23):
    a=math.radians(64+i*232/22)
    sn,cs=math.sin(a),math.cos(a)
    end=-.73-.25*(1-cs)/2+.11*math.sin(i*1.82)
    pts=[(.145*sn,.629,.047-.14*cs),(.39*sn,.535,.064-.338*cs),
         (.493*sn,.286,.065-.433*cs),(.516*sn,-.04,.074-.444*cs),
         (.506*sn,-.34,.093-.45*cs),((.52+.026*math.sin(i))*sn,end+.135,.11-.456*cs),
         (.55*sn+.043*math.sin(2*i),end,.12-.455*cs)]
    strand("Nape layer %02d"%i,pts,[.034,.105,.125,.124,.109,.073,.003],
           [.023,.054,.066,.063,.052,.033,.003],
           ("hair","hair","hairShade","hairLight","hair")[i%5],(cs,0,sn))
# Asymmetric part above the exposed left eye, a long fringe sweeps across the right.
for i,(tipx,tipy,tipz,mid,w) in enumerate((
    (-.48,-.49,-.284,-.43,.11),(-.405,-.17,-.366,-.38,.105),
    (-.343,.175,-.382,-.31,.092),(-.20,.185,-.439,-.19,.09),
    (-.061,.107,-.46,-.095,.105),(.045,.05,-.468,.003,.11),
    (.139,-.069,-.463,.08,.12),(.213,-.208,-.448,.166,.127),
    (.328,-.337,-.40,.267,.13),(.438,-.414,-.32,.374,.12),
    (.516,-.56,-.19,.452,.114))):
    start=-.205+i*.028
    pts=[(start,.654,-.079),(mid*.40-.032,.595,-.258),(mid*.78,.423,-.405),
         (mid,.245,-.453+abs(mid)*.13),((mid+tipx)/2,(.245+tipy)/2,tipz-.025),(tipx,tipy,tipz)]
    strand("Swept fringe %02d"%i,pts,[.031,w*.73,w,w*.96,w*.68,.0025],
           [.024,.044,.052,.045,.032,.0025],("hair","hairShade","hair","hairLight","hair","hair")[i%6])
    if i in (1,3,5,7,9):
        strand("Fine strand",[(px-.012,py+.004,pz-d) for (px,py,pz),d in zip(pts[1:],(.033,.047,.043,.030,.001))],
               [.003,.013,.016,.008,.001],[.001,.002,.003,.002,.001],"hairLight",count=6)

joint="UpperTorso"
loft("Neck",[(1.09,.197,.183,0,-.023),(.62,.208,.195,0,.004),
             (.43,.276,.217,0,.014)],"skin")
loft("Inner tunic",[(.71,.35,.24,0,0),(.48,.52,.31,0,0),(.05,.59,.355,0,0)],"under")
loft("Robe shoulders",[(.69,.36,.262,0,.026),(.592,.724,.35,0,.027),
     (.442,1.038,.434,0,.024),(.201,1.063,.467,0,.008),(-.108,.898,.435,0,.004),
     (-.48,.773,.397,0,.016),(-.825,.739,.387,0,.02)],"cloth",48,.033)
# The collar is open in the front. Its inner facing shows as it rolls over the shoulders.
def collar():
    n=51; verts=[]
    for row in range(5):
        rx,rz=( (.73,.505),(.72,.49),(.62,.444),(.52,.389),(.39,.286))[row]
        for i in range(n):
            a=.07+(2*math.pi-.14)*i/(n-1)
            back=(1-math.cos(a))/2
            y=(.32,.48,.65,.72,.54)[row]+back*(.14,.19,.24,.24,.20)[row]
            y-=((1-back)**9)*(.10,.14,.20,.23,.12)[row]
            verts.append((rx*math.sin(a),y,.025-rz*math.cos(a)))
    for j in range(4):
        faces=[]
        for i in range(n-1):
            k=j*n+i; faces.extend(((k,k+n,k+1),(k+1,k+n,k+n+1)))
        surface(("Mantle","Collar fold","Collar lip","Warm inner facing")[j],verts,faces,
                ("clothShade","cloth","clothLight","lining")[j])
collar()
# The hood collapses into a broad pouch down the upper back, with folds meeting at the tip.
loft("Fallen hood",[(.65,.45,.109,0,.34),(.52,.575,.16,0,.327),(.31,.603,.155,0,.351),
     (.065,.527,.132,0,.397),(-.14,.394,.115,0,.426),(-.29,.228,.095,0,.427),
     (-.405,.062,.044,0,.429)],"clothShade",36,.05)
for side in (-1,1):
    strand("Rolled edge of hood",[(side*.47,.59,.36),(side*.55,.43,.426),
           (side*.523,.25,.48),(side*.412,.069,.503),(side*.248,-.095,.518),
           (side*.062,-.229,.513)], [.054,.061,.057,.047,.033,.004],
           [.034,.046,.043,.035,.021,.002],"cloth",count=10)
# The overlap follows the folds down the front, continuing into the split hem.
line("Front overlap",[(.013,.33,-.437),(.013,.16,-.472),(.012,-.11,-.445),
     (.009,-.48,-.41),(.006,-.80,-.428)],.014,"clothShade")
joint="LowerTorso"
# A continuous flared garment with a deep front opening and visible reverse.
for half in (-1,1):
    n=37; verts=[]
    for y,rx,rz,opening in ((.32,.74,.399,.005),(.07,.775,.431,.011),
        (-.26,.816,.477,.022),(-.64,.866,.509,.050),(-1.03,.908,.537,.115),
        (-1.39,.953,.566,.17)):
        for i in range(n):
            t=i/(n-1); a=half*(opening+(math.pi-opening)*t)
            rib=1+.055*math.cos(8*a+.48)+.021*math.cos(5*a-.20)
            hem=max(0,-y-1.0)*(.15*math.sin(4*a)+.08*math.cos(6*a))
            verts.append((rx*math.sin(a)*rib,y+hem,.028-rz*math.cos(a)*rib))
    faces=[]
    for j in range(5):
        for i in range(n-1):
            k=j*n+i; faces.extend(((k,k+1,k+n+1),(k,k+n+1,k+n)))
    surface("Overlapping robe panel",verts,faces if half>0 else [tuple(reversed(f)) for f in faces],"cloth")
    line("Bound front edge",[verts[j*n] for j in range(6)],.014,"clothShade")
    surface("Hem facing",[(x*.984,y+.019,z*.979) for x,y,z in verts[-2*n:]],
            [(k,k+1,k+n+1) for k in range(n-1)]+[(k,k+n+1,k+n) for k in range(n-1)],"clothShade")

for side,s in (("Left",-1),("Right",1)):
    joint=side+"UpperArm"; x=-s*.395
    loft("Shoulder sleeve",[(.395,.13,.15,x-s*.26,.022),(.334,.27,.278,x-s*.14,.019),
         (.214,.332,.329,x-s*.07,.012),(.075,.31,.302,x-s*.035,.018),
         (-.22,.295,.299,x,.025),(-.423,.266,.269,x,.025)],"cloth",28,.039)
    joint=side+"LowerArm"
    loft("Bell sleeve",[(.377,.275,.277,x,.015),(.19,.30,.305,x,.019),(-.08,.316,.33,x,.02),
         (-.321,.351,.365,x+s*.018,.018),(-.501,.383,.383,x+s*.028,-.001),
         (-.538,.377,.375,x+s*.027,-.001)],"cloth",32,.05)
    loft("Sleeve lining",[(-.521,.372,.375,x+s*.028,-.001),(-.545,.37,.372,x+s*.028,-.001),
                          (-.549,.31,.307,x+s*.028,-.001)],"clothDark",32,.05)
    joint=side+"Hand"
    ell("Palm",(x,-.028,-.013),(.165,.208,.121),"skin",-.11*s)
    for k in range(4):
        fx=x+s*(-.093+k*.061); length=(.185,.224,.207,.162)[k]
        strand("Finger",[(fx,-.097,-.047),(fx+s*.012,-.17,-.064),
               (fx+s*.017,-.113-length,-.094),(fx+s*.013,-.132-length,-.107)],
               [.037,.039,.033,.018],[.047,.044,.031,.017],"skin",count=10)
    strand("Thumb",[(x-s*.089,.057,-.055),(x-s*.14,-.018,-.097),
           (x-s*.18,-.103,-.125),(x-s*.174,-.159,-.157)],
           [.059,.063,.049,.021],[.058,.058,.043,.02],"skin",count=12)
    joint=side+"UpperLeg"; x=-s*.071
    loft("Under robe",[(.59,.31,.296,x,0),(.265,.32,.31,x,.016),
         (-.45,.281,.258,x,.014),(-.59,.241,.223,x,.008)],"under",24)
    joint=side+"LowerLeg"
    loft("Calf and ankle",[(.51,.198,.204,x,.019),(.275,.218,.224,x,.045),
         (.087,.222,.218,x,.062),(-.132,.19,.177,x,.048),(-.42,.133,.146,x,.028),
         (-.621,.143,.151,x,.016)],"skin",24)
    joint=side+"Foot"
    loft("Bare foot",[(.18,.134,.148,x,.019),(.095,.164,.226,x,-.025),
         (-.015,.185,.308,x,-.087),(-.12,.195,.344,x,-.105),(-.15,.171,.312,x,-.104)],"skin",28)
    for k in range(5):
        fx=x+s*(-.139+k*.065); length=.118-.012*k
        ell("Toe",(fx,-.097,-.387+.052*k/4),(.053-.004*k,.054-.004*k,length),"skin",count=12)

# Assemble one multicolour mesh per joint. Store vertices relative to joint centres.
# For an open sheet its inside is visible as well (collar lining, split skirt and face inks).
encoded={}
for body, pieces in groups.items():
    verts=[]; faces=[]; face_colors=[]
    for name,v,f,mat in pieces:
        offset=len(verts); verts.extend(v)
        faces.extend(tuple(offset+i for i in tri) for tri in f)
        face_colors.extend([palette.index(mat)]*len(f))
    used=sorted({i for f in faces for i in f}); ix={old:new for new,old in enumerate(used)}
    verts=[verts[i] for i in used]; faces=[tuple(ix[i] for i in f) for f in faces]
    center=[(min(v[i] for v in verts)+max(v[i] for v in verts))/2 for i in range(3)]
    # Area-weighted normals also keep the cel-like face inks flush with the face.
    normals=[Vector((0,0,0)) for _ in verts]
    for a,b,c in faces:
        normal=(Vector(verts[b])-Vector(verts[a])).cross(Vector(verts[c])-Vector(verts[a]))
        for ix in (a,b,c): normals[ix]+=normal
    buf=bytearray(struct.pack('<HH',len(verts),len(faces)))
    for v,n in zip(verts,normals):
        n.normalize()
        buf.extend(struct.pack('<hhhbbb',*(round((v[i]-center[i])*10000) for i in range(3)),
                               *(round(k*127) for k in n)))
    for f,c in zip(faces,face_colors): buf.extend(struct.pack('<HHHB',*f,c))
    encoded[body]=(center,base64.b64encode(zstandard.ZstdCompressor(level=12).compress(buf)).decode())
    mesh=bpy.data.meshes.new(body)
    mesh.from_pydata([(x,-z,y) for x,y,z in verts],[],faces)
    for k in palette: mesh.materials.append(materials[k])
    for poly,c in zip(mesh.polygons,face_colors):
        poly.material_index=c; poly.use_smooth=True
    mesh.update()
    obj=bpy.data.objects.new(body,mesh); bpy.context.collection.objects.link(obj)
    x,y,z=BONES[body]; obj.location=(x,-z,y)
bpy.context.preferences.filepaths.save_version = 0
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == 'VIEW_3D':
            view=area.spaces.active
            view.shading.color_type='MATERIAL'
            view.overlay.show_overlays=False
            view.region_3d.view_distance=8
            view.region_3d.view_location=(0,0,-1.92)
            view.region_3d.view_rotation=Vector((.20,-1,-.055)).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(ART/"Nagato-Edo.blend"),compress=True)
services=ROOT/'src/server/Services'
out=["--!strict","-- Generated from scripts/build_nagato_edo.py. Coordinates use 1/10000 stud.",
     "return {"," palette={"+",".join(str(int(COLORS[k],16)) for k in palette)+"},"," joints={"]
for body,(center,blob) in encoded.items():
    entry='{offset=Vector3.new('+','.join('%.5f'%c for c in center)+'),\n   data="'+blob+'"}'
    if body=="Head":
        (services/'NagatoEdoHead.luau').write_text('--!strict\n-- Generated from scripts/build_nagato_edo.py.\nreturn '+entry+'\n',encoding='utf8')
        out.append('  Head=require(script.Parent.NagatoEdoHead),')
    else:
        out.append('  '+body+'='+entry+',')
out.extend([" }","}"])
(services/'NagatoEdoGeometry.luau').write_text('\n'.join(out)+'\n',encoding='utf8')
