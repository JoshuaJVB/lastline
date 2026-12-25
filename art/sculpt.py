"""Our own figures, sculpted by script and baked down: detailed shapes are described as distances, turned into a mesh, reduced to a
triangle budget, and the detail (colour, creases, surface direction) is baked into textures. Runs in headless Blender (numpy, openvdb).
Everything is written facing +Z, Y up, metres. Nothing here is taken from another game."""
import bpy, bmesh, numpy as np, openvdb, json, os, math, time
F = np.float32

# ---------- noise
def _h(i, j, k):
    n = (i * 374761393 + j * 668265263 + k * 1274126177) & 0xffffffff; n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff).astype(F) / 65535.0
def noise(p, f=1.0):
    q = p * np.asarray(f, F); i = np.floor(q).astype(np.int64); t = (q - i).astype(F); t = t * t * (3 - 2 * t); o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                o = o + _h(i[:, 0] + a, i[:, 1] + b, i[:, 2] + c) * (t[:, 0] if a else 1 - t[:, 0]) * (t[:, 1] if b else 1 - t[:, 1]) * (t[:, 2] if c else 1 - t[:, 2])
    return o
def fbm(p, f): return noise(p, f) * 0.55 + noise(p + 7.3, np.asarray(f) * 2.1) * 0.3 + noise(p + 3.1, np.asarray(f) * 4.3) * 0.15
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t, F); return a * (1 - t[..., None]) + b * t[..., None] if np.ndim(a) and np.shape(a)[-1] == 3 else a * (1 - t) + b * t
C = lambda *c: np.array(c, F)

# ---------- shapes. Each has d(P) -> distance, info; paint(P, info) -> colour, gloss
class Shape:
    k = 0.02; cut = False; lo = hi = None; look = None
    def box_of(s, pts, r): s.lo = np.min(pts, 0) - r; s.hi = np.max(pts, 0) + r
    def paint(s, P, i):
        c, g = s.look(P, *i) if callable(s.look) else (s.look, 0.3)
        return np.broadcast_to(np.asarray(c, F), P.shape), np.broadcast_to(np.asarray(g, F), (len(P),))

class Tube(Shape):
    """Along a curve; radii (across, up). detail(s, a, P) -> metres added; s 0..1 along, a angle, pi/2 = up. clip(s, a, P) -> metres outside of it."""
    def __init__(s, pts, radii, look, k=0.02, detail=None, clip=None, side=(1, 0, 0), n=20, cut=False):
        p = np.array(pts, F); r = np.array([(x, x) if np.isscalar(x) else x for x in radii], F); u = np.linspace(0, len(p) - 1, n + 1)
        def cr(v):
            o = []
            for t in u:
                i = min(int(t), len(v) - 2); f = t - i; a, b, c, d = v[max(i - 1, 0)], v[i], v[i + 1], v[min(i + 2, len(v) - 1)]
                o.append(0.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
            return np.array(o, F)
        s.p = cr(p); s.r = np.maximum(cr(r), 0.002); s.look = look; s.k = k; s.detail = detail; s.clip = clip; s.side = np.array(side, F); s.cut = cut
        L = np.linalg.norm(np.diff(s.p, axis=0), axis=1); s.s = np.concatenate([[0], np.cumsum(L)]) / L.sum(); e = s.p[-1] - s.p[0]; e = np.cross(e, s.side); s.f = -1.0 if e[1] < -0.3 * np.linalg.norm(e) else 1.0; s.len = L.sum(); s.box_of(s.p, s.r.max() + 0.06)
    def d(s, P):
        best = np.full(len(P), 1e9, F); bi = np.zeros(len(P), np.int32); bt = np.zeros(len(P), F)
        for i in range(len(s.p) - 1):
            e = s.p[i + 1] - s.p[i]; q = P - s.p[i]; t = np.clip(q @ e / max(e @ e, 1e-9), 0, 1); m = q - t[:, None] * e; dd = np.einsum('ij,ij->i', m, m); w = dd < best
            best[w] = dd[w]; bi[w] = i; bt[w] = t[w]
        a = s.p[bi]; e = s.p[bi + 1] - a; T = e / np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9); q = P - a - bt[:, None] * e
        X = s.side - (T @ s.side)[:, None] * T; X /= np.maximum(np.linalg.norm(X, axis=1, keepdims=True), 1e-6); Y = np.cross(T, X) * s.f
        r = s.r[bi] * (1 - bt[:, None]) + s.r[bi + 1] * bt[:, None]; x = np.einsum('ij,ij->i', q, X); y = np.einsum('ij,ij->i', q, Y); z = np.einsum('ij,ij->i', q, T); rz = r.min(1)
        k0 = np.sqrt((x / r[:, 0]) ** 2 + (y / r[:, 1]) ** 2 + (z / rz) ** 2); k1 = np.sqrt((x / r[:, 0] ** 2) ** 2 + (y / r[:, 1] ** 2) ** 2 + (z / rz ** 2) ** 2)
        d = np.where(k0 > 1e-4, k0 * (k0 - 1) / np.maximum(k1, 1e-6), -rz); u = s.s[bi] * (1 - bt) + s.s[bi + 1] * bt; ang = np.arctan2(y / r[:, 1], x / r[:, 0])
        if s.detail: d = d - s.detail(u, ang, P)
        if s.clip: d = np.maximum(d, s.clip(u, ang, P))
        return d.astype(F), (u, ang)

