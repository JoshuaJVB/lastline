class_name Looks extends Node
## Only what the battle looks like: reads the battle, never changes it.
## Here: how far every man's feet have carried him, so that they do not skate whatever speed he goes at.

var b: Battle
var _was := PackedVector3Array()
var _data := PackedFloat32Array()        # per man, 4: cycles walked, speed, -, -
var _tex: ImageTexture
var _hdata := PackedFloat32Array()       # the same for the figures in _bear (second bearers and who they carry)
var _htex: ImageTexture
var _t := 0.0
const M := Garrison.MAX
const GUARD := "krieg"     # the men: krieg or cadian (front/art.gd); --guard=plain shows the old ones
const BUG := "hive"
const GANT := "b"                # which termagant: see Art.GANTS
const WORKS := "bbb"         # machine gun, mortar, field gun of art/works.py; --works=plain shows the old blocks
var works: Works
const LEADERS := "mixed"     # the Warriors of art/warrior.py: blades, gun, claws or mixed; --warrior=gun: all look like that
var leaders: Warriors
var scenery: Scenery       # --ground=plain, --woods=plain: as before
var _off := PackedVector3Array()         # per man: how far from his place he is drawn, to walk on the boards
var _astray: Array[int] = []
var _blocks: Array[MultiMesh] = []       # plain boxes the works take the place of
var crowd: Crowd
var _worn: Array[MultiMeshInstance3D] = []
var _guard := ""
var _far := false
const HIGH := 45.0           # m the camera is above the ground: from there on the men have fewer triangles
var _cool := PackedFloat32Array()
var _low := PackedFloat32Array()         # per man: how far he is down on one knee
var _knee := PackedFloat32Array()        # s he still stays down
var _ammo := PackedFloat32Array()
var _slots := []                         # per mortar pit and field gun: where each of its men is drawn, and which way he faces
var _place := {}                         # man at his mortar or field gun -> [pit or gun, which of its men]
var _shells: MultiMesh
var _tube := PackedFloat32Array(); var _shot := PackedFloat32Array()      # per pit: the wait for its next shell as last seen, and when it last fired
var _stands: Array[Node3D] = []
var _beside := PackedFloat32Array()      # per machine gun: how far its man has stepped to the side, 1 = with his rifle, the gun is empty
var _nests := []                         # the posts with a machine gun
var _turn := 0; var _owed := 0.0
var _ledge := {}                         # 2 m cell -> [where the step is, how high, which way it faces]
var _flat := []                          # men who lie: wounded in the trench or at the aid post
var _buried := 0                         # the next of the dead to be laid out
const GRIP := Vector3(0.0, -1.19, 1.32)      # gunner's feet from the middle of his gun, in the gun's frame: puts his hands on the grips

func setup(battle: Battle) -> void:
	b = battle; var fr := b.get_parent() as Front; _off.resize(M); _low.resize(M); _knee.resize(M); _ammo = b.men.ammo.duplicate(); _dress(fr.arg("guard", GUARD), fr.arg("bug", BUG)); _was = b.men.pos.duplicate(); _data.resize(M * 4); _cool = b.men.cool.duplicate(); _hdata.resize(maxi(b.men.hands.size() * 2, 1) * 4)
	for i in M: _data[i * 4] = fposmod(i * 0.618, 1.0)
	_tex = ImageTexture.create_from_image(_img(_data)); _htex = ImageTexture.create_from_image(_img(_hdata)); _t = b.clock
	_wear(b._men, _tex); _wear(b._bear, _htex); if _guard != "": _nests = b.men.posts.filter(func(p) -> bool: return p.gun >= 0); _posts(); _crews(fr)
	var w: String = fr.arg("works", WORKS)
	if w.length() == 3 and _guard != "": works = Works.new(); b.add_child(works); works.setup(b, w[0], w[1], w[2]); for m in _blocks: m.visible_instance_count = 0
	var t0 := Time.get_ticks_msec(); scenery = Scenery.new(); b.add_child(scenery); scenery.dress(b, fr.arg("ground", "") != "plain" and not b.land is ScarpLand, fr.arg("woods", "") != "plain" and not b.land is ScarpLand); print("LOOKS ground and woods ready in %d ms" % (Time.get_ticks_msec() - t0))

