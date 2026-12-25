extends Node
## Do the men keep to the rules? Every step: nobody jumps, posts and men agree, nobody stands about lost; and how a sector's squads change over.  --secs=120
var m: Front
var was := PackedVector3Array()
var st := PackedByteArray()
var bad := {}
var lost_for := {}
var stay := {}
func _ready() -> void:
	m = get_parent()
	if m.arg("shots", "") == "": m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _no(what: String, say: String) -> void:
	bad[what] = bad.get(what, 0) + 1; if bad[what] <= 3: print("SQUADS bad %s at %.1f: %s" % [what, m.fight.clock, say])
func _process(_d: float) -> void:
	var g := m.fight.men
	if was.size() > 0:
		for i in Garrison.MAX:
			if st[i] == Garrison.NONE or g.state[i] == Garrison.NONE or g.state[i] >= Garrison.DOWN or st[i] >= Garrison.DOWN: continue
			var d := Vector2(g.pos[i].x - was[i].x, g.pos[i].z - was[i].z).length(); if d > 1.2: _no("jump", "man %d by %.1f m, why %d, job %s" % [i, d, g.why[i], g.hands.any(func(h): return h.man == i)])
	was = g.pos.duplicate(); st = g.state.duplicate()
	for o in g.posts.size(): var a := g.posts[o].man; if a >= 0 and (g.post[a] != o or g.state[a] == Garrison.NONE): _no("post", "post %d says man %d, he says %d, state %d" % [o, a, g.post[a], g.state[a]])
	for i in Garrison.MAX:
		if g.state[i] == Garrison.POST and g.post[i] < 0 and g.team[i] >= 0 and g.takes[i] < 0: lost_for[i] = lost_for.get(i, 0.0) + 0.0333; if lost_for[i] > 6.0 and lost_for[i] < 6.04: _no("lost", "man %d of squad %d at %s, line held %d, home %d" % [i, g.team[i], g.pos[i], g.held[Garrison.sec_of(g.pos[i].x)], g.teams[g.team[i]].home])
		else: lost_for.erase(i)
	for t in g.teams.size(): for i in g.teams[t].men: if g.team[i] != t or g.state[i] == Garrison.NONE: _no("squad", "squad %d has man %d, who is in %d" % [t, i, g.team[i]])
	if m.fight.clock < float(m.arg("secs", "120")): return
	set_process(false); var w := g.teams.filter(func(t): return t.men.size() > 0)
	print("SQUADS land %d at %d s: rules broken %s | %s | squads %d, resting %d, on the front line %d of them worn out %d | carriers and bearers alive %d of %d" % [Front.number, m.fight.clock, bad, g.did, w.size(), w.filter(func(t): return t.resting).size(), w.filter(func(t): return not t.resting and t.line == g.held[t.sec]).size(), w.filter(func(t): return not t.resting and t.line == g.held[t.sec] and t.tired >= 1.0).size(), g.hands.filter(func(h): return h.man >= 0).size(), g.hands.size()])
	get_tree().quit()
