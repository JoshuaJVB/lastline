class_name Ranks extends RefCounted
## One movement order. An anchor walks the route; every man keeps his place around it. On arrival each takes his own spot.

const FILE_GAP := 2.3
var field: Field
var men: Array = []              # left to right along the direction of travel
var spots: Array = []            # each man's final place, same order
var faces: Array = []
var run := false
var name := ""
var path := PackedVector2Array()
var anchor := Vector2.ZERO
var head := Vector2(0, -1)
var closing := false             # close enough: each man goes to his own spot
var pace := 0.0
var trail: Array[Vector2] = []
var age := 0.0

func _init(f: Field, members: Array, plan: Dictionary, running: bool) -> void:
	field = f; men = members; run = running; name = plan.name
	for m in men: anchor += Vector2(m.pos.x, m.pos.z) / men.size()
	anchor = field.open_spot(anchor); path = field.route(anchor, field.open_spot(plan.centre))
	spots = plan.slots.duplicate(); faces = plan.faces.duplicate()
	var last: Vector2 = (path[-1] - (path[-2] if path.size() > 1 else anchor)) if path.size() > 0 else Vector2.ZERO
	closing = anchor.distance_to(plan.centre) < 5.0 or path.is_empty()
	var by := GoodGround.right_of(faces[0]) if closing else GoodGround.right_of((path[0] - anchor).normalized())
	men.sort_custom(func(a, b) -> bool: return Vector2(a.pos.x, a.pos.z).dot(by) < Vector2(b.pos.x, b.pos.z).dot(by))
	if not closing:
		head = (path[0] - anchor).normalized()
		# Facing back the way they came? Fill the line from the other end, so nobody crosses.
		if GoodGround.right_of(last.normalized()).dot(GoodGround.right_of(faces[0])) < 0.0: spots.reverse(); faces.reverse()
	trail.append(anchor)

func place(i: int) -> Vector2:
	if closing: return spots[i]
	var r := GoodGround.right_of(head); var k := i - (men.size() - 1) * 0.5
	var off := r * k * (2.1 if run else 2.4) - head * ((i % 2) * 1.7 if run else 0.0)      # running: loose, staggered
	var p := anchor + off
	if field.walkable_line(anchor, p) and not field.blocked(p + head * 2.0): return p
	# Too narrow for a line: single file along the anchor's own trail.
	return trail[maxi(trail.size() - 1 - int(i * FILE_GAP / 0.5), 0)] if trail.size() > int(i * FILE_GAP / 0.5) else anchor - head * i * FILE_GAP

func step(dt: float, speed: float) -> void:
	age += dt
	if closing: pace = speed; return
	while path.size() > 1 and (anchor.distance_to(path[0]) < 1.0 or field.walkable_line(anchor, path[1])): path.remove_at(0)
	var to := path[0] - anchor; var l := to.length()
	if (path.size() == 1 and l < 4.0) or l < 0.01: closing = true; return
	var turn := angle_difference(head.angle(), to.angle()); head = head.rotated(clampf(turn, -2.4 * dt, 2.4 * dt))
	var lag := 0.0
	for i in men.size(): lag = maxf(lag, Vector2(men[i].pos.x, men[i].pos.z).distance_to(place(i)))
	pace = speed * clampf(1.35 - lag / 3.0, 0.0, 1.0) * clampf(1.4 - absf(turn), 0.25, 1.0)    # wait for the slowest; wheel, don't skid
	anchor += to / l * minf(pace * dt, l)
	if trail[-1].distance_to(anchor) > 0.5: trail.append(anchor)
	if trail.size() > 40: trail.pop_front()
