"""Leaf jackets and the Hidden Mist executioner. Coordinates are local to each R15 block."""
from math import sin, cos, pi, tau, sqrt, radians
from atelier import *
from atelier import _proxy, _rotation

HEAD, CHEST, WAIST = 'Head', 'UpperTorso', 'LowerTorso'
SIDES = ((-1, 'Left'), (1, 'Right'))
INK, NAVY, SLATE = '161925', '292D42', '43495E'
LINEN, DUSK, METAL = 'F3EBDA', 'B3AFAC', 'BBC6D4'
RED, CRIMSON = 'D53A37', '892630'
CHARCOAL, ORANGE = '343238', 'F58232'


def _badge(body, x, y, z, radius, base, thread, fb=False):
    """A stitched spiral with a tapered centre on the arm and back."""
    side = 1 if z > 0 else -1
    disk(body, 'PatchWelt', (x,y,z), radius, radius, thread)
    disk(body, 'PatchCloth', (x,y,z+side*.006), radius*.9, radius*.9, base, fb=fb)
    path = []
    for i in range(33):
        a = i * (3.3*pi/32)
        r = radius * (.05+i*.021)
        path.append((x+side*r*cos(a), y+r*sin(a), z+side*.012))
    stroke(body, 'Spiral', path, radius*.14, thread)


def _shade(body, name, coords, color, z=-.508):
    panel(body, name, [(x,y,z) for x,y in coords], color)


def _shirt(body, name, center, width, height, color, fb=False):
    box(body, name, (*center, -.519), (width,height,.042), color, fb=fb)


def _crown(cloak):
    """Broad zigzag outline, smaller temples and short spikes over the rear knot."""
    bright, honey, amber = ('FFF8B0','FFE055','F69022') if cloak else ('FFF18A','FFCF34','CD8421')
    ball(HEAD, 'BlondCrown', (0,.47,.042), (1.465,.79,1.45), honey, fb=True)
    ball(HEAD, 'BlondNape', (0,.24,.374), (1.26,.89,.765), amber)
    lock(HEAD,'NapeTip',(.04,.256,.581),(-.057,-.225,.887),.55,.291,honey,amber)
    box(HEAD,'RearKnot',(0,-.064,.617),(.355,.159,.228),INK,(0,0,-9))
    for s,_ in SIDES:
        lock(HEAD,'TieEnds',(.062*s,-.09,.667),(.57*s,-.765,.809),.167,.09,NAVY,INK)
    # Wide central ridge, with one forward lock between the peaks.
    lock(HEAD,'Peak',(-.03,.54,-.025),(.103,1.31,-.084),.67,.63,bright,honey,fb=True)
    lock(HEAD,'Arrow',(.146,.543,-.39),(-.136,1.014,-.62),.55,.355,honey,amber)
    for s,_ in SIDES:
        # Tufts on the far side are slightly shorter. The negative spaces survive the top camera.
        for i,(root,tip,w,d) in enumerate((
            ((.30,.55,.13), (.65,1.20,.31),.57,.57),
            ((.46,.49,.04), (1.02,.96,.115),.59,.55),
            ((.47,.384,.14),(1.062,.532,.36),.43,.53),
            ((.48,.266,.19),(.964,.085,.316),.37,.44),
            ((.37,.475,.38),(.70,.89,.863),.61,.53),
            ((.28,.443,.47),(.348,.575,1.081),.50,.57),
            ((.275,.219,.51),(.521,-.085,.963),.412,.36),
            ((.32,.04,.39),(.427,-.356,.715),.38,.37),
            ((.49,.50,-.22),(.979,.782,-.408),.429,.48),
            ((.40,.519,-.365),(.524,1.012,-.595),.485,.394),
            ((.429,.618,-.462),(.739,.201,-.53),.302,.32),
            ((.393,.672,-.557),(.511,.128,-.682),.215,.178),
            ((.51,.229,-.221),(.673,-.205,-.277),.192,.255),
        )):
            pale = i in (0,1,4,9,10)
            x,y,z = root
            u,v,f = tip
            lock(HEAD, 'Sunray', (x*s,y,z), (u*s,v-.065*(s<0 and i in (0,1,8)),f),
                 w,d,bright if pale else honey,honey if pale else amber,fb=i in (0,1,2,3,10))
        if cloak:
            lock(HEAD,'FoxFlame',(.443*s,.489,-.006),(.688*s,1.52,.052),.335,.4,bright,honey,fb=True)


