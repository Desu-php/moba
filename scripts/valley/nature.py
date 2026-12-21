"""Valley scenery meshes. Blender Z up, -Y faces the road, one stud per unit.

Palette swatches are stored as sRGB numbers for the in-game face-colour bake.
All plants share a root at the origin. Their silhouettes can rotate around it.
"""

from math import cos, sin, tau
from random import Random

import bpy
from mathutils import Vector


class Mesh:
    def __init__(self, name):
        self.name = name
        self.rng = Random('valley/' + name)
        self.points, self.faces, self.colors = [], [], []

    def point(self, xyz):
        self.points.append(Vector(xyz))
        return len(self.points) - 1

    def face(self, color, *indices):
        self.faces.append(indices)
        self.colors.append(color)

    def fan(self, center, ring, palette, underside=False):
        for i, b in enumerate(ring):
            a = ring[i - 1]
            self.face(self.rng.choice(palette), center, *([b, a] if underside else [a, b]))

    def band(self, low, high, shades):
        for i, (a, b) in enumerate(zip(low, high)):
            shade = shades[i % len(shades)]
            self.face(shade, low[i-1], a, b)
            self.face(shade, low[i-1], b, high[i-1])

    def finish(self, width, depth, height, *, center=True):
        lo = Vector(min(c) for c in zip(*self.points))
        hi = Vector(max(c) for c in zip(*self.points))
        pivot = (hi + lo) / 2 if center else Vector()
        pivot.z = lo.z
        scale = Vector(length / span for length, span in zip((width, depth, height), hi - lo))
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([tuple((p - pivot) * scale) for p in self.points], [], self.faces)
        slots = {}
        for face, color in zip(mesh.polygons, self.colors):
            if color not in slots:
                name = 'Valley.' + color
                material = bpy.data.materials.get(name) or bpy.data.materials.new(name)
                material.diffuse_color = (*[b / 255 for b in bytes.fromhex(color)], 1)
                slots[color] = len(mesh.materials)
                mesh.materials.append(material)
            face.material_index = slots[color]
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        obj['kit'] = self.name
        bpy.context.collection.objects.link(obj)


# Distant strata are cooler. Steeper cuts alternate with weathered shelves.
SHALE = ('394E51', '506464', '687873', '7C8579', '939585', 'AEAA91')
MOSS = ('465F47', '60774B', '7E9252', '93A856')
BARK = ('392F31', '584339', '735246', '937255')
MAPLE = ('284C42', '376343', '517C44', '719448', '8FA951', 'B0BE66')
PINE = ('244641', '2A5548', '3F6D4E', '527E51', '69965E', '87AD69')
CHERRY = ('7A445F', 'A95778', 'CE718B', 'EC94A5', 'FFBAC0', 'FFD9CD')


def split_seam(m, a, b, c, d, t):
    """Draw a forked fissure on the two planes of a steep rock face."""
    a, b, c, d = (m.points[i] for i in (a, b, c, d))
    lift = ((b - a).cross(c - a) + (c - a).cross(d - a)).normalized() * .042
    def mark(p):
        return m.point(p + lift)
    left, right = mark(d.lerp(c, t-.027)), mark(d.lerp(c, t+.027))
    u = t * .66
    l, r = mark(a.lerp(c, u-.016)), mark(a.lerp(c, u+.016))
    end = mark((a.lerp(b, t+.17)).lerp(c, .12))
    m.face(SHALE[0], l, r, right)
    m.face(SHALE[0], l, right, left)
    m.face(SHALE[0], end, r, l)
    fork = mark(a.lerp(c, u-.091).lerp(d, .19))
    m.face(SHALE[1], l, left, fork)


def outcrop(m, x, y, rx, ry, height, profile, n=8, angle=0, turf=False):
    """Cut one mass along a tilted bedding plane, fracturing the cap."""
    rand = m.rng.uniform
    contour = []
    for i in range(n):
        a = (i + rand(-.21, .21)) * tau / n + angle
        # Squared-off profiles with broken corners.
        u, v = cos(a), sin(a)
        r = rand(.90, 1.09) / (u ** 4 + v ** 4) ** .25
        contour.append((u * r, v * r, rand(-.048, .048)))
    slope = rand(-.09, .09)
    drift = rand(-.16, .16)
    previous = None
    for level, radius, grade in profile:
        ring = []
        for u, v, cut in contour:
            h = height * (level + min(1, level * 5) * (slope * u + cut + v * .04))
            r = radius * rand(.97, 1.03)
            ring.append(m.point((x + rx * (r * u + drift * level), y + ry * v * r, h)))
        if previous is None:
            m.fan(m.point((x, y, 0)), ring, SHALE[:1], True)
        else:
            palette = MOSS if grade < 0 else SHALE
            bias = -grade if grade < 0 else grade
            shades = [palette[min(len(palette)-1, max(0, bias + int(u < -.4) - int(u > .55)))]
                      for u, v, _ in contour]
            m.band(previous, ring, shades)
            if level - last_level > .25 and height >= 4:
                i = round(n * (.78 + .11 * sin(level * 5 + x)))
                split_seam(m, previous[i-1], previous[i], ring[i], ring[i-1], .51 + .19*sin(i + y))
        previous = ring
        last_level = level
    cap = MOSS[1:] if turf else SHALE[3:]
    m.fan(m.point((x, y, height * 1.035)), previous, cap)


