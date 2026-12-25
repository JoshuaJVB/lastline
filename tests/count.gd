extends Node
func _ready() -> void:
	var m: Front = get_parent(); var p := m.fight.plan; await get_tree().process_frame
	var len_ := func(a: Array) -> int: return a.reduce(func(n: int, w: PackedVector2Array) -> int: return n + w.size(), 0)
	print("COUNT guns %d (trench %d) mortar pits %d field %d | m of line %d links %d dug %d | rings %d bays %d" % [p.guns.size(), p.guns.filter(func(g) -> bool: return g.line < 4).size(), p.mortars.size(), p.artillery.size(), len_.call(p.lines), len_.call(p.links), len_.call(p.dug), p.forts.size(), p.bays.size()])
	for w in m.fight.find_children("*", "Works", true, false): for c in w.get_children(): if c is MultiMeshInstance3D and c.multimesh.mesh is ArrayMesh: print("COUNT  %d pieces x %d triangles" % [c.multimesh.instance_count, c.multimesh.mesh.surface_get_array_index_len(0) / 3])
	get_tree().quit()
