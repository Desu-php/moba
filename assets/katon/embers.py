"""Blender flame shader plates. Frames are evaluated in Blender, no external footage."""
from math import tau
import bpy
import numpy as np

LAYERS = ['Sun','Jet','Burst','Ash','Black','Ward']
# Signed distance to the surface selects the cel tone. The outer two stops
# are transparent embers. Dark cores and pale rims keep the elements separate.
FIRE = [(0,'f9410a',0),(.10,'ff5208',.14),(.18,'c72712',.79),(.205,'ec3d0b',.97),
        (.305,'fa5110',1),(.338,'ff7d14',1),(.45,'ff9e18',1),(.48,'ffca32',1),
        (.60,'ffdb4b',1),(.65,'fff295',1),(.82,'fff9d5',1)]
INK = [(0,'68204d',0),(.11,'a23b62',.15),(.18,'c48adf',.78),(.214,'512759',1),
       (.315,'291331',1),(.344,'100b1d',1),(.49,'0e0915',1),(.57,'190e24',1),(.92,'070712',1)]
RUBY = [(0,'ea1e27',0),(.09,'f52535',.12),(.18,'a90d2a',.73),(.21,'b7132c',.92),
        (.32,'df1133',.96),(.356,'ff3040',.97),(.49,'ff434a',1),(.52,'ff8164',1),(.81,'ffe299',1)]
DUST = [(0,'9c7c71',0),(.14,'56454a',.26),(.21,'443746',.77),(.36,'53414a',.94),
        (.39,'725963',.98),(.56,'816b70',1),(.59,'a38578',1),(.95,'e1b892',1)]

def plasma(name):
    mat=bpy.data.materials.new(name+' • ink and heat')
    mat.use_nodes=True
    g=mat.node_tree
    g.nodes.clear()
    def wire(socket,val):
        if hasattr(val,'node'): g.links.new(val,socket)
        else: socket.default_value=val
    def node(typ,*inputs):
        obj=g.nodes.new('ShaderNode'+typ)
        for socket,val in zip(obj.inputs,inputs): wire(socket,val)
        return obj
    def op(kind,*args):
        o=node('Math',*args)
        o.operation=kind
        return o.outputs[0]
    def add(a,*args):
        for b in args: a=op('ADD',a,b)
        return a
    def mul(a,*args):
        for b in args: a=op('MULTIPLY',a,b)
        return a
    def sub(a,b): return op('SUBTRACT',a,b)
    def sq(a): return mul(a,a)
    def length(a,b): return op('SQRT',add(sq(a),sq(b)))
    def sine(a): return op('SINE',a)
    def ab(a): return op('ABSOLUTE',a)
    def saturate(a): return op('MAXIMUM',0,op('MINIMUM',1,a))
    def noise(x,y,z,w,scale):
        o=node('TexNoise')
        o.noise_dimensions='4D'
        o.inputs['Scale'].default_value=scale
        o.inputs['Detail'].default_value=1.8
        o.inputs['Roughness'].default_value=.56
        o.inputs['Distortion'].default_value=.21
        wire(o.inputs['Vector'],node('CombineXYZ',x,y,z).outputs[0])
        wire(o.inputs['W'],w)
        return mul(sub(o.outputs[0],.5),4.9)
    uv=node('SeparateXYZ',node('TexCoord').outputs['UV']).outputs
    x,y=[sub(mul(u,2),1) for u in [uv[0],uv[1]]]
    t=node('Value')
    t.name='Cycle'
    t.label='One cycle in 16 frames'
    t.outputs[0].driver_add('default_value').driver.expression='(frame-1)/16'
    variation=node('SeparateXYZ',node('ObjectInfo').outputs['Color']).outputs
    # Variance is zero on the atlas. Individual plumes in the review
    # additionally vary in speed and in the spatial slice of turbulence.
    offset=variation[0]
    seed=variation[1]
    phase=mul(add(mul(t.outputs[0],add(1,mul(seed,-.46))),offset),tau)
    jet=name=='Jet'
    ball=name=='Sun'
    # Advection on a torus, so heat moves in a continuous direction on the loop seam.
    along=y
    cross=x
    if jet: along,cross=x,y
    if ball: along=add(mul(x,-.75),mul(y,.48))
    angle=sub(mul(along,6.8 if jet else 3.7),phase)
    a,b=mul(sine(angle),.36),mul(op('COSINE',angle),.36)
    swirl=noise(cross,a,b,add(mul(along,.21),mul(seed,4.76)),1.65)
    bend=add(cross,mul(swirl,.195))
    roll=noise(bend,b,a,add(mul(along,.24),mul(seed,2.32)),2.55)
    fleck=noise(add(bend,mul(roll,.08)),a,b,mul(along,.39),6.5)
    flow=add(mul(swirl,.19),mul(roll,.13),mul(fleck,.055))
    opacity=1
    if ball:
        radius=length(sub(x,.05),add(y,.018))
        # Turbulent fingers break through the cooling edge, leaving a hot centre.
        shell=mul(saturate(add(.6,mul(x,-.54),mul(y,.32))),.84)
        v=add(.74,mul(radius,-.935),mul(flow,add(.74,shell)),
              mul(.11,sine(add(mul(radius,11),mul(swirl,2.2),phase))))
    elif jet:
        q=mul(add(x,1),.5)
        # Eddies grow with distance from the throat. Keeping the advected
        # coordinates upstream of the warp avoids a pulsating straight cone.
        width=mul(add(.039,mul(q,.76)),add(.95,mul(swirl,.31),mul(roll,.21)))
        center=add(y,mul(q,swirl,.31),mul(q,sine(sub(mul(x,9),phase)),.156),
                   mul(q,sine(sub(mul(x,15),mul(phase,2))),.063))
        v=add(.73,mul(op('DIVIDE',ab(center),op('MAXIMUM',.02,width)),-.76),mul(flow,add(.61,q)))
        opacity=saturate(mul(2.8,sub(1,q)))
    elif name=='Ash':
        v=add(.77,mul(length(x,y),-.84),mul(flow,.82),mul(y,.13))
    else:
        q=mul(add(y,1),.5)
        drift=mul(q,add(mul(.35,sine(add(mul(y,5),phase))),mul(.29,swirl)))
        v=add(.83,mul(q,-.88),mul(ab(add(x,drift)),-.71),mul(flow,1.23))
        # Taper a rounded foot into several independent, rising tips.
        v=op('MINIMUM',v,add(.94,mul(length(mul(x,.96),mul(add(y,.26),1.1)),-.9),flow))
    ramp=node('ValToRGB',v)
    ramp.label='Heat bands and transparent rim'
    stops=ramp.color_ramp.elements
    stops.remove(stops[1])
    table={'Black':INK,'Ward':RUBY,'Ash':DUST}.get(name,FIRE)
    for i,(place,col,alpha) in enumerate(table):
        el=stops.new(place) if i else stops[0]
        el.color=tuple((n/255)**2.2 for n in bytes.fromhex(col))+(alpha,)
    # Dissolve on a curved noisy boundary inside the UV extent to keep tips
    # from being clipped against a straight plane edge.
    extent=ab(y) if jet else length(x,y)
    fringe=add(.968,mul(roll,.064),mul(swirl,-.047))
    fade=mul(saturate(mul(sub(fringe,extent),5.1)),
             saturate(mul(sub(.995,extent),11)))
    alpha=mul(ramp.outputs[1],fade,opacity)
    trans=node('BsdfTransparent')
    emit=node('Emission',ramp.outputs[0])
    mix=node('MixShader',alpha,trans.outputs[0],emit.outputs[0])
    out=node('OutputMaterial',mix.outputs[0])
    # Keep the editable node graph laid out from coordinates to output.
    depth={}
    def visit(n,d):
        if depth.get(n,-1)>=d: return
        depth[n]=d
        for pin in n.inputs:
            for link in pin.links: visit(link.from_node,d+1)
    visit(out,0)
    count={}
    for n,d in depth.items():
        slot=count.get(d,0)
        n.location=(-d*300, -slot*430)
        count[d]=slot+1
    return mat

