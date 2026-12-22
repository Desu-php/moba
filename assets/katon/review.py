"""Standalone fire study. Run with Blender 5.2 -b assets/katon/Katon.blend -P assets/katon/review.py.
Use -- --review to render sample frames, or -- --movie for the H.264 reel.
This scene neither requires nor edits Roblox, player rigs or a place file.
"""
import bpy,math,random,sys
from math import pi,tau,sin,cos
from pathlib import Path
from mathutils import Vector as V
here=Path(__file__).resolve().parent
scratch=here.parents[1]/'build'
scratch.mkdir(exist_ok=True)
rng=random.Random(448)
sc=bpy.context.scene
r=sc.render
fps=24
sc.cycles.samples=12
sc.cycles.transparent_max_bounces=32
sc.cycles.max_bounces=1
sc.cycles.use_adaptive_sampling=False
r.use_persistent_data=True
r.resolution_x,r.resolution_y,r.resolution_percentage=1920,1080,100
r.fps=fps
r.filter_size=.9
sc.camera.location=(0,0,64)
sc.camera.data.ortho_scale=16
sc.camera.data.clip_end=150
sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.003,.005,.009,1)
sc.view_settings.view_transform='Standard'
r.film_transparent=False
sc.frame_start=1
sc.timeline_markers.clear()
templates={o.name:o for o in sc.objects if o.type=='MESH'}
for obj in templates.values():
    obj.hide_render=True
    obj.hide_viewport=True
    obj.animation_data_clear()

def group(name):
    global folder
    folder=bpy.data.collections.new(name)
    sc.collection.children.link(folder)
def new(name,data):
    o=bpy.data.objects.new(name,data)
    folder.objects.link(o)
    return o
def plane(name,mat):
    m=bpy.data.meshes.new(name)
    m.from_pydata([(-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0)],[],[(0,1,2,3)])
    uv=m.uv_layers.new()
    for loop in m.loops:
        xy=m.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=((xy.x+1)*.5,(xy.y+1)*.5)
    m.materials.append(mat)
    return m
def rgb(col):
    return tuple((n/255)**2.2 for n in bytes.fromhex(col))+(1.,)
def light(name,color,falloff=None):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    n=m.node_tree
    n.nodes.clear()
    def node(kind,*args):
        ob=n.nodes.new('ShaderNode'+kind)
        for sock,arg in zip(ob.inputs,args):
            if hasattr(arg,'node'): n.links.new(arg,sock)
            else: sock.default_value=arg
        return ob
    def op(k,*args):
        x=node('Math',*args)
        x.operation=k
        return x.outputs[0]
    em=node('Emission',rgb(color))
    final=em.outputs[0]
    if falloff:
        uv=node('TexCoord').outputs['UV']
        d=node('VectorMath',uv,(.5,.5,0))
        d.operation='DISTANCE'
        radial=op('MAXIMUM',0,op('SUBTRACT',1,op('MULTIPLY',d.outputs['Value'],2)))
        a=op('POWER',radial,2.8)
        if name=='Ground':
            noise=node('TexNoise',uv)
            noise.inputs['Scale'].default_value=56
            noise.inputs['Detail'].default_value=3.3
            n.links.new(op('MULTIPLY',op('ADD',.19,op('MULTIPLY',a,1.35)),
                            op('ADD',.82,op('MULTIPLY',noise.outputs[0],.31))),em.inputs[1])
        else:
            tr=node('BsdfTransparent')
            final=node('MixShader',op('MULTIPLY',a,falloff),tr.outputs[0],em.outputs[0]).outputs[0]
    node('OutputMaterial',final)
    return m
group('00  Площадка')
ground=new('Indigo',plane('Ground',light('Ground','253747',1)))
ground.scale=(11,8,1)
ground.location.z=-12
glow=plane('Heat haze',light('Reflected amber','ff7324',.51))
cold=plane('Cold reflection',light('Violet','914aa1',.44))
flare=plane('Sparks',light('Cinders','ffb635'))
red=plane('Vermilion',light('Vermilion','ed4b2a'))
mist=light('Distance','2b3a47')
gold=light('Accent','ffc36a')
ivory=light('Paper','f6eee1')
subtle=light('Mist','97aeb9')
def line(name,pts,col,z,width=.008):
    d=bpy.data.curves.new(name,'CURVE')
    d.dimensions='3D'
    d.bevel_depth=width
    d.bevel_resolution=0
    d.materials.append(col)
    sp=d.splines.new('POLY')
    sp.points.add(len(pts)-1)
    for point,xy in zip(sp.points,pts): point.co=(*xy,z,1)
    return new(name,d)
