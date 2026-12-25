extends Node
## Close pictures of men at their work in a real battle: gunners, riflemen, a man reloading, mortars, field guns.
##   --test=posts --guard=krieg [--at=25]   ->  _scratch/post_*.jpg;  --film=1: frames of each, ten a second
var m: Front
var cam: Camera3D
func shot(n: String, at: Vector3, from: Vector3) -> void:
	cam.look_at_from_position(at + from, at); for i in 4: await get_tree().process_frame
	var im := get_viewport().get_texture().get_image(); im.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.save_jpg("res://_scratch/post_%s.jpg" % n, 0.88)

func film(n: String, at: Vector3, from: Vector3, secs: float) -> void:
	var f := m.fight; cam.look_at_from_position(at + from, at); f.paused = false; var t0 := f.clock; var ims: Array[Image] = []
	while f.clock < t0 + secs:
		await get_tree().process_frame
		if f.clock >= t0 + ims.size() * 0.1: ims.append(get_viewport().get_texture().get_image())
	f.paused = true
	for i in ims.size(): ims[i].resize(480, 270, Image.INTERPOLATE_LANCZOS); ims[i].save_jpg("res://_scratch/film_%s_%03d.jpg" % [n, i], 0.92)

func until(ok: Callable, most := 25.0) -> bool:
	var f := m.fight; f.paused = false; var end := f.clock + most
	while f.clock < end and not ok.call(): await get_tree().process_frame
	f.paused = true; return ok.call()

