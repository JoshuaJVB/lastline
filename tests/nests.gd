extends "res://tests/posts.gd"
## Machine guns from behind and from the side: the lowest, a middling and the highest of the trench guns, and one of a strongpoint.  --test=nests -> _scratch/post_n_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; while f.clock < 8.0: await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current()
	var g := f.plan.guns; var high := func(i: int) -> float: var q := g[i].pos + Basis(Vector3.UP, -g[i].yaw) * Looks.GRIP; return q.y - m.land.ground(q.x, q.z)
	var by := range(47); by.sort_custom(func(a: int, b: int) -> bool: return high.call(a) < high.call(b))
	for n: Array in [["low", by[2]], ["mid", by[23]], ["high", by[40]], ["top", by[46]], ["fort", 50]]:
		var y := Basis(Vector3.UP, -g[n[1]].yaw); print("NESTS %s gun %d gunner %.2f above ground" % [n[0], n[1], high.call(n[1])]); await shot("n_" + n[0], g[n[1]].pos + Vector3(0, -1.0, 0), y * Vector3(3.6, 2.4, 4.4))
	get_tree().quit()
