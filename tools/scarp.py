"""Shapes the ground of the cliff wall (scarp/) and saves it. The big forms are placed by hand, then rock falls and rain wear them down.
   python tools/scarp.py [seed]      writes scarp/scarp.bin and _scratch/scarp_map.jpg      All shapes and sizes are ours.
Rows run from z -500 (the enemy) to z 939, columns from x -450 to 449, one metre each, as in front/land.gd."""
import sys, numpy as np
from scipy import ndimage as nd
SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 3
W, D = 900, 1440
rng = np.random.default_rng(SEED)
Z, X = np.mgrid[0:D, 0:W].astype(np.float32); X -= 450; Z -= 500
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

def noise(size, octaves=1, keep=0.5):
    """Smooth noise about -1..1, features about `size` metres across."""
    out = np.zeros((D, W), np.float32); amp = 1.0; tot = 0.0
    for _ in range(octaves):
        g = rng.standard_normal((int(D / size) + 5, int(W / size) + 5)).astype(np.float32)
        zz = (Z + 500) / size + 1.3; xx = (X + 450) / size + 1.3
        out += amp * nd.map_coordinates(g, [zz, xx], order=3, mode='nearest'); tot += amp * amp; amp *= keep; size /= 2.0
    return out / np.sqrt(tot) / 1.0

def drawn(across, along, octaves=3):
    """Noise drawn out north to south: what slid and flowed that way."""
    out = np.zeros((D, W), np.float32); amp = 1.0
    for _ in range(octaves):
        g = rng.standard_normal((int(D / along) + 5, int(W / across) + 5)).astype(np.float32); bend = 14 * np.sin(Z / 47.0) + 0.25 * (X - 25) * np.clip((-60 - Z) / 160, 0, 1) * -1
        out += amp * nd.map_coordinates(g, [(Z + 500) / along + 1.3, np.clip((X + bend + 450) / across + 1.3, 0, None)], order=3, mode='nearest'); amp *= 0.5; across /= 2; along /= 2
    return out / 1.15

def near(points, wide):
    """Distance to a winding line, how far along it (0..1), and its width there."""
    p = np.array(points, np.float32); t = np.linspace(0, 1, len(p)); u = np.linspace(0, 1, 6000)
    from scipy.interpolate import CubicSpline
    c = CubicSpline(t, p)(u); wd = np.interp(u, t, wide)
    from scipy.spatial import cKDTree
    d, i = cKDTree(c).query(np.stack([X.ravel(), Z.ravel()], 1), workers=-1)
    return d.reshape(D, W).astype(np.float32), u[i].reshape(D, W).astype(np.float32), wd[i].reshape(D, W).astype(np.float32)

