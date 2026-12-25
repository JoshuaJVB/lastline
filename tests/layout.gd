extends "res://tests/posts.gd"
## The works on any land: every strongpoint from above, and how much of the trenches is lined.  --test=layout --land=3 -> _scratch/post_l_0..6.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var pl := f.plan; while f.clock < 1.0: await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var w: Works = f.looks.works; var laid := {}
	for n: String in w.laid: if n.begins_with("wall_"): for t: Transform3D in w.laid[n]: laid.get_or_add(Vector2i(floori(t.origin.x / 2.0), floori(t.origin.z / 2.0)), 0)
	for k in pl.dug.size():
		if k >= pl.lines.size() and k < pl.dug.size() - pl.forts.size(): continue
		var bare := 0; var all := 0
		for p in pl.dug[k]:
			if not pl._deep(p): continue
			all += 1; var c := Vector2i(floori(p.x / 2.0), floori(p.y / 2.0)); var near := false; for i in [-1, 0, 1]: for j in [-1, 0, 1]: near = near or laid.has(c + Vector2i(i, j))
			bare += int(not near)
		print("LAYOUT trench %d: %d points, %.1f%% without a wall" % [k, all, 100.0 * bare / maxi(all, 1)])
	for n in pl.forts.size(): var c := pl.forts[n].c; await shot("l_%d" % n, Vector3(c.x, m.land.ground(c.x, c.y), c.y), Vector3(8, 19, 25))
	get_tree().quit()
