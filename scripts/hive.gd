class_name Hive extends Node3D
## The hive mind: a handful of synapse creatures, each leading the bugs around it (shaders/tide.glsl does the bugs).
## They gather a mass out of range, pick a weak sector, bring three masses together opposite it and commit.
## All numbers are ours: first guesses, tuned by measuring.

enum { GATHER, ASSEMBLE, CHARGE }
const KINDS := [      # name, control radius (m), blasts to kill, speed (m/s), biomass, most bugs it leads
	["Warrior", 45.0, 3.0, 7.5, 8000.0, 6000],
	["Zoanthrope", 58.0, 3.0, 7.0, 12000.0, 10000],
	["Hive Tyrant", 75.0, 9.0, 6.5, 30000.0, 16000]]
const BROOD := [0, 1, 0, 2, 0, 1, 0, 0]     # kind of the creature on each stretch of front
const STATION_Z := -205.0       # where they gather, out of the guns' reach
const PACK := 3                 # masses in one attack
const FIRST := 45.0             # s before the first attack
const PAUSE := 40.0             # s between attacks
const RETURN := 40.0            # s before the hive sends another creature in a dead one's place
const INFLOW := 900.0           # bugs per second
const INCOME := 1100.0          # biomass per second; a bug costs 1
const SPENT := 0.2              # an attack with less than this share of its bugs left is called off
const GUNS := 0.12              # how much of the guns' fire on its cell a creature takes

class Synapse:
	var slot := 0
	var kind := 0
	var pos := Vector2.ZERO
	var hp := 0.0
	var alive := false
	var wait := 0.0
	var state := GATHER
	var goal := Vector2.ZERO    # where it walks
	var face := Vector2(0, 1)
	var body: Node3D
	var fall := 0.0
	var y := 0.0

var field: Field
var tide: Tide
var war: War
var brood: Array[Synapse] = []
var pack: Array[Synapse] = []
var target := -1                # section under attack, 0..47
var biomass := 60000.0
var next_attack := FIRST
var since := 0.0                # s in the present stage of the attack
var strength := 0               # bugs in the attack when it was let loose
var attacks := 0
var taken := 0                  # sections the present attack has broken
var history: Array = []         # one entry per attack, for the tests
var killed := 0
var _think := 0.0
var _scar := PackedFloat32Array()   # what attacks on each sector have cost, fading

func setup(f: Field, t: Tide, w: War, creatures := 8) -> void:
	field = f; tide = t; war = w; t.hive = self; w.hive = self; _scar.resize(16)
	for i in creatures:
		var s := Synapse.new(); s.slot = i; s.kind = BROOD[i]; brood.append(s)
		s.body = Shapes.synapse(s.kind); add_child(s.body)
		_arrive(s); s.pos = s.goal

func station(s: Synapse) -> Vector2: return Vector2(-340.0 + 97.0 * s.slot, STATION_Z)

func radius(s: Synapse) -> float: return KINDS[s.kind][1]

func _arrive(s: Synapse) -> void:
	s.alive = true; s.hp = KINDS[s.kind][2]; s.state = GATHER; s.goal = station(s); s.pos = Vector2(s.goal.x, -492); s.face = Vector2(0, 1)
	s.body.rotation = Vector3.ZERO; s.fall = 0.0

func inflow(dt: float) -> float:
	biomass += INCOME * dt; var n := minf(INFLOW, biomass / maxf(dt, 0.001)); biomass -= n * dt; return n

func blast(p: Vector3, r: float, heavy: bool) -> void:
	for s in brood:
		if s.alive and s.pos.distance_to(Vector2(p.x, p.z)) < r + 1.0: hurt(s, 5.0 if heavy else 1.0)

func hurt(s: Synapse, d: float) -> void:
	s.hp -= d
	if s.hp > 0.0 or not s.alive: return
	s.alive = false; s.wait = RETURN; killed += 1; pack.erase(s)
	war.log_lines.append("%s  %s killed: %d bugs lose their lead" % [stamp(), KINDS[s.kind][0], tide.led[s.slot]])

func stamp() -> String: return "%d:%02d" % [int(war.clock) / 60, int(war.clock) % 60]

func step(dt: float) -> void:
	_think -= dt; since += dt
	if _think <= 0.0: _think = 0.5; _plan()
	for s in brood:
		if not s.alive:
			s.fall = minf(s.fall + dt, 3.0); s.wait -= dt
			if s.wait <= 0.0 and biomass > KINDS[s.kind][4]: biomass -= KINDS[s.kind][4]; _arrive(s)
		else:
			var to := s.goal - s.pos; var l := to.length()
			if l > 0.5: s.pos += _clear(s.pos, to / l) * minf(KINDS[s.kind][3], l * 1.5) * dt
			var look := Vector2(0, 1)
			if s in pack: look = (_aim() - s.pos).normalized()
			s.face = s.face.slerp(look, 1.0 - exp(-2.0 * dt)).normalized()
			var c := Tide.cell(s.pos.x, s.pos.y); var k := c.y * Tide.CW + c.x
			hurt(s, tide.fire[k] / maxf(tide.coarse[k], 8.0) * GUNS * dt)
		_place(s, dt)
	for i in 16:
		var o := i * 3
		if i >= brood.size() or not brood[i].alive: tide.nodes[o] = Vector4(); continue
		var s := brood[i]; var a := _aim()
		tide.nodes[o] = Vector4(s.pos.x, s.pos.y, radius(s), 1)
		var order := 0.0
		if s.state == CHARGE: order = 2.0 if target >= 32 else 1.0
		tide.nodes[o + 1] = Vector4(order, a.x + 14.0 * (pack.find(s) - 1) if order > 0.0 else 0.0, a.y, 1.0 if tide.led[i] < KINDS[s.kind][5] else 0.0)
		tide.nodes[o + 2] = Vector4(s.face.x, s.face.y, i * 1.7, 26.0)

