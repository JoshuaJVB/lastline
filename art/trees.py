"""Trees: python art/trees.py -> art/out/tree_<kind>.json and one picture for all, tree_c.png. Same file format as sculpt.py; first number of 'part' = how far the wind moves that corner.
The picture: left quarter bark (4.5 m high), then two fir boughs above two bare branches (a bough grows from the bottom of its square to the top), scrub in the lowest strip."""
import os, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out'); R = np.random.default_rng(3); S = 1024; K = 3; U = R.uniform
RECT = dict(fir0=(256, 0, 640, 470), fir1=(640, 0, 1024, 470), bare0=(256, 470, 640, 850), bare1=(640, 470, 1024, 850), scrub=(256, 850, 1024, 1024))
def srgb(c): return tuple(int(255 * (1.055 * max(x, 0) ** (1 / 2.4) - .055 if x > .0031 else x * 12.9) + .5) for x in c)
def picture():
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    def panel(n, draw, back):
        x0, y0, x1, y1 = RECT[n]; w, h = (x1 - x0) * K, (y1 - y0) * K; p = Image.new('RGBA', (w, h), srgb(back) + (0,)); draw(ImageDraw.Draw(p), w, h); a = np.asarray(p).astype(float); f = a[..., 3:] / 255
        pre = np.concatenate([a[..., :3] * f, f * 255], -1).reshape(y1 - y0, K, x1 - x0, K, 4).mean((1, 3)); al = pre[..., 3:] / 255; rgb = pre[..., :3] + np.array(srgb(back)) * (1 - al); im.paste(Image.fromarray(np.concatenate([rgb, pre[..., 3:]], -1).clip(0, 255).astype(np.uint8), 'RGBA'), (x0, y0))
    def fir(gaps):
        def draw(d, w, h):
            cx = w / 2; n = 46
            for k in range(n):
                t = k / n; y = h * (.97 - .90 * t); l = w * .47 * (1 - t) ** .75 * (.55 + .45 * min(t * 5, 1)) * U(.72, 1.05) + w * .03
                for m in (-1, 1):
                    if R.random() < gaps: continue
                    a = U(.75, 1.05); ex, ey = cx + m * l * math.sin(a), y - l * math.cos(a) * .8; shade = U(.6, 1.25); d.line([(cx, y), (ex, ey)], fill=srgb((.050, .036, .024)) + (255,), width=5)
                    for q in range(int(l / 5)):
                        s = q / (l / 5); px, py = cx + (ex - cx) * s, y + (ey - y) * s
                        for e in (-1, 1):
                            b = math.atan2(ey - y, ex - cx) + e * U(.5, 1.0); r = U(20, 34) * (1 - .4 * s); c = np.array((.046, .062, .030)) * shade * U(.6, 1.35) * (.75 + .5 * s); d.line([(px, py), (px + r * math.cos(b), py + r * math.sin(b))], fill=srgb(c if R.random() > .10 else (.095, .066, .034)) + (255,), width=5)
            d.line([(cx, h), (cx, h * .05)], fill=srgb((.050, .036, .024)) + (255,), width=9)
        return draw
    def bare(d, w, h):
        def grow(x, y, a, l, r):
            n = 5
            for k in range(n):
                a += U(-.22, .22); x2, y2 = x + math.sin(a) * l / n, y - math.cos(a) * l / n; d.line([(x, y), (x2, y2)], fill=srgb(np.array((.085, .068, .052)) * U(.7, 1.2)) + (255,), width=max(int(r * (1 - .13 * k)), 4)); x, y = x2, y2
                if r > 4 and k > 0: grow(x, y, a + (1 if R.random() < .5 else -1) * U(.45, .95), l * U(.38, .60), r * .55)
        grow(w / 2, h, 0, h * .68, 24)
    def scrub(d, w, h):
        for k in range(620):
            x = U(.03, .97) * w; a = U(-.6, .6); l = h * U(.35, .95) * (1 - .4 * abs(2 * x / w - 1) ** 2); c = np.array([(.150, .125, .070), (.105, .100, .055), (.085, .068, .048)][R.integers(3)]) * U(.6, 1.2); p = [(x, h)]
            for q in range(1, 5): p.append((x + math.sin(a) * l * q / 4 * (.5 + q * .16), h - l * math.cos(a) * q / 4))
            d.line(p, fill=srgb(c) + (255,), width=int(U(4, 8)))
    panel('fir0', fir(.05), (.040, .050, .026)); panel('fir1', fir(.26), (.040, .048, .026)); panel('bare0', bare, (.070, .056, .043)); panel('bare1', bare, (.070, .056, .043)); panel('scrub', scrub, (.10, .085, .052))
    y, x = np.mgrid[0:S, 0:256] / 256.0; o = R.random((64, 64))
    def noise(fx, fy): a, b = x * fx, y * fy; i, j = a.astype(int), b.astype(int); u, v = a - i, b - j; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); g = lambda m, n: o[(j + n) % 64, (i + m) % fx]; return (g(0, 0) * (1 - u) + g(1, 0) * u) * (1 - v) + (g(0, 1) * (1 - u) + g(1, 1) * u) * v
    n = noise(22, 3.0) * .5 + noise(44, 9) * .3 + noise(60, 30) * .2; big = noise(5, 2); c = np.array((.092, .072, .054)) * (.25 + 1.5 * np.clip((n - .28) * 1.8, 0, 1) * (.7 + .6 * big))[..., None]; c = np.where(c > .0031, 1.055 * c ** (1 / 2.4) - .055, c * 12.9)
    im.paste(Image.fromarray(np.concatenate([c * 255, np.full((S, 256, 1), 255)], -1).astype(np.uint8), 'RGBA'), (0, 0)); im.save(os.path.join(OUT, 'tree_c.png'), optimize=True)
