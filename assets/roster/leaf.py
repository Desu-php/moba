"""Leaf taijutsu costumes. All pieces use coordinates local to one R15 segment."""
from atelier import *
from atelier import _proxy, _rotation
from math import cos, pi, sin, sqrt

HEAD, CHEST, WAIST = 'Head', 'UpperTorso', 'LowerTorso'
SIDES = ((1, 'Right'), (-1, 'Left'))


def _fringe(ink, base, sheen):
    # A continuous, blunt elliptical cut. The temple line descends at the
    # ears, with an ivory band of reflections across the curved fringe.
    ball(HEAD, 'Crown', (0, .457, .035), (1.44, .868, 1.40), base, fb=True)
    ball(HEAD, 'Nape', (0, .106, .37), (1.44, 1.19, .94), ink, fb=True)
    for s, _ in SIDES:
        ball(HEAD, 'Sideburn', (s*.593, .132, -.121), (.296, 1.05, .71), ink, fb=True)

    def strand(i, row):
        a = i*pi/12
        rim = .246 - .005*abs(i) if abs(i) <= 3 else max(-.465, .01 - .107*(abs(i)-4))
        ry = (.694, .757, .753, .666, .482, .251, .015)[row]
        y = (rim, .404, .495, .704, .832, .911, .934)[row]
        return (sin(a)*ry*1.045, y, .052-cos(a)*ry)

    for i in range(-12, 12):
        for j in range(6):
            col = ink if j == 0 and abs(i+.5) > 3.5 else base
            if j >= 3 and i in (-4, -1, 2, 3, 6, 7):
                col = '2E3043'
            panel(HEAD, 'Bowl', [strand(i, j), strand(i, j+1), strand(i+1, j+1), strand(i+1, j)], col)
        x, y, z = strand(i, 0)
        a, b, c = strand(i+1, 0)
        panel(HEAD, 'Undercut', [(x, y, z), (a, b, c), (.75*a, b, .75*c), (.75*x, y, .75*z)], ink)
    for i in range(-4, 5):
        a = i*.243
        for y, r, h, t in [(.432, .771, .501, .766), (.501, .766, .617, .719)]:
            panel(HEAD, 'Gloss', [(1.045*v*sin(u), b, .052-v*cos(u))
                                  for u,b,v in [(a-.093,y,r), (a-.093,h,t),
                                                (a+.093,h,t), (a+.093,y,r)]], sheen)
    for i in range(-3, 4):
        a = i*.291
        _proxy(HEAD, 'Gloss', 'Block', (.713*sin(a), .514, .035-.696*cos(a)),
               (.164, .163, .022), sheen, _rotation((12, -i*16.6, 0)))
    for s, _ in SIDES:
        panel(HEAD, 'Notch', [(s*.124, .228, -.651), (s*.177, .399, -.703),
                              (s*.187, .228, -.637)], 'DBA180')


def _guy_face(ink):
    white = 'FFF8E9'
    for s, _ in SIDES:
        orient = (0, -23*s, s*8)
        ball(HEAD, 'Lid', (.242*s, -.029, -.558), (.417, .245, .07), ink, orient)
        ball(HEAD, 'White', (.247*s, -.041, -.568), (.375, .218, .069), white, orient, fb=True)
        ball(HEAD, 'Iris', (.242*s, -.018, -.594), (.179, .19, .047), ink, orient, fb=True)
        ball(HEAD, 'Glint', (.244*s+.032, .015, -.62+s*.013), (.043, .043, .014), white, orient)
        box(HEAD, 'Brow', (.249*s, .103, -.577), (.442, .093, .064), ink,
            (0, -23*s, 18*s), fb=True)
        panel(HEAD, 'BrowTip', [(.051*s, .063, -.627), (.079*s, -.012, -.637),
                                 (.019*s, -.007, -.624)], ink)
    mouth()