## Creatures walk round bunkers and walls like the bugs do.
func _clear(p: Vector2, d: Vector2) -> Vector2:
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		if not field.blocked(p + d.rotated(a) * 4.0): return d.rotated(a)
	return Vector2.ZERO

func _aim() -> Vector2:
	if target < 0: return Vector2(0, 0)
	var x := -375.0 + (target % 16) * 50.0; return Vector2(x, field.line_z(target / 16, x))

func _place(s: Synapse, dt: float) -> void:
	var g := field.ground(s.pos.x, s.pos.y); var up := 0.0
	if s.kind == 1: up = 4.0 + sin(war.clock * 1.7 + s.slot) * 0.5
	if s.alive: s.y = lerpf(s.y, g + up, 1.0 - exp(-6.0 * dt)) if absf(s.y - g) < 20.0 else g + up
	else: s.y = g + up * maxf(1.0 - s.fall * 2.0, 0.0) + 0.5 - maxf(s.fall - 2.0, 0.0) * 6.0; s.body.rotation.x = -minf(s.fall * 3.0, 1.5)
	s.body.visible = s.alive or s.fall < 3.0
	s.body.position = Vector3(s.pos.x, s.y, s.pos.y); s.body.rotation.y = atan2(s.face.x, s.face.y)

func led(s: Synapse) -> int: return tide.led[s.slot]

func _following() -> int:
	var t := 0
	for s in pack: t += led(s)
	return t

func _plan() -> void:
	for i in 16: _scar[i] *= 0.996
	if pack.is_empty():
		if target >= 0: _finish("its creatures are dead")
		if war.clock > next_attack: _choose()
		return
	var a := _aim()
	if pack[0].state == ASSEMBLE:
		var there := true
		for k in pack.size():
			var s := pack[k]; s.goal = Vector2(clampf(a.x + (k - 1) * 42.0, -370, 370), a.y - 100.0 - radius(s) * 0.75)
			if s.pos.distance_to(s.goal) > 4.0: there = false
		if there and since > 14.0:
			for s in pack: s.state = CHARGE
			since = 0.0; strength = _following(); history[-1].strength = strength; history[-1].charge = war.clock
			war.log_lines.append("%s  %d bugs charge sector %d" % [stamp(), strength, target % 16 + 1])
	else:
		if war.held[target] == 0:
			taken += 1; history[-1].taken = taken
			if target < 32: target += 16; a = _aim()
			elif since > 25.0: _finish("it is through the wall"); return
		for k in pack.size():       # they lead from behind the front of their mass
			var s := pack[k]; s.goal = Vector2(clampf(a.x + (k - 1) * 24.0, -370, 370), a.y - radius(s) * 0.7)
		if _following() < strength * SPENT and since > 12.0: _finish("it is spent")

func _finish(why: String) -> void:
	war.log_lines.append("%s  Attack on sector %d ends: %s" % [stamp(), target % 16 + 1, why])
	history[-1].end = war.clock; history[-1].why = why
	if taken == 0: _scar[target % 16] += 1.0
	for s in pack: s.state = GATHER; s.goal = station(s)
	pack.clear(); target = -1; next_attack = war.clock + PAUSE

## The weakest sector it can reach with enough bugs: few men there and beside it, no bad memory of it.
func _choose() -> void:
	var ready: Array[Synapse] = []
	for s in brood:
		if s.alive and s.pos.distance_to(station(s)) < 15.0 and led(s) > KINDS[s.kind][5] * 0.55: ready.append(s)
	if ready.size() < mini(PACK, brood.size()) or ready.is_empty(): return
	var best := -1; var score := 1e9
	for i in 16:
		var line := 0
		while line < 3 and war.held[line * 16 + i] == 0: line += 1
		if line == 3: continue
		var men := float(war.men[line * 16 + i]); var x := -375.0 + i * 50.0
		for d: int in [-1, 1]:
			if i + d >= 0 and i + d < 16: men += war.men[line * 16 + i + d] * 0.5
		ready.sort_custom(func(p: Synapse, q: Synapse) -> bool: return absf(p.pos.x - x) < absf(q.pos.x - x))
		var far := 0.0
		for k in PACK: far += absf(ready[mini(k, ready.size() - 1)].pos.x - x)
		var v := men + far * 0.12 + _scar[i] * 40.0 + line * 15.0 + (25.0 if i == 0 or i == 15 else 0.0) + war.rng.randf() * 25.0
		if v < score: score = v; best = line * 16 + i
	if best < 0: return
	target = best; var tx := _aim().x
	ready.sort_custom(func(p: Synapse, q: Synapse) -> bool: return absf(p.pos.x - tx) < absf(q.pos.x - tx))
	pack.assign(ready.slice(0, PACK)); pack.sort_custom(func(p: Synapse, q: Synapse) -> bool: return p.pos.x < q.pos.x)
	for s in pack: s.state = ASSEMBLE
	since = 0.0; taken = 0; attacks += 1
	history.append({"sector": best % 16 + 1, "line": best / 16 + 1, "start": war.clock, "charge": -1.0, "strength": 0, "taken": 0, "end": -1.0, "why": ""})
	war.log_lines.append("%s  The hive is massing opposite sector %d" % [stamp(), best % 16 + 1])
