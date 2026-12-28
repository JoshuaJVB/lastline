"""Where the Guard would fight, worked out from the ground alone. A study before it goes into the game: python tools/siting.py [area] -> _scratch/siting_<area>.jpg;
without an area: the three positions on the cliff wall -> scarp/plan.json, which the game reads (front/siting.gd)
In: a ground, the area the Guard may use, and that the enemy comes from the north edge and wants to the south one. Nothing else is told per place.
The order is that of a real defence: 1 the ways the swarm can come, 2 where to kill it, 3 wire to hold it there, 4 machine guns that bear on that ground from where
they are hard to reach, 5 trenches through the guns, 6 strongpoints that cover the trenches and each other, 7 the next killing ground behind, 8 joining trenches, depots, aid posts.
The numbers below are ours; they say what the Guard is like, and are the same everywhere."""
import numpy as np, heapq, sys
import scipy.ndimage as nd
W, D = 900, 1440; C = 4                                       # m, the grid all this is worked out on
EYE, BUG, RIFLE, GUN = 1.1, 1.0, 110.0, 210.0                 # as on the front (Defence, Garrison)
NEAR, SAFE = 30.0, 150.0      # m the swarm still has to go to reach a man it is shot by: at NEAR he is as good as dead, from SAFE on he is well placed
NARROW = 60.0        # m: where the whole swarm comes through less than this, too few men can stand to stop it
ZONE, APART = 80.0, 100.0     # m along the way: how deep a killing ground is, and how far the next one lies behind it
WORSE = 0.55         # a further killing ground must be at least this good, compared with the best
CROSS, MOST = 3.0, 12.0       # machine guns that should bear on every part of a killing ground where the swarm runs as on open ground; more where it is denser, up to MOST
SPACE = 20.0         # m between guns
MAN = 3.0            # m of trench a rifleman takes, and ten rifles are worth a machine gun
RING, BELT = 11.5, 7.0        # m, a strongpoint and the wire round it (Defence)
FORT = 150.0         # m a strongpoint covers the trenches with fire
AREAS = {'breach': ('scarp', (-200, 190, -170, 260)), 'spur': ('scarp', (-300, -40, -330, 60)), 'canyon': ('scarp', (110, 440, -160, 420)), 'front': ('front', (-440, 440, -330, 100))}
SHUT = {'breach': (-153, 142, -120, -60), 'spur': (-233, -138, -330, -255), 'canyon': (252, 382, -120, -40)}      # one opening at a time: the other two count as held
if len(sys.argv) < 2:                                          # all of the cliff wall, for the game: the spur is worked out round what the breach has dug
    import subprocess, json, os; go = lambda *n: subprocess.Popen([sys.executable, __file__, *n]); os.makedirs('_scratch', exist_ok=True)
    c = go('canyon'); assert go('breach').wait() == 0 and go('spur', 'breach').wait() == 0 and c.wait() == 0
    json.dump([json.load(open('_scratch/plan_%s.json' % n)) for n in ('breach', 'spur', 'canyon')], open('scarp/plan.json', 'w'), separators=(',', ':')); sys.exit()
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
        if len(n): out[a, n] = ((h(ex[a] + (tx[n, None] - ex[a]) * t, ez[a] + (tz[n, None] - ez[a]) * t) < ey[a] + (ty[n, None] - ey[a]) * t) | (t[None] * dist[n, None] < 5.0)).all(1)      # their own parapet is no obstacle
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
TAKEN = np.zeros((R, K), bool)                                 # dug up already by the position next to it: python tools/siting.py spur breach
for o in sys.argv[2:]: TAKEN |= np.load('_scratch/taken_%s.npy' % o)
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
pj, pi = np.nonzero(m & ~tight & ~swamped & ~TAKEN); px, pz, pd = gx[pj, pi], gz[pj, pi], dl[pj, pi]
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
    print('  killing ground %d at %.0f m along: score %.2f, swarm %.1fx as dense as in the open; %d guns; %.0f%% of it within reach of half the guns wanted or more' % (k + 1, s, v, c, sum(g[1] == k for g in guns), 100 * (w * (got[z] >= need / 2)).sum()))