class Box(Shape):
    def __init__(s, c, size, look, rot=(0, 0, 0), r=0.012, k=0.004, cut=False, taper=0.0, detail=None):
        s.c = np.array(c, F); s.h = np.array(size, F) / 2; s.look = look; s.k = k; s.cut = cut; s.rr = r; s.taper = taper; s.detail = detail
        a, b, g = [math.radians(v) for v in rot]; X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]); Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]]); Z = np.array([[math.cos(g), -math.sin(g), 0], [math.sin(g), math.cos(g), 0], [0, 0, 1]])
        s.R = (Y @ X @ Z).astype(F); w = np.abs(s.R) @ s.h; s.lo = s.c - w - 0.05; s.hi = s.c + w + 0.05
    def d(s, P):
        q = (P - s.c) @ s.R; u = q / s.h; f = 1 - s.taper * (u[:, 1] * 0.5 + 0.5); e = np.abs(q); e = np.stack([e[:, 0] / f, e[:, 1], e[:, 2] / f], 1) - (s.h - s.rr)
        d = np.linalg.norm(np.maximum(e, 0), axis=1) + np.minimum(e.max(1), 0) - s.rr
        if s.detail: d = d - s.detail(u, P)
        return d.astype(F), (u, e.max(1) * 0)

class Ell(Shape):
    """An ellipsoid; shell > 0 leaves only a skin that thick. clip(u, P): u = place in units of the radii."""
    def __init__(s, c, r, look, k=0.015, shell=0.0, clip=None, detail=None, cut=False, tilt=0.0):
        s.c = np.array(c, F); s.r = np.array(r, F); s.look = look; s.k = k; s.shell = shell; s.clip = clip; s.detail = detail; s.cut = cut; s.t = math.radians(tilt); m = max(r) if tilt else s.r; s.lo = s.c - m - 0.05; s.hi = s.c + m + 0.05
    def d(s, P):
        q = P - s.c
        if s.t: c, n = math.cos(s.t), math.sin(s.t); q = np.stack([q[:, 0], c * q[:, 1] + n * q[:, 2], -n * q[:, 1] + c * q[:, 2]], 1)
        u = q / s.r; k0 = np.linalg.norm(u, axis=1); d = k0 * (k0 - 1) / np.maximum(np.linalg.norm(q / s.r ** 2, axis=1), 1e-6)
        if s.detail: d = d - s.detail(u, P)
        if s.shell: d = np.abs(d + s.shell * 0.5) - s.shell * 0.5
        c = s.clip(u, P) if s.clip else np.full(len(P), -1.0, F)
        return np.maximum(d, c).astype(F), (u, c)

