class_name Holders extends RefCounted
## The men on the cliff wall, by the front's own rules (Garrison): rifles, machine guns, blows, shots, ducking, a new man at an orphaned gun, an officer who
## pulls out when he is swamped. New here: trenches of any shape. No supplies and no reserves yet: rounds do not run out, and nobody takes a dead man's place.

const NEW_CREW := 6.0            # s before somebody takes over a machine gun. Ours, as on the test field
const OUT_AT := 420.0            # z: whoever gets here is gone

enum {POST, GO, SERVE, LEAVE}
class Man:
	var i: int; var pos: Vector3; var hp := Garrison.TOUGH; var cool := 0.0; var yaw := 0.0; var duck := -9.0; var took := 0; var pelt := 0; var whizz := 0; var owed := 0.0; var state := POST
	var post: Holdings.Post; var sec: Holdings.Section; var way: Array[Vector2] = []; var wait := 0.0; var place := 0; var tube := -1; var bay := 0; var up := 0.0

var f: Scarp
var land: ScarpLand
var plan: Holdings
var men: Array[Man] = []
var clock := 0.0
var gun_yaw := PackedFloat32Array()
var gun_cool := PackedFloat32Array()
var gun_empty := PackedFloat32Array()
var fires := PackedByteArray()
var heat := PackedFloat32Array()     # fire coming in, per 8 m cell
var born := [0, 0, 0]
var living := [0, 0, 0]
var left := [0, 0, 0]                # got away
var fallen := {"claws": 0, "shot": 0}
var lost_at := {}                    # trench -> when
var rng := RandomNumberGenerator.new()
var _tick := 0.0

func setup(s: Scarp, seed_: int) -> void:
	var nobody := Holdings.NAMES.find(s.arg("without", "-"))      # tests: a position left empty
	f = s; land = f.land; plan = f.plan; rng.seed = seed_; heat.resize(Horde.CW * Horde.CH)
	for g in plan.guns: gun_yaw.append(g.face); gun_cool.append(0.0); gun_empty.append(0.0); fires.append(0); if g.post.sec.trench.place != nobody: _man(g.post.at, g.post)
	for t in plan.trenches:
		if t.place == nobody: for e in t.secs: e.lost = true
		if t.place == nobody: continue
		var free: Array[Holdings.Post] = []; for e in t.secs: for p in e.posts: if p.man == null: free.append(p)
		var n := mini(t.men - t.guns, free.size()); for k in n: var p := free[int((k + 0.5) * free.size() / n)]; _man(p.at, p)
	for k in plan.mortars.size() + plan.field.size():      # two to a mortar, three to a field gun
		var small := k < plan.mortars.size(); var c: Vector3 = plan.mortars[k] if small else plan.field[k - plan.mortars.size()]
		for o: Vector2 in ([Vector2(-1.9, -0.4), Vector2(1.9, -0.4)] if small else [Vector2(-0.62, 1.35), Vector2(1.75, 1.5), Vector2(0.6, 1.75)]):
			var m := _man(Vector3(c.x + o.x, land.ground(c.x + o.x, c.z + o.y), c.z + o.y), null); m.state = SERVE; m.tube = k; m.place = Holdings.CANYON if c.x > 180.0 else Holdings.SPUR if c.x < -160.0 else Holdings.BREACH; m.yaw = signf(-o.x) * PI * -0.5 if small else 0.0
	for m in men: born[m.place] += 1
	for s_ in plan.secs: s_.born = 0
	for m in men: if m.sec: m.sec.born += 1
	living = born.duplicate(); _count()

func _man(p: Vector3, post: Holdings.Post) -> Man:
	var m := Man.new(); m.i = men.size(); m.pos = p; m.cool = rng.randf(); men.append(m); m.bay = _bay(p)
	if post: m.post = post; m.sec = post.sec; post.man = m; m.place = post.sec.trench.place; m.yaw = -post.out
	return m
