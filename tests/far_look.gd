extends "res://tests/posts.gd"
## The same moment from three heights, bugs and men drawn with and without the help they get from high up.  --test=far_look --at=150 -> _scratch/post_far_<with>_<distance>.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; for c in [m.info, m.help, m.strip, m.news]: c.visible = false
	var mats := f.find_children("*", "GeometryInstance3D", true, false).map(func(n: GeometryInstance3D) -> Material: return n.material_override).filter(func(x: Material) -> bool: return x is ShaderMaterial); var clear := float(m.arg("clear", "0.45"))
	while f.clock < float(m.arg("at", "150")): await get_tree().process_frame
	f.paused = true
	for d: float in [110.0, 250.0, 500.0]:
		m.cam.focus = Vector3(float(m.arg("x", "-150")) if d < 400.0 else 0.0, 0, -200); m.cam.dist = d; for i in 40: await get_tree().process_frame
		for on: int in [0, 1]:
			for x: ShaderMaterial in mats: x.set_shader_parameter("clear", clear * on); x.set_shader_parameter("lift", float(on))
			for i in 6: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("res://_scratch/post_far_%d_%d.jpg" % [on, int(d)], 0.92)
	get_tree().quit()