# --- the land below and the land above
low = 3.2 * noise(170, 3) + 0.7 * noise(28, 2)
high = 37 + 4.0 * noise(210, 3) + 0.6 * noise(30, 2) + 7 * ss(50, 900, Z)
# --- the edge of the high land: it wanders, with bays and headlands, and one long headland is the spur
line = -95 + 42 * noise(330)[500] + 20 * noise(120)[500] + 7 * noise(45)[500]
line = line - line[450] * 0.5 - 45
f = Z - line[None, :]
sd, su, sw = near([(-205, -40), (-198, -110), (-182, -180), (-176, -250), (-160, -292)], [70, 52, 40, 33, 20])
f = np.maximum(f, sw + 7 * noise(40, 2) - sd)
# --- the breach: a great slide long ago. It left a bay in the wall, and a broken slope down which everything came
cx, cz = 25 + 9 * noise(90), -92 + 9 * noise(90)
bay = np.hypot((X - cx) / 132, (Z - cz) / 118) - 1
f = np.minimum(f, bay * 120 + 9 * noise(38, 2))
high_m = f > 0
d = np.where(high_m, -nd.distance_transform_edt(high_m), nd.distance_transform_edt(~high_m)).astype(np.float32)      # m outside the edge, less than 0 inside
face = noise(30, 2); d += 4.5 * np.abs(face) - 2.6 + 1.6 * noise(11, 2)      # buttresses and clefts
fan = ss(1.55, 0.55, np.hypot((X - 25 - 14 * noise(80)) / 128, np.minimum(Z + 60, 0) / 118 + np.maximum(Z + 60, 0) / 200))
slide = ss(-262, 38, Z + 9 * noise(60)) ** 1.15 * fan
sq = slide * 5 + 0.45 * noise(55, 2); step = (np.floor(sq) + ss(0.25, 0.95, sq - np.floor(sq))) / 5      # blocks that slid down whole, one below the other
top_part = ss(0.35, 0.8, slide) * ss(1.0, 0.9, slide); slide = slide + (np.clip(step, 0, 1) - slide) * 0.45 * top_part * fan
on = fan * ss(-345, -240, Z) * ss(70, -10, Z); tongue = drawn(26, 95); broken = 0.5 - np.abs(noise(13, 3))
rub = on * (1.5 * tongue + 1.5 * broken * (0.6 + 0.6 * np.clip(noise(48), -0.6, 1.5)) + 0.22 * noise(4))      # tongues of rubble, and the broken stuff on them
low = low + (high - low) * slide + rub
# --- the face: rock in beds, broken by ledges, then the scree at its foot
tip = ss(1.0, 0.25, np.abs(X + 152 + 0.15 * (Z + 320) + 5 * noise(30)) / (19 + 0.45 * np.clip(-315 - Z, 0, 60))) * np.clip(1 - (-314 + 4 * noise(18, 2) - Z) / 50, 0, 1) * ss(-292, -308, Z)      # the end of the spur has come down: a steep fall of rock
drop = np.maximum(high - low, 0)
flank = ss(-185, -215, X) * ss(-300, -270, Z) * ss(-30, -70, Z); hard = 0.56 + 0.10 * noise(70); hard = hard + (0.86 - hard) * flank;      # little scree under the spur's west side
t = np.clip(d / 6.5, 0, 1); beds = 3.0 + 0.4 * noise(150); q = t * beds + 0.10 * noise(26)
stair = np.clip((np.floor(q) + ss(0.18, 0.72, q - np.floor(q))) / beds, 0, 1)
wall = high - 0.9 * np.exp(np.minimum(d, 0) / 7.0) * ss(2, 10, drop) - drop * hard * (0.35 * t + 0.65 * stair)
run = np.maximum(d - 5.0, 0); foot = drop * (1 - hard) * (0.75 + 0.45 * np.clip(face, -1, 1.2))
scree = low + np.maximum(foot, 0) * np.clip(1 - run / np.maximum(foot / 0.50, 6.0), 0, 1) ** 1.5
h = np.where(d < 0, wall, np.where(d < 6.5, np.maximum(np.minimum(wall, high), scree), np.maximum(scree, low)))
fall = low + (high - low) * tip + 0.5 * noise(7, 2) * (tip > 0.02); h = np.maximum(h, np.where(tip > 0.01, np.minimum(fall, high), -99)); h = np.where((tip > 0.01) & (Z < -295), nd.gaussian_filter(h, 1.5), h)
# --- the canyon: a river came down here once, from the high land behind
pts = [(335, -500), (300, -390), (322, -290), (296, -200), (318, -140), (352, -82), (318, -20), (283, 38), (312, 104), (290, 168), (238, 226), (252, 310), (190, 420), (220, 560), (160, 720), (190, 940)]
wide = [16, 14, 12, 11, 12, 9, 10, 9, 10, 12, 20, 24, 20, 18, 16, 14]
cd, cu, cw = near(pts, wide); cd = cd + 2.6 * noise(26, 2) + 0.8 * noise(9)
uc = np.linspace(0, 1, len(pts)); lowz = nd.gaussian_filter(low, 25); highz = nd.gaussian_filter(high, 30)
at = lambda k, a: a[int(pts[k][1] + 500) if pts[k][1] < 940 else 1439, int(pts[k][0] + 450)]
bed = [at(k, lowz) - 2.4 for k in range(4)]; top = at(10, highz) - 3.0; climb = [0.05, 0.17, 0.32, 0.47, 0.64, 0.82, 1.0]
bed += [bed[3] + (top - bed[3]) * c for c in climb]; bed += [at(k, highz) - 2.6 for k in range(11, len(pts))]
fl = np.interp(cu, uc, bed).astype(np.float32); r = np.maximum(cd - cw, 0); inside = ss(-215, -165, Z + 8 * noise(30)) * ss(285, 170, Z + 14 * noise(35))
cq = np.clip(r / 6.0, 0, 1) * 3 + 0.12 * noise(20); cst = np.floor(cq) + ss(0.2, 0.75, cq - np.floor(cq))
rock = fl + 26 * (0.4 * np.clip(r / 6.0, 0, 1) + 0.2 * cst) + np.maximum(r - 6, 0) * 0.9; earth = fl + np.maximum(r, 0) ** 1.35 * 0.055
cut = earth + (np.minimum(rock, 80) - earth) * inside; cut = nd.gaussian_filter(cut, 0.6) + 0.35 * noise(6) * (cd < cw)
soft = 1.2; h = np.where(h - cut > 4 * soft, cut, np.where(cut - h > 4 * soft, h, -soft * np.logaddexp(-h / soft, -cut / soft)))      # the lower of the two, without an edge
stones = ss(1.0, 0.45, (cd + 3 * noise(14, 2)) / np.maximum(cw, 1))
# --- shells
low_only = (h < low + 2) & (Z < -60)
for _ in range(150):
    x, z, r = rng.uniform(-435, 435), rng.uniform(-455, -110), rng.uniform(2.2, 6.0)
    i, j = int(x + 450), int(z + 500)
    if not low_only[j, i] or stones[j, i] > 0: continue
    k = int(r * 1.7); a = slice(max(j - k, 0), j + k + 1), slice(max(i - k, 0), min(i + k + 1, W)); q = np.hypot(X[a] - x, Z[a] - z) / r
    h[a] += np.where(q < 1, -0.28 * r * (1 - q * q), np.where(q < 1.6, 0.09 * r * np.sin(np.clip((q - 1) / 0.6, 0, 1) * np.pi), 0))
