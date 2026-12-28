"""Where the Guard would fight, worked out from the ground alone. A study before it goes into the game: python tools/siting.py [area] -> _scratch/siting_<area>.jpg
In: a ground, the area the Guard may use, and that the enemy comes from the north edge and wants to the south one. Nothing else is told per place.
The order is that of a real defence: 1 the ways the swarm can come, 2 where to kill it, 3 wire to hold it there, 4 machine guns that bear on that ground from where
they are hard to reach, 5 trenches through the guns, 6 strongpoints that cover the trenches and each other, 7 the next killing ground behind, 8 joining trenches, depots, aid posts.
The numbers below are ours; they say what the Guard is like, and are the same everywhere."""
import numpy as np, heapq, sys
import scipy.ndimage as nd
W, D = 900, 1440; C = 4                                       # m, the grid all this is worked out on
EYE, BUG, RIFLE, GUN = 1.4, 1.0, 110.0, 210.0                 # as on the front (Defence, Garrison)
NEAR, SAFE = 30.0, 150.0      # m the swarm still has to go to reach a man it is shot by: at NEAR he is as good as dead, from SAFE on he is well placed
NARROW = 60.0        # m: where the whole swarm comes through less than this, too few men can stand to stop it
ZONE, APART = 80.0, 100.0     # m along the way: how deep a killing ground is, and how far the next one lies behind it
WORSE = 0.55         # a further killing ground must be at least this good, compared with the best
CROSS, MOST = 3.0, 12.0       # machine guns that should bear on every part of a killing ground where the swarm runs as on open ground; more where it is denser, up to MOST
SPACE = 20.0         # m between guns
MAN = 3.0            # m of trench a rifleman takes, and ten rifles are worth a machine gun
FORT = 150.0         # m a strongpoint covers the trenches with fire
AREAS = {'breach': ('scarp', (-200, 190, -170, 260)), 'spur': ('scarp', (-300, -40, -330, 60)), 'canyon': ('scarp', (110, 440, -160, 420)), 'front': ('front', (-440, 440, -330, 100))}
SHUT = {'breach': (-153, 142, -120, -60), 'spur': (-233, -138, -330, -255), 'canyon': (252, 382, -120, -40)}      # one opening at a time: the other two count as held
NAME = sys.argv[1]; FILE, AREA = AREAS[NAME]
H = np.fromfile('scarp/scarp.bin', '<i2', W * D).reshape(D, W) / 400. if FILE == 'scarp' else np.fromfile('_scratch/front_land.bin', '<f4', W * D).reshape(D, W)
def h(x, z):
    x = np.clip(np.asarray(x, float) + 450, 0, W - 1.01); z = np.clip(np.asarray(z, float) + 500, 0, D - 1.01); i = x.astype(int); j = z.astype(int); f = x - i; k = z - j
    return (H[j, i] * (1 - f) + H[j, i + 1] * f) * (1 - k) + (H[j + 1, i] * (1 - f) + H[j + 1, i + 1] * f) * k
gx, gz = np.meshgrid(np.arange(-448, 448, C) + 0.0, np.arange(-498, 600, C) + 0.0); R, K = gx.shape
def rise(r): d = r * .7071; return np.maximum.reduce([abs(h(gx + a, gz + b) - h(gx - a, gz - b)) for a, b in ((r, 0), (0, r), (d, d), (d, -d))]) / (2 * r)
STEEP = rise(3); CLIFF = STEEP > 1.25
at = lambda x, z: (np.clip(((np.asarray(z) + 498) / C).round().astype(int), 0, R - 1), np.clip(((np.asarray(x) + 448) / C).round().astype(int), 0, K - 1))
def sees(ex, ez, tx, tz, eye=EYE, up=BUG, far=GUN):
    t = np.linspace(0, 1, 44)[1:-1]; out = np.zeros((len(ex), len(tx)), bool); ty = h(tx, tz) + up; ey = h(ex, ez) + eye
    for a in range(len(ex)):
        dist = np.hypot(tx - ex[a], tz - ez[a]); n = np.nonzero(dist < far)[0]
        if len(n): out[a, n] = ((h(ex[a] + (tx[n, None] - ex[a]) * t, ez[a] + (tz[n, None] - ez[a]) * t) < ey[a] + (ty[n, None] - ey[a]) * t) | (t[None] * dist[n, None] < 4.0)).all(1)      # their own parapet is no obstacle
    return out
