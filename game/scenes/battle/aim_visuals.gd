class_name AimVisuals
extends Node2D

## Renders the short 8-10 dot ballistic hint arc, direction cone, and screen-space slingshot cue.

var _is_aiming: bool = false
var _is_canceled: bool = false
var _arc_points: PackedVector2Array = PackedVector2Array()
var _muzzle_pos: Vector2 = Vector2.ZERO
var _aim_dir: Vector2 = Vector2.RIGHT
var _pull_ratio: float = 0.0
var _start_world_pos: Vector2 = Vector2.ZERO
var _current_world_pos: Vector2 = Vector2.ZERO


func update_preview(
	formation: Formation,
	angle_deg: float,
	launch_speed: float,
	pull_ratio: float,
	start_screen_pos: Vector2,
	current_screen_pos: Vector2,
	is_canceled: bool
) -> void:
	if formation == null or formation.unit_data == null or formation.unit_data.projectile_profile == null:
		clear_preview()
		return

	_is_aiming = true
	_is_canceled = is_canceled
	_pull_ratio = pull_ratio
	_muzzle_pos = formation.get_primary_muzzle_world_pos()

	var inv_xform: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	_start_world_pos = inv_xform * start_screen_pos
	_current_world_pos = inv_xform * current_screen_pos

	var profile: ProjectileProfile = formation.unit_data.projectile_profile
	var initial_vel: Vector2 = BallisticsMath.compute_launch_velocity(formation.facing_x, angle_deg, launch_speed)
	_aim_dir = initial_vel.normalized()

	if is_canceled:
		_arc_points.clear()
	else:
		var eff_gravity: float = BallisticsMath.compute_effective_gravity(profile.gravity_scale)
		_arc_points = BallisticsMath.sample_short_arc(
			_muzzle_pos,
			initial_vel,
			eff_gravity,
			GameConfig.AIM_PREVIEW_DURATION_SEC,
			GameConfig.AIM_PREVIEW_DOT_COUNT,
			GameConfig.GROUND_Y
		)

	queue_redraw()


func clear_preview() -> void:
	if not _is_aiming and _arc_points.is_empty():
		return
	_is_aiming = false
	_is_canceled = false
	_arc_points.clear()
	queue_redraw()


func _draw() -> void:
	if not _is_aiming:
		return

	# Pull gesture tether in world space
	var tether_color: Color = Color(0.95, 0.35, 0.35, 0.55) if _is_canceled else Color(0.45, 0.90, 1.0, 0.55)
	draw_circle(_start_world_pos, 18.0, Color(tether_color.r, tether_color.g, tether_color.b, 0.14))
	draw_arc(_start_world_pos, 18.0, 0.0, TAU, 24, tether_color, 2.0)
	draw_line(_start_world_pos, _current_world_pos, tether_color, 2.5)
	draw_circle(_current_world_pos, 9.0, tether_color)

	if _is_canceled:
		return

	# Semi-transparent direction cone near muzzle (GDD 1.4)
	var cone_len: float = lerpf(48.0, 108.0, _pull_ratio)
	var perp: Vector2 = Vector2(-_aim_dir.y, _aim_dir.x)
	var cone_pts: PackedVector2Array = PackedVector2Array([
		_muzzle_pos,
		_muzzle_pos + _aim_dir * cone_len + perp * 16.0,
		_muzzle_pos + _aim_dir * cone_len - perp * 16.0,
	])
	draw_colored_polygon(cone_pts, Color(0.30, 0.88, 1.0, 0.22))

	# Short 8-10 dot ballistic hint arc (does not reveal landing point on long shots)
	var total: int = _arc_points.size()
	for i: int in range(total):
		var pt: Vector2 = _arc_points[i]
		var fade: float = 1.0 - (float(i) / float(maxi(total, 1))) * 0.72
		var dot_radius: float = lerpf(6.0, 3.0, float(i) / float(maxi(total - 1, 1)))
		draw_circle(pt, dot_radius + 1.5, Color(0.05, 0.10, 0.18, fade * 0.5))
		draw_circle(pt, dot_radius, Color(0.95, 0.98, 1.0, fade))
