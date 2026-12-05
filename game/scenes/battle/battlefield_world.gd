class_name BattlefieldWorld
extends Node2D

## 2D flat battlefield arena managing parallax backdrop, ground plane, armies, and pooled projectiles/VFX.

signal volley_started()
signal volley_impacted(impact_pos: Vector2)
signal volley_finished(last_impact_pos: Vector2)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/entities/Projectile.tscn")
const POPUP_SCENE: PackedScene = preload("res://scenes/entities/DamagePopup.tscn")

@export var initial_projectile_pool_size: int = 24
@export var initial_popup_pool_size: int = 24

@onready var player_army_root: Node2D = $PlayerArmyRoot
@onready var enemy_army_root: Node2D = $EnemyArmyRoot
@onready var projectile_pool_root: Node2D = $ProjectilePool
@onready var vfx_pool_root: Node2D = $VFXPool
@onready var aim_visuals: AimVisuals = $AimVisuals
@onready var ground_visuals: Node2D = $GroundVisuals

var _projectile_pool: Array[Projectile] = []
var _active_projectiles: Array[Projectile] = []
var _popup_pool: Array[DamagePopup] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_impact_pos: Vector2 = Vector2(1400.0, GameConfig.GROUND_Y)
var _volley_spawning: bool = false


func _ready() -> void:
	_rng.randomize()
	_prewarm_pools()


func get_active_projectiles() -> Array[Projectile]:
	return _active_projectiles


func has_active_volley() -> bool:
	return _volley_spawning or not _active_projectiles.is_empty()


func get_player_formations() -> Array[Formation]:
	return _collect_formations(player_army_root)


func get_enemy_formations() -> Array[Formation]:
	return _collect_formations(enemy_army_root)


func reset_enemy_targets() -> void:
	var enemies: Array[Formation] = get_enemy_formations()
	for i: int in range(enemies.size()):
		enemies[i].respawn_all()


func fire_formation_volley(formation: Formation, angle_deg: float, launch_speed: float) -> void:
	if formation == null or formation.unit_data == null or formation.unit_data.projectile_profile == null:
		return

	var profile: ProjectileProfile = formation.unit_data.projectile_profile
	var muzzles: Array[Vector2] = formation.get_muzzle_positions()
	if muzzles.is_empty():
		return

	_volley_spawning = true
	volley_started.emit()

	var stagger: float = maxf(profile.spawn_stagger_sec, 0.0)
	var spread_deg: float = formation.unit_data.accuracy_spread_deg
	var base_dmg: float = formation.unit_data.get_scaled_damage(formation.unit_level)
	var crit_chance: float = formation.unit_data.crit_chance
	var crit_mult: float = formation.unit_data.crit_multiplier

	for i: int in range(muzzles.size()):
		if i > 0 and stagger > 0.0:
			await get_tree().create_timer(stagger).timeout
			if not is_inside_tree():
				return

		var angle_offset: float = _rng.randf_range(-spread_deg, spread_deg)
		var speed_offset: float = _rng.randf_range(-0.025, 0.025) * launch_speed
		var shot_vel: Vector2 = BallisticsMath.compute_launch_velocity(
			formation.facing_x,
			angle_deg + angle_offset,
			clampf(launch_speed + speed_offset, profile.min_launch_speed * 0.85, profile.max_launch_speed * 1.1)
		)
		var is_crit: bool = _rng.randf() < crit_chance
		var proj: Projectile = _acquire_projectile()
		proj.launch(
			muzzles[i],
			shot_vel,
			profile,
			formation.side,
			base_dmg,
			is_crit,
			crit_mult
		)
		_active_projectiles.append(proj)

	_volley_spawning = false
	_check_volley_completion()


func _collect_formations(root: Node2D) -> Array[Formation]:
	var result: Array[Formation] = []
	if root == null:
		return result
	for child: Node in root.get_children():
		if child is Formation:
			result.append(child as Formation)
	return result


func _prewarm_pools() -> void:
	for _i: int in range(initial_projectile_pool_size):
		_create_pooled_projectile()
	for _i: int in range(initial_popup_pool_size):
		_create_pooled_popup()


func _create_pooled_projectile() -> Projectile:
	var proj: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	projectile_pool_root.add_child(proj)
	proj.hit_ground.connect(_on_projectile_hit_ground)
	proj.hit_soldier.connect(_on_projectile_hit_soldier)
	proj.expired.connect(_on_projectile_expired)
	_projectile_pool.append(proj)
	return proj


func _acquire_projectile() -> Projectile:
	for i: int in range(_projectile_pool.size()):
		var proj: Projectile = _projectile_pool[i]
		if not proj.is_active:
			return proj
	return _create_pooled_projectile()