def walk(src, free, most=1e9):                                # how far along the ways every place is
    d = np.full((R, K), np.inf); q = []
    for s in src: d[s] = 0.0; q.append((0.0, s))
    heapq.heapify(q)
    while q:
        v, (j, i) = heapq.heappop(q)
        if v > d[j, i] or v > most: continue
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                y, x = j + a, i + b
                if (a or b) and 0 <= y < R and 0 <= x < K and free[y, x]:
                    w = v + C * np.hypot(a, b) * (1 + 0.5 * STEEP[y, x])
                    if w < d[y, x]: d[y, x] = w; heapq.heappush(q, (w, (y, x)))
    return d
def cut(d, s, near):                                          # the places at distance s, put in order as one or more lines
    m = np.isfinite(d) & (d >= s) & (d < s + C * 1.5) & near; lab, n = nd.label(m, np.ones((3, 3))); out = []
    for k in range(1, n + 1):
        j, i = np.nonzero(lab == k)
        if len(j) < 5: continue
        p = np.stack([gx[j, i], gz[j, i]], 1); g = {tuple(v): o for o, v in enumerate(zip(j, i))}      # longest way through the strip, there and back
        def far(o):
            dist = {o: 0}; prev = {}; q = [(0, o)]
            while q:
                v, u = heapq.heappop(q)
                if v > dist[u]: continue
                for a in (-1, 0, 1):
                    for b in (-1, 0, 1):
                        w = g.get((j[u] + a, i[u] + b))
                        if w is not None and w != u and v + np.hypot(a, b) < dist.get(w, 1e9): dist[w] = v + np.hypot(a, b); prev[w] = u; heapq.heappush(q, (dist[w], w))
            e = max(dist, key=dist.get); return e, prev
        e, _ = far(0); f, prev = far(e); l = [f]
        while l[-1] in prev: l.append(prev[l[-1]])
        q = p[l]; q = np.stack([nd.gaussian_filter1d(q[:, c], 2.0, mode='nearest') for c in (0, 1)], 1); out.append(q[::2])      # a point about every 10 m
    return out
length = lambda l: float(np.hypot(*np.diff(l, axis=0).T).sum())
free = ~CLIFF
if FILE == 'scarp':
    for k, (x0, x1, z0, z1) in SHUT.items():
        if k != NAME: free &= ~((gx > x0) & (gx < x1) & (gz > z0) & (gz < z1))
inside = (gx > AREA[0]) & (gx < AREA[1]) & (gz > AREA[2]) & (gz < AREA[3])
# --- 1 the ways: how far along them every place is, and how dense the swarm runs there (1 = as on the open ground it starts from)
d = walk([(1, i) for i in range(K) if free[1, i]], free); back = walk([(R - 2, i) for i in range(K) if free[R - 2, i]], free)
over = d + back; f = np.isfinite(over); over = np.where(f, over - over[f].min(), 0); flow = np.where(f, np.exp(-over / 60.0), 0); band = np.where(f, d / 8, 0).astype(int)
tot = np.bincount(band.ravel(), flow.ravel()); sq = np.bincount(band.ravel(), (flow ** 2).ravel()); wide = nd.gaussian_filter1d(tot ** 2 / (sq + 1e-9) * C * C / 8, 1.0)[band]      # m across which the swarm comes at that distance
dens = flow / (tot[band] * C * C / 8 + 1e-9) * 900.0                     # 900 m of enemy front pressed through it; the denser, the more guns it takes
dens = np.where(f, dens, 0)
# places to stand: level enough to dig, up to the very lip of a cliff
level = np.maximum.reduce([abs(h(gx + a_, gz + b_) - h(gx - a_, gz - b_)) for a_, b_ in ((1.5, 0), (0, 1.5))]) / 3 < 0.6
dl = d.copy()
for a_ in (-1, 0, 1):
    for b_ in (-1, 0, 1):
        n = np.roll(d, (a_, b_), (0, 1)); dl = np.where(~np.isfinite(dl) & level & (abs(np.roll(h(gx, gz), (a_, b_), (0, 1)) - h(gx, gz)) < 2.5), n, dl)
