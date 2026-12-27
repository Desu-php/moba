"""Wood releases and meteor. The fan stays braced until the barrier expires."""
from body import *

guard = R(60, -15, 38, 0, 6) | L(44, -22, 69, 0, 13)
guard['RightWrist'] = (0, 0, 15)
plant = body(31, 31, 12) | both(59, 17, 13, 35)
bloom = both(84, 41, 24, 28)
TAKES = {
    'GunbaiGuard': take(60, (3, body(17, 9, -11) | brace), (6, body(22, 9, 14) | guard),
                        (24, body(19, 6, 11) | guard), (42, body(21, 8, 14) | guard),
                        (58, body(20, 7, 12) | guard)),
    'ForestAdvance': take(45, (3, body(19, 15) | seal), (6, plant),
                          (13, body(26, 21, 8) | both(77, 17, 12, 41)),
                          (28, body(19, 9) | both(68, 35, 19, 27))),
    'FlowerForest': take(210, (6, body(18, 10) | seal), (21, plant), (30, body(19, 4) | bloom),
                         (64, body(22, 13, -11) | seal), (105, body(17, 7, 11) | seal),
                         (137, plant), (150, body(15, -6) | bloom), (179, body(17, 5) | seal),
                         (201, body(19, 8) | seal)),
    'WoodClones': take(60, (6, body(17, 11) | seal), (21, body(21, 17, -7) | seal),
                       (42, body(23, 19, 6) | seal), (51, body(25, 21) | seal),
                       (57, body(18, 5) | both(45, 49, 31, 14))),
    'WoodDragon': take(45, (3, body(24, 22, -26) | seal),
                       (6, body(21, 15, 25) | R(106, 8, 11, 25) | L(-24, 38, 23)),
                       (15, body(13, -9, 27) | R(129, 23, 22, 10) | L(-13, 34, 31)),
                       (31, body(16, 3, 18) | R(91, 19, 31) | L(4, 22, 34))),
    'CellRecovery': take(39, (6, body(18, 16) | R(31, -31, 117, 0, 54) | L(11, 14, 24)),
                         (17, body(10, -8) | R(32, -32, 115, 0, 51) | L(-3, 32, 19)),
                         (29, body(11, 1) | low)),
    'TengaiShinsei': take(102, (8, body(15, 9) | seal), (27, body(11, -4, 0, 0, 18) | seal),
                          (51, body(13, -6, 0, 0, 20) | seal), (79, body(17, 7) | seal),
                          (89, body(19, 12) | seal), (98, body(26, 28) | both(48, 28, 14, 22))),
    'LimboPush': take(39, (3, body(17, 8, 19) | brace),
                      (6, body(18, 9, -27) | L(92, 12, 12, 41) | R(-14, 23, 34)),
                      (18, body(14, 6, -23) | L(81, 17, 21, 33) | R(-4, 23, 37))),
    'LimboBind': take(39, (5, body(13, 5, 13) | R(91, 7, 20, 12) | L(14, 17, 42)),
                      (11, body(18, 8, -7) | R(59, 16, 58, -21) | L(23, 15, 48)),
                      (28, body(15, 6, -11) | R(54, 11, 65, -27) | L(19, 13, 41))),
}


# The pilot leads the two sword patterns. The avatar still uses its own arms.
TAKES.update({
    'SwordWaves': take(39, (5, body(17, 8, -21) | seal), (9, body(24, 19, -28) | both(53, -26, 77, 4, 42)),
                       (12, body(19, 4, 26) | both(26, 86, 13, 16)),
                       (19, body(18, 6, 19) | both(21, 77, 17, 11)), (28, body(13, 7, 12) | both(18, 45, 27))),
    'SwordCleave': take(39, (6, body(14, 3, -29) | R(111, 27, 54) | L(54, 17, 31)),
                        (11, body(13, -8, -32) | R(146, 22, 27) | L(66, 12, 21)),
                        (15, body(27, 29, 33) | R(88, -12, 7, -19) | L(-31, 21, 29)),
                        (20, body(29, 31, 39) | R(51, -21, 14, -16) | L(-27, 29, 31)),
                        (29, body(17, 13, 17) | R(43, 7, 31) | L(9, 19, 33))),
})
