extends Node
## The attack in five steps: what the reserves did, and whether the line broke.  --test=ploy [--ploy=0: the same moments in an ordinary battle] --secs=420
var m: Front
var next := 0.0
var tick := 0.0
var rows: Array = []
var seen := 0
var out: Array = []              # farthest a probing party came, and how many of its branch were in the open
func _ready() -> void:
	m = get_parent(); m.fight.rate = float(m.arg("rate", "1"))
	if m.arg("test", "") == "ploy": m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var f := m.fight; var g := f.men; var p := f.hive.ploy
	while seen < p.done.size():
		var e: Array = p.done[seen]; seen += 1; var k: int = e[2]; var s: int = e[3]
		print("PLOY %3d s %-7s sector %d (line %d, %d men) next door %d (line %d, %d men) | squads resting within reach %d | sent up so far: next door %d, there %d, resting ones %d in all | waiting %d + %d, leads %d %d | held %s | dead %d" % [e[0], ["end", "lull", "probes", "drain", "strike", "through"][e[1]], k + 1, g.held[k], g.men_of(mini(g.held[k], 4), k).size(), s + 1, g.held[s], g.men_of(mini(g.held[s], 4), s).size(), g.rested(Garrison.mid(k)).size(), _n(s), _n(k), g.helped.filter(func(x: Array) -> bool: return x[3]).size(), f.hive.branches[p.a].waiting, f.hive.branches[p.c].waiting, f.hive.branches[p.a].lead, f.hive.branches[p.c].lead, "".join(Array(g.held).map(func(x): return str(x))), g.lost_men])
	if p.stage == 2 and f.clock > tick:      # bugs in front of each probed place, by how far out
		tick = f.clock + 2.0; var o := []
		for k: int in [p.side, p.sector * 2 - p.side, p.sector]:
			var x := Garrison.mid(k); var z := f.hold_z(x); var n := []
			for d in range(24, 190, 24):
				var s := 0; for j in 3: for i in range(-4, 5): s += f.horde.coarse[Horde.CW * Horde.CH + int((z - d - j * 8.0 + 500.0) / 8.0) * Horde.CW + int((x + i * 8.0 + 450.0) / 8.0)]
				n.append(s)
			o.append(n)
		print("PLOYP %.0f s t %.0f, 24 m steps out: %s | aims %s %s" % [f.clock, p.t, o, f.hive.branches[p.a].aim, f.hive.branches[p.c].aim])
	if p.stage >= 3 and f.clock > tick:
		tick = f.clock + 6.0; var o := []; for n: int in [p.a, p.c]: var r := f.hive.branches[n]; o.append([n, r.lead, roundi(r.rush), r.aim.z, r.waiting, horde_led(n)])
		print("PLOYS %d s stage %d t %d: branches (which, lead, rush left, mode, waiting, led) %s | in the trench: there %d bugs %d men, next door %d bugs %d men | pinned there %.2f" % [f.clock, p.stage, p.t, o, g.bugs[p.line][p.sector], g.men_of(mini(g.held[p.sector], 4), p.sector).size(), g.bugs[p.line][p.side], g.men_of(mini(g.held[p.side], 4), p.side).size(), g.heat[p.line * 113 + clampi(int((Garrison.mid(p.sector) + 450.0) / 8.0), 0, 112)]])
	if f.clock > next:
		next += 20.0; print("PLOYT %d s held %s dead %d alive %d, real %d s" % [f.clock, "".join(Array(g.held).map(func(x): return str(x))), g.lost_men, f.horde.alive(), Time.get_ticks_msec() / 1000])
	if f.clock > float(m.arg("secs", "420")): print("PLOYF land %d falls: " % Front.number, g.log.filter(func(x: Array) -> bool: return x[0] > 89.0 and absi(x[2] - p.sector) < 4).map(func(x: Array) -> String: return "%d %s %d->%d" % [x[0], x[1], x[2] + 1, x[3]])); print("PLOYW gun Warriors lost (when, on the way / waiting / in, m before the line, hurt by bullets, shells, which): ", f.hive.log.filter(func(x: Array) -> bool: return x[1] == Overmind.GUN).map(func(x: Array) -> String: return "%d %d %dm %d/%d b%d" % [x[0], x[2], x[3], x[4][0], x[4][1], x[6] / 3])); print("PLOYH ", g.helped.map(func(x: Array) -> String: return "%d s%d %s" % [x[0], x[1] + 1, "rest" if x[3] else "line"])); print("PLOY end land %d dead %d men left %d helped %d" % [Front.number, g.lost_men, g.strength(), g.helped.size()]); get_tree().quit()
func _n(k: int) -> int: return m.fight.men.helped.filter(func(x: Array) -> bool: return x[1] == k).size()
func horde_led(n: int) -> int:
	var t := 0; for u in m.fight.hive.broods: if u.branch == n: t += m.fight.horde.led(u.q)
	return t