def _flak_jacket(olive, edge, red):
    canvas, metal, thread = '9BA378', 'D4D8D8', 'BCC196'
    box(CHEST, 'CollarBack', (0, .842, .404), (1.69, .362, .285), edge, fb=True)
    box(CHEST, 'Neck', (0, .799, 0), (1.19, .139, 1.027), '174736')
    box(CHEST, 'Binding', (0, -.018, -.517), (.116, 1.57, .045), edge, fb=True)
    box(CHEST, 'Zip', (0, -.018, -.545), (.036, 1.557, .023), metal)
    box(CHEST, 'ZipPull', (0, .655, -.568), (.079, .163, .023), metal)
    box(CHEST, 'ZipOpening', (0, .612, -.585), (.037, .045, .012), edge)
    for s, _ in SIDES:
        x = .516*s
        box(CHEST, 'FlakCollar', (.751*s, .834, 0), (.398, .414, 1.091), edge, (0, 0, 9*s), fb=True)
        box(CHEST, 'CollarLining', (.751*s, .835, 0), (.349, .36, 1.119), olive, (0, 0, 9*s))
        box(CHEST, 'ShoulderFlap', (.66*s, .607, -.557), (.609, .26, .129), edge, (0, 0, 6*s))
        box(CHEST, 'ShoulderTab', (.66*s, .61, -.59), (.551, .203, .074), canvas, (0, 0, 6*s), fb=True)
        disk(CHEST, 'SnapEyelet', (x, .584, -.638), .05, .05, edge)
        disk(CHEST, 'Snap', (x, .584, -.643), .036, .036, metal)
        box(CHEST, 'PocketBinding', (x, -.105, -.55), (.694, .834, .138), edge, fb=True)
        for i in (-1, 0, 1):
            u = x+i*.218
            box(CHEST, 'ScrollPouch', (u, -.105, -.598), (.194, .782, .117), canvas)
            box(CHEST, 'PouchHem', (u, .252, -.658), (.189, .023, .011), thread)
            panel(CHEST, 'PouchFold', [(u-.097, -.495, -.663), (u+.096, -.495, -.663),
                                        (u+.096, -.336, -.663)], olive)
        box(CHEST, 'PocketStrap', (x, -.092, -.638), (.681, .078, .092), edge, fb=True)
        box(CHEST, 'StrapStitch', (x, -.078, -.69), (.64, .016, .009), olive)
        box(CHEST, 'BackTape', (.807*s, -.04, .505), (.067, 1.31, .067), edge)
        box(CHEST, 'ShoulderBack', (.642*s, .577, .531), (.583, .217, .084), canvas)
    for name, r, z, col in [('Patch', .411, .541, edge), ('Vortex', .376, .551, red)]:
        panel(CHEST, name, [(r*cos(i*pi/16), .007+r*sin(i*pi/16), z) for i in range(32)], col)
    rod(CHEST, 'Badge', (0, .007, .486), (0, .007, .539), .376, red, fb=True)
    swirl = []
    for i in range(19):
        a, r = i*.398, .037 + i*.0125
        swirl.append((r*cos(a), .01+r*sin(a), .56))
    stroke(CHEST, 'Spiral', swirl, .058, '422734')
    box(WAIST, 'VestHem', (0, .018, 0), (2.047, .362, 1.067), olive, fb=True)
    for y in (-.162, .196):
        box(WAIST, 'HemSeam', (0, y, 0), (2.056, .022, 1.076), edge)
    box(WAIST, 'Binding', (0, .017, -.535), (.116, .359, .026), edge)
    box(WAIST, 'Zip', (0, .017, -.551), (.036, .359, .014), metal)


def _nunchaku():
    hand, grip, brass = 'RightHand', '3C3345', 'E6AE57'
    surface('Nunchaku')
    for start, end in [((0, -.465, -.145), (0, .525, -.842)),
                       ((.335, -.609, -1.063), (.157, .555, -1.173))]:
        def at(t):
            return tuple(a+(b-a)*t for a, b in zip(start, end))

        rod(hand, 'Grip', start, end, .083, grip, fb=True)
        for t in (.015, .876, .949):
            rod(hand, 'Ferrule', at(t), at(t+.047), .092, brass)
        for i in range(6):
            rod(hand, 'HandleWrap', at(.23+.077*i), at(.255+.077*i), .085, '665166')
    rod(hand, 'Chain', (0, .525, -.842), (.157, .555, -1.173), .026, 'A8ABB6', fb=True)
    for i in range(3):
        ball(hand, 'Link', (.036+i*.04, .536, -.923-i*.086), (.091, .092, .111), brass)
    surface(None)


