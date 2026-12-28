extends Node
## The battle for the breach in numbers, every 20 s, and where bugs are that should not be. --until=
var m: Scarp; var next := 0.0; var until := 300.0; var at := 0; var frames := 0
func _ready() -> void: m = get_parent(); until = float(m.arg("until", "300")); at = Time.get_ticks_usec(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); _plan()
func _plan() -> void:
	var p := m.plan; print("PLAN lines ", p.lines.map(func(l: PackedVector2Array) -> int: return l.size()), " links ", p.links.size(), " guns ", p.guns.size(), " mortars ", p.mortars.size(), " field ", p.artillery.size(), " dumps ", p.dumps, " aid ", p.aid, " worst side trench %.1f" % p.worst_bay)
	for f in p.forts: print("PLAN strongpoint line ", f.line, " at ", f.c.round(), " sees %.0f%%" % (f.view * 100.0))
	for i in Defence.LINES:
		var l := p.lines[i]; var see := 0.0; var up := 0.0; var n := 0
		for k in range(1, l.size() - 1, 4):
			var y0 := m.land.ground(l[k - 1].x, l[k - 1].y); var y1 := m.land.ground(l[k + 1].x, l[k + 1].y); up = maxf(up, absf(y1 - y0) / maxf(l[k + 1].distance_to(l[k - 1]), 0.1)); n += 1
		for x in range(-100, 101, 10): see += 1.0 - p._front_cost(Vector2(x, p.z_at(i, x))) / 10.0
		print("PLAN line %d z %.0f..%.0f, steepest along %.2f, view (cost) %.2f" % [i + 1, Array(l).map(func(q: Vector2) -> float: return q.y).min(), Array(l).map(func(q: Vector2) -> float: return q.y).max(), up, see / 21.0])
	print("PLAN ground covered by 1+ guns %.0f%%, 2+ %.0f%%; front trench hit from behind %.0f%%" % [p.share(1) * 100, p.share(2) * 100, p.front_held() * 100])
func _process(_d: float) -> void:
	frames += 1; if m.clock < next: return
	var t := Time.get_ticks_usec(); next += 20.0; var h := m.fight.men
	print("FIGHT %3d s | men %d fallen %d wounded %d running %d | bugs %d killed %d past %d | held %s | empty guns %d, forts gone %s | %s | %.1f ms" % [int(m.clock), h.strength(), h.lost_men, h.wounded(), h.running(), m.horde.alive(), m.horde.killed(), m.horde.leaked(), h.held, h.short(0.001), h.gone, m.fight.news.back() if m.fight.news.size() else "", (t - at) / 1000.0 / frames]); at = t; frames = 0
	if m.clock > until: get_tree().quit()
