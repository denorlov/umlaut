extends Node

## Platform facade autoload managing OS adapters, safe areas, and focus/ad lifecycle.

signal focus_pause_changed(is_paused: bool)
signal safe_area_updated(margins: Vector4i)

var _adapter: PlatformAdapterBase = LocalMockAdapter.new()
var _is_focus_paused: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		_adapter = YandexWebAdapter.new()
	elif OS.has_feature("android"):
		_adapter = AndroidAdapter.new()
	else:
		_adapter = LocalMockAdapter.new()

	_adapter.initialize()
	get_viewport().size_changed.connect(_on_viewport_size_changed)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_set_focus_paused(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_set_focus_paused(false)


func notify_loading_ready() -> void:
	_adapter.notify_loading_ready()


func notify_gameplay_start() -> void:
	_adapter.notify_gameplay_start()


func notify_gameplay_stop() -> void:
	_adapter.notify_gameplay_stop()


func get_language_code() -> String:
	return _adapter.get_language_code()


func get_safe_area_margins() -> Vector4i:
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	if screen_size.x <= 0 or screen_size.y <= 0:
		return Vector4i.ZERO
	var safe: Rect2i = _adapter.get_safe_area_rect()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4i.ZERO

	var left: int = maxi(safe.position.x, 0)
	var top: int = maxi(safe.position.y, 0)
	var right: int = maxi(screen_size.x - safe.end.x, 0)
	var bottom: int = maxi(screen_size.y - safe.end.y, 0)
	return Vector4i(left, top, right, bottom)


func save_data(key: String, payload: String) -> void:
	_adapter.save_data(key, payload)


func load_data(key: String) -> String:
	return _adapter.load_data(key)


func _set_focus_paused(paused: bool) -> void:
	if _is_focus_paused == paused:
		return
	_is_focus_paused = paused
	AudioManager.set_system_muted(paused)
	focus_pause_changed.emit(paused)


func _on_viewport_size_changed() -> void:
	safe_area_updated.emit(get_safe_area_margins())
