class_name YandexWebAdapter
extends PlatformAdapterBase

## Yandex Games SDK v2 bridge adapter (HTML5 Single-Threaded Web Export).


func notify_loading_ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.ysdk && window.ysdk.features && window.ysdk.features.LoadingAPI) { window.ysdk.features.LoadingAPI.ready(); }")


func notify_gameplay_start() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.ysdk && window.ysdk.features && window.ysdk.features.GameplayAPI) { window.ysdk.features.GameplayAPI.start(); }")


func notify_gameplay_stop() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.ysdk && window.ysdk.features && window.ysdk.features.GameplayAPI) { window.ysdk.features.GameplayAPI.stop(); }")


func get_language_code() -> String:
	if OS.has_feature("web"):
		var lang_val: Variant = JavaScriptBridge.eval("(window.ysdk && window.ysdk.environment && window.ysdk.environment.i18n && window.ysdk.environment.i18n.lang) ? window.ysdk.environment.i18n.lang : ''")
		if lang_val is String:
			var lang_str: String = lang_val as String
			if not lang_str.is_empty():
				return lang_str
	return OS.get_locale_language()


func save_data(key: String, json_payload: String) -> void:
	if OS.has_feature("web"):
		var escaped_key: String = key.replace("'", "\\'")
		var escaped_payload: String = json_payload.replace("\\", "\\\\").replace("'", "\\'")
		JavaScriptBridge.eval("try { localStorage.setItem('umlaut_%s', '%s'); } catch(e) {}" % [escaped_key, escaped_payload])


func load_data(key: String) -> String:
	if OS.has_feature("web"):
		var escaped_key: String = key.replace("'", "\\'")
		var res: Variant = JavaScriptBridge.eval("try { localStorage.getItem('umlaut_%s') || ''; } catch(e) { ''; }" % escaped_key)
		if res is String:
			return res as String
	return ""