func _dress(guard: String, bug: String) -> void:
	if guard != "" and guard != "plain":
		var ours := guard in Art.MEN; var mesh: Mesh = Art.mesh("guard_%s_near" % guard) if ours else Figures.man(guard).done(); var old := load("res://shaders/guard.gdshader"); var new := load("res://shaders/man.gdshader")
		for n: Node in b.get_children() + b.get_parent().get_children():
			if n is MultiMeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == old: 
				n.multimesh.mesh = mesh
				if ours: Art.dress("guard_%s_near" % guard, n.material_override, false); _worn.append(n); _guard = guard
				else: n.material_override.shader = new
	if bug in Art.BUGS:
		var mats := []; var meshes := []
		for s in Art.STEPS: var g := ShaderMaterial.new(); var n: String = "gaunt_%s_%s" % [bug, s]; Art.dress(n, g, true); g.set_shader_parameter("tint", b.horde.material_override.get_shader_parameter("tint")); mats.append(g); meshes.append(Art.mesh(n))
		for s in Art.STEPS: var g := ShaderMaterial.new(); var n: String = "termagant_%s_%s" % [(b.get_parent() as Front).arg("gant", GANT), s]; Art.dress(n, g, true); g.set_shader_parameter("gun", true); g.set_shader_parameter("tint", b.horde.material_override.get_shader_parameter("tint")); mats.append(g); meshes.append(Art.mesh(n))
		crowd = Crowd.new(); b.add_child(crowd); crowd.setup(b.horde, meshes, mats)
	elif bug != "":
		var m: ShaderMaterial = b.horde.material_override; Figures.bug_material(bug, m)
		crowd = Crowd.new(); b.add_child(crowd); crowd.setup(b.horde, [Figures.bug(bug, 0).done(), Figures.bug(bug, 1).done(), Figures.bug(bug, 2).done(), Figures.bug(bug, 0).done(), Figures.bug(bug, 1).done(), Figures.bug(bug, 2).done()], [m, m, m, m, m, m])

func _img(d: PackedFloat32Array) -> Image: return Image.create_from_data(d.size() / 4, 1, false, Image.FORMAT_RGBAF, d.to_byte_array())

func _wear(mm: MultiMesh, tex: Texture2D) -> void:
	for c in b.get_children():
		if c is MultiMeshInstance3D and c.multimesh == mm: var m: ShaderMaterial = c.material_override; m.set_shader_parameter("feet", tex); m.set_shader_parameter("has_feet", true)

## From high up nobody sees 1400 triangles on a man.
func _step() -> void:
	var cam := get_viewport().get_camera_3d(); if _worn.is_empty() or cam == null: return
	var p := cam.global_position; var h := p.y - b.land.ground(p.x, p.z); var far := h > HIGH * (0.92 if _far else 1.0); if far == _far: return
	_far = far; var n := "guard_%s_%s" % [_guard, "far" if far else "near"]
	for w in _worn: w.multimesh.mesh = Art.mesh(n); Art.dress(n, w.material_override, false)

func _boxes(size: Vector3, col: Color, xf: Array) -> MultiMesh:
	var mm := b._boxes(size, col, xf.size()); for i in xf.size(): mm.set_instance_transform(i, xf[i])
	return mm

