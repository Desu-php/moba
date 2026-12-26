"""Naruto: Rasengan family, carried spheres, sage and clone seals.

Helpers are shared with Kakashi.py. Waist +y turns left.
"""
from pathlib import Path
from runpy import run_path

_shared = run_path(str(Path(__file__).with_name('Kakashi.py')))
arms, legs, pose, SEAL = (_shared[name] for name in ('arms', 'legs', 'pose', 'SEAL'))

BRACE = legs((24, -34, 10, 8), (-14, -22, 34, 10))
LUNGE = legs((56, -66, 10, 8), (-34, -18, 40, 10))
WIDE = legs((34, -48, 14, 14), (-14, -32, 42, 16))
CROUCH = legs((30, -46, 16, 10), (4, -38, 34, 12))


def loop(seconds, first, second):
    """A two-beat living hold that ends where it starts."""
    return (seconds, [(0, first), (seconds * .25, second), (seconds * .5, first),
                      (seconds * .75, second), (seconds, first)])


def gather(stir):
    """Ball held by the right hip side while the other hand shapes it."""
    return pose((-10, -20, 0), (10, 16, 0), -.3, a=arms((40, -10), 72, (68 + stir * 12, -40 + stir * 10), 84 - stir * 14),
                l=CROUCH)


def helper(beat):
    return pose((-22, 14, 0), (14, -10, 0), -.34, a=arms((64 + beat * 10, -34), 66, (72 - beat * 10, -34), 58), l=CROUCH)


def odama_gather(grow):
    """Both hands move apart as the sphere swells."""
    return pose((-10 - grow * 4, -16 - grow * 8, 0), (8, 14, 0), -.3 - grow * .1,
                a=arms((40 + grow * 30, -12 + grow * 24), 72 - grow * 46, (66 + grow * 8, -26 + grow * 22), 82 - grow * 46),
                l=WIDE if grow > .5 else CROUCH)


def shuriken_gather(lift, stir):
    """The blade is raised over the right shoulder."""
    return pose((-4, -18, 0), (-4 - lift * 8, 14, 0), -.22,
                a=arms((40 + lift * 116, -8 + lift * 26), 72 - lift * 60, (54 + stir * 8, -34), 78), l=WIDE)


def ren_gather(lift, stir):
    """Twin blades: both arms raised wide."""
    return pose((8 * lift, 0, 0), (-10 * lift, 0, 0), -.24,
                a=arms((50 + lift * 92, 20 + lift * 34 + stir), 40 - lift * 26, (50 + lift * 92, 20 + lift * 34 - stir), 40 - lift * 26),
                l=WIDE)


WIND_BACK = pose((-12, -34, 0), (8, 28, 0), -.3, a=arms((-26, 18), 74, (66, -30), 40), l=BRACE)
STRIKE = pose((-20, 24, 0), (14, -20, 0), -.46, a=arms((92, -6), 4, (-34, 26), 40), l=LUNGE)
ODAMA_UP = pose((4, -22, 0), (0, 18, 0), -.3, a=arms((138, 16), 34, (112, -26), 40), l=WIDE)
ODAMA_HIT = pose((-30, 12, 0), (20, -8, 0), -.56, a=arms((80, -16), 6, (84, -18), 10), l=LUNGE)
SHURIKEN_UP = pose((8, -30, 0), (-6, 24, 0), -.2, a=arms((160, 20), 14, (50, -30), 60), l=WIDE)
SHURIKEN_HIT = pose((-26, 30, 0), (18, -24, 0), -.5, a=arms((88, -10), 4, (-30, 40), 32), l=LUNGE)
THROWN = pose((-34, 42, 0), (22, -30, 0), -.44, a=arms((34, -30), 8, (-40, 36), 30), l=LUNGE)


def kcm(elbow, forward, lean):
    return pose((-9 - lean, 0, 0), (7 + lean * .5, 0, 0), -.28, a=arms((forward, -36), elbow, (forward, -36), elbow),
                l=WIDE)


def sage(breath):
    return pose((4 + breath, 0, 0), (-5 - breath, 0, 0), -.16, a=arms((52, -34), 92 + breath, (52, -34), 92 + breath),
                l=legs((10, -18, 8, 9), (10, -18, 8, 9)))


