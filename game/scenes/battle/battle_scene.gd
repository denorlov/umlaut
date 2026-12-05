class_name BattleScene
extends Node

## Root battle scene orchestrating Stage 1 Slingshot Sandbox and future full match FSM (TDD 5.1).

const UNIT_ARCHER: UnitData = preload("res://data/units/archer.tres")
const UNIT_DWARF: UnitData = preload("res://data/units/dwarf.tres")
const UNIT_TROLL: UnitData = preload("res://data/units/troll.tres")

@onready var fsm: MatchStateMachine = $MatchStateMachine
@onready var player_actor: LocalPlayerActor = $PlayerActor
@onready var enemy_actor: AIActor = $EnemyActor
@onready var world: BattlefieldWorld = $World2D
@onready var camera: BattleCamera = $BattleCamera
@onready var aim_input: AimInputController = $AimInputController
@onready var safe_area_container: MarginContainer = $UILayer/SafeAreaContainer
@onready var hud: BattleHUD = $UILayer/SafeAreaContainer/BattleHUD

var _impact_settle_timer: float = 0.0
var _last_impact_pos: Vector2 = Vector2(1460.0, GameConfig.GROUND_Y)


func _ready() -> void:
	_apply_safe_area_margins()
	PlatformService.safe_area_updated.connect(_on_safe_area_updated)

	player_actor.bind_aim_controller(aim_input)
	player_actor.command_ready.connect(_on_player_command_ready)

	aim_input.formation_selected.connect(_on_formation_selected)
	aim_input.aim_started.connect(_on_aim_started)
	aim_input.aim_updated.connect(_on_aim_updated)
	aim_input.aim_canceled.connect(_on_aim_canceled)

	world.volley_finished.connect(_on_volley_finished)
	fsm.state_changed.connect(_on_fsm_state_changed)
	camera.state_changed.connect(_on_camera_state_changed)

	hud.reset_targets_requested.connect(_on_reset_targets_requested)
	hud.sandbox_unit_selected.connect(_on_sandbox_unit_selected)

	PlatformService.notify_loading_ready()
	PlatformService.notify_gameplay_start()

	_enter_sandbox_decision()


func _process(delta: float) -> void:
	if fsm.current_state == MatchStateMachine.State.ACTION_EXECUTION:
		var active_proj: Array[Projectile] = world.get_active_projectiles()
		if not active_proj.is_empty():
			camera.follow_volley(active_proj)
	elif fsm.current_state == MatchStateMachine.State.IMPACT_SETTLE:
		_impact_settle_timer -= delta
		if _impact_settle_timer <= 0.0:
			_enter_sandbox_decision()


func _enter_sandbox_decision() -> void:
	fsm.transition_to(MatchStateMachine.State.ACTION_DECISION)
	var player_formations: Array[Formation] = _get_available_player_formations()
	var enemy_formations: Array[Formation] = world.get_enemy_formations()

	for i: int in range(player_formations.size()):
		player_formations[i].set_available_highlight(true)

	player_actor.begin_turn(player_formations, enemy_formations)

	var primary_x: float = player_formations[0].global_position.x if not player_formations.is_empty() else 360.0
	camera.set_focus_active_army(primary_x, 1)
	hud.set_aim_telemetry(false, 0.0, 0.0, false)
	hud.set_hint_text("Pull back opposite to shot direction. Return inside circle to cancel.")


func _get_available_player_formations() -> Array[Formation]:
	var available: Array[Formation] = []
	var all_player: Array[Formation] = world.get_player_formations()
	for i: int in range(all_player.size()):
		var f: Formation = all_player[i]
		if f.can_fire():
			available.append(f)
	return available


func _find_formation_by_id(formation_id: StringName) -> Formation:
	var all_player: Array[Formation] = world.get_player_formations()
	for i: int in range(all_player.size()):
		if all_player[i].formation_id == formation_id:
			return all_player[i]
	return null


func _get_farthest_enemy_x(fallback_x: float) -> float:
	var enemies: Array[Formation] = world.get_enemy_formations()
	var farthest_x: float = fallback_x + 1200.0
	for i: int in range(enemies.size()):
		if enemies[i].global_position.x > farthest_x or i == 0:
			farthest_x = enemies[i].global_position.x
	return farthest_x