def Guy():
    skin, suit, shade = 'EBB58F', '2B594B', '153C35'
    olive, edge, red = '87886B', '404A37', 'AD3535'
    ink, orange = '14151F', 'EE914C'
    tint(HEAD, skin)
    tint(CHEST, olive)
    tint(WAIST, suit)
    _fringe(ink, '20202A', 'FFF7E8')
    _guy_face(ink)
    _flak_jacket(olive, edge, red)
    for s, side in SIDES:
        arm, leg = side+'LowerArm', side+'LowerLeg'
        tint(side+'UpperArm', suit)
        tint(arm, suit)
        tint(side+'Hand', skin)
        tint(side+'UpperLeg', suit)
        tint(leg, orange)
        box(arm, 'Elbow', (0, -.047, 0), (1.017, .023, 1.017), shade)
        box(leg, 'Gaiter', (0, -.166, 0), (1.044, .682, 1.049), orange, fb=True)
        for y in (-.468, .141):
            box(leg, 'Ribbing', (0, y, 0), (1.061, .087, 1.062), 'F5923D', fb=True)
        for i in range(-2, 3):
            x = i*.196
            panel(leg, 'Knit', [(x-.021, -.427, -.532), (x, .102, -.532),
                                (x+.012, .102, -.532), (x+.016, -.427, -.532)], 'A44426')
            box(leg, 'Pleat', (x+.042, -.164, .527), (.024, .526, .015), 'B04B24')
            box(leg, 'Ridge', (s*.526, -.164, x), (.014, .526, .033), 'EF8634')
    sandals(shade, skin)
    _nunchaku()


def _hyuga_hair(dark, hair, gloss):
    # The long fall is split at the nape and knot, leaving the head free to
    # turn without sweeping the whole ponytail through the shoulders.
    ball(HEAD, 'Part', (0, .536, .111), (1.505, .816, 1.41), hair, fb=True)
    ball(HEAD, 'Nape', (0, .025, .429), (1.543, 1.546, .937), dark, fb=True)
    for s, _ in SIDES:
        ridge = [(.037, .916, -.113), (.052, .95, .107), (.113, .897, .389),
                 (.145, .773, .582), (.182, .614, .681)]
        for p, q in zip(ridge, ridge[1:]):
            x, y, z = p
            u, v, w = q
            panel(HEAD, 'CrownLight', [(s*x, y, z), (s*(x+.097), y-.018, z),
                                       (s*(u+.097), v-.018, w), (s*u, v, w)], gloss)
        ball(HEAD, 'Temple', (s*.594, .095, -.037), (.371, 1.445, 1.17), hair, fb=True)
        ball(HEAD, 'Parting', (s*.293, .623, -.317), (.715, .53, .662), hair,
             (0, 0, -s*19), fb=True)
        # Tapered sidelocks lie in front of the headband's cloth edge.
        path = [(.319, .755, -.572, .237), (.545, .508, -.699, .257),
                (.597, .162, -.695, .214), (.591, -.363, -.622, .162),
                (.57, -.877, -.632, .118), (.512, -1.259, -.678, .002)]
        for j, ((x, y, z, w), (u, v, d, r)) in enumerate(zip(path, path[1:])):
            a, b, c = ((s*(x-w/2), y, z), (s*(x-.15*w), y, z-.041), (s*(x+w/2), y, z+.038))
            e, f, g = ((s*(u-r/2), v, d), (s*(u-.15*r), v, d-.041), (s*(u+r/2), v, d+.038))
            panel(HEAD, 'LockFace', [a, e, f, b], gloss if j == 1 else hair)
            panel(HEAD, 'LockFlank', [b, f, g, c], hair if j < 2 else dark)
            panel(HEAD, 'LockSide', [a, c, g, e], dark)
        lock(HEAD, 'FramingStrand', (s*.612, .374, -.56), (s*.53, -1.152, -.636),
             .24, .146, hair, dark, fb=True)
        lock(HEAD, 'EarLock', (s*.624, .386, -.079), (s*.794, -.791, -.277),
             .329, .619, hair, dark)
        stroke(HEAD, 'HairLight', [(s*.121, .833, -.454), (s*.284, .787, -.576),
                                   (s*.426, .651, -.679)], .019, gloss)
        # Face-on hair silhouette stays narrow while the broad rear section
        # converges from shoulder width at the neck to a tied bundle.
        fall = [(1.105, .66, .564), (.585, .863, .612), (-.097, .816, .672),
                (-.583, .578, .735), (-1.058, .193, .811)]
        for (y, x, z), (v, u, d) in zip(fall, fall[1:]):
            for i in range(4):
                a, b = i/4, (i+1)/4
                panel(CHEST, 'LongHair', [(s*x*a, y, z+.279*(1-a*a)), (s*x*b, y, z+.279*(1-b*b)),
                                          (s*u*b, v, d+.279*(1-b*b)), (s*u*a, v, d+.279*(1-a*a))],
                      (hair, gloss, hair, dark)[i])
            panel(CHEST, 'Return', [(s*x, y, z), (s*u, v, d), (s*u, v, .483), (s*x, y, .483)], dark)
        ball(CHEST, 'Mane', (s*.291, .158, .645), (.842, 2.172, .374), dark,
             (6, 0, -s*10), fb=True)
    ball(WAIST, 'Gather', (0, .133, .859), (.567, .596, .415), dark, fb=True)
    lock(WAIST, 'Tail', (0, -.032, .87), (.148, -1.007, 1.046), .461, .329, hair, dark, fb=True)
    lock(WAIST, 'OuterTail', (-.111, -.047, .908), (-.185, -.924, 1.081), .246, .324, gloss, hair)
    lock(WAIST, 'LooseTail', (.08, -.069, .911), (.268, -.832, 1.095), .267, .311, hair, dark)
    for i in range(3):
        rod(WAIST, 'Ribbon', (0, -.12+.071*i, .875), (0, -.049+.071*i, .875),
            .258, 'F0E3D1' if i != 1 else 'BDB2AC', fb=True)


