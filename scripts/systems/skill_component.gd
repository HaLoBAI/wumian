class_name SkillComponent
extends Node

## Manages the 3 active martial seal slots plus the weapon-bound signature skill, cooldowns, cost checks, and hit pulse indexing.

signal skills_changed(slots: Array[Dictionary])
signal skill_cooldown_tick(slot_key: StringName, remaining: float, duration: float)
signal skill_started(skill: SkillData, spent_pips: int)
signal skill_hit_requested(skill: SkillData, ev: SkillHitEvent, spent_pips: int)
signal skill_rejected(skill_id: StringName, reason: StringName)

const SEAL_COUNT := 3
const SLOT_KEYS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_ult"]

var catalog: LoadoutCatalog
var seal_ids: Array[StringName] = [&"wumian_ghoststep", &"thunder_snap", &"lotus_ward"]
var signature_id: StringName = &"sword_judgment"
var active_skill: SkillData = null
var active_spent_pips: int = 0
var _fired_mask: int = 0
var _cooldowns: Dictionary = {} # StringName (skill.id) -> float
var _tick_accum: float = 0.0

func setup(p_catalog: LoadoutCatalog) -> void:
	catalog = p_catalog
	catalog.index()
	seal_ids.clear()
	for sid in catalog.default_equipped_skills:
		var sk := catalog.get_skill(sid)
		if sk != null and sk.slot_type == SkillData.SkillSlotType.ACTIVE_SEAL:
			seal_ids.append(sid)
	while seal_ids.size() < SEAL_COUNT:
		seal_ids.append(&"")
	reset_duel()

func apply_saved(saved_seals: Array[StringName]) -> void:
	var next: Array[StringName] = []
	for i in SEAL_COUNT:
		var cand: StringName = saved_seals[i] if i < saved_seals.size() else catalog.default_equipped_skills[i]
		var sk := catalog.get_skill(cand)
		if cand != &"" and (sk == null or sk.slot_type != SkillData.SkillSlotType.ACTIVE_SEAL):
			cand = catalog.default_equipped_skills[i]
		next.append(cand)
	seal_ids = next
	push_snapshot()

func set_signature_skill(sid: StringName) -> void:
	if catalog.get_skill(sid) == null:
		return
	if signature_id != sid:
		signature_id = sid
		push_snapshot()

func equip_seal(slot_idx: int, sid: StringName) -> bool:
	if slot_idx < 0 or slot_idx >= SEAL_COUNT:
		return false
	var sk := catalog.get_skill(sid)
	if sid != &"" and (sk == null or sk.slot_type != SkillData.SkillSlotType.ACTIVE_SEAL):
		return false
	var other := seal_ids.find(sid)
	if sid != &"" and other >= 0 and other != slot_idx:
		seal_ids[other] = seal_ids[slot_idx]
	seal_ids[slot_idx] = sid
	push_snapshot()
	return true

func reset_duel() -> void:
	active_skill = null
	active_spent_pips = 0
	_fired_mask = 0
	_cooldowns.clear()
	_tick_accum = 0.0
	push_snapshot()

func get_skill_for_slot(slot_key: StringName) -> SkillData:
	match slot_key:
		&"skill_1": return catalog.get_skill(seal_ids[0]) if seal_ids.size() > 0 else null
		&"skill_2": return catalog.get_skill(seal_ids[1]) if seal_ids.size() > 1 else null
		&"skill_3": return catalog.get_skill(seal_ids[2]) if seal_ids.size() > 2 else null
		&"skill_ult": return catalog.get_skill(signature_id)
	return null

func get_cooldown(sid: StringName) -> float:
	return float(_cooldowns.get(sid, 0.0))

func check_can_cast(skill: SkillData, focus_pips: int, stamina: float) -> StringName:
	if skill == null:
		return &"empty_slot"
	if get_cooldown(skill.id) > 0.0:
		return &"on_cooldown"
	if focus_pips < skill.focus_pip_cost:
		return &"no_focus"
	if skill.stamina_cost > 0.0 and stamina < minf(skill.stamina_cost, 6.0):
		return &"no_stamina"
	return &""

func report_rejected(skill: SkillData, reason: StringName) -> void:
	skill_rejected.emit(skill.id if skill != null else &"", reason)

func begin_cast(skill: SkillData, spent_pips: int) -> void:
	active_skill = skill
	active_spent_pips = spent_pips
	_fired_mask = 0
	if skill.cooldown > 0.0:
		_cooldowns[skill.id] = skill.cooldown
	skill_started.emit(skill, spent_pips)
	_emit_slot_cd_for_skill(skill.id)

func process_active_hits(progress_u: float) -> void:
	if active_skill == null:
		return
	for i in active_skill.hit_events.size():
		var bit := 1 << i
		if (_fired_mask & bit) != 0:
			continue
		var ev := active_skill.hit_events[i]
		if ev != null and progress_u >= ev.trigger_u:
			_fired_mask |= bit
			skill_hit_requested.emit(active_skill, ev, active_spent_pips)

func end_cast() -> void:
	active_skill = null
	active_spent_pips = 0
	_fired_mask = 0

func refund_cooldown_ratio(sid: StringName, ratio: float) -> void:
	if not _cooldowns.has(sid):
		return
	var sk := catalog.get_skill(sid)
	var base_cd := sk.cooldown if sk != null else float(_cooldowns[sid])
	var next_cd := maxf(0.0, float(_cooldowns[sid]) - base_cd * clampf(ratio, 0.0, 1.0))
	if next_cd <= 0.01:
		_cooldowns.erase(sid)
	else:
		_cooldowns[sid] = next_cd
	_emit_slot_cd_for_skill(sid)

func tick_cooldowns(dt: float) -> void:
	if _cooldowns.is_empty():
		return
	var finished_ids: Array[StringName] = []
	for k in _cooldowns.keys():
		var sid := k as StringName
		var rem := float(_cooldowns[sid]) - dt
		if rem <= 0.0:
			_cooldowns.erase(sid)
			finished_ids.append(sid)
		else:
			_cooldowns[sid] = rem
	for sid in finished_ids:
		_emit_slot_cd_for_skill(sid)
	_tick_accum += dt
	if _tick_accum >= 0.05:
		_tick_accum = 0.0
		for k in _cooldowns.keys():
			_emit_slot_cd_for_skill(k as StringName)

func _emit_slot_cd_for_skill(sid: StringName) -> void:
	for skey in SLOT_KEYS:
		var sk := get_skill_for_slot(skey)
		if sk != null and sk.id == sid:
			skill_cooldown_tick.emit(skey, get_cooldown(sid), sk.cooldown)

func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for skey in SLOT_KEYS:
		var sk := get_skill_for_slot(skey)
		if sk == null:
			out.append({"slot_key": skey, "id": &"", "name": "空", "glyph": "—", "icon": null, "pip_cost": 0, "cd": 0.0, "max_cd": 0.0, "color": Color(0.45, 0.42, 0.38, 1.0), "is_ult": skey == &"skill_ult"})
		else:
			out.append({
				"slot_key": skey,
				"id": sk.id,
				"name": sk.display_name,
				"glyph": sk.seal_glyph,
				"icon": sk.icon,
				"pip_cost": sk.focus_pip_cost,
				"cd": get_cooldown(sk.id),
				"max_cd": sk.cooldown,
				"color": sk.accent_color,
				"is_ult": skey == &"skill_ult",
			})
	return out

func push_snapshot() -> void:
	skills_changed.emit(get_snapshot())
