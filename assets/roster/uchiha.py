"""Studio-local costume meshes for the two brothers, on the common R15 blocks."""
from math import cos, pi, sin

from atelier import *

HEAD, CHEST, HIP = 'Head', 'UpperTorso', 'LowerTorso'
INK, HAIR, PLANE = '111322', '1E2133', '2C3048'
SOOT, BLACK, IVORY, RED, RUBY = '151520', '242432', 'FFF1DC', 'C42E40', '822439'
SIDES = ((-1, 'Left'), (1, 'Right'))


def _mark(body, name, path, z, color):
    panel(body, name, [(x, y, z) for x, y in path], color)


def _sasuke_iris(side, style):
    # Align the six pointed petals to the same tangent plane as the shared lid.
    angle = .433*side

    def polar(a, r, d):
        x, z = r*sin(a), -.631-d
        return (cos(angle)*x-sin(angle)*z, -.032+r*cos(a), sin(angle)*x+cos(angle)*z)

    if style == 'rinnegan':
        for i in range(6):
            a = i*pi/3
            r = .053 if i % 2 else .033
            panel(HEAD, 'Ripple tomoe', [polar(a-.14, r, .015), polar(a, r+.01, .015),
                                         polar(a+.27, r+.003, .015), polar(a, r-.009, .015)], INK)
        return
    for i in range(6):
        a = i*pi/3
        petal = [(0, .066), (.44, .039), (.48, .025), (0, .012), (-.48, .025), (-.44, .039)]
        panel(HEAD, 'Iris petals', [polar(a+t, r, .013) for t, r in petal], INK)
        if style == 'eternal':
            ray = [(0, .058), (.32, .034), (0, .017), (-.32, .034)]
            panel(HEAD, 'Inner rays', [polar(a+t, r, .015) for t, r in ray], 'FF4555')


def _eyes(sasuke):
    stages = ('normal', 'sharingan', 'mangekyo')
    if sasuke:
        stages += ('rinnegan', 'eternal')
    for i, style in enumerate(stages):
        surface('Face' + str(i))
        for side, _ in SIDES:
            variant = 'eternal' if side > 0 and style == 'rinnegan' else style
            iris = {'normal': '302C3B', 'rinnegan': 'C4A1F9'}.get(variant, 'EF2739')
            signature = sasuke and variant in ('mangekyo', 'eternal', 'rinnegan')
            eye(side, iris, INK, 'normal' if signature and variant != 'rinnegan' else variant,
                y=-.038 if sasuke else -.056)
            if signature:
                _sasuke_iris(side, variant)
    surface(None)
    mouth()


