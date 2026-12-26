extends Node
## Are Warriors in the open? Every 2 s, for each that is not charging: how many men and machine guns in range could hit him at his own height.  --secs=130
var m: Front
var next := 6.0
var tab := {}
var hp := {}
var took := {}
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var f := m.fight; var h := f.hive
	for s in h.beasts:
		var kind := key(s, h); if s.alive and hp.has(s.n) and hp[s.n] > s.hp: took[kind] = took.get(kind, 0.0) + hp[s.n] - s.hp
		hp[s.n] = s.hp if s.alive else 0.0
	if f.clock >= next:
		next += 2.0
		for s in h.beasts:
			if not s.alive or s.charge or f.hold_z(s.pos.x) - s.pos.y > 215.0: continue
			var at := Vector3(s.pos.x, s.y + 2.5, s.pos.y); var guns := 0; var men := 0
			for g in m.plan.guns.size():
				var e := m.plan.guns[g].pos; var v := at - e
				if f.men.crewed[g] and Vector2(v.x, v.z).length() < Defence.REACH and absf(wrapf(atan2(v.x, -v.z) - m.plan.guns[g].yaw, -PI, PI)) < Defence.ARC and m.land.sees(e, at): guns += 1
			for i in range(0, Garrison.MAX, 4): if f.men.state[i] == Garrison.POST and absf(f.men.pos[i].x - at.x) < 110.0 and f.men.pos[i].distance_to(at) < 110.0 and m.land.sees(f.men.pos[i] + Vector3(0, 1.35, 0), at): men += 4
			var t: Array = tab.get_or_add(key(s, h), [0, 0, 0, 0]); t[0] += 1; t[1] += int(guns + men > 0); t[2] += guns; t[3] += men
	if f.clock < float(m.arg("secs", "130")): return
	set_process(false); var ks := tab.keys(); ks.sort()
	for k in ks: var t: Array = tab[k]; print("TALL land %d %s: seen %d%% of the time, by %.1f guns and %.0f men on average; %d wounds taken; %d looks" % [Front.number, k, 100.0 * t[1] / t[0], float(t[2]) / t[0], float(t[3]) / t[0], took.get(k, 0.0), t[0]])
	print("TALL land %d fell %s | %s" % [Front.number, h.log.filter(func(e): return e[1] == 1).map(func(e): return "%d s %s %d m" % [e[0], ["walking", "waiting", "in"][e[2]], e[3]]), h.did]); get_tree().quit()
func key(s: Overmind.Beast, h: Overmind) -> String: return ("gun" if s.kind == 1 else "fighter") + ("  charging" if s.charge else ["  walking", "  in place", "  about to go"][h.broods[s.brood].mode]) + (" after an assault" if h.broods[s.brood].back and not s.charge else "")