ga = np.array([g[0] for g in guns])
# --- 5 trenches through the guns, along ground that shoots well. Twice: first to see what has to be covered, then again with the strongpoints in their places
inz = np.zeros(len(tx), bool)
for v, s, c in zones: inz |= (td >= s) & (td < s + ZONE)
F = np.zeros((R, K)); F[pj, pi] = Q[:, inz].sum(1); F = nd.maximum_filter(F, 2 * big - 1); F = np.clip(F / np.percentile(Q[ga][:, inz].sum(1), 50), 0, 1)
cost = 1 + 3 * (1 - F) + 4 * np.maximum(STEEP - 0.5, 0) * free ; cost[np.isin(band, [b for q in zones for b in range(int(q[1] / 8), int((q[1] + ZONE) / 8))]) & (flow > 0.3)] += 4; cost[~dig | tight | TAKEN] = np.inf; cost[d < min(q[1] for q in zones)] = np.inf
cell = lambda x, z: tuple(int(v) for v in at(x, z))
NEXT8 = [(a_, b_) for a_ in (-1, 0, 1) for b_ in (-1, 0, 1) if a_ or b_]
def way(src, goals, cost, most=1e9):
    q = [(0.0, a_) for a_ in src]; dd = {a_: 0.0 for a_ in src}; prev = {}
    while q:
        c, u = heapq.heappop(q)
        if c > most: return None
        if c > dd[u]: continue
        if u in goals:
            l = [u]
            while l[-1] in prev: l.append(prev[l[-1]])
            return l
        for a_, b_ in NEXT8:
            w = (u[0] + a_, u[1] + b_)
            if 0 <= w[0] < R and 0 <= w[1] < K and cost[w] < 1e8:
                n = c + C * np.hypot(a_, b_) * cost[w]
                if n < dd.get(w, 1e9): dd[w] = n; prev[w] = u; heapq.heappush(q, (n, w))
    return None
def tree(goals, cost):                                         # one net through all of these, each a set of cells
    left = list(goals); start = max(left, key=lambda q: max(dl[c] for c in q)); left.remove(start); net = set(start); edges = set()
    while left:
        l = way(net, set().union(*left), cost)
        if l is None: break
        edges |= {frozenset(e) for e in zip(l, l[1:])}; net |= set(l)
        for q in list(left):
            if q & net: net |= q; left.remove(q)
    return net, edges, left
sites = [frozenset([cell(px[a], pz[a])]) for a in ga]; net, _, left = tree(dict.fromkeys(sites), cost)
if left: print('  %d guns left out: no way to them but where the swarm comes' % len(left))
keep = [q for q in range(len(ga)) if sites[q] <= net]; ga = ga[keep]; guns = [guns[q] for q in keep]; stage = np.array([g[1] for g in guns])
fc = sorted({c for c in net if F[c] > 0.35} | {c for q in keep for c in sites[q]}); fj, fi = np.array(fc).T; fx, fz = gx[fj, fi], gz[fj, fi]
# --- 6 strongpoints: two bear on every trench, so that they cover each other. Each on the most even ground near by
S = look(px[ga], pz[ga], fx, fz, eye=3.2, up=0.6, far=FORT); un = np.full(len(fc), 2.0); forts = []; own = Q[ga][:, inz].sum(1); own = own / own.max()
rough = nd.maximum_filter(np.where(dig & ~tight & ~TAKEN & (dl > min(q[1] for q in zones)), h(gx, gz), 1e3), footprint=np.hypot(*np.mgrid[-4:5, -4:5]) * C < 15) - nd.minimum_filter(h(gx, gz), footprint=np.hypot(*np.mgrid[-4:5, -4:5]) * C < 15)
while True:
    gain = (S * np.minimum(un, 2)).sum(1) * (0.5 + own)
    for f_ in forts: gain[np.hypot(px[ga] - f_[0], pz[ga] - f_[1]) < 60] = 0
    if forts: gain *= np.where(np.min([np.hypot(px[ga] - f_[0], pz[ga] - f_[1]) for f_ in forts], 0) < 1.6 * FORT, 1, 0.5)
    a = int(gain.argmax())
    if (S[a] * un).sum() * C < 90 or gain[a] == 0: break
    r_ = np.hypot(gx - px[ga[a]], gz - pz[ga[a]]); c = np.where(r_ < 34, rough + 0.1 * r_ - 3 * F + 0.02 * np.maximum(td.min() - d, 0), 1e6)
    for f_ in forts: c[np.hypot(gx - f_[0], gz - f_[1]) < 55] = 1e6
    j, i = np.unravel_index(c.argmin(), c.shape); own[a] = 0; S_ = S[a].copy(); S[a] = False
    if c[j, i] > 60: continue                                  # no room for one here
    un[S_] = np.maximum(un[S_] - 1, 0); forts.append((gx[j, i], gz[j, i], int(stage[a]), float(rough[j, i])))