def _fox_face(sage, cloak, ascended):
    _crown(cloak)
    band(INK if not cloak else 'B54923', y=.293)
    for s,_ in SIDES:
        if sage:
            panel(HEAD,'SagePaint',[(x*s,y,-sqrt(.613**2-x*x)) for x,y in (
                (.064,.086),(.254,.117),(.469,.105),(.435,-.139),(.289,-.181),(.115,-.117))], 'DE5732')
        iris = 'EE9336' if sage else 'FF7332' if cloak else '238BD9'
        eye(s,iris,'855124' if not cloak else '642C1E',
            style='sage' if sage else 'kcm' if cloak else 'normal',y=-.044)
        if ascended:
            stroke(HEAD,'SixPathsPupil',[(.227*s,-.043,-.613),(.30*s,-.043,-.577)],.018,INK)
        for j in range(3):
            # Wrap around the cylinder instead of projecting a flat decal beyond the cheek.
            a0 = .307+j*.032
            a1 = .992-j*.05
            path = []
            for t in (0,.25,.5,.75,1):
                a = a0+(a1-a0)*t
                path.append((s*.614*sin(a),-.201-j*.073+t*(.023-j*.049),-.614*cos(a)))
            stroke(HEAD, 'Whisker', path, .039 if cloak else .018, '5D3125' if not cloak else INK, fb=False)
            if j!=1:
                _proxy(HEAD,'Whisker','Block',path[2],(.336,.021,.014),INK,_rotation((0,-s*37,1-j*3)))
    mouth()


def _zip_jacket(sage):
    for s,side in SIDES:
        x = .622*s
        for sign in (-1,1):
            box(CHEST,'TangerinePanel',(x,-.36,.502*sign),(.752,.86,.04),ORANGE,fb=sign==-1)
        _shade(CHEST,'ChestSeam',[(.248*s,.072),(.993*s,.072),(.993*s,.035),(.283*s,.058)],'BA5421',-.524)
        _shade(CHEST,'Fold',[(.25*s,-.789),(.988*s,-.789),(.988*s,-.722),(.898*s,-.765)],'D25C23',-.524)
        _shade(CHEST,'PocketSeam',[(.262*s,-.523),(.932*s,-.501),(.57*s,-.53)],'B45024',-.528)
        box(CHEST,'SideSeam',(.99*s,-.36,0),(.025,.851,1.03),'D25C23')
        box(CHEST,'RibbedCollar',(.652*s,.793,0),(.193,.15,.92),CHARCOAL,(0,0,8*s))
        box(side+'LowerArm','Cuff',(0,-.314,0),(1.017,.336,1.018),'29282F')
        box(side+'LowerArm','Stitching',(0,-.152,0),(1.023,.018,1.022),INK)
    box(CHEST,'Neckline',(0,.79,.437),(1.356,.248,.21),INK)
    _shirt(CHEST, 'ZipperTape', (0,0), .105,1.59,INK)
    box(CHEST,'Zipper',(0,0,-.547),(.034,1.59,.024),METAL,fb=True)
    for i in range(17):
        box(CHEST,'ZipTeeth',(.009*(-1)**i,.605-i*.082,-.557),(.04,.027,.011),LINEN)
    box(CHEST,'Slider',(0,.687,-.57),(.079,.143,.039),METAL)
    box(CHEST,'Pull',(0,.663,-.594),(.031,.044,.012),SLATE)
    box(WAIST,'JacketHem',(0,.087,0),(2.034,.204,1.047),CHARCOAL,fb=True)
    box(WAIST,'ZipEnd',(0,.087,-.534),(.04,.198,.019),METAL)
    box(WAIST,'ScrollSatchel',(-.478,-.093,.629),(.72,.485,.294),'8B7556')
    box(WAIST,'SatchelFlap',(-.478,-.025,.784),(.739,.232,.069),'B09875')
    box(WAIST,'BrassClasp',(-.478,-.125,.83),(.093,.11,.052),'D7B973')
    _badge('LeftUpperArm',-.205,.15,-.516,.255,LINEN,INK,True)
    if not sage:
        _badge(CHEST,0,.175,.544,.392,RED,INK)
    for j in range(3):
        box('RightUpperLeg','ThighWrap',(0,.178-.184*j,0),(1.012,.182,1.018),
            NAVY if j==1 else LINEN,fb=True)
    box('RightUpperLeg','KunaiPouch',(.559,-.022,0),(.193,.602,.54),INK,fb=True)
    box('RightUpperLeg','PocketFlap',(.658,.061,0),(.026,.249,.557),SLATE)
    for s,side in SIDES:
        leg=side+'LowerLeg'
        box(leg,'Shin',(0,-.255,0),(1.007,.489,1.019),'F6C59F',fb=True)
        box(leg,'SandalTop',(0,-.428,0),(1.032,.181,1.04),NAVY,fb=True)
        box(leg,'Seam',(0,-.009,0),(1.025,.032,1.03),'B64523')


