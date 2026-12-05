class_name BattleHUD
extends Control

## Minimal HUD for Stage 1 Slingshot Sandbox (status telemetry, unit preset switch, and target reset).

signal reset_targets_requested()
signal sandbox_unit_selected(unit_id: StringName)

@onready var status_label: Label = $TopBar/CenterPanel/VBox/StatusLabel
@onready var telemetry_label: Label = $TopBar/CenterPanel/VBox/TelemetryLabel
@onready var hint_label: Label = $BottomBar/HintPanel/HintLabel
@onready var archer_button: Button = $TopBar/LeftPanel/UnitButtons/ArcherButton
@onready var dwarf_button: Button = $TopBar/LeftPanel/UnitButtons/DwarfButton
@onready var troll_button: Button = $TopBar/LeftPanel/UnitButtons/TrollButton
@onready var reset_button: Button = $TopBar/RightPanel/ResetButton


func _ready() -> void:
	if archer_button != null:
		archer_button.pressed.connect(func() -> void: sandbox_unit_selected.emit(&"archer"))
	if dwarf_button != null:
		dwarf_button.pressed.connect(func() -> void: sandbox_unit_selected.emit(&"dwarf"))
	if troll_button != null:
		troll_button.pressed.connect(func() -> void: sandbox_unit_selected.emit(&"troll"))
	if reset_button != null:
		reset_button.pressed.connect(func() -> void: reset_targets_requested.emit())


func set_status_text(fsm_state: String, camera_state: String) -> void:
	if status_label != null:
		status_label.text = "%s  |  Cam: %s" % [fsm_state, camera_state]


func set_aim_telemetry(active: bool, angle_deg: float, pull_ratio: float, is_canceled: bool) -> void:
	if telemetry_label == null:
		return
	if not active:
		telemetry_label.text = "Drag back anywhere to aim & shoot"
		telemetry_label.modulate = Color(0.85, 0.92, 1.0, 0.9)
		return
	if is_canceled:
		telemetry_label.text = "Release in deadzone to CANCEL"
		telemetry_label.modulate = Color(1.0, 0.55, 0.55, 1.0)
	else:
		telemetry_label.text = "Angle: %d°   |   Power: %d%%" % [int(round(angle_deg)), int(round(pull_ratio * 100.0))]
		telemetry_label.modulate = Color(0.45, 0.95, 1.0, 1.0)


func set_hint_text(text_value: String) -> void:
	if hint_label != null:
		hint_label.text = text_value
