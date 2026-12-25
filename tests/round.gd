extends "res://tests/posts.gd"
## The rest of the works: a strongpoint, a connecting trench, a side trench, men on their way.  --test=round -> _scratch/post_r_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; while f.clock < 6.0: await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var at := func(p: Vector2, u: float) -> Vector3: return Vector3(p.x, m.land.ground(p.x, p.y) + u, p.y)
	if m.arg("only", "") == "load":
		f.paused = false; var full := func(n: int) -> bool: return f._load.get_instance_transform(n).origin.y > -50.0
		Engine.time_scale = 3.0; if await until(func() -> bool: return range(f._load.instance_count).any(full), 150.0): await until(func() -> bool: return false, 7.0); Engine.time_scale = 1.0; var t := f._load.get_instance_transform(range(f._load.instance_count).filter(full)[0]); await shot("r_load", t.origin, t.basis.orthonormalized() * Vector3(1.0, 1.1, 2.3))
		print("ROUND load ", f.clock); get_tree().quit(); return
	var c := f.plan.forts[int(m.arg("fort", "3"))].c; await shot("r_fort", at.call(c, 0.5), Vector3(8, 17, 24)); await shot("r_fort2", at.call(c + Vector2(0, 8), 1.0), Vector3(3, 5, 9))
	var l := f.plan.links[1]; var p := l[l.size() / 2]; await shot("r_link", at.call(p, 0.5), Vector3(4, 8, 9)); var y := f.plan.bays[2]; await shot("r_bay", at.call(y.mid, 0.5), Vector3(3, 9, 12))
	var end := f.plan.links[1][0]; await shot("r_mouth", at.call(end, 0.5), Vector3(4, 9, 10))
	if m.arg("only", "") == "walk": Engine.time_scale = 2.0
	var far := await until(func() -> bool: return range(Garrison.MAX).any(func(i: int) -> bool: return g.state[i] == Garrison.GO and works_off(f, i)), 80.0)
	Engine.time_scale = 1.0
	if far: for i in Garrison.MAX: if g.state[i] == Garrison.GO and works_off(f, i): var w := f._men.get_instance_transform(i).origin; print("ROUND man %d drawn %s from his place" % [i, w - g.pos[i]]); await shot("r_walk", w + Vector3(0, 0.8, 0), Vector3(sin(g.yaw[i]), 0, cos(g.yaw[i])) * 4.5 + Vector3(0, 3.0, 0)); break
	get_tree().quit()
func works_off(f: Battle, i: int) -> bool: var l: Looks = f.find_children("*", "Looks", true, false)[0]; var o := l._off[i]; return Vector2(o.x, o.z).length() > 0.6
