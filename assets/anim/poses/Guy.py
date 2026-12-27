"""Unpaired actions. Paired flight offsets stay live in GuyMotion."""
from body import *

def punch(s, power=False):
    lead, rear = (R,L) if s>0 else (L,R)
    return (body(31 if power else 23, 35 if power else 18, s*(42 if power else 32), -6*s)
            | lead(121 if power else 106, -8, 5, -8, 9) | rear(-19, 27, 119, -8, 9))


def gate(heart):
    load = body(47, 44, -20 if heart else 0) | both(72, -27, 109, -4, 22)
    if heart:
        load |= R(33, -31, 112, -7, 47)
    return take(18, (5,load), (8, body(12, -19) | both(-39, 66, 23)),
                (11, body(17, -11) | both(-33, 53, 31)), (15, body(18, 5) | brace))


def step(side, last=False):
    return take(24, (3, punch(-side)), (7, punch(side,last)), (9, punch(side,last)),
                (15, body(23, 11, side*14) | brace))


kick = dict(support=False, RightHip=(113, 9, 21), RightKnee=(-4,0,0), RightAnkle=(-23,0,0),
            LeftHip=(14,0,0), LeftKnee=(-33,0,0))
tuck = dict(support=False, RightHip=(101,9,18), RightKnee=(-108,0,0), LeftHip=(-48,0,0), LeftKnee=(-25,0,0))
coil = body(47, 61, 16) | R(56, 29, 6) | L(-57, 33, 31) | {
    'support':False, 'Root':(0,22,0), 'rootY':-1.07, 'RightHip':(104,0,0),'RightKnee':(-109,0,0),
    'LeftHip':(-42,0,0),'LeftKnee':(-88,0,0)}
flight = dict(support=False, RightHip=(-17,0,12), RightKnee=(-42,0,0), LeftHip=(65,0,-13),
              LeftKnee=(-101,0,0), rootY=0, RightAnkle=(0,0,0), LeftAnkle=(0,0,0))
night = body(0, -21, 16) | kick | R(-31, 29, 54) | L(-57, 33, 36) | {'rootY':.62,'Root':(0,-7,-24)}
TAKES = {
    'GuyGate': gate(False), 'GuyHeart': gate(True),
    'GuyJump': take(10, (2, body(27, 25) | brace),
                    (4, body(0, 18) | tuck | L(115, 13, 22) | R(-63, 22, 25) | {'Root':(-24,17,-9)}),
                    (8, body(22, 21, 7) | both(-33, 31, 18))),
    'GuyNingame': take(20, (6, body(14, 8, -30) | R(152, 12, 29) | L(37, 36, 53)),
                       (10, body(29, 30, -14) | R(121, 9, 35) | L(-9, 44, 43)),
                       (14, body(56, 65, 17) | R(57, 12, 6, -60) | L(-53, 48, 27)),
                       (16, body(50, 57, 16) | R(49, 12, 9, -56) | L(-49, 42, 32))),
    'GuySenpu': take(30, (3, body(21, 17, 32) | brace | {'Root':(0,28,0)}),
                     (8, body(0, 12, 9) | tuck | R(-14, 36, 62) | L(61, 37, 45) | {'Root':(0,174,-12)}),
                     (12, body(0, 15, -25, -10) | kick | R(-53, 68, 31) | L(41, 72, 47) | {'Root':(0,332,-29)}),
                     (14, body(0, 17, -28, -8) | kick | R(-44, 65, 32) | L(34, 66, 48) | {'Root':(0,360,-24)}),
                     (18, body(45, 37, -27) | both(21, 52, 39) | {'Root':(0,360,0)}),
                     (24, body(19, 11, -14) | brace | {'Root':(0,360,0)})),
    'GuyTiger': take(35, (4, body(25, 15) | seal), (8, body(31, -12) | both(76, 89, 32)),
                     (13, body(39, 33) | both(121, -26, 8, -45, 13)),
                     (16, body(32, 17) | both(114, -19, 21, -33, 13)),
                     (23, body(29, 24) | both(109, -17, 19, -28, 11))),
    'GuyNight': take(77, (7, body(26, 22, 8) | brace), (16, coil),
                     (37, coil | {'Waist':(-56,13,0)}), (58, coil),
                     (63, body(0, 47, 12) | tuck | R(-56, 27, 34) | L(71, 24, 41)),
                     (68, body(0, 12, -13) | tuck | both(-37, 34, 42)),
                     (72, night), (73, night), (75, body(28, 23) | brace)),
    'GuySekizo': step(1), 'GuyLeft': step(-1), 'GuyFinish': step(1,True),
    'GuyAsa': take(54, *((3*i,punch(1 if i%2==0 else -1) | flight) for i in range(1,15)),
                   (46, body(0, 11) | flight | brace), (50, body(26, 27) | brace)),
    'GuyNunchaku': take(12, *((i, body(13, 11, yaw) | R(lift, 51, bend) | L(41, 13, 51)
                              | {'RightWrist':(i*30,0,17)})
                             for i,yaw,lift,bend in [(2,21,54,74),(5,13,92,31),(8,-25,72,49),(10,-9,42,65)])),
    'LotusStep': take(16, (4, body(34, 35, 23) | R(-31, 24, 31) | L(58, 13, 46)),
                      (9, body(48, 44, 26) | R(-39, 28, 24) | L(62, 17, 41)),
                      (12, body(31, 29, 19) | R(-16, 23, 44) | L(51, 13, 49))),
}
# Keep the full turn across the final interval, rather than unwinding on landing.
for name,joint,axis in [('GuySenpu','Root',(0,360,0)),('GuyNunchaku','RightWrist',(360,0,0))]:
    TAKES[name][1][-1][1][joint] = axis