def _coat(base, light, shade, sage=False):
    """Split fronts on the torso, belt and thighs so that the hem follows the stride."""
    box(CHEST,'CoatBack',(0,.017,.538),(2.04,1.598,.101),base,fb=sage)
    box(WAIST,'SkirtBack',(0,.0,.541),(2.059,.39,.087),base)
    for s,side in SIDES:
        arm=side+'UpperArm'
        leg=side+'UpperLeg'
        _shade(CHEST,'Lapel',[(s*.495,.823),(s*.998,.781),(s*.999,-.782),(s*.728,-.781)],base,-.581)
        stroke(CHEST,'Piping',[(s*.495,.823,-.587),(s*.728,-.781,-.587)],.042,light)
        box(CHEST,'StandingCollar',(.707*s,.854,.033),(.224,.426,1.129),base,(0,0,18*s),fb=True)
        box(CHEST,'CollarEdge',(.771*s,1.058,.033),(.257,.051,1.138),light,(0,0,18*s))
        box(arm,'SleeveEdge',(0,-.315,0),(1.031,.178,1.033),shade)
        box(arm,'StitchedHem',(0,-.288,0),(1.042,.053,1.047),light)
        box(WAIST,'CoatHip',(.887*s,.0,.0),(.288,.396,1.14),base)
        box(leg,'SkirtPanel',(.06*s,-.19,.568),(1.072,1.348,.098),base,(0,0,4*s))
        box(leg,'SkirtSide',(.52*s,-.173,.0),(.118,1.299,1.111),base,(0,0,5*s),fb=True)
        box(leg,'FrontTail',(.386*s,-.165,-.532),(.348,1.286,.071),base,(0,0,5*s))
        box(leg,'TailPiping',(.211*s,-.166,-.571),(.045,1.265,.018),light,(0,0,5*s))
        for i in range(4):
            x = -.41+i*.257
            panel(leg,'FlameHem',[(s*x,-.886+.071*x,.626),(s*(x+.219),-.868+.071*x,.626),
                                  (s*(x+.07),-.503+.154*(i%2),.626)],shade)
            z = -.532+i*.274
            panel(leg,'FlameHem',[(s*.638,-.798,z),(s*.638,-.798,z+.253),
                                  (s*.603,-.393+.153*(i%2),z+.079)],shade)
        panel(leg,'FlameHem',[(s*.324,-.785,-.574),(s*.556,-.769,-.574),(s*.441,-.317,-.574)],shade)


def _scroll():
    def point(x):
        return (x,.196+.295*x,.958)
    rod(CHEST,'ScrollCore',point(-1.72),point(1.72),.24,INK)
    rod(CHEST,'SageScroll',point(-1.605),point(1.605),.378,'AE3433',fb=True)
    for s,_ in SIDES:
        rod(CHEST,'EndGuard',point(s*1.521),point(s*1.632),.408,INK,fb=True)
        rod(CHEST,'RolledPaper',point(s*1.623),point(s*1.648),.333,LINEN)
        rod(CHEST,'Spindle',point(s*1.65),point(s*1.786),.162,'704539')
        rod(CHEST,'Cord',point(s*.415),point(s*.52),.417,INK)
        rod(CHEST,'Binding',point(s*1.237),point(s*1.34),.404,'DFB25B')


