class_name TestBallisticsMath
extends RefCounted

## Unit tests verifying BallisticsMath closed-form vs midpoint integration parity and solver accuracy.


static func run_all() -> Array[String]:
	var failures: Array[String] = []
	_test_step_matches_analytical(failures)
	_test_short_arc_dot_count_and_ground_clamp(failures)
	_test_solve_launch_speed_hits_target(failures)
	return failures


static func _test_step_matches_analytical(failures: Array[String]) -> void:
	var start_pos: Vector2 = Vector2(360.0, 796.0)
	var v0: Vector2 = BallisticsMath.compute_launch_velocity(1, 52.0, 1100.0)
	var gravity: float = BallisticsMath.compute_effective_gravity(1.0)
	var dt: float = 1.0 / 60.0

	var pos: Vector2 = start_pos
	var vel: Vector2 = v0
	for _tick: int in range(1, 61):
		var next_vel: Vector2 = BallisticsMath.step_velocity(vel, gravity, dt)
		pos = BallisticsMath.step_position(pos, vel, next_vel, dt)
		vel = next_vel

	var expected_pos: Vector2 = BallisticsMath.compute_position_at(start_pos, v0, gravity, 1.0)
	if pos.distance_to(expected_pos) > 0.05:
		failures.append("step_position drifted from analytical parabola: %s vs %s" % [str(pos), str(expected_pos)])


static func _test_short_arc_dot_count_and_ground_clamp(failures: Array[String]) -> void:
	var start_pos: Vector2 = Vector2(360.0, 796.0)
	var v0: Vector2 = BallisticsMath.compute_launch_velocity(1, 60.0, 1000.0)
	var gravity: float = BallisticsMath.compute_effective_gravity(1.0)
	var pts: PackedVector2Array = BallisticsMath.sample_short_arc(start_pos, v0, gravity, 0.55, 9, 820.0)
	if pts.size() != 9:
		failures.append("Expected 9 preview dots for high arc, got %d" % pts.size())
	for i: int in range(pts.size()):
		if pts[i].y >= 820.0:
			failures.append("Preview dot %d below ground_y: %f" % [i, pts[i].y])


static func _test_solve_launch_speed_hits_target(failures: Array[String]) -> void:
	var start_pos: Vector2 = Vector2(360.0, 800.0)
	var target_pos: Vector2 = Vector2(1460.0, 800.0)
	var angle_deg: float = 45.0
	var gravity: float = BallisticsMath.compute_effective_gravity(1.0)
	var solved_speed: float = BallisticsMath.solve_launch_speed_for_angle(start_pos, target_pos, angle_deg, gravity)
	if solved_speed <= 0.0:
		failures.append("Solver returned invalid speed %f" % solved_speed)
		return

	var v0: Vector2 = BallisticsMath.compute_launch_velocity(1, angle_deg, solved_speed)
	var flight_time: float = absf(target_pos.x - start_pos.x) / v0.x
	var landed: Vector2 = BallisticsMath.compute_position_at(start_pos, v0, gravity, flight_time)
	if landed.distance_to(target_pos) > 1.0:
		failures.append("Solved trajectory missed target: %s vs %s" % [str(landed), str(target_pos)])
