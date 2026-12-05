class_name SoldierUnit
extends Node2D

## Individual soldier node inside a Formation.
## Per TDD Section 7.3, per-soldier _process is disabled; breathing and HP bars are batched by Formation.

signal died(soldier: SoldierUnit)

@onready var hurtbox_area: Area2D = $HurtboxArea
@onready var hurtbox_shape: CollisionShape2D = $HurtboxArea/CollisionShape2D
@onready var muzzle_anchor: Marker2D = $MuzzleAnchor
@onready var armor_anchor: Marker2D = $ArmorAnchor
@onready var shield_anchor: Marker2D = $ShieldAnchor

var unit_data: UnitData
var side: int = 0
var facing_x: int = 1
var max_hp: float = 100.0
var current_hp: float = 100.0
var is_alive: bool = true

var _aim_angle_deg: float = 35.0
var _is_aim_preview: bool = false
var _breath_offset_y: float = 0.0
var _flash_tween: Tween = null


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_apply_setup()


func setup(p_unit_data: UnitData, p_side: int, p_facing_x: int, level: int = 1) -> void:
	unit_data = p_unit_data
	side = p_side
	facing_x = 1 if p_facing_x >= 0 else -1
	max_hp = unit_data.get_scaled_hp(level) if unit_data != null else 100.0
	current_hp = max_hp
	is_alive = true
	visible = true
	modulate = Color.WHITE
	if is_node_ready():
		_apply_setup()


func respawn() -> void:
	current_hp = max_hp
	is_alive = true
	visible = true
	modulate = Color.WHITE
	if hurtbox_area != null:
		hurtbox_area.set_deferred(&"monitorable", true)
	queue_redraw()


func set_breath_offset(offset_y: float) -> void:
	if not is_alive:
		return
	_breath_offset_y = offset_y
	queue_redraw()


func set_aim_preview(active: bool, angle_deg: float) -> void:
	_is_aim_preview = active
	_aim_angle_deg = angle_deg
	queue_redraw()


func get_muzzle_world_pos() -> Vector2:
	if muzzle_anchor != null:
		return muzzle_anchor.global_position
	return global_position + Vector2(float(facing_x) * 16.0, -24.0)


func apply_damage(amount: float) -> float:
	if not is_alive or amount <= 0.0:
		return 0.0

	var actual_damage: float = minf(amount, current_hp)
	current_hp = maxf(current_hp - amount, 0.0)
	_trigger_hit_flash()

	if current_hp <= 0.0:
		is_alive = false
		if hurtbox_area != null:
			hurtbox_area.set_deferred(&"monitorable", false)
		visible = false
		died.emit(self)

	return actual_damage


func _apply_setup() -> void:
	if hurtbox_area != null:
		hurtbox_area.collision_layer = GameConfig.LAYER_PLAYER_HURTBOX_BIT if side == 0 else GameConfig.LAYER_ENEMY_HURTBOX_BIT
		hurtbox_area.collision_mask = 0
		hurtbox_area.monitoring = false
		hurtbox_area.monitorable = is_alive

	var radius: float = unit_data.soldier_radius_px if unit_data != null else 14.0
	var height: float = unit_data.soldier_height_px if unit_data != null else 38.0

	if hurtbox_shape != null:
		var capsule: CapsuleShape2D = CapsuleShape2D.new()
		capsule.radius = radius
		capsule.height = maxf(height, radius * 2.0 + 2.0)
		hurtbox_shape.shape = capsule
		hurtbox_shape.position = Vector2(0.0, -height * 0.5)

	if muzzle_anchor != null:
		muzzle_anchor.position = Vector2(float(facing_x) * (radius + 6.0), -height * 0.62)
	if armor_anchor != null:
		armor_anchor.position = Vector2(0.0, -height * 0.45)
	if shield_anchor != null:
		shield_anchor.position = Vector2(float(facing_x) * (radius * 0.7), -height * 0.52)

	queue_redraw()


func _trigger_hit_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	modulate = Color(2.2, 2.2, 2.2, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, ^"modulate", Color.WHITE, 0.14)


func _draw() -> void:
	if not is_alive:
		return

	var base_color: Color = unit_data.unit_color if unit_data != null else Color(0.24, 0.58, 0.96, 1.0)
	if side == 1:
		base_color = Color(0.88, 0.28, 0.28, 1.0) if unit_data == null else base_color.lerp(Color(0.92, 0.24, 0.24, 1.0), 0.75)

	var radius: float = unit_data.soldier_radius_px if unit_data != null else 14.0
	var height: float = unit_data.soldier_height_px if unit_data != null else 38.0
	var bob: float = _breath_offset_y
	var f_x: float = float(facing_x)

	# Ground shadow at pivot (0, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, radius * 1.05, Color(0.0, 0.0, 0.0, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Body silhouette
	var torso_rect: Rect2 = Rect2(
		Vector2(-radius * 0.68, -height * 0.72 + bob),
		Vector2(radius * 1.36, height * 0.70)
	)
	draw_rect(torso_rect, base_color, true)
	draw_rect(torso_rect, base_color.darkened(0.42), false, 1.5)

	# Head
	var head_center: Vector2 = Vector2(0.0, -height * 0.84 + bob)
	var head_radius: float = radius * 0.52
	draw_circle(head_center, head_radius, Color(0.95, 0.83, 0.72, 1.0))
	draw_arc(head_center, head_radius, 0.0, TAU, 16, base_color.darkened(0.45), 1.5)

	# Simple eye dot facing direction
	draw_circle(head_center + Vector2(f_x * head_radius * 0.42, -1.0), 1.8, Color(0.12, 0.12, 0.16, 1.0))

	# Weapon / archetype silhouette rotated by aim angle
	var pivot: Vector2 = Vector2(f_x * (radius * 0.45), -height * 0.55 + bob)
	var weapon_angle: float = deg_to_rad(-_aim_angle_deg) if _is_aim_preview else deg_to_rad(-28.0)
	if facing_x < 0:
		weapon_angle = PI - weapon_angle

	var weapon_dir: Vector2 = Vector2(cos(weapon_angle), sin(weapon_angle))
	var unit_id: StringName = unit_data.id if unit_data != null else &"archer"

	if unit_id == &"archer":
		var bow_center: Vector2 = pivot + weapon_dir * 8.0
		var bow_perp: Vector2 = Vector2(-weapon_dir.y, weapon_dir.x)
		draw_line(bow_center - bow_perp * 11.0, bow_center + weapon_dir * 5.0, Color(0.55, 0.34, 0.16, 1.0), 2.8)
		draw_line(bow_center + bow_perp * 11.0, bow_center + weapon_dir * 5.0, Color(0.55, 0.34, 0.16, 1.0), 2.8)
		draw_line(bow_center - bow_perp * 11.0, bow_center + bow_perp * 11.0, Color(0.9, 0.9, 0.9, 0.85), 1.0)
	elif unit_id == &"dwarf":
		var barrel_end: Vector2 = pivot + weapon_dir * 18.0
		draw_line(pivot - weapon_dir * 4.0, barrel_end, Color(0.28, 0.30, 0.34, 1.0), 4.0)
	elif unit_id == &"troll":
		draw_circle(pivot + weapon_dir * 10.0, 9.0, Color(0.58, 0.55, 0.52, 1.0))
	else:
		var blade_end: Vector2 = pivot + weapon_dir * 15.0
		draw_line(pivot, blade_end, Color(0.84, 0.88, 0.94, 1.0), 2.6)