def _sasuke_hair():
    # Back-swept fan. Use different tiers so its points separate from above, too.
    ball(HEAD, 'Nape', (0, .035, .33), (1.49, 1.22, .93), INK, fb=True)
    ball(HEAD, 'Crown', (0, .43, .012), (1.535, .99, 1.41), HAIR, fb=True)
    for s, _ in SIDES:
        for i, (x, y, z, tx, ty, tz, w, d) in enumerate((
            (.21, -.12, .36, .32, -.43, .91, .47, .43),
            (.37, .03, .36, .75, -.22, 1.02, .53, .48),
            (.45, .17, .22, .93, .025, .81, .55, .43),
            (.26, .24, .48, .41, .25, 1.23, .63, .49),
            (.40, .32, .27, 1.07, .45, .79, .54, .48),
            (.36, .39, .35, .74, .77, 1.10, .68, .53),
            (.44, .47, .10, .825, .739, .45, .65, .47),
            (.18, .58, .31, .577, 1.012, .88, .62, .46),
            (.11, .52, -.04, .17, 1.08, .31, .49, .53),
        )):
            lock(HEAD, 'Fan', (s*x, y, z), (s*tx+.18, ty+.07*s, tz), w, d,
                 HAIR if i % 3 else PLANE, INK, fb=i in (1, 4, 6, 8))
        ball(HEAD, 'Sideburn', (s*.595, .087, -.166), (.33, 1.095, .79), HAIR, fb=True)
        lock(HEAD, 'Temple', (s*.534, .47, -.38), (s*.67, -.73-.055*s, -.425),
             .38, .44, HAIR, INK, fb=True)
        lock(HEAD, 'Temple point', (s*.49, .365, -.49), (s*.516, -.515+.101*s, -.597),
             .27, .245, PLANE, HAIR, fb=True)
        lock(HEAD, 'Ear tip', (s*.62, .29, -.1), (s*.80, -.26, -.01),
             .26, .32, HAIR, INK)
    lock(HEAD, 'Cowlick', (-.197, .537, .029), (-.344, 1.125, .3), .578, .623, PLANE, INK)
    lock(HEAD, 'Cowlick', (.264, .491, .169), (.913, .771, .325), .624, .413, HAIR, INK)
    # Sharply faceted uneven fringe, opening over the brows.
    for i, (x, tx, ty, tz, width) in enumerate((
        (-.49, -.5, -.214, -.61, .295), (-.345, -.31, .095, -.67, .34),
        (-.18, -.14, .014, -.71, .34), (.005, .063, -.115, -.737, .37),
        (.19, .228, .10, -.706, .25), (.297, .411, .015, -.65, .32),
        (.43, .536, -.331, -.59, .347),
    )):
        z = -.507 + .46*x*x
        lock(HEAD, 'Fringe', (x, .555, z), (tx, ty, tz), width, .36,
             PLANE if i in (0, 3, 6) else HAIR, INK, fb=i in (1, 3, 5))
    lock(HEAD, 'Ridge', (-.06, .56, .295), (.236, 1.219, 1.20), .65, .61, PLANE, INK, fb=True)
    lock(HEAD, 'Ridge', (.02, .15, .525), (-.07, .33, 1.125), .46, .57, HAIR, INK)


def _fan():
    # The clan crest is inlaid on the jacket back.
    box(CHEST, 'Fan handle', (0, -.305, .518), (.114, .345, .028), INK)
    box(CHEST, 'Fan handle inlay', (0, -.309, .537), (.068, .282, .022), IVORY, fb=True)
    disk(CHEST, 'Badge', (0, .105, .508), .358, .354, RED, fb=True)
    for radius, z, color in ((.397, .518, INK), (.365, .529, RED)):
        ring = [(radius*cos(i*pi/16), .105 + radius*sin(i*pi/16)) for i in range(32)]
        _mark(CHEST, 'Clan fan', ring, z, color)
    for bias, z, col in ((.025, .54, INK), (-.016, .553, IVORY)):
        # Maintain a bowed boundary between both colours.
        arc = [(.364*cos(a*pi/16), .105+.364*sin(a*pi/16)) for a in range(17, 32)]
        for a, b in zip(arc, arc[1:]):
            def seam(p):
                return (p[0], .099 + bias - .85*p[0]*p[0])
            _mark(CHEST, 'Fan leaf', (a, b, seam(b), seam(a)), z, col)