def setup(scene):
    planes=[]
    for i,name in enumerate(LAYERS):
        bpy.ops.mesh.primitive_plane_add()
        p=bpy.context.object
        p.name=name
        p.color=(0,0,0,1)
        p.data.materials.append(plasma(name))
        planes.append(p)
    return planes

def bake(scene,base):
    # Render the entire loop in one pass, with a phase offset per instance.
    for ob in list(scene.objects):
        if ob.type=='MESH': ob.hide_render=True
    for i,name in enumerate(LAYERS):
        p=scene.objects[name]
        for k in range(16):
            v=p.copy()
            v.animation_data_clear()
            scene.collection.objects.link(v)
            v.color=(k/16,0,0,1)
            v.hide_render=False
            v.rotation_euler=(0,0,0)
            v.location=(2*(k%8)-7,11-i*4-(k//8)*2,0)
            v.scale=(1,1,1)
    camera=scene.camera
    camera.location=(0,0,15)
    camera.rotation_euler=(0,0,0)
    camera.data.ortho_scale=24
    scene.frame_set(1)
    scene.render.film_transparent=True
    scene.render.resolution_x,scene.render.resolution_y=1024,1536
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.dither_intensity=0
    scene.render.filter_size=.6
    scene.cycles.samples=4
    scene.cycles.use_adaptive_sampling=False
    scene.render.filepath=str(base/'build/KatonCells.png')
    bpy.ops.render.render(write_still=True)
    im=bpy.data.images.load(scene.render.filepath,check_existing=False)
    im.colorspace_settings.name='Non-Color'
    data=np.empty(len(im.pixels),dtype=np.float32)
    im.pixels.foreach_get(data)
    rgba=np.rint(data.reshape(1536,1024,4)[::-1]*255).astype(np.uint8)
    assert all(len({row.tobytes() for row in np.stack(np.split(group,2)).reshape(2,128,8,128,4).transpose(0,2,1,3,4).reshape(16,128,128,4)})==16 for group in np.split(rgba,6))
    return np.split(rgba,3)
