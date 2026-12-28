class_name Watch extends RefCounted
## The men of the test field, with the front's own rules (Garrison): rifles, machine guns, blows, shots, ducking, a new man at an orphaned gun.
## New here: the lascannon. No falling back, no supplies, no nerves: they hold until they are dead.

enum {MG, SQUAD, LAS}
const GUNS := [-38.0, -13.0, 13.0, 38.0]
const SQUADS := 4
const UP := 1.0                  # m, a gun over the ground before the trench: Defence.EYE
const LAS_FAR := 280.0           # m. Tabletop: 48" to the heavy stubber's 36", which is 210 m here
const LAS_EVERY := 6.0           # s between shots with both men, twice that with one. Ours
const LAS_AIM := 1.4             # s on the target before he fires. Ours
const LAS_TURN := 0.5            # rad/s. Ours
const LAS_SPREAD := 0.006        # rad. Ours
const LAS_HITS := 900.0          # machine gun rounds one hit is worth, against a carnifex: tabletop, 5 hits to 290
const LAS_CLOSE := 35.0          # m from where on it is wasted on small ones
const NEW_CREW := 6.0            # s before somebody takes over a machine gun. Ours

class Man:
	var i: int; var pos: Vector3; var post: Vector3; var hp := Garrison.TOUGH; var cool := 0.0; var yaw := 0.0; var gun := -1; var duck := -9.0; var took := 0; var pelt := 0; var whizz := 0; var owed := 0.0; var walks := false; var squad := -1
class Gun:
	var n: int; var pos: Vector3; var yaw := 0.0; var want := 0.0; var cool := 0.0; var man: Man; var empty := 0.0; var broken := false; var fires := false
class Threat:
	var n: int; var kind: int; var pos: Vector3; var fired := -99.0; var men := 0; var born := 0

var f: Trial
var land: TrialLand
var men: Array[Man] = []
var guns: Array[Gun] = []
var las: Gun
var crew: Array[Man] = []
var threats: Array[Threat] = []
var clock := 0.0
var heat := PackedFloat32Array()
var target := -1                 # which big creature the lascannon is on
var on_it := 0.0
var las_shots := 0
var las_hits := 0
var fallen: Array = []           # when, where, by what
var rng := RandomNumberGenerator.new()

func setup(trial: Trial, seed_: int, las_at: Vector2) -> void:
	f = trial; land = f.land; rng.seed = seed_ + 77; heat.resize(16)
	for x: float in GUNS:
		var g := Gun.new(); g.n = guns.size(); var z := land.trench(x) - 1.9; g.pos = Vector3(x, land.ground(x, z - 2.6) + UP, z); guns.append(g)
		var m := _man(_step(x)); m.gun = g.n; g.man = m; _threat(MG, g.pos)
	for s in SQUADS: _threat(SQUAD, Vector3(-37.5 + 25.0 * s, 0, 0))
	for i in 40:
		var x := -48.75 + 2.5 * i; if GUNS.any(func(q: float) -> bool: return absf(q - x) < 1.3): x += 1.6
		var m := _man(_step(x)); m.squad = clampi(int((x + 50.0) / 25.0), 0, SQUADS - 1); threats[4 + m.squad].born += 1
	for s in SQUADS: var t := threats[4 + s]; t.pos = Vector3(t.pos.x, land.ground(t.pos.x, land.trench(t.pos.x) - 2.6) + 0.7, land.trench(t.pos.x))
	if las_at != Vector2.INF:
		las = Gun.new(); las.n = 9; var z := las_at.y; if absf(z - land.trench(las_at.x)) < 6.0: z = land.trench(las_at.x) - 1.9
		las.pos = Vector3(las_at.x, land.ground(las_at.x, z - 2.6) + UP + 0.15, z); _threat(LAS, las.pos)
		for a: float in [-0.75, 0.75]: var p := las.pos + Vector3(a, 0, 1.1); p.y = maxf(land.ground(p.x, p.z), las.pos.y - 1.25); var m := _man(p); m.gun = 9; crew.append(m)
	for t in threats: t.men = 1
	recount()

func _step(x: float) -> Vector3: var z := land.trench(x) - 0.7; return Vector3(x, land.ground(x, land.trench(x)) + 0.75, z)
func _man(p: Vector3) -> Man: var m := Man.new(); m.i = men.size(); m.pos = p; m.post = p; m.cool = rng.randf(); men.append(m); return m
func _threat(k: int, p: Vector3) -> void: var t := Threat.new(); t.n = threats.size(); t.kind = k; t.pos = p; threats.append(t)

func recount() -> void:
	for t in threats:
		if t.kind == MG: t.men = int(guns[t.n].man != null and not guns[t.n].broken)
		elif t.kind == LAS: t.men = 0 if las.broken else crew.filter(func(m: Man) -> bool: return m.hp > 0.0).size()
		else: t.men = men.filter(func(m: Man) -> bool: return m.squad == t.n - 4 and m.hp > 0.0 and m.gun < 0).size()