def _jacket(skin):
    ash, pearl, shadow, trim = 'ABABBF', 'CBCBDA', '85869F', '52536C'
    tint(CHEST, ash)
    box(CHEST, 'Neck', (0, .61, -.507), (.626, .37, .011), skin, fb=True)
    for s, _ in SIDES:
        box(CHEST, 'V neck', (s*.121, .369, -.508), (.223, .812, .012), skin, (0, 0, -s*16), fb=True)
    # Bare chest V and zipper are painted into the block surface.
    _mark(CHEST, 'Collar gap', [(-.55, .802), (.55, .802), (0, -.382)], -.517, INK)
    _mark(CHEST, 'Chest', [(-.498, .805), (.498, .805), (0, -.306)], -.528, skin)
    _mark(CHEST, 'Neck shadow', [(-.49, .797), (.49, .797), (.35, .515),
                                 (0, .46), (-.35, .515)], -.536, 'CA9182')
    for s, side in SIDES:
        _mark(CHEST, 'Clavicle', [(s*.03, .411), (s*.19, .457), (s*.315, .44),
                                  (s*.174, .417)], -.545, 'BA8075')
        _mark(CHEST, 'Lapel shade', [(s*.778, .77), (s*.382, .74), (s*.32, .214),
                                    (s*.616, .422)], -.53, shadow)
        _mark(CHEST, 'Pressed fold', [(s*.986, -.397), (s*.538, -.49),
                                      (s*.99, -.58)], -.526, shadow)
        # High collar with a dark inside and a flared front.
        box(CHEST, 'Collar wing', (s*.755, .928, .015), (.135, .657, 1.14),
            shadow, (0, 0, -s*19), fb=True)
        box(CHEST, 'Lapel', (s*.604, .894, -.538), (.342, .72, .162),
            ash, (0, 0, -s*20), fb=True)
        _mark(CHEST, 'Lapel bevel', [(s*.329, .572), (s*.54, 1.288),
                                     (s*.964, 1.231), (s*.818, .698)], -.63, pearl)
        _mark(CHEST, 'Lapel seam', [(s*.304, .574), (s*.524, 1.297),
                                    (s*.56, 1.287), (s*.351, .596)], -.64, trim)
        _mark(CHEST, 'Lapel fold', [(s*.582, .397), (s*.955, 1.235),
                                    (s*.822, .61)], -.64, shadow)
        box(CHEST, 'Collar edge', (s*.865, 1.239, .01), (.144, .042, 1.16),
            trim, (0, 0, -s*19))
        upper, fore = side+'UpperArm', side+'LowerArm'
        tint(upper, ash)
        tint(fore, skin)
        tint(side+'Hand', skin)
        box(upper, 'Short sleeve piping', (0, -.228, 0), (1.022, .057, 1.035), trim)
        box(upper, 'Sleeve turn', (0, -.172, 0), (1.03, .086, 1.04), pearl)
        box(upper, 'Bare elbow', (0, -.414, 0), (1.019, .355, 1.018), skin, fb=True)
        box(fore, 'Arm guard', (0, -.263, 0), (1.039, .543, 1.039), '252942', fb=True)
        for y in (-.491, -.012):
            box(fore, 'Guard seam', (0, y, 0), (1.05, .058, 1.05), INK)
        _mark(fore, 'Guard gleam', [(s*.508, -.046), (s*.36, -.046),
                                    (s*.461, -.448), (s*.508, -.448)], -.525, '393E5D')
    box(CHEST, 'Collar back', (0, .935, .535), (1.675, .64, .14), ash, fb=True)
    box(CHEST, 'Collar lining', (0, .922, .452), (1.542, .605, .041), trim)
    box(CHEST, 'Collar edge', (0, 1.253, .535), (1.87, .045, .169), trim)
    box(CHEST, 'Zip', (0, -.488, -.524), (.052, .338, .03), INK)
    box(CHEST, 'Zip teeth', (0, -.488, -.544), (.025, .322, .023), pearl)
    box(CHEST, 'Zip pull', (0, -.375, -.562), (.078, .135, .029), 'E8D8B1')
    _fan()


LILAC, CORD, TWIST, KNOT = 'B38CC8', '9673AF', '73568B', '4C3865'


def _braid(path, radius):
    # Model the twisted cord with a continuous octagonal section, diagonal grooves
    # and a pale plane facing the light. The control polygon lies on the sash.
    def point(i, j, phase):
        x, y, z = path[i]
        first, last = path[max(i-1, 0)], path[min(i+1, len(path)-1)]
        dx, dy = last[0]-first[0], last[1]-first[1]
        length = (dx*dx+dy*dy)**.5
        c, s = cos(j*pi/4), sin(j*pi/4)
        u, r = .46*c*radius, radius * phase
        return x+(dx*u-dy*r*c)/length, y+(dy*u+dx*r*c)/length, z-r*s

    for i in range(len(path)-1):
        for j in range(8):
            a, b = point(i, j, .88), point(i, j+1, .88)
            c, d = point(i+1, j, .88), point(i+1, j+1, .88)

            def bulge(p, q, distance):
                return tuple(x+(y-x)*distance for x, y in zip(p, q))
            e = bulge(point(i, j, 1), point(i+1, j, 1), .24)
            f = bulge(point(i, j+1, 1), point(i+1, j+1, 1), .24)
            color = (LILAC, CORD, CORD, TWIST, KNOT, TWIST, CORD, LILAC)[j]
            panel(HIP, 'Twist shadow', [a, b, f, e], KNOT)
            panel(HIP, 'Cord', [e, f, d, c], color)


