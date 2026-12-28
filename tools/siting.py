"""Where the Guard would dig, worked out from the ground alone. A study before it goes into the game: python tools/siting.py [area] -> _scratch/siting_<area>.jpg
In: a ground, the area the Guard may use, and the fact that the enemy comes from the north edge and wants to the south one. Nothing else is told per place.
A line is a cut across the ways the swarm can take: all places equally far along them. So it bends round whatever opening it holds.
The line worth most is dug first, then the next, given what is already under fire, until none is worth its men. The same for strongpoints.
Worth is counted in metres of the swarm's way that come under fire. The numbers below are ours; they say what the Guard is like, and are the same everywhere."""
import numpy as np, heapq, sys
import scipy.ndimage as nd
W, D = 900, 1440; C = 4                                       # m, the grid all this is worked out on
EYE, BUG, RIFLE, GUN = 1.4, 1.0, 110.0, 210.0                 # as on the front (Defence, Garrison)
FAR = 0.35           # fire beyond rifle range: only the machine guns
PRICE = 40.0         # m of way a line has to bring under fire to be worth its men, if it is as short as a line can be there; longer ones in proportion
SHORT = 100.0        # m: shorter than this saves no more men
SQUAD = 30.0         # m: even the smallest plug takes a squad
LATER = 0.75         # every further line counts for less: fewer live to man it
TWICE = 0.6          # ground already under fire is worth this much more the second time, nothing the third
GAP = 30.0           # m between lines at least
FORT = 22.0          # m of way a strongpoint has to add
AREAS = {'breach': ('scarp', (-300, 300, -160, 330)), 'spur': ('scarp', (-300, -40, -330, 60)), 'canyon': ('scarp', (110, 440, -160, 420)), 'front': ('front', (-440, 440, -330, 100))}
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
d = walk([(1, i) for i in range(K) if free[1, i]], free); back = walk([(R - 2, i) for i in range(K) if free[R - 2, i]], free)
over = d + back; over = over - np.nanmin(np.where(np.isfinite(over), over, np.nan)); flow = np.where(np.isfinite(over), np.exp(-np.where(np.isfinite(over), over, 0) / 60.0), 0)      # how much of the swarm comes by
m = (flow > 0.08); m[1::2] = False; m[:, 1::2] = False; tj, ti = np.nonzero(m); tx, tz, td, tw = gx[tj, ti], gz[tj, ti], d[tj, ti], flow[tj, ti]
band = (td / 8).astype(int); total = np.bincount(band, tw) + 1e-9
metres = lambda v: float((np.bincount(band, tw * v, minlength=len(total)) / total).sum() * 8)      # of the way, averaged over everything that comes along it
def fire(p, v): dist = np.hypot(p[:, 0, None] - tx, p[:, 1, None] - tz); return v * np.where(dist < RIFLE, 1.0, FAR)
def needed(s):                                                # what of the cut at s really lies between the enemy and the rear
    lab, n = nd.label(np.isfinite(d) & (d >= s), np.ones((3, 3))); return lab == lab[R - 2, np.argmax(np.isfinite(d[R - 2]))]
def settle(l, s):                                             # each stretch moves up to 14 m forward or back to where it sees more and stands more level
    n = len(l); t = np.gradient(l, axis=0); o = np.stack([t[:, 1], -t[:, 0]], 1); o /= np.hypot(*o.T)[:, None] + 1e-9; off = np.arange(-14, 15, 4.0); P = l[:, None] + o[:, None] * off[None, :, None]
    q = P.reshape(-1, 2); jj, ii = at(q[:, 0], q[:, 1]); ahead = td < s; view = (sees(q[:, 0], q[:, 1], tx[ahead], tz[ahead], far=RIFLE) * tw[ahead]).sum(1); cost = -view / (view.max() + 1e-9) * 3 + 5 * np.maximum(STEEP[jj, ii] - 0.35, 0) + 50 * ~free[jj, ii]; cost = cost.reshape(n, -1)
    best = cost[0]; frm = []
    for k in range(1, n): m_ = best[None] + 0.9 * ((off[:, None] - off[None]) / 4) ** 2 * 0.5; b = m_.argmin(1); frm.append(b); best = m_.min(1) + cost[k]
    e = int(best.argmin()); pick = [e]
    for b in frm[::-1]: e = int(b[e]); pick.append(e)
    r = P[np.arange(n), pick[::-1]]; return np.stack([nd.gaussian_filter1d(r[:, c], 0.7, mode='nearest') for c in (0, 1)], 1)
