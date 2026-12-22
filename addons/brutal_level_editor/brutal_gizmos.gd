@tool
extends EditorNode3DGizmoPlugin


func _init() -> void:
	create_material("bounce_stand", Color(0.20, 0.92, 1.0, 0.92))
	create_material("bounce_flow", Color(1.0, 0.72, 0.22, 0.85))
	create_material("rail_dir", Color(0.32, 0.95, 0.88, 0.92))
	create_material("rail_start", Color(0.28, 0.96, 0.42, 0.95))
	create_material("rail_end", Color(1.0, 0.62, 0.18, 0.95))
	create_material("grapple_ring", Color(0.26, 0.88, 0.96, 0.55))
	create_material("cp_normal", Color(0.28, 0.88, 1.0, 0.90))
	create_material("cp_start", Color(0.28, 0.96, 0.48, 0.95))
	create_material("cp_finish", Color(1.0, 0.82, 0.24, 0.95))
	create_material("arena_box", Color(1.0, 0.36, 0.20, 0.82))
	create_material("wave_box", Color(1.0, 0.22, 0.42, 0.88))
	create_material("prompt_box", Color(0.95, 0.78, 0.26, 0.78))


func _get_gizmo_name() -> String:
	return "BrutalGameplayGizmos"


func _has_gizmo(for_node_3d: Node3D) -> bool:
	return (
		for_node_3d is BouncePad
		or for_node_3d is GrindRail
		or for_node_3d is GrappleAnchor
		or for_node_3d is CheckpointGate
		or for_node_3d is ArenaTrigger
		or for_node_3d is WaveArena
		or for_node_3d is TutorialPromptZone
	)


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var node := gizmo.get_node_3d()
	if node == null:
		return
	if node is BouncePad:
		_draw_bounce_pad(gizmo, node as BouncePad)
	elif node is GrindRail:
		_draw_grind_rail(gizmo, node as GrindRail)
	elif node is GrappleAnchor:
		_draw_grapple_anchor(gizmo, node as GrappleAnchor)
	elif node is CheckpointGate:
		_draw_checkpoint_gate(gizmo, node as CheckpointGate)
	elif node is ArenaTrigger:
		_draw_trigger_box(gizmo, (node as ArenaTrigger).trigger_size, "arena_box")
	elif node is WaveArena:
		_draw_trigger_box(gizmo, (node as WaveArena).trigger_size, "wave_box")
	elif node is TutorialPromptZone:
		_draw_trigger_box(gizmo, (node as TutorialPromptZone).trigger_size, "prompt_box")


func _draw_bounce_pad(gizmo: EditorNode3DGizmo, pad: BouncePad) -> void:
	var dir_w := pad.launch_direction.normalized() if pad.launch_direction.length_squared() > 0.0001 else Vector3.UP
	var inv_b := pad.global_basis.inverse()
	var dir_l := inv_b * dir_w

	var v_stand := dir_l * pad.base_impulse
	var v_flow := dir_l * (pad.base_impulse + 22.0 * pad.preserve_momentum_ratio)
	var grav_l := inv_b * Vector3(0.0, -25.0, 0.0)

	var stand_lines := _build_arc_lines(Vector3(0.0, 0.4, 0.0), v_stand, grav_l, 26, 0.11)
	if not stand_lines.is_empty():
		gizmo.add_lines(stand_lines, get_material("bounce_stand", gizmo))

	var flow_lines := _build_arc_lines(Vector3(0.0, 0.4, 0.0), v_flow, grav_l, 30, 0.11)
	if not flow_lines.is_empty():
		gizmo.add_lines(flow_lines, get_material("bounce_flow", gizmo))


