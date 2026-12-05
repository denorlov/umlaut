class_name AimInputController
extends Node

## Unified screen-space Touch + Mouse slingshot controller per TDD Section 7.1.

signal formation_selected(formation: Formation)
signal aim_started(formation: Formation, start_screen_pos: Vector2)
signal aim_updated(formation: Formation, angle_deg: float, launch_speed: float, pull_ratio: float, start_screen_pos: Vector2, current_screen_pos: Vector2, is_canceled: bool)
signal aim_released(formation: Formation, angle_deg: float, launch_speed: float)
signal aim_canceled(formation: Formation)

const EMULATED_DEVICE_ID: int = -1

@export var selection_radius_world_px: float = 135.0

var _is_enabled: bool = false
var _available_formations: Array[Formation] = []
var _selected_formation: Formation = null

var _is_aiming: bool = false
var _active_touch_index: int = -1
var _active_using_mouse: bool = false
var _pointer_start_screen: Vector2 = Vector2.ZERO
var _pointer_current_screen: Vector2 = Vector2.ZERO
var _last_angle_deg: float = 45.0
var _last_speed: float = 900.0
var _last_canceled: bool = true


func set_input_enabled(enabled: bool, available_formations: Array[Formation]) -> void:
	_is_enabled = enabled
	_available_formations = available_formations
	if not _is_enabled:
		_reset_drag_state()
		return
	if _selected_formation == null or not (_selected_formation in _available_formations):
		if not _available_formations.is_empty():
			select_formation(_available_formations[0])
		else:
			select_formation(null)


func select_formation(formation: Formation) -> void:
	if _selected_formation == formation:
		return
	_selected_formation = formation
	formation_selected.emit(_selected_formation)


func get_selected_formation() -> Formation:
	return _selected_formation


func _unhandled_input(event: InputEvent) -> void:
	if not _is_enabled:
		return

	if event is InputEventScreenTouch:
		var touch_ev: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_ev.pressed:
			if not _is_aiming and _active_touch_index == -1:
				_active_touch_index = touch_ev.index
				_active_using_mouse = false
				_handle_pointer_down(touch_ev.position)
		else:
			if _is_aiming and not _active_using_mouse and touch_ev.index == _active_touch_index:
				_handle_pointer_up(touch_ev.position)
				_active_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag_ev: InputEventScreenDrag = event as InputEventScreenDrag
		if _is_aiming and not _active_using_mouse and drag_ev.index == _active_touch_index:
			_handle_pointer_move(drag_ev.position)

	elif event is InputEventMouseButton:
		var mouse_btn: InputEventMouseButton = event as InputEventMouseButton
		if mouse_btn.device == EMULATED_DEVICE_ID:
			return
		if mouse_btn.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_btn.pressed:
			if not _is_aiming:
				_active_using_mouse = true
				_active_touch_index = -1
				_handle_pointer_down(mouse_btn.position)
		else:
			if _is_aiming and _active_using_mouse:
				_handle_pointer_up(mouse_btn.position)
				_active_using_mouse = false

	elif event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		if mouse_motion.device == EMULATED_DEVICE_ID:
			return
		if _is_aiming and _active_using_mouse:
			_handle_pointer_move(mouse_motion.position)


func _handle_pointer_down(screen_pos: Vector2) -> void:
	var tapped_formation: Formation = _find_formation_at_screen_pos(screen_pos)
	if tapped_formation != null:
		select_formation(tapped_formation)

	if _selected_formation == null or not _selected_formation.can_fire():
		return

	_is_aiming = true
	_pointer_start_screen = screen_pos
	_pointer_current_screen = screen_pos
	_recompute_slingshot()
	aim_started.emit(_selected_formation, _pointer_start_screen)
	aim_updated.emit(
		_selected_formation,
		_last_angle_deg,
		_last_speed,
		0.0,
		_pointer_start_screen,
		_pointer_current_screen,
		_last_canceled
	)


func _handle_pointer_move(screen_pos: Vector2) -> void:
	_pointer_current_screen = screen_pos
	var pull_ratio: float = _recompute_slingshot()
	aim_updated.emit(
		_selected_formation,
		_last_angle_deg,
		_last_speed,
		pull_ratio,
		_pointer_start_screen,
		_pointer_current_screen,
		_last_canceled
	)


func _handle_pointer_up(screen_pos: Vector2) -> void:
	_pointer_current_screen = screen_pos
	_recompute_slingshot()
	var fired_formation: Formation = _selected_formation
	var was_canceled: bool = _last_canceled
	var final_angle: float = _last_angle_deg
	var final_speed: float = _last_speed
	_reset_drag_state()

	if fired_formation == null:
		return

	if was_canceled:
		aim_canceled.emit(fired_formation)
	else:
		aim_released.emit(fired_formation, final_angle, final_speed)


func _recompute_slingshot() -> float:
	if _selected_formation == null or _selected_formation.unit_data == null or _selected_formation.unit_data.projectile_profile == null:
		_last_canceled = true
		return 0.0

	var profile: ProjectileProfile = _selected_formation.unit_data.projectile_profile
	var viewport_height: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var deadzone_px: float = viewport_height * GameConfig.SLINGSHOT_DEADZONE_HEIGHT_RATIO
	var max_pull_px: float = viewport_height * GameConfig.SLINGSHOT_MAX_PULL_HEIGHT_RATIO

	var pull_vector: Vector2 = _pointer_start_screen - _pointer_current_screen
	var pull_len: float = pull_vector.length()
	var facing_sign: float = 1.0 if _selected_formation.facing_x >= 0 else -1.0

	if pull_len < deadzone_px or pull_vector.x * facing_sign < -deadzone_px * 0.5:
		_last_canceled = true
		_last_angle_deg = clampf(45.0, profile.min_angle_deg, profile.max_angle_deg)
		_last_speed = profile.min_launch_speed
		return 0.0

	_last_canceled = false
	var forward_x: float = maxf(pull_vector.x * facing_sign, 1.0)
	var raw_angle_deg: float = rad_to_deg(atan2(-pull_vector.y, forward_x))
	_last_angle_deg = clampf(raw_angle_deg, profile.min_angle_deg, profile.max_angle_deg)

	var pull_ratio: float = clampf((pull_len - deadzone_px) / maxf(max_pull_px - deadzone_px, 1.0), 0.0, 1.0)
	_last_speed = lerpf(profile.min_launch_speed, profile.max_launch_speed, pull_ratio)
	return pull_ratio


func _find_formation_at_screen_pos(screen_pos: Vector2) -> Formation:
	var world_pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	var best_formation: Formation = null
	var best_dist: float = selection_radius_world_px
	for i: int in range(_available_formations.size()):
		var formation: Formation = _available_formations[i]
		if formation == null or not formation.can_fire():
			continue
		var dist: float = formation.global_position.distance_to(world_pos)
		if dist <= best_dist:
			best_dist = dist
			best_formation = formation
	return best_formation


func _reset_drag_state() -> void:
	_is_aiming = false
	_active_touch_index = -1
	_active_using_mouse = false
	_last_canceled = true
