extends "res://tests/posts.gd"
## What the battle can do to guns and crews: a crew at work and one man short, a machine gun carried to another place, an empty one, crates.  --test=moved -> _scratch/post_m_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; var pl := f.plan; while f.clock < 7.0: await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var at := func(p: Vector3, u: float) -> Vector3: return Vector3(p.x, m.land.ground(p.x, p.z) + u, p.z)
	await shot("m_mortar", at.call(pl.mortars[0], 0.9), Vector3(1.5, 3.4, 4.6)); await shot("m_field", at.call(pl.artillery[0], 1.0), Vector3(5.0, 4.2, 6.2))
	var gun: int = pl.forts[1].guns[0]; var u := pl.guns[gun]; var from := pl.pit_at(u.fort, u.pit, Garrison.STAND); var to := 3
	g.carry_to[gun] = to; g.carry_all[gun] = 4.0 + from.distance_to(pl.pit_at(u.fort, to, Garrison.STAND)) / Garrison.LUG; g.carry[gun] = g.carry_all[gun]; var t0 := f.clock; var old := u.pos
	var who := -1; for p in g.posts: if p.gun == gun: who = p.man
	print("MOVED gun %d, man %d, %.1f s in all" % [gun, who, g.carry_all[gun]])
	var look := func() -> Vector3: return f._men.get_instance_transform(who).origin
	await until(func() -> bool: return f.clock > t0 + 1.0); await shot("m_pack", old - Vector3(0, 0.6, 0), Vector3(3.0, 1.6, 3.4))
	await until(func() -> bool: return f.clock > t0 + 3.0); var y := Basis(Vector3.UP, g.yaw[who]); await shot("m_lug", look.call() + Vector3(0, 1.0, 0), y * Vector3(2.4, 0.9, -2.6)); print("MOVED speed drawn %.2f job %.2f" % [f.looks._data[who * 4 + 1], f.looks._data[who * 4 + 3]])
	await until(func() -> bool: return g.carry[gun] <= 0.0); await until(func() -> bool: return false, 0.5); await shot("m_set", u.pos - Vector3(0, 0.6, 0), Vector3(3.0, 1.6, 3.4)); print("MOVED stands at %s, looks at pit %s" % [f._guns[gun].position, u.pos])
	g.idle = true; g.ammo[5] = 0.0; await until(func() -> bool: return false, 3.0); var e := pl.guns[5]; await shot("m_empty", e.pos - Vector3(0, 0.6, 0), Basis(Vector3.UP, -e.yaw) * Vector3(3.2, 1.8, 3.6))
	e = pl.guns[7]; await shot("m_full", e.pos - Vector3(0, 0.6, 0), Basis(Vector3.UP, -e.yaw) * Vector3(3.2, 1.8, 3.6))
	var c := g.crews[0]; g._fall(c.men[0]); await until(func() -> bool: return false, 1.0); await shot("m_short", at.call(pl.mortars[0], 0.9), Vector3(1.5, 3.4, 4.6))
	var d: Transform3D = f._heaps[2]; await shot("m_dump", d.origin, Vector3(3, 4.5, 6)); await shot("m_fort", at.call(Vector3(pl.forts[1].c.x, 0, pl.forts[1].c.y), 0.5), Vector3(8, 17, 24))
	get_tree().quit()
