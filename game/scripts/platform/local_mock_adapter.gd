class_name LocalMockAdapter
extends PlatformAdapterBase

## Desktop/editor local adapter storing saves in user://save_<key>.json.


func save_data(key: String, json_payload: String) -> void:
	var path: String = "user://save_%s.json" % key
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(json_payload)
		file.close()


func load_data(key: String) -> String:
	var path: String = "user://save_%s.json" % key
	if not FileAccess.file_exists(path):
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var content: String = file.get_as_text()
	file.close()
	return content
