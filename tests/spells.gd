extends Node
## How long does a man stay down, and how soon is he down again?  Only spells that saw steady fire (pinned > 0.5) count as "under fire".  --secs=300
var m: Front
var was := PackedByteArray()
var since := PackedFloat32Array()
var hot := PackedByteArray()
var under: Array = []            # lengths of spells under steady fire
var stray: Array = []            # and of the others
var gaps: Array = []             # time up between two spells, while the stretch is still under steady fire
var ends := {"enemy near": 0, "time up, still under fire": 0, "time up, fire gone": 0, "fell or left": 0}
var last := -1.0
var held := [0.0, 0.0]           # man-seconds on a stretch under steady fire with nothing near him: all, down
func _ready() -> void:
	m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	was.resize(Garrison.MAX); since.resize(Garrison.MAX); hot.resize(Garrison.MAX)
func _process(_d: float) -> void:
	var f := m.fight; var g := f.men; if f.clock == last: return
	var dt := f.clock - maxf(last, 0.0); last = f.clock
	for i in Garrison.MAX:
		var on := g.state[i] == Garrison.POST; var d := int(on and g.head_down(i)); var p := g.pinned(i) > 0.5 if on else false
		if p:
			var t := f.horde.targets[i]
			if t.w < 0.5 or Vector2(t.x - g.pos[i].x, t.z - g.pos[i].z).length() > Garrison.UP_AT: held[0] += dt; held[1] += dt * d
		if not on and was[i] == 0: since[i] = -99.0; continue
		if d == was[i]:
			if d == 1 and p: hot[i] = 1
			continue
		var long := f.clock - since[i]
		if d == 1:
			if p and since[i] > 0.0: gaps.append(long)
			hot[i] = int(p)
		else:
			(under if hot[i] else stray).append(long)
			if hot[i]: ends["fell or left" if not on else "enemy near" if g.ducks[i] > g.clock else "time up, still under fire" if p else "time up, fire gone"] += 1
		was[i] = d; since[i] = f.clock if on else -99.0
	if f.clock < float(m.arg("secs", "300")): return
	print("SPELLS land %d %d s: under fire %s | stray %s | up between %s | down %.0f%% of the time under steady fire | ended %s | men left %d dead %d | rushes %s" % [Front.number, f.clock, _sum(under), _sum(stray), _sum(gaps), 100.0 * held[1] / maxf(held[0], 0.1), ends, g.strength(), g.lost_men, f.hive.went]); get_tree().quit()
func _sum(a: Array) -> String:
	if a.is_empty(): return "none"
	a.sort(); var n := a.size(); return "n %d, quarter %.1f, middle %.1f, three quarters %.1f, tenth longest %.1f s" % [n, a[n / 4], a[n / 2], a[n * 3 / 4], a[n * 9 / 10]]
