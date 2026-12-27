"""Common R15 blocking: bend in degrees per leg segment, arm angles in local space."""
from math import cos, radians


def body(bend, lean, twist=0, roll=0, gaze=0):
    p = dict(support=True, rootY=1.8*(cos(radians(bend))-1), Waist=(-lean, twist, roll),
             Neck=(lean*.76+gaze, -twist*.86, -roll*.72))
    for side in ('Left', 'Right'):
        p[side+'Hip'] = (bend, 0, 0)
        p[side+'Knee'] = (-2*bend, 0, 0)
        p[side+'Ankle'] = (bend, 0, 0)
    return p


def arm(side, lift, spread, elbow, wrist=0, yaw=0, turn=0):
    s = 1 if side == 'Right' else -1
    return {side+'Shoulder': (lift, yaw*s, spread*s), side+'Elbow': (elbow, 0, 0),
            side+'Wrist': (wrist, turn*s, 0)}


def R(*args):
    return arm('Right', *args)


def L(*args):
    return arm('Left', *args)


def both(*args):
    return L(*args) | R(*args)


seal = both(51, -33, 81, 14, 45)
brace = both(26, 18, 92, -13, 23)
low = both(8, 10, 24)


def take(end, *keys):
    return end/30, [(0, {})] + [(f/30, p) for f, p in keys] + [(end/30, {})]
