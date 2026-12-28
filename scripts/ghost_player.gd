class_name GhostPlayer
extends Node3D


@export var course_id: int = 1
@export var player_path: NodePath

var _player: PlayerController
var _samples: PackedFloat32Array = PackedFloat32Array()
var _sample_count: int = 0
var _active: bool = false
var _cursor_idx: int = 0


func _ready() -> void:
	visible = false
	if not GameSettings.records_changed.is_connected(_on_records_changed):
		GameSettings.records_changed.connect(_on_records_changed)
	var supported := GameSettings.get_all_course_ids().has(course_id) or GameSettings.is_speedrun_record(course_id)
	if not GameSettings.ghost_enabled or not supported:
		set_physics_process(false)
		return
	_samples = GameSettings.load_ghost_run(course_id)
	_sample_count = _samples.size() / 5
	if _sample_count < 2:
		set_physics_process(false)
		return
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	_build_capsule_mesh()
	_active = true
	visible = true
	_apply_sample_index(0)


func _on_records_changed() -> void:
	if not GameSettings.has_ghost_run(course_id):
		_samples = PackedFloat32Array()
		_sample_count = 0
		_active = false
		visible = false
		set_physics_process(false)


func _build_capsule_mesh() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.albedo_color = Color(0.46, 0.86, 0.88, 0.44)
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cap_mi := MeshInstance3D.new()
	cap_mi.name = "GhostCapsule"
	var cap_m := CapsuleMesh.new()
	cap_m.radius = 0.42
	cap_m.height = 1.80
	cap_mi.mesh = cap_m
	cap_mi.material_override = body_mat
	cap_mi.position = Vector3(0.0, 0.92, 0.0)
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cap_mi)

	var visor_mat := StandardMaterial3D.new()
	visor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	visor_mat.albedo_color = Color(0.92, 0.96, 0.94, 0.78)

	var visor_mi := MeshInstance3D.new()
	visor_mi.name = "GhostVisor"
	var visor_m := BoxMesh.new()
	visor_m.size = Vector3(0.48, 0.16, 0.18)
	visor_mi.mesh = visor_m
	visor_mi.material_override = visor_mat
	visor_mi.position = Vector3(0.0, 1.48, -0.36)
	visor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visor_mi)


func _apply_sample_index(idx: int) -> void:
	var base := clampi(idx, 0, _sample_count - 1) * 5
	global_position = Vector3(_samples[base + 1], _samples[base + 2], _samples[base + 3])
	rotation = Vector3(0.0, _samples[base + 4], 0.0)


func _physics_process(_delta: float) -> void:
	if not _active or _player == null:
		return
	if not _player.course_active:
		if _player.course_timer <= 0.01:
			_cursor_idx = 0
			_apply_sample_index(0)
			visible = true
		return

	var t := _player.course_timer
	var last_t := _samples[(_sample_count - 1) * 5]
	if t >= last_t:
		_apply_sample_index(_sample_count - 1)
		return

	if _cursor_idx >= _sample_count - 1 or _samples[_cursor_idx * 5] > t:
		_cursor_idx = 0
	while _cursor_idx + 1 < _sample_count and _samples[(_cursor_idx + 1) * 5] <= t:
		_cursor_idx += 1

	var i0 := _cursor_idx
	var i1 := mini(_cursor_idx + 1, _sample_count - 1)
	var b0 := i0 * 5
	var b1 := i1 * 5
	var t0 := _samples[b0]
	var t1 := _samples[b1]
	var frac := 0.0 if (t1 - t0) <= 0.0001 else clampf((t - t0) / (t1 - t0), 0.0, 1.0)

	var p0 := Vector3(_samples[b0 + 1], _samples[b0 + 2], _samples[b0 + 3])
	var p1 := Vector3(_samples[b1 + 1], _samples[b1 + 2], _samples[b1 + 3])
	global_position = p0.lerp(p1, frac)
	rotation = Vector3(0.0, lerp_angle(_samples[b0 + 4], _samples[b1 + 4], frac), 0.0)
	visible = true