dig = np.isfinite(dl) & (free | level)
big = 3 if (AREA[1] - AREA[0]) * (AREA[3] - AREA[2]) > 250000 else 2      # coarser on a large area, for speed only
m = inside & (flow > 0.12) & np.isfinite(d); m &= (np.arange(R)[:, None] % big == 0) & (np.arange(K)[None] % big == 0)
tj, ti = np.nonzero(m); o_ = np.argsort(d[tj, ti]); tj, ti = tj[o_], ti[o_]; tx, tz, td, tw = gx[tj, ti], gz[tj, ti], d[tj, ti], dens[tj, ti]
m = inside & dig & (STEEP < 0.9) | (inside & dig & ~free); m &= ((np.arange(R)[:, None] % big == 0) & (np.arange(K)[None] % big == 0)) | (nd.binary_dilation(~dig, iterations=1) & ((np.arange(R)[:, None] + np.arange(K)[None]) % 2 == 0) & (big == 2))
fits = wide * (1 / SPACE + 1 / MAN / 10); swamped = (flow > 0.1) & (fits < CROSS * 900.0 / np.maximum(wide, 1))      # in the swarm's way, where the guns and rifles there is room for are fewer than the swarm that comes through calls for
tight = nd.binary_dilation((wide < NARROW) & f & (over < 150), iterations=1, mask=free)      # the floor of a narrow way, wall to wall
pj, pi = np.nonzero(m & ~tight & ~swamped); px, pz, pd = gx[pj, pi], gz[pj, pi], dl[pj, pi]
from concurrent.futures import ThreadPoolExecutor
def look(ex, ez, tx, tz, **k):
    n = np.array_split(np.arange(len(ex)), 8)
    with ThreadPoolExecutor(4) as e: return np.concatenate(list(e.map(lambda i: sees(ex[i], ez[i], tx, tz, **k), n)))
V = look(px, pz, tx, tz); dist = np.hypot(px[:, None] - tx, pz[:, None] - tz)
Q = (V * np.clip((pd[:, None] - td - NEAR) / (SAFE - NEAR), 0, 1) * np.where(dist < RIFLE, 1, 0.4)).astype(np.float32)      # how well each place shoots at each spot
# --- 2 where to kill it: where the best places to shoot from are good, the swarm is squeezed, and the going is steep
best = np.sort(np.partition(Q, len(px) - 12, axis=0)[-12:], axis=0).mean(0); cand = []
for s in np.arange(td.min(), td.max() - ZONE, 16):
    z = (td >= s) & (td < s + ZONE)
    if z.sum() < 5: continue
    w = tw[z] / tw[z].sum(); allin = dens * (np.isfinite(d) & (d >= s) & (d < s + ZONE))
    if (allin * inside).sum() < 0.9 * allin.sum(): continue
    cand.append((float((w * best[z]).sum() * (1 + 0.5 * min((w * tw[z]).sum() / 8, 1)) * (1 + 0.5 * min((w * STEEP[tj, ti][z]).sum() / 0.4, 1))), s, float((w * tw[z]).sum())))
top_ = max(cand)[0]; cand = sorted((q for q in cand if q[0] >= WORSE * top_), key=lambda q: q[1]); run = []      # the set of them, far enough apart, that is worth most together
for k, q in enumerate(cand):
    prev_ = max((run[o] for o in range(k) if q[1] - cand[o][1] >= APART), key=lambda t: t[0], default=(0, [])); run.append((prev_[0] + q[0], prev_[1] + [q]))