def _modes(ascended):
    yellow, gold, flame = 'FFF283','FFB72F','F67B1D'
    _coat(yellow, gold, INK if ascended else flame)
    if ascended:
        # Nine spheres are baked into the torso surface, avoiding per-orb loops on clones.
        for i in range(9):
            a = tau*i/9
            ball(CHEST,'TruthSeekingOrb',(1.9*sin(a),.2+1.9*cos(a),1.25),(.416,)*3,INK,fb=True)
    for s,side in SIDES:
        arm = side+'LowerArm'
        box(arm,'CloakCuff',(0,-.305,0),(1.028,.241,1.035),INK if not ascended else yellow,fb=True)
        box(arm,'CuffFire',(0,-.292,0),(1.042,.063,1.043),gold)
        box(side+'LowerLeg','AnkleFire',(0,-.365,0),(1.035,.224,1.03),gold)
        for i in range(3):
            x, y = (.091+.177*i)*s, .417+.029*i*i
            color = yellow if ascended else INK
            disk(CHEST,'Magatama',(x,y,-.571),.067,.066,color,fb=True)
            _shade(CHEST,'MagatamaTail',[(x-.059*s,y+.034),(x+.06*s,y-.023),
                                           (x-.095*s,y-.129),(x-.02*s,y-.032)],color,-.573)
        if not ascended:
            _shade(CHEST,'SealBranch',[(s*.195,-.266),(s*.692,-.053),(s*.692,.074),
                                      (s*.188,-.141)],INK,-.552)
            _shade(CHEST,'FlameSeam',[(s*.271,-.746),(s*.692,-.053),(s*.196,-.433)],flame,-.54)
        _shade(arm,'ArmFlame',[(.15*s,-.47),(.432*s,-.165),(.354*s,-.016),(.061*s,-.393)],gold,-.524)
    if ascended:
        for i in range(3):
            for j in range(3):
                x, y = (i-1)*.226, -.102-j*.223
                disk(CHEST,'Tomoe',(x,y,.619),.082,.084,INK)
                panel(CHEST,'TomoeTail',[(x-.079,y-.009,.621),(x+.066,y-.045,.621),
                                          (x-.11,y-.126,.621)],INK)
        for i in range(5):
            disk(CHEST,'SunSeal',(0,.385,.619+i*.005),.37-i*.072,.346-i*.067,INK if i%2==0 else yellow)
    else:
        _badge(CHEST,0,.132,.619,.443,gold,INK)
    _badge(CHEST,0,-.322,-.578,.317,gold,INK,True)
    box(CHEST,'SealLine',(0,.09,-.558),(.072,.651,.032),gold if ascended else INK)


def OrangeNinja(form='Normal'):
    assert form in ('Normal','Sage','KCM','Rikudo')
    sage, cloak, ascended = form=='Sage', form in ('KCM','Rikudo'), form=='Rikudo'
    skin = 'F6C59F' if not cloak or ascended else 'FFCC66'
    jacket = 'FFBC31' if cloak and not ascended else NAVY if ascended else CHARCOAL
    pants = INK if ascended else 'FFCE43' if cloak else ORANGE
    tint(HEAD,skin)
    tint(CHEST,jacket)
    tint(WAIST,pants)
    for _,side in SIDES:
        tint(side+'UpperArm',RED if sage else 'FFF080' if cloak else CHARCOAL)
        tint(side+'LowerArm',jacket)
        tint(side+'Hand',INK if ascended else skin)
        for seg in ('UpperLeg','LowerLeg'):
            tint(side+seg,pants)
        tint(side+'Foot',NAVY)
    _fox_face(sage,cloak,ascended)
    if cloak:
        _modes(ascended)
    else:
        _zip_jacket(sage)
        if sage:
            _coat(RED,CRIMSON,INK,True)
            _scroll()
    sandals(NAVY,skin)