def _obi():
    navy, dusk, pale = '242740', '3B4161', '565D80'
    tint(HIP, navy)
    box(HIP, 'Folded sash', (0, .067, 0), (2.071, .651, 1.095), dusk, fb=True)
    box(HIP, 'Sash rim', (0, .364, 0), (2.084, .046, 1.114), pale)
    for y in (-.124, .115):
        rod(HIP, 'Cord back', (-1, y, .608), (1, y, .608), .121, CORD)
        rod(HIP, 'Cord core', (-1, y, -.611), (1, y, -.611), .11, CORD, fb=True)
        _braid([(-.99+i*.198, y-.04*sin(i*pi/10), -.654) for i in range(11)], .121)
        for s, _ in SIDES:
            rod(HIP, 'Cord side', (.982*s, y, -.639), (.982*s, y, .623), .118, TWIST)
    ball(HIP, 'Knot', (.266, .001, -.779), (.58, .47, .344), TWIST, fb=True)
    _braid([(.48-.064*i, -.036 + .184*sin(i*pi/5), -.932)
            for i in range(6)], .115)
    # One loose end and one loop in front of the right thigh.
    rod(HIP, 'Knot tail', (.436, 0, -.803), (.68, -.971, -.813), .086, CORD, fb=True)
    _braid([(.465+i*.046, -.056-i*.196, -.86) for i in range(6)], .111)
    ball(HIP, 'Cord tip', (.69, -1.051, -.859), (.225, .213, .209), TWIST)
    _braid([(.131, -.042, -.921), (.008, -.199, -.919), (-.033, -.394, -.891),
            (-.051, -.56, -.844), (.031, -.693, -.851), (.181, -.632, -.857),
            (.241, -.46, -.851), (.215, -.266, -.845), (.198, -.122, -.846)], .103)
    for s, side in SIDES:
        thigh, shin = side+'UpperLeg', side+'LowerLeg'
        tint(thigh, navy)
        tint(shin, '1A1D2F')
        _mark(thigh, 'Apron hem', [(-s*.5, .622), (s*.513, .622), (s*.556, -.509),
                                   (-s*.476, -.16)], -.537, INK)
        _mark(thigh, 'Apron', [(-s*.493, .622), (s*.51, .622), (s*.531, -.444),
                               (-s*.493, -.115)], -.548, dusk)
        _mark(thigh, 'Fold', [(-s*.469, .449), (s*.493, -.406), (s*.49, -.14)], -.561, pale)
        box(thigh, 'Apron back', (0, .085, .52), (1.028, 1.038, .073), dusk)
        box(thigh, 'Apron side', (s*.491, .084, 0), (.067, 1.04, 1.08), dusk)
        box(shin, 'Ankle band', (0, -.303, 0), (1.024, .234, 1.027), 'D6CCC6', fb=True)
        _mark(shin, 'Band seam', [(-.51, -.40), (.51, -.228), (.51, -.257), (-.51, -.424)],
              -.522, '928D90')
        box(shin, 'Trouser seam', (0, -.143, 0), (1.019, .06, 1.019), INK)


def _kusanagi():
    # Match the trail attachments on the right hand, including in the fallback.
    hand, x, y = 'RightHand', .088, -.144
    box(hand, 'Grip', (x, y, .014), (.143, .211, 1.293), '232433', fb=True)
    for z in (-.62, .638):
        box(hand, 'Ferrule', (x, y, z), (.172, .233, .077), 'A1A4B7')
    box(hand, 'Blade collar', (x, y, -.701), (.114, .219, .114), '727E96')
    box(hand, 'Kusanagi', (x, y+.034, -2.54), (.073, .139, 3.705), 'B6C7E0', fb=True)
    for s, _ in SIDES:
        edge = x+s*.043
        panel(hand, 'Bevel', [(edge, y-.03, -.744), (edge, y-.03, -4.399),
                              (x, y-.103, -4.28), (x, y-.103, -.744)], 'F6F9FF')
        panel(hand, 'Point', [(edge, y+.104, -4.38), (x, y+.104, -4.535),
                              (x, y-.103, -4.28), (edge, y-.03, -4.399)], 'F6F9FF')
        panel(hand, 'Spine', [(edge, y+.104, -.744), (edge, y+.104, -4.405),
                              (edge, y+.077, -4.404), (edge, y+.077, -.744)], '47516F')
        panel(hand, 'Inlay', [(x+s*.075, y+.057, .49), (x+s*.075, y, .59),
                              (x+s*.075, y-.057, .49), (x+s*.075, y, .39)], RED)


