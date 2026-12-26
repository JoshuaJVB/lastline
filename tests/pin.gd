extends Node
## Does the hive pin a stretch down and then charge it?  For every rush at a stretch: men with their heads down in it and on the rest of the held lines,
## while they come on (26-48 s into the rush), and whether the line fell there in the next 60 s.  --secs=380 [--pins=0: rushes as they were, the same stretch only written down]
var m: Front
var next := 0.0
var seen: Array = []             # of each rush: when, x, down in it, men in it, down elsewhere, men elsewhere, line held then, where
var fell := 0
func _ready() -> void:
	m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if m.arg("pins", "") == "0": m.fight.hive.pins = false
func _process(_d: float) -> void:
	var f := m.fight; var g := f.men; var h := f.hive; if f.clock < next: return
	next += 0.5
	while seen.size() < h.rushed.size():
		var e: Array = h.rushed[seen.size()]; var r := h.branches[e[1]]; var a: Vector4 = e[2] if e[2].z == 3.0 else h._weak(r) if e[2].z == 0.0 and g.held[Garrison.sec_of(r.place.x)] < Garrison.LAST else Vector4()
		seen.append([e[0], a.x, 0.0, 0.0, 0.0, 0.0, g.held[Garrison.sec_of(a.x)] if a.z == 3.0 else -1, e[1], a.w, -1.0])
	for e: Array in seen:
		var t: float = f.clock - e[0]; if e[6] < 0: continue
		if t > 26.0 and t < 48.0:
			for i in Garrison.MAX:
				if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].line != g.held[Garrison.sec_of(g.pos[i].x)]: continue
				var d := int(g.head_down(i)); var on := 2 if absf(g.pos[i].x - e[1]) < e[8] else 4; e[on] += d; e[on + 1] += 1
		if t < 94.0 and e[9] < 0.0 and g.held[Garrison.sec_of(e[1])] > e[6]: e[9] = t
	if f.clock < float(m.arg("secs", "380")): return
	var s := [0.0, 0.0, 0.0, 0.0]; var fallen := 0; var n := 0
	for e: Array in seen:
		if e[6] < 0 or e[3] == 0.0: continue
		n += 1; for k in 4: s[k] += e[2 + k]
		fallen += int(e[9] >= 0.0); print("PIN rush at %3d s, branch %d, x %4d, line %d: heads down in it %2d%%, elsewhere %2d%%, line fell after %d s" % [e[0], e[7], e[1], e[6], 100.0 * e[2] / e[3], 100.0 * e[4] / maxf(e[5], 1.0), e[9]])
	print("PIN land %d end %d s: %d rushes, heads down in the stretch %.0f%%, elsewhere %.1f%%, line fell after %d | rushes %s | men down %.0f s, under steady fire %.0f s | ducked %d | men left %d dead %d, by termagants %d | held %s | ran %d rallied %d" % [Front.number, f.clock, n, 100.0 * s[0] / maxf(s[1], 1.0), 100.0 * s[2] / maxf(s[3], 1.0), fallen, h.went, g.lay[0], g.lay[1], g.did["ducked"], g.strength(), g.lost_men, g.did["shot by termagants"], "".join(Array(g.held).map(func(x): return str(x))), g.did["squads ran"], g.did["rallied"]]); get_tree().quit()