func _build_arc_lines(start: Vector3, vel: Vector3, grav: Vector3, steps: int, dt: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var prev := start
	for i in range(1, steps + 1):
		var t := float(i) * dt
		var cur := start + vel * t + 0.5 * grav * t * t
		pts.append(prev)
		pts.append(cur)
		prev = cur
		if cur.y < -35.0:
			break
	var cross := 0.85
	pts.append(prev + Vector3(-cross, 0.0, 0.0))
	pts.append(prev + Vector3(cross, 0.0, 0.0))
	pts.append(prev + Vector3(0.0, 0.0, -cross))
	pts.append(prev + Vector3(0.0, 0.0, cross))
	return pts


func _draw_grind_rail(gizmo: EditorNode3DGizmo, rail: GrindRail) -> void:
	if rail.curve == null or rail.curve.get_baked_length() < 0.5:
		return
	var total := rail.curve.get_baked_length()
	var dir_lines := PackedVector3Array()
	var step := maxf(total / clampf(floorf(total / 6.0), 2.0, 14.0), 3.0)
	var d := step * 0.5
	while d < total - 0.5:
		var p := rail.curve.sample_baked(d)
		var p_next := rail.curve.sample_baked(minf(total, d + 0.5))
		var fwd := (p_next - p)
		if fwd.length_squared() > 0.0001:
			fwd = fwd.normalized()
			var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
			var right := fwd.cross(up_ref).normalized()
			var tip := p + Vector3.UP * 0.55 + fwd * 0.85
			var wing_l := p + Vector3.UP * 0.55 - fwd * 0.45 - right * 0.55
			var wing_r := p + Vector3.UP * 0.55 - fwd * 0.45 + right * 0.55
			dir_lines.append(wing_l)
			dir_lines.append(tip)
			dir_lines.append(wing_r)
			dir_lines.append(tip)
		d += step
	if not dir_lines.is_empty():
		gizmo.add_lines(dir_lines, get_material("rail_dir", gizmo))

	var p0 := rail.curve.sample_baked(0.0)
	var p1 := rail.curve.sample_baked(total)
	gizmo.add_lines(_make_cross_marker(p0, 0.85), get_material("rail_start", gizmo))
	gizmo.add_lines(_make_cross_marker(p1, 0.85), get_material("rail_end", gizmo))


func _make_cross_marker(center: Vector3, r: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.append(center + Vector3(-r, 0.0, 0.0))
	pts.append(center + Vector3(r, 0.0, 0.0))
	pts.append(center + Vector3(0.0, -r, 0.0))
	pts.append(center + Vector3(0.0, r, 0.0))
	pts.append(center + Vector3(0.0, 0.0, -r))
	pts.append(center + Vector3(0.0, 0.0, r))
	return pts


func _draw_grapple_anchor(gizmo: EditorNode3DGizmo, _anchor: GrappleAnchor) -> void:
	var pts := PackedVector3Array()
	var rad := 26.0
	var segs := 32
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		pts.append(Vector3(cos(a0) * rad, 0.0, sin(a0) * rad))
		pts.append(Vector3(cos(a1) * rad, 0.0, sin(a1) * rad))
	gizmo.add_lines(pts, get_material("grapple_ring", gizmo))


func _draw_checkpoint_gate(gizmo: EditorNode3DGizmo, cp: CheckpointGate) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(cp.respawn_yaw_deg))
	var inv_b := cp.global_basis.inverse()
	var local_b := inv_b * b
	var origin := local_b * cp.respawn_offset
	var fwd := local_b * Vector3.FORWARD
	var right := local_b * Vector3.RIGHT
	var tip := origin + fwd * 3.8
	var pts := PackedVector3Array()
	pts.append(origin)
	pts.append(tip)
	pts.append(tip)
	pts.append(tip - fwd * 0.9 - right * 0.6)
	pts.append(tip)
	pts.append(tip - fwd * 0.9 + right * 0.6)
	pts.append(origin + Vector3(0.0, -1.2, 0.0))
	pts.append(origin + Vector3(0.0, 0.4, 0.0))
	var mat_key := "cp_start" if cp.is_start_gate else ("cp_finish" if cp.is_finish_gate else "cp_normal")
	gizmo.add_lines(pts, get_material(mat_key, gizmo))


func _draw_trigger_box(gizmo: EditorNode3DGizmo, sz: Vector3, mat_name: String) -> void:
	var hx := sz.x * 0.5
	var hz := sz.z * 0.5
	var y0 := 0.0
	var y1 := sz.y
	var c000 := Vector3(-hx, y0, -hz)
	var c100 := Vector3(hx, y0, -hz)
	var c101 := Vector3(hx, y0, hz)
	var c001 := Vector3(-hx, y0, hz)
	var c010 := Vector3(-hx, y1, -hz)
	var c110 := Vector3(hx, y1, -hz)
	var c111 := Vector3(hx, y1, hz)
	var c011 := Vector3(-hx, y1, hz)
	var pts := PackedVector3Array([
		c000, c100, c100, c101, c101, c001, c001, c000,
		c010, c110, c110, c111, c111, c011, c011, c010,
		c000, c010, c100, c110, c101, c111, c001, c011,
	])
	gizmo.add_lines(pts, get_material(mat_name, gizmo))
