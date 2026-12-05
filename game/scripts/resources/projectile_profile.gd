class_name ProjectileProfile
extends Resource

## Data-driven ballistic and payload configuration for a projectile archetype.

@export_group("Ballistics")
@export var gravity_scale: float = 1.0
@export var min_launch_speed: float = 420.0
@export var max_launch_speed: float = 1550.0
@export var min_angle_deg: float = 10.0
@export var max_angle_deg: float = 80.0

@export_group("Payload & Volley")
@export var aoe_radius_px: float = 0.0
@export var is_piercing: bool = false
@export var spawn_stagger_sec: float = 0.045

@export_group("Prototype Visuals")
@export var projectile_color: Color = Color(0.96, 0.85, 0.35, 1.0)
@export var projectile_length_px: float = 28.0
@export var projectile_radius_px: float = 5.0
