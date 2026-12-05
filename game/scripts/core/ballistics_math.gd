class_name BallisticsMath
extends RefCounted

## Single source of truth for 2D parabolic ballistics used by aim preview, projectile physics, and AI solver.

const DEFAULT_GRAVITY_PX: float = 980.0


static func compute_effective_gravity(gravity_scale: float, base_gravity: float = DEFAULT_GRAVITY_PX) -> float:
	return base_gravity * gravity_scale


static func compute_launch_velocity(facing_x: int, angle_deg: float, launch_speed: float) -> Vector2:
	var dir_x: float = 1.0 if facing_x >= 0 else -1.0
	var rad: float = deg_to_rad(angle_deg)
	return Vector2(dir_x * launch_speed * cos(rad), -launch_speed * sin(rad))


static func compute_position_at(
	start_pos: Vector2,
	initial_velocity: Vector2,
	effective_gravity: float,
	time_sec: float
) -> Vector2:
	return Vector2(
		start_pos.x + initial_velocity.x * time_sec,
		start_pos.y + initial_velocity.y * time_sec + 0.5 * effective_gravity * time_sec * time_sec
	)


static func compute_velocity_at(
	initial_velocity: Vector2,
	effective_gravity: float,
	time_sec: float
) -> Vector2:
	return Vector2(
		initial_velocity.x,
		initial_velocity.y + effective_gravity * time_sec
	)


static func step_velocity(vel: Vector2, effective_gravity: float, dt: float) -> Vector2:
	return Vector2(vel.x, vel.y + effective_gravity * dt)


static func step_position(pos: Vector2, prev_vel: Vector2, next_vel: Vector2, dt: float) -> Vector2:
	return pos + (prev_vel + next_vel) * (0.5 * dt)


static func sample_short_arc(
	start_pos: Vector2,
	initial_velocity: Vector2,
	effective_gravity: float,
	preview_duration_sec: float = 0.55,
	point_count: int = 9,
	ground_y: float = 820.0
) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if point_count <= 0 or preview_duration_sec <= 0.0:
		return points

	var dt_step: float = preview_duration_sec / float(point_count)
	for i: int in range(1, point_count + 1):
		var t: float = dt_step * float(i)
		var pos: Vector2 = compute_position_at(start_pos, initial_velocity, effective_gravity, t)
		if pos.y >= ground_y:
			break
		points.append(pos)
	return points


static func solve_launch_speed_for_angle(
	start_pos: Vector2,
	target_pos: Vector2,
	angle_deg: float,
	effective_gravity: float
) -> float:
	var dx: float = absf(target_pos.x - start_pos.x)
	if dx < 1.0 or effective_gravity <= 0.0:
		return -1.0

	var dy: float = target_pos.y - start_pos.y
	var rad: float = deg_to_rad(angle_deg)
	var cos_a: float = cos(rad)
	if absf(cos_a) < 0.001:
		return -1.0

	var drop_term: float = dy + dx * tan(rad)
	if drop_term <= 0.001:
		return -1.0

	var speed_sq: float = (effective_gravity * dx * dx) / (2.0 * cos_a * cos_a * drop_term)
	if speed_sq <= 0.0:
		return -1.0
	return sqrt(speed_sq)