class M:
    def __init__(s): s.P, s.N, s.U, s.W = [], [], [], []
    def tri(s, v, n, u, w):
        for i in range(3): s.P += [round(float(x), 3) for x in v[i]]; l = np.linalg.norm(n[i]) or 1; s.N += [round(float(x) / l, 3) for x in n[i]]; s.U += [round(float(x), 4) for x in u[i]]; s.W += [round(float(w[i]), 3), 0, 1]
    def quad(s, v, n, u, w): s.tri([v[0], v[1], v[2]], [n[0], n[1], n[2]], [u[0], u[1], u[2]], [w[0], w[1], w[2]]); s.tri([v[0], v[2], v[3]], [n[0], n[2], n[3]], [u[0], u[2], u[3]], [w[0], w[2], w[3]])
    def limb(s, pts, rad, sides, sway=0.0, dark=0.0):
        pts = np.array(pts, float); ring = []; run = 0.0
        for k, p in enumerate(pts):
            t = pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]; t /= np.linalg.norm(t); a = np.cross(t, (0, 0, 1) if abs(t[2]) < .8 else (1, 0, 0)); a /= np.linalg.norm(a); b = np.cross(t, a); run += np.linalg.norm(p - pts[k - 1]) if k else 0
            ring.append([(p + rad[k] * (a * math.cos(q) + b * math.sin(q)), a * math.cos(q) + b * math.sin(q), (.005 + .24 * i / sides, .999 - min(run / 13.0, .99))) for i in range(sides + 1) for q in [i * 2 * math.pi / sides]])
        for k in range(len(pts) - 1):
            for i in range(sides): c = [ring[k][i], ring[k + 1][i], ring[k + 1][i + 1], ring[k][i + 1]]; s.quad([x[0] for x in c], [x[1] for x in c], [x[2] for x in c], [sway * (k + (j in (1, 2))) / (len(pts) - 1) for j in range(4)])
        return ring
    def card(s, kind, at, out, l, wide, droop, roll, sway=.3, rows=2, mid=None):
        """A bough: from at along out (level direction, rise), bending down by droop."""
        x0, y0, x1, y1 = [v / S for v in RECT[kind]]; e = .004; x0 += e; x1 -= e; y0 += e; y1 -= e; at = np.array(at, float); d = np.array(out, float); d /= np.linalg.norm(d); side = np.cross((0, 1, 0), d); side = side / (np.linalg.norm(side) or 1) if np.linalg.norm(side) > .05 else np.array((1., 0, 0)); up = np.cross(d, side); side = side * math.cos(roll) + up * math.sin(roll); L = []; p = at.copy()
        for k in range(rows + 1):
            t = k / rows; L.append((p - side * wide / 2, p + side * wide / 2, t)); d = d + np.array((0, -droop / rows, 0)); d /= np.linalg.norm(d); p = p + d * l / rows
        n = lambda q: (np.array(q) - (mid if mid is not None else np.array((0, q[1] - .9, 0)))) + np.array((0, .5, 0))
        for k in range(rows):
            a, b = L[k], L[k + 1]; v = [a[0], a[1], b[1], b[0]]; h = lambda t: y1 + (y0 - y1) * t; s.quad(v, [n(q) for q in v], [(x0, h(a[2])), (x1, h(a[2])), (x1, h(b[2])), (x0, h(b[2]))], [sway * (.3 + a[2])] * 2 + [sway * (.3 + b[2])] * 2)
    def save(s, n): json.dump(dict(tris=len(s.P) // 9, pos=s.P, nor=s.N, uv=s.U, part=s.W), open(os.path.join(OUT, 'tree_%s.json' % n), 'w'), separators=(',', ':')); print('TREE', n, len(s.P) // 9, 'triangles')
def trunk(m, top, r, sides, bend=.12, foot=1.5):
    ys = [-.6, .0, .5, top * .35, top * .7, top]; o = np.cumsum(R.normal(0, bend, (6, 2)), 0) - 0; o -= o[1]; o[0] = 0; p = [(o[k][0], y, o[k][1]) for k, y in enumerate(ys)]; m.limb(p, [r * foot * 1.1, r * foot, r * 1.1, r * .85, r * .5, r * .12], sides, .25); return lambda y: np.array((np.interp(y, ys, o[:, 0]), y, np.interp(y, ys, o[:, 1])))
def fir(seed, near, gap):
    global R, U; R = np.random.default_rng(seed); U = R.uniform; m = M(); H = 9.9; at = trunk(m, H, .21, 6 if near else 3, .06); rows = 17 if near else 7; a = 0.0
    for k in range(rows):
        t = k / (rows - 1); y = 2.0 + 7.3 * t ** .95; l = (2.35 * (1 - t) ** .8 + .45) * (.6 if k == 0 else 1); n = (5 if t < .75 else 4) if near else 3
        for j in range(n):
            a += 2.399; 
            if U(0, 1) < gap * (1.4 - t): continue
            b = a + U(-.3, .3); f = U(.78, 1.12); m.card('fir%d' % (R.random() < .45), at(y + U(-.2, .2)), (math.cos(b), .30 + .5 * t, math.sin(b)), l * f * (1 if near else 1.05), l * f * (.80 if near else 1.25), .95 if near else .8, U(-.45, .45), .35 + .5 * t, 2 if near else 1)
    for j in range(3 if near else 2): b = j * 2.09; m.card('fir0', at(8.7), (math.cos(b) * .18, 1, math.sin(b) * .18), 1.7, .85, 0, b, .8, 1)
    if near:
        for j in range(5): b = U(0, 6.28); y = U(1.0, 2.4); m.card('bare%d' % (j % 2), at(y), (math.cos(b), .1, math.sin(b)), U(.7, 1.3), .7, .5, U(-1, 1), .2, 1)
    return m
def blasted(seed, near, top, limbs):      # bare; snapped off when top is low
    global R, U; R = np.random.default_rng(seed); U = R.uniform; m = M(); snapped = top < 7; n = 6; ys = np.array([-.6, 0, .5, top * .4, top * .75, top]); o = np.cumsum(R.normal(0, .10 if snapped else .16, (n, 2)), 0); o -= o[1]; o[0] = 0; pts = [(o[k][0], ys[k], o[k][1]) for k in range(n)]; r = .27; sides = 7 if near else 3
    ring = m.limb(pts, [r * 1.5, r * 1.35, r, r * .85, r * .72, r * (.60 if snapped else .10)], sides, .1); at = lambda y: np.array((np.interp(y, ys, o[:, 0]), y, np.interp(y, ys, o[:, 1])))
    if snapped:      # splinters, pale inside
        for i in range(sides):
            a, b = ring[-1][i], ring[-1][i + 1]; tip = (a[0] + b[0]) / 2 + np.array((0, U(.15, .95), 0)); m.tri([a[0], tip, b[0]], [a[1], a[1], b[1]], [a[2], (a[2][0] + .02, a[2][1] - .05), b[2]], [.1] * 3)
    for j in range(limbs if near else limbs // 2 + 1):
        y = top * U(.40, .97 if snapped else .92); b = j * 2.4 + U(-.4, .4); l = U(1.0, 2.4) * (1.1 - .45 * y / 10); d = np.array((math.cos(b), U(.35, .9), math.sin(b))); p = at(y); q = p + d * l * .5; e = q + d * np.array((1, 1.3, 1)) * l * .4 + R.normal(0, .12, 3)
        if near: m.limb([p, q, e], [.085, .055, .018], 4, .2)
        for c in range(3 if near else 1): s = [p + (e - p) * .30, q, q + (e - q) * .5][c] if near else p; w = d + R.normal(0, .45, 3) if near else d; m.card('bare%d' % ((j + c) % 2), s, w, l * U(.8, 1.1) if near else l * 1.5, l * (.75 if near else 1.1), .1, U(-1.2, 1.2), .3, 1)
    if not snapped: [m.card('bare%d' % j, at(top * .80), (math.cos(j * 1.6) * .15, 1, math.sin(j * 1.6) * .15), 2.6, 2.0, 0, j * 1.6, .4, 1) for j in range(2)]
    return m
def log(near):
    global R, U; R = np.random.default_rng(9); U = R.uniform; m = M(); s = 7 if near else 4; m.limb([(-3.2, .16, 0), (-1.2, .20, .10), (1.0, .17, .02), (3.1, .10, .16)], [.25, .23, .19, .08], s)
    if near: [m.limb([(x, .2, .05), (x + .3, .2 + .55 * a, .8 * b), (x + .55, .25 + .7 * a, 1.2 * b)], [.06, .045, .015], 4) for x, a, b in ((-.4, 1, .5), (.8, .3, -1), (1.7, .8, .7), (2.1, .2, 1))]; [m.card('bare%d' % (j % 2), (x, .3, .1), (.8, .5, b), 1.3, 1.0, .3, U(-1, 1), .1, 1) for j, (x, b) in enumerate(((.9, -1), (1.8, .8), (2.3, 1), (2.6, -.5)))]
    return m
def scrub():
    m = M(); [m.card('scrub', (0, -.05, 0), (math.cos(j * 2.09) * .001, 1, 0), .62, 1.7, 0, j * 1.047, .25, 1) for j in range(0)]
    for j in range(3):
        a = j * 1.047; s = np.array((math.cos(a), 0, math.sin(a))) * .8; x0, y0, x1, y1 = [v / S for v in RECT['scrub']]; v = [-s + (0, -.06, 0), s + (0, -.06, 0), s + (0, .60, 0), -s + (0, .60, 0)]; m.quad(v, [np.array((0, 1, 0)) + x * .4 for x in v], [(x0 + .004, y1 - .003), (x1 - .004, y1 - .003), (x1 - .004, y0 + .006), (x0 + .004, y0 + .006)], [0, 0, .25, .25])
    return m
if __name__ == '__main__':
    picture()
    for s, near in (('', True), ('_far', False)): fir(11, near, .02).save('fir' + s); fir(12, near, .33).save('worn' + s); blasted(21, near, 4.6, 4).save('snapped' + s); blasted(22, near, 9.2, 11).save('bare' + s); log(near).save('log' + s)
    scrub().save('scrub')
