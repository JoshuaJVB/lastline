extends "res://tests/posts.gd"
## The attack in five steps as the player sees it, from high up.  --test=ploy_look [--which=1: the second one] -> _scratch/post_ploy_*.jpg, and when each sector changed hands
func _ready() -> void:
	m = get_parent(); var f := m.fight; var p := f.hive.ploy; for c in [m.info, m.help, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.5; cam.far = 2500; add_child(cam); cam.make_current(); m.add_child((load("res://tests/ploy.gd") as GDScript).new())
	for e: Array in [["1_lull", 1, 32.0], ["2_probe_out", 2, 18.0], ["3_probe_back", 2, 28.0], ["4_drain", 3, 36.0], ["5_strike", 4, 38.0], ["6_through", 5, 8.0], ["7_through", 5, 25.0]]:
		while not (p.stage == e[1] and p.t >= e[2]):
			if p.stage > e[1]: break
			await get_tree().process_frame
		if p.stage != e[1]: print("PLOYLOOK missed ", e[0]); continue
		f.paused = true; var x := Garrison.mid(p.sector if e[1] > 3 or e[1] == 1 else p.side); var z := p.gap.y; await shot("ploy_" + e[0], Vector3(x, m.land.ground(x, z), z - 45.0), Vector3(0, 150, 130)); f.paused = false
	print("PLOYLOOK sectors: ", f.men.log.map(func(x: Array) -> String: return "%d %s %d->%d" % [x[0], x[1], x[2] + 1, x[3]])); print("PLOYLOOK steps: ", p.done)