func _create_pooled_popup() -> DamagePopup:
	var popup: DamagePopup = POPUP_SCENE.instantiate() as DamagePopup
	vfx_pool_root.add_child(popup)
	_popup_pool.append(popup)
	return popup


func _acquire_popup() -> DamagePopup:
	for i: int in range(_popup_pool.size()):
		var popup: DamagePopup = _popup_pool[i]
		if not popup.is_active:
			return popup
	return _create_pooled_popup()


func _spawn_damage_popup(world_pos: Vector2, result: DamageResolver.DamageResult) -> void:
	var popup: DamagePopup = _acquire_popup()
	var dmg_int: int = int(round(result.final_damage))
	var label_text: String = str(dmg_int)
	var color: Color = Color(1.0, 0.96, 0.92, 1.0)
	var scale_boost: float = 1.0

	if result.is_crit:
		label_text = "☠ %d" % dmg_int
		color = Color(1.0, 0.88, 0.22, 1.0)
		scale_boost = 1.25
	elif result.was_blocked_by_shield:
		label_text = "🛡 %d" % dmg_int
		color = Color(0.58, 0.88, 1.0, 1.0)

	popup.show_popup(world_pos + Vector2(0.0, -24.0), label_text, color, scale_boost)


func _on_projectile_hit_soldier(
	projectile: Projectile,
	soldier: SoldierUnit,
	impact_pos: Vector2,
	impact_vel: Vector2
) -> void:
	_last_impact_pos = impact_pos
	var formation: Formation = soldier.get_parent().get_parent() as Formation
	if formation != null:
		var hit_dir: DamageResolver.HitDirection = DamageResolver.classify_hit_direction(
			impact_vel,
			soldier.facing_x,
			GameConfig.TOP_HIT_ANGLE_THRESHOLD_DEG
		)
		var result: DamageResolver.DamageResult = formation.apply_hit_to_soldier(
			soldier,
			projectile.base_damage,
			projectile.is_crit,
			projectile.crit_multiplier,
			hit_dir
		)
		_spawn_damage_popup(impact_pos, result)

	if projectile.profile != null and projectile.profile.aoe_radius_px > 0.0:
		_apply_aoe_explosion(impact_pos, projectile)

	volley_impacted.emit(impact_pos)
	if not projectile.is_active:
		_release_projectile(projectile)


func _on_projectile_hit_ground(
	projectile: Projectile,
	impact_pos: Vector2,
	_impact_vel: Vector2
) -> void:
	_last_impact_pos = impact_pos
	if projectile.profile != null and projectile.profile.aoe_radius_px > 0.0:
		_apply_aoe_explosion(impact_pos, projectile)
	volley_impacted.emit(impact_pos)
	_release_projectile(projectile)


func _on_projectile_expired(projectile: Projectile) -> void:
	_release_projectile(projectile)


func _apply_aoe_explosion(center: Vector2, projectile: Projectile) -> void:
	var radius: float = projectile.profile.aoe_radius_px
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = radius

	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, center)
	query.collision_mask = GameConfig.LAYER_ENEMY_HURTBOX_BIT if projectile.side == 0 else GameConfig.LAYER_PLAYER_HURTBOX_BIT
	query.collide_with_areas = true
	query.collide_with_bodies = false

	var hits: Array[Dictionary] = space_state.intersect_shape(query, 32)
	for i: int in range(hits.size()):
		var collider_obj: Object = hits[i].get("collider", null) as Object
		if collider_obj is Area2D:
			var area: Area2D = collider_obj as Area2D
			var soldier: SoldierUnit = area.get_parent() as SoldierUnit
			if soldier != null and soldier.is_alive:
				var formation: Formation = soldier.get_parent().get_parent() as Formation
				if formation != null:
					var dist: float = center.distance_to(soldier.global_position)
					var falloff: float = clampf(1.0 - (dist / maxf(radius, 1.0)) * 0.45, 0.4, 1.0)
					var result: DamageResolver.DamageResult = formation.apply_hit_to_soldier(
						soldier,
						projectile.base_damage * falloff,
						projectile.is_crit,
						projectile.crit_multiplier,
						DamageResolver.HitDirection.HIT_AOE_GROUND
					)
					_spawn_damage_popup(soldier.global_position + Vector2(0.0, -32.0), result)


func _release_projectile(projectile: Projectile) -> void:
	_active_projectiles.erase(projectile)
	_check_volley_completion()


func _check_volley_completion() -> void:
	if not _volley_spawning and _active_projectiles.is_empty():
		volley_finished.emit(_last_impact_pos)