zones = max(run, key=lambda t: t[0])[1]
zones.sort(key=lambda q: q[1]); print(NAME, '%d places to shoot from, %d spots on the ways' % (len(px), len(tx)))
# --- 4 the guns
got = np.zeros(len(tx)); bx = np.zeros(len(tx)); bz = np.zeros(len(tx)); ux = (px[:, None] - tx) / (dist + 1e-6); uz = (pz[:, None] - tz) / (dist + 1e-6); guns = []; ok = np.ones(len(px), bool)
for k, (v, s, c) in enumerate(zones):
    need = np.clip(CROSS * tw[(td >= s) & (td < s + ZONE)], CROSS, MOST)
    z = np.nonzero((td >= s) & (td < s + ZONE))[0]; w = tw[z] / tw[z].sum(); q = Q[:, z] * w
    for _ in range(80):
        if (w * np.minimum(got[z] / need, 1)).sum() > 0.92: break
        n = np.hypot(bx[z], bz[z]) + 1e-6; turn = 1 + 0.4 * (1 - abs(ux[:, z] * bx[z] / n + uz[:, z] * bz[z] / n)) * (got[z] > 0)
        gain = (q * turn * np.clip(1 - got[z] / need, 0, 1)).sum(1) * ok
        for g_, k_ in guns:                                    # beside each other in one trench, not in front of each other's guns
            if k_ == k:
                gap = np.hypot(px - px[g_], pz - pz[g_]); dd_ = abs(pd - pd[g_]); gain[(gap < 90) & (dd_ > 0.6 * gap)] *= 0.35
        if any(g_[1] == k for g_ in guns): gain *= np.where(np.min([np.hypot(px - px[g_], pz - pz[g_]) for g_, k_ in guns if k_ == k], 0) < 60, 1.25, 1)
        a = int(gain.argmax())
        if gain[a] < 0.2 * q[a].sum() or q[a].sum() < 1e-4: break
        guns.append((a, k)); ok &= np.hypot(px - px[a], pz - pz[a]) > SPACE; hit = V[a] & (Q[a] > 0.05); got += hit; bx += hit * ux[a]; bz += hit * uz[a]
    print('  killing ground %d at %.0f m along: score %.2f, swarm %.1fx as dense as in the open; %d guns; %.0f%% of it under half the guns wanted or more' % (k + 1, s, v, c, sum(g[1] == k for g in guns), 100 * (w * (got[z] >= need / 2)).sum()))
ga = np.array([g[0] for g in guns])
# --- 5 trenches through the guns, along ground that shoots well
inz = np.zeros(len(tx), bool)
for v, s, c in zones: inz |= (td >= s) & (td < s + ZONE)
F = np.zeros((R, K)); F[pj, pi] = Q[:, inz].sum(1); F = nd.maximum_filter(F, 2 * big - 1); F = np.clip(F / np.percentile(Q[ga][:, inz].sum(1), 50), 0, 1)
cost = 1 + 3 * (1 - F) + 4 * np.maximum(STEEP - 0.5, 0) * free ; cost[np.isin(band, [b for q in zones for b in range(int(q[1] / 8), int((q[1] + ZONE) / 8))]) & (flow > 0.3)] += 4; cost[~dig | tight] = np.inf; cost[d < min(q[1] for q in zones)] = np.inf
cell = lambda x, z: tuple(int(v) for v in at(x, z))
def way(src, goals, most=1e9):
    q = [(0.0, a_) for a_ in src]; dd = {a_: 0.0 for a_ in src}; prev = {}
    while q:
        c, u = heapq.heappop(q)
        if c > most: return None
        if c > dd[u]: continue
        if u in goals:
            l = [u]
            while l[-1] in prev: l.append(prev[l[-1]])
            return l
        for a_ in (-1, 0, 1):
            for b_ in (-1, 0, 1):
                w = (u[0] + a_, u[1] + b_)
                if (a_ or b_) and 0 <= w[0] < R and 0 <= w[1] < K and cost[w] < 1e8:
                    n = c + C * np.hypot(a_, b_) * cost[w]
                    if n < dd.get(w, 1e9): dd[w] = n; prev[w] = u; heapq.heappush(q, (n, w))
sites = [cell(px[a], pz[a]) for a in ga]; left = set(sites); start = max(sites, key=lambda c: dl[c]); left.discard(start); net = {start}; paths = []
while left:
    l = way(net, left)
    if l is None: print('  %d guns left out: no way to them but where the swarm comes' % len(left)); break
    left.discard(l[0]); net |= set(l); left -= net; paths.append(l)