func _bay(p: Vector3) -> int: return clampi(int((p.z + 500.0) / 8.0), 1, Horde.CH - 2) * Horde.CW + clampi(int((p.x + 450.0) / 8.0), 1, Horde.CW - 2)
func pinned(m: Man) -> float: return smoothstep(Garrison.FEW, Garrison.HEAVY, heat[m.bay]) if m.state == POST else 0.0
func low(m: Man) -> bool: return m.duck > clock
func serving(tube: int) -> int: return _hands[tube] if tube < _hands.size() else 0
var _hands := PackedInt32Array()

func hurt(m: Man, d: float, by: String) -> void:
	if m.hp <= 0.0: return
	m.hp -= d; if m.hp > 0.0: return
	fallen[by] += 1; f.show_.corpse(m.pos); if m.post: m.post.man = null; m.post = null

func step(dt: float) -> void:
	clock += dt; var hz := f.horde; var blow := hz.blows(); var pelt := hz.pelt(); var whizz := hz.whizz(); hz.men.clear(); var calm := exp(-dt / Garrison.FADES)
	for k in _hot.keys(): heat[k] *= calm; if heat[k] < 0.02: heat[k] = 0.0; _hot.erase(k)
	for m in men:
		if m.hp <= 0.0: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var i := m.i; var b := blow[i]; if b > m.took: m.owed = minf(m.owed + b - m.took, 4.0); m.took = b
		var heavy := 0.0
		if whizz[i] > m.whizz: heavy += whizz[i] - m.whizz; m.whizz = whizz[i]; if rng.randf() < lerpf(Garrison.DARTED, 1.0, pinned(m)): _duck(m)
		if pelt[i] > m.pelt:
			var hits := pelt[i] - m.pelt; m.pelt = pelt[i]; if low(m) and rng.randf() < 0.5: hits = 0
			if hits > 0: heavy += 1.0; _duck(m); hurt(m, hits * Garrison.DART, "shot")
		if heavy > 0.0: for e: Vector2 in [Vector2(m.bay, 1.0), Vector2(m.bay - 1, 0.5), Vector2(m.bay + 1, 0.5)]: heat[int(e.x)] += heavy * e.y; _hot[int(e.x)] = true
		if m.owed > 0.0 and m.hp > 0.0: var hit := minf(m.owed, 4.0 * dt); m.owed -= hit; hurt(m, hit, "claws")
		if m.hp <= 0.0: hz.men.append(Vector4(0, -90, 0, 0)); continue
		var t := hz.targets[i]
		if t.w > 0.5 and Vector2(t.x - m.pos.x, t.z - m.pos.z).length() < Garrison.UP_AT and absf(t.y - m.pos.y) < 6.0: m.duck = clock      # one that near: up and fight
		if m.state == GO or m.state == LEAVE: _walk(m, dt)
		var gun := m.post.gun if m.post and m.state == POST else -1
		if gun >= 0: _gun(gun, m, t, dt)
		elif m.state == POST or m.state == SERVE and t.w > 0.5 and Vector2(t.x - m.pos.x, t.z - m.pos.z).length() < 30.0: m.cool -= dt; if m.cool <= 0.0 and not low(m): _rifle(m, t)
		hz.men.append(Vector4(m.pos.x, m.pos.y, m.pos.z, 0.5 if m.state == GO or m.state == LEAVE else 2.0 + gun if gun >= 0 else 1.0) if m.hp > 0.0 else Vector4(0, -90, 0, 0))
	hz.guns.clear()
	for g in plan.guns:
		var up: bool = g.post.man != null and g.post.man.state == POST; hz.guns.append(Vector4(g.pos.x, g.pos.y, g.pos.z, float(up))); hz.guns.append(Vector4(sin(gun_yaw[g.n]), -cos(gun_yaw[g.n]), Defence.ARC, g.face))
		if up or g.post.sec.lost: gun_empty[g.n] = 0.0; continue
		fires[g.n] = 0; if g.post.man == null: gun_empty[g.n] += dt; if gun_empty[g.n] > NEW_CREW: gun_empty[g.n] = NEW_CREW - 1.0; _crew(g)
	_tick -= dt; if _tick <= 0.0: _tick += 0.25; _count(); for s in plan.secs: _officer(s, 0.25)
var _hot := {}

