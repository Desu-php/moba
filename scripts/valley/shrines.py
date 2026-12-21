"""SingleLane architecture. Blender XY is the ground, local -Y faces the lane.

The palette holds display RGB bytes so the scene exporter can transfer them
directly to the face colors of the in-game meshes.
"""
from math import cos, sin, tau

import bpy
from mathutils import Vector


INK, BEAM, CEDAR, LACQUER = "272835", "513e3a", "944432", "cc5236"
GOLD, BRASS, PAPER, IVORY = "edbc68", "ad7949", "dcc19a", "f9eaca"
SLATE, JADE, TILE, RIDGE = "344956", "4b7179", "5f868a", "759998"
BASALT, SHALE, STEEL, AZURE = "333341", "484a59", "6a6d78", "3d5668"
BLOOD, RED, SUN, EMBER = "772235", "b6383d", "ffe396", "ff754d"
STONE, LIGHT, MOSS, DARKEST = "848272", "aba793", "6a754c", "545950"


class Model:
    """Keep a single editable mesh per reusable architectural element."""

    def __init__(self, name):
        self.name, self.vertices, self.faces, self.colors = name, {}, [], []

    def face(self, color, points):
        indices = tuple(self.vertices.setdefault(tuple(v), len(self.vertices)) for v in points)
        self.faces.append(indices)
        self.colors.append(color)

    def finish(self):
        data = bpy.data.meshes.new(self.name)
        data.from_pydata(list(self.vertices), [], self.faces)
        palette = list(dict.fromkeys(self.colors))
        for color in palette:
            label = "Shrine_" + color
            mat = bpy.data.materials.get(label) or bpy.data.materials.new(label)
            mat.diffuse_color = (*[v / 255 for v in bytes.fromhex(color)], 1)
            data.materials.append(mat)
        for polygon, color in zip(data.polygons, self.colors):
            polygon.material_index = palette.index(color)
        data.update()
        obj = bpy.data.objects.new(self.name, data)
        obj["kit"] = self.name
        bpy.context.collection.objects.link(obj)

    def bands(self, lower, upper, color):
        for i in range(len(lower)):
            j = (i + 1) % len(lower)
            self.face(color, (lower[i], lower[j], upper[j], upper[i]))

    def stack(self, rings, colors):
        self.face(colors[0], rings[0][::-1])
        for i, color in enumerate(colors):
            self.bands(rings[i], rings[i + 1], color)
        self.face(colors[-1], rings[-1])

    def plinth(self, x, y, levels, colors):
        self.stack([[(x + a*w/2, y + b*d/2, z) for a,b in CORNERS]
                    for z,w,d in levels], colors)

    def box(self, x, y, z, w, d, h, color):
        self.plinth(x, y, [(z-h/2,w,d), (z+h/2,w,d)], [color])

    def cylinder(self, x, y, levels, colors, count=8):
        self.stack([[(x+r*u, y+r*v, z) for u,v in circle(count)]
                    for z,r in levels], colors)

    def timber(self, a, b, width, color, depth=None):
        a, b = Vector(a), Vector(b)
        axis = (b-a).normalized()
        v = Vector((0, 1, 0)) if abs(axis.y) < .99 else Vector((1, 0, 0))
        u = v.cross(axis).normalized() * (width/2)
        v = axis.cross(u).normalized() * ((depth or width)/2)
        self.stack([[p+s*u+t*v for s,t in CORNERS] for p in (a, b)], [color])

    def relief(self, path, y, thickness, color):
        # Polygon outline in the XZ plane, positive face points toward -Y.
        if sum(x*t-z*s for (x,z),(s,t) in zip(path, path[1:]+path[:1])) < 0:
            path = path[::-1]
        self.stack([[(x,depth,z) for x,z in path] for depth in (y+thickness,y)], [color])


CORNERS = ((-1,-1), (1,-1), (1,1), (-1,1))


def circle(n):
    return [(cos(tau*(i+.5)/n), sin(tau*(i+.5)/n)) for i in range(n)]


def mon(m, x, y, z, r, moon):
    """Raised brass sun or eclipse seal on cloth, lintel and stone."""
    m.relief([(x+r*u,z+r*v) for u,v in circle(12)], y, .08, IVORY if moon else GOLD)
    if moon:
        m.relief([(x+r*(.25+.78*u),z+r*(.23+.78*v)) for u,v in circle(10)],
                 y-.04, .06, BLOOD)
    else:
        m.relief([(x+r*.67*u,z+r*.67*v) for u,v in circle(8)], y-.04, .07, AZURE)
        m.relief([(x,z+r*.53), (x+r*.28,z), (x,z-r*.53), (x-r*.28,z)], y-.08, .06, GOLD)


