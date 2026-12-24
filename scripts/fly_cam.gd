class_name FlyCam extends Camera3D
## WASD fly, Q/E down/up, Shift fast, hold right mouse to look, wheel changes speed, 1-4 jump to views.

const VIEWS := {
	KEY_1: [Vector3(0, 115, 285), Vector3(0, 0, -20)],        # commander, behind the wall
	KEY_2: [Vector3(-99, 2.3, 3.2), Vector3(-80, -1.5, -60)],      # guardsman, first trench
	KEY_3: [Vector3(-75, 46, 208), Vector3(-75, 0, 130)],     # above a gate (the choke)
	KEY_4: [Vector3(120, 26, -190), Vector3(40, 0, 10)],      # inside the tide, looking at the line
}
var speed := 45.0
var ground: Callable
var trench_z: Callable
var _looking := false
var _yaw := 0.0
var _pitch := 0.0

func _ready() -> void:
	far = 7000; near = 0.15; fov = 62; go(KEY_1)

func go(k: int) -> void:
	position = VIEWS[k][0]; var at: Vector3 = VIEWS[k][1]
	if k == KEY_2:      # heights and depth are relative to the trench there
		position.z += trench_z.call(position.x); position.y += ground.call(position.x, position.z); at.y += position.y
	look_at(at); _yaw = rotation.y; _pitch = rotation.x

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_looking = e.pressed
			# The cursor is only held while the button is down, and never in automated runs.
			if not OS.get_cmdline_user_args().has("--nocapture"):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if e.pressed else Input.MOUSE_MODE_VISIBLE
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: speed = minf(speed * 1.25, 300)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: speed = maxf(speed / 1.25, 4)
	elif e is InputEventMouseMotion and _looking:
		_yaw -= e.relative.x * 0.003; _pitch = clampf(_pitch - e.relative.y * 0.003, -1.55, 1.55)
		rotation = Vector3(_pitch, _yaw, 0)
	elif e is InputEventKey and e.pressed and not e.echo and VIEWS.has(e.physical_keycode): go(e.physical_keycode)

func _process(dt: float) -> void:
	var v := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.z -= 1
	if Input.is_physical_key_pressed(KEY_S): v.z += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	v = basis * v
	if Input.is_physical_key_pressed(KEY_E): v.y += 1
	if Input.is_physical_key_pressed(KEY_Q): v.y -= 1
	if v != Vector3.ZERO: position += v.normalized() * speed * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0) * dt
	position = position.clamp(Vector3(-430, -5, -490), Vector3(430, 320, 400))
	position.y = maxf(position.y, ground.call(position.x, position.z) + 1.2)
