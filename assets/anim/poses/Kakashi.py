# Kakashi ability poses. See ../build.py for the format.
# Four beats: prepare, fast release, readable hold, soft recovery.
from body import body, L, R


def both(joint, x, y=0, z=0):
    """A symmetric pair: Y and Z are given for the right side and mirrored."""
    return {'Right' + joint: (x, y, z), 'Left' + joint: (x, -y, -z)}


SEAL = {'Waist': (-6, 0, 0), 'Neck': (4, 0, 0), **both('Shoulder', 55, 4, -27), **both('Elbow', 86),
        **both('Wrist', 8, 0, -10)}
WINDUP = {'rootY': .1, 'Waist': (8, 0, 0), 'Neck': (-4, 0, 0), **both('Shoulder', 100, 4, -12), **both('Elbow', 40),
          **both('Hip', 6), **both('Knee', -10), **both('Ankle', 4)}


def slam(depth, breath=0):
    """Palms pressed into the ground in a deep crouch, left leg leading."""
    return {
        'rootY': -.98 * depth - breath * .03,
        'Waist': (-64 * depth - breath, 0, 0), 'Neck': (30 * depth + breath, 0, 0),
        'LeftShoulder': (52, -4, 8), 'RightShoulder': (52, 4, -8), **both('Elbow', 4), **both('Wrist', 30),
        'LeftHip': (82 * depth, 0, -6), 'LeftKnee': (-128 * depth, 0, 0), 'LeftAnkle': (46 * depth, 0, 0),
        'RightHip': (70 * depth, 0, 8), 'RightKnee': (-112 * depth, 0, 0), 'RightAnkle': (42 * depth, 0, 0),
    }


# Water wall: seal, a deep breath back, then lean in and blow the water out.
INHALE = {'rootY': .04, 'Waist': (16, 0, 0), 'Neck': (14, 0, 0), **both('Shoulder', 48, 4, -27), **both('Elbow', 92),
          **both('Wrist', 8, 0, -10),
          'LeftHip': (8, 0, -7), 'LeftKnee': (-10, 0, 0), 'RightHip': (-6, 0, 8), 'RightKnee': (-6, 0, 0)}


def blow(breath=0):
    """Hands keep the seal under the chin, head pushed forward, wide braced stance."""
    return {'rootY': -.3, 'Waist': (-20 + breath, 0, 0), 'Neck': (6, 0, 0), **both('Shoulder', 62 - breath, 4, -27),
            **both('Elbow', 98), **both('Wrist', 8, 0, -10),
            'LeftHip': (38, 0, -10), 'LeftKnee': (-46, 0, 0), 'LeftAnkle': (8, 0, 0),
            'RightHip': (-20, 0, 12), 'RightKnee': (-18, 0, 0), 'RightAnkle': (36, 0, 0)}


# Lightning clone: seal, cross the arms tight, then tear them apart as the copy splits off.
CROSS = {'rootY': -.12, 'Waist': (-10, 0, 0), 'Neck': (8, 0, 0), **both('Shoulder', 62, 8, -46), **both('Elbow', 74),
         **both('Hip', 14, 0, 5), **both('Knee', -22), **both('Ankle', 8)}


def split(breath=0):
    """Arms flung wide and low, chest open, feet planted apart."""
    return {'rootY': -.34, 'Waist': (6 + breath, 0, 0), 'Neck': (-6, 0, 0), **both('Shoulder', -12, 0, 62 + breath),
            **both('Elbow', 22), **both('Wrist', -16),
            **both('Hip', 26, 0, 16), **both('Knee', -46), **both('Ankle', 20, 0, -14)}


def arms(right, right_elbow, left, left_elbow):
    """Each arm as (forward, outward) shoulder degrees; outward is mirrored for the left."""
    return {'RightShoulder': (right[0], 0, right[1]), 'RightElbow': (right_elbow, 0, 0),
            'LeftShoulder': (left[0], 0, -left[1]), 'LeftElbow': (left_elbow, 0, 0)}


def legs(left, right):
    """Each leg as (hip forward, knee, ankle, hip outward)."""
    pose = {}
    for side, sign, (hip, knee, ankle, out) in (('Left', -1, left), ('Right', 1, right)):
        pose[side + 'Hip'] = (hip, 0, sign * out)
        pose[side + 'Knee'] = (knee, 0, 0)
        pose[side + 'Ankle'] = (ankle, 0, -sign * out * .6)
    return pose


def pose(waist=(0, 0, 0), neck=(0, 0, 0), y=0, **parts):
    result = {'Waist': waist, 'Neck': neck, 'rootY': y}
    for value in parts.values():
        result.update(value)
    return result


