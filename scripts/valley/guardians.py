"""The two guardians of the ford. Geometry in studs, Z up, faces toward -Y.

build() adds both kits at the origin. Keep the sculpt in selectable sections
for editing, the valley exporter packs one mesh per kit. Material swatches
store sRGB directly, like the other valley models.
"""

from math import cos, pi, sin

import bpy
from mathutils import Vector


# Warm exposed chisel cuts against cooler granite, dark water in the grooves.
STONE = "93a59d"
LIGHT = "b9c2af"
CUT = "d0d2b7"
BLUE = "758a89"
SLATE = "606f72"
DEEP = "465960"
INK = "2c4148"
MOSS = "6e8654"
LICHEN = "96a564"
GOLD = "b8ab7f"
SIDES = (-1, 1)


def octagon(cut):
    k = 1 - cut
    return [(-k, -1), (k, -1), (1, -k), (1, k),
            (k, 1), (-k, 1), (-1, k), (-1, -k)]


def polygon(n):
    return [(cos(2*pi*i/n), sin(2*pi*i/n)) for i in range(n)]


class Carving:
    def __init__(self, west):
        self.west = west
        self.kit = "WestGuardian" if west else "EastGuardian"
        self.vertices, self.faces, self.colours = [], [], []

    def section(self, name):
        mesh = bpy.data.meshes.new(self.kit + " " + name)
        mesh.from_pydata(self.vertices, [], self.faces)
        swatches = list(dict.fromkeys(self.colours))
        for colour in swatches:
            key = "Guardian " + colour
            mat = bpy.data.materials.get(key) or bpy.data.materials.new(key)
            mat.diffuse_color = (*[b / 255 for b in bytes.fromhex(colour)], 1)
            mesh.materials.append(mat)
        for face, colour in zip(mesh.polygons, self.colours):
            face.material_index = swatches.index(colour)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        obj["kit"] = self.kit
        bpy.context.collection.objects.link(obj)
        self.vertices, self.faces, self.colours = [], [], []

    def loft(self, rings, colour, top=None, base=None):
        """Stack convex, consistently wound sections. Each band can be tinted."""
        n, start = len(rings[0]), len(self.vertices)
        self.faces.append(tuple(reversed(range(start, start+n))))
        self.colours.append(base or DEEP)
        self.vertices.extend(rings[0])
        for j, ring in enumerate(rings[1:]):
            self.vertices.extend(ring)
            for i in range(n):
                a, b = start+i, start+(i+1) % n
                self.faces.append((a, b, b+n, a+n))
                self.colours.append(colour if isinstance(colour, str) else colour[j])
            start += n
        self.faces.append(tuple(range(start, start+n)))
        self.colours.append(top or self.colours[-1])

    def plate(self, levels, colour, top=LIGHT, cut=.30):
        # Each row is z, half-width, half-depth and an optional offset.
        rings = []
        shape = octagon(cut) if cut else [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for z, w, d, *shift in levels:
            x, y = shift or (0, 0)
            rings.append([(x+u*w, y+v*d, z) for u, v in shape])
        self.loft(rings, colour, top)

    def rod(self, a, b, radius, colour, end=None, n=6):
        """Straight cuts including tapered cords and gauntlet pieces."""
        a, b = Vector(a), Vector(b)
        axis = (b-a).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        points = [x*u+y*v for x, y in polygon(n)]
        if end is None:
            end = radius
        self.loft([[a+p*radius for p in points], [b+p*end for p in points]], colour)

    def relief(self, outline, y, depth, colour, side=BLUE, tilt=0):
        """Carve a badge in the XZ plane. The front can lean away at the top."""
        # X cross Z points forward. Reverse an outline mirrored for the left side.
        points = list(outline)
        if sum(a*d-b*c for (a,b), (c,d) in zip(points, points[1:]+points[:1])) < 0:
            points.reverse()
        z0 = min(z for _, z in points)
        self.loft([[(x, r+tilt*(z-z0), z) for x,z in points]
                   for r in (y+depth, y)], side, colour)

    def jewel(self, x, y, z, w, h, colour):
        self.relief([(x-w,z), (x,z+h), (x+w,z), (x,z-h)], y, .37, colour, SLATE)

    def stonework(self):
        self.plate([(0,13,9.6), (1.3,12.8,9.5), (1.9,12.1,8.9)], [SLATE, STONE])
        self.plate([(1.87,11.4,8), (3.5,11.3,8)], BLUE, cut=.4)
        self.plate([(3.45,11.9,8.6), (3.97,12,8.65), (4.47,11.4,8.2)], [DEEP, LIGHT])
        self.jewel(0,-8.72,2.7,1.95,1.55,INK)
        self.jewel(0,-8.87,2.7,1.18,1.03,GOLD)
        self.jewel(0,-9,2.7,.55,.59,SLATE)
        for s in SIDES:
            self.relief([(s*x,z) for x,z in [(1.7,2.42),(2.2,2.94),(6.5,2.94),(5.9,2.42)]],
                        -8.1,.25,LIGHT)
            # Unequal spalling and lichen overhang the side of the plinth.
            x = (7.5 if s == 1 else -6) * (1 if self.west else -1)
            self.plate([(2.5,1.5,1.1,x,-6.7), (4.72,2.34,1.84,x,-6.3),
                        (5.3,1.43,1,x+.4,-6.7)], [MOSS,LICHEN], LICHEN, .6)
            self.plate([(3.32,1,1,x-1.33,-6), (4.82,1.03,1,x-1.7,-6.9)], MOSS, LICHEN)
            for dx,h in [(-1,.9),(-.52,1.7),(.27,.48)]:
                self.rod((x+dx,-8.46,4.45), (x+dx-.15,-8.35,4.45-h), .22, MOSS,.06,4)
        self.section("Terraced plinth")

    def stance(self):
        # A planted foot opposite a leg stepping back, mirrored across the river.
        for s in SIDES:
            x = s*4.35
            y = -s*1.32 if self.west else s*1.32
            self.plate([(4.4,2.94,4.44,x,y-1), (5.25,2.93,4.37,x,y-1),
                        (6.24,2.6,4.1,x,y-.85), (7.22,2.15,2.41,x,y)],
                       [DEEP,STONE,BLUE])
            self.plate([(6.9,2.22,2.56,x,y), (12.6,2.62,2.8,x*.88,y*.75),
                        (18.95,3.39,3.8,x*.7,y*.36)], [SLATE,DEEP])
            for i in range(3):
                z = 7.44+i*1.43
                self.plate([(z,2.4,2.83,x-.1*s*i,y*.96),
                            (z+1.07,2.6,2.83,x-.1*s*i,y*.96)], BLUE if i==1 else STONE)
            self.plate([(11.53,2.76,3.2,x*.91,y*.8), (13.8,3.42,3.4,x*.86,y*.72),
                        (16,3.13,3,x*.79,y*.6)], [BLUE,SLATE])
            self.jewel(x*.87, y*.8-3.48, 13.1, 1.49, 1.51, LIGHT)
        self.section("Greaves")

    def armour(self):
        front = STONE if self.west else BLUE
        self.plate([(13.8,7.77,4.92), (21,5.83,3.76), (26,6.13,3.93),
                    (33.4,8.5,4.93), (34.7,6,3.8)], [DEEP,SLATE,DEEP,BLUE])
        for i in range(4):
            z = 13.65+i*1.87
            w = 8.53-i*.61
            d = 5.58-i*.35
            self.plate([(z,w,d), (z+.36,w+.08,d+.14), (z+1.73,w-.52,d-.22)],
                       [SLATE,front], LIGHT)
            for s in SIDES:
                for k in (2.6,3.32):
                    self.rod((s*(k+.23*(3-i)), -d-.2,z+.13),
                             (s*(k+.23*(3-i)-.17), -d+.2,z+1.7), .2, DEEP,.19,4)
        self.plate([(20.84,6.51,4.46), (23.2,6.53,4.44)], DEEP)
        self.plate([(21.24,6.7,4.56), (22.1,6.7,4.57)], BLUE)
        self.relief([(-1.59,21.5),(-1.43,23.46),(1.43,23.46),(1.62,21.5),
                     (.16,11.7),(-.43,12.4)], -5.93, 1.13, SLATE, DEEP, .081)
        for i in range(3):
            self.jewel(0,-5.78+.19*i,14.9+i*2.4,.66+.19*i,.9,GOLD)
        self.jewel(0,-5.31,22.13,2.04,1.64,LIGHT)
        self.jewel(0,-5.57,22.13,1.32,1.08,DEEP)
        self.jewel(0,-5.69,22.13,.61,.59,GOLD)
        for i in range(3):
            z, w, d = 23.46+i*2.65, 6.82+i*.63, 4.6+i*.27
            self.plate([(z,w,d), (z+2.3,w+.33,d+.11)], front)
        self.plate([(30.9,8,5.25), (33.4,8.8,5.25), (34.15,6,4.58)], [BLUE, LIGHT])
        self.plate([(32.65,4.8,4.83), (36.11,5.52,5.18)], DEEP)
        self.plate([(35.82,5.63,5.28), (36.32,5.7,5.33)], STONE, CUT)
        self.section("Lamellar cuirass")

    def arms(self):
        for s in SIDES:
            self.rod((8*s,.2,31.6),(9.5*s,-4.32,24.88),3.28,DEEP,2.85,8)
            # Overlapping shoulder lames, flared to leave a clean outside edge.
            for i in range(4):
                z, x, w = 27.09+i*2.06, s*(10.54-i*.72), 3.44-.13*i
                front = (BLUE if self.west else SLATE) if i%2==0 else STONE
                self.plate([(z,w,5.24,x,-.88), (z+.39,w,5.31,x,-.85),
                            (z+1.86,w-.23,4.87,x-.69*s,-.81)],
                           [DEEP,front], LIGHT, .38)
                for r in (-1.18,1.18):
                    self.rod((x+r,-6.26,z+.32), (x+r-.55*s,-5.77,z+1.88),
                             .21, GOLD,.19,4)
            self.jewel(s*8.32,-6.12,34.2,1.11,1.48,DEEP)
            self.jewel(s*8.32,-6.27,34.2,.6,.85,CUT)
            a = Vector((s*9.54,-4.66,25.34))
            b = Vector((s*2.39,-8.49,29.4 if self.west else 29.7-s*.68))
            self.rod(a,b,2.76,SLATE,1.84,8)
            for i in range(3):
                t = .1+i*.29
                self.rod(a.lerp(b,t), a.lerp(b,t+.24), 2.94-.29*i,
                         STONE if i!=1 else BLUE, 2.63-.29*i,8)
            self.rod(a.lerp(b,.91),b,2.25,LIGHT,2.3,8)
        self.section("Pauldrons and gauntlets")

    def seal(self):
        # Outstretched index fingers meet above the other knuckles.
        for s in SIDES:
            self.plate([(28.56,1.38,1.66,2.15*s,-8.45),
                        (31.1,1.49,1.62,1.61*s,-8.6),
                        (33.87,1.19,1.41,1.28*s,-8.45)], [STONE,LIGHT], CUT,.45)
            if self.west:
                for i in range(4):
                    y = -9.92+i*.89
                    self.rod((s*.89,y,32.6), (s*.48,y+.15,37.5-abs(1-i)*.76),
                             .58, CUT if i == 0 else LIGHT,.39,6)
                self.rod((s*2.1,-9.6,30.28), (s*.52,-10.09,33.14),.78,LIGHT,.55)
            else:
                for i in range(3):
                    z = 30.16+i*1.14
                    self.rod((2.07*s,-9.51,z), (-.98*s,-10.22,z+.52+.45*s),
                             .66, LIGHT if s<0 else STONE,.52)
                self.rod((2.34*s,-9.59,31.1), (.41*s,-10.33,33.93), .73,CUT,.56)
                self.rod((1.12*s,-9.07,33), (.53*s,-8.87,37.63), .69,LIGHT,.48)
                self.rod((.86*s,-8.01,33), (.43*s,-7.95,36.75), .61,STONE,.51)
        self.section("Hand seal")

    def face(self):
        self.plate([(35.74,1.88,2.8,0,-1.36), (36.56,2.51,3.42,0,-1.12),
                    (39.56,3.58,3.82,0,-.64), (42.97,3.75,3.89,0,-.5),
                    (44.51,3.42,3.64,0,-.27)], [BLUE,STONE,LIGHT,STONE], STONE,.49)
        for s in SIDES:
            # Deep, slanted eye sockets and a chiselled lower lid.
            def cheek(points, y, colour):
                self.relief([(s*x,z) for x,z in points], y, 1.05, colour, SLATE)
            cheek([(.27,40.41),(2.7,41.12),(2.29,40.04),(.44,39.78)], -4.69, INK)
            cheek([(.67,40.26),(2.11,40.59),(1.73,40.21),(.84,40.08)], -4.74, CUT)
            cheek([(.18,40.51),(.67,41.19),(2.76,41.29),(2.48,41.04)], -4.95, STONE)
            cheek([(.55,39.54),(2.91,40.07),(2.09,38.21),(1.7,38.27)], -4.56, LIGHT)
            cheek([(1.42,39.27),(2.38,39.54),(2.03,39.18),(1.45,38.9)], -4.67, BLUE)
            if not self.west:
                cheek([(.4,38.45),(2.75,39.87),(2.36,37.64),(1.25,36.27)], -4.83, SLATE)
                cheek([(1.25,37.74),(2.11,38.87),(1.84,37.96)], -4.96, LIGHT)
        self.plate([(38.41,.67,.48,0,-4.61), (38.97,.46,.67,0,-4.74),
                    (40.84,.28,.37,0,-4.49)], [STONE,CUT], LIGHT,0)
        self.relief([(-1.12,37.42),(0,37.82),(1.12,37.42),(0,37.51)],-4.71,.47,INK)
        self.relief([(-.84,37.34),(.84,37.34),(0,36.99)],-4.69,.44,LIGHT)
        self.plate([(41.63,4.22,4.64,0,-.23),(43.67,4.32,4.77,0,-.23)],DEEP,STONE,.38)
        self.jewel(0,-5.27,42.63,1.45,1.41,GOLD)
        self.jewel(0,-5.43,42.63,.83,.8,SLATE)
        for s in SIDES:
            self.jewel(s*2.01,-5.1,42.61,.29,.42,LIGHT)
        self.section("Carved mask")

    def crest(self):
        self.plate([(37.1,4.86,3.71,0,1.5),(43.2,5.43,4.87,0,.62),
                    (45.5,4.32,4.32),(47,1.82,2.1)], [DEEP,SLATE,BLUE])
        if self.west:
            # Broken crescent crest over a stepped kabuto.
            self.plate([(42.91,6.28,5.71),(43.64,6.17,5.67),(44.18,5.11,4.9)],
                       [SLATE, STONE], LIGHT)
            for s in SIDES:
                for j in range(3):
                    z = 36.17+j*1.92
                    self.plate([(z,1.99,4.38,s*(5.05-.31*j),.68),
                                (z+1.76,1.64,4.13,s*(4.69-.31*j),.68)],
                               BLUE if j%2 else STONE)
                end = 50 if s==1 else 49.32
                self.relief([(s*x,z) for x,z in [(.42,43.35), (2.15,43.12),
                            (5.43,44.22),(7,46.66),(7.44,end),(5.79,47.58),
                            (3.54,46.01),(1.42,45.27)]], -5.23,1.48,LIGHT,BLUE)
                self.relief([(s*x,z) for x,z in [(1.1,43.56),(4.27,44.26),
                            (6.52,46.76),(3.37,44.98)]], -5.31,.29,GOLD)
            self.jewel(0,-5.57,44.92,1.38,2.91,LIGHT)
            self.jewel(0,-5.78,44.92,.72,1.53,STONE)
        else:
            # Wind-carved locks sweep down past a shorter central stone comb.
            for s in SIDES:
                for j in range(5):
                    tip = 37-j*2.48 if j else 32.1
                    y = -3.28+j*2.16
                    self.plate([(tip,.16,.24,s*(3.91+j*1.73),y-1.3),
                                (38.93-j*1.57,1.21+j*.14,1.55,s*(4.22+1.16*j),y),
                                (43.56-j*.42,1.32,1.85,s*(3.84+.63*j),y+.84),
                                (45.94-j*.79,.82,1.54,s*(2.72+.34*j),y+.21)],
                               [BLUE,SLATE,BLUE] if j%2 else [SLATE,DEEP,SLATE],STONE,0)
                for j in range(3):
                    x = 1.57+j*1.96
                    self.plate([(42.87,1.75,2.61,x*.68*s,-1.21),
                                (46.75-j*.64,1.86,2.25,x*s,-.94+j),
                                (49.79-j*1.28,.14,.12,(x+j+.31)*s,1.84+j)],
                               [SLATE,BLUE] if j%2 else [BLUE,STONE],LIGHT,0)
            self.plate([(43.34,1.23,1.42,0,-3.51),(46.43,1.45,2.41,0,-1.77),
                        (50,.15,.11,0,1.57)], [LIGHT,STONE],CUT,0)
        self.section("Crescent helm" if self.west else "Wind comb")

    def weather(self):
        s = 1 if self.west else -1
        for x,y,z,w in [(s*9.67,-3.44,35.07,1.54), (s*11.9,-3.55,31.14,1.38),
                        (-s*5.73,-2.48,15.28,1.21), (-s*4.43,-1.8,17.08,.98)]:
            self.plate([(z-.42,w,1.57,x,y), (z+.46,w*.93,1.52,x-.18,y+.21),
                        (z+1.01,w*.41,.82,x+.11,y+.43)], [MOSS,LICHEN], LICHEN, .54)
        # Fractures run across individual stones, broken at joints.
        for x,y,z,tilt in [(s*9.7,-6.18,33.8,.17),(-s*5.56,-5.74,14,.2),
                           (s*3.18,-9.62,.1,.044),(-s*1.71,-5.1,41.79,0)]:
            self.relief([(x-.47*s,z),(x+.23*s,z+.87),(x-.05*s,z+.94),
                         (x+.51*s,z+1.61),(x+.28*s,z+1.61),(x-.33*s,z+.87),
                         (x-.05*s,z+.7)], y,.22,DEEP,DEEP,tilt)
        self.section("Lichen and faults")


def build():
    for west in (True, False):
        figure = Carving(west)
        figure.stonework()
        figure.stance()
        figure.armour()
        figure.arms()
        figure.seal()
        figure.face()
        figure.crest()
        figure.weather()
