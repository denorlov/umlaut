class_name TestDamageResolver
extends RefCounted

## Unit tests verifying directional hit classification and shield/armor mitigation rules.


static func run_all() -> Array[String]:
	var failures: Array[String] = []
	_test_hit_direction_classification(failures)
	_test_overhead_shield_blocks_top_but_not_front(failures)
	_test_rear_attack_bypasses_shields(failures)
	return failures


static func _test_hit_direction_classification(failures: Array[String]) -> void:
	# Defender facing left (-1), incoming projectile moving right (+vx) and steep downward (+vy)
	var steep_arrow_vel: Vector2 = Vector2(280.0, 520.0)
	var top_hit: DamageResolver.HitDirection = DamageResolver.classify_hit_direction(steep_arrow_vel, -1, 38.0)
	if top_hit != DamageResolver.HitDirection.HIT_TOP:
		failures.append("Expected HIT_TOP for steep downward arrow, got %d" % int(top_hit))

	var flat_musket_vel: Vector2 = Vector2(1400.0, 120.0)
	var front_hit: DamageResolver.HitDirection = DamageResolver.classify_hit_direction(flat_musket_vel, -1, 38.0)
	if front_hit != DamageResolver.HitDirection.HIT_FRONT:
		failures.append("Expected HIT_FRONT for flat musket shot, got %d" % int(front_hit))

	var rear_vel: Vector2 = Vector2(-300.0, 80.0)
	var rear_hit: DamageResolver.HitDirection = DamageResolver.classify_hit_direction(rear_vel, -1, 38.0)
	if rear_hit != DamageResolver.HitDirection.HIT_REAR:
		failures.append("Expected HIT_REAR when projectile moves same direction as defender facing, got %d" % int(rear_hit))


static func _test_overhead_shield_blocks_top_but_not_front(failures: Array[String]) -> void:
	var overhead: EquipmentData = load("res://data/equipment/overhead_shield.tres") as EquipmentData
	if overhead == null:
		failures.append("Failed to load overhead_shield.tres")
		return

	var top_res: DamageResolver.DamageResult = DamageResolver.resolve_damage(
		100.0, false, 2.0, DamageResolver.HitDirection.HIT_TOP, null, overhead, overhead.shield_durability_hp
	)
	if not top_res.was_blocked_by_shield or top_res.final_damage >= 50.0:
		failures.append("Overhead shield failed to mitigate HIT_TOP: dmg=%f" % top_res.final_damage)

	var front_res: DamageResolver.DamageResult = DamageResolver.resolve_damage(
		100.0, false, 2.0, DamageResolver.HitDirection.HIT_FRONT, null, overhead, overhead.shield_durability_hp
	)
	if front_res.was_blocked_by_shield or absf(front_res.final_damage - 100.0) > 0.01:
		failures.append("Overhead shield should NOT block HIT_FRONT: dmg=%f" % front_res.final_damage)


static func _test_rear_attack_bypasses_shields(failures: Array[String]) -> void:
	var metal_shield: EquipmentData = load("res://data/equipment/metal_shield.tres") as EquipmentData
	var armor: EquipmentData = load("res://data/equipment/armor.tres") as EquipmentData
	if metal_shield == null or armor == null:
		failures.append("Failed to load equipment .tres resources")
		return

	var res: DamageResolver.DamageResult = DamageResolver.resolve_damage(
		100.0, false, 2.0, DamageResolver.HitDirection.HIT_REAR, armor, metal_shield, metal_shield.shield_durability_hp
	)
	if res.was_blocked_by_shield:
		failures.append("Metal shield should NOT block HIT_REAR")
	if absf(res.final_damage - 75.0) > 0.01:
		failures.append("Armor should reduce HIT_REAR by 25%% to 75.0, got %f" % res.final_damage)
