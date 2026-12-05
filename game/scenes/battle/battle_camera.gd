class_name BattleCamera
extends Camera2D

## 5-state tactical camera controller with exponential smoothing per TDD Section 7.2.

enum CameraState {
	DRAFT_SPLIT,
	FOCUS_ACTIVE_ARMY,
	AIM_OVERVIEW,
	FOLLOW_VOLLEY,
	HOLD_IMPACT,
}

signal state_changed(new_state: CameraState)

@export var position_smooth_speed: float = 6.5
@export var zoom_smooth_speed: float = 5.5

var current_state: CameraState = CameraState.FOCUS_ACTIVE_ARMY

var _target_position: Vector2 = Vector2(760.0, GameConfig.GROUND_Y - 230.0)
var _target_zoom: float = 1.0
var _focus_army_x: float = 360.0
var _overview_min_x: float = 360.0
var _overview_max_x: float = 1920.0


func _ready() -> void:
	position = _target_position
	zoom = Vector2.ONE * _target_zoom
	make_current()


func _process(delta: float) -> void:
	var pos_t: float = 1.0 - exp(-position_smooth_speed * delta)
	var zoom_t: float = 1.0 - exp(-zoom_smooth_speed * delta)
	position = position.lerp(_target_position, pos_t)
	var next_zoom_scalar: float = lerpf(zoom.x, _target_zoom, zoom_t)
	zoom = Vector2(next_zoom_scalar, next_zoom_scalar)


func set_draft_split(center_x: float) -> void:
	_set_state(CameraState.DRAFT_SPLIT)
	_target_zoom = 0.85
	_target_position = Vector2(center_x, GameConfig.GROUND_Y - 240.0)


func set_focus_active_army(army_x: float, facing_x: int = 1) -> void:
	_set_state(CameraState.FOCUS_ACTIVE_ARMY)
	_focus_army_x = army_x
	_target_zoom = 1.0
	_target_position = Vector2(army_x + float(facing_x) * 340.0, GameConfig.GROUND_Y - 220.0)


func set_aim_overview(shooter_x: float, target_far_x: float) -> void:
	_set_state(CameraState.AIM_OVERVIEW)
	_overview_min_x = minf(shooter_x, target_far_x)
	_overview_max_x = maxf(shooter_x, target_far_x)
	var span_x: float = maxf(_overview_max_x - _overview_min_x, 900.0) + 520.0
	var fit_zoom: float = GameConfig.BASE_VIEWPORT_WIDTH / span_x
	_target_zoom = clampf(fit_zoom, 0.62, 0.72)
	_target_position = Vector2((_overview_min_x + _overview_max_x) * 0.5, GameConfig.GROUND_Y - 280.0)


func follow_volley(projectiles: Array[Projectile]) -> void:
	if projectiles.is_empty():
		return
	_set_state(CameraState.FOLLOW_VOLLEY)

	var sum_pos: Vector2 = Vector2.ZERO
	var count: int = 0
	var highest_y: float = GameConfig.GROUND_Y
	for i: int in range(projectiles.size()):
		var proj: Projectile = projectiles[i]
		if proj != null and proj.is_active:
			sum_pos += proj.global_position
			highest_y = minf(highest_y, proj.global_position.y)
			count += 1

	if count == 0:
		return

	var com: Vector2 = sum_pos / float(count)
	var altitude: float = maxf(GameConfig.GROUND_Y - highest_y, 0.0)
	var alt_zoom_offset: float = clampf(altitude / 2800.0, 0.0, 0.18)
	_target_zoom = clampf(0.86 - alt_zoom_offset, 0.65, 0.90)
	_target_position = Vector2(
		clampf(com.x, GameConfig.ARENA_MIN_X + 400.0, GameConfig.ARENA_MAX_X - 400.0),
		minf(com.y, GameConfig.GROUND_Y - 250.0)
	)


func hold_impact(impact_world_pos: Vector2) -> void:
	_set_state(CameraState.HOLD_IMPACT)
	_target_zoom = 0.88
	_target_position = Vector2(
		clampf(impact_world_pos.x, GameConfig.ARENA_MIN_X + 400.0, GameConfig.ARENA_MAX_X - 400.0),
		minf(impact_world_pos.y, GameConfig.GROUND_Y - 220.0)
	)


func _set_state(new_state: CameraState) -> void:
	if current_state == new_state:
		return
	current_state = new_state
	state_changed.emit(current_state)


func get_state_name() -> String:
	match current_state:
		CameraState.DRAFT_SPLIT:
			return "DRAFT_SPLIT"
		CameraState.FOCUS_ACTIVE_ARMY:
			return "FOCUS_ACTIVE_ARMY"
		CameraState.AIM_OVERVIEW:
			return "AIM_OVERVIEW"
		CameraState.FOLLOW_VOLLEY:
			return "FOLLOW_VOLLEY"
		CameraState.HOLD_IMPACT:
			return "HOLD_IMPACT"
		_:
			return "UNKNOWN"
