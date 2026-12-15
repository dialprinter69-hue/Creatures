extends RefCounted

const Formulas = preload("res://scripts/battle/formulas.gd")


static func max_hp(inst: Dictionary, species: Dictionary) -> int:
	return Formulas.hp(int(species.stats.hp), int(inst.level))


static func stat_of(inst: Dictionary, species: Dictionary, key: String) -> int:
	return Formulas.stat(int(species.stats[key]), int(inst.level))


static func evolution_level(species: Dictionary, slice: Dictionary) -> int:
	var evo: Dictionary = species.get("evolution", {})
	if str(evo.get("method", "none")) != "level":
		return 0
	var level := int(evo.get("level", 0))
	var starters: Array = slice.get("starters", [])
	if starters.has(str(species.id)):
		return int(slice.get("starter_evo_level", level))
	return level


static func evolution_into(inst: Dictionary, species: Dictionary, slice: Dictionary) -> String:
	var need := evolution_level(species, slice)
	if need <= 0:
		return ""
	if int(inst.level) >= need:
		return str(species.evolution.get("into", ""))
	return ""


## Adds XP and applies every level crossed. Returns the new levels, in order.
static func grant_xp(inst: Dictionary, amount: int, species: Dictionary) -> Array:
	inst.xp = int(inst.xp) + amount
	var gained: Array = []
	while int(inst.level) < 100 and int(inst.xp) >= Formulas.xp_for_level(int(inst.level) + 1):
		var old_max := max_hp(inst, species)
		inst.level = int(inst.level) + 1
		var new_max := max_hp(inst, species)
		inst.hp = int(inst.hp) + (new_max - old_max)
		gained.append(int(inst.level))
	return gained


static func moves_at_level(species: Dictionary, level: int) -> Array:
	var out: Array = []
	for row in species.learnset:
		if int(row.level) == level:
			out.append(str(row.move))
	return out


static func known_moves_upto(species: Dictionary, level: int) -> Array:
	var out: Array = []
	for row in species.learnset:
		var mv := str(row.move)
		if int(row.level) <= level and not out.has(mv):
			out.append(mv)
	return out
