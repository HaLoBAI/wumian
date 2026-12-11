class_name EquipmentComponent
extends Node

## Manages unlocked weapons, the 2 live main/sub duel slots, and the swap-surge stamina recovery cooldown.

signal active_weapon_changed(weapon: WeaponData, slot_idx: int)
signal loadout_slots_changed(main_weapon: WeaponData, sub_weapon: WeaponData, active_idx: int)
signal swap_surge_triggered(stamina_gain: float)
signal weapon_unlocked(weapon: WeaponData)

const SLOT_COUNT := 2
const SWAP_SURGE_COOLDOWN := 2.4

var catalog: LoadoutCatalog
var unlocked_ids: Array[StringName] = []
var slot_ids: Array[StringName] = [&"silver_blade", &"qingyan_staff"]
var active_idx: int = 0
var swap_surge_cd: float = 0.0

func setup(p_catalog: LoadoutCatalog) -> void:
	catalog = p_catalog
	catalog.index()
	unlocked_ids = catalog.get_default_unlocked_weapons()
	slot_ids.clear()
	for wid in catalog.default_equipped_weapons:
		if catalog.get_weapon(wid) != null and wid in unlocked_ids:
			slot_ids.append(wid)
	while slot_ids.size() < SLOT_COUNT and not unlocked_ids.is_empty():
		slot_ids.append(unlocked_ids[mini(slot_ids.size(), unlocked_ids.size() - 1)])
	active_idx = 0
	swap_surge_cd = 0.0

func apply_saved(saved_unlocked: Array[StringName], saved_slots: Array[StringName], saved_active: int) -> void:
	var merged: Array[StringName] = catalog.get_default_unlocked_weapons()
	for wid in saved_unlocked:
		if catalog.get_weapon(wid) != null and not (wid in merged):
			merged.append(wid)
	unlocked_ids = merged
	var next_slots: Array[StringName] = []
	for i in SLOT_COUNT:
		var cand: StringName = saved_slots[i] if i < saved_slots.size() else catalog.default_equipped_weapons[i]
		if catalog.get_weapon(cand) == null or not (cand in unlocked_ids):
			cand = catalog.default_equipped_weapons[i]
		next_slots.append(cand)
	slot_ids = next_slots
	active_idx = clampi(saved_active, 0, SLOT_COUNT - 1)
	push_snapshot()

func tick(dt: float) -> void:
	if swap_surge_cd > 0.0:
		swap_surge_cd = maxf(0.0, swap_surge_cd - dt)

func reset_duel() -> void:
	swap_surge_cd = 0.0
	push_snapshot()

func is_unlocked(wid: StringName) -> bool:
	return wid in unlocked_ids

func unlock_weapon(wid: StringName) -> bool:
	var w := catalog.get_weapon(wid)
	if w == null or wid in unlocked_ids:
		return false
	unlocked_ids.append(wid)
	weapon_unlocked.emit(w)
	return true

func get_active_weapon() -> WeaponData:
	if slot_ids.is_empty():
		return null
	return catalog.get_weapon(slot_ids[active_idx])

func get_slot_weapon(idx: int) -> WeaponData:
	if idx < 0 or idx >= slot_ids.size():
		return null
	return catalog.get_weapon(slot_ids[idx])

func select_slot(idx: int, allow_surge := true) -> bool:
	var target := clampi(idx, 0, SLOT_COUNT - 1)
	var w := get_slot_weapon(target)
	if w == null:
		return false
	var changed := target != active_idx
	active_idx = target
	if changed and allow_surge and swap_surge_cd <= 0.0:
		swap_surge_cd = SWAP_SURGE_COOLDOWN
		swap_surge_triggered.emit(w.swap_stamina_gain)
	if changed:
		push_snapshot()
	return changed

func cycle_slot(allow_surge := true) -> bool:
	return select_slot((active_idx + 1) % SLOT_COUNT, allow_surge)

func select_by_id(wid: StringName, allow_surge := true) -> bool:
	var idx := slot_ids.find(wid)
	if idx >= 0:
		return select_slot(idx, allow_surge)
	return false

func equip_to_slot(slot_idx: int, wid: StringName) -> bool:
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return false
	if catalog.get_weapon(wid) == null or not is_unlocked(wid):
		return false
	var other_idx := (slot_idx + 1) % SLOT_COUNT
	if slot_ids[other_idx] == wid:
		# Swap main/sub cleanly so the player never holds duplicate identical slots.
		slot_ids[other_idx] = slot_ids[slot_idx]
	slot_ids[slot_idx] = wid
	push_snapshot()
	return true

func push_snapshot() -> void:
	var main_w := get_slot_weapon(0)
	var sub_w := get_slot_weapon(1)
	var act_w := get_active_weapon()
	loadout_slots_changed.emit(main_w, sub_w, active_idx)
	if act_w != null:
		active_weapon_changed.emit(act_w, active_idx)