def _hyuga_face(hair):
    mouth()
    for stage in (0, 1):
        surface(f'Face{stage}')
        for s, _ in SIDES:
            eye(s, 'E7F4FF' if stage else 'D3C9DE', hair, style='byakugan', y=-.02)
            if stage:
                def vein(points, width):
                    line = [(s*x, y, -sqrt(.629**2-x*x)) for x, y in points]
                    stroke(HEAD, 'Vein', line, width, '996D68')

                vein([(.395, -.033), (.436, -.043), (.453, -.076), (.51, -.096),
                      (.543, -.173)], .014)
                vein([(.45, -.076), (.429, -.112), (.461, -.163), (.448, -.189)], .011)
                vein([(.412, .047), (.449, .057), (.474, .099), (.519, .112)], .014)
                vein([(.445, .051), (.484, .011), (.523, .028)], .011)
    surface(None)


def _tunic(ivory, seam, shade, obi, edge, skin):
    box(CHEST, 'CollarBack', (0, .8, .337), (1.509, .246, .431), shade)
    panel(CHEST, 'Neck', [(-.332, .816, -.534), (.332, .816, -.534), (0, .414, -.534)], skin)
    panel(CHEST, 'NeckShade', [(-.276, .814, -.54), (.276, .814, -.54), (0, .647, -.54)], 'CD947A')
    # Cross the right lapel over the inner fold. A sewn button and the
    # offset fastening distinguish the wrap even at game-camera distance.
    for s, _ in SIDES:
        box(CHEST, 'Collar', (s*.539, .826, 0), (.395, .166, 1.074), ivory, (0, 0, s*11), fb=True)
        box(CHEST, 'SideSeam', (s*.9, -.049, -.499), (.024, 1.418, .024), shade)
        panel(CHEST, 'Fold', [(s*.971, -.745, -.511), (s*.711, -.674, -.511),
                              (s*.477, -.433, -.511)], shade)
    box(CHEST, 'Lapel', (.192, .594, -.536), (.232, .745, .074), shade, (0, 0, -46), fb=True)
    box(CHEST, 'LapelTurn', (.189, .602, -.555), (.188, .747, .065), ivory, (0, 0, -46))
    box(CHEST, 'InnerSeam', (.255, -.362, -.524), (.022, .819, .017), seam)
    box(CHEST, 'InnerFold', (.515, -.402, -.527), (.025, .741, .022), shade)
    panel(CHEST, 'Overlap', [(-.554, .8, -.595), (-.253, .8, -.595),
                             (.974, -.341, -.595), (.974, -.701, -.595)], ivory)
    stroke(CHEST, 'Binding', [(-.524, .824, -.608), (.973, -.701, -.608)], .024, seam, fb=True)
    stroke(CHEST, 'LapelEdge', [(-.234, .82, -.607), (.974, -.341, -.607)], .024, shade)
    disk(CHEST, 'ClaspBase', (.151, .309, -.619), .087, .087, seam)
    disk(CHEST, 'Clasp', (.151, .309, -.624), .067, .067, 'C5A77B', fb=True)
    disk(CHEST, 'ClaspLight', (.172, .325, -.63), .026, .026, 'E9CD9F')
    box(WAIST, 'Obi', (0, 0, 0), (2.079, .46, 1.171), obi, fb=True)
    for y in (-.204, .204, -.017):
        box(WAIST, 'ObiSeam', (0, y, 0), (2.095, .025, 1.185), edge)
    box(WAIST, 'Pouch', (-.727, -.026, .646), (.575, .497, .301), '866555', fb=True)
    box(WAIST, 'Cover', (-.727, .038, .774), (.601, .261, .128), 'A07B64')
    box(WAIST, 'PouchStrap', (-.727, -.031, .836), (.106, .223, .043), edge)