# Ground markers give a stable measure of light, travel and spread.
for radius in (2.8,5.45,5.54):
    line('Training ring',[(radius*cos(i*tau/128),.22+.54*radius*sin(i*tau/128)) for i in range(129)],mist,-11,.006)
for i in range(-12,13):
    x=i*.52
    line('Distance',[(x,-2.92),(x,-2.92+(.072 if i%4==0 else .026))],mist,-10,.009)
for x in (-5.9,5.9):
    line('Range',[(x-.09,.2),(x+.09,.2)],subtle,-9)
    line('Range',[(x,.11),(x,.29)],subtle,-9)
line('Rule',[(-7.18,-3.25),(7.18,-3.25)],mist,15,.007)
line('Seal',[(-7.16,-3.98),(-7.16,-3.53)],gold,15,.024)
def font(names):
    for f in names:
        p=Path('C:/Windows/Fonts')/f
        if p.exists(): return bpy.data.fonts.load(str(p))
    raise RuntimeError('A Cyrillic font is required')
bold=font(['NotoSans-Bold.ttf','arialbd.ttf'])
regular=font(['NotoSans-Regular.ttf','arial.ttf'])
def caption(text,x,y,size,color,font,align='LEFT'):
    d=bpy.data.curves.new(text,'FONT')
    d.body=text
    d.font=font
    d.size=size
    d.align_x=align
    d.align_y='CENTER'
    d.materials.append(color)
    o=new(text,d)
    o.location=(x,y,16)
    # Bake the Cyrillic outlines, so the review file travels without fonts.
    geo=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o,do_unlink=True)
    o=new(text,geo)
    o.location=(x,y,16)
    return o
caption('К А Т О Н',-7.15,3.88,.44,gold,bold)
caption('ЭСКИЗ  02',7.15,3.88,.36,subtle,regular,'RIGHT')
chapters=[
 ('Гокакью','Огненный шар',4.4),
 ('Хосэнка','Серия огненных снарядов',5.25),
 ('Сюрикены феникса','Залп веером',2.5),
 ('Чёрный Катон','Выдох и три очага',4.9),
 ('Рьюэн Хока','Огненные драконы',3.4),
 ('Гока Мэссицу','Стелющаяся волна',3.2),
 ('Гока Мэккяку','Широкая стена',3.5),
 ('Хайдзингакурэ','Тлеющий пепел',3.5),
 ('Бакуфу Ранбу','Спиральное пламя',3.4),
 ('Каэндзин','Огненный барьер',3.4),
 ('Подготовка Кирина','Четыре выдоха вверх',4.8),
]
def clamp(q): return min(1,max(0,q))
def smooth(q):
    q=clamp(q)
    return q*q*(3-2*q)
def pulse(t,start,end,rise=.16,tail=.32):
    return smooth((t-start)/rise)*smooth((end-t)/tail)
def interval(o,a,b):
    for f,hide in [(0,True),(a,False),(b+1,True)]:
        o.hide_render=hide
        o.hide_viewport=hide
        for prop in ('hide_render','hide_viewport'): o.keyframe_insert(prop,frame=f)
def emit(name,fn,a=0,b=None,step=3,seed=None):
    mesh=templates[name].data if isinstance(name,str) else name
    o=new(name if isinstance(name,str) else mesh.name,mesh)
    phase=rng.random() if seed is None else seed
    o.color=(phase,(phase*7.89)%1,0,1)
    b=min(b if b!=None else length,length)
    a=max(a,0)
    if b<=a:
        bpy.data.objects.remove(o,do_unlink=True)
        return
    low,high=round(a*fps),min(round(b*fps),end-start)
    interval(o,start+low,start+high)
    for f in [*range(low,high,step),high]:
        x,y,z,w,h,ang=fn(f/fps)
        o.location=(x,y,z)
        if name=='Dragon':
            o.rotation_euler=(.25,.96,ang-pi*.5)
            o.scale=(w*.37,w*.37,h*.37)
        else:
            o.rotation_euler=(0,0,ang)
            o.scale=(max(w*.5,.00001),max(h*.5,.00001),1)
        for prop in ('location','rotation_euler','scale'): o.keyframe_insert(prop,frame=f+start)
    return o