LOW = legs((45, -72, 27, 10), (-6, -46, 52, 14))
LUNGE = legs((58, -68, 10, 8), (-34, -20, 40, 10))


def raiden_brace(breath):
    """Paired lightning cable windup."""
    return pose((-30 + breath, -22, 0), (22, 18, 0), -.46, a=arms((16 + breath, 20), 12, (42, -40), 62), l=LOW)


# The client reflects the whole take for Sasuke. The free palm crosses to
# the wrist during the charge, then releases it as the elbow pulls back.
GATHER = body(20, 17, -5, -2, -8) | R(79, -42, 13, -16, 11) | L(72, -41, 47, -8, 32)
BRACE = body(35, 35, -15, -4, -9) | R(63, -47, 10, -18, 9) | L(85, -45, 41, -9, 38)
PRESS = body(39, 40, -16, -5, -4) | R(60, -48, 8, -14, 9) | L(80, -45, 40, -8, 38)


def raikiri_hold(breath):
    """Low loaded palm clear of the thigh, lead forearm raised for balance."""
    return (body(27 + breath * .5, 24 + breath, -24, -4, 4)
            | R(24 - breath, 11, 13, -12, 4) | L(25 + breath, -8, 85, -6, 22))


def raikiri_carry(step):
    """Only the upper body is sampled over the shared running stride."""
    return (body(0, 36 + step, -30 + 2 * step, -3, 7)
            | R(-34 + step * 3, 17, 14, -8, 2) | L(45 - step * 8, -6, 88 + step * 6, -5, 16))


RAIKIRI_BACK = body(34, 32, -38, -4, 6) | R(-30, 15, 21, -10, 2) | L(50, -8, 75, -6, 18)
RAIKIRI_HIT = body(31, 24, 30, 3, 5) | R(109, -5, 4, 0, 12) | L(-36, 20, 28, -6)
FOLLOW = body(33, 28, 32, 4, 6) | R(111, -5, 6, -2, 12) | L(-42, 18, 26, -6)
WOLF_BACK = pose((-6, -26, 0), (4, 20, 0), -.2, a=arms((20, 8), 105, (48, -30), 55),
                 l=legs((22, -32, 10, 8), (-8, -22, 30, 10)))
WOLF_THROW = pose((-22, 18, 0), (14, -14, 0), -.42, a=arms((78, -6), 8, (40, -36), 62),
                  l=legs((44, -54, 10, 9), (-24, -20, 38, 10)))


def raiden_run(leg, breath):
    """Sprinting with the cable hand held out to the side."""
    front, back = (52, -30, -10, 5), (-30, -70, 46, 5)
    return pose((-30, -12, 0), (24, 10, 0), -.22 + breath, a=arms((24, 62), 14, (-46, 22), 28),
                l=legs(front, back) if leg else legs(back, front))


KUNAI_BACK = pose((8, -34, 0), (-4, 28, 0), -.08, a=arms((150, 30), 108, (72, -10), 18),
                  l=legs((24, -20, -4, 7), (-14, -10, 24, 9)))
KUNAI_THROW = pose((-20, 28, 0), (12, -22, 0), -.24, a=arms((76, -10), 6, (-18, 20), 46),
                   l=legs((36, -40, 4, 7), (-22, -14, 34, 9)))
SUNK = pose((-44, 0, 0), (24, 0, 0), -1.05, a=arms((34, 26), 66, (34, 26), 66),
            l=legs((84, -128, 44, 8), (72, -118, 46, 10)))
BURST = pose((10, 0, 0), (-12, 0, 0), .16, a=arms((150, 34), 18, (150, 34), 18),
             l=legs((10, -14, 4, 8), (-6, -8, 14, 8)))
BITE = pose((-10, 0, 0), (-14, 0, 0), 0, a=arms((66, -34), 122, (30, 10), 40))
SUMMON = pose((-56, 10, 0), (30, -8, 0), -.9, a=arms((58, -2), 8, (20, 40), 70),
              l=legs((78, -124, 46, 9), (60, -112, 50, 12)))
KNEEL = pose((-34, 8, 0), (20, -6, 0), -.66, a=arms((52, 4), 14, (24, 20), 58),
             l=legs((66, -96, 30, 8), (8, -94, 76, 8)))
BAND = pose((-4, -8, 0), (-8, -12, 0), 0, a=arms((8, 14), 18, (108, -30), 122))
BAND_UP = pose((-2, -12, 0), (6, -16, 0), 0, a=arms((6, 18), 16, (146, -6), 92))
EYE_BOW = pose((-24, -10, 0), (-20, -10, 0), -.3, a=arms((10, 30), 46, (100, -34), 126),
               l=legs((24, -36, 12, 12), (10, -30, 20, 14)))
