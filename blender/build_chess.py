"""Generate three articulated chess chassis and two enemies with standard Python 3.

Run python3 blender/build_chess.py from the project root. The GLBs open directly
in Blender. Edit the stroke paths and mechanisms near the end of this file to
rebuild. XY is the reading plane, +Z faces the camera. Preserve pivot names for
the in-game recoil, rotary aperture and two-stage deployment.
"""
import json
from collections import defaultdict
from math import cos, sin, hypot, atan2, tau, pi, sqrt
from pathlib import Path
from struct import pack

OUT = Path(__file__).resolve().parent.parent / 'game' / 'glyph' / 'models'
WHITE, FRAME, ALLOY, PAINT, VOID, GLOW, HOT, BRASS = range(8)
SIDES = (-1, 1)


def color(hexcode):
    return [(int(hexcode[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)]


def materials(paint, plasma):
    surfaces = []
    for name, tint, metal, rough in (
        ('Alumina', 'C1CDDF', .42, .29), ('Titanium', '2C374D', .73, .31),
        ('Cool steel', '7189A6', .82, .245), ('Lacquer', paint, .49, .27),
        ('Recess', '0C1221', .29, .49), ('Plasma', plasma, .08, .21),
        ('Arc', 'FAFFFF', .08, .19), ('Contacts', 'FFC561', .78, .26)):
        rgb = color(tint)
        entry = dict(name=name, pbrMetallicRoughness=dict(
            baseColorFactor=rgb + [1], metallicFactor=metal, roughnessFactor=rough))
        if len(surfaces) in (GLOW, HOT):
            entry.update(emissiveFactor=[c*.69 for c in rgb])
        surfaces.append(entry)
    return surfaces


class Assembly:
    """One mechanical pivot. Each material is one indexed draw surface."""
    def __init__(self, name, pivot=(0, 0, 0)):
        self.name, self.pivot = name, pivot
        self.faces = defaultdict(list)

    def plate(self, mat, pos, size, angle=0, cut=None, bevel=None, sides=0):
        # Octagonal cut corners and a smaller, sloped second perimeter.
        x, y, z = pos
        a, b, h = [v / 2 for v in size]
        assert min(a, b, h) > 0
        c = min(a*.88, b*.85, min(a, b)*.50 if cut is None else cut)
        r = min(h*.67, a*.23, b*.23, .034 if bevel is None else bevel)
        u, v = cos(angle), sin(angle)
        def ring(shrink, height):
            w, d = a - shrink, b - shrink
            if sides:
                verts = [(w*cos(tau*i/sides), d*sin(tau*i/sides)) for i in range(sides)]
            else:
                t = c * (1 - shrink/min(a, b))
                verts = [(w-t,d), (-w+t,d), (-w,d-t), (-w,-d+t),
                         (-w+t,-d), (w-t,-d), (w,-d+t), (w,d-t)]
            return [(x+u*i-v*j, y+u*j+v*i, z+height) for i,j in verts]
        loops = [ring(0, -h), ring(0, h-r)]
        if r:
            loops.append(ring(r, h))
        faces = self.faces[mat]
        faces.append(loops[0][::-1])
        faces.append(loops[-1])
        for lo, hi in zip(loops, loops[1:]):
            for i in range(len(lo)):
                faces.append([lo[i-1], lo[i], hi[i], hi[i-1]])

    def disc(self, mat, p, z, radius, depth, sides=12, angle=0):
        self.plate(mat, (*p, z), (radius*2, radius*2, depth), angle, sides=sides)

    def joint(self, p, r, face=PAINT):
        for material, h, radius, depth in (
                (FRAME, .015, 1.04, .59), (ALLOY, .32, .98, .10),
                (VOID, .375, .81, .066), (face, .413, .665, .052),
                (FRAME, .45, .46, .045), (BRASS, .473, .24, .022)):
            self.disc(material, p, h, r*radius, depth, 8, pi/8)

    def shell(self, x, y, length, width, angle, face=WHITE):
        # A replaceable cowling with a dark vent, louvers and insulated latch.
        def tab(mat, u, v, z, w, h, depth, skew=0, **opts):
            self.plate(mat, (x+u*cos(angle)-v*sin(angle),y+u*sin(angle)+v*cos(angle),z),
                       (w,h,depth),angle+skew,**opts)
        tab(FRAME,0,0,.07,length,width,.49,cut=.16)
        tab(ALLOY,0,0,.32,length*.96,width*.96,.094,cut=.139)
        tab(face,0,0,.393,length*.91,width*.91,.119,cut=.128)
        tab(VOID,.018,0,.452,length*.52,width*.49,.026,cut=.07)
        for i in (-1,0,1):
            tab(ALLOY,.025+i*length*.132,0,.472,.049,width*.42,.055,-.37)
        tab(PAINT,-length*.32,.008,.46,.057,width*.52,.022,-.37)
        tab(BRASS,length*.343,0,.457,.067,width*.29,.027)

    def stroke(self, a, b, width=.34, face=WHITE, layer=0):
        x, y = a
        dx, dy = b[0]-x, b[1]-y
        length = hypot(dx, dy)
        theta = atan2(dy, dx)
        u, v = dx/length, dy/length
        def stripe(m, pos, offset, z, l, w, depth, slant=0, **opts):
            self.plate(m, (x+pos*u-offset*v, y+pos*v+offset*u, z+layer),
                       (l, w, depth), theta+slant, **opts)
        w = width * 1.095
        # Twin spars, recessed bus, contrasting split ceramic cheeks.
        stripe(FRAME, length/2, 0, -.095, length+w*.65, w, .54)
        stripe(ALLOY, length/2, 0, -.215, length+w*.38, w*1.04, .086)
        stripe(ALLOY, length/2, 0, .14, length+w*.50, w*1.035, .126)
        stripe(VOID, length/2, 0, .195, length+w*.44, w*.94, .067)
        stripe(GLOW, length/2, -w*.149, .232, length+w*.19, w*.094, .025)
        n = max(1, round(length / .89))
        span = (length+w*.37) / n
        for i in range(n):
            t = (i+.5)*span - w*.185
            stripe(face, t, w*.201, .254, span-.046, w*.532, .103, cut=w*.19)
            stripe(PAINT if face == WHITE else WHITE, t, -w*.363, .248,
                   span-.045, w*.245, .080, cut=w*.09)
            if span > .48:
                # Recessed service tabs plus a pair of warning chevrons.
                stripe(FRAME, t+span*.29, w*.18, .306, span*.17, w*.22, .013)
                stripe(BRASS, t+span*.29, w*.18, .315, span*.085, w*.105, .012)
                for k in (0, 1):
                    stripe(PAINT if face == WHITE else VOID, t-span*.35+k*.06,
                           w*.199, .307, .028, w*.39, .012, -.41, bevel=0)

    def path(self, pts, *args, **opts):
        for a, b in zip(pts, pts[1:]):
            self.stroke(a, b, *args, **opts)

    def reactor(self, p, r):
        # Bearing behind the moving aperture.
        self.disc(FRAME, p, .03, r, .70, 12, pi/12)
        self.disc(ALLOY, p, .39, r*.95, .12)
        self.disc(VOID, p, .45, r*.87, .06)
        for i in range(8):
            t = i*tau/8
            self.disc(BRASS, (p[0]+cos(t)*r*.898,p[1]+sin(t)*r*.898), .46, .023, .02, 6)
        rotor = Assembly('Iris', (*p, .46))
        rotor.disc(PAINT, (0,0), .046, r*.804, .122, 16)
        rotor.disc(GLOW, (0,0), .112, r*.749, .061, 24)
        rotor.disc(VOID, (0,0), .14, r*.608, .077, 16)
        rotor.disc(BRASS, (0,0), .177, r*.469, .056, 12)
        rotor.disc(FRAME, (0,0), .198, r*.411, .069, 12)
        rotor.disc(GLOW, (0,0), .235, r*.345, .062, 12)
        rotor.disc(HOT, (0,0), .279, r*.128, .04, 6)
        for i in range(6):
            a = tau*i/6
            rotor.plate(WHITE if i%2 else PAINT, (cos(a)*r*.681, sin(a)*r*.681, .157),
                        (r*.29, r*.359, .116), a+.31)
        return rotor


def weapon(p, side, model):
    # Double insulated laser fork, alternating horse breeches, and cannon jaws.
    rail = Assembly('RailL' if side < 0 else 'RailR', (*p, -.08))
    s = side
    w, h = {'chariot':(.45,1.64),'horse':(.379,1.22),'cannon':(.49,1.17)}[model]
    rail.plate(FRAME, (-s*.303,0,-.14), (.793,.266,.30))
    for k in SIDES:
        rail.plate(ALLOY, (-s*.303,.12*k,-.14), (.793,.083,.34))
    rail.plate(GLOW, (-s*.303,0,.011), (.793,.069,.03))
    rail.plate(FRAME, (0,0,.01), (w,h,.49))
    rail.plate(VOID, (0,0,.257), (w*.93,h*.91,.08))
    rail.plate(GLOW, (.032*s,0,.299), (w*.24,h*.89,.036))
    rail.plate(WHITE, (-s*w*.31,.11,.293), (w*.38,h*.96,.138), -.08*s)
    rail.plate(PAINT, (s*w*.43,-.08,.279), (w*.24,h*.77,.107), -.04*s)
    for i in range(4):
        rail.plate(ALLOY, (s*w*.35,-h*.34+i*.092,.347), (.175,.046,.04), .23*s)
    if model == 'chariot':
        for j in SIDES:
            rail.plate(ALLOY, (0,j*h*.48,.04), (.392,.19,.48))
            rail.plate(GLOW, (0,j*h*.48,.287), (.27,.051,.029))
        rail.plate(PAINT,(s*.208,.267,.06),(.147,.941,.46),-.167*s)
        rail.plate(WHITE,(s*.254,.643,.108),(.185,.534,.421),-.167*s)
        rail.plate(VOID,(s*.254,.643,.311),(.107,.346,.046),-.167*s)
        rail.plate(GLOW,(s*.254,.643,.341),(.049,.274,.036),-.167*s)
        rail.joint((0,.09), .214, PAINT)
    elif model == 'horse':
        for j in range(2):
            x = (j-.5)*.173
            rail.plate(ALLOY, (x,.54,-.01), (.136,.51,.18))
            rail.plate(FRAME, (x,.77,-.01), (.164,.22,.209))
            rail.plate(GLOW, (x,.82,.10), (.112,.064,.026))
        rail.joint((0,-.01), .197, BRASS)
    else:
        rail.plate(PAINT, (s*.056,.21,.31), (w*.94,.56,.19), -.17*s)
        for j in range(3):
            rail.plate(BRASS, (s*.062,.09+j*.117,.41), (.29,.047,.049), -.17*s)
        rail.joint((0,-.26), .228, WHITE)
    return rail


def nozzle(p, side, model):
    fin = Assembly('FinL' if side < 0 else 'FinR', (*p, -.175))
    s = side
    fin.plate(FRAME, (0,-.204,0), (.37,.80,.41))
    fin.plate(BRASS,(0,-.348,-.012),(.415,.059,.47))
    fin.plate(ALLOY, (0,-.47,0), (.402,.274,.439))
    fin.plate(VOID, (0,-.53,.205), (.311,.147,.083))
    fin.plate(GLOW, (0,-.55,.249), (.273,.071,.04))
    fin.plate(GLOW, (0,-.68,0), (.23,.19,.21))
    fin.plate(HOT, (0,-.714,.079), (.093,.212,.096))
    fin.plate(PAINT if model == 'cannon' else WHITE, (s*.076,-.18,.215),
              (.30,.55,.143), .19*s)
    for i in range(3):
        fin.plate(FRAME, (s*.054,-.315+i*.09,.29), (.193,.047,.04), .19*s)
    fin.joint((0,0),.181)
    return fin


def chariot(body):
    # 車 — the central column penetrates all five transverse strokes.
    body.stroke((0,-2.13),(0,2.13), .385, WHITE, .022)
    body.stroke((-1.86,1.636),(1.86,1.636), .341)
    body.stroke((-1.98,-1.64),(1.98,-1.64), .369)
    for y in (-.833,0,.833):
        body.stroke((-1.235,y),(1.235,y), .315 if y else .278, WHITE, -.017)
    for s in SIDES:
        x = s*1.235
        body.stroke((x,-.833),(x,.833), .356, WHITE, .016)
        body.joint((x,0),.225)
        for y in (-.833,.833):
            body.joint((x,y),.191, WHITE)
        for y in (-1.64,1.636):
            body.shell(s*1.544,y,.97,.48,s*.065,WHITE if y>0 else PAINT)
            body.plate(PAINT,(s*1.999,y,.239),(.259,.34,.273))
            body.plate(GLOW,(s*2.006,y,.385),(.117,.218,.045))
        body.joint((0,s*1.64),.22, WHITE)
        for j in SIDES:
            body.plate(FRAME,(s*.287,j*.238,-.037),(.494,.147,.411),-s*j*.76)
            body.plate(BRASS,(s*.287,j*.238,.161),(.414,.081,.092),-s*j*.76)
    return body.reactor((0,0),.516), (1.707,.027), (1.38,-1.595)


def horse(body):
    # 馬 — open right ends, swept lower hook and four independent hoof jets.
    body.stroke((-1.295,1.866),(-1.295,-.644),.38, WHITE, .012)
    for y, end in ((1.855,1.33),(1.046,1.12),(.224,1.06)):
        body.stroke((-1.295,y),(end,y),.344 if y>1.5 else .303)
    body.stroke((-.087,1.85),(-.087,-.632),.331,WHITE,.024)
    body.path([(-1.297,-.636),(1.491,-.636),(1.33,-1.928),(.924,-1.806)],.348)
    for x in (-1.295,-.087):
        for y in (-.636,1.855):
            body.joint((x,y), .18, WHITE)
    body.joint((1.49,-.636),.237)
    body.shell(-1.375,.995,1.082,.516,pi/2,PAINT)
    body.shell(.816,1.858,1.101,.455,.044)
    body.shell(1.404,-1.28,.798,.444,1.47,PAINT)
    # Telescoping cradle behind the open strokes, long enough at full spread.
    body.plate(FRAME,(1.043,.479,-.225),(.473,.726,.262))
    body.plate(ALLOY,(1.291,.492,-.157),(.612,.191,.24))
    body.plate(PAINT,(1.036,.496,-.071),(.218,.213,.059))
    body.plate(BRASS,(1.036,.496,-.028),(.116,.099,.049))
    for i, x in enumerate((-1.496,-.771,-.068,.62)):
        dx = -.31 if not i else .133
        body.stroke((x,-1.197),(x+dx,-1.92+i*.071),.30, WHITE)
        body.plate(PAINT, (x+dx,-1.92+i*.071,.30), (.31,.186,.11), atan2(dx,.69))
        body.plate(GLOW, (x+dx,-1.92+i*.071,.36), (.209,.051,.014), atan2(dx,.69))
        body.plate(FRAME,(x,-.968,-.21),(.153,.697,.24),atan2(dx,.69))
    return body.reactor((-.087,.224),.458), (1.781,.512), (1.459,1.79)


def cannon(body):
    # 炮 — 火 carries the ignition core. The return on 包 folds around a clear aperture.
    body.stroke((-1.184,1.927),(-1.255,-.23), .346,WHITE,.015)
    body.stroke((-1.77,1.09),(-1.972,.233),.289,PAINT)
    body.stroke((-.53,1.265),(-.785,.523),.28)
    body.path([(-1.25,-.23),(-1.476,-1.235),(-1.981,-1.94)],.353)
    body.stroke((-1.218,-.57),(-.564,-1.45),.33)
    body.stroke((.542,1.979),(-.054,.818),.323)
    body.path([(.301,1.582),(1.946,1.582),(1.81,-.893),(1.525,-.741)],.356,PAINT)
    body.path([(.255,.783),(1.057,.783),(1.057,-.109),(.239,-.109)],.288)
    body.path([(.232,.784),(.232,-1.664),(.392,-1.851),
               (1.941,-1.851),(2.045,-1.387)],.312,WHITE,.015)
    for p in ((1.946,1.582),(1.807,-.89),(.232,-.109),(.318,-1.76),(1.94,-1.85)):
        body.joint(p,.192, WHITE)
    body.shell(1.065,1.582,1.239,.464,.0,PAINT)
    body.shell(-1.201,1.397,1.074,.46,1.558)
    body.shell(1.061,-1.829,.89,.399,0,PAINT)
    for x, angle in ((-1.57,-.11),(-.923,.106)):
        body.plate(FRAME,(x,.873,-.177),(.774,.152,.227),angle)
        body.plate(BRASS,(x,.873,-.056),(.382,.059,.073),angle)
    body.plate(FRAME,(-1.62,-.142,-.219),(.734,.287,.297))
    body.plate(FRAME,(.202,.994,-.226),(.361,.316,.235))
    return body.reactor((-1.232,-.23),.436), (2.215,-.11), (1.503,1.60)


def hostile(body, guard):
    if guard:
        # 死. Armoured left gauntlet and the hook of 匕 on the right.
        body.stroke((-1.967,1.737),(1.935,1.737),.424)
        body.path([(-.833,1.714),(-1.256,.502),(-1.973,-.198)],.399)
        body.path([(-1.347,.682),(-.141,.682),(-.38,-.577),
                   (-.975,-1.376),(-1.956,-1.992)],.435)
        body.stroke((-1.406,-.211),(-.577,-.796),.36,PAINT,.021)
        body.stroke((.605,-.025),(1.899,.904),.49)
        body.path([(.587,1.291),(.587,-1.503),(.826,-1.814),
                   (1.849,-1.814),(2.003,-1.085)],.432)
        for p in ((-.833,1.737),(-1.304,.606),(-.51,-.774),(.712,-1.705)):
            body.joint(p,.252)
        eye = (.59,-.011)
        for s in SIDES:
            for j in range(3):
                x, y = s*(1.894+.112*j),1.71-.189*j
                body.plate(WHITE,(x,y,.072),(.54,.287,.597),-.41*s)
                body.plate(PAINT,(x,y,.367),(.414,.118,.051),-.41*s)
    else:
        # 尸. Asymmetric frame with its visor embedded in the lower crossbar.
        body.path([(-1.242,1.553),(1.445,1.553),(1.445,.064),(-1.276,.064)],.445)
        body.path([(-1.212,1.572),(-1.27,-.203),(-1.486,-1.028),
                   (-2.039,-1.722)],.466,WHITE,.016)
        for p in ((-1.21,1.55),(1.445,1.55),(1.445,.064),(-1.44,-.993)):
            body.joint(p,.247)
        eye = (.17,.065)
        for s in SIDES:
            body.plate(WHITE,(.16+s*.74,-.24,.012),(.35,.627,.37),-.157*s)
            body.plate(GLOW,(.16+s*.74,-.306,.211),(.078,.376,.067),-.157*s)
    x, y = eye
    body.disc(FRAME,eye,.16,.466,.456,8,pi/8)
    body.disc(PAINT,eye,.391,.391,.114,8,pi/8)
    body.disc(VOID,eye,.443,.326,.11,8,pi/8)
    for s in SIDES:
        body.plate(GLOW,(x+.179*s,y,.513),(.351,.103,.056),.267*s)
    body.plate(HOT,(x,y-.029,.551),(.082,.11,.035))


def cross_normal(points):
    p, q, r = points[:3]
    ax, ay, az = (y-x for x, y in zip(p,q))
    bx, by, bz = (y-x for x, y in zip(p,r))
    n = (ay*bz-az*by, az*bx-ax*bz, ax*by-ay*bx)
    m = sqrt(sum(x*x for x in n))
    assert m > 1e-10
    return tuple(x/m for x in n)


def save(name, surfaces, parts):
    """Write portable, indexed, flat-shaded glTF 2.0 with one node per pivot."""
    binary = bytearray()
    views, accessors, meshes = [], [], []
    nodes = [dict(name='Chassis', children=list(range(1,len(parts)+1)))]

    def encode(data, kind):
        buffer = bytearray()
        is_index = kind == 'index'
        if is_index:
            assert max(data) < 65535
            buffer.extend(pack(f'<{len(data)}H', *data))
        else:
            for point in data:
                buffer.extend(pack('<fff', *point))
        attr = dict(bufferView=len(views), count=len(data),
                    type='SCALAR' if is_index else 'VEC3',
                    componentType=5123 if is_index else 5126)
        if kind == 'position':
            attr.update(min=list(map(min,zip(*data))), max=list(map(max,zip(*data))))
        accessors.append(attr)
        views.append(dict(buffer=0, byteLength=len(buffer), byteOffset=len(binary),
                          target=34963 if is_index else 34962))
        binary.extend(buffer)
        binary.extend(b'\0' * (-len(binary) % 4))
        return len(accessors)-1

    for part in parts:
        primitives = []
        for m, faces in sorted(part.faces.items()):
            points, normals, indices = [], [], []
            for poly in faces:
                normal = cross_normal(poly)
                offset = len(points)
                points.extend(poly)
                normals.extend([normal]*len(poly))
                for k in range(2,len(poly)):
                    indices.extend([offset,offset+k-1,offset+k])
            attrs = dict(POSITION=encode(points,'position'), NORMAL=encode(normals,'normal'))
            primitives.append(dict(attributes=attrs, indices=encode(indices,'index'), material=m))
        nodes.append(dict(name=part.name, translation=part.pivot, mesh=len(meshes)))
        meshes.append(dict(name=part.name, primitives=primitives))
    doc = dict(asset=dict(version='2.0', generator='Glyph Siege chassis workshop'),
               scene=0, scenes=[dict(nodes=[0])], nodes=nodes, meshes=meshes,
               buffers=[dict(byteLength=len(binary))], bufferViews=views,
               accessors=accessors, materials=surfaces)
    raw = json.dumps(doc,separators=(',',':'),allow_nan=False).encode()
    raw += b' ' * (-len(raw) % 4)
    dest = OUT / f'{name}.glb'
    dest.write_bytes(pack('<4sIII4s', b'glTF', 2, 28+len(raw)+len(binary), len(raw), b'JSON')
                     + raw + pack('<I4s',len(binary),b'BIN\0') + binary)
    print(dest.name, dest.stat().st_size, 'bytes')


def main():
    for draft, paint, light in ((chariot,'00668F','00AEFF'),(horse,'DB5B03','FF8404'),
                                (cannon,'C3200B','FFA209')):
        body = Assembly('Armor')
        rotor, guns, jets = draft(body)
        parts = [body, rotor]
        for sign in SIDES:
            parts.append(weapon((sign*guns[0], guns[1]), sign, draft.__name__))
            parts.append(nozzle((sign*jets[0], jets[1]), sign, draft.__name__))
        save(draft.__name__,materials(paint,light),parts)
    for guard in (False, True):
        hull = Assembly('Armor')
        hostile(hull, guard)
        dark = materials('C42F17','FF2004')
        dark[WHITE]['pbrMetallicRoughness']['baseColorFactor'] = color('4A5060')+[1]
        dark[WHITE]['name'] = 'Black oxide'
        dark[ALLOY]['pbrMetallicRoughness']['baseColorFactor'] = color('963927')+[1]
        save('reaper' if guard else 'husk',dark,[hull])


if __name__ == '__main__':
    main()