## What they stand on: the posts are 0.75 m above the trench floor. And a mount and grips for the machine guns.
func _posts() -> void:
	var land := b.land; var steps := []; var mounts := []
	for p in b.men.posts:
		if p.gun >= 0:
			var e := b.plan.guns[p.gun]; var y := Basis(Vector3.UP, -e.yaw); var q: Vector3 = e.pos + y * Vector3(0, 0, 1.15); q.y = maxf(e.pos.y + GRIP.y, land.ground(q.x, q.z)); var g := land.ground(q.x, q.z)
			_ledge.get_or_add(_cell(q.x, q.z), []).append([q.x, q.z, q.y, -e.yaw])
			if q.y - g > 0.12: steps.append(Transform3D(y * Basis.from_scale(Vector3(3.0, q.y - g + 0.3, 1.7)), Vector3(q.x, (q.y + g - 0.3) * 0.5, q.z)))
			var f := land.ground(e.pos.x, e.pos.z); mounts.append(Transform3D(y * Basis.from_scale(Vector3(1, e.pos.y - f, 1)), Vector3(e.pos.x, (e.pos.y + f) * 0.5, e.pos.z)))
		else: _ledge.get_or_add(_cell(p.at.x, p.at.z), []).append([p.at.x, p.at.z, p.at.y, p.out]); var g := land.ground(p.at.x, p.at.z); if p.at.y - g > 0.12: steps.append(Transform3D(Basis(Vector3.UP, p.out) * Basis.from_scale(Vector3(1.3, p.at.y - g + 0.3, 0.95)), Vector3(p.at.x, (p.at.y + g - 0.3) * 0.5, p.at.z)))
	# one step along the wall from man to man, not a block for each
	var row := b.men.posts.filter(func(p) -> bool: return p.gun < 0 and p.at.y - land.ground(p.at.x, p.at.z) > 0.12); row.sort_custom(func(p, q) -> bool: return p.at.x < q.at.x)
	for i in row.size():
		for j in range(i + 1, row.size()):
			var u: Vector3 = row[i].at; var v: Vector3 = row[j].at; if v.x - u.x > 3.4: break
			var d := Vector2(v.x - u.x, v.z - u.z); if d.length() > 3.4 or absf(u.y - v.y) > 0.6: continue
			var c := (u + v) * 0.5; var top := minf(u.y, v.y) - 0.02; var g := land.ground(c.x, c.z)
			if top - g > 0.12: steps.append(Transform3D(Basis(Vector3.UP, -d.angle()) * Basis.from_scale(Vector3(d.length(), top - g + 0.3, 0.9)), Vector3(c.x, (top + g - 0.3) * 0.5, c.z)))
	_blocks = [_boxes(Vector3(1.0, 1.0, 1.0), Color(0.150, 0.105, 0.068), steps), _boxes(Vector3(0.13, 1.0, 0.13), Color(0.05, 0.05, 0.055), mounts)]
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.07, 0.07, 0.075); iron.roughness = 0.5
	for n in b._guns: for s: float in [-0.09, 0.09]: var mi := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(0.035, 0.16, 0.035); mi.mesh = x; mi.material_override = iron; mi.position = Vector3(s, -0.05, 0.84); n.add_child(mi); var arm := MeshInstance3D.new(); var y := BoxMesh.new(); y.size = Vector3(0.03, 0.03, 0.14); arm.mesh = y; arm.material_override = iron; arm.position = Vector3(s, 0.03, 0.78); n.add_child(arm)

## Two men to a mortar, three to a field gun, beside their piece instead of anywhere near it.
func _crews(fr: Front) -> void:
	var plan := b.plan; var land := b.land; var tubes: MultiMesh; var i := 0; var spot := func(x: float, z: float, yaw: float) -> Array: return [Vector3(x, land.ground(x, z), z), yaw]
	for c in fr.get_children(): if c is MultiMeshInstance3D and c.multimesh.mesh is BoxMesh and (c.multimesh.mesh as BoxMesh).size.is_equal_approx(Vector3(0.3, 0.3, 1.9)): tubes = c.multimesh
	if tubes: _blocks.append(tubes)
	for m in plan.mortars:
		_slots.append([])
		for a: float in [-1.3, 1.3]:
			var s := signf(a); _slots[-1].append(spot.call(m.x + a + 0.60 * s, m.z - 0.42, s * PI * 0.5))
			if tubes: tubes.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, 1.05) * Basis.from_scale(Vector3(0.75, 0.75, 1)), Vector3(m.x + a, land.ground(m.x + a, m.z) + 0.60, m.z)))      # muzzle up and to the enemy
			i += 1
	for m in plan.artillery: _slots.append([[-0.62, 1.35, 0.0], [1.75, 1.5, 0.9], [0.60, 1.75, 0.75]].map(func(a: Array) -> Array: return spot.call(m.x + a[0], m.z + a[1], a[2])))
	_tube.resize(plan.mortars.size()); _shot.resize(plan.mortars.size()); _shot.fill(-9.0); _beside.resize(plan.guns.size())
	var away := []; away.resize(_slots.size() * 3); away.fill(AWAY); _shells = _boxes(Vector3(0.10, 0.34, 0.10), Color(0.20, 0.17, 0.08), away)
const AWAY := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3(0, -80, 0))

## Who is at his mortar or field gun now. With the swarm on top of them they have taken up their rifles, and stand where the battle has them.
func _manned() -> void:
	var men := b.men; var was := _place; _place = {}
	for n in _slots.size():
		var c := men.crews[n]; if c.away or c.fight: continue
		for a in c.men.size(): var i := c.men[a]; if i >= 0 and men.state[i] == Garrison.POST: _place[i] = [n, a]; if not was.has(i): _data[i * 4 + 1] = 0.0

