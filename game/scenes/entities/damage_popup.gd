class_name DamagePopup
extends Node2D

## Pooled floating damage / crit / hit-direction popup.

signal finished(popup: DamagePopup)

@onready var label: Label = $Label

var is_active: bool = false
var _tween: Tween = null


func _ready() -> void:
	visible = false


func show_popup(world_pos: Vector2, text_value: String, color: Color, scale_boost: float = 1.0) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	global_position = world_pos
	scale = Vector2.ONE * scale_boost
	modulate = Color.WHITE
	is_active = true
	visible = true

	if label != null:
		label.text = text_value
		label.modulate = color

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, ^"position:y", position.y - 54.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.75).set_delay(0.2)
	_tween.chain().tween_callback(_on_tween_finished)


func _on_tween_finished() -> void:
	is_active = false
	visible = false
	finished.emit(self)
