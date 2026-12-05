class_name MatchRuntimeState
extends RefCounted

## Serializable runtime snapshot of a match per TDD Section 4.5.

var round_number: int = 1
var global_turn: int = 0
var player_hearts: int = 2
var enemy_hearts: int = 2
var first_player_side: int = 0
var active_side: int = 0
var player_battle_gold: int = 0
var enemy_battle_gold: int = 0
var player_formations: Array[Dictionary] = []
var enemy_formations: Array[Dictionary] = []
