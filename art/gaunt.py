"""The gaunt. blender -b --factory-startup -P art/gaunt.py -- [near|middle|far ...] [--paint=hive] [--gun=a|b|c]
--gun: a termagant instead: the same body, no scythes, a living gun held in front. Written as termagant_<a|b|c>_<near|middle|far>."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *
pi = math.pi
PAINT = {  # flesh, flesh in the folds, shell, shell edge, claw, claw tip, raw flesh
    'hive': (C(.31, .245, .19), C(.13, .055, .05), C(.040, .028, .052), C(.16, .12, .19), C(.045, .025, .04), C(.165, .016, .013), C(.22, .025, .028)),
    'ember': (C(.17, .040, .028), C(.06, .014, .014), C(.026, .024, .026), C(.13, .115, .10), C(.36, .30, .21), C(.10, .065, .045), C(.42, .11, .03)),
}
def figure(paint, gun=''):
    FL, FO, SH, ED, CL, TIP, RAW = PAINT[paint]
    def flesh(P, s, a):
        n = fbm(P, 9.0); v = noise(P, (60, 22, 22)); c = mix(FL, FO, step(.45, .75, n) * .65); c = c * (.82 + .30 * v)[:, None]; return c, .30 + .15 * n
    def shell_look(N):
        def f(P, s, a):
            g = noise(np.stack([a * 9, s * 6, s * 0], 1), 1.6); t = (1 - s * N) % 1.0; c = mix(SH, ED, step(.72, 1.0, t) * .75 + step(.55, .85, g) * .35); return c * (.75 + .5 * g)[:, None], .62 - .2 * g
        return f
    def horn(P, s, a): g = noise(np.stack([a * 6, s * 40, s * 0], 1), 1.0); return mix(CL, TIP, step(.25, .85, s)) * (.75 + .5 * g)[:, None], np.full(len(P), .7)
    def bone(P, s, a): return C(.62, .54, .40), .6
    def raw(P, s, a): return RAW * (.6 + .7 * noise(P, 45))[:, None], np.full(len(P), .75)
    wild = paint == 'ember'; spike = 1.9 if wild else 1.0; horn_top = .16 if wild else 0.0
    up = lambda a, w: np.abs(off(a - pi / 2)) - w                 # < 0 within w of straight up
    off = lambda a: (a + pi) % (2 * pi) - pi
    def plates(N, high, spine, notch=0.0):
        def f(s, a, P): t = (1 - s * N) % 1.0; m = np.exp(-(off(a - pi / 2) / .20) ** 2); return high * t ** 1.5 + spine * spike * m * t ** 2
        return f
    def cover(w, N, jag, r): return lambda s, a, P: (up(a, w + jag * (((1 - s * N) % 1.0) - .5))) * r
    def ribs(s, a, P): m = step(.95, .45, np.abs(np.sin(a) + .15)); return .012 * np.sin(s * 74) * m * step(.35, .55, s) + .006 * np.sin(s * 120) * step(-.3, -.8, np.sin(a))
    trunk = [
        Tube([(0, .88, -.50), (0, .93, -.24), (0, .97, .03), (0, 1.07, .30), (0, 1.15, .50), (0, 1.20, .62)], [(.13, .14), (.20, .21), (.155, .175), (.235, .245), (.15, .165), (.12, .13)], flesh, detail=ribs),
        Ell((.17, 1.10, .33), (.085, .11, .12), raw, k=.03), Ell((-.17, 1.10, .33), (.085, .11, .12), raw, k=.03),
        Tube([(0, .97, -.56), (0, 1.02, -.24), (0, 1.045, .03), (0, 1.17, .28), (0, 1.235, .46), (0, 1.27, .60)], [(.10, .06), (.19, .14), (.155, .13), (.245, .175), (.17, .11), (.11, .07)], shell_look(8), k=.006, detail=plates(8, .042, .055), clip=cover(1.12, 8, .42, .20)),
    ]
    def pits(s, a, P): t = (s * 13) % 1.0; m = np.exp(-((t - .5) / .20) ** 2 - ((np.abs(np.cos(a)) - 1) / .10) ** 2); return -.018 * m * step(1.0, .75, s) + .004 * np.sin(s * 163)
    def tail_look(P, s, a): c, g = flesh(P, s, a); t = (s * 13) % 1.0; m = np.exp(-((t - .5) / .24) ** 2 - ((np.abs(np.cos(a)) - 1) / .14) ** 2); return mix(c, FO, m * .9), g
    tail = [Tube([(0, .92, -.24), (0, .885, -.72), (0, .90, -1.15), (0, .97, -1.65), (0, 1.12, -2.15)], [(.165, .175), (.130, .140), (.095, .102), (.056, .060), (.012, .012)], tail_look, detail=pits, n=26),
            Tube([(0, 1.035, -.22), (0, .965, -.72), (0, .960, -1.15), (0, .995, -1.60), (0, 1.085, -1.98)], [(.165, .105), (.105, .066), (.070, .050), (.042, .034), (.016, .014)], shell_look(11), k=.005, detail=plates(11, .022, .062), clip=cover(1.25, 11, .3, .08), n=26)]
    skull = [Tube([(0, 1.18, .50), (0, 1.27, .68), (0, 1.23, .87), (0, 1.115, 1.03)], [(.12, .13), (.170, .180), (.135, .125), (.060, .050)], flesh, detail=lambda s, a, P: -.012 * np.exp(-((s - .62) / .05) ** 2))]
    for m in (-1, 1):
        for z, y, r in ((.585, 1.275, .036), (.685, 1.300, .034), (.775, 1.292, .028)): skull += [Ell((.166 * m, y, z), (.034, r, r), lambda P, u, c: (FO * .6, .5), k=.014, cut=True), Ell((.140 * m, y, z), (.024, r * .8, r * .8), raw, k=.004)]
        skull += [Ell((.112 * m, 1.225, .925), (.022, .017, .030), lambda P, u, c: (C(.85, .42, .05), .9), k=.003), Tube([(.155 * m, 1.265, .84), (.100 * m, 1.235, .985), (.03 * m, 1.15, 1.065)], [.026, .026, .016], shell_look(1), k=.012)]
        for j in range(5): z = .84 + j * .046; w = .112 - j * .019; y = 1.115 - j * .006; l = (.075, .105, .085, .10, .07)[j]; skull.append(Tube([(w * m, y, z), (w * m * .97, y - l * .5, z + .016), (w * m * .85, y - l, z + .004)], [.015, .012, .003], bone, k=.004, n=5))
    skull += [Ell((0, 1.065, .84), (.092, .040, .18), raw, k=.012, cut=True),
              Tube([(0, 1.15, 1.065), (0, 1.295, .95), (0, 1.41, .76), (0, 1.49, .55), (0, 1.63 + horn_top, .30 - horn_top * .8)], [(.035, .03), (.120, .055), (.178, .070), (.150, .055), (.014, .014)], lambda P, s, a: (mix(SH, ED, step(.5, .8, noise(np.stack([a * 7, s * 3, s * 0], 1), 1.5)) * .55 + step(.30, .02, 1.72 - np.abs(off(a - pi / 2))) * .8), .6), k=.006, detail=lambda s, a, P: .010 * np.cos(off(a - pi / 2) * 9) * step(.05, .3, s) + .040 * np.exp(-(off(a - pi / 2) / .16) ** 2) * step(.0, .5, s) + .022 * np.abs(np.sin(s * 22)) * step(.9, 1.4, np.abs(off(a - pi / 2))), clip=lambda s, a, P: up(a, 1.72) * .1, n=26)]
    jaw = [Tube([(0, 1.085, .62), (0, 1.000, .78), (0, .955, .955)], [(.105, .060), (.085, .046), (.040, .028)], flesh), Tube([(0, 1.105, .66), (0, 1.032, .80), (0, .982, .93)], [(.065, .024), (.054, .022), (.02, .012)], raw, k=.008)]
    for m in (-1, 1):
        for j in range(4): z = .785 + j * .046; w = .076 - j * .013; y = 1.010 - j * .013; jaw.append(Tube([(w * m, y, z), (w * m, y + .040, z + .014), (w * m * .9, y + .082, z + .004)], [.013, .011, .003], bone, k=.004, n=5))
    lump = lambda s, a, P: .010 * np.sin(s * 9 + a * 2)
    thigh = [Tube([(.15, .93, -.19), (.185, .77, -.06), (.205, .60, .05), (.205, .50, .10)], [(.125, .200), (.128, .180), (.088, .115), (.070, .082)], flesh, detail=lump),
             Tube([(.20, 1.00, -.14), (.245, .82, -.01), (.245, .64, .10)], [(.090, .145), (.088, .120), (.045, .060)], shell_look(4), k=.006, detail=lambda s, a, P: .020 * ((s * 4) % 1.0) ** 1.4, clip=lambda s, a, P: (np.abs(off(a - .5)) - 1.5) * .08)]
    shin = [Tube([(.205, .515, .11), (.215, .49, -.02), (.205, .43, -.18), (.20, .40, -.27)], [(.068, .082), (.072, .094), (.052, .062), (.052, .056)], flesh, detail=lump), Tube([(.205, .54, .15), (.205, .55, .10)], [(.034, .036), (.03, .03)], shell_look(1), k=.01)]
    foot = [Tube([(.20, .41, -.28), (.20, .27, -.20), (.20, .12, -.10), (.20, .075, -.02)], [(.052, .060), (.046, .054), (.050, .054), (.064, .052)], flesh),
            Tube([(.20, .40, -.29), (.20, .37, -.37), (.20, .30, -.41)], [.022, .015, .003], horn, k=.008, n=6), Tube([(.20, .10, -.10), (.20, .05, -.19), (.20, .0, -.22)], [.022, .015, .003], horn, k=.008, n=6)]
    for x in (-.055, .055): foot.append(Tube([(.20 + x * .5, .085, -.03), (.20 + x, .080, .08), (.20 + x * 1.3, .008, .22)], [(.034, .038), (.030, .036), (.004, .004)], horn, k=.012, n=10))
    arm = [Tube([(.17, 1.12, .33), (.33, 1.15, .40), (.46, 1.22, .47)], [(.090, .100), (.070, .080), (.052, .055)], flesh, detail=lump),
           Tube([(.46, 1.22, .46), (.54, 1.31, .60), (.60, 1.37, .77)], [(.052, .058), (.056, .068), (.050, .062)], flesh, detail=lump), Tube([(.485, 1.25, .42), (.565, 1.365, .58), (.62, 1.43, .71)], [(.030, .030), (.036, .036), (.01, .01)], shell_look(4), k=.006, detail=plates(4, .012, .03)),
           Tube([(.600, 1.38, .73), (.655, 1.41, .90), (.740, 1.30, 1.17), (.790, 1.02, 1.39), (.800, .62, 1.48)], [(.040, .062), (.034, .078), (.026, .070), (.020, .048), (.008, .012)], horn, k=.012, detail=lambda s, a, P: -.006 * np.exp(-(np.abs(np.cos(a)) - 1) ** 2 / .03) * step(.1, .3, s) + .004 * np.abs(np.sin(s * 40)) * step(-.5, -.9, np.sin(a)), n=26),
           Tube([(.59, 1.33, .77), (.585, 1.24, .87), (.58, 1.15, .87)], [.024, .018, .003], horn, k=.01, n=6)]
    hand = [Tube([(.13, 1.00, .28), (.21, .84, .33), (.225, .76, .37)], [(.058, .066), (.045, .050), (.036, .038)], flesh), Tube([(.225, .76, .37), (.20, .72, .50), (.185, .70, .60)], [(.034, .036), (.040, .042), (.034, .036)], flesh), Tube([(.18, .71, .60), (.165, .66, .72), (.15, .53, .77)], [.030, .024, .003], horn, k=.012, n=8), Tube([(.205, .69, .58), (.20, .60, .64), (.19, .53, .62)], [.020, .015, .003], horn, k=.01, n=8)]
    if gun:      # part 11: arms and gun, which move as one. Hold and size after the way SM2 poses its termagant (looked at and measured, nothing taken): gun 1.6 m long, beside the head at shoulder height, muzzle 1.1 m past the head joint, both upper arms on it, the small claws free. Drawn as it aims
        SAC = C(.30, .33, .075); sac = lambda P, s, a: (mix(SAC, SAC * .35, step(.45, .8, fbm(P, 16.0))), .72); sacE = lambda P, u, c: sac(P, 0, 0)
        ridges = lambda s, a, P: .012 * np.sin(s * 42) + .006 * np.sin(a * 5); X, Y, Z = -.35, 1.16, 1.00; at = lambda *q: [(X + x, Y + y, Z + z) for x, y, z in q]
        limb = lambda q: [Tube(q[:3], [(.092, .104), (.070, .080), (.058, .062)], flesh, detail=lump), Tube(q[2:], [(.058, .062), (.056, .060), (.050, .050)], flesh, detail=lump)]
        cap = lambda q: Tube(q, [(.070, .080), (.076, .080), (.025, .025)], shell_look(4), k=.006, detail=plates(4, .016, .03))
        claws = lambda c, m: [Tube([c, (c[0] + .05 * m, c[1] + .05, c[2] + dz), (c[0] + .02 * m, c[1] + .13, c[2] + dz * 1.4)], [.026, .020, .004], horn, k=.012, n=7) for dz in (-.05, .05)]
        armr = limb([(-.17, 1.12, .33), (-.42, 1.00, .30), (-.56, .90, .42), (-.48, .96, .56), (-.37, 1.05, .64)]) + [cap([(-.26, 1.17, .28), (-.50, 1.02, .30), (-.62, .90, .42)])] + claws((-.42, 1.03, .64), -1)
        arml = limb([(.17, 1.12, .33), (.26, .94, .48), (.14, .80, .78), (-.06, .88, .98), (-.28, 1.03, 1.12)]) + [cap([(.25, 1.14, .32), (.32, .92, .52), (.17, .78, .80)])] + claws((-.27, 1.01, 1.12), 1)
        tail_ = Tube(at((0, -.02, -.22), (.01, .0, -.52), (.06, -.01, -.80)), [.045, .036, .026], raw, k=.02, detail=lambda s, a, P: .010 * np.sin(s * 60), n=16)      # what feeds it, back to the shoulder
        grip = [Tube(at((0, -.06, -.34), (0, -.20, -.38), (0, -.30, -.33)), [(.045, .05), (.040, .045), (.012, .012)], horn, k=.02, n=10)]
        if gun == 'a':     # one fat ribbed barrel with a mouth full of teeth, a blade of shell over it
            piece = [Tube(at((0, 0, -.40), (0, 0, -.15), (0, .01, .20), (0, .02, .58)), [(.075, .085), (.125, .140), (.105, .115), (.120, .130)], raw, k=.02, detail=ridges), Ell(at((0, .02, .61))[0], (.085, .092, .16), lambda P, *i: (C(.015, .004, .004), .6), k=.01, cut=True),
                     Tube(at((0, .10, -.38), (0, .13, -.10), (0, .13, .30), (0, .12, .82)), [(.075, .05), (.130, .075), (.115, .060), (.012, .012)], shell_look(5), k=.008, detail=plates(5, .024, .05), n=18), Ell(at((0, .13, -.28))[0], (.095, .09, .15), sacE, k=.02)]
            piece += [Tube(at((.09 * math.cos(q), .02 + .10 * math.sin(q), .54), (.075 * math.cos(q), .02 + .08 * math.sin(q), .67)), [.018, .003], bone, k=.005, n=5) for q in np.arange(5) * 1.05 - 2.6]
        elif gun == 'b':   # long and thin, sacs hanging along it
            piece = [Tube(at((0, 0, -.42), (0, 0, -.10), (0, 0, .35), (0, .01, .92)), [(.065, .080), (.095, .110), (.060, .068), (.038, .042)], horn, k=.02, detail=ridges), Tube(at((0, .08, -.40), (0, .09, .0), (0, .07, .50)), [(.065, .045), (.095, .060), (.03, .025)], shell_look(5), k=.008, detail=plates(5, .022, .06), n=16)]
            piece += [Ell(at((0, -.125 + q * .012, .22 + q * .17))[0], (.075 - q * .010, .092 - q * .012, .090 - q * .010), sacE, k=.02) for q in range(3)] + [Tube(at((.04 * m, -.02, .80), (.075 * m, -.05, .95), (.04 * m, -.06, 1.08)), [.024, .018, .003], bone, k=.008, n=6) for m in (-1, 1)]
        else:              # wide, with three mouths side by side
            piece = [Tube(at((0, 0, -.42), (0, 0, -.12), (0, 0, .22)), [(.08, .08), (.180, .125), (.200, .105)], raw, k=.03, detail=ridges), Tube(at((0, .09, -.40), (0, .11, -.10), (0, .08, .30)), [(.09, .045), (.195, .065), (.15, .04)], shell_look(3), k=.008, detail=plates(3, .026, .04), n=16)]
            piece += [Tube(at((x * .7, 0, .12), (x, 0, .40), (x * 1.25, .01, .68)), [(.066, .070), (.060, .064), (.050, .054)], lambda P, s, a: (mix(FL, SAC * .8, step(.4, 1.0, s)), .5), k=.03, detail=ridges) for x in (-.14, 0, .14)]
        piece += [tail_] + grip
    tl = lambda p: min(max((-p[2] - .38) / 1.62, 0), 1)
    return [dict(name='trunk', shapes=trunk, id=0, tris=124, share=1.1), dict(name='tail', shapes=tail, id=9, along=tl, tris=90, vox=.011), dict(name='head', shapes=skull, id=7, tris=130, vox=.010, share=1.4), dict(name='jaw', shapes=jaw, id=8, tris=28, vox=.010, share=1.2),
            dict(name='thigh', shapes=thigh, id=4, mid=3, along=0, tris=32, mirror=True), dict(name='shin', shapes=shin, id=4, mid=3, along=1, tris=18, mirror=True), dict(name='foot', shapes=foot, id=4, mid=3, along=2, tris=34, vox=.010, mirror=True),
            *([dict(name='armr', shapes=armr, id=11, tris=54, vox=.010), dict(name='arml', shapes=arml, id=11, tris=54, vox=.010), dict(name='gun', shapes=piece, id=11, tris=130, vox=.010, share=1.3), dict(name='hand', shapes=hand, id=10, tris=20, vox=.010, mid=10, mirror=True)] if gun else
              [dict(name='arm', shapes=arm, id=6, mid=5, tris=60, vox=.010, mirror=True), dict(name='hand', shapes=hand, id=10, tris=22, vox=.010, mid=10, mirror=True)])]
a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []; paints = [x.split('=')[1] for x in a if x.startswith('--paint=')] or ['hive']; guns = [x.split('=')[1] for x in a if x.startswith('--gun=')] or ['']; which = [x for x in a if not x.startswith('--')] or ['near', 'middle', 'far']
for p in paints:
    for g in guns:
        for w in which:
            t0 = time.time(); clear(); parts = figure(p, g)
            if w == 'far': parts = [q for q in parts if q['name'] not in ('jaw', 'hand', 'foot')]      # a few pixels high by then, and up to 200,000 of them
            for q in parts: q['tris'] = {'gun': 340, 'armr': 120, 'arml': 120}.get(q['name'], q['tris']) if w == 'far' else q['tris']      # the gun is what tells it from the others, so it keeps its shape
            ob = build(parts, {'near': 1.0, 'middle': .36, 'far': .045}[w], .014 if w == 'near' else .018); save(('termagant_%s_%s' % (g, w)) if g else 'gaunt_%s_%s' % (p, w), ob, parts, {'near': 1024, 'middle': 512, 'far': 128}[w]); print('ART took %.0f s' % (time.time() - t0))