def _cleaver():
    """One grip-local blade. Cut the round eye and curved choil right through both faces."""
    hand = 'RightHand'
    steel, bevel, spine = '9AAEC1','EDF6FE','657990'
    surface('Blade')
    box(hand,'HiltWrap',(0,0,0),(.161,.161,1.86),INK,fb=True)
    for i in range(6):
        box(hand,'HiltWrap',(0,0,.624-i*.221),(.179,.181,.13),DUSK,(9,0,0),fb=i in (0,2,4))
    box(hand,'Pommel',(0,0,.877),(.212,.24,.115),METAL)
    box(hand,'Guard',(0,0,-.745),(.279,1.383,.163),NAVY,fb=True)
    for s in (-1,1):
        box(hand,'Ferrule',(0,s*.603,-.745),(.288,.093,.168),spine)

    def sheet(name, pts, color, depth=.073):
        for s in (-1,1):
            panel(hand,name,[(s*depth,y,-z) for z,y in pts],color)

    def edge(name, a, b, color):
        panel(hand,name,[(x,y,-z) for x,(z,y) in ((-.073,a),(.073,a),(.073,b),(-.073,b))],color)

    # Three chunky blocks keep the silhouette even on devices without the mesh API.
    box(hand,'BladeHeel',(0,.22,-1.245),(.131,.704,.846),steel,fb=True)
    box(hand,'BladeSpine',(0,0,-2.672),(.131,1.15,2.02),steel,fb=True)
    for s in (-1,1):
        box(hand,'BladeEye',(0,.472*s,-4.255),(.131,.197,1.156),steel,fb=True)
    box(hand,'BladePoint',(0,-.266,-5.06),(.131,.607,.463),steel,fb=True)

    # Continuous steel from the guard to the circular piercing.
    sheet('Spine',[(.818,.58),(.818,-.06),(1.662,-.06),(1.662,-.58),(3.68,-.58),(3.68,.58)],steel)
    edge('Spine',(.818,.58),(4.84,.58),spine)
    edge('CuttingEdge',(1.662,-.58),(5.773,-.58),bevel)
    edge('Heel',(.818,.58),(.818,-.58),spine)
    for i in range(12):
        a,b=pi*i/12,pi*(i+1)/12
        left=(1.24-.422*cos(a),-.58+.422*sin(a))
        right=(1.24-.422*cos(b),-.58+.422*sin(b))
        sheet('Choil',[left,right,(right[0],-.06),(left[0],-.06)],steel)
        sheet('ChoilLip',[left,right,(right[0],right[1]+.072),(left[0],left[1]+.072)],bevel,.078)
        edge('Cutout',left,right,spine)

    def circle(i):
        c,d=cos(i*pi/12),sin(i*pi/12)
        def at(r):
            return (4.26+r*c,r*d)
        return at(.278),at(.317),at(.58/max(abs(c),abs(d)))
    for i in range(24):
        a,b,c=circle(i)
        d,e,f=circle(i+1)
        sheet('Piercing',[a,d,e,b],bevel if i<12 else spine)
        sheet('Surround',[b,e,f,c],steel)
        edge('Aperture',a,d,spine)

    sheet('Tip',[(4.84,.58),(4.84,-.58),(5.773,-.58)],steel)
    edge('Tip',(4.84,.58),(5.773,-.58),spine)
    sheet('PointBevel',[(4.84,.58),(4.667,.482),(5.45,-.477),(5.773,-.58)],'839AB0',.081)
    sheet('PolishedEdge',[(1.662,-.58),(5.773,-.58),(5.477,-.467),(1.662,-.467)],bevel,.086)
    sheet('BackBevel',[(.818,.58),(4.84,.58),(4.63,.51),(.818,.51)],spine,.085)
    sheet('Glint',[(2.234,-.453),(2.466,-.453),(3.425,.505),(3.19,.505)],'B6C9D8',.082)
    sheet('Glint',[(2.582,-.453),(2.648,-.453),(3.601,.505),(3.537,.505)],'B6C9D8',.082)
    surface(None)


