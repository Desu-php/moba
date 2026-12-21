"""Edo Nagato and unmasked Obito. Coordinates are relative to each R15 block."""
from math import cos, sin, sqrt, pi

import atelier
from atelier import *


HEAD, CHEST, WAIST = "Head", "UpperTorso", "LowerTorso"
INK, NAVY, LINEN = "191828", "29273D", "E6DBCB"
SIDES = [("Right", 1), ("Left", -1)]


def _cheek(name, path, width, color, fb=False):
    # Follow the round head, including the contour near the temples.
    stroke(HEAD, name, [(x, y, -sqrt(.616 ** 2 - x ** 2)) for x, y in path],
           width, color, fb=fb)


def _collar(outer, lit, inner, dip=.099):
    # A flared collar surrounds the jaw. The lower lip dips at centre front.
    n = 16
    def point(i, x, y, z):
        t = i*2*pi/n
        return x*sin(t), y-dip*max(0, cos(t)), -z*cos(t)

    rings = [(.73, .65, .56), (.8, .81, .72), (.902, 1.025, .815),
             (.902, 1.049, .815), (.835, 1.049, .768), (.64, .83, .59)]
    for i in range(n):
        color = outer if i in (0, 1, 7, 8, 13, 14, 15) else inner
        for r, fill in enumerate((inner, color, INK, lit, inner)):
            panel(CHEST, "StandingCollar",
                  [point(i, *rings[r]), point(i+1, *rings[r]),
                   point(i+1, *rings[r+1]), point(i, *rings[r+1])], fill)
    box(CHEST, "CollarBase", (0, .919-dip, 0), (1.02, .167, 1.126), inner, fb=True)
    for _, s in SIDES:
        box(CHEST, "NeckFacing", (.644*s, .898, 0), (.17, .236, .492), outer,
            rot=(0, 0, -s*11), fb=True)


def _cloak(side, s, color, shade, fold, trim, length):
    # Split the hem at the hips and mount each half to its respective thigh.
    thigh = side + "UpperLeg"
    tint(thigh, NAVY)
    def rim(flare):
        x, z = .516 + flare, .547 + flare
        return [(-.485+flare*1.5, -z), (.27 + flare, -z),
                (x-.06, -z+.018), (x, -z+.095), (x, z-.09),
                (x-.09, z), (-.48, z), (-.48, z-.06),
                (x-.06, z-.06), (x-.06, -z+.06), (-.485+flare*1.5, -z+.06)]
    def ring(y, f):
        return [(x*s, y, z) for x, z in rim(f)]
    base, border, hem = ring(.452, 0), ring(-length+.031, .085), ring(-length, .088)
    for a, b, colors in ((base, border, [color, color, fold, shade, shade, color]),
                         (border, hem, [])):
        for j in range(len(a)):
            k = (j+1) % len(a)
            panel(thigh, "Skirt", [a[j], a[k], b[k], b[j]],
                  colors[j] if j < len(colors) else INK)
    for j in range(4):
        k = len(hem)-j-1
        panel(thigh, "HemTurn", [hem[j], hem[j+1], hem[k-1], hem[k]], shade)
    panel(thigh, "HemTurn", hem[4:7], shade)
    # Slightly tilted plain inner layer is also the entire skirt at low detail.
    box(thigh, "Lining", (s*.032, (.44-length)*.5, 0),
        (.943, .425+length, 1.038), shade, rot=(0, 0, s*4), fb=True)
    panel(thigh, "Facing",
          [(-.481*s, .451, -.553), (-.411*s, .451, -.553),
           (-.28*s, -length+.015, -.642), (-.35*s, -length+.015, -.642)], trim)
    panel(thigh, "Crease", [(s*.297, .25, -.573), (.372*s, -length+.035, -.639),
                            (.265*s, -length+.035, -.639)], fold)
    panel(thigh, "Pleat", [(-s*.13, .35, .567), (-s*.18, -length+.035, .638),
                           (-s*.255, -length+.035, .638)], shade)
    shin = side + "LowerLeg"
    tint(shin, NAVY)
    box(shin, "Puttee", (0, -.145, 0), (1.02, .462, 1.02), "BFB3AE", fb=True)
    for i in range(3):
        y = .009-i*.165
        box(shin, "PutteeTurn", (0, y, 0), (1.027, .146, 1.027), LINEN)
        panel(shin, "LinenFold", [(-s*.502, y+.071, -.517), (s*.502, y+.071, -.517),
                                  (s*.502, y+.022, -.517)], "CFC2B4")


