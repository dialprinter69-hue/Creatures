extends RefCounted

## Pure battle math. The UI and the smoke test both call these.


static func xp_for_level(level: int) -> int:
	return level * level * level


static func hp(base: int, level: int) -> int:
	return int((2.0 * float(base) * float(level)) / 100.0) + level + 10


static func stat(base: int, level: int) -> int:
	return int((2.0 * float(base) * float(level)) / 100.0) + 5


static func stage_mult(stage: int) -> float:
	stage = clampi(stage, -6, 6)
	if stage >= 0:
		return (2.0 + float(stage)) / 2.0
	return 2.0 / (2.0 - float(stage))


static func effectiveness(attacking: String, defending: Array, chart: Dictionary) -> float:
	var row: Dictionary = chart.get(attacking, {})
	var strong: Array = row.get("strong", [])
	var resist: Array = row.get("resist", [])
	var immune: Array = row.get("immune", [])
	var mult := 1.0
	for defender in defending:
		var name := str(defender)
		if immune.has(name):
			return 0.0
		if strong.has(name):
			mult *= 2.0
		elif resist.has(name):
			mult *= 0.5
	return mult


static func damage(level: int, power: int, atk: int, defense: int, stab: float, eff: float, roll: float, crit: bool) -> int:
	if power <= 0 or eff <= 0.0:
		return 0
	var base := int((((2.0 * float(level) / 5.0) + 2.0) * float(power) * float(atk) / float(maxi(1, defense))) / 50.0) + 2
	var crit_m := 1.5 if crit else 1.0
	return maxi(1, int(floor(float(base) * stab * eff * roll * crit_m)))


## Overall capture chance. Lower remaining HP and a higher catch rate both help.
static func catch_probability(catch_rate: int, hp_now: int, hp_max: int) -> float:
	var max_hp := maxi(1, hp_max)
	var a := (3.0 * float(max_hp) - 2.0 * float(clampi(hp_now, 0, max_hp))) * float(catch_rate) / (3.0 * float(max_hp))
	a = clampf(a, 1.0, 255.0)
	return clampf(pow(a / 255.0, 0.55), 0.02, 0.95)


static func run_success(player_spe: int, enemy_spe: int, attempts: int) -> bool:
	var odds := int(float(player_spe) * 128.0 / float(maxi(1, enemy_spe))) + 30 * attempts
	if odds >= 256:
		return true
	return randi() % 256 < odds


static func xp_gain(yield_base: int, enemy_level: int, multiplier: int) -> int:
	var raw := int(float(yield_base) * float(enemy_level) / 7.0)
	return maxi(1, raw * maxi(1, multiplier))
