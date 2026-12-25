extends Node
## What the hands behind the lines and the squads are doing, every 15 s.  --secs=100
var next := 1.0
func _ready() -> void: var m: Front = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var m: Front = get_parent(); var g := m.fight.men
	if m.fight.clock < next: return
	next += 15.0; var w := g.teams.filter(func(t): return t.men.size() > 0)
	print("TRAIL %d | strength %d squads %d resting %d homes free %d camp %d | sizes %s | home but not resting %d | down %d hurt %d | lowest gun %d | stock %s" % [m.fight.clock, g.strength(), w.size(), w.filter(func(t): return t.resting).size(), Array(g.homes).count(-1), g.in_camp(), range(11).map(func(n): return w.filter(func(t): return t.men.size() == n).size()), w.filter(func(t): return t.home >= 0 and not t.resting).size(), g.lying(), g.wounded(), Array(g.ammo).min(), g.stock])
	for n: int in [0, 1, 10, 11, 12]: var h := g.hands[n]; if h.man >= 0: print("   hand %d %s stage %d state %d why %d target %d full %s at %s, way %d of %d, dump %s" % [n, "bearer" if h.bearer else "hauler" if h.hauler else "carrier", h.stage, g.state[h.man], g.why[h.man], h.target, h.full, g.pos[h.man], g.walked[h.man], g.way[h.man].size(), g._yard(h)])
	var loose := {}; for i in Garrison.MAX: if g.state[i] != Garrison.NONE and g.team[i] < 0: var key := "%s %s%s" % [["", "standing", "walking", "lying", "carried"][g.state[i]], ["-", "back", "forward", "hurt", "relief", "march", "job"][g.why[i]], " healed" if g.why[i] == Garrison.HURT and g.wait[i] <= 0.0 and g.state[i] == Garrison.POST else ""]; loose[key] = loose.get(key, 0) + 1
	print("   not in a squad: %s" % loose)
	if m.fight.clock > float(m.arg("secs", "100")): get_tree().quit()