def Neji():
    skin, dark, hair, gloss = 'F1C59D', '271F28', '413137', '5F4747'
    ivory, seam, shade = 'F4EAD9', '776661', 'CEC1B0'
    obi, edge, navy = '5E4945', '342B32', '25283B'
    tint(HEAD, skin)
    tint(CHEST, ivory)
    tint(WAIST, obi)
    band(navy)
    _hyuga_face(hair)
    _hyuga_hair(dark, hair, gloss)
    _tunic(ivory, seam, shade, obi, edge, skin)
    for s, side in SIDES:
        arm, thigh, shin = side+'LowerArm', side+'UpperLeg', side+'LowerLeg'
        tint(side+'UpperArm', ivory)
        tint(arm, ivory)
        tint(side+'Hand', skin)
        tint(thigh, edge)
        tint(shin, edge)
        box(arm, 'Cuff', (0, -.41, 0), (1.042, .132, 1.046), shade, fb=True)
        box(arm, 'Hem', (0, -.394, 0), (1.054, .085, 1.055), ivory)
        box(arm, 'Seam', (0, -.32, 0), (1.019, .015, 1.02), seam)
        panel(arm, 'Fold', [(s*.464, -.318, -.511), (s*.213, -.102, -.511),
                            (s*.301, -.27, -.511)], shade)
        box(thigh, 'Tunic', (.009*s, .115, 0), (.998, .808, 1.091), ivory, fb=True)
        box(thigh, 'TunicHem', (.009*s, -.245, 0), (.998, .028, 1.099), shade)
        panel(thigh, 'HalfApron', [(-s*.485, .488, -.562), (s*.499, .488, -.562),
                                   (s*.499, -.05, -.562), (-s*.287, -.05, -.562)], obi)
        panel(thigh, 'ApronSide', [(s*.516, .488, -.562), (s*.516, .488, .528),
                                   (s*.516, -.05, .528), (s*.516, -.05, -.562)], obi)
        box(thigh, 'ApronBack', (.011*s, .209, .549), (.997, .523, .028), obi)
        stroke(thigh, 'ApronTrim', [(-s*.485, .481, -.572), (-s*.287, -.05, -.572),
                                    (s*.497, -.05, -.572)], .028, edge)
        box(shin, 'LegWrap', (0, -.313, 0), (1.014, .363, 1.015), ivory, fb=True)
        for i in range(3):
            y = -.233-i*.084
            stroke(shin, 'Binding', [(-.5, y+s*.031, -.514), (.5, y-s*.031, -.514)], .014, seam)
            box(shin, 'BackTie', (0, y, .509), (1.014, .023, .017), shade)
    for y in (.126, -.083):
        box('RightUpperLeg', 'ThighWrap', (.013, y, 0), (1.009, .147, 1.154), ivory, fb=True)
    box('RightUpperLeg', 'Holster', (.557, .026, -.233), (.148, .551, .564), navy, fb=True)
    box('RightUpperLeg', 'HolsterFlap', (.622, .164, -.233), (.081, .223, .581), '444358')
    rod('RightUpperLeg', 'HolsterSnap', (.643, .126, -.22), (.684, .126, -.22), .047, 'BCB7B5')
    sandals(navy, skin)