def cliffs():
    fractured = [(0, 1, 0), (.33, .9, 2), (.38, .78, 0), (.44, .99, 1),
                 (.74, .94, 3), (.78, .87, 1), (.82, .95, 2), (.96, .87, 3), (1, .76, -1)]
    pillar = [(0, 1, 0), (.48, .83, 1), (.52, .90, 0), (.91, .79, 2), (1, .62, 4)]
    talus = [(0, 1, 0), (.68, .89, 2), (1, .53, 4)]
    m = Mesh('Cliff')
    outcrop(m, -2, 1, 13, 6, 17, fractured, 12, turf=True)
    outcrop(m, 10, .6, 5.1, 6.2, 14, pillar, 7)
    outcrop(m, -7.4, -4.1, 5.3, 3.4, 8.3, pillar, 7, .4, True)
    outcrop(m, 3.1, -5, 3, 2.6, 4.2, talus, 6)
    outcrop(m, 6.8, -5, 2, 1.8, 2.7, talus, 5, .7, True)
    m.finish(30, 15, 18)

    m = Mesh('Mesa')
    outcrop(m, 3, 1, 9.5, 6.4, 22, pillar, 9, -.24)
    outcrop(m, -8, 1, 6.5, 5.4, 17.5, fractured, 8, .15, True)
    outcrop(m, 7.5, -3.2, 4, 3.6, 14.2, pillar, 7, .3)
    outcrop(m, -.8, -4.1, 4.3, 3.5, 9, pillar, 7, .4, True)
    outcrop(m, -6.5, -4.5, 3.7, 2.4, 4.2, talus, 6, .2)
    outcrop(m, 4, -6, 2.2, 2, 3, talus, 5)
    m.finish(28, 16, 22)

    m = Mesh('Boulder')
    outcrop(m, -.6, 1, 4.4, 3.7, 5, [(0, 1, 0), (.65, .96, 2), (.93, .69, 4),
                                         (1, .58, -2)], 9, .03, True)
    outcrop(m, 2.6, -1.4, 2.3, 2.5, 3.2, talus, 7, .2)
    outcrop(m, -1.8, -3.2, 2.2, 1.6, 2, talus, 6)
    outcrop(m, .6, -3.7, 1, .9, 1, talus, 5, .3, True)
    m.finish(10, 10, 5)


def branch(m, path, n=5, colors=BARK):
    """Tapered connected cross sections, transported along the branch."""
    points = [Vector(p[:3]) for p in path]
    axis = Vector((1, 0, 0))
    previous = None
    for index, p in enumerate(points):
        direction = (points[min(index+1, len(points)-1)] - points[max(index-1, 0)]).normalized()
        if abs(axis.dot(direction)) > .96:
            axis = direction.orthogonal()
        side = direction.cross(axis).normalized()
        axis = side.cross(direction)
        r = path[index][3]
        ring, shades = [], []
        for k in range(n):
            a = tau * k / n
            outward = axis * cos(a) + side * sin(a)
            ring.append(m.point(p + outward * r))
            light = outward.dot(Vector((-.5, -.8, .45)))
            shades.append(colors[3 if light > .62 else 2 if light > .1 else 1 if light > -.5 else 0])
        if previous is not None:
            m.band(previous, ring, shades)
        previous = ring
    for j in range(2, n):
        m.face(colors[3], previous[0], previous[j-1], previous[j])


def trunk(m, path, roots=5, reach=3.5):
    branch(m, path, 7)
    for i in range(roots):
        a = tau * i / roots
        radius = reach * m.rng.uniform(.75, 1.15)
        root = []
        for d, z, size in ((.08, 1.65, .58), (.33, .67, .49), (.73, .34, .27), (1, .02, .06)):
            a += m.rng.uniform(-.35, .35)
            root.append((radius * d * cos(a), radius * d * sin(a), z, size))
        branch(m, root, 4)