def field(shapes, P, paint=False):
    P = P.astype(F); D = np.full(len(P), 1.0, F); col = np.zeros((len(P), 3), F); gl = np.zeros(len(P), F)
    for s in shapes:
        o = np.linalg.norm(np.maximum(np.maximum(s.lo - P, P - s.hi), 0), axis=1); on = o < 0.10
        if not s.cut: D = np.where(on, D, np.minimum(D, o + 0.02))
        if not on.any(): continue
        d, info = s.d(P[on]); b = D[on]; k = s.k
        if s.cut:
            h = np.clip(0.5 - 0.5 * (b + d) / k, 0, 1); D[on] = b * (1 - h) - d * h + k * h * (1 - h)
        else:
            h = np.clip(0.5 + 0.5 * (b - d) / k, 0, 1); D[on] = b * (1 - h) + d * h - k * h * (1 - h)
        if paint:
            hh = step(0.35, 0.65, h); w = hh > 0
            if w.any():
                i = np.flatnonzero(on)[w]; c, g = s.paint(P[i], tuple(x[w] for x in info)); t = hh[w]; col[i] = col[i] * (1 - t[:, None]) + c * t[:, None]; gl[i] = gl[i] * (1 - t) + g * t
    return (D, col, gl) if paint else D

def chunks(f, P, n=400000):
    r = [f(P[i:i + n]) for i in range(0, len(P), n)]
    return tuple(np.concatenate(x) for x in zip(*r)) if isinstance(r[0], tuple) else np.concatenate(r)

# ---------- parts -> triangles
def mesh_of(shapes, tris, vox, keep=False):
    lo = np.min([s.lo for s in shapes if not s.cut], 0) - vox; hi = np.max([s.hi for s in shapes if not s.cut], 0) + vox; n = np.ceil((hi - lo) / vox).astype(int) + 1
    g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * vox for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
    D = chunks(lambda p: field(shapes, p), g).reshape(n); v = openvdb.FloatGrid(1.0); v.copyFromArray(np.minimum(D, 0.99).astype(F)); pts, quads = v.convertToQuads(0.0)
    me = bpy.data.meshes.new('p'); me.from_pydata((pts * vox + lo).tolist(), [], quads.tolist()); ob = bpy.data.objects.new('p', me); bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me)      # crumbs too small to see
    seen = set(); isl = []
    for f in bm.verts:
        if f in seen: continue
        st = [f]; seen.add(f); il = []
        while st:
            x = st.pop(); il.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y not in seen: seen.add(y); st.append(y)
        isl.append(il)
    big = max(len(i) for i in isl); [bm.verts.remove(x) for i in isl if len(i) < (30 if keep else big * 0.04) for x in i]; bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = min(1.0, tris / max(len(me.polygons), 1)); dg = bpy.context.evaluated_depsgraph_get(); out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); bpy.data.objects.remove(ob)
    return out

def _me(v, f):
    me = bpy.data.meshes.new('p'); me.from_pydata([tuple(map(float, x)) for x in v], [], f); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); return me
