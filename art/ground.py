"""Ground textures, all of them repeat.  python art/ground.py
art/out/ground_<kind>_c.png: colour round a middle grey, height in alpha. ground_<kind>_n.png: slope x, slope z, how open to the sky, gloss."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 1024; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out'); R = np.random.default_rng(5); Y, X = np.mgrid[0:N, 0:N] / N
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(f, x=X, y=Y):
    g = R.random((f, f)); a, b = x * f, y * f; i, j = np.floor(a).astype(int), np.floor(b).astype(int); u, v = a - i, b - j; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); q = lambda m, n: g[(j + n) % f, (i + m) % f]
    return (q(0, 0) * (1 - u) + q(1, 0) * u) * (1 - v) + (q(0, 1) * (1 - u) + q(1, 1) * u) * v
def fbm(f, n=5): return sum(noise(f * 2 ** k) * .5 ** k for k in range(n)) / sum(.5 ** k for k in range(n))
def cells(f, warp=0.0):
    """Distance to the nearest and second nearest of f x f scattered points, in cells, and a number for the nearest."""
    p = R.random((f, f, 2)); idn = R.random((f, f)); x = (X + warp * (fbm(8, 3) - .5)) * f; y = (Y + warp * (fbm(8, 3) - .5)) * f; i, j = np.floor(x).astype(int), np.floor(y).astype(int); a = np.full((N, N), 9.0); b = a.copy(); who = np.zeros((N, N))
    for n in (-1, 0, 1):
        for m in (-1, 0, 1):
            q = p[(j + n) % f, (i + m) % f]; d = np.hypot(i + m + q[..., 0] - x, j + n + q[..., 1] - y); w = idn[(j + n) % f, (i + m) % f]; near = d < a; b = np.where(near, a, np.minimum(b, d)); who = np.where(near, w, who); a = np.where(near, d, a)
    return a, b, who
def blur(h, r):
    k = np.exp(-(np.minimum(np.arange(N), N - np.arange(N)) / r) ** 2); k /= k.sum(); f = np.fft.rfft2(h); return np.fft.irfft2(f * np.fft.fft(k)[:, None] * np.fft.rfft(k)[None, :], (N, N))
def write(n, col, h, tall, gloss):
    """tall: m from the lowest to the highest point, on a tile of 5 m"""
    h = (h - h.min()) / np.ptp(h); s = tall / (5.0 / N); dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s / 2; dz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s / 2; l = np.sqrt(1 + dx * dx + dz * dz)
    open_ = np.clip(.75 + (h - blur(h, 9)) * 2.6 + (h - blur(h, 30)) * 1.0, 0, 1); png = lambda f, *a: Image.fromarray((np.clip(np.dstack(a), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, f), optimize=True)
    png('ground_%s_c.png' % n, col[..., 0], col[..., 1], col[..., 2], h); png('ground_%s_n.png' % n, .5 - dx / l / 2, .5 - dz / l / 2, open_, gloss); print('GROUND', n, 'mean', col.mean((0, 1)).round(3))
g = lambda v, c=(1, 1, 1): v[..., None] * np.array(c)
def stones(f, size, share, warp=.02):
    a, b, w = cells(f, warp); r = size * (.5 + .6 * w); return np.sqrt(np.clip(1 - (a / r) ** 2, 0, 1)) * r * (w < share), w
def mud():      # dried out: cracked in places, footed, small stones in it
    a, b, w = cells(13, .06); big = step(.09, .0, b - a) * step(.46, .60, fbm(3, 3)); a, b, _ = cells(34, .03); fine = step(.10, .0, b - a) * step(.50, .62, fbm(4, 3)); s, k = stones(22, .32, .30); t, q = stones(60, .40, .35); lump = fbm(6, 7); rough = fbm(60, 3)
    h = lump * .60 + rough * .10 - big * .16 - fine * .07 + s * .55 + t * .18; on = np.maximum(s > 0, t > 0)
    v = .36 + .20 * lump + .16 * rough - .20 * big - .10 * fine; c = g(v, (1.03, 1, .95)); c = np.where(on[..., None], g(.44 + .22 * np.where(s > 0, k, q) + .1 * rough, (1, 1, 1)), c); write('mud', c, h, .13, .05 + 0 * h)
def bed():      # rounded stones, sand between them
    s, k = stones(12, .62, .8, .05); t, q = stones(26, .60, .95, .03); u, r = stones(64, .55, 1.0); big = np.maximum(s * 1.0, np.maximum(t * .55, u * .26)); w = np.where(s >= t * .55, k, np.where(t * .55 >= u * .26, q, r)); f = fbm(30, 4)
    c = g(.24 + .42 * w * (big > .02) + .22 * (f - .5) + .10 * (big > .02), (1, 1, 1)); c[..., 2] += .03 * (w > .6); write('bed', c, big + .10 * f, .12, .10 + .10 * (big > .02))
def dug():      # turned over: clods
    h = 0; v = 0
    for f, s, k in ((9, .75, 1), (20, .75, .5), (46, .7, .22), (100, .7, .10)): a, b, w = cells(f, .05); h = h + k * np.clip(1 - a / s, 0, 1) ** .7 * (.4 + .8 * w); v = v + k * w
    f = fbm(20, 5); s, k = stones(30, .30, .18); c = g(.30 + .13 * v + .22 * (f - .5) + .10 * h, (1.04, 1, .94)); c = np.where((s > 0)[..., None], g(.45 + .25 * k), c); write('dug', c, h + .3 * f + s * .5, .17, .10 + 0 * f)
def leaf():      # needles, dead leaves, twigs, roots
    S = 2; im = Image.new('RGBA', (N * S, N * S), (70, 62, 50, 90)); d = ImageDraw.Draw(im); M = N * S
    def put(pts, col, w):
        for ox in (-M, 0, M):
            for oy in (-M, 0, M):
                q = [(x + ox, y + oy) for x, y in pts]
                if max(x for x, _ in q) > 0 and min(x for x, _ in q) < M and max(y for _, y in q) > 0 and min(y for _, y in q) < M: d.line(q, fill=col, width=w, joint='curve') if w else d.polygon(q, fill=col)
    for i in range(26000):
        x, y, a = R.random() * M, R.random() * M, R.random() * 6.283; k = i / 26000; l = R.uniform(10, 34); v = R.uniform(.45, 1.25) * (.6 + .5 * k); base = [(118, 92, 60), (96, 86, 52), (132, 108, 74), (84, 70, 54)][R.integers(4)]; col = tuple(int(min(c * v, 255)) for c in base) + (int(70 + 130 * k),)
        if R.random() < .30: b = R.uniform(.28, .5); put([(x + l * .7 * np.cos(a + t) * (1 if j % 2 == 0 else b), y + l * .7 * np.sin(a + t) * (1 if j % 2 == 0 else b)) for j, t in enumerate(np.arange(0, 6.28, .785))], col, 0)
        else: put([(x, y), (x + l * np.cos(a), y + l * np.sin(a))], col, 3)
    for i in range(30):
        x, y, a = R.random() * M, R.random() * M, R.random() * 6.283; pts = [(x, y)]
        for k in range(8): a += R.uniform(-.35, .35); x += 34 * np.cos(a); y += 34 * np.sin(a); pts.append((x, y))
        put([(p + 3, q + 5) for p, q in pts], (34, 29, 24, 90), 12); put(pts, (88, 76, 60, 215), 7 if i % 3 else 15)
    p = np.asarray(im.resize((N, N), Image.LANCZOS)).astype(float) / 255; f = fbm(5, 6); write('leaf', p[..., :3] * (.75 + .5 * f)[..., None] * 1.15, blur(p[..., 3], .7) + .8 * f, .09, .04 + 0 * f)
for k in (mud, bed, dug, leaf): k()
