class_name SquadBars extends Control
## Health over each marine, and how much of the tide's attention the squad has drawn.

var squad: Squad
var _shown := [1.0, 1.0, 1.0, 1.0]

func _process(dt: float) -> void:
	for m in squad.men: _shown[m.id] = move_toward(_shown[m.id], m.health / Squad.HEALTH, dt * 0.5) if m.health / Squad.HEALTH < _shown[m.id] else m.health / Squad.HEALTH
	queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_3d(); var font := get_theme_default_font()
	if cam == null or not squad.active: return
	if squad.hint != "" and not cam.is_position_behind(squad.hint_at):
		var q := cam.unproject_position(squad.hint_at) + Vector2(-160, 44)
		draw_string_outline(font, q, squad.hint, HORIZONTAL_ALIGNMENT_CENTER, 320, 17, 5, Color.BLACK)
		draw_string(font, q, squad.hint, HORIZONTAL_ALIGNMENT_CENTER, 320, 17, Color(0.6, 1.0, 0.7))
	for m in squad.men:
		if m.down: continue
		var top := m.pos + Vector3(0, 3.0, 0)
		if cam.is_position_behind(top): continue
		var p := cam.unproject_position(top); var h := m.health / Squad.HEALTH; var w := clampf(cam.unproject_position(top + cam.basis.x * 1.9).distance_to(p), 18.0, 60.0); var o := p - Vector2(w * 0.5, 8)
		draw_rect(Rect2(o - Vector2(1, 1), Vector2(w + 2, 8)), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(o, Vector2(w * _shown[m.id], 6)), Color(1, 0.95, 0.8))
		draw_rect(Rect2(o, Vector2(w * h, 6)), Color(0.3, 0.9, 0.35) if h > 0.6 else (Color(1.0, 0.8, 0.2) if h > 0.3 else Color(1.0, 0.2, 0.15)))
		draw_string_outline(font, o + Vector2(0, -4), str(m.id + 1), HORIZONTAL_ALIGNMENT_CENTER, w, 15, 4, Color.BLACK)
		draw_string(font, o + Vector2(0, -4), str(m.id + 1), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color.WHITE)
	var n := squad.attention(); var w := 300.0; var c := Vector2(size.x * 0.5 - w * 0.5, 34)
	var words := "Unnoticed" if n < 0.15 else ("Drawing attention" if n < 0.5 else ("The swarm is turning" if n < 0.85 else "THE SWARM IS COMING FOR YOU"))
	draw_string_outline(font, c - Vector2(0, 7), words, HORIZONTAL_ALIGNMENT_CENTER, w, 17, 5, Color.BLACK)
	draw_string(font, c - Vector2(0, 7), words, HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color.WHITE.lerp(Color(1, 0.35, 0.25), n))
	draw_rect(Rect2(c - Vector2(1, 1), Vector2(w + 2, 9)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(c, Vector2(w * n, 7)), Color(0.85, 0.7, 0.3).lerp(Color(1, 0.15, 0.1), n))
