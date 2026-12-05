class_name AIDifficultyData
extends Resource

## Data-driven AI difficulty preset controlling ballistic noise, drafting, and counter-shopping.

@export var id: StringName = &""
@export var display_name: String = ""
@export var angle_error_deg_stddev: float = 6.0
@export var power_error_pct_stddev: float = 0.12
@export_range(0.0, 1.0, 0.01) var draft_strategy_weight: float = 0.5
@export_range(0.0, 1.0, 0.01) var shop_counter_accuracy: float = 0.5