FO = np.array([f_[:2] for f_ in forts]); fr = np.min([np.hypot(gx - f_[0], gz - f_[1]) for f_ in forts], 0); fn = np.argmin([np.hypot(gx - f_[0], gz - f_[1]) for f_ in forts], 0)
rings = [frozenset(zip(*(int_.tolist() for int_ in np.nonzero((fn == q) & (fr >= RING) & (fr < RING + 6) & dig & ~tight)))) for q in range(len(forts))]
cost[fr < RING] = np.inf; cost[(fr >= RING) & (fr < RING + 6) & dig & ~tight] = 1.0
keep = [q for q in range(len(ga)) if fr[cell(px[ga[q]], pz[ga[q]])] > RING + 7]; ga = ga[keep]; stage = stage[keep]; sites = [frozenset([cell(px[a], pz[a])]) for a in ga]      # the guns that stood there are in the strongpoint now
net, edges, left = tree(list(dict.fromkeys(sites)) + rings, cost); keep = [q for q in range(len(ga)) if sites[q] <= net]; ga = ga[keep]; stage = stage[keep]; sites = [next(iter(sites[q])) for q in keep]
if left: print('  second time: %d left out' % len(left))
heads = [(c, int(k)) for c, k in zip(sites, stage)] + [(min(q), f_[2]) for q, f_ in zip(rings, forts) if q <= net]; ends = []
for c, k in heads:                                             # more ways back: from each killing ground's trenches to those of the next, using what is dug where that is no detour
    nxt = {o for o, k_ in heads if k_ == k + 1}
    if nxt and all(np.hypot(c[0] - e[0], c[1] - e[1]) * C > 90 for e in ends):
        g = np.zeros((R, K), bool); g[tuple(np.array(sorted(net)).T)] = True; c2 = cost * np.where(nd.binary_dilation(g, iterations=3), 2.5, 1.0); c2[g] = 0.6 * cost[g]; l = way([c], nxt, c2, 700.0)
        if l: edges |= {frozenset(e) for e in zip(l, l[1:])}; ends.append(c); net |= set(l)
inring = {c: q for q, r_ in enumerate(rings) for c in r_}
edges = {e for e in edges if len(e) == 2 and len({inring.get(c, -1 - n) for n, c in enumerate(e)}) == 2}; nb = {}
for e in edges: a, b = e; nb.setdefault(a, set()).add(b); nb.setdefault(b, set()).add(a)
full_nb = {c: set(v) for c, v in nb.items()}
for r_ in rings:
    for c in r_: full_nb.setdefault(c, set()).update(o for o in ((c[0] + a_, c[1] + b_) for a_, b_ in NEXT8) if o in r_)
def along(src, most=1e9):                                      # m through the trenches from these cells
    dd = {c: 0.0 for c in src}; q = [(0.0, c) for c in src]; who = {c: c for c in src}
    while q:
        v, u = heapq.heappop(q)
        if v > dd[u] or v > most: continue
        for w in full_nb.get(u, ()):
            n = v + C * np.hypot(w[0] - u[0], w[1] - u[1])
            if n < dd.get(w, 1e9): dd[w] = n; who[w] = who[u]; heapq.heappush(q, (n, w))
    return dd, who
_, who = along(sites + [min(r_, key=lambda c: c) for r_ in rings]); st = {c: int(k) for c, k in heads}; of = {c: st.get(w, 0) for c, w in who.items()}      # which killing ground a piece of trench belongs to: that of the gun nearest to it
fights = {c for c in nb if c not in inring and (F[c] > 0.35 or c in sites)}
chains = []; done = set()                                      # the net as single trenches, from one junction to the next
node = lambda c: len(nb[c]) != 2 or c in inring
for c in sorted(nb):
    if not node(c): continue
    for o in sorted(nb[c]):
        if frozenset((c, o)) in done: continue
        l = [c, o]; done.add(frozenset((c, o)))
        while not node(l[-1]):
            n = next(iter(nb[l[-1]] - {l[-2]})); done.add(frozenset((l[-1], n))); l.append(n)
        chains.append(l)