EYE_RISE = pose((6, -6, 0), (8, -10, 0), -.14, a=arms((-6, 36), 30, (92, -18), 128),
                l=legs((16, -20, 4, 13), (-4, -14, 18, 15)))
STARE = pose((-12, 6, 0), (6, -6, -8), -.1, a=arms((58, -28), 104, (8, 12), 24),
             l=legs((18, -22, 4, 7), (-10, -10, 20, 8)))


def kamui(breath):
    """One hand over the eye, the other braced at the chest, wide strained stance."""
    return pose((-14 + breath, 8, 0), (10, -10, -8), -.36, a=arms((56 - breath, -30), 94, (102, -34), 124),
                l=legs((34, -46, 12, 15), (-12, -30, 40, 17)))


TAKES = {
    'RaikiriCharge': (.8, [(0, {}), (.16, GATHER), (.33, BRACE), (.57, PRESS), (.8, raikiri_hold(0))]),
    'RaikiriHold': (1.0, [(0, raikiri_hold(0)), (.4, raikiri_hold(2)), (.8, raikiri_hold(-1)), (1.0, raikiri_hold(0))]),
    'RaikiriCarry': (1.0, [(0, raikiri_carry(0)), (.25, raikiri_carry(1)), (.75, raikiri_carry(-1)), (1.0, raikiri_carry(0))]),
    # Drive ends at the server's melee contact. The impact starts there, without a second windup.
    'RaikiriDrive': (.3, [(0, raikiri_hold(0)), (.1, RAIKIRI_BACK), (.3, RAIKIRI_HIT)]),
    'RaikiriStrike': (.52, [(0, RAIKIRI_HIT), (.1, FOLLOW), (.22, RAIKIRI_HIT), (.52, {})]),
    'KakashiWolf': (.76, [(0, {}), (.09, SEAL), (.2, WOLF_BACK), (.3, WOLF_THROW), (.52, WOLF_THROW), (.76, {})]),
    'KakashiRaiden': (3.0, [(0, {}), (.16, SEAL), (.34, raiden_brace(0)), (.48, raiden_brace(3))]
                      + [(round(.62 + n * .18, 2), raiden_run(n % 2 == 0, .06 if n % 2 else 0)) for n in range(12)]
                      + [(3.0, {})]),
    'KakashiKunai': (.46, [(0, {}), (.11, KUNAI_BACK), (.19, KUNAI_THROW), (.3, KUNAI_THROW), (.46, {})]),
    'KakashiDive': (.40, [(0, {}), (.09, SEAL), (.3, SUNK), (.40, SUNK)]),
    'KakashiEmerge': (.56, [(0, SUNK), (.14, BURST), (.3, BURST), (.56, {})]),
    'KakashiNinken': (.83, [(0, {}), (.1, SEAL), (.24, BITE), (.36, SUMMON), (.66, SUMMON), (.83, {})]),
    'KakashiPakkun': (.70, [(0, {}), (.09, SEAL), (.18, BITE), (.29, KNEEL), (.52, KNEEL), (.70, {})]),
    'KakashiSharingan': (.56, [(0, {}), (.12, BAND), (.22, BAND_UP), (.36, BAND_UP), (.56, {})]),
    'KakashiMangekyo': (.72, [(0, {}), (.12, EYE_BOW), (.3, EYE_BOW), (.4, EYE_RISE), (.56, EYE_RISE), (.72, {})]),
    'KakashiGenjutsu': (.8, [(0, {}), (.1, SEAL), (.22, STARE), (.6, STARE), (.8, {})]),
    'KakashiKamui': (1.5, [(0, {}), (.1, SEAL), (.24, kamui(0))]
                     + [(round(.36 + n * .12, 2), kamui(2.5 if n % 2 else -1.5)) for n in range(8)]
                     + [(1.5, {})]),
    'KakashiClone': (.55, [
        (0, {}), (.07, SEAL), (.13, CROSS), (.2, split()), (.34, split(3)), (.55, {}),
    ]),
    'KakashiEarthWall': (.75, [
        (0, {}), (.09, SEAL), (.13, WINDUP), (.18, slam(1)), (.35, slam(1, 2)), (.5, slam(1)), (.75, {}),
    ]),
    'KakashiWaterWall': (1.05, [
        (0, {}), (.08, SEAL), (.16, INHALE), (.24, blow()), (.46, blow(3)), (.62, blow(-2)), (.78, blow(1)), (1.05, {}),
    ]),
}
