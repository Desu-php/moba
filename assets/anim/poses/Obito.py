"""Short throws share the server's release window. Root capture lasts up to four seconds."""
from body import *

hold = R(89, 8, 17, 32) | L(65, -24, 69, 15, 41)
TAKES = {
    'CastHold': take(120, (5, body(16, 8, -19) | seal), (11, body(26, 18, 23) | hold),
                     (34, body(20, 13, 19) | hold), (59, body(24, 17, 24) | hold),
                     (81, body(20, 12, 19) | hold), (110, body(23, 15, 22) | hold)),
    'CastWood': take(30, (4, body(13, 11, 13) | seal), (11, body(27, 21, -16) | seal),
                     (20, body(34, 37, 15) | both(66, 15, 7, 28)),
                     (26, body(18, 3, 10) | both(86, 27, 29, 41))),
    'CastSpear': take(10, (2, body(12, -8, -33) | R(112, 42, 75) | L(59, 13, 20)),
                      (5, body(23, 19, 27) | R(107, 2, 5, -16) | L(-46, 32, 12)),
                      (7, body(22, 15, 31) | R(88, -8, 12, -9) | L(-31, 28, 29))),
    'CastThrow': take(9, (2, body(14, 5, -26) | R(59, -19, 97, 0, 36) | L(14, 16, 48)),
                      (4, body(18, 12, 21) | R(94, 16, 9, -25) | L(-12, 33, 43)),
                      (6, body(16, 9, 27) | R(78, 47, 14, -15) | L(-16, 38, 34))),
}