pieces = []
for l in chains:
    f_ = np.array([c in fights for c in l]); f_ = nd.binary_closing(np.pad(f_, 2, mode='edge'), np.ones(5))[2:-2] | f_
    p = np.array([(gx[c], gz[c]) for c in l]); e0, e1 = p[0].copy(), p[-1].copy()
    for a in (0, -1):
        if l[a] in inring: v = p[a] - FO[inring[l[a]]]; v = FO[inring[l[a]]] + v / np.hypot(*v) * RING; e0, e1 = (v, e1) if a == 0 else (e0, v)
    p = np.stack([nd.gaussian_filter1d(p[:, c], 1.3, mode='nearest') for c in (0, 1)], 1); p[0] = e0; p[-1] = e1; cuts = [0] + [a for a in range(1, len(l) - 1) if f_[a] != f_[a - 1] and len(l) > 4] + [len(l) - 1]
    for a, b in zip(cuts, cuts[1:]):
        if b > a: pieces.append((l[a:b + 1], p[a:b + 1], bool(f_[a:b + 1].mean() > 0.5)))
fc = sorted({c for l, p, f_ in pieces if f_ for c in l if c not in inring} | set(sites)); fj, fi = np.array(fc).T; fx, fz = gx[fj, fi], gz[fj, fi]; fight = sum(length(p) for l, p, f_ in pieces if f_)
un = 2.0 - np.minimum(look(FO[:, 0], FO[:, 1], fx, fz, eye=3.1, up=0.6, far=FORT).sum(0), 2)
# --- 7 stretches: as much trench as one officer looks after, about so much; and where its men go when it is lost
STRETCH = 64.0; parts = []; free_c = set(fc)
while free_c:
    k = min(of.get(c, 0) for c in free_c); mine = {c for c in free_c if of.get(c, 0) == k}; c0 = max(mine, key=lambda c: (abs(c[0] - np.mean([q[0] for q in mine])) + abs(c[1] - np.mean([q[1] for q in mine])), c)); dd, _ = along([c0], 160.0); take = []; last = 0.0
    for c in sorted((c for c in mine if c in dd), key=lambda c: (dd[c], c)):
        if len(take) * C * 1.15 > STRETCH or dd[c] - last > 26: break
        take.append(c); last = dd[c]
    parts.append([k, take]); free_c -= set(take)
for p_ in sorted(parts, key=lambda q: len(q[1])):              # scraps go to whoever is next to them
    if len(p_[1]) * C >= 24 or len(parts) < 2: continue
    dd, _ = along(p_[1], 120.0); o = min((q for q in parts if q is not p_), key=lambda q: min(dd.get(c, 1e3) for c in q[1]) + 60 * (q[0] != p_[0]))
    if min(dd.get(c, 1e3) for c in o[1]) < 60: o[1] += p_[1]; parts.remove(p_)
for n_, k in enumerate(sorted({p_[0] for p_ in parts})):       # no gaps in the count
    for p_ in parts: p_[0] = n_ if p_[0] == k else p_[0]