func _serve(dt: float) -> void:
	for n in _tube.size(): var c: float = b._tubes[n].cool; if c > _tube[n] + 1.2: _shot[n] = b.clock
	for n in _tube.size(): _tube[n] = b._tubes[n].cool
	_turn += 1; _owed += dt; if _slots.is_empty() or _turn % (6 if _far else 2): return      # slow work: every second picture is plenty
	dt = _owed; _owed = 0.0; var next := {}; for e in b._cues: next[e[1]] = true
	var k := 1.0 - exp(-7.0 * dt); var pits := _tube.size(); var shells := {}
	for i: int in _place:
		var n: int = _place[i][0]; var r: int = _place[i][1]; var job := 6.0; var want := 0.0; var down := 0.35; var has := true
		if n < pits:      # picks one up, holds it over the muzzle, lets go, covers his ears
			var c: float = b._tubes[n].cool
			if b.clock - _shot[n] < 1.0: want = 2.0; down = 0.5; has = false
			elif c < 0.45: want = 2.0; down = 0.55; has = false
			elif c < 1.6: want = 1.0; down = 0.0
		else:
			var gun := n - pits; var c: float = b._bats[mini(gun / 4, b._bats.size() - 1)].cool; var soon: bool = b._field[gun].position.z > 0.15 or c < 0.6 or next.has(gun)
			job = [8.0, 7.0, 7.0][r]; down = [1.0, 0.45, 0.25][r]; has = r > 0
			if soon: want = 2.0; down = maxf(down, 0.6); has = false
			elif r == 2 and c < 2.6: want = 1.0; down = 0.1; has = c > 1.4
		if _off[i].distance_to(_slots[n][r][0] - b.men.pos[i]) > 0.1: want = 0.0; has = false      # not there yet
		var j := i * 4; _data[j + 1] += (want - _data[j + 1]) * k; _low[i] += (down - _low[i]) * k; _data[j + 2] = floorf(_low[i] * 40.0) * 4.0; _data[j + 3] = job
		if not has: continue
		var p := clampf(_data[j + 1], 0.0, 1.0); var hi := Vector3(0, 1.50, -0.50) if job == 6.0 else Vector3(0, 1.12, -0.55); var at := Vector3(0, 0.86, -0.38).lerp(hi, p) - Vector3(0, 0.02 + 0.36 * _low[i], 0.02)
		shells[n * 3 + r] = Transform3D(Basis(Vector3.UP, _slots[n][r][1]), _slots[n][r][0]) * Transform3D(Basis(Vector3.RIGHT, 0.0 if job == 6.0 else 1.2), at)
	for q in _shells.instance_count: _shells.set_instance_transform(q, shells.get(q, AWAY))

## Where a machine gun is: [place, yaw, 0 on its stand, 1 on a shoulder]. Being packed it is still at the old place, being set up already at the new one.
func _mount(g: int) -> Array:
	var men := b.men; var u := b.plan.guns[g]; if men.carry[g] <= 0.0 or men.carry_all[g] - men.carry[g] < Garrison.PACK: return [u.pos, men.gun_yaw[g], 0]
	if men.carry[g] > Garrison.PACK: return [u.pos, 0.0, 1]
	var p: int = men.carry_to[g]; return [b.plan.at(b.plan.pit_at(u.fort, p, 5.2), Defence.EYE + 0.1), b.plan.pit_yaw(p), 0]

## The gunner is drawn behind his gun and turns with it; to the battle he stands where he always did. With an empty gun he stands beside it.
func _gunners() -> void:
	var men := b.men; if _guard == "": return
	var dt := maxf(b.clock - _t, 0.0)
	for p in _nests:
		var n := b._guns[p.gun]; var at := _mount(p.gun); var here: bool = p.man >= 0 and men.state[p.man] == Garrison.POST; var held := men.carry[p.gun] > 0.0
		if at[2] == 1 and here: var w := Basis(Vector3.UP, men.yaw[p.man]); n.transform = Transform3D(w * Basis(Vector3.RIGHT, 0.06), men.pos[p.man] + w * Vector3(0.27, 1.62, 0.12))
		elif held: n.transform = Transform3D(Basis(Vector3.UP, -at[1]), at[0])
		if p.gun < _stands.size(): _stands[p.gun].visible = at[2] == 0; _stands[p.gun].basis = n.basis.inverse() * Basis(Vector3.UP, -at[1])
		_beside[p.gun] = move_toward(_beside[p.gun], float(men.ammo[p.gun] <= 0.0 and not held), dt * 1.5)
		if not here or at[2] == 1: continue
		var s := _beside[p.gun]; var y := Basis(Vector3.UP, -at[1]); var q: Vector3 = at[0] + y * (GRIP + Vector3(0.62, 0, -0.15) * s); var want := q.y; q.y = clampf(b.land.ground(q.x, q.z), want, want + 0.36); if s == 0.0: _low[p.man] = (q.y - want) / 0.36
		b._men.set_instance_transform(p.man, Transform3D(y if s < 0.5 else Basis(Vector3.UP, men.yaw[p.man]), q))

