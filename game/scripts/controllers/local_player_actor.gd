class_name LocalPlayerActor
extends TurnActorBase

## Local player turn actor bridging AimInputController gestures into TurnCommand packets.

var _aim_controller: AimInputController = null


func bind_aim_controller(controller: AimInputController) -> void:
	if _aim_controller != null and _aim_controller.aim_released.is_connected(_on_aim_released):
		_aim_controller.aim_released.disconnect(_on_aim_released)
	_aim_controller = controller
	if _aim_controller != null:
		_aim_controller.aim_released.connect(_on_aim_released)


func begin_turn(available_formations: Array[Formation], enemy_formations: Array[Formation]) -> void:
	super.begin_turn(available_formations, enemy_formations)
	if _aim_controller != null:
		_aim_controller.set_input_enabled(true, available_formations)


func cancel_turn() -> void:
	super.cancel_turn()
	if _aim_controller != null:
		_aim_controller.set_input_enabled(false, [])


func _on_aim_released(formation: Formation, angle_deg: float, launch_speed: float) -> void:
	if not _is_turn_active or formation == null:
		return
	_is_turn_active = false
	if _aim_controller != null:
		_aim_controller.set_input_enabled(false, [])
	command_ready.emit(TurnCommand.create_attack(formation.formation_id, angle_deg, launch_speed))