def Sasuke():
    skin = 'F2CAB1'
    tint(HEAD, skin)
    _sasuke_hair()
    _eyes(True)
    _jacket(skin)
    _obi()
    _kusanagi()
    sandals('202336', skin)


def _itachi_hair():
    ball(HEAD, 'Tied crown', (0, .436, .075), (1.451, .954, 1.415), HAIR, fb=True)
    ball(HEAD, 'Nape', (0, .021, .349), (1.436, 1.31, .945), INK, fb=True)
    ball(HEAD, 'Ponytail', (0, -.849, .898), (.491, 1.58, .388), HAIR, (9, 0, 0), fb=True)
    lock(HEAD, 'Tail tip', (-.028, -.934, .922), (.119, -1.93, 1.055),
         .382, .328, PLANE, INK, fb=True)
    lock(HEAD, 'Tail tip', (.029, -.805, .991), (-.199, -1.705, 1.015),
         .386, .318, HAIR, INK)
    rod(HEAD, 'Tie', (0, -.306, .788), (0, -.421, .827), .234, RUBY, fb=True)
    band('24273F', slash=True, y=.279)
    # Centre part, almost straight temple locks, and the longer points by the neck.
    for s, _ in SIDES:
        ball(HEAD, 'Temple', (s*.617, .062, -.182), (.311, 1.2, .773), INK, fb=True)
        lock(HEAD, 'Side', (s*.599, .177, -.362), (s*.604, -.756, -.387),
             .332, .395, HAIR, INK, fb=True)
        lock(HEAD, 'Side tip', (s*.568, .225, -.509), (s*.53, -.875, -.534),
             .226, .305, PLANE, INK)
        lock(HEAD, 'Fringe', (s*.341, .614, -.509), (s*.521, -.256, -.672),
             .301, .348, HAIR, INK, fb=True)
        lock(HEAD, 'Part', (s*.224, .632, -.462), (s*.398, .067, -.746),
             .237, .249, PLANE, HAIR)
        # Trace the crown from the hairline to the tie, splitting the
        # highlight around the centre part, then narrowing it toward the nape.
        def sweep(u, t):
            theta = -1.185 + 2.685*t
            phi = u*(.887-.24*t) + u*.193*sin(t*pi)
            return (s*.737*sin(phi), .436+.489*cos(phi)*cos(theta),
                    .075+.728*cos(phi)*sin(theta))
        bands = (INK, HAIR, PLANE, HAIR, '282B40', HAIR, INK)
        for i, shade in enumerate(bands):
            start, end = i/7, (i+1)/7
            for j in range(10):
                t = j/10
                panel(HEAD, 'Swept crown', [sweep(start, t), sweep(start, t+.1),
                                            sweep(end, t+.1), sweep(end, t)], shade)
        # Keep the central engraving and both eyes visible beneath the fringe.
        for i, shade in enumerate((HAIR, PLANE, HAIR, INK)):
            def fringe(u, v):
                x = (.038+.104*u)*(1-v) + (.352+.056*u)*v
                y = (.694+.038*sin(u*.96))*(1-v) + (.012-.149*u)*v
                z = (-.575-.058*sin(u*.884))*(1-v) + (-.854+.021*u)*v
                return (x*s, y, z)
            panel(HEAD, 'Bangs', [fringe(i, 0), fringe(i+1, 0),
                                  fringe(i+1, 1), fringe(i, 1)], shade)
        # Tired creases tracing the cheeks under the inner corners.
        stroke(HEAD, 'Crease', [(s*.151, -.147, -.611), (s*.252, -.327, -.611)],
               .013, '9A5F59', fb=True)
        _mark(HEAD, 'Tear trough', [(s*.141, -.125), (s*.184, -.272), (s*.266, -.359),
                                    (s*.209, -.283)], -.628, '9A5F59')
        _mark(HEAD, 'Crease', [(s*.203, -.162), (s*.348, -.181), (s*.26, -.186)],
              -.62, 'BD8573')


