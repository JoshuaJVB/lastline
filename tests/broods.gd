extends Node
## What becomes of the Warriors: where each kind falls, what of, and what it did first.  --secs=150
var m: Front
var next := 20.0
var worst := 0.0
var ms := 0.0
var frames := 0
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(d: float) -> void:
	var f := m.fight; var h := f.hive; frames += 1; ms += d; worst = maxf(worst, d)
	if f.clock >= next:
		next += 20.0; print("BROODS %3d | %s | men %d dead %d held %s | shaken %d ran %d | bugs %d | %.1f ms worst %.0f" % [f.clock, " ".join(h.broods.map(func(u): return "%s%d%s%d@%d" % [["B", "G", "C"][u.kind], u.branch, ["come", "wait", "IN"][u.mode], h.living(u), f.hold_z(u.pos.x) - u.pos.y])), f.men.strength(), f.men.lost_men, "".join(Array(f.men.held).map(func(x): return str(x))), f.men.shaky(), f.men.running(), f.horde.alive(), 1000 * ms / frames, 1000 * worst]); ms = 0.0; frames = 0; worst = 0.0
	if f.clock < float(m.arg("secs", "150")): return
	set_process(false)
	for k in 3:
		var l := h.log.filter(func(e): return e[1] == k); var by := ["on the way", "waiting", "going in"].map(func(_x): return 0); var far := [[], [], []]; var sh := 0.0; var bu := 0.0; var kills := 0
		for e in l: by[e[2]] += 1; far[e[2]].append(int(e[3])); bu += e[4][0]; sh += e[4][1]; kills += e[5]
		print("BROODS land %d %s: %d fell (way/wait/in %s, m before the line %s), %d%% bullets, killed %d before they fell, alive now %d with %d kills" % [Front.number, Overmind.KINDS[k], l.size(), by, far.map(func(a): a.sort(); return "%s..%s, middle %s" % [a[0], a[-1], a[a.size() / 2]] if a.size() else "-"), 100.0 * bu / maxf(bu + sh, 1.0), kills, h.beasts.filter(func(s): return s.alive and s.kind == k).size(), h.beasts.filter(func(s): return s.alive and s.kind == k).reduce(func(a, s): return a + s.kills, 0)])
	print("BROODS land %d: %s | rushes %d %s" % [Front.number, h.did, h.rushes, h.went]); get_tree().quit()