func _duck(m: Man) -> void: m.duck = maxf(m.duck, clock + Garrison.DART_LOW + Garrison.HELD_LOW * pinned(m))

func _count() -> void:
	living = [0, 0, 0]; _hands.resize(plan.mortars.size() + plan.field.size()); _hands.fill(0); for s in plan.secs: s.alive = 0
	for m in men:
		if m.hp <= 0.0 or m.state == LEAVE: continue
		living[m.place] += 1; if m.sec: m.sec.alive += 1
		if m.state == SERVE and not low(m): _hands[m.tube] += 1
	for s in plan.secs: s.bugs = 0; if not f.horde.coarse.is_empty(): for c in s.cells: s.bugs += f.horde.coarse[Horde.CW * Horde.CH + c]

func _crew(g: Holdings.Gun) -> void:
	var best: Man; var least := 9.0      # about 18 m along the trench
	for p in g.post.sec.posts:
		var m: Man = p.man; if m == null or m.state != POST or p.gun >= 0 or absf(p.along - g.post.along) >= least: continue
		var t := f.horde.targets[m.i]; if t.w > 0.5 and Vector2(t.x - m.pos.x, t.z - m.pos.z).length() < 14.0: continue      # not with bugs on top of him
		least = absf(p.along - g.post.along); best = m
	if best: _send(best, g.post)

func _send(m: Man, p: Holdings.Post, by: Array[Vector2] = []) -> void:
	if m.post: m.post.man = null
	m.post = p; m.sec = p.sec; p.man = m; m.place = p.sec.trench.place; m.way = by; m.state = GO

## He leaves while he still can: swamped for a moment, or with too few men, or with everybody beside him gone. One man in four holds on a little longer.
func _officer(s: Holdings.Section, dt: float) -> void:
	if s.lost or s.alive == 0 and s.born == 0 or s.stays and s.alive > 0: return
	s.over = s.over + dt if s.bugs > Garrison.SWAMP * s.alive and s.bugs > 6 else 0.0; var t := s.trench; var beside := t.secs.filter(func(o: Holdings.Section) -> bool: return absi(o.n - s.n) == 1)
	if s.alive > 0 and s.over < 1.5 and s.alive > s.born * Garrison.BREAK and (beside.is_empty() or beside.any(func(o: Holdings.Section) -> bool: return not o.lost)): return
	if s.alive > 0 and s.over < 1.5 and s.bugs == 0: return      # few, but nobody is after them
	s.lost = true; var to := t.next; while to and to.secs.all(func(o: Holdings.Section) -> bool: return o.lost): to = to.next
	var free: Array[Holdings.Post] = []; if to: for o in to.secs: if not o.lost: for p in o.posts: if p.man == null: free.append(p)
	var k := 0
	for m in men:
		if m.hp <= 0.0 or m.sec != s: continue
		var best: Holdings.Post; var least := 1e9; for p in free: var d := Vector2(p.at.x - m.pos.x, p.at.z - m.pos.z).length() - (15.0 if p.gun >= 0 else 0.0); if d < least: least = d; best = p
		var by: Array[Vector2] = []; by.assign(Array(t.way)); m.wait = Garrison.STAY if k % 4 == 3 else rng.randf() * 0.8; k += 1
		if best: free.erase(best); _send(m, best, by)
		elif to == null and t.next == null and t.place != Holdings.SPUR and s.alive > 0 and _last(t): s.lost = false; s.stays = true; _say("%s: the last men stay where they are" % Holdings.NAMES[t.place]); return      # nowhere left to go
		else: by.append(Vector2(m.pos.x, OUT_AT + 5.0)); _drop(m); m.way = by; m.state = LEAVE
	if to: for o in to.secs: o.born = maxi(o.born, o.alive)
	if t.secs.all(func(o: Holdings.Section) -> bool: return o.lost): lost_at[t.name] = clock; _say("%s: the %s has fallen" % [Holdings.NAMES[t.place], t.name])
	else: _say("%s: %s" % [Holdings.NAMES[t.place], "men fall back from part of the " + t.name])