of2 = {c: n for n, p_ in enumerate(parts) for c in p_[1]}; D_ = [along(p_[1])[0] for p_ in parts]; gap = np.array([[min(D_[a].get(c, 1e3) for c in q[1]) for q in parts] for a in range(len(parts))])
def looks(x, z): v = np.array([np.asarray(tx) - x, np.asarray(tz) - z]); r_ = np.hypot(*v) + 1e-6; s_ = sees([x], [z], tx, tz)[0] * np.where(r_ < RIFLE, 1.0, 0.4) * (1 + 2.0 * inz) * (tw + 0.2); return v / r_, r_, s_
ST = []
for n, (k, cs) in enumerate(parts):
    x, z = np.array([(gx[c], gz[c]) for c in cs]).T; f_ = np.zeros(2)
    for a in range(0, len(cs), max(len(cs) // 5, 1)): v, r_, s_ = looks(x[a], z[a]); f_ += (v * s_).sum(1)
    if np.hypot(*f_) < 1e-6: f_ = np.array([0.0, -1.0])
    a = int(np.hypot(x - x.mean(), z - z.mean()).argmin()); m = len(cs) * C * 1.12
    nxt = sorted((o for o in range(len(parts)) if parts[o][0] > k and gap[n][o] < 900), key=lambda o: (parts[o][0], gap[n][o])); near_ = [o for o in nxt if parts[o][0] == parts[nxt[0]][0]] if nxt else []
    side = sorted((o for o in range(len(parts)) if o != n and parts[o][0] == k and gap[n][o] < 90), key=lambda o: gap[n][o])[:3]
    ST.append(dict(mid=[x[a], z[a]], face=(f_ / np.hypot(*f_)).tolist(), stage=k, long=m, back=near_[:3], after=(near_[:3] + [o for o in nxt if o not in near_][:4]), side=side, path=np.stack([x, z], 1)[::2].tolist()))
for n, e in enumerate(ST): e['ahead'] = [o for o in range(len(ST)) if ST[o]['back'][:1] == [n]] or (sorted((o for o in range(len(ST)) if ST[o]['stage'] == e['stage'] - 1), key=lambda o: gap[n][o])[:1])
men = sum(max(round(e['long'] / MAN * 0.9), 6) for e in ST) + 20 * len(forts); near = nd.distance_transform_edt(~np.isin(np.arange(R * K).reshape(R, K), [c[0] * K + c[1] for c in net])) * C
# --- 8 depots, aid posts, places to rest: side trenches where the swarm cannot look
e = np.arange(len(tx))[::max(len(tx) // 150, 1)]; first = min(q[1] for q in zones); ok = dig & free & ~TAKEN & ~tight & (d > first) & (near < 90) & (STEEP < 0.6); hj, hi = np.nonzero(ok); see = look(tx[e], tz[e], gx[hj, hi], gz[hj, hi], eye=1.6, up=1.0); BARE = np.full((R, K), 9.0); BARE[hj, hi] = np.minimum((see & (td[e][:, None] < d[hj, hi])).mean(0) * 8, 1)
fit = np.where(ok & (near > 5) & (fr > RING + BELT + 2), BARE * 6 + STEEP * 3, 99.0); spots = []
for l, p, f_ in pieces:
    for a in range(1, len(l) - 1):
        t = p[a + 1] - p[a - 1]; t = t / np.hypot(*t)
        for o in (np.array([-t[1], t[0]]), np.array([t[1], -t[0]])):
            m_ = p[a] + o * 9; q = np.array([m_ + t * f__ * 9 + o * u for f__ in (-1, -.5, 0, .5, 1) for u in (-2.5, 0, 3)]); b = float(np.mean(fit[at(q[:, 0], q[:, 1])]))
            if b < 9 and f_: b += 1.0
            if b < 14: spots.append((b, p[a], o, t, float(d[l[a]]), l[a]))
bays = []; n = max(1, round(men / 150)); dm = np.sort(dl[fj, fi])
def bay(kind, long, want, slack):
    best = None
    for b, foot, o, t, dd, c in spots:
        m_ = foot + o * 9; v = 3 * b + slack * abs(dd - want) + sum(max(70 - np.hypot(*(m_ - q[2])), 0) * (0.5 if q[0] == kind else 0.05) for q in bays)
        if any(np.hypot(*(m_ - q[2])) < 24 or np.hypot(*(foot - q[1])) < 5 for q in bays): continue
        if best is None or v < best[0]: best = (v, foot, o, t, c)
    if best: bays.append((kind, best[1], best[1] + best[2] * 9, best[2], best[3], long, best[4]))
for k in range(n):
    for kind, long in (('ammo', 8.0), ('aid', 11.0)): bay(kind, long, dm[int((k + 0.5) / n * len(dm))] + 20, 0.15)
for k in range(max(2, round(men / 60))): bay('rest', 13.0, dm[int((k + 0.5) / max(2, round(men / 60)) * len(dm))] + 40, 0.08)
if sum(q[0] == 'ammo' for q in bays) != sum(q[0] == 'aid' for q in bays): print('  NOT as many depots as aid posts')
# --- the rear: a track to the edge, and by it the big dump, the tents, the field guns, a camp
deep = min((c for c in nb if np.isfinite(back[c])), key=lambda c: back[c]); hind = np.median([back[c] for c in fc if ST[of2[c]]['stage'] == max(q['stage'] for q in ST) and np.isfinite(back[c])])      # where the last trenches lie, seen from the rear
ct = np.where(free & ~TAKEN, 1 + 6 * STEEP ** 2, np.inf); ct[fr < RING + BELT + 2] = np.inf; ct[near < 7] *= 3; ct[np.isfinite(d) & (d < max(q[1] for q in zones) + ZONE)] *= 5; track = way([deep], {(R - 2, i) for i in range(K)}, ct)[::-1]; tp = np.array([(gx[c], gz[c]) for c in track]); tp = np.stack([nd.gaussian_filter1d(tp[:, c], 2.0, mode='nearest') for c in (0, 1)], 1); tp[0] = gx[deep], gz[deep]
tl = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(tp, axis=0).T))]); T_ = np.ones((R, K), bool); T_[tuple(np.array(track).T)] = False; tdist, (ij, ii) = nd.distance_transform_edt(T_, return_indices=True); tdist *= C; idx = np.zeros((R, K)); idx[tuple(np.array(track).T)] = tl; tal = idx[ij, ii]
bad = np.where(free & ~TAKEN & ~tight, STEEP, 9.0); rear = {}; used = []
def place(name, hz_, hx_, from_, w=0.05):
    b = nd.maximum_filter(bad, (2 * hz_ + 1, 2 * hx_ + 1)); c = b * 60 + abs(tdist - hz_ * C - 8) * 0.3 + np.abs(tal - from_) * w + np.where(BARE < 9, BARE * 10, 4) + np.where((tdist < hz_ * C + 3) | (near < max(hz_, hx_) * C + 6) | (fr < RING + BELT + max(hz_, hx_) * C) | ~(back < hind) | (np.isfinite(d) & (d < max(q[1] for q in zones) + ZONE + 20)), 500, 0)
    for x, z, r_ in used: c += 500 * ((abs(gx - x) < (r_[1] + hx_) * C + 2) & (abs(gz - z) < (r_[0] + hz_) * C + 2))
    j, i = np.unravel_index(c.argmin(), c.shape); used.append((gx[j, i], gz[j, i], (hz_, hx_))); return [float(gx[j, i]), float(gz[j, i])], float(b[j, i])
