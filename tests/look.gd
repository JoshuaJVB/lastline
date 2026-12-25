extends Node
## Pictures at a given moment: the whole front, the swarm coming on, a battery firing.  --at=60
func _ready() -> void:
	var m: Front = get_parent(); var f := m.fight
	while f.clock < float(m.arg("at", "60")): await get_tree().process_frame
	m.overview(); await _shot("whole"); m.cam.focus = f.hottest(); m.cam.focus.z -= 25.0; m.cam.dist = 170.0; await _shot("hot")
	while f._cues.is_empty(): await get_tree().process_frame
	var g: int = f._cues[0][1] / 4 * 4; m.cam.set_tactical(false); var a := m.plan.artillery[g + 1]; m.cam.position = a + Vector3(16, 13, 24); m.cam.look_at(a + Vector3(5, 0, -12)); m.cam.fov = 60.0
	for i in 12: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/look_guns.jpg", 0.85); get_tree().quit()
func _shot(n: String) -> void:
	m_wait = 40
	while m_wait > 0: m_wait -= 1; await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("res://_scratch/look_%s.jpg" % n, 0.85)
var m_wait := 0
