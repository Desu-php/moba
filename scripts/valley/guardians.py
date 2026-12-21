"""Stone portraits based on the supplied waterfall reference, in Blender studs.

WestGuardian is Hashirama, EastGuardian is Madara. Sculpt with Z up, -Y
forward and the seal on the +X side. Mirror the east pose at export to
keep both signs in silhouette against the water. Each collection bakes to
a single static MeshPart, including the hair, armor laces and folded mantle.
"""

from math import cos, pi, sin

import bpy
from mathutils import Vector


# Same weathered stone throughout. Cool recesses, warm freshly cut edges.
CUT = "c3cbb1"
LIGHT = "afbd9f"
STONE = "94a78f"
BLUE = "829985"
SLATE = "708775"
DEEP = "536d63"
INK = "334e4a"
MOSS = "718554"
LICHEN = "9da964"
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
        if not self.west:
            self.vertices = [(-x, y, z) for x, y, z in self.vertices]
            self.faces = [face[::-1] for face in self.faces]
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

    def strand(self, path, colour, sides=7, guide=(1, 0, 0)):
        """Oval section along a bent lock, garment fold or carved cord."""
        centers = [Vector(row[:3]) for row in path]
        rings, u = [], Vector(guide)
        for i, (p, data) in enumerate(zip(centers, path)):
            axis = (centers[min(len(path)-1, i+1)]-centers[max(i-1, 0)]).normalized()
            if abs(u.dot(axis)) > .985:
                u = axis.orthogonal().normalized()
            v = axis.cross(u).normalized()
            u = v.cross(axis)
            w, d = data[3:]
            rings.append([p + u*a*w + v*b*d for a,b in polygon(sides)])
        self.loft(rings, colour, base=SLATE)

    def turn(self, start, angle, pivot=(0,0)):
        c, s = cos(angle), sin(angle)
        for i in range(start, len(self.vertices)):
            x, y, z = self.vertices[i]
            a, b = x-pivot[0], y-pivot[1]
            self.vertices[i] = (pivot[0]+a*c-b*s, pivot[1]+a*s+b*c, z)

    def footing(self):
        # A low chiseled shelf, flat enough for both heels.
        self.plate([(0,10.6,8.9), (.97,10.7,8.7), (1.48,9.96,8.15)],
                   [DEEP,BLUE],cut=.46)
        self.plate([(1.44,9.56,7.73),(2.68,9.38,7.72)],SLATE,cut=.46)
        self.plate([(2.59,9.8,8.05),(2.96,9.9,8.16),(3.46,9.42,7.85)],
                   [DEEP,STONE],cut=.46)
        for s in SIDES:
            for j in range(3):
                x, y = s*(6.2+1.36*j), -6.7+1.14*j
                self.plate([(1.21,1.6,1.8,x,y), (2.8+j*.61,1.4,1.47,x,y),
                            (3.37+j*.78,1.06,1.29,x-.23,y-.15)],
                           [SLATE,MOSS],LICHEN,.54)
            for i in range(4):
                x = s*(4.27+i*.43)
                self.rod((x,-7.93,3.21),(x+.13,-8.13,2.37-.46*(i%3)),.31,MOSS,.09,5)
        self.section("Weathered river shelf")

    def stance(self):
        for s in SIDES:
            x, y = s*3.55, -s*1.63
            first = len(self.vertices)
            self.plate([(3.41,1.92,3.75,x,y-1.28),(3.92,2.04,3.84,x,y-1.26),
                        (4.27,1.98,3.76,x,y-1.23)], [DEEP,BLUE],SLATE,.44)
            for j in range(5):
                dx = (.72-j*.36)*s
                self.plate([(4.13,.39,.86,x+dx*1.94,y-3.83),
                            (4.59,.37,.83,x+dx*1.94,y-3.82),
                            (4.82,.29,.67,x+dx*1.94,y-3.69)],STONE, LIGHT, .55)
            self.plate([(4.18,2.07,3.2,x,y-.74),(5.14,2.04,3.15,x,y-.75),
                        (6.35,1.69,1.99,x,y),(7.2,1.56,1.7,x,y)], [SLATE,BLUE,DEEP])
            self.turn(first,.19*s,(x,y))
            self.plate([(6.3,1.62,1.78,x,y),(11.58,1.95,2.3,x,y*.84),
                        (16.7,2.8,2.65,x*.94,y*.66),(25,3.15,2.92,x*.8,0)], DEEP)
            for i in range(4):
                z, w, cy = 6.67+i*1.06, 1.75+.1*i, y*(1-i*.035)
                self.plate([(z,w,w+.22,x,cy),(z+.81,w+.14,w+.36,x,cy),
                            (z+1,w+.06,w+.25,x,cy)],[BLUE,STONE],cut=.49)
            # Gathered trouser legs above the ankle ties.
            self.plate([(10.64,1.91,2.4,x,y*.87),(12.04,2.98,3.23,x*1.03,y*.81),
                        (13.57,3.14,3.39,x*1.04,y*.8),(14.12,2.81,3.12,x,y*.67),
                        (16.5,3.17,3.5,x*.97,y*.68),(21.5,3.18,3.49,x*.88,y*.3)],
                       [DEEP,SLATE,BLUE,SLATE,DEEP],cut=.52)
            for j in range(3):
                a = x+s*(j-1)*1.39
                self.strand([(a+.64*s,y*.79-2.4,15.2,.12,.1),
                             (a,y*.82-3.04,13.09,.68,.51),
                             (a-s*.53,y*.88-2.21,10.9,.1,.1)], [BLUE,SLATE],5)
        self.section("Sandals, bindings and folds")

    def cuirass(self):
        self.plate([(17,6.7,4.12),(26,5.36,3.86),(33.55,6.44,4.11),
                    (39.6,7.16,4.42),(41.27,5.48,3.73),(42,2.77,2.46)],
                   [DEEP,SLATE,DEEP,BLUE,STONE],cut=.48)
        # Split tassets follow the slope of the thighs. Each shoulder and
        # skirt lame overlaps the one below and emerges from a dark groove.
        for s in SIDES:
            for i in range(4):
                a = len(self.vertices)
                z, w = 16.34+2.36*i, 3.26-i*.19
                x, y = s*(w+.24), -4.88+.31*i-.36*s
                self.plate([(z,w,.72,x,y),(z+.24,w+.03,.79,x,y),
                            (z+2.39,w-.2,.64,x-.19*s,y+.35)],
                           [DEEP,STONE if i%2==1 else BLUE],LIGHT,.23)
                self.turn(a,.13*s,(x,y))
                # Separate side guards curve behind the open front.
                a = len(self.vertices)
                self.plate([(z+.12,3.66,.90),(z+.45,3.71,.94),
                            (z+2.46,3.47,.7,0,.69)],[DEEP,BLUE],STONE,.32)
                self.turn(a,1.43*s)
                for j in range(a,len(self.vertices)):
                    self.vertices[j]=Vector(self.vertices[j])+Vector((s*(7.15-.47*i),.42,0))
        self.section("Divided kusazuri")
        # Fitted chest armor. Two columns of rounded plates with central seam.
        for s in SIDES:
            for i in range(5):
                z, w = 27.4+i*2.5, 2.52+i*.22
                d = 4.14+.13*i
                self.plate([(z,w,.68,s*(w+.095),-d),(z+.34,w+.05,.83,s*(w+.095),-d),
                            (z+2.26,w+.21,.72,s*(w+.29),-d-.1),
                            (z+2.46,w+.13,.58,s*(w+.26),-d-.09)],
                           [DEEP,STONE if i>2 else BLUE,LIGHT],cut=.34)
            for i in range(2):
                x = s*(3.25+.54*i)
                self.strand([(x,-5.49,38.6,.33,.27),(x,-4.8,40.4,.36,.32),
                             (x,-2.7,41.87,.33,.32),(x,.62,41.29,.29,.24)],
                            [SLATE,LIGHT,BLUE])
            self.plate([(39.5,2,.73,s*4.93,-4.3),(40.12,2.17,.9,s*5,-4.1),
                        (41.23,1.9,.7,s*4.73,-3.21)],[DEEP,LIGHT])
        self.plate([(25.11,6.41,4.68),(26.18,6.52,4.86),(27.58,6.19,4.78)],
                   [SLATE,STONE],cut=.43)
        self.rod((0,-4.67,26.38),(0,-5.66,26.38),1.73,SLATE,1.69,12)
        self.rod((0,-5.64,26.38),(0,-5.98,26.38),1.57,LIGHT,1.31,12)
        self.rod((0,-5.96,26.38),(0,-6.12,26.38),1.02,BLUE,1.04,10)
        self.plate([(39.4,3.96,3.5),(42.71,4.52,3.95,0,.57),
                    (43.11,4.36,3.84,0,.62)], [DEEP,STONE],SLATE,.56)
        self.plate([(41.39,2.16,2.46),(45.9,2.3,2.62,0,-.21)],BLUE,cut=.56)
        self.section("Chest, sash and collar")
    def sleeves(self):
        for s in SIDES:
            high = s>0
            # The inside elbow lifts, the outside hand rests on the sash.
            self.strand([(s*6,0,38.42,2.9,3.11), (s*8.24,-1.6,35.33,2.68,2.94),
                         (s*8.89,-3.58,31.29 if high else 29.7,2.39,2.64)],
                        [SLATE,DEEP],9)
            for i in range(4):
                z = 33.15+2.12*i
                x, y = s*(10.51-.89*i), -2.21+.62*i
                start = len(self.vertices)
                # Slatted sode sit over the upper arm, wrapping front to back.
                self.plate([(z,1.86,3.98,x,y),(z+.33,1.98,4.02,x,y),
                            (z+2.13,1.97,3.76,x-.85*s,y+.54),
                            (z+2.35,1.87,3.63,x-1.04*s,y+.64)],
                           [DEEP,STONE if i%2 else BLUE,LIGHT],LIGHT,.31)
                for t in (-2.31,0,2.31):
                    self.rod((x+s*1.75,y+t,z+.65),(x+s*1.34,y+t+.42,z+1.55),
                             .225,DEEP,.24,5)
                    self.rod((x+s*1.86,y+t,z+.67),(x+s*1.53,y+t+.34,z+1.34),
                             .148,LIGHT,.156,5)
                # A visible pair of braid ends on the forward lip.
                for k in (-.51,.56):
                    self.rod((x+k,y-3.98,z+.55),(x+k-s*.67,y-3.53,z+1.92),
                             .157,SLATE,.17,5)
                # Sweep the low edge back instead of a horizontal shelf.
                for k in range(start, len(self.vertices)):
                    px,py,pz = self.vertices[k]
                    self.vertices[k] = (px,py,pz+(py-y)*.115-(px-x)*s*.17)
            self.plate([(41.09,2.43,3.53,s*7.06,-.41),
                        (41.7,2.19,3.26,s*6.91,-.38),
                        (42.18,1.43,2.42,s*6.65,-.3)], [STONE,LIGHT],LIGHT,.46)
        self.section("Overlapping sode and lacing")

        # Full stone sleeves have a projecting rolled rim and a deep hollow.
        # A long triangular hanging fold crosses behind each wrist.
        for high in (False,True):
            if high:
                a,b,c = (8.7,-3.51,31.97),(6.22,-7.13,34.95),(3.48,-9.31,40.76)
                hem = 24.26 if self.west else 18.5
                self.plate([(hem,1.08,1.41,7.74,-5.46),
                            (hem+2,1.82,2.22,7.44,-5.72),
                            (31.9,3.17,3.64,7.46,-4.99),
                            (37.64,2.9,2.84,5.24,-7.38),
                            (39.81,2.27,2.15,4.34,-8.71)],
                           [DEEP,BLUE,STONE,BLUE],SLATE,.57)
                self.strand([(3.04,-10.39,39.87,.31,.3),(3.61,-10.39,36,.48,.45),
                             (5.59,-9.04,30,.44,.44),(7.44,-7.01,hem+.26,.2,.2)],
                            [LIGHT,STONE,SLATE],6)
            else:
                a,b,c = (-8.59,-3.45,30.94),(-8.83,-5.59,28.16),(-5.02,-7.36,25.68)
                hem = 15.34 if self.west else 10.1
                self.plate([(hem,.84,1.41,-9.81,-3.15),
                            (hem+2.18,1.88,2.52,-9.62,-3.39),
                            (23.42,2.97,3.25,-8.8,-4.41),
                            (28.72,3.33,3.89,-8.75,-4.67),
                            (33.77,3.03,3.1,-8.9,-2.77)],
                           [DEEP,BLUE,STONE,BLUE],STONE,.47)
                # Rolled edge and broad flutes running down the outer sleeve.
                for k in range(3):
                    self.strand([(-7.43-k*1.07,-8.24+k*.23,28.6+k*.76,.3,.28),
                                 (-8.16-k*1.41,-7.91+.64*k,24.44+k,.72,.54),
                                 (-9.12-k*1.07,-6.53+.57*k,hem+4.19+k*.57,.56,.52),
                                 (-9.61-k*.44,-4.87+.29*k,hem+.5,.26,.28)],
                                [LIGHT,STONE,BLUE] if k!=1 else [BLUE,SLATE,DEEP],7)
                self.strand([(-10.54,-3.86,33.7,.22,.24),(-11.83,-4.52,30.28,.66,.63),
                             (-11.65,-3.71,24.73,.69,.71),(-10.7,-3.69,hem+2.25,.24,.3)],
                            [BLUE,STONE,SLATE],7)
            self.strand([(*a,2.68,2.68),(*b,3,2.93),(*c,2.37,2.45)], [BLUE,STONE],10)
            axis=(Vector(c)-Vector(b)).normalized()
            end=Vector(c)
            self.rod(end-axis*.84,end,2.53,BLUE,2.69,10)
            self.rod(end,end+axis*.33,2.72,LIGHT,2.55,10)
            self.rod(end+axis*.31,end+axis*.39,2.06,DEEP,2.08,10)
        self.section("Folded mantle and cuffs")

    def gesture(self):
        # One-handed sign of confrontation. The two long fingers have
        # distinct tips. The thumb locks across the folded smaller fingers.
        self.strand([(3.91,-9.17,39.56,1.28,1.23),(3.12,-9.6,41.47,1.21,1.1),
                     (2.39,-9.59,43.42,1.45,1.03),(2.1,-9.57,44.31,1.32,.91)],
                    [SLATE,STONE,STONE],9)
        for j in range(2):
            x=1.07+j*.84
            self.strand([(x+.25,-9.65,43.59,.52,.59),(x,-9.6,45.69,.472,.504),
                         (x-.11,-9.57,47.03+j*.29,.38,.46),
                         (x-.13,-9.49,47.38+j*.29,.28,.31)], [LIGHT,STONE,LIGHT],7)
        for j in range(2):
            x=2.73+j*.79
            self.strand([(x,-9.49,43,.51,.53),(x,-9.66,44.38-j*.47,.48,.5),
                         (x-.12,-10.71,44.05-j*.44,.45,.48),
                         (x-.26,-10.85,42.91-j*.45,.38,.43)], [BLUE,STONE,LIGHT],7)
        self.strand([(1.08,-9.87,41.64,.69,.58),(1.03,-10.61,42.6,.59,.53),
                     (1.92,-11.18,43.33,.55,.51),(2.72,-11.19,43.25,.43,.47)],
                    [BLUE,LIGHT,STONE],7,guide=(0,1,0))
        # Relaxed fist turned away from the raised wrist.
        self.strand([(-5.7,-7.14,26.16,1.19,1.13),(-4.45,-7.41,25.1,1.35,1.16),
                     (-3.46,-7.3,23.73,1.68,1.24)], [BLUE,STONE],8)
        for j in range(4):
            x=-4.89+.76*j
            z=23.47+.41*j
            self.strand([(x-.14,-7.37,z+.52,.53,.59),(x+.44,-7.77,z-.46,.5,.54),
                         (x+.72,-7.01,z-1.24,.45,.45),
                         (x+.53,-6.19,z-1.41,.36,.41)], [STONE,BLUE,SLATE],7)
        self.strand([(-3.75,-7.72,25.51,.66,.52),(-2.11,-7.83,25.01,.6,.57),
                     (-1.67,-7.89,23.95,.43,.47)], [LIGHT,BLUE],7,guide=(0,1,0))
        self.section("Seal and resting hand")
    def face(self):
        # Planes of the jaw and cheek, with a distinct chin in profile.
        self.plate([(43.11,1.09,1.44,0,-2.15),(43.59,1.94,2.57,0,-1.22),
                    (44.76,2.77,3.48,0,-.46),(46.34,3.16,3.79,0,-.34),
                    (47.31,3.17,3.79,0,-.29),(49.03,3.18,3.74,0,-.22),
                    (50.51,2.97,3.32,0,-.13),(51.74,1.91,2.14)],
                   [BLUE,STONE,STONE,BLUE,LIGHT,STONE,BLUE],cut=.54)
        for s in SIDES:
            # Keep the line of the brow and the inner eye slightly recessed.
            def relief(outline, y, tint, tilt=0):
                self.relief([(s*x,z) for x,z in outline], y,.83,tint,SLATE,tilt)
            relief([(.31,47.3),(2.51,47.79),(2.1,46.97),(.43,46.84)],-4.112,INK)
            relief([(.51,47.15),(2.02,47.43),(1.56,47.05),(.74,46.99)],-4.17,LIGHT)
            relief([(.17,47.36),(.57,47.87),(2.58,48.05),(2.37,47.72)],-4.39,BLUE,.13)
            relief([(.5,46.73),(2.61,47.02),(1.83,46.03),(1.43,46.32)],-4.17,STONE)
            relief([(1.02,46.78),(2.06,46.94),(1.32,46.54)],-4.25,SLATE)
            # Ear shell, recessed concha and rim.
            self.plate([(45.49,.35,.53,s*2.91,-.41),(46.92,.68,.88,s*3.15,-.38),
                        (47.84,.52,.63,s*3.19,-.31)], [STONE,LIGHT],LIGHT,cut=.55)
            self.rod((3.38*s,-.47,46.8),(3.86*s,-.57,46.92),.6,SLATE,.43,7)
            if not self.west:
                relief([(.97,46.47),(2.5,46.91),(2.11,46.57),(1.23,46.16)],-4.24,DEEP)
                relief([(1.14,46.05),(2.12,46.24),(1.66,46.02)],-4.17,SLATE)
        self.plate([(45.34,.44,.37,0,-4.02),(45.71,.62,.67,0,-4.24),
                    (46.12,.4,.69,0,-4.34),(47.57,.27,.37,0,-4.12)],
                   [SLATE,LIGHT,STONE],LIGHT,.43)
        self.relief([(-1.32,44.41),(-.27,44.74),(.12,44.69),(.41,44.75),
                     (1.27,44.38),(.22,44.51),(-.41,44.5)],-4.084,.52,DEEP)
        self.relief([(-.88,44.36),(.85,44.38),(.36,44.11),(-.28,44.11)],-4.01,.42,LIGHT)
        if self.west:
            self.plate([(48.16,3.44,3.94,0,-.19),(49.92,3.59,4.03,0,-.19)],
                       DEEP,STONE,.46)
            self.plate([(48.3,3.52,4.08,0,-.18),(49.74,3.65,4.12,0,-.19)],
                       STONE,LIGHT,.43)
            for s in SIDES:
                for x in (1.67,2.16):
                    self.rod((s*x,-4.1,49),(s*x,-4.48,49),.135,BLUE,.155,6)
            # Leaf carved in the forehead protector.
            symbol=[(.16,49.2),(.28,48.99),(-.07,48.82),(-.36,49.07),(-.18,49.39),
                    (.22,49.47),(.61,49.14),(.46,48.69),(.02,48.55),
                    (-.94,48.59),(-.46,49.24)]
            for a,b in zip(symbol,symbol[1:]):
                self.rod((a[0],-4.38,a[1]),(b[0],-4.38,b[1]),.092,DEEP,.098,5)
            self.rod((.42,-4.38,49.34),(.96,-4.38,49.66),.091,DEEP,.067,5)
        self.turn(0,.32,(0,-.15))
        self.section("Hashirama, brow plate and leaf" if self.west else "Madara, eyes and jaw")

    def hashirama(self):
        # Center part, a smooth fan of hair swept over the ears and down
        # the back. The ends fall behind the plates instead of through them.
        self.plate([(39.6,3.31,2.14,0,3.41),(45.4,3.43,3.06,0,1.72),
                    (49.62,3.6,3.98,0,.22),(51.83,2.62,3.07,0,.14),
                    (52.27,1.22,2)], [DEEP,SLATE,BLUE,STONE],STONE,.58)
        for s in SIDES:
            self.strand([(.64*s,-3.72,49.85,.69,.65),(1.08*s,-3.21,51.4,1.02,.94),
                         (1.32*s,-1.39,52.03,1.38,.84),(1.31*s,1.62,51.81,1.53,.9),
                         (1.67*s,3.53,49.77,1.29,1.04),(1.68*s,4.6,45.16,1.61,1.14)],
                        [STONE,LIGHT,STONE,BLUE,SLATE],9)
            self.strand([(1.55*s,-3.58,49.92,.77,.58),(2.38*s,-2.81,50.81,.95,1.14),
                         (2.76*s,-.65,50.93,1.07,1.32),(2.92*s,2.37,49.66,.98,1.67),
                         (3.08*s,3.59,44.44,.82,1.35)], [BLUE,STONE,BLUE,SLATE],9)
            self.strand([(2.4*s,-3.41,50.44,.44,.62),(3.27*s,-2.11,49.03,.53,.99),
                         (3.29*s,-1.43,47.8,.61,.68),(2.87*s,-1.71,46.11,.21,.36)],
                        [SLATE,BLUE,SLATE],7)
            self.strand([(2.68*s,1.79,48.46,1.08,1.65),(3.47*s,2.71,45.69,1.11,1.85),
                         (3.86*s,3.87,41.75,1.29,1.9),(3.9*s,4.96,34.86,1.23,1.86),
                         (4.4*s,5.59,28.42,.22,.27)], [BLUE,SLATE,BLUE,SLATE],8)
        self.turn(0,.32,(0,-.15))
        self.section("Parted crown")
        for j in range(-3,4):
            self.strand([(j*.83,3.24,46.7,1.27,1.63),(j*1.04,4.78,41.3,1.55,1.58),
                         (j*1.25,6.02,34.19,1.53,1.74),(j*1.41,6.24,27.19+.53*abs(j),1.3,1.51),
                         (j*1.7,6.68,21.53+abs(j)*1.97,.19,.22)],
                        [SLATE,BLUE if j%2 else SLATE,SLATE,DEEP],7)
        self.section("Long straight hair")

    def madara(self):
        # Layered, swept-back spikes. The fringe covers one eye, leaving the profile visible.
        self.plate([(39.61,3.37,2.72,0,3.25),(45.42,3.59,3.34,0,1.31),
                    (49.43,3.94,4.19,0,.01),(51.81,3.36,3.41,0,.23),
                    (52.82,1.62,2.57)], [DEEP,SLATE,BLUE,STONE],BLUE,.53)
        for j in range(-2,3):
            x = j*1.51
            self.strand([(x*.67,-1.83,49.87,1.58,1.68),(x,-1.94,52.07,1.71,1.49),
                         (x*1.24,.85,53.19-.42*abs(j),1.52,1.21),
                         (x*1.63+.5,5.49+abs(j)*.95,54.21-1.13*abs(j),.08,.09)],
                        [BLUE,STONE,BLUE if j%2 else STONE],6)
        self.strand([(.21,-2.13,51.81,1.69,1.01),(1.24,-3.74,50.43,1.85,1.31),
                     (1.66,-4.44,47.77,1.49,1.07),(2.99,-4.81,43.76,1.08,.92),
                     (3.6,-5.72,37.41,.072,.09)], [STONE,BLUE,SLATE,BLUE],6)
        self.strand([(-1.71,-1.98,51.03,1.32,.81),(-3.03,-2.87,48.34,1.22,.97),
                     (-3.94,-3.1,44.89,.84,.82),(-4.54,-4.87,37.66,.11,.08)],
                    [BLUE,SLATE,DEEP],6)
        self.strand([(.08,-3.5,51.75,.95,1.03),(-.17,-4.37,49.61,.96,.56),
                     (-.36,-4.57,47.51,.068,.09)], [BLUE,STONE],6)
        for s in SIDES:
            self.strand([(1.46*s,-2.82,51.74,1.58,1.12),(3.15*s,-2.52,49.39,1.69,1.51),
                         (3.87*s,-2.86,45.89,1.1,1.25),(4.6*s,-3.84,40.21,.13,.1)],
                        [STONE,BLUE,SLATE],7)
            for j in range(4):
                z = 51.03-j*2.34
                self.strand([(2.72*s,-1.48,z,1.5,1.72),(4.09*s,1.54,z-.69,1.91,1.85),
                             ((5.06+j*.32)*s,5.39+j*.59,z-2.36,1.65,1.47),
                             ((5.91+j*.99)*s,10.63+j*.64,z-3.28-1.05*j,.084,.09)],
                            [BLUE,STONE if j%2==0 else BLUE,SLATE if j%2 else BLUE],6)
        self.turn(0,.32,(0,-.15))
        self.section("Swept crown and fringe")
        for i in range(4):
            for j in range(-2,3):
                z = 51.03-5.72*i-abs(j)*.52
                x = j*(1.87+.24*i)
                tip = 11.71+1.42*i-abs(j)*.95
                self.strand([(x*.76,2.58,z,2.3,2.59),(x,5.78,z-2.47,2.66,2.23),
                             (x*1.18,8.17+i*.99,z-4.1-i*.81,2.31,2.23),
                             (x*1.59+.47,tip,z-5.31-i*2.83+abs(j)*.46,.094,.1)],
                            [DEEP,SLATE,BLUE if (j+i)%2 else SLATE],6)
        self.section("Wind-swept mane")

    def age(self):
        for x,y,z,tilt in [(-1.44,-5.29,32.87,-.03),(3.08,-5.85,18.95,.16),
                           (-3.14,-8.87,.11,.57)]:
            self.relief([(x-.47,z),(x+.23,z+.87),(x-.05,z+.94),
                         (x+.51,z+1.61),(x+.32,z+1.61),(x-.33,z+.87),
                         (x-.05,z+.7)], y,.28,DEEP,DEEP,tilt)
        self.section("Stone faults")


def build():
    for west in (True, False):
        figure = Carving(west)
        figure.footing()
        figure.stance()
        figure.cuirass()
        figure.sleeves()
        figure.gesture()
        figure.face()
        if west:
            figure.hashirama()
        else:
            figure.madara()
        figure.age()