# --- rain: many drops at once, each carries off what it can hold and leaves it where it slows
h = h.astype(np.float64); before = h.copy(); drops = 26000
for turn in range(14):
    p = np.stack([rng.uniform(2, D - 3, drops), rng.uniform(2, W - 3, drops)]); v = np.zeros((2, drops)); sp = np.ones(drops); water = np.ones(drops); load = np.zeros(drops)
    gz, gx = np.gradient(nd.gaussian_filter(h, 0.7))
    for s in range(70):
        j, i = p.astype(int); g = np.stack([gz[j, i], gx[j, i]]); v = v * 0.35 - g * 0.65; l = np.hypot(*v) + 1e-6; v = v / l
        q = np.clip(p + v, 1, [[D - 2], [W - 2]]); a, b = q.astype(int); dh = h[a, b] - h[j, i]
        hold = np.maximum(-dh, 0.004) * sp * water * 2.2; more = load - hold
        put = np.where(dh > 0, np.minimum(dh, load), np.where(more > 0, more * 0.25, -np.minimum(-more * 0.22, np.maximum(-dh, 0) * 0.5) * 0.5))
        put = np.clip(put, -0.05, 0.05); np.add.at(h, (j, i), put); load -= put; sp = np.sqrt(np.clip(sp * sp - dh * 2.0, 0.05, 16)); water *= 0.972; p = q