rear['dump'], a1 = place('dump', 2, 2, 35); rear['aid'], a2 = place('aid', 2, 3, 45); rear['battery'], a3 = place('battery', 2, 6, 60); rear['camp'] = [place('camp', 2, 2, 80 + 12 * k)[0] for k in range(max(2, round(men / 70)))]
# mortars: out of sight, a little behind the trenches; ground no gun reaches is worked out for them beforehand
yaws = []; hit = np.zeros(len(tx))
for a, k in zip(ga, stage):
    v, r_, s_ = looks(px[a], pz[a]); s_ = s_ * (r_ < GUN) * np.where((td >= zones[k][1]) & (td < zones[k][1] + ZONE), 3, 1); y = np.arctan2(v[0], -v[1]); t = np.arange(-3.14, 3.14, 0.1); inarc = abs((y[None] - t[:, None] + np.pi) % (2 * np.pi) - np.pi) < 0.6; b = int((inarc * s_).sum(1).argmax()); yaws.append(float(t[b])); hit += inarc[b] & (s_ > 0)
tubes = []; c = np.where(ok & (STEEP < 0.45) & (fr > RING + BELT + 8), BARE * 12 + STEEP * 6 + 0.12 * abs(near - 16) + 99 * (near < 11), 1e3)
for q in bays: c[np.hypot(gx - q[2][0], gz - q[2][1]) < 18] = 1e3
for x, z, r_ in used: c[(abs(gx - x) < r_[1] * C + 10) & (abs(gz - z) < r_[0] * C + 10)] = 1e3
c[tdist < 9] = 1e3
for k in range(max(2, round(men / 100))):
    v = c + abs(dl - dm[int((k + 0.5) / max(2, round(men / 100)) * len(dm))] - 25).clip(0, 400) * 0.03; j, i = np.unravel_index(np.nan_to_num(v, nan=1e6, posinf=1e6).argmin(), c.shape)
    if c[j, i] > 99: break
    tubes.append([float(gx[j, i]), float(gz[j, i])]); c[np.hypot(gx - gx[j, i], gz - gz[j, i]) < 22] = 1e3
