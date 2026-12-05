class_name Formation
extends Node2D

## Squad container managing 2.5D soldier stacking, batched HP bar drawing, and selection highlights.

signal squad_wiped(formation: Formation)
signal squad_damaged(formation: Formation)

const DEFAULT_SOLDIER_SCENE: PackedScene = preload("res://scenes/entities/SoldierUnit.tscn")

@export var formation_id: StringName = &"player_archer"
@export var side: int = 0
@export var facing_x: int = 1
@export var unit_data: UnitData
@export var soldier_count: int = 6
@export var unit_level: int = 1
@export var is_sandbox_target: bool = false
@export var sandbox_respawn_delay_sec: float = 1.8

@onready var soldiers_root: Node2D = $SoldiersRoot

var armor_equipment: EquipmentData
var shield_equipment: EquipmentData
var remaining_shield_hp: float = 0.0
var resting_turns_left: int = 0

var _soldiers: Array[SoldierUnit] = []
var _is_selected: bool = false
var _is_available_highlight: bool = false
var _is_aim_preview: bool = false
var _breath_time: float = 0.0
var _respawn_pending: bool = false


func _ready() -> void:
	rebuild_soldiers(soldier_count)


func _process(delta: float) -> void:
	_breath_time += delta
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null and soldier.is_alive:
			var phase_offset: float = sin(_breath_time * 3.1 + float(i) * 0.65) * 1.1
			soldier.set_breath_offset(phase_offset)
	if _is_selected or _is_available_highlight or _has_damaged_soldier():
		queue_redraw()


func setup(
	p_id: StringName,
	p_unit_data: UnitData,
	p_side: int,
	p_facing_x: int,
	p_count: int,
	p_sandbox_target: bool = false
) -> void:
	formation_id = p_id
	unit_data = p_unit_data
	side = p_side
	facing_x = 1 if p_facing_x >= 0 else -1
	soldier_count = maxi(p_count, 1)
	is_sandbox_target = p_sandbox_target
	if is_node_ready():
		rebuild_soldiers(soldier_count)


func rebuild_soldiers(count: int) -> void:
	soldier_count = maxi(count, 1)
	if soldiers_root == null:
		return

	for child: Node in soldiers_root.get_children():
		child.queue_free()
	_soldiers.clear()
	_respawn_pending = false

	var rows: int = mini(3, soldier_count)
	var cols: int = int(ceil(float(soldier_count) / float(rows)))
	var spacing_x: float = 36.0 if unit_data == null or unit_data.soldier_radius_px < 18.0 else 50.0
	var spacing_y: float = 18.0

	for i: int in range(soldier_count):
		var soldier: SoldierUnit = DEFAULT_SOLDIER_SCENE.instantiate() as SoldierUnit
		soldiers_root.add_child(soldier)
		soldier.setup(unit_data, side, facing_x, unit_level)
		soldier.died.connect(_on_soldier_died)

		var row: int = i % rows
		var col: int = i / rows
		var centered_col: float = float(col) - float(cols - 1) * 0.5
		var centered_row: float = float(row) - float(rows - 1) * 0.5
		var stagger_x: float = centered_row * 10.0 * float(facing_x)
		var local_pos: Vector2 = Vector2(
			centered_col * spacing_x + stagger_x,
			centered_row * spacing_y
		)
		soldier.position = local_pos
		soldier.z_index = int(local_pos.y)
		_soldiers.append(soldier)

	queue_redraw()


func respawn_all() -> void:
	_respawn_pending = false
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null:
			soldier.respawn()
	if shield_equipment != null:
		remaining_shield_hp = shield_equipment.shield_durability_hp
	queue_redraw()


func get_alive_soldiers() -> Array[SoldierUnit]:
	var alive: Array[SoldierUnit] = []
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null and soldier.is_alive:
			alive.append(soldier)
	return alive


func get_alive_count() -> int:
	var count: int = 0
	for i: int in range(_soldiers.size()):
		if _soldiers[i] != null and _soldiers[i].is_alive:
			count += 1
	return count


func get_total_hp_ratio() -> float:
	var current_sum: float = 0.0
	var max_sum: float = 0.0
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null:
			max_sum += soldier.max_hp
			if soldier.is_alive:
				current_sum += soldier.current_hp
	if max_sum <= 0.0:
		return 0.0
	return current_sum / max_sum


