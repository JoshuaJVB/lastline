extends Node
## Who has something to shoot at: per stretch, at --at= seconds: men at their posts, of them with a target, with their heads down; and its guns. Quits after.
var m: Scarp; var from := 150.0; var n := 0; var sum := {}
func _ready() -> void: m = get_parent(); from = float(m.arg("at", "150")); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	if m.clock < from + n: return
	n += 1; var g := m.fight.men; var p := m.plan as Siting
	for i in Garrison.MAX:
		if g.state[i] != Garrison.POST or g.post[i] < 0: continue
		var o := g.posts[g.post[i]]; if o.rest: continue
		var k := [p.places[p.stretches[o.s].place], p.stretches[o.s].stage, "fort %d" % o.fort if o.fort >= 0 else "stretch %d" % o.s]; var e: Array = sum.get_or_add(k, [0, 0, 0, 0, 0, 0]); var sees := int(m.horde.targets[i].w > 0.0); var down := int(g.ducks[i] > g.clock)
		if o.gun >= 0: e[3] += 1; e[4] += sees; e[5] += int(g.ammo[o.gun] <= 0.0)
		else: e[0] += 1; e[1] += sees; e[2] += down
	if n < 10: return
	for k in sum: var e: Array = sum[k]; print("EYES %-7s ground %d %-11s rifles %4.1f, see a bug %3.0f%%, heads down %3.0f%% | guns %.1f, see a bug %3.0f%%, empty %.1f" % [k[0], k[1] + 1, k[2], e[0] / 10.0, 100.0 * e[1] / maxf(e[0], 1), 100.0 * e[2] / maxf(e[0], 1), e[3] / 10.0, 100.0 * e[4] / maxf(e[3], 1), e[5] / 10.0])
	get_tree().quit()
