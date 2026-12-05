class_name TurnActorBase
extends Node

## Abstract actor interface returning a unified TurnCommand for Player, AI, or future Network PvP.

signal command_ready(command: TurnCommand)

var actor_side: int = 0
var _is_turn_active: bool = false


func begin_turn(_available_formations: Array[Formation], _enemy_formations: Array[Formation]) -> void:
	_is_turn_active = true


func cancel_turn() -> void:
	_is_turn_active = false


func is_turn_active() -> bool:
	return _is_turn_active