def roof(m, width, depth, eave, rise, bays):
    """Tiled saddle with curved sides, projecting corners and shadow under the eaves."""
    xs = [i*2/bays-1 for i in range(bays+1)]
    ys = (-1, -.42, 0, .42, 1)

    def tile(x, y, dz=0):
        return (x*width/2*(.89+.11*abs(y)), y*depth/2,
                eave + rise*(1-abs(y))**1.65 + x**4*(.28+.6*abs(y)) + dz)

    for i, (a,b) in enumerate(zip(xs, xs[1:])):
        for j, (p,q) in enumerate(zip(ys, ys[1:])):
            base = RIDGE if j in (0,3) else TILE
            color = JADE if (i+j*7) % 5 == 2 or j == 2 else base
            m.face(color, (tile(a,p),tile(b,p),tile(b,q),tile(a,q)))
            # Broad half-round tile joints catch the high sun.
            for dx, shade in ((-.011,SLATE),(.011,RIDGE)):
                if i == 0:
                    continue
                strip = (tile(a,p,.11), tile(a+dx,p,.01), tile(a+dx,q,.01), tile(a,q,.11))
                m.face(shade, strip if dx > 0 else strip[::-1])
        for side in (-1, 1):
            edge = (tile(a,side), tile(b,side))
            if side > 0:
                edge = edge[::-1]
            edge2 = [(x,y,z-.26) for x,y,z in edge]
            edge3 = [(x,y,z-.47) for x,y,z in edge]
            m.face(SLATE, (edge2[0],edge2[1],edge[1],edge[0]))
            m.face(LACQUER, (edge3[0],edge3[1],edge2[1],edge2[0]))
            m.face(BEAM, (edge3[1],edge3[0],tile(a if side<0 else b,0,-.45*rise),
                         tile(b if side<0 else a,0,-.45*rise)))
    m.box(0,0,eave+rise+.19,width*.91,.66,.43,SLATE)
    for sign in (-1,1):
        for j,(p,q) in enumerate(zip(ys,ys[1:])):
            m.timber(tile(sign,p,-.13), tile(sign,q,-.13), .43, SLATE)
        m.timber((sign*width*.4,0,eave+rise+.2),
                 (sign*width*.46,0,eave+rise+.64),.51,GOLD,.7)


def cedar_gate():
    m = Model("CedarGate")
    for s in (-1,1):
        x = 8.1*s
        m.plinth(x,0,[(0,3.25,3.25),(.4,3.25,3.25),(.95,2.6,2.6),(1.36,2.6,2.6)],
                 [DARKEST, LIGHT, STONE])
        m.cylinder(x,0,[(1.35,1.14),(2.4,1.14),(2.52,1.07),(10.8,.91),(12.6,.91)],
                   [INK,BRASS,LACQUER,CEDAR],8)
        m.cylinder(x,0,[(7.8,1.02),(8.03,1.02),(8.45,1.02),(8.56,1.02)],
                   [BRASS,BEAM,GOLD],8)
        m.box(x,0,11.83,3.3,2.3,.58,CEDAR)
        m.box(x,0,12.3,4.55,3.05,.45,LACQUER)
        m.timber((s*7.5,0,9.3),(s*5,0,12.35),.45,CEDAR,.9)
        m.box(s*10.28,0,9.26,.52,1.42,.99,INK)
        m.box(s*9.95,0,9.26,.19,1.4,.95,BRASS)
        m.timber((s*6.8,-1,11.66),(s*6.8,-1,10.75),.09,INK)
        m.cylinder(s*6.8,-1,[(9.48,.32),(9.68,.32),(9.89,.55),(10.43,.55),
                              (10.66,.32),(10.86,.32)],[INK,EMBER,SUN,EMBER,INK],6)
    m.box(0,0,9.27,20.42,1.25,.83,LACQUER)
    m.box(0,0,12.39,21.3,1.83,.89,CEDAR)
    m.box(0,0,12.85,21.36,1.94,.34,BRASS)
    m.box(0,-.72,10.85,2.93,.73,3.56,GOLD)
    m.box(0,-1.13,10.85,2.53,.21,3.1,AZURE)
    mon(m,0,-1.3,10.85,.94,False)
    roof(m,24,6,13.1,2.11,11)
    m.finish()