func alive() -> int: return men.filter(func(m: Man) -> bool: return m.hp > 0.0).size()

func hurt(m: Man, d: float, by: String) -> bool:
	if m.hp <= 0.0: return false
	m.hp -= d; if m.hp > 0.0: return false
	fallen.append([clock, m.i, by]); f.corpse(m.pos); if m.gun >= 0 and m.gun < 9 and guns[m.gun].man == m: guns[m.gun].man = null; guns[m.gun].empty = 0.0
	recount(); return true

func smash(p: Vector2, r: float) -> void:
	for g in guns + ([las] if las else []): if not g.broken and Vector2(g.pos.x, g.pos.z).distance_to(p) < r: g.broken = true; if g.man: g.man.gun = -1; g.man.squad = clampi(int((g.pos.x + 50.0) / 25.0), 0, 3); g.man = null
	recount()

func _bay(m: Man) -> int: return clampi(int((m.pos.x + 64.0) / 8.0), 0, 15)
func pinned(m: Man) -> float: return smoothstep(Garrison.FEW, Garrison.HEAVY, heat[_bay(m)]) if absf(m.pos.z - land.trench(m.pos.x)) < 4.0 else 0.0
func low(m: Man) -> bool: return m.duck > clock

func step(dt: float) -> void:
	clock += dt; var hz := f.horde; var blow := hz.blows(); var pelt := hz.pelt(); var whizz := hz.whizz(); hz.men.clear()
	for k in 16: heat[k] *= exp(-dt / Garrison.FADES)
	for m in men:
		if m.hp <= 0.0: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var b := blow[m.i]; if b > m.took: m.owed = minf(m.owed + b - m.took, 4.0); m.took = b
		var heavy := 0.0
		if whizz[m.i] > m.whizz: heavy += whizz[m.i] - m.whizz; m.whizz = whizz[m.i]; if rng.randf() < lerpf(Garrison.DARTED, 1.0, pinned(m)): m.duck = maxf(m.duck, clock + Garrison.DART_LOW + Garrison.HELD_LOW * pinned(m))
		if pelt[m.i] > m.pelt:
			var hits := pelt[m.i] - m.pelt; m.pelt = pelt[m.i]; if low(m) and rng.randf() < 0.5: hits = 0
			if hits > 0: heavy += 1.0; m.duck = maxf(m.duck, clock + Garrison.DART_LOW + Garrison.HELD_LOW * pinned(m)); hurt(m, hits * Garrison.DART, "shot")
		if heavy > 0.0: var k := _bay(m); heat[k] += heavy; if k > 0: heat[k - 1] += heavy * 0.5
		if m.owed > 0.0 and m.hp > 0.0: var hit := minf(m.owed, 4.0 * dt); m.owed -= hit; hurt(m, hit, "claws")
		if m.hp <= 0.0: hz.men.append(Vector4(0, -90, 0, 0)); continue
		if m.walks: _walk(m, dt)
		elif m.gun < 0:
			m.cool -= dt; if m.cool <= 0.0 and not low(m): _rifle(m, hz.targets[m.i])
		hz.men.append(Vector4(m.pos.x, m.pos.y, m.pos.z, 0.5 if m.walks else 2.0 + m.gun if m.gun >= 0 and m.gun < 9 else 1.0))
	var crewed := PackedByteArray()
	for g in guns: _gun(g, dt); crewed.append(int(g.man != null and not g.man.walks))
	if crewed != _crewed: _crewed = crewed; hz.guns_changed = true; recount()
	if las: _las(dt)
	hz.guns.clear(); for g in guns: hz.guns.append(Vector4(g.pos.x, g.pos.y, g.pos.z, crewed[g.n])); hz.guns.append(Vector4(sin(g.yaw), -cos(g.yaw), Defence.ARC, 0.0))
	for c in 113: var z := land.trench(c * 8.0 - 450.0); hz.cols[c * 2] = Vector4(z, z, z, z); hz.cols[c * 2 + 1] = Vector4(z, z, 0, 0)
var _crewed := PackedByteArray()

func _walk(m: Man, dt: float) -> void:
	var e := m.post - m.pos; if e.length() < 0.15: m.pos = m.post; m.walks = false; return
	m.pos += e.normalized() * minf(3.0 * dt, e.length()); m.yaw = atan2(-e.x, -e.z)