func can_fire() -> bool:
	if unit_data == null:
		return false
	if unit_data.role == UnitData.UnitRole.MELEE:
		return false
	return resting_turns_left <= 0 and get_alive_count() > 0


func get_muzzle_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null and soldier.is_alive:
			positions.append(soldier.get_muzzle_world_pos())
	return positions


func get_primary_muzzle_world_pos() -> Vector2:
	var alive: Array[SoldierUnit] = get_alive_soldiers()
	if not alive.is_empty():
		return alive[0].get_muzzle_world_pos()
	return global_position + Vector2(float(facing_x) * 20.0, -24.0)


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if not selected:
		set_aim_angle_preview(35.0, false)
	queue_redraw()


func set_available_highlight(highlighted: bool) -> void:
	_is_available_highlight = highlighted
	queue_redraw()


func set_aim_angle_preview(angle_deg: float, active: bool) -> void:
	_is_aim_preview = active
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null and soldier.is_alive:
			soldier.set_aim_preview(active, angle_deg)


func apply_hit_to_soldier(
	soldier: SoldierUnit,
	raw_damage: float,
	is_crit: bool,
	crit_multiplier: float,
	hit_direction: DamageResolver.HitDirection
) -> DamageResolver.DamageResult:
	var result: DamageResolver.DamageResult = DamageResolver.resolve_damage(
		raw_damage,
		is_crit,
		crit_multiplier,
		hit_direction,
		armor_equipment,
		shield_equipment,
		remaining_shield_hp
	)
	if result.was_blocked_by_shield:
		remaining_shield_hp = maxf(remaining_shield_hp - result.blocked_damage, 0.0)
	if soldier != null and soldier.is_alive:
		soldier.apply_damage(result.final_damage)
	squad_damaged.emit(self)
	queue_redraw()
	return result


func _has_damaged_soldier() -> bool:
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier != null and soldier.is_alive and soldier.current_hp < soldier.max_hp:
			return true
	return false


func _on_soldier_died(_soldier: SoldierUnit) -> void:
	queue_redraw()
	if get_alive_count() <= 0:
		squad_wiped.emit(self)
		if is_sandbox_target and not _respawn_pending:
			_respawn_pending = true
			get_tree().create_timer(sandbox_respawn_delay_sec).timeout.connect(_on_sandbox_respawn_timeout)


func _on_sandbox_respawn_timeout() -> void:
	if is_inside_tree() and is_sandbox_target:
		respawn_all()


func _draw() -> void:
	# Ground selection ring (cyan outline per GDD 1.4)
	if _is_selected or _is_available_highlight:
		var ring_alpha: float = 0.88 if _is_selected else 0.42
		var ring_color: Color = Color(0.22, 0.86, 1.0, ring_alpha)
		var fill_color: Color = Color(0.22, 0.86, 1.0, 0.16 if _is_selected else 0.07)
		draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 88.0, fill_color)
		draw_arc(Vector2.ZERO, 88.0, 0.0, TAU, 36, ring_color, 3.5 if _is_selected else 2.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Floating downward pointer arrow above squad
		if _is_selected and not _is_aim_preview:
			var arrow_bob: float = sin(_breath_time * 4.5) * 4.0
			var tip_y: float = -74.0 + arrow_bob
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(0.0, tip_y),
				Vector2(-10.0, tip_y - 14.0),
				Vector2(10.0, tip_y - 14.0),
			])
			draw_colored_polygon(pts, Color(0.22, 0.86, 1.0, 0.95))

	# Batched mini HP bars for wounded alive soldiers (TDD 7.3)
	for i: int in range(_soldiers.size()):
		var soldier: SoldierUnit = _soldiers[i]
		if soldier == null or not soldier.is_alive:
			continue
		if soldier.current_hp >= soldier.max_hp and not is_sandbox_target:
			continue

		var ratio: float = clampf(soldier.current_hp / maxf(soldier.max_hp, 1.0), 0.0, 1.0)
		var h: float = unit_data.soldier_height_px if unit_data != null else 38.0
		var bar_pos: Vector2 = soldier.position + Vector2(-14.0, -h - 16.0)
		var bar_size: Vector2 = Vector2(28.0, 4.5)
		draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), bar_size + Vector2(2.0, 2.0)), Color(0.08, 0.09, 0.12, 0.85), true)
		var fill_color: Color = Color(0.28, 0.9, 0.42, 1.0) if side == 0 else Color(0.95, 0.34, 0.30, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_size.x * ratio, bar_size.y)), fill_color, true)
