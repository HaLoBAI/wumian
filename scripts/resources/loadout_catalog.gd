class_name LoadoutCatalog
extends Resource

## Central typed registry of static WeaponData, ItemData, and SkillData templates loaded once at startup.

const DEFAULT_PATH := "res://data/loadout_catalog.tres"

@export var weapons: Array[WeaponData] = []
@export var items: Array[ItemData] = []
@export var skills: Array[SkillData] = []
@export var default_equipped_weapons: Array[StringName] = [&"silver_blade", &"qingyan_staff"]
@export var default_equipped_items: Array[StringName] = [&"qingyan_gourd", &"agarwood_pill", &"cinnabar_powder"]
@export var default_equipped_skills: Array[StringName] = [&"wumian_ghoststep", &"thunder_snap", &"lotus_ward"]

var _weapon_map: Dictionary = {}
var _item_map: Dictionary = {}
var _skill_map: Dictionary = {}
var _indexed: bool = false

func index(force := false) -> void:
	if _indexed and not force:
		return
	_weapon_map.clear()
	_item_map.clear()
	_skill_map.clear()
	for w in weapons:
		if w != null and w.id != &"":
			_weapon_map[w.id] = w
	for it in items:
		if it != null and it.id != &"":
			_item_map[it.id] = it
	for sk in skills:
		if sk != null and sk.id != &"":
			_skill_map[sk.id] = sk
	_indexed = true

func get_weapon(id: StringName) -> WeaponData:
	index()
	return _weapon_map.get(id, null) as WeaponData

func get_item(id: StringName) -> ItemData:
	index()
	return _item_map.get(id, null) as ItemData

func get_skill(id: StringName) -> SkillData:
	index()
	return _skill_map.get(id, null) as SkillData

func get_active_seal_skills() -> Array[SkillData]:
	var out: Array[SkillData] = []
	for sk in skills:
		if sk != null and sk.slot_type == SkillData.SkillSlotType.ACTIVE_SEAL:
			out.append(sk)
	return out

func get_default_unlocked_weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	for w in weapons:
		if w != null and w.id != &"" and w.unlocked_by_default:
			out.append(w.id)
	return out

func clone_weapon_unique(id: StringName) -> WeaponData:
	var tmpl := get_weapon(id)
	if tmpl == null:
		return null
	# Deep-duplicate including external sub-resources so runtime customization never mutates shared .tres templates.
	return tmpl.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WeaponData