def plain(shapes):
    """Hard things: every shape as its own few flat triangles, nothing reduced; the bake puts the rounded edges, bolts and joints on them."""
    V, Q = [], []
    def add(v, f): o = len(V); V.extend(v); Q.extend([tuple(i + o for i in q) for q in f])
    for s in shapes:
        if s.cut or getattr(s, 'baked', False): continue
        if isinstance(s, Box) and getattr(s, 'soft', False):      # a sack: narrower at both ends
            r = [[s.c + s.R @ (s.h * C(u, y * w, z * w)) for y, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for u, w in ((-1, .55), (-.62, .93), (.62, .93), (1, .55))]
            add([x for q in r for x in q], [(4 * i + j, 4 * i + (j + 1) % 4, 4 * i + 4 + (j + 1) % 4, 4 * i + 4 + j) for i in range(3) for j in range(4)] + [(3, 2, 1, 0), (12, 13, 14, 15)])
        elif isinstance(s, Box):
            for ax in range(3):
                for sg in (-1, 1):
                    q = []
                    for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)): e = [0, 0, 0]; e[ax] = sg; e[(ax + 1) % 3] = u; e[(ax + 2) % 3] = w; t = 1 - s.taper * (e[1] * .5 + .5); q.append(s.c + s.R @ (s.h * C(e[0] * t, e[1], e[2] * t)))
                    add(q, [(0, 1, 2, 3) if sg > 0 else (3, 2, 1, 0)])
        elif isinstance(s, Tube):
            m = s.r.max(); n = s.sides or (4 if m < .022 else 6 if m < .06 else 8 if m < .11 else 10 if m < .3 else 16); k = s.rings or s.given; at = np.round(np.linspace(0, len(s.p) - 1, k)).astype(int); P = s.p[at]; T = np.gradient(P, axis=0); rows = []
            closed = np.linalg.norm(P[0] - P[-1]) < 1e-3
            if closed: T[0] = T[-1] = P[1] - P[-2]
            for i in range(k):
                t = T[i] / np.linalg.norm(T[i]); X = s.side - (t @ s.side) * t; X = X / max(np.linalg.norm(X), 1e-6); Y = np.cross(t, X) * s.f; rows.append([P[i] + X * s.r[at[i], 0] * math.cos(a) + Y * s.r[at[i], 1] * math.sin(a) for a in (np.arange(n) + .5) * 2 * math.pi / n])
            w = lambda q: q if s.f > 0 else q[::-1]
            add([x for r in rows for x in r], [w((n * i + j, n * i + (j + 1) % n, n * i + n + (j + 1) % n, n * i + n + j)) for i in range(k - 1) for j in range(n)])
            if not closed and m > .013: add(rows[0], [w(tuple(range(n))[::-1])]); add(rows[-1], [w(tuple(range(n)))])
    return _me(V, Q)
def sheet(profile, x0, x1, nx, ny, reach=.30):
    """One closed skin laid over the shapes from the side of the profile (y, z from bottom to top), like a cloth."""
    def make(shapes):
        q = np.array(profile, F); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); u = np.linspace(0, L[-1], ny + 1); y, z = np.interp(u, L, q[:, 0]), np.interp(u, L, q[:, 1]); d = np.stack([np.gradient(y), np.gradient(z)], 1); d /= np.linalg.norm(d, axis=1, keepdims=True)
        P = np.array([(x, y[j], z[j]) for j in range(ny + 1) for x in np.linspace(x0, x1, nx + 1)], F); N = np.array([(0, -d[j, 1], d[j, 0]) for j in range(ny + 1) for _ in range(nx + 1)], F); X = P + N * reach; go = np.zeros(len(P), F)
        for _ in range(60): e = np.clip(field(shapes, X) * .8, -.02, .05); X = X - N * e[:, None]; go += e
        bad = (go > reach * 2) | (np.abs(field(shapes, X)) > .02); X[bad] = P[bad]; w = nx + 1
        return _me(X, [(j * w + i, j * w + i + 1, j * w + w + i + 1, j * w + w + i) for j in range(ny) for i in range(nx)])
    return make
def build(parts, scale=1.0, vox=0.012):
    """parts: [name, shapes, part id, along (number or function of P), triangles, mirrored?, mirrored part id, texture share] -> one object with uvs"""
    obs = []
    for k, p in enumerate(parts):
        me = p['make'](p['shapes']) if 'make' in p else mesh_of(p['shapes'], max(int(p['tris'] * scale), 4), p.get('vox', vox), p.get('keep', False)); ob = bpy.data.objects.new(p['name'], me); bpy.context.scene.collection.objects.link(ob); a = me.attributes.new('part', 'INT', 'FACE'); a.data.foreach_set('value', [k] * len(me.polygons)); obs.append(ob)
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); ob = obs[0]; me = ob.data
    for q in me.polygons: q.use_smooth = True
    if not me.uv_layers: me.uv_layers.new(name='uv')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.006, area_weight=0.3, scale_to_bounds=False); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode='OBJECT'); uv = np.zeros(len(me.loops) * 2, F); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); pi = np.zeros(len(me.polygons), np.int32); me.attributes['part'].data.foreach_get('value', pi)
    sh = np.array([p.get('share', 1.0) for p in parts], F)[np.repeat(pi, 3)]; me.uv_layers.active.data.foreach_set('uv', (uv * sh[:, None]).ravel())
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=0.006, rotate=True); bpy.ops.object.mode_set(mode='OBJECT'); return ob