marks = []; un_ = (hit == 0) & (td > first - 60) & (td < max(q[1] for q in zones) + ZONE) & (tw > 0.2)
while un_.any() and len(marks) < 10:
    a = max(np.nonzero(un_)[0], key=lambda a: (np.hypot(tx[un_] - tx[a], tz[un_] - tz[a]) < 15).sum()); 
    if (np.hypot(tx[un_] - tx[a], tz[un_] - tz[a]) < 15).sum() < 2: break
    marks.append([float(tx[a]), float(tz[a])]); un_ &= np.hypot(tx - tx[a], tz - tz[a]) > 19
# --- 3 wire: across the middle of every killing ground
wire = []
for v, s, c in zones:
    lab, n_ = nd.label(np.isfinite(d) & (d >= s + 45), np.ones((3, 3)))
    for l in cut(d, s + 45, (lab == lab[R - 2, np.argmax(np.isfinite(d[R - 2]))]) & inside & (flow > 0.3) & (near > 9) & (fr > RING + BELT + 3) & ~TAKEN): wire.append(l)
# --- what the table asks
fd = tight[fj, fi]; reach = np.array([(Q[a] > 0).any() and np.average((pd[a] - td)[Q[a] > 0]) for a in ga]); seen_, ext = set(), 0
for c in full_nb:
    if c not in seen_: ext += 1; seen_ |= set(along([c])[0])
print('  %.0f m of fighting trench in %d stretches (%s per killing ground), %d guns and %d strongpoints (roughest ground %.1f m up and down), about %d men; %.0f%% of the trenches covered by a strongpoint' % (fight, len(ST), '/'.join(str(sum(q['stage'] == k for q in ST)) for k in range(max(q['stage'] for q in ST) + 1)), len(ga), len(forts), max(f_[3] for f_ in forts), men, 100 * (un < 2).mean()))
print('  men standing where the swarm is squeezed to under %.0f m: %.0f%%; the swarm has %.0f m to go to a gun that fires at it (middle), %.0f m at worst; separate trench nets: %d' % (NARROW, 100 * fd.mean(), np.median(reach), reach.min(), ext))
print('  side trenches %s, mortars %d, marks %d, slope under dump %.2f aid %.2f battery %.2f; no way back: %s' % ({k: sum(q[0] == k for q in bays) for k in ('ammo', 'aid', 'rest')}, len(tubes), len(marks), a1, a2, a3, [n for n, q in enumerate(ST) if not q['back'] and q['stage'] < max(o['stage'] for o in ST)]))
import json
near_st = lambda c: min(range(len(ST)), key=lambda n: D_[n].get(c, 1e3))
rnd = lambda o: round(float(o), 2) if isinstance(o, (float, np.floating)) else int(o) if isinstance(o, np.integer) else [rnd(q) for q in o] if isinstance(o, (list, tuple, np.ndarray)) else {k: rnd(v) for k, v in o.items()} if isinstance(o, dict) else o
def fort_out(q, f_):
    v, r_, s_ = looks(f_[0], f_[1]); y = (v * s_).sum(1); o = sorted(range(len(ST)), key=lambda n: min(D_[n].get(c, 1e3) for c in rings[q]))[:2]
    return dict(c=f_[:2], face=float(np.arctan2(y[0], -y[1])), near=o, stage=ST[o[0]]['stage'])
json.dump(rnd(dict(name=NAME, eye=EYE, lines=[dict(p=p, s=[of2.get(c, -1) for c in l]) for l, p, f_ in pieces if f_], links=[p for l, p, f_ in pieces if not f_],
    guns=[dict(p=[px[a], pz[a]], yaw=y, s=of2[c]) for a, y, c in zip(ga, yaws, sites)], forts=[fort_out(q, f_) for q, f_ in enumerate(forts)], stretches=ST,
    bays=[dict(kind=q[0], foot=q[1], mid=q[2], out=q[3], t=q[4], long=q[5], s=near_st(q[6])) for q in bays], track=tp[::2], rear=rear, mortars=tubes, marks=marks, wire=wire)), open('_scratch/plan_%s.json' % NAME, 'w'))