def _hood():
    # Folded point of the Edo cloak between the shoulder blades.
    for _, s in SIDES:
        rim = [(0, .776, .675), (s*.735, .78, .501), (s*.6, .235, .627),
               (0, -.298, .499)]
        for i in range(3):
            panel(CHEST, "Hood", [rim[i], rim[i+1], (0, .33, .766)],
                  ("481827", "963841", "7D2938")[i])
        panel(CHEST, "HoodEdge", [rim[1], rim[2], rim[3], (s*.49, .197, .69)], "AB4547")
        panel(CHEST, "HoodLining", [rim[1], rim[2], rim[3], (s*.6, .235, .497)], "481827")
        panel(CHEST, "HoodPleat", [(s*.558, .336, .65), (s*.386, .103, .684),
                                   (0, -.242, .597)], "612130")


def _shoulder(body, side, light, shade):
    # Carry the reflection over the block so the shoulder surface has depth.
    s = side
    panel(body, "ShoulderLight", [(-s*.42, .526, -.506), (s*.439, .526, -.506),
                                  (s*.454, .445, -.506)], light)
    panel(body, "ShoulderTurn", [(s*.506, .46, -.44), (s*.506, .532, -.44),
                                 (s*.506, .532, .418)], light)
    panel(body, "BackSeam", [(s*.452, .49, .507), (s*.452, -.32, .507),
                              (s*.368, -.118, .507)], shade)


def _red_hair():
    shadow, wine, red, gloss = "561528", "892236", "AB3041", "DD5957"
    # Faceted cap with an off-centre part, a short hairline over the left
    # eyebrow, longer locks at both temples, and a scalloped nape.
    ball(HEAD, "RedCrown", (0, .43, .04), (1.38, .76, 1.357), wine, fb=True)
    ball(HEAD, "BackFall", (0, .049, .382), (1.137, 1.094, .598), wine, fb=True)
    n = 24
    def strand(i):
        a = 2*pi*(i % n)/n
        x, z = sin(a), -cos(a)
        end = -.445 + .041*(i % 3)
        if abs(x) < .64 and z < 0:
            end = .303 - .119*max(0, x)
        d = .017 * ((i+1) % 3)
        return [(-.24+.105*x, .884, -.19+.029*z),
                (-.161+.465*x, .813, -.095+.49*z),
                (-.052+(.699+d)*x, .564, .01+(.688+d)*z),
                ((.787+d)*x, .195-.231*x if z < -.65 else .199, .018+(.736+d)*z),
                ((.705+d)*x, end, .025+(.681+d)*z)]
    for i in range(n):
        a, b = strand(i), strand(i+1)
        panel(HEAD, "Parting", [a[0], b[0], (-.24, .888, -.19)], wine)
        hue = (red, "922438", "AC3342", "992A40")[i%4]
        for j in range(4):
            panel(HEAD, "Silk", [a[j], b[j], b[j+1], a[j+1]], hue)
        if i in (3, 4, 8, 12, 14, 17, 19, 22):
            # Mirrored edges of each reflected streak sit on the crown facet.
            def reflect(first, last, ratio):
                x, y, z = [c+(d-c)*ratio for c, d in zip(first, last)]
                return x*1.008, y+.005, z*1.008
            panel(HEAD, "Satin", [reflect(a[1], a[2], .46),
                                  reflect(a[2], b[2], .47),
                                  reflect(a[2], a[3], .205)], "C7444E")
        if 2 <= i < n-2:
            tip = (a[-1][0]*.8+b[-1][0]*.03, min(a[-1][1], b[-1][1])-.199,
                   a[-1][2]*.8+b[-1][2]*.03)
            panel(HEAD, "Ends", [a[-1], b[-1], tip], hue if i%3 else shadow)
    # Wide bang sweeping from the parting across the right eye.
    for i, (root, tip, width, depth, hue) in enumerate([
            ((-.215, .594, -.48), (.118, .102, -.755), .348, .32, red),
            ((-.066, .544, -.57), (.309, -.294, -.736), .48, .35, wine),
            ((.121, .471, -.587), (.4, -.264, -.647), .445, .394, red),
            ((.406, .452, -.485), (.567, -.393, -.441), .379, .32, wine),
            ((.58, .307, -.357), (.625, -.487, -.287), .302, .312, red),
            ((-.432, .538, -.439), (-.581, -.465, -.386), .303, .319, wine),
            ((-.572, .414, -.361), (-.671, -.49, -.21), .331, .302, red)]):
        lock(HEAD, "Fringe", root, tip, width, depth, hue, shadow, fb=i != 0)
    # Outer lock lies across the lip, keeping the profile continuous at the neck.
    lock(HEAD, "FallingLock", (.554, .413, -.649), (.593, -.811, -.772),
         .337, .241, wine, shadow, fb=True)
    lock(HEAD, "TempleGlint", (.687, .365, -.625), (.709, -.611, -.741),
         .173, .198, red, shadow)
    panel(HEAD, "PartingArc", [(-.289, .676, -.54), (.067, .381, -.761),
                               (.198, -.145, -.773), (-.218, .306, -.738)], red)
    panel(HEAD, "StrayFringe", [(-.336, .422, -.682), (-.142, .456, -.748),
                                 (-.168, .155, -.758)], "8F2034")
    panel(HEAD, "TempleFringe", [(-.38, .52, -.639), (-.282, .47, -.717),
                                  (-.322, .234, -.705)], "C03D4A")
    panel(HEAD, "LowerFringe", [(.185, .418, -.779), (.46, .351, -.776),
                                 (.331, -.385, -.754)], wine)
    panel(HEAD, "FringeSheen", [(.132, .539, -.707), (.254, .336, -.792),
                               (.288, .226, -.791), (.243, .312, -.788)], gloss)
    for _, s in SIDES:
        lock(HEAD, "Temple", (s*.672, .284, -.205), (s*.69, -.499, -.11),
             .28, .286, wine, shadow, fb=True)