def meditate(breath):
    return pose((3 + breath, 0, 0), (-6 - breath, 0, 0), -1.1 + breath * .006,
                a=arms((24, -10), 52, (24, -10), 52), l=legs((70, -100, 24, 34), (70, -100, 24, 34)))


def carry(waist, neck, right, right_elbow, left, left_elbow):
    return pose(waist, neck, 0, a=arms(right, right_elbow, left, left_elbow))


CLONE_SIGN = pose((-10, 0, 0), (6, 0, 0), -.22, a=arms((66, -40), 80, (58, -38), 94), l=CROUCH)

TAKES = {
    'RasenganPrepare': (1.0, [(0, {}), (.14, gather(0)), (.3, gather(1)), (.46, gather(-1)), (.62, gather(1)),
                              (.78, gather(-1)), (.9, gather(.5)), (1.0, gather(0))]),
    'RasenganHelper': loop(.5, helper(0), helper(1)),
    'RasenganStrike': (.5, [(0, WIND_BACK), (.1, STRIKE), (.36, STRIKE), (.5, {})]),
    'OdamaPrepare': (1.0, [(0, {}), (.14, odama_gather(0)), (.34, odama_gather(.25)), (.6, odama_gather(.7)),
                           (.82, odama_gather(1.05)), (1.0, odama_gather(1))]),
    'OdamaStrike': (1.0, [(0, ODAMA_UP), (.2, ODAMA_HIT), (.66, ODAMA_HIT), (1.0, {})]),
    'RasenshurikenPrepare': (1.0, [(0, {}), (.14, shuriken_gather(0, 0)), (.34, shuriken_gather(.4, 1)),
                                   (.6, shuriken_gather(1.05, -1)), (.8, shuriken_gather(.97, 1)),
                                   (1.0, shuriken_gather(1, 0))]),
    'RasenshurikenStrike': (.5, [(0, SHURIKEN_UP), (.1, SHURIKEN_HIT), (.36, SHURIKEN_HIT), (.5, {})]),
    'RasenshurikenThrow': (.8, [(0, shuriken_gather(1, 0)), (.2, SHURIKEN_UP), (.34, THROWN), (.56, THROWN), (.8, {})]),
    'RasenRenPrepare': (1.0, [(0, {}), (.14, ren_gather(0, 0)), (.4, ren_gather(.6, 3)), (.64, ren_gather(1.08, -3)),
                              (.82, ren_gather(.96, 2)), (1.0, ren_gather(1, 0))]),
    'KcmRasenganPull': (1.0, [(0, kcm(14, 74, 0)), (.5, kcm(104, 66, 6)), (.8, kcm(60, 72, 2)), (1.0, kcm(14, 74, 0))]),
    'KcmRasenganWave': (1.0, [(0, kcm(96, 62, -4)), (.18, kcm(4, 90, 12)), (.6, kcm(8, 86, 10)), (1.0, {})]),
    'SagePrepare': loop(1.0, sage(0), sage(2.5)),
    'Meditation': loop(1.0, meditate(0), meditate(2.5)),
    'ShadowClones': (.25, [(0, {}), (.05, SEAL), (.1, CLONE_SIGN), (.17, CLONE_SIGN), (.25, {})]),
    'RasenganCarry': loop(1.0, carry((0, 0, 0), (0, 0, 0), (32, -10), 66, (0, 0), 0),
                          carry((0, 0, 0), (0, 0, 0), (34, -10), 69, (0, 0), 0)),
    'SageCarry': loop(1.0, carry((0, 0, 0), (0, 0, 0), (32, -10), 66, (38, -14), 72),
                      carry((0, 0, 0), (0, 0, 0), (34, -10), 69, (40, -14), 75)),
    'OdamaCarry': loop(1.0, carry((-7, -14, 0), (5, 10, 0), (64, 20), 26, (64, -20), 40),
                       carry((-8, -14, 0), (5, 10, 0), (66, 20), 29, (66, -20), 43)),
    'ShurikenCarry': loop(1.0, carry((-4, -10, 0), (-6, 8, 0), (154, 18), 12, (52, -32), 74),
                          carry((-5, -10, 0), (-6, 8, 0), (158, 18), 15, (54, -32), 77)),
    'RasenRenCarry': loop(1.0, carry((4, 0, 0), (-5, 0, 0), (132, 52), 12, (132, 52), 12),
                          carry((5, 0, 0), (-6, 0, 0), (136, 55), 14, (136, 55), 14)),
}