look = []
for s in np.arange(np.nanmin(np.where(inside & free & np.isfinite(d), d, np.nan)), d[inside & np.isfinite(d)].max(), 8):
    got = [l for l in cut(d, s, needed(s)) if length(l) > 8]
    if not got: continue
    p = np.concatenate(got); jj, ii = at(p[:, 0], p[:, 1])
    if inside[jj, ii].mean() < 0.95: continue                  # it cannot be closed inside the area
    look.append((s, got, p, sum(map(length, got))))
low = max(min(q[3] for q in look), SHORT); seen = np.zeros(len(tx)); lines = []; V = {s: fire(p, sees(p[:, 0], p[:, 1], tx, tz)) for s, got, p, L in look}
print(NAME, 'cuts to choose from', len(look), 'shortest %.0f m' % min(q[3] for q in look))
while len(lines) < 9:
    best = None
    for s, got, p, L in look:
        if any(abs(s - q['s']) < GAP for q in lines): continue
        full = np.minimum(V[s].sum(0) * (td < s - 4) / 3.0, 1.0); gain = metres(np.minimum(seen + full, 1 + TWICE) - np.minimum(seen, 1 + TWICE)) * LATER ** len(lines); jj, ii = at(p[:, 0], p[:, 1])
        worth = gain - PRICE * max(L, SQUAD) / low - 40.0 * (STEEP[jj, ii] > 0.6).mean()
        if best is None or worth > best['worth']: best = dict(worth=worth, gain=gain, s=s, got=got, L=L)
    if best is None or best['worth'] <= 0: break
    best['got'] = [settle(l, best['s']) if len(l) > 4 else l for l in best['got']]; p = best['p'] = np.concatenate(best['got']); seen += np.minimum(fire(p, sees(p[:, 0], p[:, 1], tx, tz)).sum(0) * (td < best['s'] - 4) / 3.0, 1.0); lines.append(best)
cover = lambda q: np.minimum(fire(q['p'], sees(q['p'][:, 0], q['p'][:, 1], tx, tz)).sum(0) * (td < q['s'] - 4) / 3.0, 1.0)
for q in lines: q['v'] = cover(q)
while len(lines) > 1:                                          # a line the later ones have made needless is not dug
    seen = sum(q['v'] for q in lines); left = [metres(np.minimum(seen, 1 + TWICE) - np.minimum(seen - q['v'], 1 + TWICE)) * LATER ** (len(lines) - 1) - PRICE * max(q['L'], SQUAD) / low for q in lines]; k = int(np.argmin(left))
    if left[k] > 0: break
    print('  dropped the line at %.0f m: the others do its work' % lines[k]['s']); lines.pop(k)
seen = sum(q['v'] for q in lines); lines.sort(key=lambda q: q['s'])
for k, q in enumerate(lines):                                  # the two things a line is for: the ground in front of it, and the trench before it
    v = sees(q['p'][:, 0], q['p'][:, 1], tx, tz, far=RIFLE) & (td < q['s'] - 4); q['eyes'] = (v.sum(1) * 16.0 * 4 > 1500).mean()      # a sample stands for 64 m2
    q['mate'] = sees(q['p'][:, 0], q['p'][:, 1], lines[k - 1]['p'][:, 0], lines[k - 1]['p'][:, 1], up=0.5).any(1).mean() if k else -1
    print('  line %d: %3.0f%% of it has a field of fire in rifle range%s; pieces: %s' % (k + 1, q['eyes'] * 100, ', %3.0f%% sees the trench ahead' % (q['mate'] * 100) if k else '', ', '.join('%.0f m (detour %.0f)' % (length(l), np.min(over[at(l[:, 0], l[:, 1])])) for l in q['got'])))
