"""Lightning casts. Seconds are sampled by build.py at 30 Hz on the shared R15 rig."""
from math import cos, radians


def planted(bend, waist, neck, left, right):
    # Equal opposite rotations above and below the knee keep the ankle over
    # its rest position. Compensate for both .9-stud segments as the hips dip.
    pose = dict(rootY=1.8 * (cos(radians(bend)) - 1), Waist=waist, Neck=neck)
    for side, arm in (('Left', left), ('Right', right)):
        pose[side + 'Hip'] = (bend, 0, 0)
        pose[side + 'Knee'] = (-2 * bend, 0, 0)
        pose[side + 'Ankle'] = (bend, 0, 0)
        for joint, rot in zip(('Shoulder', 'Elbow', 'Wrist'), arm):
            pose[side + joint] = rot
    return pose


def discharge(bend, lean, twist, spread, lift, curl, tilt):
    # Snap out from the elbows. Let a small counter-rotation travel between
    # shoulders instead of looping a symmetrical T-pose during the channel.
    return planted(bend, (lean, twist, tilt), (-lean * .65 - 6, -twist, -tilt),
                   ((lift + twist, -9, -spread - tilt), (curl, 0, -10), (-13, 4, -14)),
                   ((lift - twist, 9, spread - tilt), (curl + 4, 0, 10), (-13, -4, 14)))


NAGASHI = (4, [
    (0, {}),
    (1/30, discharge(12, -16, 7, 12, 9, 43, 0)),
    (2/30, discharge(24, -23, 4, 36, 20, 32, 2)),
    (.2, discharge(19, 4, -6, 73, 9, 5, -3)),
    (.5, discharge(23, -12, -3, 51, 6, 17, -2)),
    (1.1, discharge(19, -6, 7, 59, 13, 11, 3)),
    (1.8, discharge(24, -13, -8, 48, 3, 21, -4)),
    (2.4, discharge(18, -4, 6, 63, 11, 8, 3)),
    (3.1, discharge(22, -11, -6, 51, 7, 18, -3)),
    (3.6, discharge(18, -3, 4, 62, 10, 9, 2)),
    (3.83, discharge(20, -9, 2, 46, 6, 15, 1)),
    (3.93, discharge(9, -4, 1, 18, 3, 8, 0)),
    (4, {}),
])


def command(bend, waist, neck, shoulder, elbow, wrist, balance):
    return planted(bend, waist, neck, (shoulder, (elbow, 0, 0), (wrist, 0, -8)),
                   (balance, (17, 0, 3), (-7, 0, 6)))


KIRIN = (2.5, [
    (0, {}),
    (.23, command(15, (-10, -19, 5), (8, 14, -4), (26, -12, -17), 78, -19, (-18, 8, 21))),
    (.53, command(10, (2, -10, 2), (15, 5, -4), (91, -8, -24), 56, -10, (-10, 6, 17))),
    (.87, command(4, (9, 6, -4), (16, 0, 1), (162, 0, -9), 9, -8, (4, 3, 12))),
    (1.17, command(6, (6, 9, -5), (1, -8, 4), (159, 0, -12), 11, -6, (2, 4, 16))),
    (1.3, command(10, (9, 3, -7), (-14, -2, 5), (167, 0, -13), 8, -14, (-9, 8, 25))),
    (1.5, command(25, (-23, 24, 7), (18, -21, -6), (88, -12, -4), 7, -20, (-41, 12, 38))),
    (1.6, command(28, (-30, 28, 8), (24, -23, -6), (72, -16, -7), 6, -19, (-47, 9, 41))),
    (1.9, command(23, (-18, 21, 5), (14, -19, -4), (79, -12, -9), 10, -12, (-29, 8, 29))),
    (2.2, command(17, (-11, 12, 3), (8, -11, -3), (47, -8, -14), 19, -9, (-14, 5, 17))),
    (2.5, {}),
])

TAKES = {'ChidoriNagashi': NAGASHI, 'Kirin': KIRIN}

from body import body, R, L, both, brace, seal, take

spear = body(25, 20, -26) | L(108, 1, 4, -14) | R(-37, 21, 31)
ready = body(21, 15, 26) | L(15, 23, 68) | R(53, -19, 78, 6, 34)
TAKES.update({
    'ChidoriSenbon': take(14, (2, ready), (5, spear | L(98, 16, 11, -27)),
                          (8, body(18, 12, -31) | L(76, 46, 16, -16) | R(-19, 28, 34))),
    'ChidoriEiso': take(38, (5, ready), (15, ready | L(9, 27, 76)), (19, body(24, 17, 21) | brace),
                        (22, spear), (27, spear | L(104, 1, 6, -12)), (32, body(16, 11, -12) | brace)),
    'ChidoriKatana': take(15, (3, body(16, 7, -22) | R(52, -17, 65) | L(49, -19, 86, 0, 38)),
                          (7, body(20, 13, 21) | R(79, 19, 19) | L(61, -24, 67, 8, 48)),
                          (10, body(17, 10, 26) | R(74, 34, 20) | L(43, -19, 78, 7, 36))),
    'Amenotejikara': take(11, (2, body(13, 7, -18, 4, -9) | L(59, -17, 97, 0, 28) | R(11, 19, 41)),
                          (5, body(22, 17, 26, -6) | L(-21, 43, 17) | R(51, 18, 41)),
                          (8, body(16, 9, 19) | brace)),
    'ChibakuMove': take(15, (3, body(14, 6, 22) | L(108, -13, 45) | R(33, 19, 32)),
                        (6, body(18, 12, -28) | L(99, 27, 13, 26) | R(-15, 28, 26)),
                        (10, body(16, 8, -24) | L(86, 34, 19, 21) | R(-9, 21, 28))),
    'ChibakuDrop': take(27, (5, body(11, -7, 0, 0, 12) | both(129, 31, 16)),
                        (14, body(15, -4) | both(122, 28, 19)), (21, body(28, 31) | both(52, 17, 9, 31)),
                        (24, body(26, 24) | both(45, 14, 15, 25))),
})