def rock_gate():
    m = Model("RockGate")
    for s in (-1,1):
        x = s*8.5
        m.plinth(x,0,[(0,6.4,6.2),(.6,6.4,6.2),(1.57,5.48,5.48),(2.15,5.48,5.48)],
                 [BASALT,STEEL,SHALE])
        m.plinth(x,0,[(2.13,4.94,4.84),(10.8,4.49,4.38),(11.65,5.4,5.1)],
                 [BASALT,SHALE])
        for z,w,d,h,c in [(2.54,5.15,4.92,.44,INK),(9,4.89,4.85,.7,BLOOD),
                            (9.44,4.98,4.86,.17,RED),(11.68,5.99,5.6,.62,STEEL)]:
            m.box(x,0,z,w,d,h,c)
        for side in (-1,1):
            m.box(x,side*2.32,5.77,3,.28,5.62,SHALE)
            m.box(x,side*2.52,5.65,2.6,.2,5.1,BASALT)
            m.timber((x+s*.55,side*2.65,3.68),(x-s*.57,side*2.65,7.64),.27,STEEL)
            m.timber((x-s*.55,side*2.72,3.68),(x+s*.57,side*2.72,7.64),.27,BLOOD)
        m.relief([(s*9.4,13),(s*7,13.5),(s*11.95,15.98),(s*11.51,14.3)],-2.5,5,SHALE)
        m.relief([(s*8.86,13.67),(s*11.9,15.94),(s*11.35,14.95)],-2.56,5.12,RED)
        for a,b in ((8.8,5),(5,2.5),(2.5,0)):
            m.timber((s*a,-2.59,9.26+.035*a*a),(s*b,-2.59,9.26+.035*b*b),.32,RED)
        for x0 in (2.2,4.85,7.33):
            z = 9.26+.035*x0*x0
            m.timber((s*x0,-2.57,z),(s*x0-.08,-2.59,z-.88),.48,PAPER,.12)
            m.timber((s*x0+.07,-2.58,z-.8),(s*x0-.21,-2.58,z-1.58),.33,RED,.14)
    m.box(0,0,12.6,23.2,4.7,1.45,BASALT)
    m.box(0,0,13.47,22.2,4.87,.32,BLOOD)
    m.plinth(0,0,[(13.6,19.7,4.2),(14.31,17.7,3.8)],[SHALE])
    for r,y,c in ((2.6,-2.61,INK),(2.16,-2.77,STEEL),(1.92,-2.91,BLOOD)):
        m.relief([(r*u,13.24+r*v) for u,v in circle(8)],y,.55,c)
    mon(m,0,-3,13.24,1.45,True)
    m.finish()

def watch_house():
    m = Model("WatchHouse")
    m.plinth(0,0,[(0,13,11.9),(.46,13,11.9),(1.32,11.62,10.38),(1.67,11.62,10.38)],
             [DARKEST,STONE,LIGHT])
    m.box(0,0,4.37,10.93,9.78,5.44,PAPER)
    m.box(0,0,2.01,11.18,10.12,.57,BEAM)
    m.box(0,0,7.1,13.03,11.81,.91,BEAM)
    m.box(0,0,7.63,13.29,12.01,.29,CEDAR)
    m.box(0,0,9.82,10.35,9.21,4.18,BRASS)
    for s in (-1,1):
        m.box(0,s*4.91,4.4,3.28,.24,4.33,BEAM)
        m.box(0,s*5.07,4.28,2.86,.16,3.94,CEDAR)
        m.box(0,s*4.67,9.84,10.5,.21,2.77,IVORY)
        m.box(s*5.21,0,9.84,.21,9.6,2.77,IVORY)
        for t in (-1,1):
            m.box(s*5.34,t*4.81,4.26,.56,.58,5.21,BEAM)
            m.box(s*5.18,t*4.64,9.83,.56,.58,4.34,LACQUER)
            m.box(s*5.29,t*1.55,9.83,.34,.31,3.94,BEAM)
            m.box(t*1.86,s*4.78,9.83,.31,.34,3.94,BEAM)
            m.box(s*6.13,t*5.5,8.48,.42,.46,1.47,CEDAR)
            m.box(s*6.13,t*5.5,9.26,.44,.48,.25,BRASS)
        m.box(0,s*5.5,8.81,13,.29,.32,LACQUER)
        m.box(s*6.14,0,8.81,.29,11.6,.32,LACQUER)
        m.box(0,s*4.78,11.56,12.95,.81,.59,BEAM)
    m.box(0,0,11.77,12.23,9.79,.84,CEDAR)
    m.box(0,0,12.28,11.55,6.12,.72,BEAM)
    roof(m,17,14,12.19,3.05,10)
    m.finish()