for q in lines: print('  line at %4.0f m along: %3.0f m long, adds %3.0f m of way under fire' % (q['s'], q['L'], q['gain']))
first = lines[0]['s']; pts = np.concatenate([q['p'] for q in lines]); held = np.isfinite(d) & (d > first + 6) & inside & free
# --- strongpoints: any level place on our side within reach of a line
near = walk([tuple(map(int, v)) for v in zip(*at(pts[:, 0], pts[:, 1]))], held | (abs(d - first) < 24), 90.0); m = np.isfinite(near) & held & (nd.maximum_filter(STEEP, 7) < 0.55); m[::3] &= True; m[1::3] = False; m[2::3] = False; m[:, 1::3] = False; m[:, 2::3] = False
cj, ci = np.nonzero(m); cx, cz = gx[cj, ci], gz[cj, ci]; v = sees(cx, cz, tx, tz, eye=3.2); forts = []
for k in range(8):
    gain = np.array([metres(np.minimum(seen + v[a] * 0.7, 2.2) - np.minimum(seen, 2.2)) for a in range(len(cx))]) * LATER ** k - 0.05 * near[cj, ci]
    for f in forts: gain[np.hypot(cx - f[0], cz - f[1]) < 55] = 0
    a = int(gain.argmax())
    if gain[a] < FORT: break
    forts.append((cx[a], cz[a], gain[a])); seen += v[a] * 0.7
    print('  strongpoint at %4.0f %4.0f, height %.0f: adds %.0f m' % (cx[a], cz[a], h(cx[a], cz[a]), gain[a]))
# --- trenches that join all of it, where the enemy sees least
far = (td < first - 15) & (td > first - 120); e = np.nonzero(far)[0][::max(int(far.sum() / 60), 1)]; hj, hi = np.nonzero(held | (np.isfinite(d) & (d > first - 14) & inside & free)); bare = np.zeros((R, K)); bare[hj, hi] = sees(tx[e], tz[e], gx[hj, hi], gz[hj, hi], eye=1.6, up=1.0).mean(0)
def way(a, goals):
    q = [(0.0, a)]; dist = {a: 0.0}; prev = {}
    while q:
        c, u = heapq.heappop(q)
        if u in goals:
            l = [u]
            while l[-1] in prev: l.append(prev[l[-1]])
            return c, np.array([(gx[t], gz[t]) for t in l[::-1]])
        for a_ in (-1, 0, 1):
            for b_ in (-1, 0, 1):
                w = (u[0] + a_, u[1] + b_)
                if (a_ or b_) and 0 <= w[0] < R and 0 <= w[1] < K and free[w] and d[w] > first - 16 and np.isfinite(d[w]):
                    n = c + C * np.hypot(a_, b_) * (1 + 3 * bare[w] + 2 * max(STEEP[w] - 0.3, 0))
                    if n < dist.get(w, 1e9): dist[w] = n; prev[w] = u; heapq.heappush(q, (n, w))
    return None