def _war_eye(side, iris, brow, style, height, y):
    # Keep the same eye symbols as the roster while tapering the outer canthus.
    key = atelier._active or HEAD
    start = len(atelier._parts.get(key, []))
    eye(side, iris, brow, style=style, y=y)
    for layer in atelier._parts[key][start:]:
        for v in layer.data.vertices:
            x = -v.co.x * side - .266
            h = v.co.z - y
            if layer.name.startswith("Brow"):
                v.co.z = y + h * .71 + x * .055
            else:
                v.co.z = y + h * height + max(0, x-.05) * .135


def Nagato():
    skin, robe, shade, bright = "E4C7AC", "752634", "4B1928", "973746"
    tint(HEAD, skin)
    _red_hair()
    for _, s in SIDES:
        _war_eye(s, "B79BD9", "642637", "rinnegan", .91, -.025)
    mouth()
    _cheek("EdoCrack", [(-.509, -.088), (-.445, -.177), (-.375, -.209),
                        (-.397, -.304), (-.305, -.372)], .021, "592D39", fb=True)
    _cheek("EdoFissure", [(-.391, -.283), (-.308, -.324), (-.268, -.318)], .013, "743840")
    _cheek("EdoChin", [(.326, -.416), (.26, -.384), (.208, -.42), (.149, -.39)], .015, "743840")
    _cheek("Hollow", [(-.101, -.147), (-.277, -.194), (-.39, -.125)], .024, "A47269")
    _cheek("RimLight", [(-.11, -.178), (-.25, -.208), (-.324, -.201)], .018, "F3DBC5")

    tint(CHEST, robe)
    tint(WAIST, robe)
    _collar(robe, bright, shade, dip=.171)
    _hood()
    for segment, height in ((CHEST, 1.6), (WAIST, .4)):
        box(segment, "Seam", (0, 0, -.507), (.125, height, .028), shade)
        box(segment, "Binding", (0, 0, -.527), (.051, height, .021), "BAA397", fb=True)
    for side, s in SIDES:
        _cloak(side, s, robe, shade, "682331", "BAA397", .672)
        upper, lower = side+"UpperArm", side+"LowerArm"
        tint(upper, robe)
        tint(lower, robe)
        tint(side+"Hand", skin)
        panel(CHEST, "SideDart", [(s*.98, .56, -.512), (s*.976, -.797, -.512),
                                  (s*.862, -.797, -.512)], "63202D")
        panel(CHEST, "Drape", [(s*.096, .701, -.511), (s*.65, .584, -.511),
                               (s*.236, .579, -.511)], "672031")
        panel(CHEST, "DrapeLight", [(s*.132, .679, -.513), (s*.486, .612, -.513),
                                    (s*.196, .634, -.513)], bright)
        _shoulder(upper, s, bright, shade)
        box(lower, "Cuff", (0, -.353, 0), (1.053, .352, 1.053), shade, fb=True)
        box(lower, "CuffFold", (0, -.357, 0), (1.067, .295, 1.067), robe)
        box(lower, "CuffPiping", (0, -.493, 0), (1.073, .023, 1.073), bright)
        panel(lower, "BellSleeve", [(s*.428, .195, -.512), (s*.486, -.197, -.532),
                                    (s*.23, -.197, -.532)], "64212A")
    sandals(NAVY, skin)


