class_name ThrownWeapon
extends RigidBody3D


var _life: float = 3.2
var _has_hit_enemy: bool = false
var _owner_player: PlayerController


func setup(
	model_path: String,
	model_scale: float,
	start_xform: Transform3D,
	throw_vel: Vector3,
	spin_vel: Vector3,
	p_owner: PlayerController
) -> void:
	_owner_player = p_owner
	collision_layer = 0
	collision_mask = 1
	mass = 1.4
	gravity_scale = 1.45
	linear_damp = 0.08
	angular_damp = 0.12
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.42
	pm.friction = 0.55
	physics_material_override = pm
	transform = start_xform

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.22, 0.24, 0.58)
	col.shape = bs
	add_child(col)

	if model_path.ends_with(".png") and ResourceLoader.exists(model_path):
		var tex := Sprite25DAtlas.load_tex(model_path)
		if tex != null:
			var sp := Sprite3D.new()
			sp.texture = tex
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.shaded = true
			sp.pixel_size = 1.15 / maxf(float(tex.get_width()), 16.0)
			add_child(sp)
	elif ResourceLoader.exists(model_path):
		var packed := ResourceLoader.load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * model_scale
				add_child(inst)

	linear_velocity = throw_vel
	angular_velocity = spin_vel


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	if not _has_hit_enemy and linear_velocity.length() > 7.0:
		if ImpactFx.of(self).hit_props(global_position, global_position + linear_velocity * delta * 1.5, 75.0, linear_velocity.limit_length(11.0), 1) > 0:
			linear_velocity *= 0.55
		var ahead := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + linear_velocity * delta * 1.5, 1))
		if not ahead.is_empty() and ahead["collider"] is BreakableWall:
			_has_hit_enemy = true
			(ahead["collider"] as BreakableWall).take_hit(90.0, ahead["position"], linear_velocity.normalized())
		for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
			var e := n as KineticEnemy
			if e == null or not e.is_alive or not e.is_spawned:
				continue
			if global_position.distance_to(e.get_aim_target_pos()) <= 1.75:
				_has_hit_enemy = true
				var dir := linear_velocity.normalized()
				var killed := e.take_damage(42.0, global_position, dir * 16.0)
				if _owner_player != null and is_instance_valid(_owner_player):
					_owner_player.notify_enemy_hit(killed, e.is_minor_enemy())
				linear_velocity = (-dir * 8.0) + Vector3(0.0, 5.0, 0.0)
				angular_velocity += Vector3(12.0, 8.0, -10.0)
				break