keep = [q for q in range(len(ga)) if sites[q] in net]; ga = ga[keep]; guns = [guns[q] for q in keep]; sites = [sites[q] for q in keep]; ends = []
for g, (a, k) in enumerate(guns):                              # more ways back: from each killing ground's guns to those of the next
    nxt = {sites[q] for q in range(len(guns)) if guns[q][1] == k + 1}; c = sites[g]
    if nxt and all(np.hypot(c[0] - e[0], c[1] - e[1]) * C > 90 for e in ends):
        l = way([c], nxt, 700.0)
        if l: paths.append(l); ends.append(c); net |= set(l)
lines = [np.array([(gx[c], gz[c]) for c in l]) for l in paths]; firing = [np.array([F[c] > 0.35 for c in l]) for l in paths]
fc = sorted({c for l, f_ in zip(paths, firing) for c, v in zip(l, f_) if v} | set(sites)); fj, fi = np.array(fc).T; fx, fz = gx[fj, fi], gz[fj, fi]; fight = len(fc) * C * 1.1
# --- 6 strongpoints: two bear on every trench, so that they cover each other
S = look(px[ga], pz[ga], fx, fz, eye=3.2, up=0.6, far=FORT); un = np.full(len(fc), 2.0); forts = []; own = Q[ga][:, inz].sum(1); own = own / own.max()
while True:
    gain = (S * np.minimum(un, 2)).sum(1) * (0.5 + own)
    for f_ in forts: gain[np.hypot(px[ga] - f_[0], pz[ga] - f_[1]) < 60] = 0
    if forts: gain *= np.where(np.min([np.hypot(px[ga] - f_[0], pz[ga] - f_[1]) for f_ in forts], 0) < 1.6 * FORT, 1, 0.5)
    a = int(gain.argmax())
    if (S[a] * un).sum() * C < 90 or gain[a] == 0: break
    un[S[a]] = np.maximum(un[S[a]] - 1, 0); forts.append((px[ga[a]], pz[ga[a]]))