func _ready() -> void:
	m = get_parent(); var f := m.fight; var g := f.men; var l: Looks = f.find_children("*", "Looks", true, false)[0]
	while f.clock < float(m.arg("at", "25")): await get_tree().process_frame
	for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 40; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current()
	# a trench gunner whose gun is turned well to one side, one at a strongpoint
	f.paused = true; var k := 0; var pick := [-1, -1]; var turned := [0.0, -1.0]; var off := []
	for p in g.posts:
		if p.gun < 0 or p.man < 0 or g.state[p.man] != Garrison.POST: continue
		var e := f.plan.guns[p.gun]; var s := int(e.pos.y - g.pos[p.man].y < 1.2); var a := absf(g.gun_yaw[p.gun] - e.yaw)
		var x := f._men.get_instance_transform(p.man); var q := x.affine_inverse() * e.pos; off.append(q.y)
		if a > turned[s]: turned[s] = a; pick[s] = p.gun
	var near := []; for p in g.posts:
		if p.gun >= 0: continue
		var d := 99.0; for q in g.posts: if q != p and q.gun < 0: d = minf(d, p.at.distance_to(q.at))
		near.append(d)
	near.sort(); print("POSTS rifle posts, next one at %.2f .. %.2f .. %.2f m" % [near[near.size() / 10], near[near.size() / 2], near[near.size() * 9 / 10]])
	off.sort(); print("POSTS all ", off.map(func(v: float) -> float: return snappedf(v, 0.01)))
	off.sort(); print("POSTS %d gunners; gun above their drawn feet %.2f .. %.2f .. %.2f m (hands fit at 1.19)" % [off.size(), off[0], off[off.size() / 2], off[-1]])
	if m.arg("film", "") != "":
		if m.arg("film", "") == "2":      # how many go down on a knee, and how many of them get to finish
			var was := l._low.duplicate(); var top := PackedFloat32Array(); top.resize(Garrison.MAX); var begun := 0; var done := 0; var sum := 0.0; var n := 0; var t0 := f.clock; f.paused = false
			while f.clock < t0 + 25.0:
				await get_tree().process_frame; var posted := 0; var down := 0
				for i in Garrison.MAX:
					if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].gun >= 0: continue
					posted += 1; var w := l._low[i]; down += int(w > 0.5); top[i] = maxf(top[i], w)
					if w > 0.0 and was[i] <= 0.0: begun += 1; top[i] = 0.0
					if w <= 0.0 and was[i] > 0.0: done += int(top[i] >= 1.0)
					was[i] = w
				sum += float(down) / maxi(posted, 1); n += 1
			print("POSTS in 25 s %d kneelings begun, %d got right down; %.1f%% of riflemen down at any moment" % [begun, done, 100.0 * sum / n]); get_tree().quit(); return
		var p = f.plan.mortars[0]; await film("mortar", Vector3(p.x, m.land.ground(p.x, p.z) + 0.8, p.z), Vector3(1.0, 3.4, 4.6), 7.0)
		var e := f.plan.guns[pick[0]]; var y := Basis(Vector3.UP, -e.yaw); await film("gun", e.pos + y.z * 0.5, y * Vector3(2.6, 1.9, 3.4), 7.0)
		var i := -1; for tries in 1500:
			for j in Garrison.MAX: if g.state[j] == Garrison.POST and l._low[j] >= 0.6 and l._low[j] < 0.95 and l._knee[j] > 1.6 and g.posts[g.post[j]].gun < 0: i = j; break
			if i >= 0: break
			f.paused = false; await get_tree().process_frame
		if i >= 0: var z := Basis(Vector3.UP, g.yaw[i]); await film("reload", g.pos[i] + Vector3(0, 0.9, 0), z * Vector3(3.2, 1.6, 2.0), 7.0)
		await until(func() -> bool: return f._bats[0].cool < 3.0 and f._bats[0].cool > 2.5); p = f.plan.artillery[0]; await film("field", Vector3(p.x, m.land.ground(p.x, p.z) + 1.0, p.z + 0.8), Vector3(3.2, 3.8, 5.0), 7.0)
		print("POSTS filmed"); get_tree().quit(); return
	for s in 2:
		if pick[s] < 0: continue
		var y := Basis(Vector3.UP, -g.gun_yaw[pick[s]]); var c := f.plan.guns[pick[s]].pos + Vector3(0, -0.2, 0)
		await shot("gun%d_side" % s, c + y.z * 0.5, y * Vector3(3.6, 1.0, 0.8)); await shot("gun%d_back" % s, c + y.z * 0.5, y * Vector3(-1.8, 1.5, 3.6))
	# riflemen firing, with company
	var best := -1; var most := -1
	for i in range(0, Garrison.MAX, 2):
		if g.state[i] != Garrison.POST or g.post[i] < 0 or g.posts[g.post[i]].gun >= 0 or l._data[i * 4 + 2] < 1.0: continue
		var n := 0; for j in range(0, Garrison.MAX): if g.state[j] == Garrison.POST and g.pos[j].distance_squared_to(g.pos[i]) < 30.0: n += 1
		if n > most: most = n; best = i
	if best >= 0: var y := Basis(Vector3.UP, g.yaw[best]); var c := g.pos[best] + Vector3(0, 1, 0); await shot("rifle_side", c, y * Vector3(5.0, 1.0, 0.6)); await shot("rifle_back", c, y * Vector3(2.2, 4.0, 4.5))
	var low := [-1]; var seek := func() -> bool:
		for i in Garrison.MAX: if g.state[i] == Garrison.POST and l._low[i] >= 1.0: low[0] = i; return true
		return false
	if await until(seek): var i: int = low[0]; var y := Basis(Vector3.UP, g.yaw[i]); await shot("reload", g.pos[i] + Vector3(0, 0.8, 0), y * Vector3(3.4, 1.4, -1.0))
	else: print("POSTS nobody reloaded")
	for s: Array in [["lift", func() -> bool: return absf(f._tubes[0].cool - 1.0) < 0.15], ["ears", func() -> bool: return f._tubes[0].cool < 0.2]]:
		if await until(s[1]): var p = f.plan.mortars[0]; await shot("mortar_" + s[0], Vector3(p.x, m.land.ground(p.x, p.z) + 0.9, p.z), Vector3(1.5, 4.2, 5.0))
		else: print("POSTS mortar never ", s[0], " cool ", f._tubes[0].cool)
	for s: Array in [["load", func() -> bool: return absf(f._bats[0].cool - 1.9) < 0.15], ["fire", func() -> bool: return f._field[0].position.z > 0.4]]:
		if await until(s[1]): var p = f.plan.artillery[0]; await shot("field_" + s[0], Vector3(p.x, m.land.ground(p.x, p.z) + 1.0, p.z + 0.8), Vector3(3.6, 4.2, 5.2))
		else: print("POSTS field gun never ", s[0], " cool ", f._bats[0].cool)
	print("POSTS done"); get_tree().quit()
