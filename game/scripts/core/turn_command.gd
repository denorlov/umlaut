class_name TurnCommand
extends RefCounted

## Unified turn action payload returned by LocalPlayerActor, AIActor, and future NetworkPvPActor.

var formation_id: StringName = &""
var launch_angle_deg: float = 45.0
var launch_speed: float = 900.0
var is_skip: bool = false
var shop_purchases: Array[Dictionary] = []


static func create_attack(
	p_formation_id: StringName,
	p_angle_deg: float,
	p_speed: float
) -> TurnCommand:
	var cmd: TurnCommand = TurnCommand.new()
	cmd.formation_id = p_formation_id
	cmd.launch_angle_deg = p_angle_deg
	cmd.launch_speed = p_speed
	cmd.is_skip = false
	return cmd


static func create_skip() -> TurnCommand:
	var cmd: TurnCommand = TurnCommand.new()
	cmd.is_skip = true
	return cmd