def rampart():
    m = Model("Rampart")
    m.plinth(0,0,[(0,21,3.81),(3.69,21,2.19)],[DARKEST])
    for i in range(3):
        # Brick widths change each course. Stagger the joins on both faces.
        cuts = ([-10.5,-8,-3,1,7,10.5], [-10.5,-6,-2,3,8.5,10.5],
                [-10.5,-7.8,-4,.5,5,10.5])[i]
        for j,(a,b) in enumerate(zip(cuts,cuts[1:])):
            w = b-a-.11
            m.plinth((a+b)*.5,0,[(1.21*i,w,4.08-.54*i),(1.21*i+1.11,w-.08,3.58-.54*i)],
                     [(STONE,"948f7f",LIGHT,"817e74")[(i+j*3)%4]])
    m.box(0,0,3.74,21,2.62,.41,BEAM)
    m.box(0,0,4.92,21,1.88,1.96,PAPER)
    for x in (-10.25,-5,0,5,10.25):
        m.box(x,0,4.89,.5,2.13,2,CEDAR)
    m.box(0,0,5.8,21,2.81,.36,CEDAR)
    for i in range(14):
        x = i*1.5-9.75
        m.plinth(x,0,[(5.95,1.5,3.74),(6.78,1.43,.79)], [TILE if i%3 else JADE])
    m.box(0,0,6.85,21,.85,.3,SLATE)
    m.finish()


def ruin():
    m = Model("Ruin")
    for s in (-1,1):
        x,y = 3.67*s, .7*s
        m.plinth(x,y,[(0,4.6,4.5),(.67,4.6,4.5),(1.32,3.61,3.52)],[BASALT,STEEL])
        m.cylinder(x,y,[(1.27,1.96),(1.68,1.96),(1.93,1.67),(2.19,1.68)],
                   [SHALE,INK,BLOOD])
        z = 9.62 if s==-1 else 4.62
        m.cylinder(x,y,[(2.16,1.53),(z-1,1.42),(z-.9,1.64),(z-.5,1.64),(z-.4,1.41)],
                   [SHALE,STEEL,BASALT,STEEL])
        split = [(x+1.4*u,y+1.4*v,z+h) for (u,v),h in
                 zip(circle(8),(.19,.56,2.38,.84,1.17,1.66,.09,.63))]
        edge = [(a,b,z-.44) for a,b,c in split]
        m.bands(edge,split,SHALE)
        for i, p in enumerate(split):
            m.face(STEEL, (p, split[(i+1)%8], (x+.24,y-.22,z+.46)))
        m.face(BASALT, edge[::-1])
        for j in (-1,1):
            m.timber((x+j*.44,y-1.34,z-.97),(x+j*.23,y-1.45,2.28),.17,INK)
    for x,y,z,w in ((1,-1.52,.73,1.9),(-1.04,-.14,1.04,2.58),
                    (3,-2.16,.66,1.52),(-3.6,1.9,.71,1.94),(.5,1.3,.87,2.2)):
        m.plinth(x,y,[(0,w,w*.87),(z,w*.74,w*.63)],[SHALE])
    m.finish()


def banner(moon):
    m = Model("MoonBanner" if moon else "SunBanner")
    cloth,shade,trim = (RED,BLOOD,IVORY) if moon else (AZURE,SLATE,GOLD)
    m.plinth(0,0,[(0,1.4,1.36),(.25,1.4,1.36),(.68,.86,.86)], [SHALE,STEEL])
    m.cylinder(0,0,[(.61,.2),(6.77,.14),(6.95,.14)], [BEAM,BRASS],6)
    m.box(0,-.05,6.56,3.05,.24,.24,INK)
    m.relief([(0,7.16),(.27,6.85),(0,6.57),(-.27,6.85)],-.2,.37,GOLD)
    # Continuous upper field and two pointed tails caught by the wind.
    m.relief([(-1.22,6.53),(1.22,6.53),(1.22,3.84),(0,3.33),(-1.22,3.84)],-.34,.14,cloth)
    for s in (-1,1):
        m.box(s*1.35,-.05,6.56,.22,.33,.31,BRASS)
        m.box(s*1.05,-.29,5.2,.11,.19,2.57,trim)
        m.relief([(s*1.23,4.15),(s*1.12+.22,1.48),(.08,2.5),(s*.035,3.73)],-.325,.16,shade)
        m.relief([(s*1.12,3.94),(s*.97+.22,2.04),(.08,2.68),(s*.035,3.51)],-.38,.12,cloth)
    mon(m,0,-.41,5.13,.76,moon)
    m.finish()


