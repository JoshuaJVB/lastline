extends "res://tests/posts.gd"
## The same moment with the bugs drawn in several ways from far off.  --test=far_look --at=150,195 -> _scratch/post_far_<look>_<s>.jpg
const LOOKS := {"0_now": [0.0, Color(0, 0, 0, 0)], "a_clear": [0.85, Color(0, 0, 0, 0)], "b_violet": [0.85, Color(0.16, 0.05, 0.20, 0.85)]}
func _ready() -> void:
	m = get_parent(); var f := m.fight; for c in [m.info, m.help, m.strip, m.news]: c.visible = false
	m.add_child((load("res://tests/weight.gd") as GDScript).new()); m.cam.focus = Vector3(0, 0, float(m.arg("fz", "-200"))); m.cam.dist = float(m.arg("dist", "500")); var l: Looks = f.find_children("*", "Looks", true, false)[0]
	var mats: Array = l.find_children("*", "GeometryInstance3D", true, false) + f.find_children("*", "GeometryInstance3D", true, false); mats = mats.map(func(n: GeometryInstance3D) -> Material: return n.material_override).filter(func(x: Material) -> bool: return x is ShaderMaterial and x.shader.resource_path.ends_with("gaunt.gdshader")); print("FARLOOK materials ", mats.size())
	for t: String in m.arg("at", "150,195").split(","):
		while f.clock < float(t): await get_tree().process_frame
		f.paused = true
		for n: String in LOOKS:
			for x: ShaderMaterial in mats: x.set_shader_parameter("clear", LOOKS[n][0]); x.set_shader_parameter("far_col", LOOKS[n][1])
			for i in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/post_far_%s_%d_%s.jpg" % [n, Front.number, t], 0.9)
		f.paused = false; print("FARLOOK %s s land %d heavy branch %d" % [t, Front.number, f.hive.heavy])
	get_tree().quit()