def _mist_mask():
    """Slanted knot at the right temple and overlapping linen wraps under the eyes."""
    hair='222538'
    ball(HEAD,'DarkCrown',(0,.441,.034),(1.423,.853,1.423),hair,fb=True)
    ball(HEAD,'ChoppyNape',(0,.164,.346),(1.245,.876,.835),INK)
    for i in range(10):
        a=tau*i/10
        c,d=cos(a),sin(a)
        lock(HEAD,'ChoppyLock',(.432*c,.382,.433*d),(.918*c+.108,.704+.148*(i%2),.914*d+.063),
             .475,.425,hair,INK,fb=i%2==0)
        if d>-.5:
            lock(HEAD,'ShortLock',(.493*c,.252,.476*d),(.829*c,.16+.227*(i%2),.804*d),
                 .386,.381,hair,INK)
    for i in range(-2,3):
        lock(HEAD,'CrowFeather',(.213*i,.526,-.021),(.275*i+.154,1.166-.052*i*i,.157+.148*(i%2)),
             .459,.563,'33394F' if i%2 else hair,INK,fb=True)
    for s,_ in SIDES:
        lock(HEAD,'Sideburn',(.547*s,.328,-.244),(.666*s,-.141,-.198),.235,.303,hair,INK)
        _proxy(HEAD,'Sclera','Ball',(.26*s,.049,-.579),(.318,.11,.029),LINEN,_rotation((0,-24*s,11*s)))
        _proxy(HEAD,'Pupil','Ball',(.252*s,.047,-.599),(.091,.087,.027),INK,_rotation((0,-24*s,0)))
        # Low, narrow eyes terminate in a triangular outer corner.
        def at(x,y,r):
            return (s*x,y,-sqrt(r*r-x*x))
        panel(HEAD,'Lid',[at(x,y,.631) for x,y in ((.062,.068),(.449,.152),(.39,-.015),(.169,-.022))],INK)
        panel(HEAD,'Sclera',[at(x,y,.651) for x,y in ((.095,.055),(.42,.114),(.358,-.004),(.164,-.009))],LINEN)
        ball(HEAD,'SharpGaze',(.247*s,.057,-.608),(.105,.108,.041),'34364A',(0,-21*s,0))
        disk(HEAD,'Pupil',(.25*s,.055,-.634),.031,.033,INK)
        disk(HEAD,'Catchlight',(.259*s,.065,-.639),.013,.011,LINEN)
        stroke(HEAD,'Frown',[at(.072,.138,.62),at(.244,.196,.621),at(.428,.223,.617)],.026,INK)

    # The forehead protector sits off centre, under the left fringe.
    angle=-20
    a=radians(angle)
    def point(x,y,z):
        return (x*cos(a)-y*sin(a),.401+x*sin(a)+y*cos(a),z)
    rod(HEAD,'MistCloth',point(0,-.173,0),point(0,.173,0),.747,NAVY,fb=True)
    box(HEAD,'MistPlateWelt',point(-.306,0,-.697),(.827,.344,.056),INK,(0,0,angle))
    box(HEAD,'MistPlate',point(-.306,0,-.733),(.784,.295,.057),METAL,(0,0,angle),fb=True)
    for i in range(4):
        x=-.509+.112*i
        wave=[point(x+u,v,-.769) for u,v in ((0,-.076),(.011,-.024),(.058,.016),(.069,.079))]
        stroke(HEAD,'MistWave',wave,.023,INK)
    for s in (-1,1):
        for t in (-1,1):
            disk(HEAD,'Rivet',point(-.306+s*.345,t*.083,-.773),.022,.022,SLATE)

    for i in range(4):
        y=-.134-.138*i
        tilt=.025*(-1)**i
        rod(HEAD,'WoundLinen',(-tilt*.092,y-.093,0),(tilt*.092,y+.093,0),.666+i*.004,
            'F9F1E8' if i%2==0 else 'E8DFD6',fb=True)
        # Follow the cylindrical outline with a broken seam rather than another raised band.
        for j in range(10):
            seam=[]
            for k in (j,j+1):
                a=(k-5)*.274
                seam.append((.697*sin(a),y-.052-.026*sin(a)*(-1)**i+.04*sin(a)**2,-.697*cos(a)))
            stroke(HEAD,'LinenHem',seam,.016,'847873')
    box(HEAD,'Knot',(.646,-.331,-.082),(.231,.36,.378),DUSK,(17,0,-11))
    box(CHEST,'FoldedLinen',(.774,.969,-.377),(.211,.091,.552),LINEN,(-19,0,0))
    box(CHEST,'BandageTail',(.839,.399,-.604),(.192,1.047,.044),LINEN,(0,0,5),fb=True)
    _shade(CHEST,'RaggedEdge',[(.7,.893),(.83,-.154),(.878,-.16),(.749,.857)],DUSK,-.632)