def _short_hair():
    dark, coal, indigo, gloss = "101425", "212439", "313952", "5A627C"
    ball(HEAD, "Crop", (0, .412, .036), (1.515, .916, 1.418), coal, fb=True)
    ball(HEAD, "Nape", (0, .061, .4), (1.292, .848, .591), dark, fb=True)
    # Two offset runs of spikes. Shorter on the brow, swept upward at the crown.
    for i in range(13):
        a = (i+.14) * 2*pi/13
        x, z = sin(a), -cos(a)
        root = (.409*x, .593, .396*z)
        tip = (.933*x+.126, .79+.21*abs(z)+.107*(i%2), .971*z+.117)
        lock(HEAD, "Crown", root, tip, .391, .401,
             (coal, indigo, coal)[i%3], dark, fb=i in (0, 2, 4, 7, 9, 11))
    for i in range(13):
        a = (i+.65) * 2*pi/13
        x, z = sin(a), -cos(a)
        root = (.512*x, .382, .523*z)
        tip = (.972*x+.081, .48+.109*(i%2)+.145*z, .794*z+.117)
        lock(HEAD, "SideSpike", root, tip, .346, .336,
             (dark, coal, indigo)[i%3], dark, fb=i in (3, 9))
    for _, s in SIDES:
        lock(HEAD, "Sideburn", (.564*s, .353, -.217), (.635*s, -.241, -.122),
             .225, .35, coal, dark, fb=True)
        lock(HEAD, "Temple", (.56*s, .421, -.334), (.751*s, -.026, -.213),
             .349, .306, coal, dark)
        lock(HEAD, "BehindEar", (.543*s, .221, .216), (.778*s, -.051, .36),
             .31, .288, dark, coal)
        lock(HEAD, "NapeTuft", (.291*s, .129, .531), (.518*s, -.397, .579),
             .32, .27, dark, coal)
    for i in range(-3, 4):
        x = .173*i
        z = -sqrt(.714**2-x*x)
        root = (x-.047, .504+.035*(i%2), z+.127)
        tip = (x+.098, .147+.082*(i%2), z-.002)
        lock(HEAD, "JaggedBangs", root, tip, .267, .293,
             (indigo, coal, dark)[i%3], dark, fb=i in (-2, 0, 2))
        if i in (-2, -1, 0, 2):
            panel(HEAD, "BrokenHighlight", [(x-.093, .474, z-.015), (x-.034, .45, z-.027),
                                            (x+.031, .37, z-.036)], gloss)


def _scarred_face():
    for i, style in enumerate(("normal", "sharingan", "mangekyo", "mangekyo")):
        surface("Face"+str(i))
        _war_eye(1, "766261" if i == 0 else "EF223B", INK, style, .68 if not i else .82, -.06)
        _war_eye(-1, "C5A2FD" if i == 3 else "786394", INK,
                 "rinnegan", .82 if i == 3 else .68, -.06)
    surface(None)
    mouth()
    # The folds fan out across Obito's right cheek, leaving the eye unobstructed.
    cuts = [
        [(.513, .161), (.423, .142), (.331, .121), (.204, .119)],
        [(.512, .047), (.431, .069), (.305, .073), (.142, .035)],
        [(.531, -.015), (.457, -.138), (.348, -.161), (.238, -.16), (.117, -.126)],
        [(.527, -.098), (.448, -.176), (.319, -.212), (.171, -.202), (.054, -.152)],
        [(.49, -.198), (.387, -.256), (.234, -.272), (.117, -.242)],
        [(.447, -.257), (.341, -.328), (.194, -.399)],
        [(.354, -.231), (.205, -.321), (.111, -.437)],
        [(.207, -.241), (.125, -.275), (.091, -.398)],
        [(.115, .071), (.087, -.078), (.048, -.147), (.064, -.215)]]
    for i, points in enumerate(cuts):
        _cheek("Scar", points, .011, "A0685B", fb=i == 2)
        _cheek("Flank", [(x, y-.013) for x, y in points], .009, "FFD9BD")
    _cheek("LowerLid", [(-.132, -.123), (-.219, -.149), (-.347, -.135)], .013, "BE826B")


