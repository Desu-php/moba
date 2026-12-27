"""Gravity releases at .46, 1.10 and 2.00 s. A pull reverses the palm stroke."""
from body import *

reach = body(18, 8, 21, -3) | R(94, 6, 6, 43) | L(-12, 17, 36)
draw = body(21, -6, -24, 4) | R(24, 22, 99, -16, 23) | L(17, 29, 50)
wide = both(31, 88, 7, 37)
TAKES = {
    'ShinraTensei': take(20, (4, draw), (10, body(26, 12, -13) | R(46, 11, 83, 19) | L(12, 27, 30)),
                          (14, reach), (16, reach | R(90, 7, 10, 36))),
    'BanshoTenin': take(20, (4, reach), (8, reach | R(89, 7, 10, -22)),
                        (15, draw), (17, draw | R(18, 23, 105, -22, 28))),
    'StrongShinra': take(45, (5, body(17, 14) | seal), (23, body(28, 25) | brace),
                         (29, body(20, 11) | both(62, 9, 83)), (33, body(9, -10) | wide),
                         (39, body(11, -7) | both(28, 78, 12, 30))),
    'GreatShinra': take(75, (8, body(16, 16) | seal), (22, body(5, 5) | both(-15, 42, 18)),
                        (46, body(2, -6, 0, 0, 8) | both(2, 72, 11, 22)),
                        (55, body(4, 7) | both(29, 54, 40)), (60, body(2, -13) | both(17, 105, 5, 41)),
                        (68, body(3, -8) | wide)),
    'RainTiger': take(42, (5, body(18, 9) | seal), (12, body(12, -3, 0, 0, 17) | both(83, -18, 58, 12, 37)),
                      (28, body(10, -5, 0, 0, 20) | both(88, -18, 54, 15, 37))),
    'ShuraCannon': take(24, (4, draw), (7, body(22, 13, 17) | R(101, 4, 3) | L(49, -23, 62, 0, 42)),
                        (10, body(25, -6, 7) | R(104, 5, 23) | L(58, -26, 74, 0, 46)),
                        (16, body(20, 8, 13) | R(97, 6, 7) | L(51, -22, 65, 0, 41))),
    'KyuinShield': take(36, (4, body(18, 11) | seal), (8, body(22, 7) | both(81, 22, 17, 47)),
                        (18, body(19, 4) | both(84, 25, 12, 43)), (28, body(23, 9) | both(80, 21, 19, 46))),
    'KyuinDrain': take(36, (5, body(18, 16) | both(91, 9, 12, 23)), (13, body(22, 9) | both(67, 18, 41, 7)),
                       (23, body(19, -5) | brace), (30, body(14, -2) | both(31, 14, 87, -17, 23))),
    'ReceiverThrow': take(20, (3, body(13, -6, -27) | R(111, 45, 72) | L(54, 16, 35)),
                          (6, body(22, 20, 33) | R(111, 1, 5, -24) | L(-36, 18, 21)),
                          (11, body(21, 14, 36) | R(67, -16, 11, -14) | L(-20, 28, 33))),
    'ReceiverStance': take(22, (4, body(13, 9, -18) | seal), (8, body(20, 11, 21) | R(52, 39, 25, -23) | L(41, 14, 60)),
                           (15, body(19, 8, 15) | R(43, 35, 28, -14) | L(40, 11, 62))),
    'SoulExtraction': take(45, (6, reach), (17, reach | R(88, -4, 14, -17)), (25, draw),
                           (36, body(17, -9, -26, 4, 11) | R(109, 21, 39) | L(12, 19, 24))),
    'KingOfHell': take(45, (7, body(22, 19) | seal), (14, body(31, 24) | both(44, 23, 9, 32)),
                       (28, body(17, 3) | both(72, 19, 31, 37)), (35, body(16, 4) | both(71, 17, 36, 38))),
    'RinneRebirth': take(45, (6, body(23, 21) | seal), (19, body(28, 28) | seal),
                         (25, body(11, -12, 0, 0, 16) | both(121, 45, 23, 24)),
                         (35, body(23, 19) | both(41, 45, 15))),
}