def Zabuza():
    skin, bracer='E8B799','918C9E'
    tint(HEAD,skin)
    tint(CHEST,NAVY)
    tint(WAIST,INK)
    _mist_mask()
    for sign,side in SIDES:
        arm, shin, leg = side+'LowerArm',side+'LowerLeg',side+'UpperLeg'
        tint(side+'UpperArm',skin)
        tint(arm,skin)
        tint(side+'Hand',bracer)
        tint(leg,NAVY)
        tint(shin,LINEN)
        tint(side+'Foot',INK)
        _shade(CHEST,'VestFold',[(.99*sign,.783),(.401*sign,.21),(.906*sign,-.637)],'34394F')
        stroke(CHEST,'Binding',[(.979*sign,.781,-.517),(0,-.085,-.517)],.042,INK)
        box(CHEST,'ThroatWrap',(.339*sign,.701,-.435),(.717,.196,.241),LINEN,(0,0,11*sign))
        box(arm,'Bracer',(0,-.058,0),(1.023,.932,1.025),bracer,fb=True)
        box(arm,'BracerEdge',(0,.379,0),(1.046,.123,1.046),INK,fb=True)
        box(side+'Hand','WristEdge',(0,-.117,0),(1.015,.063,1.026),NAVY)
        _shade(arm,'ForgedPlane',[(-.496,.316),(-.431,.316),(-.431,-.513),(-.496,-.513)],'ADA8B8',-.516)
        for y in (.163,-.127,-.417):
            for x in (-.216,.216):
                disk(arm,'PunchedRim',(x,y-.011,-.52),.058,.058,METAL)
                disk(arm,'BracerHole',(x,y,-.525),.052,.05,INK)
                panel(arm,'Stud',[(.517*sign,y+.052*sin(j*pi/4),x+.052*cos(j*pi/4)) for j in range(8)],INK)
        box(shin,'Greave',(0,.047,0),(1.035,.42,1.033),NAVY)
        box(shin,'KneeHem',(0,-.141,0),(1.05,.081,1.051),INK)
        for j in range(3):
            box(shin,'CalfWrap',(0,-.22-.104*j,0),(1.023,.103,1.035),LINEN if j!=1 else 'DBD7D0',fb=j==1)
            stroke(shin,'CalfSeam',[(-.484,-.228-j*.105,-.525),(.484,-.267-j*.105,-.525)],.012,DUSK)
        panel(leg,'SidePleat',[(sign*.505,.32,-.49),(sign*.505,-.23,-.48),(sign*.505,-.2,-.38)],'1D2133')
        _shade(leg,'Pleat',[(-.425*sign,.318),(.454*sign,-.184),(.15*sign,-.176)],'1D2133',-.519)
    box(CHEST,'BackHarness',(0,.047,.528),(.31,2.32,.067),'766F79',(0,0,-52))
    box(CHEST,'HarnessBorder',(0,-.014,-.531),(.347,2.187,.047),INK,(0,0,-48))
    box(CHEST,'SwordHarness',(0,-.014,-.555),(.291,2.171,.048),'766F79',(0,0,-48),fb=True)
    box(WAIST,'Sash',(0,0,0),(2.097,.408,1.085),'36394F',fb=True)
    box(WAIST,'SashBinding',(0,-.015,0),(2.12,.145,1.101),NAVY)
    sandals(INK,skin)
    _cleaver()