def _cloud(body, x, y, z, scale, mirror=1, fallback=False, edge=None):
    # One continuous embroidered shape: a pointed tail, five lobes and two
    # inward curls. Curves are sampled here, never tessellated on the client.
    contour = [(-.945, -.061)]
    for cx, cy, ex, ey in (
        (-.61, .057, -.491, .25), (-.372, .583, .006, .466),
        (.35, .697, .548, .314), (.88, .231, .762, -.083),
        (.674, -.321, .407, -.231), (.321, -.503, -.031, -.463),
        (-.401, -.569, -.522, -.226), (-.618, -.089, -.945, -.061),
    ):
        sx, sy = contour[-1]
        for j in range(1, 7):
            t, u = j/6, 1-j/6
            contour.append((sx*u*u + 2*cx*u*t + ex*t*t, sy*u*u + 2*cy*u*t + ey*t*t))

    def place(points, size, depth):
        vertices = [(x+u*scale*size*mirror, y+v*scale*size, z+depth) for u, v in points]
        if edge is None:
            return vertices
        # Crop the hem emblems flush with their individual moving panels.
        visible = []
        for a, b in zip(vertices[-1:] + vertices[:-1], vertices):
            a_out, b_out = a[0]*edge > .505, b[0]*edge > .505
            if a_out != b_out:
                t = (.505*edge-a[0])/(b[0]-a[0])
                visible.append((.505*edge, a[1]+t*(b[1]-a[1]), z+depth))
            if not b_out:
                visible.append(b)
        return visible
    front = -1 if z < 0 else 1
    for col, size, depth in ((SOOT, 1.053, -.006), (IVORY, 1, .004), (RED, .867, .012)):
        panel(body, 'Cloud border', place(contour[:-1], size, front*depth), col)
    for path in (
        [(.081, .434), (-.035, .375), (-.088, .264), (-.079, .157), (.013, .092), (.127, .119)],
        [(.429, -.186), (.291, -.11), (.277, -.018), (.341, .067), (.439, .062)],
        [(-.079, -.384), (-.143, -.32), (-.15, -.25), (-.112, -.204), (-.061, -.183)],
    ):
        if edge is None or all((x+u*scale*mirror)*edge < .489 for u, v in path):
            stroke(body, 'Cloud curl', place(path, 1, front*.019), .037*scale, IVORY)
    if fallback:
        # The compact variant uses overlapping ellipses under the embroidery.
        for dx, dy, r in ((-.251, .052, .277), (.129, .121, .345), (.355, .052, .274)):
            center = x+dx*scale*mirror, y+dy*scale, z-.022*front
            if edge is not None and center[0]*edge+r*scale > .502:
                continue
            if body == CHEST and front < 0:
                disk(body, 'Cloud welt', (center[0], center[1], z-.044*front),
                     (r+.028)*scale, (r+.028)*scale*.915, IVORY, fb=True)
            disk(body, 'Cloud', center, r*scale, r*scale*.94, RED, fb=True)