def lamp(moon):
    m = Model("MoonLamp" if moon else "SunLamp")
    shade,edge,light = (BASALT,STEEL,EMBER) if moon else (DARKEST,LIGHT,SUN)
    m.plinth(0,0,[(0,1.62,1.62),(.28,1.62,1.62),(.53,1,1)], [shade,edge])
    m.cylinder(0,0,[(.46,.5),(1.46,.34),(1.61,.72),(1.77,.72)], [shade,edge,shade],6)
    m.box(0,0,2.22,1.09,1.09,.96,light)
    for a,b in CORNERS:
        m.box(a*.55,b*.55,2.25,.13,.13,1,INK)
    m.box(0,0,2.01,1.19,1.19,.11,BLOOD if moon else BRASS)
    m.plinth(0,0,[(2.69,2.05,2.05),(2.84,2.05,2.05),(2.99,1.25,1.25),(3.33,.63,.63)],
             [INK,shade,BLOOD if moon else STONE])
    m.cylinder(0,0,[(3.33,.27),(3.56,.33),(3.8,.07)], [shade,edge],6)
    m.finish()


def mask():
    m = Model("Relief")
    # A sealed mountain spirit, chiseled into the outer face of a slab.
    m.relief([(-7,6),(-5.79,13),(-3,15.3),(3.7,15.99),(6.8,11.12),
              (6.51,3.4),(2.13,0),(-4.42,.18)],.69,1.9,DARKEST)
    m.relief([(-4.6,5),(-5.26,11),(0,14.81),(5.26,11),(4.6,5),
              (1.61,.8),(-1.61,.8)],-1.33,2.22,STONE)
    for s in (-1,1):
        def part(path, y, color, thickness=1):
            m.relief([(x*s,z) for x,z in path],y,thickness,color)
        part([(4.4,7),(6.89,10.8),(6.57,4.86),(3.3,1.26)],-.4,LIGHT,1.28)
        part([(2.26,10.66),(6.45,15.94),(5.43,10.12)],-1.64,LIGHT,1.92)
        part([(.18,7.47),(4.58,9.32),(4.22,7.31),(1.62,6.13)],-1.62,SLATE)
        part([(.93,7.48),(3.86,8.6),(2.72,7.2),(1.67,6.97)],-1.75,PAPER)
        part([(.38,7.39),(0,9.01),(5.62,11.35),(4.52,9.24)],-2.21,LIGHT)
        part([(1.73,5.86),(4.29,6.83),(3.22,4.99),(2.04,4.27)],-1.78,LIGHT)
        part([(3.77,3.7),(3.21,4.84),(5.12,6),(4.89,5.13)],-1.55,DARKEST)
        part([(.41,1.23),(1.61,1.79),(2.46,2.64),(2.13,1.27)],-1.44,MOSS)
        part([(2.32,4.47),(1.5,1.97),(.97,3.14)],-2.07,PAPER)
        part([(3.92,10.65),(4.26,12.22),(5.41,13.65),(5.05,11.75)],-1.86,MOSS)
    m.relief([(-.47,7.9),(.47,7.9),(1.25,5.08),(0,4.37),(-1.25,5.08)],
             -2.46,1.22,LIGHT)
    m.relief([(-1.8,3.84),(0,3.26),(1.8,3.84),(1,2.56),(-1.08,2.56)],-1.85,.68,SLATE)
    m.relief([(0,9.34),(-2,11.59),(0,14.21),(2,11.59)],-1.85,.67,DARKEST)
    m.relief([(0,10.38),(-1.23,11.64),(0,13.22),(1.23,11.64)],-2,.43,BRASS)
    m.relief([(0,11.1),(-.5,11.74),(0,12.49),(.5,11.74)],-2.12,.36,LIGHT)
    m.finish()


def steps():
    m = Model("Steps")
    for i,split in enumerate((-1.5,1.9,-2.4,.81,-1.25)):
        z,y = (i+1)*.6, -3+i*1.5
        m.box(0,y,(z-.08)/2,12.73,1.51,z-.08,BASALT)
        for j,(a,b) in enumerate(((-6.5,split),(split,6.5))):
            w = b-a-.11
            m.plinth((a+b)/2,y,[(z-.44,w,1.48),(z-.12,w,1.48),(z,w-.14,1.37)],
                     [SHALE,(STEEL,"777780","646771")[(i+j)%3]])
    m.finish()


def build():
    cedar_gate()
    rock_gate()
    watch_house()
    rampart()
    ruin()
    mask()
    steps()
    for moon in (False, True):
        banner(moon)
        lamp(moon)
