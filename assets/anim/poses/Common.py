"""One take per shared technique, regardless of the current hero or costume."""
from body import *

# Ground seal. Settle onto the rear knee, right palm down at the spawn.
plant = dict(rootY=-.86, Root=(29, 0, 0), Waist=(-101, -9, -4), Neck=(38, 0, 4),
             RightHip=(76, 0, 27), RightKnee=(-110, 0, 0), RightAnkle=(5, 0, 0),
             LeftHip=(19, 0, -8), LeftKnee=(-135, 0, 0), LeftAnkle=(-60, 0, 0))
plant |= R(87, -30, 32, 27, 54) | L(14, -17, 92, -10, 32)
plant['RightWrist'] = (27, -12, 54)
TAKES = {
    'Summon': take(32, (4, body(14, 9) | seal), (8, body(21, 16, -12) | seal),
                   (13, body(39, 41, -24) | R(68, 21, 68) | L(41, -8, 89)),
                   (18, plant), (21, plant | {'Waist': (-99, -10, -4)}),
                   (26, body(29, 30, -11) | R(47, 9, 17) | L(20, 16, 67))),
    'Eye': take(15, (3, body(6, 11, 9, 0, -10) | R(48, -23, 111, -16, 32) | L(8, 9, 24)),
                (6, body(8, 3, 14, -6, -5) | R(67, -24, 98, -19, 38) | L(-8, 15, 22)),
                (10, body(7, 2, 13, -3) | R(59, -19, 99, -12, 36) | L(0, 12, 20))),
    'Ribs': take(18, (3, body(21, 18, -17) | seal),
                 (6, body(24, 13, -30) | L(72, 15, 57, 20) | R(22, 16, 85)),
                 (12, body(20, 9, -25) | L(68, 11, 63, 18) | R(19, 12, 78))),
    'SusanooRise': take(30, (5, body(25, 21) | seal), (9, body(27, 17) | brace),
                        (13, body(16, -8, 0, 0, 9) | both(12, 74, 22, 12)),
                        (21, body(13, -3) | both(9, 57, 27, 7))),
    'Armor': take(90, (7, body(18, 18) | seal), (29, body(26, 23) | seal),
                  (41, body(20, -3) | both(58, 62, 41, 18)),
                  (59, body(13, -9, 0, 0, 11) | both(98, 56, 18, 21)),
                  (77, body(16, -6) | both(69, 73, 21, 12)), (85, body(18, 6) | brace)),
    'Yasaka': take(24, (5, body(17, -4, -29) | R(83, 58, 67, -16) | L(61, 16, 31)),
                   (9, body(21, 18, 26) | R(103, -9, 12, -23) | L(-32, 33, 33)),
                   (14, body(19, 16, 34) | R(80, -22, 17, -12) | L(-21, 29, 38))),
    'Chibaku': take(90, (6, body(18, 14) | seal), (19, body(23, 19, 0, 0, -10) | seal),
                    (30, body(12, -9, 0, 0, 21) | both(134, 17, 14, 34)),
                    (42, body(10, -4, 0, 0, 19) | both(129, 25, 23, 29)),
                    (72, body(13, -6, 0, 0, 18) | both(135, 22, 20, 33))),
}