def bake(ob, parts, size, reach=0.05):
    me = ob.data; nt = len(me.polygons); co = np.zeros(len(me.vertices) * 3, F); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); vi = np.zeros(nt * 3, np.int32); me.loops.foreach_get('vertex_index', vi); vi = vi.reshape(-1, 3)
    uv = np.zeros(nt * 6, F); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 3, 2); pi = np.zeros(nt, np.int32); me.attributes['part'].data.foreach_get('value', pi)
    # corner normals from the detailed shape itself, not from the few triangles
    vn = np.zeros((len(co), 3), F); vp = np.zeros(len(co), np.int32); vp[vi.ravel()] = np.repeat(pi, 3)
    fn = np.cross(co[vi[:, 1]] - co[vi[:, 0]], co[vi[:, 2]] - co[vi[:, 0]]); [np.add.at(vn, vi[:, c], fn) for c in range(3)]; vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-9)
    who = np.full((size, size), -1, np.int32); pos = np.zeros((size, size, 3), F); nor = np.zeros((size, size, 3), F)
    for t in range(nt):
        a, b, c = uv[t] * size - 0.5; x0, y0 = np.floor(np.min([a, b, c], 0) - 1).astype(int); x1, y1 = np.ceil(np.max([a, b, c], 0) + 1).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, size - 1), min(y1, size - 1)
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / den; v = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den; w = 1 - u - v; ed = 0.75 * np.sqrt(((b - c) ** 2).sum() + 1) / abs(den); m = (u > -ed) & (v > -ed) & (w > -ed)
        inside = (u >= 0) & (v >= 0) & (w >= 0); m &= inside | (who[y0:y1 + 1, x0:x1 + 1] < 0); yy, xx = Y[m], X[m]; uu, vv, ww = u[m][:, None], v[m][:, None], w[m][:, None]
        who[yy, xx] = pi[t]; pos[yy, xx] = uu * co[vi[t, 0]] + vv * co[vi[t, 1]] + ww * co[vi[t, 2]]; nor[yy, xx] = uu * vn[vi[t, 0]] + vv * vn[vi[t, 1]] + ww * vn[vi[t, 2]]
    alb = np.zeros((size, size, 4), F); ons = np.zeros((size, size, 3), F); still = [s for p in parts if not p.get('loose') for s in p['shapes']]      # what moves about throws no baked shade on the rest
    for k, p in enumerate(parts):
        sel = who == k
        if not sel.any(): continue
        sh = p['shapes']; every = sh if p.get('loose') else still; P = pos[sel]; N = nor[sel]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        def work(I):
            q, n = I[:, :3], I[:, 3:]; x = q + n * reach; go = np.zeros(len(q), F)
            for _ in range(16): d = field(sh, x); stepd = np.clip(d * 0.8, -0.02, 0.03); x = x - n * stepd[:, None]; go += stepd
            miss = np.abs(field(sh, x)) > 0.01; x[miss] = q[miss]
            e = 0.0035; G = np.stack([field(sh, x + np.eye(3, dtype=F)[i] * e) - field(sh, x - np.eye(3, dtype=F)[i] * e) for i in range(3)], 1); G /= np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9); bad = (G * n).sum(1) < 0.05; G[bad] = n[bad]
            _, c, g = field(sh, x, True); ao = np.zeros(len(q), F)
            for j, h in enumerate((0.012, 0.03, 0.07, 0.14)): ao += np.clip(h - field(every, x + G * h), 0, h) / h * (0.30, 0.28, 0.24, 0.18)[j]
            h = 0.007; cur = sum(field(sh, x + np.array(o, F) * h) for o in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))) / h; edge = step(0.5, 2.2, cur); dent = step(-0.3, -2.0, cur)
            ao = 1 - 0.85 * np.clip(ao, 0, 1); c = c * (ao ** 1.25)[:, None] * (1 - 0.45 * dent)[:, None]; c = c + (c * 0.9 + 0.018) * edge[:, None] * 0.75
            return np.concatenate([c, g[:, None], G], 1).astype(F)
        R = chunks(work, np.concatenate([P, N], 1), 120000); alb[sel] = R[:, :4]; ons[sel] = R[:, 4:]
    mask = who >= 0
    for _ in range(10):        # let the colours run over the edges of their patches, for the smaller versions of the texture
        s = np.zeros_like(alb); sn = np.zeros_like(ons); c = np.zeros((size, size), F)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): m = np.roll(mask, (dy, dx), (0, 1)); s += np.roll(alb, (dy, dx), (0, 1)) * m[..., None]; sn += np.roll(ons, (dy, dx), (0, 1)) * m[..., None]; c += m
        f = (~mask) & (c > 0); alb[f] = s[f] / c[f][:, None]; ons[f] = sn[f] / c[f][:, None]; mask |= f
    if (~mask).any(): alb[~mask] = alb[mask].mean(0)
    return alb, ons, co, vn, vi, uv, pi