def embers(x,y,dx,dy,a,b,count,speed=.6):
    for j in range(count):
        born=rng.uniform(a,b-.35)
        life=rng.uniform(.32,.88)
        xx=x+rng.uniform(-dx,dx)
        yy=y+rng.uniform(-dy,dy)
        vx,vy=rng.uniform(-.4,1.3)*speed,rng.uniform(.45,1.8)*speed
        size=rng.uniform(.023,.063)
        def spark(t):
            u=clamp((t-born)/life)
            sc=size*sin(pi*u)
            return xx+vx*u+.06*sin(7*u+j),yy+vy*u,6,sc,sc*2.3,-.6+.55*sin(u*4+j)
        emit(flare if j%4 else red,spark,born,born+life,3)
def spot(x,y,wx,wy,a,b,blue=False):
    def glowfn(t):
        u=pulse(t,a,b,.25,.3)*(1+.062*sin(t*19))
        return x,y,-6,wx*u,wy*u,0
    emit(cold if blue else glow,glowfn,a,b,4)
def stream(x,y,dx,dy,h,a,b,rise,z=0,phase=0):
    def jet(t):
        u=pulse(t,a,b,rise,.22)
        # Separate leading expansion from the tail's final catch-up.
        d=dx*smooth((t-a)/rise)
        e=(dy+.1*sin(8*t+phase))*smooth((t-a)/rise)
        w=math.hypot(d,e)
        return x+d*.5,y+e*.5,z,w,h*u*(1+.07*sin(14*t+phase)),math.atan2(e,d)
    emit('Jet',jet,a,b,2)
    # A second, thinner current winds across the first, then breaks into
    # slivers of fire. Both the width and the direction change downstream.
    if phase!=0: return
    for i in range(int((b-a)*7)):
        born=a+.05+i*.137
        drift=.61+.34*sin(i*7.87)
        life=.48+.14*cos(i*8.3)
        def peel(t):
            q=clamp((t-born)/life)
            side=(-1)**i
            adv=smooth((t-a)/rise)*(.13+.88*q)
            reach=h*adv*(.12+.31*q)
            off=side*reach*drift
            turn=math.atan2(dy,dx)+side*(.07+.66*q*q)
            flame=pulse(t,born,min(b,born+life),.16,.21)
            return (x+dx*adv,y+dy*adv+off,z-.36,
                    flame*(1.65+1.92*q),flame*(.25+.73*q),turn)
        emit('Jet',peel,born,min(b,born+life),1)
def impact(x,y,t,size):
    def erupt(tick):
        p=clamp((tick-t)/.46)
        h=size*sin(pi*p**.68)
        return x+.24*p,y+.37*p,2,h*1.35,h,-.21
    emit('Burst',erupt,t,t+.46,2)
