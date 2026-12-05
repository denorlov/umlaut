extends SceneTree

## Headless unit test runner: godot --headless --path game -s res://tests/test_runner.gd


func _initialize() -> void:
	var failures: Array[String] = []
	failures.append_array(TestBallisticsMath.run_all())
	failures.append_array(TestDamageResolver.run_all())

	if failures.is_empty():
		print("[PASS] All Umlaut core unit tests passed.")
		quit(0)
	else:
		for i: int in range(failures.size()):
			push_error("[FAIL] " + failures[i])
		quit(1)
