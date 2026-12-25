"""Trenches, guns and stores.  blender -b --factory-startup -P art/works.py -- [names ...]
Trench pieces are 2 m long: x along the trench, y up, +Z out of the wall towards the men. Guns look to +Z here and are turned to -Z when saved."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from guard import *
from sculpt import _me
import random
class Tube(Tube):
    """As in sculpt.py but cut off flat at both ends."""
    def __init__(s, pts, radii, look, sides=0, rings=0, **k): super().__init__(pts, radii, look, **k); s.sides = sides; s.rings = rings; s.given = len(pts); s.closed = np.linalg.norm(s.p[0] - s.p[-1]) < 1e-3
    def d(s, P):
        d, i = super().d(P)
        if s.closed: return d, i
        a, b = s.p[1] - s.p[0], s.p[-1] - s.p[-2]; return np.maximum(d, np.maximum((s.p[0] - P) @ (a / np.linalg.norm(a)), (P - s.p[-1]) @ (b / np.linalg.norm(b)))).astype(F), i
R = random.Random(4)
def wood(c, axis=0, mud=0.0):
    """Sawn timber, grain along the axis; every piece a little different."""
    c = np.asarray(c, F) * R.uniform(.72, 1.22); o = R.uniform(0, 40); f = [70, 70, 70]; f[axis] = 3.0; g = [16, 16, 16]; g[axis] = 1.2
    def look(P, *i):
        n = noise(P + o, f); m = fbm(P + o, g); r = np.broadcast_to(c, P.shape) * (.50 + .55 * n + .45 * m)[:, None]
        return mix(r, C(.075, .056, .040), step(mud + .25, mud - .1, P[:, 1] + .2 * m) * .75 if mud else 0 * n).astype(F), .16 + .1 * n
    return look
TIMBER, OLD, LOG = C(.125, .094, .066), C(.100, .082, .064), C(.078, .057, .039)
EARTH = lambda P, *i: (C(.060, .046, .034) * (.6 + .8 * fbm(P, 9.0))[:, None], .06)
def sack():
    """Burlap, stained; paler where it is stretched."""
    c = C(.178, .158, .116) * R.uniform(.78, 1.15); o = R.uniform(0, 40)
    return lambda P, *i: (np.broadcast_to(c, P.shape) * (.55 + .55 * fbm(P + o, 7.0) + .30 * noise(P + o, (150, 150, 150)))[:, None], .08)
def bag(x, y, z, turn=0.0, tilt=0.0, l=.52, h=.175, d=.30):
    o = R.uniform(0, 40)
    b = Box((x, y, z), (l, h, d), sack(), (tilt + R.uniform(-4, 4), turn + R.uniform(-6, 6), R.uniform(-4, 4)), r=min(h, d) * .47, k=.006,
               detail=lambda u, P: .020 * (fbm(P + o, 9.0) - .5) - .012 * step(.80, .97, np.abs(u[:, 0])) + .010 * step(.10, .0, np.abs(np.abs(u[:, 0]) - .93)))
    b.soft = True; return b
def rust(paint, amt=.5):
    def look(P, *i):
        n = fbm(P + 4, (5, 3, 5)); s = noise(P, (40, 5, 40)); f = fbm(P, 30.0); t = step(.62 - amt * .3, .72 - amt * .3, n * .7 + s * .3); r = mix(C(.105, .046, .023), C(.058, .032, .022), f)
        return mix(np.broadcast_to(paint, P.shape) * (.7 + .5 * s)[:, None], r, t).astype(F), .40 - .25 * t
    return look
def cast(P, *i):      # poured concrete: shuttering marks, stains running down
    n = fbm(P, 6.0); s = noise(P, (14, 1.4, 14)); return (C(.140, .136, .126) * (.62 + .40 * n + .28 * s)[:, None] * (1 - .25 * step(.03, .0, np.abs((P[:, 1] * 4.0) % 1.0 - .5) * .25))[:, None]).astype(F), .12
GREY, GREEN, IRON = C(.105, .115, .110), C(.088, .100, .066), paintwork(C(.060, .062, .064), .8)
PLATE = rust(GREY, .35); GUN = paintwork(C(.070, .078, .070), .9); GUNG = paintwork(C(.085, .098, .062), .9)
def bolt(x, y, z, r=.018): return Ell((x, y, z), (r, r, r * .7), IRON, k=.003)      # only baked on
def part(name, shapes, tris=0, vox=0, make=plain, **k): return dict(name=name, shapes=shapes, id=0, tris=0, make=make, **k)
def pole(a, b, r, look, **k): return Tube([a, b], [r, r], look, k=.004, **k)

# ---------- trench walls: foot at y 0, 1.75 m high; what is behind z 0 is in the earth
def wall_a():
    s = [Box((R.uniform(-.02, .02), .10 + .213 * i, -.03 + R.uniform(-.014, .014)), (2.06, .200, .055), wood(TIMBER, 0, .15), (R.uniform(-2, 2), 0, R.uniform(-.7, .7)), r=.008) for i in range(8)]
    for x in (-.52, .50): s.append(Tube([(x, -.15, .055), (x + .02, .9, .055), (x, 1.90, .05)], [(.066, .066), (.060, .060), (.054, .054)], wood(LOG, 1, .15), detail=lambda t, a, P: .010 * (noise(P, (18, 5, 18)) - .5)))
    s += [bolt(x + d, .10 + .213 * i, .0, .010) for x in (-.62, .60) for d in (0,) for i in range(8)]
    return [part('w', s[:8], make=sheet([(-.02, 0), (1.76, 0)], -1.03, 1.03, 4, 8)), part('p', s[8:])]
def wall_b():
    return [part('w', [bag(-.80 + .515 * j + (.24 if i % 2 else 0) + R.uniform(-.03, .03), .075 + .163 * i, -.05 + R.uniform(-.025, .025), 0) for i in range(11) for j in range(4)] + [Box((0, .9, -.14), (2.2, 2.0, .16), EARTH, r=.02)], make=sheet([(-.02, .05), (1.80, .05)], -1.02, 1.02, 16, 12))]
def wall_c():
    s = []
    for k, x in enumerate((-.50, .50)):
        o = R.uniform(-.03, .03); s.append(Box((x, .90 + o, -.03 + .016 * k), (1.10, 1.86, .030), rust(GREY, .55 + .35 * k), (0, 0, R.uniform(-.8, .8)), r=.006, detail=lambda u, P: .020 * np.sin(P[:, 0] * 2 * pi / .125) * np.sign(P[:, 2] + .03)))
    for x in (-.70, .30): s += [Box((x, .86, .035), (.085, 2.05, .018), IRON, r=.004), Box((x + .036, .86, .062), (.014, 2.05, .070), IRON, r=.004)]
    s += [Box((0, 1.22, .055), (2.06, .115, .05), rust(GREEN, .5), r=.006), Box((0, .30, .055), (2.06, .115, .05), rust(GREEN, .7), r=.006)]
    return [part('w', s[:2], make=sheet([(-.02, 0), (1.80, 0)], -1.03, 1.03, 6, 2)), part('p', s[2:])]
# ---------- what lies on the edge: y 0 the edge, z 0 its middle, men on the +Z side
def lip_a(): return [part('l', [bag(-.76 + .50 * j + (.22 if i else 0), .06 + .155 * i, .02 + R.uniform(-.04, .04) - .04 * i, 0) for i in range(2) for j in range(4)] + [bag(-.72 + .52 * j, .05, -.30, 90 * (j % 2)) for j in range(4)], 170, .017)]
def lip_b(): return [part('l', [bag(-.80 + .33 * j, .06, .05, 90, l=.55) for j in range(6)] + [bag(-.72 + .51 * j, .215, -.02, 0) for j in range(4)] + [bag(-.70 + .55 * j, .05, -.42, 0) for j in range(4)], 210, .017)]
def lip_c():
    s = [Box((0, .03, -.05), (2.04, .30, .42), cast, (-4, 0, 0), r=.030, detail=lambda u, P: .010 * (fbm(P, 9.0) - .5)), Box((0, .185, .10), (2.04, .02, .06), IRON, r=.004)] + [Box((x, .20, -.10), (.05, .10, .24), IRON, r=.006) for x in (-.8, 0, .8)]
    return [part('l', s + [bag(-.55, .235, -.08, 4), bag(.42, .235, -.10, -6)], 150)]
# ---------- the step the men stand on: y 0 its top, z from the wall (-.75) to the walkway (.60)
def step_a():
    s = [Box((R.uniform(-.03, .03), -.022 + R.uniform(-.006, .006), -.64 + .232 * i), (2.06, .045, .215), wood(OLD, 0), (0, 0, 0), r=.007) for i in range(6)]
    s += [Box((0, -.15 - .215 * i, .55 + R.uniform(-.012, .012)), (2.06, .20, .045), wood(TIMBER, 0, -.45), (0, 0, R.uniform(-.8, .8)), r=.007) for i in range(4)] + [pole((x, -.95, .60), (x, -.03, .60), .050, wood(LOG, 1, -.5)) for x in (-.68, .62)]
    return [part('s', s, 150)]
def step_b():
    s = [bag(-.80 + .515 * j + (.24 if i % 2 else 0), -.83 + .165 * i, .46 + R.uniform(-.03, .03), 0) for i in range(5) for j in range(4)] + [Box((R.uniform(-.05, .05), -.03, -.60 + .285 * i), (2.04, .05, .27), wood(OLD, 0), (0, R.uniform(-.6, .6), 0), r=.008) for i in range(5)]
    return [part('riser', s[:20] + [Box((0, -.45, .36), (2.2, 1.0, .20), EARTH, r=.02)], make=sheet([(-.95, .62), (-.06, .62)], -1.02, 1.02, 16, 6)), part('s', s[20:25])]
def step_c():
    HOLE = lambda P, *i: (mix(C(.115, .112, .105), C(.012, .011, .010), step(.36, .30, np.abs((P[:, 0] * 14) % 1 - .5)) * step(.40, .34, np.abs((P[:, 2] * 7) % 1 - .5))), .5)
    s = [Box((0, -.02, -.08), (2.04, .035, 1.26), HOLE, r=.004), Box((0, -.02, .575), (2.06, .075, .045), IRON, r=.005), Box((0, -.50, .52), (2.04, .92, .10), cast, (4, 0, 0), r=.015)] + [Box((x, -.45, .59), (.07, .90, .05), rust(GREEN, .5), (4, 0, 0), r=.005) for x in (-.9, .1)]
    return [part('s', s, 110)]
def board():      # duckboards: the walkway behind the step
    return [part('b', [Box((0, .03, z), (2.04, .06, .06), wood(LOG, 0), r=.008) for z in (-.20, .20)] + [Box((-.93 + .169 * i, .075 + R.uniform(-.004, .004), R.uniform(-.015, .015)), (.115, .028, .60), wood(OLD, 2), (0, R.uniform(-3, 3), R.uniform(-1.5, 1.5)), r=.006) for i in range(12)], 190, .011)]

# ---------- machine guns: origin = the middle of the gun, grips at z -.84, 1.1 m above what they stand on
def grips(z=-.84, x=.09, y=-.05): return [pole((x * m, y - .075, z), (x * m, y + .075, z), .019, DARK) for m in (-1, 1)] + [Box((0, y + s * .085, z + .05), (x * 2 + .05, .022, .10), IRON, r=.005) for s in (-1, 1)]
def belt(z, x0, x1, y0, y1, n=11):
    L = lambda P, t, a: (mix(C(.40, .27, .085), C(.02, .017, .012), step(.24, .34, np.abs((t * n) % 1 - .5))), .7)
    return [Tube([(x0, y0, z), (x0 + (x1 - x0) * .35, max(y0, y1) + .045, z), (x0 + (x1 - x0) * .75, (y0 + y1) / 2 + .02, z), (x1, y1, z)], [(.068, .014)] * 4, L, side=(0, 0, 1), sides=4, k=.002, detail=lambda t, a, P: -.006 * step(.24, .34, np.abs((t * n) % 1 - .5)))]
def legs(spread=.62, back=-.75, top=-.16, r=.024):
    return [pole((0, top, .02), (spread * m, -1.10, .55), r, GUN) for m in (-1, 1)] + [pole((0, top, -.02), (0, -1.10, back), r, GUN), Ell((0, top, 0), (.075, .075, .075), IRON)] + [Box((spread * m, -1.09, .56), (.12, .03, .12), IRON, r=.006) for m in (-1, 1)] + [Box((0, -1.09, back), (.14, .03, .12), IRON, r=.006), pole((-spread * .55, -.75, .32), (spread * .55, -.75, .32), .012, IRON)]
def mg_a():      # water-cooled: a fat ribbed jacket, a hose to a can, belt from a box
    rib = lambda s, a, P: .007 * np.sin(P[:, 2] * 2 * pi / .062)
    s = [Box((0, .0, -.40), (.150, .235, .66), GUN, r=.012), Box((0, .125, -.44), (.120, .035, .50), GUN, r=.008), Box((0, .01, -.745), (.170, .200, .04), IRON, r=.006), Tube([(0, .02, -.06), (0, .02, .78)], [.092, .092], GUNG, detail=rib, k=.003), Tube([(0, .02, -.10), (0, .02, -.03)], [.104, .104], IRON, k=.003), Tube([(0, .02, .76), (0, .02, .83)], [.100, .100], IRON, k=.003),
         Tube([(0, .02, .80), (0, .02, 1.12)], [.030, .030], STEEL), Tube([(0, .02, 1.08), (0, .02, 1.24)], [.040, .066], IRON, k=.003), Box((0, .175, -.62), (.012, .11, .04), IRON, r=.003), Box((0, .15, .74), (.012, .07, .03), IRON, r=.003), Box((.105, .03, -.30), (.05, .06, .16), IRON, r=.006), Tube([(0, -.07, .70), (.10, -.30, .66), (.22, -.62, .60), (.36, -.93, .50)], [.015] * 4, DARK)]
    return [part('gun', s, 330, .010, share=1.4), part('hand', grips() + belt(-.30, .09, .30, .03, -.08), 200, .007, share=1.2), part('stand', legs() + [Box((.36, -1.0, .46), (.16, .20, .22), GUNG, r=.02), Box((.36, -.17, -.30), (.17, .20, .30), GUNG, r=.010), Box((.36, -.075, -.30), (.18, .02, .31), GUNG, r=.005), pole((0, -.18, -.10), (.36, -.24, -.28), .014, IRON)], 210, .012)]
def mg_b(stand=False):      # the big square one: slab sides, vented shroud, brake with ports, drum underneath
    def VENT(P, *i): c, g = GUNG(P); t = step(.32, .26, np.abs((P[:, 2] * 8.5) % 1 - .5)) * step(.035, .028, np.abs(P[:, 1] - .03)); return mix(c, C(.006, .006, .006), t), g
    s = [Box((0, .0, -.36), (.250, .300, .74), GUNG, r=.016), Box((0, .165, -.40), (.170, .060, .52), GUNG, r=.012), Box((0, -.03, -.745), (.20, .22, .04), IRON, r=.006), Box((0, .03, .30), (.190, .190, .62), VENT, r=.022), Box((0, .03, .62), (.215, .215, .05), IRON, r=.010), Tube([(0, .03, .60), (0, .03, 1.02)], [.050, .050], STEEL), Box((0, .03, 1.10), (.150, .130, .24), IRON, r=.020),
         Box((0, .03, 1.225), (.07, .07, .03), lambda P, *i: (C(.004, .004, .004), .1), r=.004), Tube([(0, -.13, .02), (0, -.13, .55)], [.030, .030], IRON), Box((0, .215, -.30), (.05, .05, .30), IRON, r=.006)] + [Box((.077 * m, .03, 1.06 + .07 * q), (.02, .08, .030), lambda P, *i: (C(.004, .004, .004), .1), r=.003) for m in (-1, 1) for q in (0, 1)] + [bolt(.128 * m, y, z) for m in (-1, 1) for y in (-.11, .11) for z in (-.66, -.36, -.06)]
    s2 = [Tube([(.13, -.05, -.26), (.40, -.05, -.26)], [.185, .185], GUN, side=(0, 1, 0), k=.004), Tube([(.38, -.05, -.26), (.415, -.05, -.26)], [.10, .10], BRASS, side=(0, 1, 0), k=.003)]
    st = [pole((0, -1.02, -.05), (0, -.16, -.05), .062, GUN), Box((0, -.17, -.05), (.20, .10, .26), IRON, r=.010), Tube([(0, -1.10, -.05), (0, -.98, -.05)], [.16, .09], IRON)] + [Box((math.sin(a) * .34, -1.06, -.05 + math.cos(a) * .34), (.11, .07, .62), GUN, (0, math.degrees(a), 0), r=.010) for a in (.7, -.7, pi)]
    return [part('gun', s, 420, .011, share=1.4), part('hand', grips() + s2, 160, .009)] if not stand else [part('stand', st, 140, .012)]
def mg_b_stand(): return mg_b(True)      # by itself: it stays when the gun tips up or is carried off
def mg_c():      # two light barrels behind a plate
    s = [Box((0, .0, -.36), (.300, .180, .70), GUN, r=.012), Box((0, .01, -.745), (.24, .18, .04), IRON, r=.006)]
    for m in (-1, 1): s += [Tube([(.085 * m, .02, -.02), (.085 * m, .02, .70)], [.047, .047], GUN, detail=lambda s_, a, P: -.018 * step(.30, .22, np.abs((P[:, 2] * 11) % 1 - .5)) * step(.55, .75, np.abs(np.cos(a * 2))), k=.003), Tube([(.085 * m, .02, .68), (.085 * m, .02, 1.10)], [.021, .021], STEEL), Tube([(.085 * m, .02, 1.05), (.085 * m, .02, 1.20)], [.032, .036], IRON, k=.003), Box((.085 * m, .11, -.34), (.10, .05, .46), GUNG, r=.008)]
    def SHIELD(P, *i): c, g = rust(GREY, .25)(P); return mix(c, C(.38, .36, .31) * .9, step(.012, .006, np.abs(np.abs(P[:, 0] + P[:, 1] * .0 - .36) - .035)) * step(.20, .16, np.abs(P[:, 1] - .05)) * .9), g
    sh = [Box((.27 * m, .06, .10), (.40, .62, .022), SHIELD, (-9, 18 * m, 0), r=.006) for m in (-1, 1)] + [Box((0, -.17, .145), (.26, .20, .022), SHIELD, (-9, 0, 0), r=.006), Box((0, .285, .11), (.26, .17, .022), SHIELD, (-9, 0, 0), r=.006)] + [bolt(x * m, y, .12 - .055 * (x > .3)) for m in (-1, 1) for x, y in ((.14, .30), (.42, .30), (.14, -.18), (.42, -.18))]
    return [part('gun', s, 340, .010, share=1.3), part('shield', sh, 110, .010), part('hand', grips() + belt(-.32, .16, .36, .02, -.10, 9) + belt(-.32, -.16, -.36, .02, -.10, 9), 260, .007), part('stand', legs(.58, -.78) + [Box((.42 * m, -.20, -.32), (.16, .20, .28), GUNG, r=.010) for m in (-1, 1)] + [pole((-.40, -.26, -.30), (.40, -.26, -.30), .014, IRON)], 200, .012)]

# ---------- mortars: y 0 the ground, muzzle 1.42 m up, fired towards +Z
def mortar_a():
    a, b = np.array((0, .08, -.36)), np.array((0, 1.42, .40)); d = (b - a) / np.linalg.norm(b - a)
    s = [Tube([a, a + d * .5, b], [.074, .070, .066], GUN), Tube([b - d * .05, b + d * .01], [.082, .082], IRON, k=.003), Tube([a + d * .52, a + d * .60], [.088, .088], IRON, k=.003), Ell(a, (.09, .09, .09), IRON), Tube([b, b + d * .012], [.055, .055], lambda P, *i: (C(.004, .004, .004), .1), k=.002)]
    st = [pole(a + d * 1.02, (.40 * m, .02, .62), .021, GUN) for m in (-1, 1)] + [pole((-.23, .55, .46), (.23, .55, .46), .012, IRON), Tube([(0, .60, .47), (0, 1.0, .20)], [.018, .018], STEEL), pole((-.10, .98, .20), (.18, .98, .20), .013, IRON), Tube([(.085, .98, .20), (.105, .98, .20)], [.055, .055], IRON, side=(0, 1, 0)), Box((0, .03, -.38), (.62, .06, .46), GUN, (-6, 0, 0), r=.012), Box((0, .075, -.38), (.10, .05, .42), IRON, (-6, 0, 0), r=.008), Box((0, .075, -.38), (.56, .05, .08), IRON, (-6, 0, 0), r=.008)]
    return [part('tube', s, 170, .011, share=1.2), part('stand', st, 200, .011)]
def mortar_b():
    a, b = np.array((0, .30, -.20)), np.array((0, 1.42, .43)); d = (b - a) / np.linalg.norm(b - a)
    s = [Tube([a, a + d * .4, b], [.150, .142, .128], GUNG), Tube([b - d * .10, b + d * .01], [.152, .152], IRON, k=.003), Tube([a + d * .22, a + d * .34], [.170, .170], IRON, k=.004), Tube([a + d * .66, a + d * .72], [.150, .150], IRON, k=.004), Ell(a, (.16, .16, .16), IRON), Tube([b, b + d * .014], [.108, .108], lambda P, *i: (C(.004, .004, .004), .1), k=.002)] + [Tube([a + d * .1 + C(.13 * m, .10, -.05), a + d * .75 + C(.13 * m, .10, -.05)], [.032, .032], STEEL) for m in (-1, 1)]
    st = [Box((.24 * m, .36, -.05), (.06, .58, .62), GUNG, r=.012, taper=.45) for m in (-1, 1)] + [Box((x, .06, .0), (.17, .12, 1.36), wood(TIMBER, 2), r=.012) for x in (-.32, 0, .32)] + [Box((0, .115, z), (.86, .05, .11), IRON, r=.006) for z in (-.46, .46)] + [Tube([(.28 * m, .40, -.02), (.33 * m, .40, -.02)], [.13, .13], IRON, side=(0, 1, 0)) for m in (-1, 1)] + [Tube([(.33, .40, -.02), (.40, .40, -.02)], [.03, .03], BRASS, side=(0, 1, 0))]
    return [part('tube', s, 240, .012, share=1.2), part('stand', st, 220, .012)]

# ---------- field guns. The barrel is a piece of its own (it is laid and runs back): origin 1.5 m above the ground
BORE = lambda P, *i: (C(.004, .004, .004), .1)
def field_a_tube():
    s = [Tube([(0, 0, -.55), (0, 0, .4), (0, 0, 1.6), (0, 0, 3.4)], [.170, .160, .118, .088], GUN, n=8), Tube([(0, 0, 3.28), (0, 0, 3.48)], [.112, .112], IRON, k=.003), Tube([(0, 0, 3.48), (0, 0, 3.495)], [.060, .060], BORE, k=.002), Tube([(0, 0, 1.40), (0, 0, 1.52)], [.135, .135], IRON, k=.003), Box((0, 0, -.66), (.38, .36, .34), IRON, r=.020), Box((.20, .02, -.70), (.07, .10, .16), STEEL, r=.01), Tube([(0, .24, -.50), (0, .24, 1.35)], [.075, .075], GUNG, k=.004), Tube([(0, -.21, -.45), (0, -.21, 1.65)], [.085, .085], GUNG, k=.004)] + [Box((0, .03, z), (.26, .52, .07), GUNG, r=.015) for z in (-.30, .55, 1.28)]
    return [part('tube', s, 380, .018)]
def wheel(x, r, look, spokes, w=.09):
    o = []
    ring = [(x, r + math.sin(a) * (r - .045), math.cos(a) * (r - .045)) for a in np.linspace(0, 2 * pi, 17)]
    o += [Tube(ring, [(w * .5, .050)] * 17, IRON, side=(1, 0, 0), n=32), Tube([(x - .11, r, 0), (x + .11, r, 0)], [.095, .080], IRON, side=(0, 1, 0))]
    return o + [pole((x, r, 0), (x, r + math.sin(a) * (r - .07), math.cos(a) * (r - .07)), .031, look, n=2) for a in np.linspace(0, 2 * pi, spokes + 1)[:-1] + .2]
def field_a():      # spoked wheels, a plain riveted shield, one long trail
    SH = rust(GREY, .30); s = [Box((.62 * m, 1.32, .52), (.94, 1.45, .030), SH, (-7, -6 * m, 0), r=.008) for m in (-1, 1)] + [Box((0, .86, .56), (.40, .52, .03), SH, r=.006)] + [bolt(x * m, y, .555 - .10 * (y - 1.3) * 1.2, .020) for m in (-1, 1) for x in (.25, .62, 1.0) for y in (.70, 1.30, 1.92)]
    b = [Box((.17 * m, .95, -1.25), (.10, .24, 3.1), GUNG, (-13, 0, 0), r=.014) for m in (-1, 1)] + [Box((0, .42, -2.70), (.55, .40, .08), IRON, (18, 0, 0), r=.010), pole((-.95, .68, 0), (.95, .68, 0), .070, IRON, side=(0, 1, 0)), Box((0, .98, .02), (.46, .46, .62), GUNG, r=.02), Box((.27, 1.18, -.12), (.07, .60, .34), GUNG, r=.02), Box((-.27, 1.18, -.12), (.07, .60, .34), GUNG, r=.02), Box((0, .62, -1.9), (.36, .05, .30), wood(TIMBER, 0), (-13, 0, 0), r=.008)]
    return [part('shield', s, 130, .016), part('trail', b, 170, .018), part('wheels', wheel(-.98, .68, wood(TIMBER, 1), 10) + wheel(.98, .68, wood(TIMBER, 1), 10), 420, .015, share=.8)]
def field_b_tube():
    s = [Tube([(0, 0, -.45), (0, 0, .7), (0, 0, 1.9), (0, 0, 3.55)], [.215, .205, .150, .122], GUNG, n=8), Box((0, 0, 3.72), (.36, .30, .46), IRON, r=.035), Tube([(0, 0, 3.93), (0, 0, 3.965)], [.090, .090], BORE, k=.002), Tube([(0, 0, 1.75), (0, 0, 2.05)], [.185, .185], IRON, k=.004), Box((0, 0, -.68), (.52, .48, .46), IRON, r=.025), Box((0, .02, -.93), (.30, .30, .06), STEEL, r=.01)] + [Tube([(.21 * m, .22, -.40), (.21 * m, .22, 1.70)], [.078, .078], GUN, k=.004) for m in (-1, 1)] + [Box((0, .08, z), (.62, .46, .10), GUN, r=.02) for z in (-.20, .80, 1.55)] + [Box((.185 * m, 0, 3.62 + .16 * q), (.04, .16, .07), BORE, r=.003) for m in (-1, 1) for q in (0, 1)]
    return [part('tube', s, 420, .020)]
def field_b():      # heavy and square: solid wheels, angled armour, a trail like a box
    SH = lambda P, *i: (lambda c, g: (mix(c, C(.36, .33, .26), step(.05, .03, np.abs(np.abs(P[:, 0]) - .98)) * step(1.05, 1.15, P[:, 1]) * step(1.75, 1.65, P[:, 1]) * .8), g))(*rust(GREEN, .30)(P))
    s = [Box((.66 * m, 1.42, .55), (.80, 1.25, .055), SH, (-14, -20 * m, 0), r=.012) for m in (-1, 1)] + [Box((.66 * m, .74, .62), (.72, .34, .05), SH, (10, -20 * m, 0), r=.012) for m in (-1, 1)] + [Box((0, 2.02, .33), (.60, .26, .05), SH, (-24, 0, 0), r=.010)] + [bolt(x * m, y, .64 - (x - .3) * .36 - (y - 1.4) * .25, .026) for m in (-1, 1) for x in (.36, .98) for y in (.90, 1.42, 1.92)]
    b = [Box((0, .70, -1.35), (.50, .42, 2.9), GUNG, (-11, 0, 0), r=.03), Box((0, .30, -2.75), (.95, .42, .12), IRON, (20, 0, 0), r=.015), Box((0, .86, .0), (.72, .62, .90), GUNG, r=.03), Box((.35, 1.25, -.10), (.09, .74, .52), GUNG, r=.03), Box((-.35, 1.25, -.10), (.09, .74, .52), GUNG, r=.03), Box((.37, .92, -1.4), (.22, .20, .80), GUN, (-11, 0, 0), r=.015)] + [Box((0, .92 - .19 * (q * .55), -1.0 - .55 * q), (.54, .03, .06), IRON, (-11, 0, 0), r=.004) for q in range(3)]
    w = []
    for m in (-1, 1): w += [Tube([(.80 * m, .62, 0), (1.08 * m, .62, 0)], [.62, .62], DARK, side=(0, 1, 0), detail=lambda s, a, P: .022 * step(.30, .22, np.abs((a * 11 / pi) % 1 - .5)), k=.004), Tube([(1.06 * m, .62, 0), (1.115 * m, .62, 0)], [.40, .36], PLATE, side=(0, 1, 0), k=.004), Tube([(1.10 * m, .62, 0), (1.16 * m, .62, 0)], [.13, .12], IRON, side=(0, 1, 0), k=.004)] + [bolt(1.115 * m, .62 + .25 * math.sin(a), .25 * math.cos(a), .030) for a in np.linspace(0, 2 * pi, 7)[:-1]]
    return [part('shield', s, 150, .018), part('trail', b, 170, .020), part('wheels', w, 260, .018, share=.8)]

# ---------- stores
def crate():
    MARK = lambda P, *i: (lambda c, g: (mix(c, C(.42, .39, .30), step(.012, .006, np.abs(np.abs(P[:, 0]) - .13)) * step(.10, .08, np.abs(P[:, 1] - .22)) * .8), g))(*wood(C(.115, .120, .070), 0)(P))
    return [part('c', [Box((0, .21, 0), (.80, .36, .46), MARK, r=.010, detail=lambda u, P: -.007 * step(.018, .008, np.abs(P[:, 1] % .12 - .06)))] + [Box((x, .21, 0), (.065, .40, .50), wood(OLD, 1), r=.007) for x in (-.30, .30)] + [Tube([(.41 * m, .25, -.09), (.45 * m, .22, 0), (.41 * m, .25, .09)], [.012] * 3, wood(C(.30, .26, .18), 2)) for m in (-1, 1)] + [Box((0, .405, 0), (.78, .03, .44), wood(OLD, 0), r=.006)], 90, .012)]
def shells():
    s = [Box((0, .035, 0), (.95, .07, .50), wood(OLD, 0), r=.008)]
    for i in range(6):
        for j in range(3): x, z = -.38 + .152 * i, -.15 + .15 * j; s += [Tube([(x, .07, z), (x, .42, z)], [.058, .058], BRASS, k=.003, n=4), Tube([(x, .42, z), (x, .56, z), (x, .66, z)], [.055, .044, .012], GUNG, k=.003, n=6)]
    return [part('s', s, 380, .014)]
def stack():      # round a gun: in place of a block 1.4 wide, 1.1 high, 0.7 deep, origin its middle
    s = [bag(-.47 + .49 * j + (.12 if i % 2 else -.08), -.46 + .175 * i, z, 0 if i % 3 else 12) for i in range(6) for j in range(3) for z in (.17, -.17)]; back = Box((0, -.05, 0), (1.25, 1.0, .42), EARTH, r=.02); back.baked = True
    return [part('s', s + [back])]
def roof():      # over a dugout, 4.2 by 4.6 m: logs, boards across, sandbags round the edge
    s = [Tube([(-2.15, -.10, z), (2.15, -.10, z)], [.095, .095], wood(LOG, 0), side=(0, 1, 0), sides=6) for z in (-2.0, -.7, .7, 2.0)] + [Box((-1.93 + .43 * i, .02 + R.uniform(-.01, .01), 0), (.415, .05, 4.6), wood(OLD, 2), (0, R.uniform(-.5, .5), 0), r=.008) for i in range(10)]
    e = [bag(-1.8 + .72 * i, .12, 2.1 * m, 0, l=.70, h=.19, d=.36) for m in (-1, 1) for i in range(6)] + [bag(1.95 * m, .12, -1.45 + .72 * i, 90, l=.70, h=.19, d=.36) for m in (-1, 1) for i in range(5)] + [bag(-1.0 + .9 * (i % 3), .13, -.6 + .8 * (i // 3), 30 * i, l=.70, h=.19, d=.36) for i in range(6)]
    return [part('r', s), part('bags', e)]
def deck():      # what a machine gun and its gunner stand on: y 0 under the gun's feet, the gunner 9 cm lower behind it (+Z)
    s = [Box((0, -.03 + R.uniform(-.004, .004), -.58 + .24 * i), (2.10 + R.uniform(-.06, .06), .06, .228), wood(OLD, 0), (0, R.uniform(-.6, .6), 0), r=.006) for i in range(6)]
    s += [Box((R.uniform(-.02, .02), -.12 + R.uniform(-.004, .004), .86 + .24 * i), (2.10 + R.uniform(-.06, .06), .06, .228), wood(OLD, 0), (0, R.uniform(-.6, .6), 0), r=.006) for i in range(4)]
    return [part('d', s + [Box((x, -.20, .53), (.11, .10, 2.44), wood(LOG, 2), r=.006) for x in (-.93, .93)])]
def trestle():      # 1 m high, pulled to the height that is needed; y 0 the top
    return [part('t', [Tube([(x, 0, 0), (x, -1.0, 0)], [.065, .065], wood(LOG, 1), sides=6) for x in (-.93, .93)] + [Box((0, -.5, .06), (2.0, .10, .035), wood(OLD, 0), (0, 0, 22), r=.005)])]
def stump(): return [part('s', [Tube([(0, -.25, 0), (0, .05, 0), (0, .30, 0)], [.26, .20, .185], wood(C(.095, .070, .048), 1), sides=8, detail=lambda t, a, P: .02 * np.sin(a * 5 + 1)), Tube([(0, .29, 0), (.0, .315, 0)], [.165, .165], lambda P, *i: (C(.26, .19, .115) * (.7 + .4 * np.sin(np.hypot(P[:, 0], P[:, 2]) * 190))[:, None], .1), sides=8)])]
def picket():      # a screw picket for the wire
    return [part('p', [Tube([(0, -.75, 0), (0, .68, 0)], [.022, .022], IRON, sides=4)] + [Tube([(0, y, 0), (.05, y + .04, 0), (.0, y + .08, .01)], [.012] * 3, IRON, sides=3) for y in (-.20, .15, .55)])]
def door():      # into a dugout: y 0 the floor, faces +Z
    s = [Box((.62 * m, .82, 0), (.17, 1.70, .20), wood(LOG, 1, .1), r=.018) for m in (-1, 1)] + [Box((0, 1.74, 0), (1.72, .19, .24), wood(LOG, 0), r=.018), Box((0, .82, -.18), (1.15, 1.66, .06), lambda P, *i: (C(.006, .005, .004), .05), r=.01)] + [Box((-.30 + R.uniform(-.01, .01), 1.02, -.04), (.50, 1.25, .035), cloth(C(.10, .105, .075)), (3, 0, 2), r=.012, detail=lambda u, P: .016 * np.sin(P[:, 0] * 34 + 2 * P[:, 1]))]
    return [part('d', s, 120, .016), part('bags', [bag(-.76 + .51 * j + (.2 if i else 0), 1.92 + .165 * i, -.02 - .05 * i, 0) for i in range(2) for j in range(4)] + [bag(.92 * m, .10 + .165 * i, -.02, 70) for m in (-1, 1) for i in range(5)], 260, .018)]

# ---------- canvas
class Skin(Shape):
    """A surface y = f(x, z): solid below it (a tent), or a cloth of the given thickness."""
    def __init__(s, f, half, look, foot=None, thick=.02, detail=None): s.f = f; s.half = half; s.look = look; s.foot = foot; s.thick = thick; s.detail = detail; s.k = .004; s.lo = C(-half[0] - .1, -3 if foot is not None else -1, -half[1] - .1); s.hi = C(half[0] + .1, 3, half[1] + .1)
    def d(s, P):
        x, y, z = P.T; g = y - s.f(x, z); e = .02; sl = (s.f(x + e, z) - s.f(x - e, z)) / (2 * e); r = 1 / np.sqrt(1 + sl * sl); r = np.maximum(r, .3)
        d = g * r if s.foot is not None else np.abs(g * r) - s.thick
        if s.detail: d = d - s.detail(x, y, z)
        return np.maximum(d, np.maximum(np.abs(x) - s.half[0], np.abs(z) - s.half[1])).astype(F), ()
TW, TL, EAVE, RIDGE = 2.0, 2.5, .62, 2.6
def roof_y(x, z):
    t = np.clip(np.abs(x) / TW, 0, 1); h = RIDGE - .13 * (1 - (z / TL) ** 2); return h - (h - EAVE) * t - (.13 + .05 * np.cos(z * 2.5)) * np.sin(pi * t)
def canvas(P, *i):
    x, y, z = P.T; n = fbm(P, 2.2); w = noise(P, (160, 160, 160)); run = noise(P, (9, 1.0, 9)); c = np.broadcast_to(C(.205, .188, .132), P.shape) * (.62 + .42 * n + .16 * w + .22 * run)[:, None]
    seam = step(.030, .010, np.abs((z + 5) % 1.25 - .625)) * (np.abs(z) < TL - .03); c = c * (1 - .38 * seam)[:, None]; c = mix(c, C(.080, .060, .042), step(.75, .05, y + .5 * n - .2) * .8)      # mud splashed up the walls
    end = np.abs(z) > TL - .03; slit = end & (z > 0) & (np.abs(x + .05) < .42 * (1 - y / 2.15)) & (y < 2.0); edge = end & (np.abs(np.abs(x + .05) - .46 * (1 - y / 2.25)) < .05) & (y < 2.1)
    c = mix(c, C(.150, .135, .095) * 1.6, edge * .6); c = mix(c, C(.010, .009, .007), slit * 1.0); return c.astype(F), .06
def tent_mesh(nz, ts):
    def make(shapes):
        x = [-t * TW for t in ts] + [t * TW for t in ts[::-1] if t]; zs = np.linspace(-TL, TL, nz + 1); ring = lambda z: [(-TW, -.6, z)] + [(a, float(roof_y(np.array(a), np.array(z))), z) for a in x] + [(TW, -.6, z)]; V = [p for z in zs for p in ring(z)]; m = len(x) + 2
        Q = [(k * m + i, k * m + m + i, k * m + m + i + 1, k * m + i + 1) for k in range(nz) for i in range(m - 1)]; o = len(V); V += V[:m] + V[nz * m:nz * m + m]; Q += [tuple(range(o, o + m)), tuple(range(o + 2 * m - 1, o + m - 1, -1))]; return _me(V, Q)
    return make
def tent():
    s = [Skin(roof_y, (TW, TL), canvas, foot=0, detail=lambda x, y, z: .012 * (fbm(np.stack([x, y * .5, z], 1), 4.0) - .5) + .006 * np.sin(z * 9 + 3 * y))]
    r = [pole((0, -.3, z), (0, 2.86, z), .035, wood(LOG, 1), sides=6) for z in (-TL - .03, TL + .03)]
    for m in (-1, 1):
        for z in (-2.3, -.8, .8, 2.3): r += [pole((m * TW, EAVE + .02, z), (m * 2.85, -.10, z * 1.06), .010, C(.20, .17, .11), sides=3), pole((m * 2.80, .14, z * 1.06), (m * 2.92, -.35, z * 1.06), .024, wood(LOG, 1), sides=4)]
        r.append(pole((0, 2.6, m * TL), (0, -.05, m * 4.1), .010, C(.20, .17, .11), sides=3))
    return [part('c', s, make=tent_mesh(8, (1, .75, .5, .25, 0))), part('r', r)]
def tent_far(): return [part('c', tent()[0]['shapes'], make=tent_mesh(1, (1, .5, 0)))]
def awn_y(x, z): return -.17 * np.abs(np.sin((x / 3 + 1) * pi)) ** 1.0 * (.5 + .5 * np.cos(z / 2.3 * pi / 2)) - .10 * (1 - (z / 2.3) ** 2) + .05
def awning_look(P, *i):
    x, y, z = P.T; n = fbm(P, 2.0); w = noise(P, (150, 150, 150)); c = np.broadcast_to(C(.40, .37, .285), P.shape) * (.60 + .45 * n + .15 * w)[:, None]; c = c * (1 - .35 * step(.03, .01, np.abs((x + 9) % 1.5 - .75)))[:, None]
    e = np.maximum(np.minimum(np.abs(x), np.abs(z)) - .30, np.maximum(np.abs(x), np.abs(z)) - 1.05); red = step(.02, -.02, e + .05 * (n - .5)); c = mix(c, C(.30, .020, .014) * (.6 + .6 * n)[:, None], red * .92)
    c = mix(c, C(.12, .09, .06), step(.56, .74, fbm(P + 9, 1.3)) * .55); return c.astype(F), .05
def awn_mesh(nx, nz):
    def make(shapes):
        V, Q = [], []
        for up in (1, -1):
            o = len(V); V += [(x, float(awn_y(np.array(x), np.array(z))) + .02 * up, z) for z in np.linspace(-2.3, 2.3, nz + 1) for x in np.linspace(-3, 3, nx + 1)]; w = nx + 1
            for j in range(nz):
                for i in range(nx): q = (o + j * w + i, o + j * w + w + i, o + j * w + w + i + 1, o + j * w + i + 1); Q.append(q if up > 0 else q[::-1])
        return _me(V, Q)
    return make
def awning():
    r = [pole((x, .12, z), (x, -2.9, z), .045, wood(LOG, 1), sides=6) for x in (-2.95, 0, 2.95) for z in (-2.27, 2.27)] + [pole((-3.05, -.02, z), (3.05, -.02, z), .03, wood(LOG, 0), sides=5) for z in (-2.27, 2.27)]
    return [part('c', [Skin(awn_y, (3.0, 2.3), awning_look)], make=awn_mesh(12, 6)), part('r', r)]
def awning_far(): return [part('c', awning()[0]['shapes'], make=awn_mesh(4, 2))]

# ---------- the same things from far away: a few flat strips with the picture of the near one on them
def strip(profile, x0=-1.03, x1=1.03): return lambda shapes: _me([(x, y, z) for y, z in profile for x in (x0, x1)], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(profile) - 1)])
def far(of, make): return lambda: [part('f', [s for p in of() for s in p['shapes']], make=make)]
WALL, LIP, STEP = strip([(-.02, .02), (1.78, .02)]), strip([(-.05, .20), (.28, .08), (.24, -.12), (-.05, -.40)]), strip([(-.95, .62), (.0, .62), (.0, -.74)])
wall_a_far, wall_b_far, lip_a_far, lip_b_far, step_a_far, step_b_far = far(wall_a, WALL), far(wall_b, WALL), far(lip_a, LIP), far(lip_b, LIP), far(step_a, STEP), far(step_b, STEP)
stack_far = far(stack, lambda s: plain([Box((0, 0, 0), (1.50, 1.08, .64), None)]))
stump_far = far(stump, lambda s: plain([Tube([(0, -.25, 0), (0, .31, 0)], [.26, .19], None, sides=4)]))
FAR = {k + '_far': (globals()[k + '_far'], 128, False) for k in ('wall_a', 'wall_b', 'lip_a', 'lip_b', 'step_a', 'step_b', 'stack', 'stump', 'tent', 'awning')}
ALL = {k: (globals()[k], s, k[:2] in ('mg', 'mo', 'fi')) for k, s in dict(wall_a=512, wall_b=512, wall_c=512, lip_a=512, lip_b=512, lip_c=512, step_a=512, step_b=512, step_c=512, board=512, mg_a=512, mg_b=512, mg_b_stand=256, mg_c=512, mortar_a=512, mortar_b=512, field_a=1024, field_a_tube=512, field_b=1024, field_b_tube=512, crate=256, shells=512, door=512, stack=512, roof=1024, stump=256, tent=1024, awning=1024, deck=512, trestle=128, picket=64).items()}
ALL.update(FAR)
if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for n in a or list(ALL): t0 = time.time(); f, size, gun_ = ALL[n]; R.seed(n.replace('_far', '')); clear(); p = f(); save(n, build(p), p, size, turn=gun_); print('ART %s took %.0f s' % (n, time.time() - t0))