## Men on their way are drawn on the boards, not wading through the step.
func _walkers() -> void:
	for i in _astray: if b.men.state[i] != Garrison.DOWN and b.men.state[i] != Garrison.NONE and b.men.state[i] != Garrison.CARRIED: var t := b._men.get_instance_transform(i); t.origin += _off[i]; b._men.set_instance_transform(i, t)
	for i: int in _place: var s: Array = _slots[_place[i][0]][_place[i][1]]; var t := b._men.get_instance_transform(i); b._men.set_instance_transform(i, Transform3D(Basis(Vector3.UP, s[1]), t.origin))
	for n in b.men.hands.size():
		var i := b.men.hands[n].man; if i < 0 or _off[i] == Vector3.ZERO: continue
		for mm: Array in [[b._bear, n * 2], [b._bear, n * 2 + 1], [b._poles, n], [b._load, n]]: var t: Transform3D = mm[0].get_instance_transform(mm[1]); t.origin += _off[i]; mm[0].set_instance_transform(mm[1], t)

func _cell(x: float, z: float) -> Vector2i: return Vector2i(floori(x * 0.5), floori(z * 0.5))

## Someone lying at p: along the step if there is one within reach, not across it and not inside it.
func _laid(p: Vector3, seed_: float, was: Transform3D) -> Transform3D:
	var c := _cell(p.x, p.z); var best := []; var least := 1.4
	for i in [-1, 0, 1]: for j in [-1, 0, 1]: for e: Array in _ledge.get(c + Vector2i(i, j), []): var d := Vector2(e[0] - p.x, e[1] - p.z).length(); if d < least: least = d; best = e
	if best.is_empty(): return was
	var y := Basis(Vector3.UP, best[3] + (PI * 0.5 if fposmod(seed_ * 7.0, 1.0) < 0.5 else -PI * 0.5) + 0.3 * sin(seed_ * 40.0)); var wall := Basis(Vector3.UP, best[3]).x; var off := clampf(wall.dot(p - Vector3(best[0], p.y, best[1])), -0.5, 0.5) + 0.5 * sin(seed_ * 90.0)
	return Transform3D(y * Basis(Vector3.RIGHT, PI * 0.5), Vector3(best[0], best[2] + 0.22 + 0.1 * fposmod(seed_ * 13.0, 1.0), best[1]) + wall * off - y.z * 0.9)