links = []; cell = lambda p: tuple(int(v) for v in at(p[0], p[1]))
for a, b in zip(lines, lines[1:]):
    goals = {cell(p) for p in b['p']}
    for l in a['got']:
        n = max(2, round(length(l) / 60)) if length(l) > 50 else 1
        for k in range(n):
            c = l[int(np.clip((k + 0.5) / n * len(l), 0, len(l) - 1))]; r = way(cell(c), goals)
            if r: links.append(r[1])
    for l in b['got']:                                         # no piece of a line is left on its own
        if not any(min(np.hypot(*(l - q[-1]).T)) < 14 for q in links): r = way(cell(l[len(l) // 2]), {cell(p) for p in a['p']}); links += [r[1]] if r else []
for f in forts: r = way(cell(f), {cell(p) for p in pts}); links += [r[1]] if r and len(r[1]) > 1 else []
# --- depots and aid posts: one of each for so many men, level, out of sight, close to the trenches they serve
men = sum(q['L'] for q in lines) / 3.0 + 20 * len(forts); joint = np.concatenate([l for l in links]) if links else pts; post = []
jj, ii = np.nonzero(held & (STEEP < 0.35)); px, pz = gx[jj, ii], gz[jj, ii]; to = np.min(np.hypot(px[:, None] - joint[:, 0], pz[:, None] - joint[:, 1]), 1); hid = bare[jj, ii]; deep = d[jj, ii] - first
share = np.cumsum([q['L'] for q in lines]) / sum(q['L'] for q in lines); n = max(1, round(men / 150))
for k in range(2 * n):
    mine = lines[int(np.searchsorted(share, (k // 2 + 0.5) / n))]['s'] - first      # the line whose men it serves: it lies behind that one
    c = 60 * hid + np.abs(to - 9) * 1.5 + np.maximum(mine + 20 - deep, 0) * 2 + np.maximum(deep - mine - 20, 0) * 0.5
    for q in post: c = c + np.maximum(70 - np.hypot(px - q[0], pz - q[1]), 0) * (0.35 if q[2] == k % 2 else 0.12) + 99 * (np.hypot(px - q[0], pz - q[1]) < 16)
    for f in forts: c = c + 99 * (np.hypot(px - f[0], pz - f[1]) < 22)
    c = c + 99 * (np.min(np.hypot(px[:, None] - pts[:, 0], pz[:, None] - pts[:, 1]), 1) < 10); a = int(c.argmin()); post.append((px[a], pz[a], k % 2))
a = td < lines[-1]['s']; print('  %d lines, %d strongpoints, %d joining trenches, about %d men, %d depots and %d aid posts; under fire: %.0f m of the way' % (len(lines), len(forts), len(links), men, (len(post) + 1) // 2, len(post) // 2, metres(np.minimum(seen, 1) * a)))
net = nd.label(sum(np.bincount(np.ravel_multi_index(at(np.interp(np.linspace(0, len(l) - 1, len(l) * 6), range(len(l)), l[:, 0]), np.interp(np.linspace(0, len(l) - 1, len(l) * 6), range(len(l)), l[:, 1])), (R, K)), minlength=R * K) for l in links + [l for q in lines for l in q['got']]).reshape(R, K) > 0, np.ones((3, 3)))
print('  separate trench nets: %d %s' % (net[1], [int((net[0] == k + 1).sum()) for k in range(net[1])]))
from PIL import Image, ImageDraw
a = np.gradient(nd.gaussian_filter(H, 0.7)); sh = np.clip(0.6 + (-a[1] * .5 - a[0] * .5) * 0.6, 0.12, 1.15) * (0.8 + 0.25 * np.clip((H - H.min()) / (np.ptp(H)), 0, 1)); im = Image.fromarray(np.stack([sh * c for c in (165, 140, 105)], 2).clip(0, 255).astype(np.uint8)).resize((W * 3, D * 3), Image.BICUBIC); g = ImageDraw.Draw(im, 'RGBA'); P = lambda p: ((p[0] + 450) * 3, (p[1] + 500) * 3)
for x, z, v_, w in zip(tx, tz, seen, tw):
    X, Z = P((x, z)); g.ellipse([X - 5, Z - 5, X + 5, Z + 5], fill=(215, 60, 200, int(150 * w)) if v_ < .3 else (255, 160, 40, int(170 * w)))
for l in links: g.line([P(p) for p in l], fill=(205, 225, 255, 255), width=5)
for k, q in enumerate(lines):
    for l in q['got']: g.line([P(p) for p in l], fill=(255, 255, 255, 255), width=10)
for x, z, _ in forts: X, Z = P((x, z)); g.ellipse([X - 30, Z - 30, X + 30, Z + 30], fill=(200, 40, 30, 235), outline='white', width=5)
for x, z, k in post: X, Z = P((x, z)); g.rectangle([X - 15, Z - 15, X + 15, Z + 15], fill=(60, 110, 235, 255) if k == 0 else (45, 160, 75, 255), outline='white', width=3)
allp = np.concatenate([pts] + links + [np.array([f[:2] for f in forts]).reshape(-1, 2)]); c = (allp.min(0) + allp.max(0)) / 2 - (0, 25); r = max(np.ptp(allp[:, 0]) / 2, np.ptp(allp[:, 1]) / 2) + 55; q = P(c); r *= 3
im = im.crop((int(q[0] - r), int(q[1] - r), int(q[0] + r), int(q[1] + r))).resize((900, 900), Image.LANCZOS); im.save('_scratch/siting_%s.jpg' % NAME, quality=88)