def fireball(dark):
    half=4.21
    spot(2.4,-.75,9,4,.45,4.3)
    stream(-5.9,.2,9.33,0,2.45,0,3.98,.74)
    def front(t):
        u=pulse(t,0,4.23,.57,.4)
        k=smooth(t/.82)
        s=half*u*(1+.033*sin(t*13))
        return -5.9+8.23*k,.2+.09*sin(t*9),2,s*(1.29+.057*sin(8*t)),s*(1.12+.064*sin(7*t)),.125*sin(t*4)
    emit('Sun',front,0,4.28,2)
    for i in range(22):
        a=.2+i*.161
        def skirt(t):
            u=clamp((t-a)/.68)
            xx=-5.9+8.23*smooth(t/.82)
            w=sin(pi*u)**.64
            return xx+1.24-3.35*u,.17+(-1)**i*(.53+u*1.48),1,2.1*w,1.45*w,(-1)**i*.56
        emit('Sun',skirt,a,a+.68,2)
    embers(2.45,.66,2,1.17,.51,4.27,58,.77)
    if dark:
        for i in range(3):
            a=2.98+i*.064
            x=-2.52+3.08*i
            spot(x,-.72,4,2.1,a,4.88,True)
            for j in range(3):
                def black(t):
                    u=pulse(t,a,4.85,.25,.25)
                    h=(2+.45*cos(11*t+j)+.21*(j==1))*u
                    return x+.64*(j-1),-.96+h*.37,4+.1*j,1.68*u,h,.18*sin(t*7+j)
                emit('Black',black,a,4.85,2)
        for i in range(4):
            def corona(t):
                u=pulse(t,.39,4.03,.49,.19)
                theta=t*3.2+i*pi*.5
                return -5.9+8.23*smooth(t/.82)+1.55*cos(theta),.23+sin(theta)*1.32,3,1.16*u,1.75*u,theta-1.5
            emit('Black',corona,.39,4.03,2)

def volley(kind):
    fan=kind==3
    sky=kind==11
    dragons=kind==5 or sky
    count=14 if fan else 4 if sky else 10 if dragons else 20
    for i in range(count):
        a=.35 if fan else .4+i if sky else .2+i*.2
        life=1.28 if fan else .93 if sky else 1.12
        x,y=(-1.65,-2.64) if sky else (-5.9,.2)
        angle=((i/13-.5)*1.12 if fan else rng.uniform(-.44,.44))
        dx,dy=(2.6+(i%2)*1.03,5.72) if sky else (11.25*cos(angle),5.3*sin(angle))
        def missile(t):
            u=clamp((t-a)/life)
            arc=sin(pi*u)*(.14 if not sky else .31)
            return x+dx*u,y+dy*u+arc
        def flight(t):
            xx,yy=missile(t)
            u=pulse(t,a,a+life,.12,.12)
            scale=(1.58 if dragons else .59)*u
            return xx,yy,3+i*.02,scale,scale,math.atan2(dy,dx)+.08*sin(12*t+i)
        if dragons:
            emit('Dragon',flight,a,a+life,2)
            # Shift heat over the rear of the model. The eyes and front
            # of the jaws stay clear, the mane separates during flight.
            for k in (-1,0,1):
                def mane(t):
                    xx,yy=missile(t)
                    u=pulse(t,a,a+life,.15,.17)
                    rot=math.atan2(dy,dx)
                    d=u*(.81+.15*cos(16*t+i+k))
                    f=u*(.39*k+.14*sin(15*t+2*k+i))
                    return (xx-cos(rot)*d-sin(rot)*f,yy-sin(rot)*d+cos(rot)*f,
                            4.7+i*.03,2.09*u,1.01*u,rot-.24*k+.2*sin(12*t+i+k))
                emit('Sun',mane,a,a+life,2)
        if fan:
            def blade(t):
                xx,yy=missile(t)
                u=pulse(t,a,a+life,.1,.14)
                return xx,yy,4+i*.01,.31*u,.31*u,t*17
            emit('Shuriken',blade,a,a+life,2)
        def trail(t):
            xx,yy=missile(t)
            u=pulse(t,a,a+life,.11,.17)
            scale=(1.23 if dragons else .53 if fan else .73)*u
            rot=math.atan2(dy,dx)
            off=scale*.52 if dragons else scale*.2
            return xx-cos(rot)*off,yy-sin(rot)*off,1+i*.01,scale*1.77,scale,rot
        emit('Sun',trail,a,a+life,2)
        if fan:
            def comet(t):
                xx,yy=missile(t)
                u=pulse(t,a,a+life,.39,.18)
                rot=math.atan2(dy,dx)
                return xx-cos(rot)*u*.55,yy-sin(rot)*u*.55,.9+i*.01,1.32*u,.35*u,rot
            emit('Jet',comet,a,a+life,2)
        else:
            def tail(t):
                xx,yy=missile(t)
                u=pulse(t,a,a+life,.24,.13)
                rot=math.atan2(dy,dx)
                w=(3.2 if dragons else 1.63)*u
                return xx-cos(rot)*w*.67,yy-sin(rot)*w*.67,.2+i*.01,w,w*.33,rot
            emit('Jet',tail,a,a+life,2)
        if not sky:
            impact(x+dx,y+dy,a+life-.15,.74 if fan else 1.12)
    if sky:
        for i in range(6):
            emit('Ash',lambda t:(.92+cos(i*5)*1.9+.26*t,2.97+.25*sin(i*5),-.4+i*.02,
                2.8*pulse(t,.62,4.79,.81),1.36*pulse(t,.62,4.79,.81),0),.62,4.78)
        embers(-1.37,-1.73,.7,.64,.24,4.58,42)
    else: embers(4.66,.21,.78,1.86,1.35,length,31)
