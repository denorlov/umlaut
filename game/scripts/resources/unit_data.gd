class_name UnitData
extends Resource

## Data-driven unit definition editable in the Godot Inspector.

enum UnitRole {
	RANGED,
	MELEE,
	SPECIAL_TELEPORT,
}

@export_group("Identity")
@export var id: StringName = &""
@export var display_name: String = ""
@export var role: UnitRole = UnitRole.RANGED
@export var formation_column_priority: int = 0

@export_group("Combat Stats")
@export var base_hp: float = 100.0
@export var base_damage: float = 25.0
@export_range(0.0, 1.0, 0.01) var crit_chance: float = 0.03
@export var crit_multiplier: float = 2.0

@export_group("Squad & Action")
## Soldier counts added on draft for [Uncommon, Rare, Epic].
@export var unit_counts_by_rarity: Vector3i = Vector3i(3, 6, 9)
@export var cooldown_turns: int = 1
@export var move_distance_px: float = 0.0
@export var accuracy_spread_deg: float = 2.0

@export_group("References")
@export var projectile_profile: ProjectileProfile
@export var passive_id: StringName = &""
@export var ultimate_data: Resource

@export_group("Prototype Visuals")
@export var unit_color: Color = Color(0.24, 0.56, 0.96, 1.0)
@export var soldier_radius_px: float = 14.0
@export var soldier_height_px: float = 38.0


func get_scaled_hp(level: int = 1) -> float:
	var clamped_level: int = maxi(level, 1)
	return base_hp * (1.0 + 0.10 * float(clamped_level - 1))


func get_scaled_damage(level: int = 1) -> float:
	var clamped_level: int = maxi(level, 1)
	return base_damage * (1.0 + 0.10 * float(clamped_level - 1))


func get_count_for_rarity_index(rarity_index: int) -> int:
	match rarity_index:
		0:
			return unit_counts_by_rarity.x
		1:
			return unit_counts_by_rarity.y
		2:
			return unit_counts_by_rarity.z
		_:
			return unit_counts_by_rarity.x