func _last(t: Holdings.Ditch) -> bool: return t.secs.filter(func(o: Holdings.Section) -> bool: return not o.lost).size() == 0
func _drop(m: Man) -> void: if m.post: m.post.man = null; m.post = null
func _say(s: String) -> void: f.say(s)

func _walk(m: Man, dt: float) -> void:
	if m.wait > 0.0:
		m.wait -= dt; m.cool -= dt; if m.cool <= 0.0: _rifle(m, f.horde.targets[m.i])
		return
	var to: Vector2 = m.way[0] if m.way.size() else Vector2(m.post.at.x, m.post.at.z) if m.post else Vector2(m.pos.x, OUT_AT + 9.0); var e := to - Vector2(m.pos.x, m.pos.z); var l := e.length()
	if m.way.size() and l < 4.0: m.way.pop_front(); return
	if m.way.is_empty() and l < 0.2:
		if m.post: m.pos = m.post.at; m.state = POST; m.yaw = -m.post.out; m.bay = _bay(m.pos)
		return
	var d := e / maxf(l, 0.01); var rise := land.ground(m.pos.x + d.x, m.pos.z + d.y) - land.ground(m.pos.x, m.pos.z); var go := Garrison.RUN / (1.0 + 0.8 * maxf(rise, 0.0))
	d *= minf(go * dt, l); m.pos.x += d.x; m.pos.z += d.y; m.pos.y = lerpf(m.pos.y, land.ground(m.pos.x, m.pos.z), 1.0 - exp(-12.0 * dt)); m.yaw = lerp_angle(m.yaw, atan2(-e.x, -e.y), 1.0 - exp(-8.0 * dt))
	if m.pos.z > OUT_AT: left[m.place] += 1; m.hp = 0.0; _drop(m)

func _gun(g: int, m: Man, t: Vector4, dt: float) -> void:
	fires[g] = 0; var o := plan.guns[g].pos; var face := plan.guns[g].face; var down := low(m); var under := pinned(m) if down else 0.0; var loose := lerpf(2.5, 4.0, under) if down else 1.0; gun_cool[g] -= dt * (lerpf(0.5, 0.25, under) if down else 1.0)
	if t.w < 0.5: gun_cool[g] = maxf(gun_cool[g], 0.0); return
	var want := face + clampf(wrapf(atan2(t.x - o.x, o.z - t.z) - face, -PI, PI), -Defence.ARC, Defence.ARC); gun_yaw[g] = rotate_toward(gun_yaw[g], want, Garrison.GUN_TURN * dt)
	if absf(wrapf(gun_yaw[g] - want, -PI, PI)) > 0.06: gun_cool[g] = maxf(gun_cool[g], 0.0); return
	fires[g] = 1; m.up = clock
	while gun_cool[g] <= 0.0:
		gun_cool[g] += 1.0 / Garrison.GUN_RATE; var far := Vector2(t.x - o.x, t.z - o.z).length(); var a := gun_yaw[g] + rng.randfn(0, Garrison.GUN_SPREAD * loose)
		var d := Vector3(sin(a) * far, t.y + rng.randf_range(0.5, 1.1) - o.y, -cos(a) * far).normalized(); f.fire(o, d, reach(o, d, Defence.REACH + 15.0), Garrison.PUNCH)

func _rifle(m: Man, a: Vector4) -> void:
	if a.w < 0.5: m.cool = 0.2; return
	m.cool = Garrison.RIFLE_EVERY * rng.randf_range(0.8, 1.2); var t := Vector3(a.x + rng.randfn(0, 0.25), a.y + 0.85, a.z + rng.randfn(0, 0.25)); var o := m.pos + Vector3(0, 1.35, 0)
	var d := (t - o).normalized(); m.yaw = atan2(-d.x, -d.z); m.up = clock; o += Vector3(d.x, 0, d.z).normalized() * 0.6; f.fire(o, (t - o).normalized(), reach(o, d, Garrison.RIFLE_RANGE + 15.0), 0.0)

func reach(o: Vector3, d: Vector3, far: float) -> float:
	var t := 5.0
	while t < far:
		if land.ground(o.x + d.x * t, o.z + d.z * t) > o.y + d.y * t: return t
		t += 2.0
	return far