def cloud(m, x, y, z, radius, colors, n=6, shade=0):
    """Two scalloped belts and a small sunlit crest instead of spherical foliage."""
    rx, ry, rz = radius
    rng = m.rng
    base, top = [], []
    a = rng.uniform(0, tau)
    for i in range(n):
        a += tau / n
        b = a + rng.uniform(-.15, .15)
        r = rng.uniform(.88, 1.15)
        base.append(m.point((x + rx*r*cos(b), y + ry*r*sin(b), z + rz*rng.uniform(-.41, -.05))))
        top.append(m.point((x + rx*.7*cos(b+.17), y + ry*.7*sin(b+.17), z + rz*rng.uniform(.33, .83))))
    m.fan(m.point((x, y, z-rz)), base, colors[:2], True)
    m.band(base, top, [colors[rng.choice([1, 2, 2, 3]) + shade] for _ in base])
    m.fan(m.point((x-.12*rx, y-.08*ry, z+rz)), top, colors[3+shade:5+shade])


def blade(m, start, a, length, lift, width, colors):
    """A folded pair of upward-facing triangles."""
    root = Vector(start)
    v = Vector((cos(a), sin(a), 0))
    side = Vector((-v.y, v.x, 0)) * width
    mid = root + v * (length*.46) + Vector((0, 0, lift*.68 + length*.12))
    p = m.point(root)
    q = m.point(root + v * length + Vector((0, 0, lift)))
    m.face(colors[0], p, q, m.point(mid + side))
    m.face(colors[1], p, m.point(mid - side), q)


def grove(name, palette, path, arms, pads, size):
    m = Mesh(name)
    trunk(m, path, roots=4)
    for start, elbow, tip in arms:
        branch(m, [(*start, .41), (*elbow, .31), (*tip, .12)], 4)
    for i, (x, y, z, rx, ry, rz) in enumerate(pads):
        sun = int(i >= len(pads) * .65)
        cloud(m, x, y, z, (rx, ry, rz), palette, n=7, shade=sun)
        # Half-covered satellite clumps break up the skyline and top silhouette.
        a = 2.39 * i - .4
        cloud(m, x + rx*.68*cos(a), y + ry*.68*sin(a), z+rz*.48,
              (rx*.56, ry*.58, rz*.74), palette, n=5, shade=sun)
        # Thin leaf fans crown the broad colour planes, visible from above.
        center = (x-.12*rx, y-.08*ry, z+rz*.96)
        for direction in (a-.9, a, a+.9):
            blade(m, center, direction, rx*.31, rz*.12, ry*.087, palette[4:])
    m.finish(*size, center=False)


def trees():
    grove('Pine', PINE,
          [(0,0,0,1.12), (.63,0,2.9,.72), (-.94,.22,5.8,.61), (-.5,.11,8.3,.5),
           (1.7,.46,10.1,.33), (1.1,.18,12,.13)],
          [((-.86,.2,5.6), (-3.3,.48,5.6), (-4,.51,6.45)),
           ((-.8,.15,6), (1.66,-1.25,5.54), (3.2,-1.61,6.83)),
           ((-.5,.11,8), (-1.8,-1.5,8.33), (-2.3,-1.64,9)),
           ((1.35,.4,9.8), (3.4,.64,9.5), (4.2,.66,10.1))],
          [(-4,.56,6.57,2.7,2.5,1.13), (3.21,-1.6,6.97,3.16,2.7,1.25), (-.3,2,8.3,3.4,2.48,1.4),
           (-2.33,-1.67,9.3,3.1,2.75,1.3), (3.96,.66,10.2,2.68,2.3,1.37), (1.1,.15,12,3.74,3.11,1.73)],
          (11, 9, 13))
    grove('Maple', MAPLE,
          [(0,0,0,1.2), (-.25,.2,3.6,.8), (1,.3,6,.64), (.55,.22,8.7,.45), (.6,.15,11,.17)],
          [((.65,.31,5.52), (-2,-.8,6.4), (-3.55,-.87,8.12)),
           ((.89,.25,6.2), (2.76,-1.4,7), (3.2,-1.8,8.7)),
           ((.55,.28,7), (-1,1.7,7.41), (-2.2,2.55,8.8))],
          [(-3,-1,8,3.4,3,2.17), (1.2,-2.54,7.85,3,2.8,1.83), (3.8,-.9,8.5,2.56,3,2.3),
           (-2.5,2.46,9,3.1,3.1,2.45), (2.46,2.64,9.67,3.55,3,2.5),
           (-1.55,-.72,10.5,3.74,3.26,2.25), (1.26,.54,11.26,3.3,3.6,2.25)],
          (12, 11, 13))
    grove('Sakura', CHERRY,
          [(0,0,0,1), (.43,.17,3.7,.72), (-.42,.38,5.5,.61), (-1.74,.72,8.7,.47), (-1.13,.3,11.7,.12)],
          [((-.24,.25,5.4), (2.33,.25,6.6), (3.77,.17,9.6)),
           ((.08,.13,4.6), (-2.87,-1.15,5.75), (-4,-1.22,7.69)),
           ((-1.33,.51,7.76), (-3.55,1.4,8.6), (-4,2,9.52)),
           ((1.94,.25,6.42), (2.55,-2.23,7.56), (1.2,-3.41,8.63))],
          [(-4,-1.22,7.8,3.1,2.8,2.11), (4,.22,8.27,3.64,3.42,2.34), (1.1,-3.33,8.75,3,2.7,2.4),
           (-4,2,9.54,3.41,3.22,2.66), (2,2.51,10.31,3.6,3.43,2.42),
           (-1.62,-1.76,10.82,3.2,2.88,2.52), (-1.21,.58,12.23,3.68,3.2,2.41)],
          (14, 12, 14))


