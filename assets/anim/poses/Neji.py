"""Gentle Fist. Frames at 30 Hz, contacts retimed by NejiMotion to the server clock."""
from math import cos, radians

TAKES = {}


def take(name, *keys):
    TAKES[name] = (keys[-1][0] / 30, [(frame / 30, pose) for frame, pose in keys])


def arm(sign, shoulder, elbow, wrist, roll=0):
    side = 'Right' if sign == 1 else 'Left'
    x, y, z = shoulder
    return {side+'Shoulder': (x, sign*y, sign*z), side+'Elbow': (elbow, 0, 0),
            side+'Wrist': (wrist, sign*roll, 0)}


def base(knee, spread, lean, yaw, tilt=0, lead=0):
    # Equal support height, opposite foot offsets, counter-rotate the gaze.
    bend = knee / 2
    height = 1.8 * cos(radians(bend)) * cos(radians(lead)) * cos(radians(spread))
    pose = {'rootY': height - 1.8, 'Waist': (-lean, yaw, tilt),
            'Neck': (.76*lean, -.86*yaw, -.75*tilt)}
    for side, s in [('Right', 1), ('Left', -1)]:
        pose[side+'Hip'] = (bend + s*lead, 0, s*spread)
        pose[side+'Knee'] = (-knee, 0, 0)
        pose[side+'Ankle'] = (bend - s*lead, 0, -s*spread)
    return pose


def pair(shoulder, elbow, wrist, roll=0):
    return arm(1, shoulder, elbow, wrist, roll) | arm(-1, shoulder, elbow, wrist, roll)


ready = base(24, 9, 6, -19, 0, -9) | arm(-1, (42, 0, 7), 53, 42) | arm(1, (1, 25, 17), 91, 22)
seal = pair((54, 43, -34), 83, 17, -9)
take('NejiEye', (0, {}), (4, base(34, 10, 14, -6) | seal),
     (6, base(28, 10, 4, 0) | pair((57, 45, -34), 83, 19)),
     (9, base(25, 10, 3, 0) | seal), (14, {}))

# Mirror the original E12 lead hand. The other palm guards the ribs.
def palm(s, level, power=1):
    return (base(40+8*power, 13, 9+6*power, s*(22+9*power), -s*4, -12)
            | arm(s, (83+level, 0, 4), 9, 43, -8)
            | arm(-s, (-16, 33, 18), 94, 24, -12))


coil = base(57, 13, 7, 27, 6, -12) | arm(-1, (-19, 34, 19), 101, 28) | arm(1, (50, 0, 12), 43, 38)
take('NejiPalm', (0, {}), (3, ready), (6, coil), (9, base(63, 14, 10, 18, 4, -12) | arm(-1, (5, 19, 15), 75, 35)
     | arm(1, (33, 0, 13), 52, 40)), (12, palm(-1, 3)), (13, palm(-1, 1, .95)),
     (14, base(42, 13, 10, -23, -2, -12) | arm(-1, (67, 0, 4), 24, 39) | arm(1, (0, 32, 12), 82, 25)))
take('NejiTwin', (0, {}), (5, base(49, 14, 12, -9) | seal),
     (9, base(68, 14, -4, 0) | pair((-22, 34, 18), 110, 27)),
     (12, base(54, 14, 19, 0) | pair((88, 0, -17), 7, 48)),
     (13, base(51, 14, 17, 0) | pair((87, 0, -16), 9, 45)),
     (14, base(46, 14, 13, 0) | pair((70, 0, -14), 24, 38)))

# Kaiten keeps the pivot in code. The shoulders exchange height on opposite half turns.
def sweep(s):
    return (base(32+4*s, 7, 6, -5, s*5, -7)
            | arm(1, (-8, 8, 92+12*s), 17, 32, -23)
            | arm(-1, (-19, -4, 86-12*s), 22, 36, -17))


take('NejiSpin', (0, {}), (2, base(55, 10, 18, -28) | pair((43, 16, -20), 83, 26)),
     (5, sweep(1)), (10, sweep(-1)), (15, sweep(1)))
take('NejiBurst', (0, {}), (2, base(62, 13, 23, 0) | seal),
     (5, base(39, 15, -8, 0) | pair((24, 0, 108), 11, 42)),
     (8, base(35, 15, -3, 0) | pair((12, 0, 93), 14, 37)),
     (15, base(43, 14, 5, -8) | pair((14, 0, 73), 24, 33)), (21, {}))

# Continuous two-level barrage. The first contact is immediate, the next
# arm chambers while the leading hand is still extended.
high = palm(1, 10, .7)
take('Neji64', (0, high), (4, palm(-1, -12, .6)), (8, palm(1, -8, .5)),
     (12, palm(-1, 6, 1.2)), (16, high))

# Low diagonal Eight Trigrams stance between server-confirmed field hits.
def guard(breath):
    return (base(64+4*breath, 16, 24, -39, -10, -14)
            | arm(-1, (23+4*breath, 0, 36), 12, 32)
            | arm(1, (-47, -8, 119+5*breath), 14, 36))


take('NejiGuard', (0, {}), (6, guard(0)), (15, guard(1)), (24, guard(0)))
take('Neji128', (0, palm(-1, 7, 1.25)), (2, palm(-1, 3)), (6, guard(0)),
     (9, palm(1, -5, 1.25)), (11, palm(1, -8)), (15, guard(0)), (18, palm(-1, 7, 1.25)))
