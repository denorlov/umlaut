class_name MatchStateMachine
extends Node

## Finite State Machine orchestrating the match flow per TDD Section 5.2 (supports Stage 1 sandbox loop).

enum State {
	MATCH_INIT,
	ROUND_DRAFT,
	INTER_ROUND_SHOP,
	ARMY_DEPLOY_AND_PASSIVES,
	TURN_START,
	MELEE_AUTO_PHASE,
	CHECK_RANGED_ACTIONS,
	RESTING_AUTO_SKIP,
	ACTION_DECISION,
	ACTION_EXECUTION,
	IMPACT_SETTLE,
	TURN_END,
	ROUND_END,
	MATCH_OVER,
}

signal state_changed(new_state: State, prev_state: State)

@export var sandbox_mode: bool = true

var current_state: State = State.MATCH_INIT
var runtime_state: MatchRuntimeState = MatchRuntimeState.new()


func transition_to(next_state: State) -> void:
	if current_state == next_state:
		return
	var prev_state: State = current_state
	current_state = next_state
	state_changed.emit(current_state, prev_state)


func get_state_name(state: State = current_state) -> String:
	var names: PackedStringArray = PackedStringArray([
		"MATCH_INIT",
		"ROUND_DRAFT",
		"INTER_ROUND_SHOP",
		"ARMY_DEPLOY_AND_PASSIVES",
		"TURN_START",
		"MELEE_AUTO_PHASE",
		"CHECK_RANGED_ACTIONS",
		"RESTING_AUTO_SKIP",
		"ACTION_DECISION",
		"ACTION_EXECUTION",
		"IMPACT_SETTLE",
		"TURN_END",
		"ROUND_END",
		"MATCH_OVER",
	])
	var idx: int = int(state)
	if idx >= 0 and idx < names.size():
		return names[idx]
	return "UNKNOWN"
