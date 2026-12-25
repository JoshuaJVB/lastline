extends "res://tests/posts.gd"
## The same stretches of trench in every style.  --test=trench --works=aaaa --as=a  ->  _scratch/post_<as>_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; var n: String = m.arg("as", "x"); while f.clock < 9.0: await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current()
	var best := -1; var most := -1e9
	for i in g.posts.size():
		var p := g.posts[i]; if p.gun >= 0 or p.line != 0 or p.man < 0: continue
		var v := 0.0; var gun := 99.0; for q in g.posts: if q.line == 0: var d := q.at.distance_to(p.at); v += float(d < 9.0 and q.man >= 0); gun = minf(gun, d if q.gun >= 0 else 99.0)
		v -= absf(gun - 6.0) * 0.8; if v > most: most = v; best = i
	var a := g.posts[best].at; var line := f.plan.lines[0]; var k := 0; for i in line.size(): if line[i].distance_to(Vector2(a.x, a.z)) < line[k].distance_to(Vector2(a.x, a.z)): k = i
	var t := (line[mini(k + 5, line.size() - 1)] - line[maxi(k - 5, 0)]).normalized(); var along := Vector3(t.x, 0, t.y); var out := along.cross(Vector3.UP); if out.z > 0.0: out = -out
	await shot(n + "_above", a, -out * 6.0 + Vector3.UP * 8.5 - along * 5.0); await shot(n + "_game", a, -out * 24.0 + Vector3.UP * 24.0)
	var s := line[maxi(k - 7, 0)]; var e := Vector3(s.x, m.land.ground(s.x, s.y) + 2.5, s.y) - out * 0.9; await shot(n + "_inside", a + Vector3(0, 0.3, 0), e - a - Vector3(0, 0.3, 0))
	var gun := 0; for i in f.plan.guns.size(): if f.plan.guns[i].pos.distance_to(a) < f.plan.guns[gun].pos.distance_to(a): gun = i
	var y := Basis(Vector3.UP, -g.gun_yaw[gun]); await shot(n + "_gun", f.plan.guns[gun].pos, y * Vector3(-2.8, 2.0, 4.0))
	if n != "today":
		var p = f.plan.mortars[0]; await shot(n + "_mortar", Vector3(p.x, m.land.ground(p.x, p.z) + 0.9, p.z), Vector3(1.5, 3.4, 4.6))
		p = f.plan.artillery[0]; await shot(n + "_field", Vector3(p.x, m.land.ground(p.x, p.z) + 1.0, p.z + 0.8), Vector3(5.0, 4.2, 6.2))
	get_tree().quit()