def save(name, ob, parts, size, turn=False):
    """turn: figures that look to -Z in the game. Writes <name>.json, <name>_c.png (colour as srgb, gloss in alpha), <name>_n.png (surface direction)."""
    alb, ons, co, vn, vi, uv, pi = bake(ob, parts, size); f = C(-1, 1, -1) if turn else C(1, 1, 1); P, N, U, U2, T = [], [], [], [], 0
    for t in range(len(vi)):
        p = parts[pi[t]]; al = p.get('along', 0.0)
        for m in ((1, -1) if p.get('mirror') else (1,)):
            for c in ((0, 2, 1) if m > 0 else (0, 1, 2)):      # Godot goes round the other way
                v = co[vi[t, c]] * C(m, 1, 1) * f; n = vn[vi[t, c]] * C(m, 1, 1) * f; a = float(al(co[vi[t, c]])) if callable(al) else al
                P += [round(float(x), 4) for x in v]; N += [round(float(x), 3) for x in n]; U += [round(float(uv[t, c, 0]), 5), round(1 - float(uv[t, c, 1]), 5)]; U2 += [p['id'] if m > 0 else p['mid'], round(a, 3), m]
            T += 1
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', name); json.dump({'tris': T, 'pos': P, 'nor': N, 'uv': U, 'part': U2}, open(out + '.json', 'w'), separators=(',', ':'))
    ons = ons * f; ons /= np.maximum(np.linalg.norm(ons, axis=-1, keepdims=True), 1e-9)
    s = np.clip(alb[..., :3], 0, 1); s = np.where(s < 0.0031308, s * 12.92, 1.055 * s ** (1 / 2.4) - 0.055); _png(out + '_c.png', np.concatenate([s, np.clip(alb[..., 3:], 0.02, 1)], -1)); _png(out + '_n.png', np.concatenate([ons * 0.5 + 0.5, np.ones_like(alb[..., 3:])], -1)); print('ART', name, T, 'triangles, texture', size)

def _png(path, a):
    import zlib, struct
    d = (np.clip(a[::-1], 0, 1) * 255 + 0.5).astype(np.uint8); h, w, _ = d.shape; raw = np.concatenate([np.zeros((h, 1), np.uint8), d.reshape(h, -1)], 1).tobytes(); ch = lambda t, b: struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw, 6)) + ch(b'IEND', b''))
def clear(): bpy.ops.wm.read_factory_settings(use_empty=True)