func _lying() -> void:
	if _guard == "": return
	var men := b.men; var n := b._dead.instance_count
	while _buried != b._di: var x := b._dead.get_instance_transform(_buried); b._dead.set_instance_transform(_buried, _laid(x.origin, fposmod(_buried * 0.618, 1.0), x)); _buried = (_buried + 1) % n
	for h in men.hands.size():      # who is carried lies on his back, not on his face
		if men.hands[h].full and men.hands[h].bearer: var x := b._bear.get_instance_transform(h * 2 + 1); if x.basis.z.y > 0.0: b._bear.set_instance_transform(h * 2 + 1, x * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	for i: int in _flat:
		if men.state[i] == Garrison.DOWN: b._men.set_instance_transform(i, _laid(men.pos[i], fposmod(i * 0.618, 1.0), b._men.get_instance_transform(i)))
		elif men.state[i] == Garrison.POST and men.why[i] == Garrison.HURT:      # at the aid post: on his back, hands on the wound
			var y := Basis(Vector3.UP, i * 0.618 * TAU); var q := men.pos[i]; b._men.set_instance_transform(i, Transform3D(y * Basis(Vector3.RIGHT, PI * 0.5), Vector3(q.x, b.land.ground(q.x, q.z) + 0.24, q.z) - y.z * 0.9))

## Only now: the battle makes its leaders after it has set this up.
func _lead() -> void:
	leaders = Warriors.new(); b.add_child(leaders); var k: String = (b.get_parent() as Front).arg("warrior", LEADERS); leaders.setup(b, "" if k == "mixed" else k)

func _process(_d: float) -> void:            # a child of the battle: runs after its step
	if leaders == null: _lead()
	leaders.step(b.clock - _t)
	_step(); _manned(); _gunners(); _lying(); _walkers()
	if works: works.heaps()
	var dt := b.clock - _t; if dt <= 0.0: return
	_t = b.clock; var men := b.men; var k := 1.0 - exp(-10.0 * dt); var pos := men.pos; var st := men.state
	var cool := men.cool; var post := men.post; var posts := men.posts; var why := men.why; var calm := exp(-9.0 * dt); var lower := dt / 5.0
	_flat.clear(); _astray.clear()
	for i in M:
		if st[i] == Garrison.DOWN: _flat.append(i)
		if st[i] == Garrison.NONE or st[i] == Garrison.DOWN: continue
		var to := Vector3.ZERO; var busy := _place.has(i)
		if busy: to = _slots[_place[i][0]][_place[i][1]][0] - pos[i]
		elif st[i] == Garrison.GO and works != null: to = works.aside(pos[i])
		if to != Vector3.ZERO or _off[i] != Vector3.ZERO: _off[i] = _off[i].move_toward(to, dt * 2.0); _astray.append(i)
		if busy: _was[i] = pos[i]; _cool[i] = cool[i]; continue      # _serve says what he does
		var j := i * 4; var v := _data[j + 1]; var kick := fposmod(_data[j + 3], 1.0) * calm; var up := fposmod(_data[j + 2], 4.0); var job := 0.0      # up: 1 and more = just fired, sinks for 5 s
		if cool[i] > _cool[i] + 0.3: kick = 0.49; up = 2.0
		elif up > 0.0: up = maxf(up - lower, 0.0)
		_cool[i] = cool[i]
		# nothing to shoot at for a while after a fight: down on one knee, a new magazine, up again. A shot brings him up at once
		if up > 1.5: _knee[i] = 1.9 + fposmod(i * 0.377, 1.0) if up >= 2.0 else _knee[i]
		var job_ := posts[post[i]].gun if st[i] == Garrison.POST and post[i] >= 0 else -1      # his machine gun, if he has one
		var lugs: bool = job_ >= 0 and _mount(job_)[2] == 1
		if job_ >= 0 and men.ammo[job_] <= 0.0 and not lugs: job_ = -1      # empty: he has taken his rifle
		var sink := up > 0.9 and up < 1.5 + 0.2 * fposmod(i * 0.73, 1.0) and _knee[i] > 0.0 and st[i] == Garrison.POST
		if sink: _knee[i] -= dt
		if men.head_down(i): sink = true      # under fire: down
		if job_ < 0: _low[i] = move_toward(_low[i], float(sink), dt * (2.2 if sink else 3.5))
		if job_ >= 0: job = 2.0; up = 1.0
		if job == 2.0: var g := posts[post[i]].gun; kick = maxf(kick, 0.12 + 0.2 * fposmod(b.clock * 37.0 + i * 0.61, 1.0)) if men.ammo[g] < _ammo[g] else kick; _ammo[g] = men.ammo[g]
		if lugs: job = 9.0; up = 0.0; kick = 0.0; _low[i] = 0.0
		if st[i] == Garrison.POST and why[i] == Garrison.HURT: _flat.append(i); job = 3.0; up = 0.0; kick = 0.0; _low[i] = 0.0
		_data[j + 2] = minf(up, 2.0) + floorf(_low[i] * 40.0) * 4.0; _data[j + 3] = job + kick
		if st[i] != Garrison.GO and v == 0.0 and not lugs: _was[i] = pos[i]; continue
		var e := pos[i] - _was[i]; _was[i] = pos[i]; var gone := sqrt(e.x * e.x + e.z * e.z)
		if gone > 3.0: gone = 0.0              # put somewhere else, not walked
		v += (gone / dt - v) * k; if v < 0.05: v = 0.0
		_data[j + 1] = v; _data[j] = fposmod(_data[j] + gone / (1.0 + 0.32 * v), 1.0)      # the shader works out the same step length
	for n in men.hands.size():
		var h := men.hands[n]; var i := maxi(h.man, 0); _hdata[n * 8] = _data[i * 4] + 0.5; _hdata[n * 8 + 1] = _data[i * 4 + 1] if h.bearer else 0.0; _hdata[n * 8 + 3] = 4.0; _hdata[n * 8 + 7] = 3.0
		if h.man >= 0: _data[i * 4 + 3] = 1.0 if h.bearer else 0.0; _data[i * 4 + 2] = 0.0
	_serve(dt); _tex.update(_img(_data)); _htex.update(_img(_hdata))