def _cloak(skin):
    lining, plane = '8C263A', '333442'
    tint(CHEST, BLACK)
    tint(HIP, BLACK)
    box(CHEST, 'Collar back', (0, .943, .57), (1.761, .633, .183), INK, fb=True)
    box(CHEST, 'Back piping', (0, 1.246, .57), (1.794, .047, .191), RED)
    box(CHEST, 'Collar liner', (0, .91, .468), (1.75, .656, .071), lining)
    for s, side in SIDES:
        box(CHEST, 'Standing collar', (s*.814, .921, 0), (.188, .688, 1.182),
            BLACK, (0, 0, -s*17), fb=True)
        box(CHEST, 'Collar lining', (s*.724, .932, 0), (.086, .666, 1.124),
            lining, (0, 0, -s*17))
        box(CHEST, 'Rim', (s*.907, 1.24, 0), (.189, .049, 1.178), RED, (0, 0, -s*17))
        box(CHEST, 'Collar front', (s*.398, .749, -.571), (.84, .406, .146),
            BLACK, (0, 0, s*5), fb=True)
        _mark(CHEST, 'Collar facing', [(s*.023, .933), (s*.947, 1.04),
                                      (s*.726, .555), (s*.023, .511)], -.665, '2B2B39')
        _mark(CHEST, 'Lapel crease', [(s*.026, .512), (s*.725, .548),
                                      (s*.903, .973), (s*.601, .646)], -.672, SOOT)
        stroke(CHEST, 'Scarlet piping', [(s*.012, .927, -.682), (s*.95, 1.034, -.682)],
               .035, RED, fb=True)
        # Upper and lower sleeves move with the arm blocks.
        upper, fore, hand = side+'UpperArm', side+'LowerArm', side+'Hand'
        tint(upper, BLACK)
        box(upper, 'Sleeve fold', (0, -.506, 0), (1.021, .139, 1.026), '222130')
        tint(fore, BLACK)
        tint(hand, skin)
        _mark(upper, 'Shoulder seam', [(-s*.425, .491), (-s*.296, .49),
                                      (-s*.442, .077)], -.519, plane)
        _mark(fore, 'Cuff crease', [(s*.461, .106), (s*.478, -.402),
                                    (-s*.003, -.382)], -.52, SOOT)
        box(fore, 'Wide cuff', (0, -.429, 0), (1.06, .302, 1.062), INK, fb=True)
        box(fore, 'Cuff lining', (0, -.542, 0), (1.065, .072, 1.071), RED, fb=True)
        for finger in range(4):
            x = s*(finger-.96)*.192
            box(hand, 'Nail', (x, -.072, -.51), (.108, .091, .022), '363453')
        if s > 0:
            box(hand, 'Ring', (-.362, -.021, -.518), (.158, .106, .041), 'B3B0B4')
            disk(hand, 'Vermilion', (-.362, -.017, -.55), .064, .062, RED)

        thigh, shin = side+'UpperLeg', side+'LowerLeg'
        tint(thigh, SOOT)
        tint(shin, '202439')
        box(thigh, 'Cloak flap', (s*.009, -.04, 0), (1.006, 1.36, 1.162), BLACK, fb=True)
        box(thigh, 'Cloak hem', (s*.009, -.716, 0), (1.026, .069, 1.193), SOOT)
        box(thigh, 'Cloak lining', (s*.009, -.742, 0), (1.029, .039, 1.196), lining)
        _mark(thigh, 'Fold shadow', [(-s*.484, .589), (-s*.204, .479),
                                    (-s*.462, -.686)], -.596, SOOT)
        stroke(thigh, 'Piping', [(-s*.466, .594, -.614), (-s*.41, -.716, -.614)], .046, RED)
        _cloud(thigh, s*(.447 if s < 0 else .356), -.092, -.634, .797, -1, fallback=True, edge=s)
        box(shin, 'Greave wrap', (0, -.339, 0), (1.023, .335, 1.025), 'DED6CB', fb=True)
        for i in range(3):
            y = -.447 + .095*i
            stroke(shin, 'Wrapping', [(-.5, y, -.521), (.5, y+.056, -.521)], .012, '90858B')
    box(CHEST, 'Front binding', (0, .068, -.536), (.067, 1.728, .049), RED, fb=True)
    box(CHEST, 'Lapel binding', (0, .692, -.687), (.049, .505, .024), RED, fb=True)
    box(HIP, 'Cloak waist', (0, -.001, 0), (2.019, .409, 1.121), BLACK)
    box(HIP, 'Skirt binding', (0, 0, -.57), (.061, .417, .026), RED)
    _cloud(CHEST, .013, -.271, -.61, .758, -1, fallback=True)
    box(CHEST, 'Seam over embroidery', (0, -.27, -.643), (.031, .828, .01), RUBY)
    _cloud(CHEST, -.023, -.084, .553, .992, -1, fallback=True)


def Itachi():
    skin = 'EEC7AB'
    tint(HEAD, skin)
    _itachi_hair()
    _eyes(False)
    _cloak(skin)
    sandals('212339', skin)
