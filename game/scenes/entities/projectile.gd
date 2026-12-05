class_name Projectile
extends Node2D

## Pooled kinematic 2D projectile using BallisticsMath and raycast tunneling prevention (TDD 6.1).

signal hit_ground(projectile: Projectile, impact_pos: Vector2, impact_vel: Vector2)
signal hit_soldier(projectile: Projectile, soldier: SoldierUnit, impact_pos: Vector2, impact_vel: Vector2)
signal expired(projectile: Projectile)

var is_active: bool = false
var profile: ProjectileProfile
var base_damage: float = 20.0
var crit_chance: float = 0.03
var crit_multiplier: float = 2.0
var is_crit: bool = false
var side: int = 0

var _velocity: Vector2 = Vector2.ZERO
var _effective_gravity: float = 980.0
var _collision_mask: int = 1
var _lifetime_sec: float = 0.0
var _trail_points: PackedVector2Array = PackedVector2Array()
var _hit_hurtboxes: Array[int] = []


func _ready() -> void:
	set_physics_process(false)
	visible = false


func launch(
	start_pos: Vector2,
	initial_velocity: Vector2,
	p_profile: ProjectileProfile,
	p_side: int,
	p_damage: float,
	p_is_crit: bool,
	p_crit_multiplier: float
) -> void:
	global_position = start_pos
	_velocity = initial_velocity
	profile = p_profile
	side = p_side
	base_damage = p_damage
	is_crit = p_is_crit
	crit_multiplier = p_crit_multiplier
	_effective_gravity = BallisticsMath.compute_effective_gravity(
		profile.gravity_scale if profile != null else 1.0
	)
	var hurtbox_mask: int = GameConfig.LAYER_ENEMY_HURTBOX_BIT if side == 0 else GameConfig.LAYER_PLAYER_HURTBOX_BIT
	_collision_mask = GameConfig.LAYER_GROUND_BIT | hurtbox_mask
	_lifetime_sec = 0.0
	_hit_hurtboxes.clear()
	_trail_points = PackedVector2Array([start_pos])
	rotation = _velocity.angle()
	is_active = true
	visible = true
	set_physics_process(true)
	queue_redraw()


func deactivate() -> void:
	is_active = false
	visible = false
	set_physics_process(false)
	_trail_points.clear()
	_hit_hurtboxes.clear()


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_lifetime_sec += delta
	if _lifetime_sec >= GameConfig.MAX_PROJECTILE_LIFETIME_SEC:
		deactivate()
		expired.emit(self)
		return

	var prev_pos: Vector2 = global_position
	var next_vel: Vector2 = BallisticsMath.step_velocity(_velocity, _effective_gravity, delta)
	var next_pos: Vector2 = BallisticsMath.step_position(prev_pos, _velocity, next_vel, delta)

	if next_pos.x < GameConfig.ARENA_MIN_X or next_pos.x > GameConfig.ARENA_MAX_X:
		deactivate()
		expired.emit(self)
		return

	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(prev_pos, next_pos, _collision_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var impact_pos: Vector2 = hit.get("position", next_pos) as Vector2
		var impact_vel: Vector2 = (_velocity + next_vel) * 0.5
		var collider_obj: Object = hit.get("collider", null) as Object

		if collider_obj is Area2D:
			var area: Area2D = collider_obj as Area2D
			var area_id: int = area.get_instance_id()
			if not (area_id in _hit_hurtboxes):
				_hit_hurtboxes.append(area_id)
				var soldier: SoldierUnit = area.get_parent() as SoldierUnit
				if soldier != null and soldier.is_alive:
					global_position = impact_pos
					if profile == null or not profile.is_piercing:
						deactivate()
					hit_soldier.emit(self, soldier, impact_pos, impact_vel)
					if not is_active:
						return
		else:
			global_position = impact_pos
			deactivate()
			hit_ground.emit(self, impact_pos, impact_vel)
			return

	global_position = next_pos
	_velocity = next_vel
	rotation = _velocity.angle()

	_trail_points.append(global_position)
	if _trail_points.size() > 6:
		_trail_points.remove_at(0)
	queue_redraw()


func _draw() -> void:
	if not is_active:
		return

	var color: Color = profile.projectile_color if profile != null else Color(0.98, 0.86, 0.36, 1.0)
	var length: float = profile.projectile_length_px if profile != null else 28.0
	var radius: float = profile.projectile_radius_px if profile != null else 4.0

	# Draw short motion trail in local space using inverse transform
	if _trail_points.size() >= 2:
		var inv_xform: Transform2D = global_transform.affine_inverse()
		for i: int in range(_trail_points.size() - 1):
			var alpha: float = float(i + 1) / float(_trail_points.size()) * 0.45
			var p0: Vector2 = inv_xform * _trail_points[i]
			var p1: Vector2 = inv_xform * _trail_points[i + 1]
			draw_line(p0, p1, Color(color.r, color.g, color.b, alpha), maxf(radius * 0.8, 2.0))

	if radius >= 10.0:
		# Boulder / heavy projectile
		draw_circle(Vector2.ZERO, radius, color)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 16, color.darkened(0.45), 2.0)
	else:
		# Arrow / musket bolt
		draw_line(Vector2(-length * 0.5, 0.0), Vector2(length * 0.5, 0.0), color, maxf(radius * 0.75, 2.5))
		var tip: PackedVector2Array = PackedVector2Array([
			Vector2(length * 0.5 + 5.0, 0.0),
			Vector2(length * 0.5 - 3.0, -radius),
			Vector2(length * 0.5 - 3.0, radius),
		])
		draw_colored_polygon(tip, color.lightened(0.25))
