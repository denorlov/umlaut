class_name PlatformAdapterBase
extends RefCounted

## Base platform abstraction interface for Desktop, Android, and Yandex Games Web.


func initialize() -> void:
	pass


func notify_loading_ready() -> void:
	pass


func notify_gameplay_start() -> void:
	pass


func notify_gameplay_stop() -> void:
	pass


func get_language_code() -> String:
	return OS.get_locale_language()


func get_safe_area_rect() -> Rect2i:
	return DisplayServer.get_display_safe_area()


func save_data(_key: String, _json_payload: String) -> void:
	pass


func load_data(_key: String) -> String:
	return ""