FO = np.array(forts)
# --- 8 depots and aid posts: so many men each, level, out of the swarm's sight and way, close to the trenches
men = fight / 3.0 + 20 * len(forts); e = np.arange(len(tx))[::max(len(tx) // 150, 1)]; near = nd.distance_transform_edt(~np.isin(np.arange(R * K).reshape(R, K), [c[0] * K + c[1] for c in net])) * C
hj, hi = np.nonzero(dig & free & inside & (STEEP < 0.4) & (near > 9) & (near < 45) & ~tight & (d > min(q[1] for q in zones) + ZONE)); see = look(tx[e], tz[e], gx[hj, hi], gz[hj, hi], eye=1.6, up=1.0); bare = (see & (td[e][:, None] < d[hj, hi])).mean(0) * 8; post = []
n = max(1, round(men / 150)); hx, hz = gx[hj, hi], gz[hj, hi]; dm = np.sort(dl[fj, fi])
for k in range(2 * n):
    mine = dm[int((k // 2 + 0.5) / n * len(dm))]; c = 40 * np.minimum(bare, 1) + 1.0 * near[hj, hi] + 0.4 * np.maximum(mine + 20 - d[hj, hi], 0) + 0.1 * np.maximum(d[hj, hi] - mine - 20, 0) + 99 * (np.hypot(hx[:, None] - FO[:, 0], hz[:, None] - FO[:, 1]).min(1) < 22)
    for q in post: c = c + np.maximum(120 - np.hypot(hx - q[0], hz - q[1]), 0) * (0.5 if q[2] == k % 2 else 0.1) + 99 * (np.hypot(hx - q[0], hz - q[1]) < 16)
    a = int(c.argmin()); post.append((hx[a], hz[a], k % 2))
# --- what the table asks
fd = tight[fj, fi]; reach = np.array([(Q[a] > 0).any() and np.average((pd[a] - td)[Q[a] > 0]) for a in ga])
print('  %.0f m of fighting trench, %d guns, %d strongpoints, about %d men, %d depots, %d aid posts; %.0f%% of the trenches covered by a strongpoint' % (fight, len(ga), len(forts), men, n, n, 100 * (un < 2).mean()))
print('  men standing where the swarm is squeezed to under %.0f m: %.0f%%; the swarm has %.0f m to go to a gun that fires at it (middle), %.0f m at worst; guns stand %.0f m above what they shoot at' % (NARROW, 100 * fd.mean(), np.median(reach), reach.min(), np.mean([h(px[a], pz[a]) - h(tx[inz & V[a]], tz[inz & V[a]]).mean() for a in ga if (inz & V[a]).any()])))
for k in range(len(zones)): g_ = [ga[q] for q in range(len(ga)) if guns[q][1] == k]; print('  guns for ground %d: x %s' % (k + 1, ' '.join('%.0f,%.0f(%.0fm up, way %.0f m wide)' % (px[a], pz[a], h(px[a], pz[a]), wide[pj[a], pi[a]]) for a in g_[:12]))) if NAME == 'spur' else None
print('  separate trench nets: %d' % nd.label(np.isin(np.arange(R * K).reshape(R, K), [c[0] * K + c[1] for c in net]), np.ones((3, 3)))[1])
from PIL import Image, ImageDraw
a = np.gradient(nd.gaussian_filter(H, 0.7)); sh = np.clip(0.6 + (-a[1] * .5 - a[0] * .5) * 0.6, 0.12, 1.15) * (0.8 + 0.25 * np.clip((H - H.min()) / (np.ptp(H)), 0, 1)); im = Image.fromarray(np.stack([sh * c for c in (165, 140, 105)], 2).clip(0, 255).astype(np.uint8)).resize((W * 3, D * 3), Image.BICUBIC); g = ImageDraw.Draw(im, 'RGBA'); P = lambda p: ((p[0] + 450) * 3, (p[1] + 500) * 3)
half = big * C * 1.5
for x, z, w, k in zip(tx, tz, tw, inz):
    X, Z = P((x, z))
    if k: g.rectangle([X - half, Z - half, X + half - 1, Z + half - 1], fill=(235, 120, 30, int(min(50 + 25 * w, 120))))
    elif w > 0.3: g.ellipse([X - 3, Z - 3, X + 3, Z + 3], fill=(215, 60, 200, 110))
for v, s, c in zones:
    lab, n_ = nd.label(np.isfinite(d) & (d >= s + 45), np.ones((3, 3))); 
    for l in cut(d, s + 45, (lab == lab[R - 2, np.argmax(np.isfinite(d[R - 2]))]) & inside & (flow > 0.3)):
        g.line([P(p) for p in l], fill=(250, 225, 60, 255), width=4)
for l, f_ in zip(lines, firing): g.line([P(p) for p in l], fill=(190, 215, 255, 255), width=5)
for l, f_ in zip(lines, firing):
    for a in range(len(l) - 1):
        if f_[a] and f_[a + 1]: g.line([P(l[a]), P(l[a + 1])], fill=(255, 255, 255, 255), width=10)
for a in ga: X, Z = P((px[a], pz[a])); g.ellipse([X - 11, Z - 11, X + 11, Z + 11], fill=(20, 20, 20, 255), outline='white', width=3)
for x, z in forts: X, Z = P((x, z)); g.ellipse([X - 26, Z - 26, X + 26, Z + 26], fill=(200, 40, 30, 235), outline='white', width=5)
for x, z, k in post: X, Z = P((x, z)); g.rectangle([X - 15, Z - 15, X + 15, Z + 15], fill=(60, 110, 235, 255) if k == 0 else (45, 160, 75, 255), outline='white', width=3)
allp = np.concatenate(lines + [np.stack([tx[inz], tz[inz]], 1)]) if NAME != '' else 0; c = (allp.min(0) + allp.max(0)) / 2; r = max(np.ptp(allp[:, 0]), np.ptp(allp[:, 1])) / 2 + 25; q = P(c); r *= 3
im.crop((int(q[0] - r), int(q[1] - r), int(q[0] + r), int(q[1] + r))).resize((900, 900), Image.LANCZOS).save('_scratch/siting_%s.jpg' % NAME, quality=88)
