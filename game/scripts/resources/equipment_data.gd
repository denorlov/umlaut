class_name EquipmentData
extends Resource

## Data-driven tactical equipment item purchased in the inter-round shop.

enum EquipmentSlot {
	ARMOR,
	SHIELD,
}

enum HitDirectionMask {
	NONE = 0,
	FRONT = 1,
	TOP = 2,
	REAR = 4,
	ALL = 7,
}

@export_group("Identity")
@export var id: StringName = &""
@export var display_name: String = ""
@export var cost_battle_gold: int = 20
@export var slot_type: EquipmentSlot = EquipmentSlot.SHIELD

@export_group("Directional Defense")
@export_flags("FRONT:1", "TOP:2", "REAR:4") var protected_directions: int = HitDirectionMask.FRONT
@export_range(0.0, 1.0, 0.01) var damage_reduction_pct: float = 0.5
@export var shield_durability_hp: float = 120.0
@export var aoe_damage_multiplier: float = 1.0

@export_group("Visuals")
@export var visual_overlay_texture: Texture2D
@export var overlay_tint: Color = Color(0.75, 0.80, 0.90, 1.0)