def front(wall):
    n=11 if wall else 9
    tmax=length-.25
    reach=9.81 if wall else 9.17
    rise=.98 if wall else 1.16
    spot(2,-.46,12,5.2,0,length)
    for i in (-1,0,1):
        stream(-5.9,.2,reach-(.33 if i!=0 else 0),i*(1.66 if wall else .66),
               4.04 if wall else 1.43,.015*abs(i),tmax,rise,-.25*i,i)
    for i in range(n):
        side=i*2/(n-1)-1
        def tongue(t):
            u=pulse(t,0,length-.04,rise,.39)
            spread=smooth(t/rise)
            wave=(.5+.5*sin(t*9+i*3))
            x=-5.9+(reach-.98*side*side+.58*sin(t*6+i*.8))*spread
            y=.2+side*(2.26 if wall else 1.36)*spread+.16*sin(i*7+t*6)*spread
            h=(2.34 if wall else 1.42)*u*(.89+.39*wave)
            return x,y-.24+h*.13,.75+.69*cos(7*i),(3.23 if wall else 2.51)*u,h,-.35*side-.11+.31*sin(i*5+t*4)
        emit('Sun' if wall else 'Burst',tongue,0,length,2)
    if not wall:
        # A ground-hugging rolling wave leaves small fires in its wake.
        for k in range(25):
            offset=k/24
            x=-4.82+offset*8.61
            y=.21+sin(k*4.3)*(.35+offset*.86)
            ign=.14+.96*offset
            dead=length-.09-.58*(1-offset)
            def rolling(t):
                size=pulse(t,ign,dead,.24,.48)
                h=size*(.77+.63*offset+.37*sin(11*t+k))
                return x+.41*sin(5*t+k),y+h*.12,1.9+k*.012,1.77*size,h,-.37+.41*sin(k+t*6.2)
            emit('Burst',rolling,ign,dead,2)
    else:
        for k in range(13):
            def sheet(t):
                a=.19+.03*abs(k-6)
                u=pulse(t,a,length-.18,.69,.42)
                w=smooth((t-a)/.72)
                return (-5.9+8.8*w+.56*sin(t*7+k),.22+(k-6)*.35*w,
                        .6+k*.02,3.49*u,(2.51+.43*sin(t*6+k))*u,.63*sin(5*t+k))
            emit('Sun',sheet,.19,length-.18,2)
        # Shed flecks from the advancing lip at different times.
        for j in range(43):
            a=.49+.052*j
            side=sin(8.9*j)
            def crest(t):
                q=clamp((t-a)/.51)
                u=sin(pi*q)**.7
                reach=smooth(t/rise)
                return (-5.9+(9.68-side*side+1.63*q)*reach,.22+side*(1.88+q*.66)*reach,
                    2+j*.01,u*(1.83+.51*q),u*1.51,side*.37+sin(8*t+j)*.31)
            emit('Burst',crest,a,a+.51,2)
    embers(3.47,.15,1.5,2.05 if wall else 1.28,rise,length-.11,55)
