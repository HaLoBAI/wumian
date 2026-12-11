class_name InventoryComponent
extends Node

## Manages the 3-slot quick item belt, per-duel charges, and per-item cooldowns without mutating ItemData .tres templates.

signal belt_changed(selected_idx: int, slots: Array[Dictionary])
signal item_consumed(item: ItemData, remaining: int)
signal item_use_rejected(item_id: StringName, reason: StringName)

const BELT_SIZE := 3

var catalog: LoadoutCatalog
var belt_ids: Array[StringName] = [&"qingyan_gourd", &"agarwood_pill", &"cinnabar_powder"]
var selected_idx: int = 0
var _charges: Dictionary = {}   # StringName -> int
var _cooldowns: Dictionary = {} # StringName -> float
var _cd_tick_accum: float = 0.0

func setup(p_catalog: LoadoutCatalog) -> void:
	catalog = p_catalog
	catalog.index()
	belt_ids.clear()
	for iid in catalog.default_equipped_items:
		if catalog.get_item(iid) != null:
			belt_ids.append(iid)
	while belt_ids.size() < BELT_SIZE:
		belt_ids.append(&"")
	selected_idx = 0
	refill_all(true)

func apply_saved(saved_belt: Array[StringName]) -> void:
	var next: Array[StringName] = []
	for i in BELT_SIZE:
		var cand: StringName = saved_belt[i] if i < saved_belt.size() else catalog.default_equipped_items[i]
		if cand != &"" and catalog.get_item(cand) == null:
			cand = catalog.default_equipped_items[i]
		next.append(cand)
	belt_ids = next
	selected_idx = clampi(selected_idx, 0, BELT_SIZE - 1)
	refill_all(true)

func refill_all(force_all := false) -> void:
	_cooldowns.clear()
	_cd_tick_accum = 0.0
	for it in catalog.items:
		if it != null and it.id != &"" and (force_all or it.refill_on_reset or not _charges.has(it.id)):
			_charges[it.id] = it.max_charges
	push_snapshot()

func tick(dt: float) -> void:
	if _cooldowns.is_empty():
		return
	var finished := false
	var keys := _cooldowns.keys()
	for k in keys:
		var rem := float(_cooldowns[k]) - dt
		if rem <= 0.0:
			_cooldowns.erase(k)
			finished = true
		else:
			_cooldowns[k] = rem
	_cd_tick_accum += dt
	if finished or _cd_tick_accum >= 0.08:
		_cd_tick_accum = 0.0
		push_snapshot()

func get_selected_item() -> ItemData:
	return get_slot_item(selected_idx)

func get_slot_item(idx: int) -> ItemData:
	if idx < 0 or idx >= belt_ids.size():
		return null
	var iid := belt_ids[idx]
	return catalog.get_item(iid) if iid != &"" else null

func get_charges(iid: StringName) -> int:
	return int(_charges.get(iid, 0))

func get_cooldown(iid: StringName) -> float:
	return float(_cooldowns.get(iid, 0.0))

func cycle_slot(dir: int = 1) -> void:
	selected_idx = posmod(selected_idx + dir, BELT_SIZE)
	push_snapshot()

func select_slot(idx: int) -> void:
	var nxt := clampi(idx, 0, BELT_SIZE - 1)
	if nxt != selected_idx:
		selected_idx = nxt
		push_snapshot()

func equip_to_slot(slot_idx: int, iid: StringName) -> bool:
	if slot_idx < 0 or slot_idx >= BELT_SIZE:
		return false
	if iid != &"" and catalog.get_item(iid) == null:
		return false
	var other := belt_ids.find(iid)
	if iid != &"" and other >= 0 and other != slot_idx:
		belt_ids[other] = belt_ids[slot_idx]
	belt_ids[slot_idx] = iid
	var it := catalog.get_item(iid)
	if it != null and not _charges.has(iid):
		_charges[iid] = it.max_charges
	push_snapshot()
	return true

func can_begin_use(item: ItemData, hero_hp: float, hero_max_hp: float) -> StringName:
	if item == null:
		return &"empty_slot"
	if get_charges(item.id) <= 0:
		return &"no_charges"
	if get_cooldown(item.id) > 0.0:
		return &"on_cooldown"
	var pure_heal := (item.heal_ratio > 0.0 or item.heal_flat > 0.0) and item.status_to_apply == null and item.stamina_restore <= 0.0 and item.focus_gain <= 0.0
	if pure_heal and hero_hp >= hero_max_hp:
		return &"full_health"
	return &""

func report_rejected(item: ItemData, reason: StringName) -> void:
	item_use_rejected.emit(item.id if item != null else &"", reason)

func commit_consume(item: ItemData) -> int:
	## Called strictly at item.apply_time so getting staggered mid-windup never wastes a charge.
	if item == null:
		return 0
	var rem := maxi(0, get_charges(item.id) - 1)
	_charges[item.id] = rem
	if item.cooldown > 0.0:
		_cooldowns[item.id] = item.cooldown
	item_consumed.emit(item, rem)
	push_snapshot()
	return rem

func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in BELT_SIZE:
		var it := get_slot_item(i)
		if it == null:
			out.append({"slot": i, "id": &"", "name": "空", "glyph": "—", "icon": null, "charges": 0, "max_charges": 0, "cd": 0.0, "max_cd": 0.0, "color": Color(0.45, 0.42, 0.38, 1.0), "selected": i == selected_idx})
		else:
			out.append({
				"slot": i,
				"id": it.id,
				"name": it.display_name,
				"glyph": it.short_glyph,
				"icon": it.icon,
				"charges": get_charges(it.id),
				"max_charges": it.max_charges,
				"cd": get_cooldown(it.id),
				"max_cd": it.cooldown,
				"color": it.accent_color,
				"selected": i == selected_idx,
			})
	return out

func push_snapshot() -> void:
	belt_changed.emit(selected_idx, get_snapshot())