def _crest():
    # Inlaid fan on the back. The stem joins its white lower half.
    box(CHEST, "StemOutline", (0, -.208, .526), (.144, .46, .029), INK)
    box(CHEST, "FanStem", (0, -.217, .543), (.106, .386, .021), LINEN, fb=True)
    ball(CHEST, "CrestOutline", (0, .166, .501), (.836, .836, .059), INK)
    ball(CHEST, "Roundel", (0, .166, .521), (.78, .779, .071), "C03548", fb=True)
    for i in range(20):
        a, b = i*2*pi/20, (i+1)*2*pi/20
        panel(CHEST, "Enamel", [(0, .167, .565),
                               (.383*cos(a), .167+.383*sin(a), .565),
                               (.383*cos(b), .167+.383*sin(b), .565)],
              "D13E47" if i < 10 else "F7E8CC")
    box(CHEST, "Divider", (0, .159, .571), (.786, .041, .016), INK)


def _belt():
    tint(WAIST, "36304B")
    for s in (-1, 1):
        box(WAIST, "LinenBelt", (0, s*.114, 0), (2.018, .162, 1.075), LINEN, fb=True)
        box(WAIST, "LeatherEdge", (0, s*.184, 0), (2.024, .025, 1.082), "B9A499")
        box(WAIST, "KeeperEdge", (s*.221, 0, -.55), (.145, .265, .046), INK)
        box(WAIST, "Keeper", (s*.221, 0, -.573), (.12, .237, .034), "BFB6B5")
        box(WAIST, "Gleam", (s*.221, .069, -.597), (.099, .079, .014), "E4DDD6")
    box(WAIST, "ClaspEdge", (0, 0, -.572), (.323, .248, .064), "383749")
    box(WAIST, "Clasp", (0, 0, -.599), (.266, .216, .055), "ABAAA9", fb=True)
    disk(WAIST, "StudSocket", (0, 0, -.634), .086, .086, "4B465A")
    disk(WAIST, "Stud", (0, 0, -.642), .066, .066, "D1CACA")
    disk(WAIST, "Catchlight", (.019, .026, -.649), .031, .023, "F8F3E8")


def _torn_sleeve(robe, shade):
    # Wrap the jagged cloth edge around all four faces of the pale forearm.
    arm = "RightLowerArm"
    tint(arm, "EBCDB6")
    box(arm, "Sleeve", (0, .161, 0), (1.012, .495, 1.012), robe, fb=True)
    for f in range(4):
        def face(x, y, d=.517):
            return ((x, y, -d), (d, y, x), (-x, y, d), (-d, y, -x))[f]
        for j, depth in enumerate((-.238, -.183, -.26, -.226)):
            start = -.516+.258*j
            tip = start+.118+.038*(j%2)
            panel(arm, "RaggedEdge", [face(start, -.082), face(tip, depth),
                                      face(start+.258, -.082)], shade)
            panel(arm, "TornCloth", [face(start+.021, -.083, .521),
                                     face(tip, depth+.035, .521),
                                     face(start+.239, -.083, .521)], robe)


def Obito():
    skin, robe, shade, lit = "EBC09F", "463E5D", "312C4A", "645B7C"
    tint(HEAD, skin)
    _short_hair()
    _scarred_face()
    tint(CHEST, robe)
    _collar(robe, lit, shade)
    _crest()
    _belt()
    _torn_sleeve(robe, shade)
    stroke(CHEST, "Placket", [(.002, .551, -.507), (-.268, -.791, -.507)], .023, shade)
    for side, s in SIDES:
        _cloak(side, s, robe, shade, "3B3551", "F1DBB7", .582)
        arm = side+"UpperArm"
        tint(arm, robe)
        tint(side+"Hand", INK)
        box(side+"Hand", "GloveHem", (0, .11, 0), (1.019, .087, 1.02), "242336")
        _shoulder(arm, s, lit, shade)
        panel(CHEST, "SideDart", [(s*.97, .4, -.51), (s*.97, -.79, -.51),
                                  (s*.817, -.79, -.51)], "3A3350")
    tint("LeftLowerArm", robe)
    box("LeftLowerArm", "Cuff", (0, -.467, 0), (1.043, .142, 1.043), shade, fb=True)
    box("LeftLowerArm", "CuffEdge", (0, -.41, 0), (1.046, .026, 1.046), lit)
    sandals(NAVY, skin)
