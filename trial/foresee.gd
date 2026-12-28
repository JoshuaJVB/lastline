class_name Foresee extends RefCounted
## What the Warriors imagine: the carnifexes run, the guns they know of shoot, and how long the men last. The field's own rules (trial.gd, watch.gd), without the small bugs.
## Lower is better: the sum over time of the men still standing, up to LONG.

const DT := 0.25
const LONG := 200.0              # s it looks ahead. Ours: as long as a test runs
const MG_SHARE := 3.0            # rounds a second a machine gun that sees it puts into a carnifex; most go into the small ones. Set from the recorded runs

class Beast:
	var pos: Vector2; var yaw := 0.0; var speed := 0.0; var hp := 0.0; var goal := -1; var cool := 0.0

var men_left := 0
var alive := 0
var over := -1.0                 # s until the last man is dead, -1 never
var las_hits := 0.0
var silent := -1.0               # s until the lascannon is

## goals: for each beast the threat it is sent at, -1 whoever is nearest
func run(mind: Mind, beasts: Array, goals: Array, knows: Array) -> float:
	var w := mind.watch; var men: Array[Vector2] = []; var of: Array[int] = []; var up := {}; var bs: Array[Beast] = []
	for m in w.men:
		if m.hp <= 0.0: continue
		var t := 8 if m.gun == 9 else m.gun if m.gun >= 0 else 4 + m.squad
		if knows.has(t): men.append(Vector2(m.pos.x, m.pos.z)); of.append(t); up[t] = up.get(t, 0) + 1
	var spot := {}; for t: int in up: spot[t] = Vector2(w.threats[t].pos.x, w.threats[t].pos.z)
	for i in beasts.size(): var b := Beast.new(); b.pos = beasts[i].pos; b.yaw = beasts[i].yaw; b.speed = beasts[i].speed; b.hp = beasts[i].hp; b.goal = goals[i]; bs.append(b)
	var las: bool = up.has(8); var aim := -1; var held := 0.0; var wait := 2.0; var turn := 0.0; var sum := 0.0; var clock := 0.0; var left := men.size(); las_hits = 0.0; over = -1.0; silent = -1.0
	while clock < LONG and left > 0 and bs.any(func(b: Beast) -> bool: return b.hp > 0.0):
		clock += DT; sum += left * DT
		for b in bs:
			if b.hp <= 0.0: continue
			b.cool -= DT; if b.goal >= 0 and up.get(b.goal, 0) <= 0: b.goal = -1
			var near := -1; var far := 1e9; for i in men.size(): if of[i] >= 0: var l := men[i].distance_squared_to(b.pos); if l < far: far = l; near = i
			if near < 0: break
			var to := men[near] - b.pos; if b.goal >= 0 and b.pos.distance_to(spot[b.goal]) > 5.0: to = spot[b.goal] - b.pos
			if w.land.mask[int(b.pos.y + 500.0) * Field.W + int(b.pos.x + 450.0)] > 0.5: b.speed = minf(b.speed, 2.4)
			var top := 1.0 if to.length() < 3.0 else Trial.TOP; b.speed = move_toward(b.speed, top, (Trial.PUSH if top > b.speed else 3.5) * DT)
			var a := atan2(to.x, to.y); b.yaw = rotate_toward(b.yaw, a, (1.6 - 0.15 * b.speed) * DT); if absf(wrapf(a - b.yaw, -PI, PI)) > 1.0: b.speed = minf(b.speed, 2.5)
			var d := Vector2(sin(b.yaw), cos(b.yaw)); b.pos += d * b.speed * DT; b.pos.x = clampf(b.pos.x, -58.0, 58.0)
			for t: int in [0, 1, 2, 3, 8]: if up.get(t, 0) > 0 and spot[t].distance_to(b.pos + d * 1.5) < 2.6:      # smashed: its men are riflemen now, the lascannon's nothing
				if t == 8: las = false; silent = clock
				up[t] = 0
			var hit := false
			if b.speed > 3.1: for i in men.size(): if of[i] >= 0 and men[i].distance_to(b.pos + d * 1.6) < 2.1: left -= 1; up[of[i]] = up[of[i]] - 1; of[i] = -1
			if b.cool <= 0.0 and of[near] >= 0 and men[near].distance_to(b.pos) < 4.0: hit = true
			if hit: b.cool = 2.2; left -= 1; up[of[near]] = up[of[near]] - 1; of[near] = -1
			var c := mind._c(b.pos); for t in 4: if up.get(t, 0) > 0 and mind._tall[t][c] == 1: b.hp -= MG_SHARE * DT
		if not las: continue
		if up.get(8, 0) <= 0: las = false; silent = clock; continue
		wait -= DT * 0.5 * mini(up[8], 2); var best := -1; var most := 0.0; var head: Vector2 = spot[8]
		for i in bs.size():
			var e := bs[i].pos - head; if bs[i].hp <= 0.0 or e.length() > Watch.LAS_FAR or e.y > 2.0 or mind._tall[8][mind._c(bs[i].pos)] == 0: continue
			var v := 420.0 - e.length() * 0.3 + (60.0 if i == aim else 0.0); if v > most: most = v; best = i
		if best != aim: aim = best; held = 0.0
		if aim < 0: continue
		var p := bs[aim].pos - head; var a := atan2(p.x, -p.y); turn = rotate_toward(turn, a, Watch.LAS_TURN * DT); if absf(wrapf(turn - a, -PI, PI)) > 0.03: continue
		held += DT; if held < Watch.LAS_AIM or wait > 0.0: continue
		wait = Watch.LAS_EVERY; var odds := 1.0 - exp(-0.72 * pow(1.7 / maxf(Watch.LAS_SPREAD * p.length(), 0.1), 1.6)); las_hits += odds; bs[aim].hp -= Watch.LAS_HITS * odds      # about the share of shots within its width
	if left <= 0: over = clock
	men_left = maxi(left, 0); alive = bs.filter(func(b: Beast) -> bool: return b.hp > 0.0).size(); return sum + left * (LONG - clock)
