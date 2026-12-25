"""The guardsmen. blender -b --factory-startup -P art/guard.py -- [krieg|cadian ...]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *
pi = math.pi; off = lambda a: (a + pi) % (2 * pi) - pi
def cloth(c, amt=1.0, blot=None):
    """Woven cloth: worn pale on the high folds, dirty in the low ones; blot = a second colour in patches."""
    def f(P, *i):
        n = fbm(P + 3.7, 5.0); w = noise(P, (190, 60, 190)); o = np.broadcast_to(c, P.shape) * 1.0
        if blot is not None: o = mix(o, blot, step(.50, .58, fbm(P + 11, (8, 5, 8))) * .6)
        return (o * (1 + amt * (.55 * (n - .5) + .22 * (w - .5)))[:, None]).astype(F), .10 + .1 * n
    return f
def paintwork(c, wear=.7):
    """Painted metal: scratches and chips down to bare steel, streaks of dirt."""
    def f(P, *i):
        n = fbm(P, 42.0); s = noise(P, (70, 7, 70)); o = np.broadcast_to(c, P.shape) * (0.72 + .50 * s)[:, None]; return mix(o, C(.15, .145, .135), step(.68, .76, n) * wear * .8).astype(F), .42 + .25 * step(.66, .74, n)
    return f
def leather(c): return lambda P, *i: (np.broadcast_to(c, P.shape) * (.6 + .8 * fbm(P, 22.0))[:, None], .45)
STEEL = paintwork(C(.055, .056, .060), .5); BRASS = lambda P, *i: (C(.42, .29, .09), .75); DARK = leather(C(.030, .025, .021))
def folds(f, h, where=lambda s: 1.0):      # long soft creases running round the limb, a few sharp ones
    f = np.asarray(f) * C(.45, .62, .45)
    return lambda s, a, P: h * where(s) * (.9 * (noise(P + 5, f) - .5) + .55 * (.35 - np.abs(noise(P + 2, f * 1.4) - .5) * 2) ) 
FLOOR = lambda s, a, P: -P[:, 1]
def band(lo, hi): return lambda s, a, P: np.maximum(lo - P[:, 1], P[:, 1] - hi)
def pouch(c, size, look, rot=(0, 0, 0)):
    c = np.array(c, F); d = 1 if c[2] >= 0 else -1; w, h, t = size; return [Box(c, size, look, rot, r=.006), Box(c + C(0, h * .28, d * .010), (w * 1.05, h * .5, t * 1.05), look, rot, r=.010), Box(c + C(0, h * .02, d * (t * .5 + .014)), (w * .16, h * .16, .012), BRASS, rot, r=.003)]

def gun():
    x = -.10; WOOD = lambda P, *i: (C(.17, .085, .035) * (.55 + .9 * noise(P, (90, 60, 9)))[:, None], .45); G = paintwork(C(.046, .054, .046), .8)
    def GRIP(P, *i): c, g = G(P); t = step(.30, .22, np.abs((P[:, 2] * 24) % 1.0 - .5)) * step(.028, .022, np.abs(P[:, 1] - 1.392)); return mix(c, C(.008, .008, .008), t), g      # cooling slots
    return [Box((x, 1.335, .02), (.046, .135, .20), WOOD, (10, 0, 0), r=.012), Box((x, 1.345, -.075), (.050, .150, .022), DARK, (10, 0, 0), r=.006), Box((x, 1.368, .15), (.042, .075, .14), WOOD, (6, 0, 0), r=.010), Box((x, 1.300, .205), (.036, .110, .046), DARK, (-18, 0, 0), r=.010), Box((x, 1.318, .265), (.010, .008, .075), STEEL, r=.003), Box((x, 1.340, .300), (.010, .045, .008), STEEL, r=.003),
            Box((x, 1.390, .325), (.062, .098, .29), G, r=.007), Box((x, 1.405, .325), (.068, .022, .24), STEEL, r=.003), Box((x, 1.280, .345), (.044, .150, .080), STEEL, (-8, 0, 0), r=.006), Box((x, 1.452, .31), (.024, .030, .15), STEEL, r=.004), Tube([(x, 1.482, .20), (x, 1.482, .40)], [.023, .023], G), Tube([(x, 1.482, .385), (x, 1.482, .42)], [.029, .029], STEEL, k=.004),
            Box((x, 1.392, .605), (.056, .074, .285), GRIP, r=.012), Tube([(x, 1.392, .72), (x, 1.392, .94)], [.018, .018], STEEL), Tube([(x, 1.392, .905), (x, 1.392, 1.00)], [.028, .028], STEEL, k=.004), Box((x, 1.440, .89), (.010, .060, .022), STEEL, r=.003),
            Tube([(x, 1.352, .88), (x, 1.350, 1.06), (x, 1.36, 1.24)], [(.010, .024), (.009, .023), (.006, .007)], lambda P, *i: (C(.40, .41, .43), .85), k=.003)]
# The arms: shoulder, hand and which way the elbow points, when aiming. shaders/trooper.gdshader has the same numbers (x and z the other way round) and bends the arm from them.
UPPER, FORE = .30, .30
ARM = {1: (C(-.235, 1.40, 0), C(-.105, 1.290, .205), C(-.55, -1, -.25)), -1: (C(.235, 1.40, 0), C(-.085, 1.335, .46), C(.45, -1, -.10))}      # 1: right, the trigger hand
def elbow(S, H, pole):
    d = H - S; L = min(np.linalg.norm(d), UPPER + FORE - .003); d = d / np.linalg.norm(d); a = (UPPER ** 2 - FORE ** 2 + L * L) / (2 * L); p = pole - (pole @ d) * d; return S + d * a + p / np.linalg.norm(p) * math.sqrt(UPPER ** 2 - a * a)
def arms(sleeve, cuff, glove, fat=1.0, fold=.012, bare=None):
    o = []
    for n, (S, H, pole) in enumerate((ARM[1], ARM[-1])):
        E_ = elbow(S, H, pole); u, w = (E_ - S), (H - E_); f = w / np.linalg.norm(w); hand = bare or glove; up = C(0, 1, 0) - f * f[1]; up /= np.linalg.norm(up); si = np.cross(up, f)
        o.append(dict(name='upper%d' % n, id=3, along=2 * n, tris=48, vox=.010, loose=True, shapes=[Tube([S - u * .04, S + u * .30, S + u * .70, E_], [.092 * fat, .084 * fat, .074 * fat, .069 * fat], sleeve, detail=folds((16, 26, 16), fold))]))
        fore = [Tube([E_, E_ + w * .22, E_ + w * .52, E_ + w * .74], [.069 * fat, .072 * fat, .063 * fat, .050 * fat], sleeve, detail=folds((16, 26, 16), fold)), Tube([E_ + w * .60, E_ + w * .80], [.056 * fat, .060 * fat], cuff, k=.004), Tube([E_ + w * .76, E_ + w * .90], [.040, .038], hand, k=.01)]
        palm = H - f * .015 - up * (.010 if n == 0 else .028)
        if n == 0:      # round the grip, thumb over it
            fore += [Ell(palm, (.044, .046, .044), hand, k=.012)] + [Tube([palm + C(-.026, .022 - q * .021, .010), palm + C(-.018, .022 - q * .021, .052), palm + C(.026, .020 - q * .021, .050)], [.0125, .0125, .011], hand, k=.004, n=8) for q in range(4)] + [Tube([palm + C(.02, .03, -.01), palm + C(.035, .042, .035)], [.015, .012], hand, k=.006, n=5)]
        else:           # under the barrel, fingers up its far side
            fore += [Ell(palm, (.048, .026, .050), hand, k=.012)] + [Tube([palm + C(-.030, .0, -.030 + q * .022), palm + C(-.056, .030, -.030 + q * .022), palm + C(-.052, .060, -.030 + q * .022)], [.0125, .0125, .010], hand, k=.004, n=8) for q in range(4)] + [Tube([palm + C(.03, .005, -.02), palm + C(.052, .045, -.005)], [.016, .012], hand, k=.006, n=5)]
        o.append(dict(name='fore%d' % n, id=3, along=2 * n + 1, tris=104, vox=.008, loose=True, share=1.2, shapes=fore))
    return o
def dressed(shapes, body, kit):      # what is square (pack, pouches) is reduced on its own, or it loses its corners
    return [dict(name='body', shapes=[s for s in shapes if not isinstance(s, Box)], id=0, tris=body, vox=.011), dict(name='kit', shapes=[s for s in shapes if isinstance(s, Box)], id=0, tris=kit, vox=.009, keep=True)]
def boot(look, x): return [Tube([(x, .10, -.055), (x, .080, .03), (x, .058, .150)], [(.074, .088), (.072, .076), (.058, .046)], look, clip=FLOOR, detail=lambda s, a, P: .008 * step(.034, .026, P[:, 1])), Tube([(x, .15, -.02), (x, .06, -.03)], [(.066, .074), (.07, .08)], look, clip=FLOOR)]

def krieg():
    COAT = C(.082, .088, .088); TRIM = C(.045, .047, .046); HELM = paintwork(C(.060, .070, .064)); MASK = leather(C(.235, .205, .150)); STRAP = leather(C(.080, .043, .020)); coat, trim = cloth(COAT), cloth(TRIM); PACK = cloth(C(.115, .092, .058)); x = .118
    front = lambda a: off(a - pi / 2)
    skirt = [Tube([(0, 1.06, 0), (0, .74, -.012), (0, .30, -.03)], [(.205, .155), (.262, .215), (.335, .295)], lambda P, s, a: (mix(coat(P)[0], TRIM * .6, np.clip(step(.13, .07, np.abs(front(a))) * step(.25, .45, s) + step(.455, .425, P[:, 1]) * .8, 0, 1)), .12),
                  detail=lambda s, a, P: .022 * np.sin(a * 10 + 1.2 * np.sin(a * 3)) * step(.15, .8, s) - .10 * np.exp(-(front(a) / .13) ** 2) * step(.25, .75, s) + .014 * np.exp(-((np.abs(front(a)) - .30) / .12) ** 2), clip=lambda s, a, P: np.maximum(np.maximum(.40 - P[:, 1], P[:, 1] - 1.02), np.where(P[:, 2] > .02, (.03 + .20 * np.clip(.90 - P[:, 1], 0, 1)) * step(.92, .86, P[:, 1]) - np.abs(P[:, 0]), -1)))]
    chest = [Tube([(0, .94, 0), (0, 1.04, .0), (0, 1.24, .0), (0, 1.38, -.005), (0, 1.47, -.01), (0, 1.53, -.01)], [(.200, .150), (.196, .146), (.236, .172), (.236, .162), (.170, .125), (.09, .08)], coat, detail=lambda s, a, P: .010 * np.sin(P[:, 1] * 46 + 3 * np.abs(P[:, 0]) * 9) * step(.62, .1, s) + .010 * step(-.012, .0, P[:, 0] - .085) * step(.0, .05, P[:, 2]))]
    for y in (1.10, 1.185, 1.27, 1.355):
        for m in (-1, 1): chest.append(Ell((.075 * m, y, .172), (.013, .013, .012), BRASS, k=.003))
    chest += [Tube([(0, .965, 0), (0, 1.035, 0)], [(.226, .176), (.226, .176)], STRAP, k=.003, clip=band(.965, 1.035)), Box((0, 1.0, .180), (.075, .062, .022), BRASS, r=.006),
              Tube([(0, 1.43, -.005), (0, 1.565, -.02)], [(.155, .135), (.125, .125)], trim, k=.006, clip=lambda s, a, P: np.maximum(np.maximum(1.44 - P[:, 1], P[:, 1] - 1.565 - .03 * np.abs(P[:, 0]) / .1), .045 - np.abs(P[:, 0]) - 10 * np.maximum(.03 - P[:, 2], 0)))]
    for m in (-1, 1):
        chest += [Tube([(.135 * m, 1.46, .09), (.145 * m, 1.30, .165), (.135 * m, 1.02, .165)], [(.020, .010)] * 3, STRAP, k=.003), Tube([(.135 * m, 1.46, -.09), (.14 * m, 1.49, .0), (.135 * m, 1.46, .09)], [(.020, .010)] * 3, STRAP, k=.003)]
        chest += pouch((.125 * m, .965, .190), (.092, .115, .060), STRAP) + pouch((.205 * m, .955, .085), (.055, .115, .090), STRAP)
        chest += [Ell((.262 * m, 1.385, -.002), (.142, .125, .145), HELM, k=.004, clip=lambda u, P: 1.360 - P[:, 1] - .10 * (np.abs(P[:, 0]) - .26), detail=lambda u, P: .007 * step(1.392, 1.380, P[:, 1] + .10 * (np.abs(P[:, 0]) - .26)))]
    chest += [Box((0, 1.215, .205), (.165, .160, .075), HELM, r=.014), Box((0, 1.215, .245), (.12, .11, .012), STEEL, r=.004), Tube([(-.02, 1.28, .225), (-.075, 1.36, .265), (-.06, 1.47, .245), (.0, 1.545, .205)], [.027] * 4, DARK, detail=lambda s, a, P: .006 * np.sin(s * 80), k=.004, n=24)]
    chest += [Box((0, 1.225, -.245), (.340, .370, .180), PACK, r=.035, detail=lambda u, P: .010 * (noise(P, 13) - .5)), Box((0, 1.335, -.262), (.352, .16, .175), PACK, r=.03)] + [Box((.095 * m, 1.24, -.262), (.026, .385, .175), STRAP, r=.006) for m in (-1, 1)]
    chest += [Tube([(-.255, 1.475, -.235), (.255, 1.475, -.235)], [.076, .076], cloth(C(.150, .140, .115)), side=(0, 1, 0), detail=lambda s, a, P: -.012 * np.exp(-((np.abs(P[:, 0]) - .11) / .02) ** 2), clip=lambda s, a, P: np.abs(P[:, 0]) - .255), Box((0, 1.215, -.352), (.135, .175, .016), STEEL, r=.006, taper=-.0), Tube([(0, 1.13, -.352), (0, .86, -.345)], [.016, .016], leather(C(.20, .115, .05)), k=.004), Tube([(-.23, 1.02, -.17), (-.23, .86, -.17)], [(.055, .075)] * 2, HELM, k=.004)]
    head = [Ell((0, 1.625, .020), (.094, .125, .112), MASK, detail=lambda u, P: .005 * np.sin(P[:, 1] * 95) * step(1.60, 1.55, P[:, 1])), Tube([(0, 1.50, -.01), (0, 1.60, .0)], [.075, .080], MASK), Ell((0, 1.575, .115), (.050, .045, .040), MASK),
            Tube([(0, 1.568, .13), (0, 1.545, .215)], [.046, .050], STEEL, k=.004, detail=lambda s, a, P: .004 * np.sin(s * 40)), Tube([(.045, 1.555, .11), (.09, 1.53, .11)], [.030, .032], STEEL, k=.004)]
    for m in (-1, 1): head += [Tube([(.045 * m, 1.645, .10), (.050 * m, 1.645, .148)], [.042, .041], STEEL, k=.003, clip=lambda s, a, P: P[:, 2] - .152), Ell((.050 * m, 1.645, .150), (.032, .032, .014), lambda P, u, c: (mix(C(.42, .22, .03), C(.95, .72, .28), step(-.1, .6, u[:, 1])), .95), k=.002)]
    head += [Ell((0, 1.690, -.012), (.148, .150, .176), HELM, k=.02, clip=lambda u, P: 1.665 - P[:, 1]), Ell((0, 1.612, -.025), (.212, .105, .245), HELM, k=.03, clip=lambda u, P: 1.640 + .13 * P[:, 2] - P[:, 1], detail=lambda u, P: .006 * step(1.655, 1.645, P[:, 1])),
             Ell((0, 1.745, -.012), (.016, .118, .165), HELM, k=.012), Tube([(-.155, 1.695, .0), (0, 1.697, .168), (.155, 1.695, .0)], [(.012, .008)] * 3, STRAP, k=.003), Ell((0, 1.735, .160), (.040, .030, .016), BRASS, k=.004)]
    thigh = [Tube([(x, .92, 0), (x, .66, .008), (x, .43, .008)], [(.092, .115), (.098, .112), (.084, .096)], trim, detail=folds((14, 30, 14), .014))]
    shin = [Tube([(x, .50, .010), (x, .33, -.012), (x, .10, -.012)], [(.090, .096), (.086, .096), (.070, .078)], cloth(C(.105, .088, .060)), detail=lambda s, a, P: .008 * (((P[:, 1] * 19 + a * .16) % 1.0) - .5) * step(.14, .2, P[:, 1])), Tube([(x, .455, .010), (x, .425, .008)], [(.096, .102)] * 2, STRAP, k=.004)]
    return [*dressed(chest, 290, 230), dict(name='skirt', shapes=skirt, id=4, along=lambda p: min(max((1.0 - p[1]) / .60, 0), 1), tris=104, vox=.013), dict(name='head', shapes=head, id=5, tris=230, share=1.6, vox=.009),
            *arms(coat, trim, STRAP), dict(name='gun', shapes=gun(), id=6, tris=190, share=1.2, vox=.007, loose=True), dict(name='thigh', shapes=thigh, id=1, mid=2, along=0, tris=20, mirror=True), dict(name='shin', shapes=shin, id=1, mid=2, along=1, tris=26, mirror=True), dict(name='boot', shapes=boot(DARK, x), id=1, mid=2, along=2, tris=30, mirror=True)]

def cadian():
    KH = C(.170, .130, .070); GR = C(.030, .062, .036); kh = cloth(KH, .9, C(.115, .090, .048)); ARM = paintwork(GR, .75); LTH = leather(C(.045, .034, .026)); PACK = cloth(C(.120, .068, .034)); SKIN = lambda P, *i: (C(.42, .23, .15) * (.8 + .4 * noise(P, 30))[:, None], .35); x = .135
    white = lambda base, f: (lambda P, *i: (mix(base(P)[0], C(.42, .42, .37), f(P)), base(P)[1]))
    body = [Tube([(0, .86, 0), (0, 1.0, 0), (0, 1.14, 0), (0, 1.30, 0)], [(.195, .150), (.205, .158), (.215, .165), (.22, .165)], kh, detail=folds((13, 24, 13), .014)),
            Tube([(0, 1.13, .005), (0, 1.30, .008), (0, 1.43, .0), (0, 1.52, -.01)], [(.235, .185), (.258, .202), (.225, .165), (.12, .11)], ARM, k=.004, clip=band(1.125, 1.50), detail=lambda s, a, P: -.010 * np.exp(-(P[:, 0] / .008) ** 2) * step(0, .05, P[:, 2]) - .009 * np.exp(-((P[:, 1] - 1.255 - .25 * np.abs(P[:, 0])) / .008) ** 2) * step(0, .05, P[:, 2]) + .010 * step(1.145, 1.138, P[:, 1])),
            Tube([(0, 1.46, -.005), (0, 1.555, -.01)], [(.148, .140), (.138, .135)], ARM, k=.004, clip=band(1.45, 1.545), detail=lambda s, a, P: .010 * step(1.522, 1.530, P[:, 1])),
            Tube([(0, .955, 0), (0, 1.02, 0)], [(.224, .176)] * 2, LTH, k=.003, clip=band(.955, 1.02)), Box((0, .988, .180), (.085, .062, .020), lambda P, *i: (C(.40, .37, .28), .7), r=.006), Box((.095, 1.375, .186), (.105, .045, .016), lambda P, *i: (C(.42, .42, .37), .5), (-14, 14, 0), r=.004)]
    for m in (-1, 1):
        body += [Tube([(.125 * m, 1.49, .07), (.130 * m, 1.36, .192), (.125 * m, 1.10, .205), (.12 * m, 1.0, .175)], [(.024, .012)] * 4, LTH, k=.003), Tube([(.12 * m, 1.45, -.12), (.125 * m, 1.515, -.01), (.125 * m, 1.49, .07)], [(.024, .012)] * 3, LTH, k=.003), Box((.128 * m, 1.345, .205), (.052, .110, .030), LTH, (-8, 0, 0))]
        for q in (.045, .125): body += pouch((q * m, 1.105, .205), (.070, .115, .055), LTH)
        body += pouch((.195 * m, 1.10, .125), (.065, .11, .080), LTH) + pouch((.130 * m, .945, .185), (.085, .100, .055), LTH) + [Box((.222 * m, .925, .02), (.075, .135, .120), LTH, r=.008), Box((.224 * m, .970, .02), (.082, .055, .128), LTH, r=.006)]
        num = (lambda P: step(.018, .008, np.abs(np.linalg.norm(np.stack([P[:, 1] - 1.42, P[:, 2] - .0], 1), axis=1) - .038)) * (P[:, 0] > .3)) if m > 0 else (lambda P: step(.012, .006, np.abs(np.abs(P[:, 2]) - .024)) * step(.055, .045, np.abs(P[:, 1] - 1.42)) * (P[:, 0] < -.3))
        body += [Ell((.272 * m, 1.375, -.002), (.165, .150, .168), white(ARM, num), k=.004, clip=lambda u, P: 1.325 - P[:, 1] - .12 * (np.abs(P[:, 0]) - .28), detail=lambda u, P: .009 * step(1.352, 1.342, P[:, 1] + .12 * (np.abs(P[:, 0]) - .28)) - .006 * np.exp(-((np.abs(P[:, 0]) - .235) / .006) ** 2))]
    body += [Box((0, 1.265, -.265), (.350, .360, .180), PACK, r=.035, detail=lambda u, P: .012 * (noise(P, 13) - .5)), Box((0, 1.385, -.285), (.362, .13, .175), PACK, r=.03)] + [Box((.10 * m, 1.27, -.285), (.028, .375, .172), LTH, r=.006) for m in (-1, 1)] + [Box((.20 * m, 1.21, -.265), (.075, .19, .13), PACK, r=.02) for m in (-1, 1)]
    body += [Tube([(-.205, 1.02, -.225), (.205, 1.02, -.225)], [.078, .078], cloth(C(.050, .058, .038)), side=(0, 1, 0), detail=lambda s, a, P: -.012 * np.exp(-((np.abs(P[:, 0]) - .10) / .02) ** 2), clip=lambda s, a, P: np.abs(P[:, 0]) - .205), Box((0, 1.29, -.378), (.145, .185, .016), lambda P, *i: (C(.26, .265, .27) * (.6 + .7 * fbm(P, 20))[:, None], .65), r=.006), Tube([(0, 1.20, -.380), (0, .90, -.365)], [.018, .018], leather(C(.30, .165, .06)), k=.004)]
    RIM = lambda u, P: .006 * step(.012, .004, np.maximum(np.abs(P[:, 0]) - .078, np.abs(P[:, 1] - 1.612) - .075))
    head = [Ell((0, 1.640, .012), (.082, .118, .100), SKIN), Tube([(0, 1.49, -.01), (0, 1.58, .0)], [.072, .070], SKIN), Ell((0, 1.625, .112), (.014, .024, .018), SKIN, k=.012), Ell((0, 1.565, .078), (.040, .024, .026), SKIN), Box((0, 1.590, .112), (.045, .006, .02), lambda P, *i: (C(.16, .06, .045), .3), k=.004)]
    for m in (-1, 1): head += [Ell((.033 * m, 1.655, .100), (.015, .007, .012), lambda P, *i: (C(.05, .035, .03), .7), k=.004)]
    head += [Ell((0, 1.690, -.018), (.142, .152, .168), ARM, k=.004, clip=lambda u, P: np.maximum(1.545 - P[:, 1], np.minimum(np.minimum(P[:, 2] - .035, .085 - np.abs(P[:, 0])), 1.690 - P[:, 1]))), Box((0, 1.712, .125), (.200, .034, .062), ARM, (-8, 0, 0), r=.012), Box((0, 1.765, .130), (.110, .040, .020), lambda P, *i: (C(.45, .44, .38), .5), (-28, 0, 0), r=.004), Box((0, 1.822, -.02), (.045, .030, .22), ARM, r=.012)]
    for m in (-1, 1): head += [Box((.138 * m, 1.640, -.005), (.042, .115, .100), ARM, r=.012), Tube([(.150 * m, 1.640, -.005), (.166 * m, 1.640, -.005)], [.030, .030], STEEL, k=.003, side=(0, 1, 0)), Tube([(.088 * m, 1.60, .055), (.045 * m, 1.535, .085)], [(.012, .008)] * 2, LTH, k=.004)]
    thigh = [Tube([(x * .93, .93, 0), (x, .74, .008), (x * 1.03, .58, .012), (x * 1.03, .44, .008)], [(.125, .148), (.132, .148), (.118, .130), (.098, .108)], kh, detail=folds((14, 26, 14), .022))] + [Box((x + .118, .70, -.005), (.045, .170, .140), kh, (0, 0, -3), r=.016, detail=lambda u, P: .006 * step(.55, .7, u[:, 1]))]
    shin = [Tube([(x * 1.03, .52, .010), (x * 1.03, .43, .0), (x * 1.03, .355, -.005)], [(.100, .110), (.112, .120), (.088, .096)], kh, detail=lambda s, a, P: .016 * np.sin(P[:, 1] * 90 + 2 * np.sin(a * 2))), Tube([(x, .40, -.006), (x, .24, -.014), (x, .09, -.012)], [(.082, .092), (.080, .092), (.070, .080)], LTH, k=.006, detail=lambda s, a, P: .005 * np.sin(P[:, 1] * 105)),
            Tube([(x, .425, .002), (x, .26, .0), (x, .135, .008)], [(.094, .108), (.090, .104), (.080, .096)], ARM, k=.004, clip=lambda s, a, P: np.maximum(np.maximum(.130 - P[:, 1], P[:, 1] - .425), .012 - P[:, 2]), detail=lambda s, a, P: .010 * np.exp(-((P[:, 0] - x) / .02) ** 2) + .008 * step(.405, .412, P[:, 1]))]
    return [*dressed(body, 280, 300), dict(name='head', shapes=head, id=5, tris=220, share=1.6, vox=.009), *arms(kh, kh, LTH, 1.10, .018), dict(name='gun', shapes=gun(), id=6, tris=190, share=1.2, vox=.007, loose=True),
            dict(name='thigh', shapes=thigh, id=1, mid=2, along=0, tris=36, mirror=True), dict(name='shin', shapes=shin, id=1, mid=2, along=1, tris=36, mirror=True), dict(name='boot', shapes=boot(LTH, x), id=1, mid=2, along=2, tris=30, mirror=True)]
if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for w, step_ in [(x, y) for x in ('krieg', 'cadian') if x in a or not {'krieg', 'cadian'} & set(a) for y in ('near', 'far') if y in a or not {'near', 'far'} & set(a)]:
        t0 = time.time(); clear(); parts = {'krieg': krieg, 'cadian': cadian}[w](); n = step_ == 'near'; ob = build(parts, 1.0 if n else .20, None or .012); save('guard_%s_%s' % (w, step_), ob, parts, 1024 if n else 256, turn=True); print('ART took %.0f s' % (time.time() - t0))
