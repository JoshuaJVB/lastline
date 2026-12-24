class_name HiveMarks extends Control
## Marks over the synapse creatures, and the sector the hive is massing against.

const TINT := [Color(0.80, 0.45, 1.0), Color(1.0, 0.72, 0.25), Color(1.0, 0.25, 0.2)]
var hive: Hive
var cam: Camera3D

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE

func _process(_d: float) -> void: queue_redraw()

func at(s: Hive.Synapse) -> Vector2:
	var p := s.body.position + Vector3(0, 9, 0)
	return Vector2.INF if cam.is_position_behind(p) else cam.unproject_position(p)

func _text(p: Vector2, t: String, c: Color, size_ := 14) -> void:
	var f := get_theme_default_font(); var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	draw_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 5, Color.BLACK)
	draw_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, c)

func _draw() -> void:
	for s in hive.brood:
		if not s.alive: continue
		var p := at(s)
		if p == Vector2.INF: continue
		var c: Color = TINT[s.state]; var r := 6.0 + 2.5 * s.kind
		var d := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		draw_colored_polygon(d, c); d.append(d[0]); draw_polyline(d, Color.BLACK, 2.0)
		_text(p + Vector2(0, -r - 6), "%s  %.1fk" % [Hive.KINDS[s.kind][0], hive.led(s) / 1000.0], c)
	if hive.target >= 0 and not hive.pack.is_empty():
		var a := hive._aim(); var q := Vector3(a.x, hive.field.ground(a.x, a.y) + 6.0, a.y)
		if not cam.is_position_behind(q):
			var charging := hive.pack[0].state == Hive.CHARGE; var p := cam.unproject_position(q); var c: Color = TINT[2 if charging else 1]
			draw_line(p + Vector2(-9, -14), p, c, 3.0); draw_line(p + Vector2(9, -14), p, c, 3.0)
			_text(p + Vector2(0, -20), "UNDER ATTACK" if charging else "THEY ARE MASSING FOR THIS SECTOR", c, 16)
