extends Node
## The battle for the cliff wall in numbers, every 20 s: men, bugs, and for each position which trenches are lost and how close the swarm is. --until=
var m: Scarp; var next := 0.0; var until := 300.0; var at := 0; var frames := 0
func _ready() -> void: m = get_parent(); until = float(m.arg("until", "300")); at = Time.get_ticks_usec(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); _plan()
func _plan() -> void:
	var p := m.plan as Siting; var g := m.fight.men; var far := 0; var walks := []; var off := []
	print("PLAN stretches %d, guns %d, strongpoints %d, wards %d, places %d of %d men, nets %d for %d positions" % [p.stretches.size(), p.guns.size(), p.forts.size(), p.wards.size(), g.count(), Garrison.MAX, p.nets(), p.places.size()])
	for n in p.places.size():
		var mine := range(p.stretches.size()).filter(func(k: int) -> bool: return p.stretches[k].place == n)
		print("PLAN %s: men in the trenches %d of %d wanted, in strongpoints %d" % [p.places[n], mine.reduce(func(a: int, k: int) -> int: return a + g.men_of(k).size(), 0), mine.reduce(func(a: int, k: int) -> int: return a + p.stretches[k].need, 0), range(p.forts.size()).reduce(func(a: int, f: int) -> int: return a + (g.inside(f).size() if p.stretches[p.forts[f].near[0]].place == n else 0), 0)])
	for i in Garrison.MAX:             # every man walks to a post of the next stretch: how far, and does he go over a cliff
		if g.state[i] != Garrison.POST or g.post[i] < 0 or i % 7: continue
		var s := g.posts[g.post[i]].s; var back := p.stretches[s].back; if back.is_empty(): continue
		var way := p.route(g, g._at(i), p.stretches[back[0]].mid); var l := 0.0; var a := g._at(i); var steep := 0.0
		for q in way: l += a.distance_to(q); var h := absf(m.land.ground(q.x, q.y) - m.land.ground(a.x, a.y)); steep = maxf(steep, h / maxf(a.distance_to(q), 1.0)); a = q
		walks.append(l); if steep > 1.6: off.append([a.round(), snappedf(steep, 0.1)])
	walks.sort(); print("PLAN walk to the next trench back: middle %.0f m, longest %.0f m; steeper than a man walks: %d of %d %s" % [walks[walks.size() / 2] if walks.size() else 0.0, walks[-1] if walks.size() else 0.0, off.size(), walks.size(), off.slice(0, 4)])
	var low := []; for u in p.guns: if u.pos.y - m.land.ground(u.pos.x, u.pos.z) > 3.2 or u.pos.y < m.land.ground(u.pos.x, u.pos.z) + 0.6: low.append([u.pos.round(), snappedf(u.pos.y - m.land.ground(u.pos.x, u.pos.z), 0.1)])
	print("PLAN guns not sitting on the edge of their trench: ", low.size(), " ", low.slice(0, 5), " | empty counting cells ", p.stretches.filter(func(e: Defence.Stretch) -> bool: return e.cells.is_empty()).size())
func _process(_d: float) -> void:
	frames += 1; if m.clock < next: return
	var t := Time.get_ticks_usec(); next += 20.0; var h := m.fight.men; var p := m.plan as Siting; var by := []
	for n in p.places.size():
		var s := ""; var deep := 0
		for l in 6: for k in p.stretches.size(): if p.stretches[k].place == n and p.stretches[k].stage == l: s += "|" if l > deep else ""; deep = l; s += "x" if h.lost[k] else "+" if h.swarm[k] > 5 else "o"
		var f := ""; for k in p.forts.size(): if p.stretches[p.forts[k].near[0]].place == n: f += "x" if h.gone[k] else "c" if h.cut[k] else "o"
		by.append("%s %s forts %s" % [p.places[n], s, f])
	print("FIGHT %3d s | men %d fallen %d running %d | bugs %d killed %d past %d | %s | empty guns %d | %.1f ms" % [int(m.clock), h.strength(), h.lost_men, h.running(), m.horde.alive(), m.horde.killed(), m.horde.leaked(), "  ".join(by), h.short(0.001), (t - at) / 1000.0 / frames]); at = t; frames = 0
	if m.clock > until: print("FIGHT log ", " ".join(h.log.map(func(e: Array) -> String: return "%d:%s%d" % [e[0], e[1], e[2]]))); get_tree().quit()
