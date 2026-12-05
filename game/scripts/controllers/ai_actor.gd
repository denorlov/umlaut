class_name AIActor
extends TurnActorBase

## AI opponent actor (scaffolded for Stage 2/4 using BallisticsMath + AIDifficultyData).

@export var difficulty_data: AIDifficultyData

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func begin_turn(available_formations: Array[Formation], enemy_formations: Array[Formation]) -> void:
	super.begin_turn(available_formations, enemy_formations)
	if available_formations.is_empty() or enemy_formations.is_empty():
		_is_turn_active = false
		command_ready.emit(TurnCommand.create_skip())
		return

	var shooter: Formation = available_formations[0]
	var target: Formation = enemy_formations[0]
	var profile: ProjectileProfile = shooter.unit_data.projectile_profile
	var gravity: float = BallisticsMath.compute_effective_gravity(profile.gravity_scale)
	var base_angle: float = clampf(42.0, profile.min_angle_deg, profile.max_angle_deg)
	var solved_speed: float = BallisticsMath.solve_launch_speed_for_angle(
		shooter.global_position,
		target.global_position,
		base_angle,
		gravity
	)
	if solved_speed < 0.0:
		solved_speed = (profile.min_launch_speed + profile.max_launch_speed) * 0.5

	var angle_noise: float = _rng.randfn(0.0, difficulty_data.angle_error_deg_stddev) if difficulty_data != null else 0.0
	var speed_noise_pct: float = _rng.randfn(0.0, difficulty_data.power_error_pct_stddev) if difficulty_data != null else 0.0

	var final_angle: float = clampf(base_angle + angle_noise, profile.min_angle_deg, profile.max_angle_deg)
	var final_speed: float = clampf(solved_speed * (1.0 + speed_noise_pct), profile.min_launch_speed, profile.max_launch_speed)

	_is_turn_active = false
	command_ready.emit(TurnCommand.create_attack(shooter.formation_id, final_angle, final_speed))