wear = (h - before) * (1 - 0.85 * flank); h = before + nd.gaussian_filter(wear, 0.8); h = h.astype(np.float32)
# --- how much sky each place sees: hollows and the foot of the wall are darker
sky = np.zeros_like(h)
for a in np.arange(12) * np.pi / 6:
    best = np.zeros_like(h)
    for r in (2, 4, 7, 12, 20, 32, 48): best = np.maximum(best, (nd.shift(h, (-np.sin(a) * r, -np.cos(a) * r), order=0, mode='nearest') - h) / r)
    sky += 1 / (1 + best * best)
# --- loose rock: what fell from the wall lies under it, what came down with the slide lies all over it, the river left some
gz, gx = np.gradient(nd.gaussian_filter(h, 1.0)); steep = np.hypot(gz, gx); face_ = steep > 1.6; off = nd.distance_transform_edt(~face_); lower = nd.minimum_filter(h, 25) > h - 6
want = 0.055 * np.exp(-off / 9) * lower * (off > 1.5) + 0.055 * np.maximum(on, tip > 0.05) + 0.010 * ss(0.3, 0.9, stones) + 0.0006; want = want * (steep < 1.15) * np.clip(1 + 0.9 * noise(16, 2), 0.05, 3)
j, i = np.nonzero(rng.random((D, W)) < want); size = np.minimum(0.55 * (1 - rng.random(len(j))) ** (-1 / 1.9), 5.0).astype(np.float32); plain = want[j, i] < 0.004; size[plain] = np.minimum(size[plain], 1.4)
rocks = np.stack([j_ for j_ in (X[j, i] + rng.random(len(j)), Z[j, i] + rng.random(len(j)), size)], 1).astype('<f4')
stand = noise(75, 2) + 0.35 * noise(18); grow = 0.030 * ss(0.95, 1.5, stand) * ss(0.45, 0.2, steep) * (1 - np.clip(on * 3, 0, 1)) * (stones < 0.1) * np.where(Z < -120, 0.5, 1.0)
j, i = np.nonzero(rng.random((D, W)) < grow + 0.00012 * (steep < 0.4) * (on < 0.1) * (stones < 0.1)); trees = np.stack([X[j, i], Z[j, i]], 1).astype('<f4'); print('rocks', len(rocks), 'over 2.5 m', int((size > 2.5).sum()), 'trees', len(trees))
sky = np.clip(sky / 12, 0, 1); left = np.clip(0.5 + nd.gaussian_filter(wear, 4.0) * 1.6, 0, 1)      # over 0.5: earth washed in here
# the breach comes to the middle: x 0 is where the Guard measures its front from
M = 18; roll = lambda a: np.concatenate([a[:, M:], np.repeat(a[:, -1:], M, 1)], 1)
h, sky, stones, left = (roll(a) for a in (h, sky, stones, left)); rocks[:, 0] -= M; trees[:, 0] -= M; rocks = rocks[rocks[:, 0] > -449]; trees = trees[trees[:, 0] > -449]
with open('scarp/scarp.bin', 'wb') as o:
    o.write(np.clip(np.round(h * 400), -32768, 32767).astype('<i2').tobytes())
    for m in (sky, stones, left): o.write((np.clip(m, 0, 1) * 255).astype(np.uint8).tobytes())
    for l in (rocks, trees): o.write(np.array([len(l)], '<i4').tobytes()); o.write(l.tobytes())
gz, gx = np.gradient(h); steep = np.hypot(gz, gx); n = 1 / np.sqrt(1 + gz * gz + gx * gx); sun = np.clip((gx * 0.55 + gz * 0.45 + 0.7) * n, 0, 1.3)
from PIL import Image
c = np.stack([sun * sky * k for k in (205, 172, 128)], -1); c = np.where((steep > 1.1)[..., None], c * np.array([0.8, 0.82, 0.9]), c)
Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)[:900]).save('_scratch/scarp_map.jpg', quality=88)
wallrow = [(int(x), round(float(steep[250:560, int(x) + 450].max()), 1)) for x in range(-440, 450, 40)]
print('height', round(float(h.min()), 1), round(float(h.max()), 1), '| steepest place on the way south at each x:', wallrow)