func _on_formation_selected(formation: Formation) -> void:
	var all_player: Array[Formation] = world.get_player_formations()
	for i: int in range(all_player.size()):
		all_player[i].set_selected(all_player[i] == formation)


func _on_aim_started(formation: Formation, _start_screen_pos: Vector2) -> void:
	if formation == null:
		return
	var target_far_x: float = _get_farthest_enemy_x(formation.global_position.x)
	camera.set_aim_overview(formation.global_position.x, target_far_x)


func _on_aim_updated(
	formation: Formation,
	angle_deg: float,
	launch_speed: float,
	pull_ratio: float,
	start_screen_pos: Vector2,
	current_screen_pos: Vector2,
	is_canceled: bool
) -> void:
	world.aim_visuals.update_preview(
		formation,
		angle_deg,
		launch_speed,
		pull_ratio,
		start_screen_pos,
		current_screen_pos,
		is_canceled
	)
	if formation != null:
		formation.set_aim_angle_preview(angle_deg, not is_canceled)
	hud.set_aim_telemetry(true, angle_deg, pull_ratio, is_canceled)


func _on_aim_canceled(formation: Formation) -> void:
	world.aim_visuals.clear_preview()
	if formation != null:
		formation.set_aim_angle_preview(35.0, false)
		camera.set_focus_active_army(formation.global_position.x, formation.facing_x)
	hud.set_aim_telemetry(false, 0.0, 0.0, false)


func _on_player_command_ready(command: TurnCommand) -> void:
	world.aim_visuals.clear_preview()
	if command == null or command.is_skip:
		_enter_sandbox_decision()
		return

	var shooter: Formation = _find_formation_by_id(command.formation_id)
	if shooter == null:
		_enter_sandbox_decision()
		return

	shooter.set_aim_angle_preview(command.launch_angle_deg, false)
	shooter.set_available_highlight(false)
	fsm.transition_to(MatchStateMachine.State.ACTION_EXECUTION)
	hud.set_aim_telemetry(false, 0.0, 0.0, false)
	hud.set_hint_text("Volley in flight...")
	world.fire_formation_volley(shooter, command.launch_angle_deg, command.launch_speed)


func _on_volley_finished(last_impact_pos: Vector2) -> void:
	if fsm.current_state != MatchStateMachine.State.ACTION_EXECUTION:
		return
	_last_impact_pos = last_impact_pos
	fsm.transition_to(MatchStateMachine.State.IMPACT_SETTLE)
	_impact_settle_timer = 0.9
	camera.hold_impact(_last_impact_pos)
	hud.set_hint_text("Impact settled!")


func _on_reset_targets_requested() -> void:
	world.reset_enemy_targets()


func _on_sandbox_unit_selected(unit_id: StringName) -> void:
	if fsm.current_state != MatchStateMachine.State.ACTION_DECISION:
		return
	var formations: Array[Formation] = world.get_player_formations()
	if formations.is_empty():
		return
	var player_squad: Formation = formations[0]
	var chosen: UnitData = UNIT_ARCHER
	var count: int = 6
	if unit_id == &"dwarf":
		chosen = UNIT_DWARF
		count = 4
	elif unit_id == &"troll":
		chosen = UNIT_TROLL
		count = 2
	player_squad.setup(player_squad.formation_id, chosen, 0, 1, count, false)
	player_squad.set_selected(true)
	player_squad.set_available_highlight(true)


func _on_fsm_state_changed(_new_state: MatchStateMachine.State, _prev_state: MatchStateMachine.State) -> void:
	_refresh_status_hud()


func _on_camera_state_changed(_new_state: BattleCamera.CameraState) -> void:
	_refresh_status_hud()


func _refresh_status_hud() -> void:
	if hud != null:
		hud.set_status_text(fsm.get_state_name(), camera.get_state_name())


func _on_safe_area_updated(margins: Vector4i) -> void:
	_apply_margin_values(margins)


func _apply_safe_area_margins() -> void:
	_apply_margin_values(PlatformService.get_safe_area_margins())


func _apply_margin_values(margins: Vector4i) -> void:
	if safe_area_container == null:
		return
	safe_area_container.add_theme_constant_override("margin_left", margins.x)
	safe_area_container.add_theme_constant_override("margin_top", margins.y)
	safe_area_container.add_theme_constant_override("margin_right", margins.z)
	safe_area_container.add_theme_constant_override("margin_bottom", margins.w)