def smoke(ward):
    n=21 if ward else 16
    for i in range(n):
        a0=tau*i/n
        def puff(t):
            u=pulse(t,0,length-.05,.23 if ward else .71,.47)
            a=a0+t*(.22 if ward else .43)
            radius=(4.12+.12*sin(i*5+t*4) if ward else (3.09+cos(7*i)+.29*sin(t*4+i)))*smooth(t/(.21 if ward else .84))
            x,y=radius*cos(a),.04+radius*.5*sin(a)
            h=(2.52 if ward else 2.41)*u*(.86+.17*sin(8*t+i))
            return x,y+.28,1-sin(a),u*(2.62 if ward else 3.87),h,.14*sin(7*t+i)
        emit('Ward' if ward else 'Ash',puff,step=2)
        if not ward:
            def hot(t):
                x,y,z,w,h,rot=puff(t)
                u=pulse(t,0,1.26,.19,.57)
                return x,y,z+.1,u*1.3,u*1.5,rot
            emit('Burst',hot,0,1.3,2)
    if not ward:
        for k in range(7):
            def cloud(t):
                u=pulse(t,.04,length-.02,.69,.74)
                return (1.88*cos(k+t*.6),.3+.89*sin(k+t*.6),-.5+k*.032,
                        u*4.12,u*(2.7+.38*sin(t*6+k)),.19*sin(k+t))
            emit('Ash',cloud,0,length)
    embers(0,0,4,1.93,.16,length-.23 if ward else 1.4,47,.68)
def helix():
    spot(1.5,.21,10,4,0,3.25)
    stream(-5.9,.2,10.83,0,1.12,.01,3.07,1.49)
    # Discrete eddies along an expanding 3D spiral. Foreground and far side
    # exchange depth around the jet, and each packet dissipates independently.
    for i in range(68):
        a=i*.037
        lifetime=.83
        def knot(t):
            q=clamp((t-a)/lifetime)
            phase=q*tau*1.47-t*4.93
            reach=10.8*smooth(t/1.58)
            rad=q*reach*.202
            u=pulse(t,a,min(a+lifetime,3.32),.11,.193)
            scale=(.45+q*1.47)*u*(.98+.18*sin(i*2.47+t*11))
            rot=math.atan2(rad*cos(phase)*8,reach)
            return -5.9+reach*q,.2+rad*sin(phase),rad*cos(phase),scale*2.19,scale,rot
        emit('Sun' if i%3==1 else 'Jet',knot,a,a+lifetime,1)
    embers(3,.27,1.92,1.54,1.14,3.29,44)
start=1
samples=[]
for i,(title,desc,length) in enumerate(chapters,1):
    end=start+round(length*fps)-1
    group(f'{i:02}  {title}')
    sc.timeline_markers.new(f'{i:02}  {title}',frame=start)
    samples.append(start+round(fps*(1.17 if i==3 else 3.5 if i==4 else min(1.83,length*.55))))
    interval(caption(f'{i:02}   /   11',-6.87,-3.75,.38,gold,bold),start,end)
    interval(caption(title,-5.36,-3.73,.6,ivory,bold),start,end)
    interval(caption(desc,7.13,-3.75,.43,subtle,regular,'RIGHT'),start,end)
    if i in (1,4): fireball(i==4)
    if i in (2,3,5,11): volley(i)
    if i in (6,7): front(i==7)
    if i in (8,10): smoke(i==10)
    if i==9: helix()
    start=end+1
sc.frame_end=end
sc.frame_set(samples[0])
sc.render.filepath='//Katon-Review.mp4'
# Each chapter is independently seekable in a local video player.
r.ffmpeg.gopsize=fps
r.image_settings.media_type='VIDEO'
r.image_settings.file_format='FFMPEG'
r.ffmpeg.format='MPEG4'
r.ffmpeg.codec='H264'
r.ffmpeg.constant_rate_factor='HIGH'
r.ffmpeg.ffmpeg_preset='GOOD'
bpy.context.preferences.filepaths.save_version=0
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.shading.type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(here/'Katon-Review.blend'))
print('Reel:',end,'frames',len(sc.objects),'objects',samples)
if '--review' in sys.argv:
    r.image_settings.media_type='IMAGE'
    r.image_settings.file_format='JPEG'
    r.resolution_percentage=37
    sc.cycles.samples=4
    for i,f in enumerate(samples,1):
        sc.frame_set(f)
        r.filepath=str(scratch/f'Fire-{i:02}.jpg')
        bpy.ops.render.render(write_still=True)
elif '--movie' in sys.argv:
    bpy.ops.render.render(animation=True)
