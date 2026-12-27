"""Short, economical wrist leads. The long eye channel is pulsed on TsukiTick in game."""
from body import *

point = body(10, 6, 15, -3) | R(93, -4, 9, -9) | L(6, 8, 31)
veil = body(12, 9, -9, 4, -12) | seal
stare = body(9, 7, 13, -6, -12) | R(43, -15, 118, -13, 29) | L(13, 9, 46)
shield = L(72, 13, 52, 32) | R(24, 15, 61)
TAKES = {
    'ItachiCrow': take(22, (3, veil), (6, point | R(84, 16, 17, 6)),
                       (11, body(13, 5, 28) | R(59, 68, 15, 29, 3, -36) | L(3, 16, 31)),
                       (16, body(9, 3, 19) | R(38, 57, 21, 17) | L(7, 11, 29))),
    'ItachiUtakata': take(22, (3, body(12, 4, -7) | R(41, 6, 74) | L(8, 7, 32)),
                          (6, point), (15, point | R(90, -3, 12, -13))),
    'ItachiWater': take(22, (4, veil), (7, body(26, 29, -22) | seal),
                        (12, body(19, 17, 21) | both(16, 46, 22, 14)), (16, body(14, 9, 13) | low)),
    'ItachiPaper': take(22, (4, veil), (7, body(14, 12, -15) | seal),
                        (11, point | R(75, 25, 21, 26, 6, -58)), (15, point | R(67, 29, 27, 14, 8, -42))),
    'ItachiMirror': take(22, (4, veil), (7, body(16, 9, -18) | L(83, 6, 23, 45) | R(49, -16, 94, 0, 37)),
                         (14, body(13, 5, -24) | L(82, 22, 19, 39) | R(36, -12, 77, 0, 32))),
    'ItachiSeal': take(30, (6, body(15, 5, -32) | brace), (15, body(20, 14, -22) | R(44, 16, 81) | L(53, 12, 32)),
                       (20, body(26, 21, 29) | R(109, 2, 3) | L(-31, 27, 26)),
                       (24, body(23, 16, 26) | R(99, 5, 9) | L(-22, 22, 36))),
    'ItachiYata': take(60, (3, veil), (6, body(21, 9, -31) | shield),
                       (23, body(19, 6, -27) | shield), (39, body(22, 10, -30) | shield),
                       (54, body(19, 7, -28) | shield)),
    'ItachiTsuki': take(60, (4, veil), (9, body(12, 6, 11, -7, -15) | low),
                        (27, body(10, 4, 9, -5, -13) | low), (53, body(13, 7, 11, -6, -15) | low)),
    'ItachiBind': take(22, (4, veil), (7, stare | L(44, -12, 96, 6, 31)),
                       (15, stare | L(36, -14, 107, -15, 39))),
    'ItachiDark': take(22, (4, body(13, 13, -9, 7, -17) | low),
                       (7, body(10, 3, -14, 7, -6) | L(36, -7, 73) | R(9, 11, 37)),
                       (15, body(12, 5, -13, 6, -8) | L(29, -7, 64) | R(6, 9, 34))),
    'ItachiLoop': take(22, (4, stare), (8, stare | L(67, 9, 55, 21)),
                       (15, veil | R(50, -16, 107, -16, 41) | L(51, -22, 83, 13, 34))),
}
