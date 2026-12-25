"""The Warrior that leads the gaunts. blender -b --factory-startup -P art/warrior.py -- blades|gun|claws [near|far]
3.4 m high: the battle hits it from 0.2 to 3.4 m above the ground."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *
pi = math.pi
FL, FO, SH, ED, CL, TIP, RAW = C(.31, .245, .19), C(.13, .055, .05), C(.040, .028, .052), C(.16, .12, .19), C(.045, .025, .04), C(.165, .016, .013), C(.22, .025, .028)      # as Gaunt D
off = lambda a: (a + pi) % (2 * pi) - pi
up = lambda a, w: np.abs(off(a - pi / 2)) - w
def flesh(P, s, a):
    n = fbm(P, 5.0); v = noise(P, (34, 12, 12)); c = mix(FL, FO, step(.45, .75, n) * .65); return c * (.80 + .34 * v)[:, None], .30 + .15 * n
def shell(N):
    def f(P, s, a):
        g = noise(np.stack([a * 9, s * 9, s * 0], 1), 1.6); t = (1 - s * N) % 1.0; c = mix(SH, ED, step(.74, 1.0, t) * .75 + step(.55, .85, g) * .35); return c * (.75 + .5 * g)[:, None], .62 - .2 * g
    return f
def horn(P, s, a): g = noise(np.stack([a * 6, s * 40, s * 0], 1), 1.0); return mix(CL, TIP, step(.25, .85, s)) * (.75 + .5 * g)[:, None], np.full(len(P), .7)
def bone(P, *i): return C(.62, .54, .40) * (.75 + .4 * noise(P, 30))[:, None], np.full(len(P), .5)
def breast(P, s, a): return mix(C(.36, .31, .23), FO, step(.72, .98, (s * 8) % 1.0) * .8 + step(.2, .0, np.abs(np.cos(a))) * .4) * (.75 + .4 * noise(P, 24))[:, None], np.full(len(P), .45)
def raw(P, *i): return RAW * (.6 + .7 * noise(P, 24))[:, None], np.full(len(P), .75)
def plates(N, high, spine=0.0): return lambda s, a, P: (lambda t: high * t ** 1.5 + spine * np.exp(-(off(a - pi / 2) / .20) ** 2) * t ** 2)((1 - s * N) % 1.0)
def cover(w, N, jag, r): return lambda s, a, P: (up(a, w + jag * (((1 - s * N) % 1.0) - .5))) * r
lump = lambda s, a, P: .016 * np.sin(s * 9 + a * 2) + .006 * np.sin(s * 31 + a * 3)
X = lambda pts, m: [(x * m, y, z) for x, y, z in pts]
def claw(p, r=.05, n=8): return Tube(p, [r, r * .7, .004], horn, k=.014, n=n)

def scythe(m, w=1.0):
    """A blade that grows out of the forearm, from its root to the tip."""
    return lambda pts: Tube(X(pts, m), [(.070, .105), (.058, .140 * w), (.044, .125 * w), (.034, .085 * w), (.008, .014)], horn, k=.02, detail=lambda s, a, P: -.010 * np.exp(-(np.abs(np.cos(a)) - 1) ** 2 / .03) * step(.1, .3, s) + .008 * np.abs(np.sin(s * 34)) * step(-.5, -.9, np.sin(a)), n=26)

def figure(kind):
    hunch = kind == 'claws'
    ribs = lambda s, a, P: .026 * np.sin(s * 62) * step(.95, .45, np.abs(np.sin(a) + .35)) * step(.34, .5, s) * step(.98, .85, s) + .010 * np.sin(s * 80) * step(-.3, -.8, np.sin(a)) * step(.5, .3, s)
    trunk = [
        Tube([(0, 1.60, -.46), (0, 1.66, -.26), (0, 1.90, -.04), (0, 2.26, .16), (0, 2.56, .32), (0, 2.68, .50)], [(.22, .24), (.31, .31), (.25, .27), (.41, .38), (.36, .33), (.20, .20)], flesh, k=.05, detail=ribs),
        Tube([(0, 2.50, .62), (0, 2.22, .55), (0, 1.92, .20), (0, 1.68, .02), (0, 1.50, -.08)], [(.13, .06), (.15, .07), (.12, .07), (.09, .06), (.03, .03)], breast, k=.02, detail=lambda s, a, P: .022 * ((s * 8) % 1.0) ** 1.5 - .02 * np.exp(-(np.cos(a) / .16) ** 2), n=22),
        Tube([(0, 1.72, -.60), (0, 1.90, -.34), (0, 2.16, -.12), (0, 2.52, .02), (0, 2.80, .20), (0, 2.88, .40)], [(.18, .12), (.29, .17), (.27, .17), (.42, .23), (.40, .20), (.20, .10)], shell(9), k=.010, detail=plates(9, .070, .10 if hunch else .06), clip=cover(1.10, 9, .42, .36), n=26)]
    for m in (-1, 1):
        trunk += [Ell((.33 * m, 2.50, .32), (.17, .19, .18), flesh, k=.06), Ell((.30 * m, 2.16, .34), (.14, .16, .15), raw, k=.05), Ell((.24 * m, 1.62, -.24), (.16, .22, .22), flesh, k=.06)]
        for q, (dy, l) in enumerate(((0, 1.0), (.10, .8)) if not hunch else ((-.02, .9),)):      # the fan on each shoulder
            trunk.append(Tube(X([(.16, 2.72 + dy, .30 - .10 * q), (.42, 2.82 + dy, .24 - .10 * q), (.42 + .40 * l, 2.96 + dy * 1.4, .12 - .12 * q)], m), [(.17, .07), (.25, .055), (.23 * l, .022)], lambda P, s, a: (mix(SH, ED, step(.6, .95, noise(np.stack([P[:, 1] * 30, s * 2, s * 0], 1), 1.0)) * .7 + step(.72, .9, s) * .4), np.full(len(P), .55)), side=(0, 1, 0), k=.012,
                              detail=lambda s, a, P: .012 * np.sin(P[:, 1] * 52), clip=lambda s, a, P: (s - .84 - .12 * np.abs(np.sin(P[:, 1] * 17))) * .4, n=16))
    if hunch:
        for m in (-1, 1):
            for y, z, l in ((2.86, .06, .52), (2.60, -.12, .44), (2.30, -.28, .34)):      # chimneys
                trunk.append(Tube(X([(.17, y - .10, z + .05), (.24, y + l * .45, z - l * .40), (.30, y + l * .85, z - l * .95)], m), [.10, .085, .055], shell(5), k=.02, detail=lambda s, a, P: .022 * ((s * 5) % 1.0) ** 1.5, n=12)); trunk.append(Ell((.303 * m, y + l * .87, z - l * .98), (.045, .045, .05), lambda P, *i: (RAW * .35, .7), k=.01))
    pits = lambda s, a, P: -.030 * np.exp(-((((s * 15) % 1.0) - .5) / .20) ** 2 - ((np.abs(np.cos(a)) - 1) / .10) ** 2) * step(1.0, .75, s)
    def tail_look(P, s, a): c, g = flesh(P, s, a); return mix(c, FO, np.exp(-((((s * 15) % 1.0) - .5) / .24) ** 2 - ((np.abs(np.cos(a)) - 1) / .14) ** 2) * .9), g
    T = [(0, 1.66, -.26), (0, 1.46, -.78), (0, 1.18, -1.32), (0, .98, -1.95), (0, .98, -2.60), (0, 1.12, -3.15)]
    tail = [Tube(T, [(.24, .26), (.20, .21), (.145, .15), (.095, .10), (.055, .058), (.012, .012)], tail_look, detail=pits, n=30), Tube([(0, y + r, z + r * .3) for (x, y, z), r in zip(T[:5], (.17, .13, .09, .055, .025))], [(.22, .15), (.165, .10), (.115, .075), (.075, .05), (.02, .02)], shell(12), k=.008, detail=plates(12, .034, .07), clip=cover(1.2, 12, .3, .14), n=28)]
    if hunch: tail += [Tube(X([(.02, 1.10, -3.02), (.20, 1.16, -3.18), (.26, 1.24, -3.48)], m), [(.05, .06), (.03, .055), (.004, .01)], horn, k=.02, n=8) for m in (-1, 1)]
    # head: low between the shoulders, a face full of teeth under a crest
    skull = [Tube([(0, 2.62, .46), (0, 2.76, .70), (0, 2.72, .96), (0, 2.54, 1.20)], [(.17, .18), (.215, .225), (.175, .165), (.085, .075)], flesh, k=.03, detail=lambda s, a, P: -.018 * np.exp(-((s - .62) / .05) ** 2))]
    for m in (-1, 1):
        for z, y, r in ((.62, 2.78, .050), (.76, 2.80, .044), (.88, 2.77, .036)): skull += [Ell((.212 * m, y, z), (.045, r, r), lambda P, u, c: (FO * .6, .5), k=.018, cut=True), Ell((.182 * m, y, z), (.032, r * .8, r * .8), raw, k=.005)]
        skull += [Ell((.150 * m, 2.685, 1.045), (.030, .022, .040), lambda P, u, c: (C(.85, .42, .05), .9), k=.004), Tube(X([(.20, 2.735, .92), (.135, 2.70, 1.12), (.04, 2.60, 1.235)], m), [.036, .036, .02], shell(1), k=.016)]
        for j in range(6): z = .93 + j * .054; w = .145 - j * .020; y = 2.545 - j * .012; l = (.10, .15, .11, .16, .13, .10)[j]; skull.append(Tube([(w * m, y, z), (w * m * .97, y - l * .5, z + .02), (w * m * .85, y - l, z)], [.020, .016, .003], bone, k=.005, n=5))
    skull.append(Ell((0, 2.475, .96), (.12, .055, .24), raw, k=.016, cut=True))
    crest_look = lambda P, s, a: (mix(SH, ED, step(.5, .8, noise(np.stack([a * 7, s * 4, s * 0], 1), 1.5)) * .5 + step(.25, .02, 1.72 - np.abs(off(a - pi / 2))) * .8), np.full(len(P), .6)); high = {'blades': 0.0, 'gun': -.05, 'claws': -.10}[kind]
    ridge = lambda s, a, P: .014 * np.cos(off(a - pi / 2) * 9) * step(.05, .3, s) + .055 * np.exp(-(off(a - pi / 2) / .15) ** 2) * step(.0, .4, s)
    skull.append(Tube([(0, 2.585, 1.235), (0, 2.79, 1.09), (0, 2.97, .86), (0, 3.14 + high * .5, .60), (0, 3.36 + high, .34)], [(.045, .04), (.150, .075), (.235, .085), (.23, .065), (.05, .02)], crest_look, k=.008, detail=ridge, clip=lambda s, a, P: up(a, 1.72) * .14, n=26))
    side = {'blades': [(.10, 2.95, .92), (.34, 3.04, .72), (.50, 3.20, .54), (.50, 3.50, .40)], 'gun': [(.10, 2.95, .92), (.30, 3.06, .66), (.36, 3.24, .40), (.30, 3.40, .12)], 'claws': [(.10, 2.92, .92), (.38, 2.94, .80), (.58, 2.86, .78), (.66, 2.72, .98)]}[kind]      # what grows from its sides tells them apart
    for m in (-1, 1): skull.append(Tube(X(side, m), [(.10, .07), (.13, .055), (.09, .045), (.008, .008)], crest_look, k=.016, detail=lambda s, a, P: .010 * np.cos(a * 7), n=16))
    jaw = [Tube([(0, 2.50, .66), (0, 2.36, .88), (0, 2.28, 1.10)], [(.150, .080), (.115, .062), (.055, .038)], flesh), Tube([(0, 2.535, .72), (0, 2.405, .90), (0, 2.32, 1.07)], [(.095, .032), (.075, .030), (.03, .016)], raw, k=.01)]
    for m in (-1, 1):
        for j in range(5): z = .87 + j * .055; w = .105 - j * .016; y = 2.375 - j * .020; jaw.append(Tube([(w * m, y, z), (w * m, y + .055, z + .018), (w * m * .9, y + .115, z)], [.018, .014, .003], bone, k=.005, n=5))
    # legs
    thigh = [Tube([(.27, 1.60, -.24), (.36, 1.36, -.02), (.38, 1.12, .16), (.38, .98, .24)], [(.21, .33), (.205, .30), (.155, .195), (.125, .14)], flesh, k=.03, detail=lump), Tube([(.36, 1.74, -.20), (.46, 1.46, .04), (.46, 1.16, .22)], [(.15, .27), (.15, .23), (.07, .10)], shell(5), k=.008, detail=lambda s, a, P: .034 * ((s * 5) % 1.0) ** 1.4, clip=lambda s, a, P: (np.abs(off(a - .5)) - 1.5) * .12)]
    shin = [Tube([(.38, 1.00, .25), (.40, .90, .05), (.38, .72, -.20), (.37, .60, -.33)], [(.125, .145), (.132, .175), (.10, .115), (.092, .10)], flesh, k=.03, detail=lump), Tube([(.385, 1.04, .33), (.385, .90, .26), (.385, .78, .14)], [(.07, .05), (.065, .045), (.01, .01)], shell(2), k=.012, n=10)]
    foot = [Tube([(.37, .62, -.34), (.37, .42, -.24), (.37, .21, -.12), (.37, .12, .02)], [(.092, .106), (.084, .096), (.092, .096), (.115, .095)], flesh, detail=lump), Tube([(.37, .60, -.38), (.37, .52, -.50), (.37, .40, -.56)], [.034, .024, .004], horn, k=.01, n=6), claw([(.37, .15, -.12), (.37, .07, -.26), (.37, .0, -.31)], .034, 6)]
    for x in (-.085, .085): foot.append(Tube([(.37 + x * .5, .135, -.01), (.37 + x, .13, .16), (.37 + x * 1.35, .012, .42)], [(.064, .072), (.058, .070), (.006, .006)], horn, k=.016, n=10))
    # upper arms
    arms = []; low = []; guns = []
    if kind == 'claws':
        arms = [Tube([(.34, 2.52, .32), (.72, 2.50, .40), (.92, 2.34, .60)], [(.17, .18), (.135, .15), (.10, .105)], flesh, k=.03, detail=lump), Tube([(.92, 2.36, .58), (.98, 2.30, .90), (.92, 2.22, 1.18)], [(.11, .12), (.15, .17), (.12, .13)], flesh, k=.03, detail=lump),
                Tube([(.98, 2.50, .56), (1.08, 2.46, .90), (1.02, 2.34, 1.20)], [(.08, .07), (.10, .08), (.04, .03)], shell(4), k=.01, detail=plates(4, .03, .05), n=14),
                Tube([(.94, 2.24, 1.14), (1.10, 2.30, 1.48), (.98, 2.12, 1.86), (.74, 1.88, 1.98)], [(.11, .14), (.10, .15), (.06, .09), (.006, .008)], horn, k=.03, detail=lambda s, a, P: .012 * np.abs(np.sin(s * 30)) * step(-.3, -.8, np.sin(a)), n=20), Tube([(.86, 2.18, 1.16), (.74, 2.06, 1.42), (.72, 1.86, 1.72)], [(.08, .09), (.065, .08), (.006, .008)], horn, k=.03, n=14)]
    else:
        lift = kind == 'blades'; e = (.80, 2.62, .34) if lift else (.80, 2.24, .22); w = (.98, 2.98, .62) if lift else (1.00, 2.10, .62)
        arms = [Tube([(.34, 2.52, .32), (.58, 2.58, .32) if lift else (.60, 2.42, .24), e], [(.15, .165), (.115, .13), (.085, .092)], flesh, k=.03, detail=lump), Tube([e, tuple((np.array(e) + w) / 2 + (.02, .02, .0)), w], [(.088, .095), (.095, .115), (.080, .098)], flesh, k=.02, detail=lump)]
        s = np.array(w); d = [(0, 0, 0), (.06, .12, .30), (.10, -.02, .72), (.09, -.44, 1.08), (.0, -1.02, 1.22)] if lift else [(0, 0, 0), (.08, .06, -.02), (.16, -.10, .40), (.14, -.42, .82), (.02, -.84, 1.08)]
        arms.append(scythe(1)([tuple(s + np.array(q)) for q in d])); arms.append(claw([tuple(s + (-.02, -.06, .04)), tuple(s + (-.05, -.20, .14)), tuple(s + (-.08, -.34, .12))], .042))
        arms.append(Tube([tuple(np.array(e) + (.04, .06, -.04)), tuple((np.array(e) + w) / 2 + (.06, .10, -.02)), tuple(s + (.03, .10, -.04))], [(.05, .05), (.065, .06), (.02, .02)], shell(4), k=.008, detail=plates(4, .02, .05), n=12))
    # lower arms
    hand = lambda m, sh, el, wr: [Tube(X([sh, el], m), [(.115, .125), (.078, .085)], flesh, k=.03, detail=lump, n=10), Tube(X([el, tuple((np.array(el) + wr) / 2 + (.01, .02, 0)), wr], m), [(.080, .086), (.085, .098), (.060, .066)], flesh, k=.03, detail=lump), Ell((wr[0] * m, wr[1], wr[2] + .04), (.075, .065, .085), flesh, k=.03), Ell((el[0] * m, el[1] - .02, el[2] - .05), (.06, .07, .06), shell_c, k=.02)]
    shell_c = lambda P, *i: (SH * 1.5, .5)
    if kind == 'gun':
        low = hand(1, (.32, 2.18, .34), (.60, 1.80, .30), (.30, 1.74, .74)) + hand(-1, (.32, 2.18, .34), (.52, 1.78, .62), (.06, 1.68, 1.14))
        guns = [Tube([(.14, 1.98, .10), (.15, 1.90, .42), (.15, 1.86, .80), (.14, 1.84, 1.12)], [(.10, .12), (.165, .20), (.155, .19), (.11, .13)], raw, k=.03, detail=lambda s, a, P: .020 * np.sin(s * 34) + .010 * np.sin(a * 5)), Tube([(.15, 2.06, .20), (.15, 2.05, .60), (.14, 1.96, 1.08)], [(.13, .08), (.15, .09), (.09, .05)], shell(5), k=.010, detail=plates(5, .034, .05), n=16),
                Tube([(.14, 1.84, 1.05), (.14, 1.82, 1.45), (.14, 1.80, 1.86), (.14, 1.80, 1.98)], [(.085, .095), (.070, .080), (.078, .085), (.105, .110)], horn, k=.02, detail=lambda s, a, P: .014 * np.sin(s * 40), n=22), Ell((.14, 1.80, 2.03), (.062, .066, .12), lambda P, *i: (C(.012, .006, .006), .5), k=.01, cut=True), Ell((.14, 1.80, 1.90), (.05, .055, .03), lambda P, *i: (C(.35, .75, .12), .9), k=.004)]
        guns += [Tube([(.26, 1.88, .30 + q * .16), (.44, 1.98 + q * .03, .14), (.36, 2.10, .02 - q * .06)], [.034, .038, .030], raw, k=.012, detail=lambda s, a, P: .006 * np.sin(s * 50), n=12) for q in range(3)] + [Tube([(.14 + .10 * m, 1.80, 1.12), (.14 + .13 * m, 1.76, 1.46), (.14 + .06 * m, 1.74, 1.76)], [.034, .026, .004], bone, k=.01, n=8) for m in (-1, 1)]
    elif kind == 'blades':
        low = hand(1, (.32, 2.18, .34), (.66, 1.76, .24), (.60, 1.62, .74)); blade = [(.60, 1.60, .58), (.62, 1.68, .92), (.68, 1.92, 1.42), (.72, 2.22, 1.92), (.70, 2.46, 2.18)]
        low += [Tube(blade, [(.040, .050), (.036, .115), (.028, .135), (.022, .115), (.004, .012)], lambda P, s, a: (mix(C(.34, .27, .19), TIP, step(.35, 1.0, s) * .85 + step(.1, -.7, np.sin(a)) * .55) * (.7 + .5 * noise(P, 26))[:, None], np.full(len(P), .55)), k=.012, detail=lambda s, a, P: .022 * np.abs(((s * 11) % 1.0) - .5) * step(-.4, -.9, np.sin(a)) * step(.15, .3, s), n=22), Tube([(.60, 1.55, .56), (.60, 1.48, .40), (.60, 1.50, .28)], [.045, .035, .02], raw, k=.02, n=8), Tube([(.60, 1.62, .80), (.61, 1.72, .86), (.61, 1.80, .80)], [.05, .04, .008], horn, k=.02, n=8)]
    else:
        low = hand(1, (.32, 2.16, .34), (.66, 1.80, .36), (.52, 1.62, .82)); low += [claw([(.52 + x, 1.62, .86), (.52 + x * 2.1, 1.60, 1.12), (.50 + x * 1.7, 1.36, 1.34)], .046, 10) for x in (-.06, 0, .06)] + [claw([(.44, 1.58, .82), (.34, 1.50, .98), (.34, 1.36, 1.06)], .038)]
    tl = lambda p: min(max((-p[2] - .60) / 2.7, 0), 1); L = [dict(name='trunk', shapes=trunk, id=0, tris=620, vox=.022, share=1.1), dict(name='tail', shapes=tail, id=9, along=tl, tris=300, vox=.018), dict(name='head', shapes=skull, id=7, tris=620, vox=.014, share=1.6), dict(name='jaw', shapes=jaw, id=8, tris=120, vox=.014, share=1.3),
        dict(name='thigh', shapes=thigh, id=4, mid=3, along=0, tris=130, vox=.018, mirror=True), dict(name='shin', shapes=shin, id=4, mid=3, along=1, tris=70, vox=.016, mirror=True), dict(name='foot', shapes=foot, id=4, mid=3, along=2, tris=130, vox=.013, mirror=True), dict(name='arm', shapes=arms, id=6, mid=5, tris=240, vox=.015, mirror=True)]
    L.append(dict(name='low', shapes=low, id=10, mid=11, tris=190 if kind != 'gun' else 300, vox=.014, mirror=kind != 'gun'))
    if guns: L.append(dict(name='gun', shapes=guns, id=10, tris=330, vox=.015, share=1.2))
    return L
if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []; steps = [x for x in a if x in ('near', 'far')] or ['near', 'far']
    for k in [x for x in a if x in ('blades', 'gun', 'claws')] or ['blades', 'gun', 'claws']:
        for w in steps:
            t0 = time.time(); clear(); parts = figure(k); save('warrior_%s_%s' % (k, w), build(parts, 1.0 if w == 'near' else .2, .018), parts, 1024 if w == 'near' else 256); print('ART took %.0f s' % (time.time() - t0))