def snag():
    m = Mesh('DeadTree')
    trunk(m, [(0,0,0,1.61), (-.4,.23,2.3,1.18), (.8,.2,5,.86), (.51,-.41,7.3,.64),
              (-1,.35,9.1,.53), (-1.44,.7,11.1,.35), (-.38,1.3,13.9,.12)], 7, 5.6)
    for path in [
        [(.68,0,5,.53), (2.76,.35,7,.4), (4.52,.86,7.45,.25), (5.82,1.26,9.8,.04)],
        [(2.75,.4,6.92,.32), (2.76,-.5,8.96,.2), (4,-1.1,10.66,.03)],
        [(2.74,-.51,8.94,.17), (2,-1.42,10.23,.04)],
        [(.61,.11,4.67,.59), (-2,-1.22,5.73,.35), (-4.2,-2,5.47,.24), (-5.62,-2.3,7.31,.03)],
        [(-2,-1.2,5.73,.3), (-2.53,-2.1,7.36,.18), (-4.3,-2.47,8.34,.02)],
        [(-1.32,.66,10.47,.35), (-3.7,.96,11.39,.19), (-4.81,.61,13.52,.02)],
        [(-3.66,.96,11.36,.17), (-5.34,1.5,11.41,.02)],
        [(.46,-.27,7.35,.31), (1.25,-1.61,8.46,.25), (.85,-2.1,10.58,.04)],
        [(-1.32,.65,11.05,.29), (.15,.27,11.52,.21), (1.18,-.27,13.26,.02)],
        [(.61,.14,4.8,.53), (1.34,2.86,5.21,.27), (.64,3.9,7.54,.03)],
    ]:
        branch(m, path, 5)
    m.finish(12, 10, 14, center=False)


def bamboo():
    m = Mesh('Bamboo')
    stalk = ('385445', '4A6A46', '75904B', 'A4B965')
    for i, (x, y, dx, h) in enumerate([(-.72, .56, -.83, 7.4), (.11, -.43, -.33, 8),
                                      (.49, .62, .66, 7.78), (1, -.25, 1.12, 5.47)]):
        def at(t):
            return (x + t*dx, y + t*.32, h*t)
        path = [(*at(0), .2)]
        for k in range(1, 4):
            t = k * .27
            path.extend([(*at(t), .16), (*at(t+.013), .21), (*at(t+.028), .15)])
            a = i * 1.4 + k * 2.55
            for offset in (-.7, 0, .7):
                blade(m, at(t+.025), a+offset, m.rng.uniform(.86, 1.53),
                      m.rng.uniform(-.44, .6), .18, MAPLE[2:4])
        branch(m, [*path, (*at(1), .13)], 4, stalk)
    m.finish(5, 4.5, 8, center=False)


def undergrowth():
    m = Mesh('Brush')
    cloud(m, -.68, .26, .69, (1.24, .87, .79), MAPLE, 5)
    cloud(m, .86, .04, .48, (1.12, .85, .64), PINE, 5)
    for i in range(16):
        a = i * 2.4
        blade(m, (1.37*cos(a), .64*sin(a), 0), a, m.rng.uniform(.39,.94),
              m.rng.uniform(.52,1.32), .19, MAPLE[3:5])
    for x, y, z in [(-1.32, -.19, 1.25), (-.92, -.42, 1.36), (-.51, -.16, 1.53), (.85,-.2,1.11)]:
        center = m.point((x,y,z))
        petals = []
        for i in range(10):
            a = tau*i/10
            r = .2 if i % 2 else .082
            petals.append(m.point((x+r*cos(a), y+r*sin(a), z+r*(.46+.58*sin(a)))))
        m.fan(center, petals, ('F5DEA1', 'FFECCC'))
    m.finish(4, 2.6, 1.6)

    m = Mesh('Tuft')
    for i in range(14):
        a = i * 2.4
        blade(m, (.52*cos(a), .32*sin(a), 0), a, m.rng.uniform(.13,.67),
              m.rng.uniform(.42,1.1), .12, MAPLE[2+i%3:])
    m.finish(2, 1.4, .95)


def build():
    cliffs()
    trees()
    snag()
    bamboo()
    undergrowth()