func _gun(g: Gun, dt: float) -> void:
	g.fires = false
	if g.broken: return
	if g.man == null:
		g.empty += dt; if g.empty < NEW_CREW: return
		var best: Man; var least := 14.0
		for m in men:
			if m.hp <= 0.0 or m.squad < 0 or m.walks or m.gun >= 0: continue
			var t := f.horde.targets[m.i]; if t.w > 0.5 and Vector2(t.x - m.pos.x, t.z - m.pos.z).length() < 14.0: continue      # not with bugs on top of him
			if absf(m.pos.x - g.pos.x) < least: least = absf(m.pos.x - g.pos.x); best = m
		g.empty = NEW_CREW - 1.0
		if best: g.man = best; best.gun = g.n; best.post = _step(g.pos.x); best.walks = true; recount()
		return
	var m := g.man; if m.walks: return
	var under := pinned(m) if low(m) else 0.0; var loose := lerpf(2.5, 4.0, under) if low(m) else 1.0; var t := f.horde.targets[m.i]; g.cool -= dt * (lerpf(0.5, 0.25, under) if low(m) else 1.0)
	if t.w > 0.5: g.want = clampf(atan2(t.x - g.pos.x, g.pos.z - t.z), -Defence.ARC, Defence.ARC)
	g.yaw = move_toward(g.yaw, g.want, Garrison.GUN_TURN * dt)
	if t.w < 0.5 or absf(g.yaw - g.want) > 0.06: g.cool = maxf(g.cool, 0.0); return
	g.fires = true; threats[g.n].fired = clock
	while g.cool <= 0.0:
		g.cool += 1.0 / Garrison.GUN_RATE; var far := Vector2(t.x - g.pos.x, t.z - g.pos.z).length(); var a := g.yaw + rng.randfn(0, Garrison.GUN_SPREAD * loose)
		var d := Vector3(sin(a) * far, t.y + rng.randf_range(0.5, 1.1) - g.pos.y, -cos(a) * far).normalized(); f.fire(g.pos, d, reach(g.pos, d, 225.0), Garrison.PUNCH, g.n)

func _rifle(m: Man, a: Vector4) -> void:
	if a.w < 0.5: m.cool = 0.2; return
	m.cool = Garrison.RIFLE_EVERY * rng.randf_range(0.8, 1.2); var o := m.pos + Vector3(0, 1.35, -0.6); var t := Vector3(a.x + rng.randfn(0, 0.25), a.y + 0.85, a.z + 0.3 + rng.randfn(0, 0.25))
	var d := (t - o).normalized(); m.yaw = atan2(-d.x, -d.z); if m.squad >= 0: threats[4 + m.squad].fired = clock
	f.fire(o, d, reach(o, d, Garrison.RIFLE_RANGE + 15.0), 0.0, 4 + maxi(m.squad, 0))

## The biggest it can see, and stays on it.
func _las(dt: float) -> void:
	var up := crew.filter(func(m: Man) -> bool: return m.hp > 0.0); las.cool -= dt * up.size() * 0.5; las.fires = false
	if up.is_empty() or las.broken: target = -1; return
	var bigs := f.horde.bigs; var best := -1; var most := 0.0; var head := las.pos
	for n in bigs.size():
		var b := bigs[n]; if b.w <= 0.0: continue
		var far := Vector2(b.x - head.x, b.z - head.z).length(); if far > LAS_FAR or b.z > head.z + 2.0: continue
		var v := b.w * 100.0 - far * 0.3 + (60.0 if n == target else 0.0); if v > most and land.sees(head, Vector3(b.x, b.y + b.w * 0.8, b.z)): most = v; best = n
	if best != target: on_it = 0.0; target = best
	var at := Vector3.INF; if best >= 0: at = Vector3(bigs[best].x, bigs[best].y + bigs[best].w * 0.5, bigs[best].z)
	if best >= 0 and not land.sees(head, at): at.y += bigs[best].w * 0.3      # what shows of it
	else:
		var t := f.horde.targets[up[0].i]; if t.w > 0.5 and Vector2(t.x - head.x, t.z - head.z).length() < LAS_CLOSE: at = Vector3(t.x, t.y + 0.7, t.z)
	if at == Vector3.INF: return
	las.want = atan2(at.x - head.x, head.z - at.z); las.yaw = rotate_toward(las.yaw, las.want, LAS_TURN * dt)
	if absf(wrapf(las.yaw - las.want, -PI, PI)) > 0.03: return
	on_it += dt; if on_it < LAS_AIM or las.cool > 0.0 or up.all(func(m: Man) -> bool: return low(m)): return
	las.cool = LAS_EVERY; las.fires = true; las_shots += 1; threats[-1].fired = clock; var d := (at - head).normalized(); var side := d.cross(Vector3.UP).normalized()
	d = (d + side * rng.randfn(0, LAS_SPREAD) + Vector3.UP * rng.randfn(0, LAS_SPREAD * 0.6)).normalized(); f.fire(head + d * 1.4, d, reach(head, d, LAS_FAR + 40.0), 40.0, 8)

func reach(o: Vector3, d: Vector3, far: float) -> float:
	var t := 5.0
	while t < far:
		var p := o + d * t; if land.ground(p.x, p.z) > p.y: return t
		t += 1.5
	return far
