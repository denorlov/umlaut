extends Node

## Audio manager autoload handling user/system mute states and Web Audio unlock readiness.

var _user_muted: bool = false
var _system_muted: bool = false
var _web_audio_unlocked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_master_mute()


func _input(event: InputEvent) -> void:
	if _web_audio_unlocked:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_web_audio_unlocked = true


func set_user_muted(muted: bool) -> void:
	_user_muted = muted
	_apply_master_mute()


func is_user_muted() -> bool:
	return _user_muted


func set_system_muted(muted: bool) -> void:
	_system_muted = muted
	_apply_master_mute()


func _apply_master_mute() -> void:
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, _user_muted or _system_muted)
