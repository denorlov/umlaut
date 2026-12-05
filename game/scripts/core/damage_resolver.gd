class_name DamageResolver
extends RefCounted

## Pure hit-direction classification and damage/shield mitigation resolver per TDD Section 6.3.

enum HitDirection {
	HIT_FRONT,
	HIT_TOP,
	HIT_REAR,
	HIT_AOE_GROUND,
}


class DamageResult extends RefCounted:
	var final_damage: float = 0.0
	var blocked_damage: float = 0.0
	var hit_direction: HitDirection = HitDirection.HIT_FRONT
	var was_blocked_by_shield: bool = false
	var shield_broken: bool = false
	var is_crit: bool = false


static func classify_hit_direction(
	impact_velocity: Vector2,
	defender_facing_x: int,
	top_angle_threshold_deg: float = 38.0,
	is_aoe_ground: bool = false,
	force_rear: bool = false
) -> HitDirection:
	if is_aoe_ground:
		return HitDirection.HIT_AOE_GROUND
	if force_rear:
		return HitDirection.HIT_REAR

	var facing_sign: float = 1.0 if defender_facing_x >= 0 else -1.0
	if absf(impact_velocity.x) > 0.01 and signf(impact_velocity.x) == facing_sign:
		return HitDirection.HIT_REAR

	if impact_velocity.y > 0.0:
		var descent_angle_deg: float = rad_to_deg(atan2(impact_velocity.y, maxf(absf(impact_velocity.x), 0.001)))
		if descent_angle_deg > top_angle_threshold_deg:
			return HitDirection.HIT_TOP

	return HitDirection.HIT_FRONT


static func direction_to_mask(hit_direction: HitDirection) -> int:
	match hit_direction:
		HitDirection.HIT_FRONT:
			return EquipmentData.HitDirectionMask.FRONT
		HitDirection.HIT_TOP:
			return EquipmentData.HitDirectionMask.TOP
		HitDirection.HIT_REAR:
			return EquipmentData.HitDirectionMask.REAR
		HitDirection.HIT_AOE_GROUND:
			return EquipmentData.HitDirectionMask.NONE
		_:
			return EquipmentData.HitDirectionMask.NONE


static func resolve_damage(
	raw_damage: float,
	is_crit: bool,
	crit_multiplier: float,
	hit_direction: HitDirection,
	armor: EquipmentData = null,
	shield: EquipmentData = null,
	remaining_shield_hp: float = 0.0
) -> DamageResult:
	var result: DamageResult = DamageResult.new()
	result.hit_direction = hit_direction
	result.is_crit = is_crit

	var working_damage: float = raw_damage * (crit_multiplier if is_crit else 1.0)
	var hit_mask: int = direction_to_mask(hit_direction)

	if shield != null and remaining_shield_hp > 0.0:
		var shield_applies: bool = false
		if hit_direction == HitDirection.HIT_AOE_GROUND:
			shield_applies = shield.aoe_damage_multiplier < 1.0
		else:
			shield_applies = (shield.protected_directions & hit_mask) != 0

		if shield_applies:
			var reduced: float = working_damage * shield.aoe_damage_multiplier if hit_direction == HitDirection.HIT_AOE_GROUND else working_damage * (1.0 - shield.damage_reduction_pct)
			var absorbed: float = maxf(working_damage - reduced, 0.0)
			if absorbed >= remaining_shield_hp:
				absorbed = remaining_shield_hp
				result.shield_broken = true
			working_damage = maxf(working_damage - absorbed, 0.0)
			result.blocked_damage += absorbed
			result.was_blocked_by_shield = absorbed > 0.0

	if armor != null:
		if hit_direction == HitDirection.HIT_AOE_GROUND:
			var aoe_reduced: float = working_damage * armor.aoe_damage_multiplier
			result.blocked_damage += maxf(working_damage - aoe_reduced, 0.0)
			working_damage = aoe_reduced
		elif (armor.protected_directions & hit_mask) != 0:
			var armor_reduced: float = working_damage * (1.0 - armor.damage_reduction_pct)
			result.blocked_damage += maxf(working_damage - armor_reduced, 0.0)
			working_damage = armor_reduced

	result.final_damage = maxf(working_damage, 0.0)
	return result