taken = np.zeros((R, K), bool); taken[tuple(np.array(sorted(net)).T)] = True; taken = nd.binary_dilation(taken, iterations=4)
for x, z, r_ in used: taken |= (abs(gx - x) < r_[1] * C + 8) & (abs(gz - z) < r_[0] * C + 8)
np.save('_scratch/taken_%s.npy' % NAME, taken)
from PIL import Image, ImageDraw
a = np.gradient(nd.gaussian_filter(H, 0.7)); sh = np.clip(0.6 + (-a[1] * .5 - a[0] * .5) * 0.6, 0.12, 1.15) * (0.8 + 0.25 * np.clip((H - H.min()) / (np.ptp(H)), 0, 1)); im = Image.fromarray(np.stack([sh * c for c in (165, 140, 105)], 2).clip(0, 255).astype(np.uint8)).resize((W * 3, D * 3), Image.BICUBIC); g = ImageDraw.Draw(im, 'RGBA'); P = lambda p: ((p[0] + 450) * 3, (p[1] + 500) * 3)
half = big * C * 1.5
for x, z, w, k in zip(tx, tz, tw, inz):
    X, Z = P((x, z))
    if k: g.rectangle([X - half, Z - half, X + half - 1, Z + half - 1], fill=(235, 120, 30, int(min(50 + 25 * w, 120))))
    elif w > 0.3: g.ellipse([X - 3, Z - 3, X + 3, Z + 3], fill=(215, 60, 200, 110))
for l in wire: g.line([P(p) for p in l], fill=(250, 225, 60, 255), width=4)
g.line([P(p) for p in tp], fill=(150, 110, 70, 255), width=6); hue = [(255, 255, 255), (255, 190, 120), (150, 230, 150), (240, 150, 240), (120, 220, 240)]
for l, p, f_ in pieces: g.line([P(q) for q in p], fill=(190, 215, 255, 255), width=5)
for l, p, f_ in pieces:
    if f_:
        for c, a, b in zip(l, p, p[1:]): n = of2.get(c, 0); q = hue[ST[n]['stage'] % 5]; q = q if n % 2 else tuple(int(v * 0.72) for v in q); g.line([P(a), P(b)], fill=q + (255,), width=10)
for a, y in zip(ga, yaws): X, Z = P((px[a], pz[a])); g.line([X, Z, X + 30 * np.sin(y), Z - 30 * np.cos(y)], fill=(20, 20, 20, 255), width=5); g.ellipse([X - 9, Z - 9, X + 9, Z + 9], fill=(20, 20, 20, 255), outline='white', width=3)
for f_ in forts: X, Z = P(f_[:2]); g.ellipse([X - 35, Z - 35, X + 35, Z + 35], fill=(200, 40, 30, 215), outline='white', width=5)
for q in bays: X, Z = P(q[2]); t = q[4] * q[5] * 1.5; g.line([P(q[1]), (X, Z)], fill=(190, 215, 255, 255), width=5); g.line([X - t[0], Z - t[1], X + t[0], Z + t[1]], fill={'ammo': (60, 110, 235, 255), 'aid': (45, 160, 75, 255), 'rest': (120, 90, 60, 255)}[q[0]], width=13)
for x, z in tubes: X, Z = P((x, z)); g.ellipse([X - 10, Z - 10, X + 10, Z + 10], outline=(255, 120, 0, 255), width=5)
for x, z, r_ in used: X, Z = P((x, z)); g.rectangle([X - r_[1] * 12, Z - r_[0] * 12, X + r_[1] * 12, Z + r_[0] * 12], outline=(255, 255, 255, 255), width=4)
allp = np.concatenate([p for l, p, f_ in pieces] + [np.stack([tx[inz], tz[inz]], 1)]) if NAME != '' else 0; c = (allp.min(0) + allp.max(0)) / 2; r = max(np.ptp(allp[:, 0]), np.ptp(allp[:, 1])) / 2 + 25; q = P(c); r *= 3
im.crop((int(q[0] - r), int(q[1] - r), int(q[0] + r), int(q[1] + r))).resize((900, 900), Image.LANCZOS).save('_scratch/siting_%s.jpg' % NAME, quality=88)
