class_name StatusEffectComponent
extends Node

## Tracks active timed buffs applied by items or skills with refresh-on-reapply and hard multiplier caps.

signal statuses_changed(entries: Array[Dictionary])
signal status_expired(status_id: StringName)

const MAX_DMG_MULT := 1.65
const MAX_POSTURE_MULT := 1.55
const MAX_STAMINA_REGEN_MULT := 2.20
const MIN_GUARD_STAMINA_MULT := 0.45
const MIN_DAMAGE_TAKEN_MULT := 0.45

var _active: Array[Dictionary] = [] # {spec: StatusSpec, remaining: float, duration: float}
var _ui_tick_accum: float = 0.0

func apply_status(spec: StatusSpec) -> void:
	if spec == null or spec.id == &"" or spec.duration <= 0.0:
		return
	for entry in _active:
		var existing := entry["spec"] as StatusSpec
		if existing.id == spec.id:
			entry["spec"] = spec
			entry["remaining"] = spec.duration
			entry["duration"] = spec.duration
			push_snapshot()
			return
	_active.append({
		"spec": spec,
		"remaining": spec.duration,
		"duration": spec.duration,
	})
	push_snapshot()

func tick(dt: float) -> void:
	if _active.is_empty():
		return
	var expired_ids: Array[StringName] = []
	for i in range(_active.size() - 1, -1, -1):
		var rem: float = float(_active[i]["remaining"]) - dt
		if rem <= 0.0:
			var sp := _active[i]["spec"] as StatusSpec
			expired_ids.append(sp.id)
			_active.remove_at(i)
		else:
			_active[i]["remaining"] = rem
	_ui_tick_accum += dt
	if not expired_ids.is_empty():
		_ui_tick_accum = 0.0
		for sid in expired_ids:
			status_expired.emit(sid)
		push_snapshot()
	elif _ui_tick_accum >= 0.15:
		_ui_tick_accum = 0.0
		push_snapshot()

func clear_all() -> void:
	if _active.is_empty():
		return
	_active.clear()
	_ui_tick_accum = 0.0
	push_snapshot()

func get_dmg_mult() -> float:
	var m := 1.0
	for entry in _active:
		m *= (entry["spec"] as StatusSpec).dmg_mult
	return clampf(m, 0.25, MAX_DMG_MULT)

func get_posture_mult() -> float:
	var m := 1.0
	for entry in _active:
		m *= (entry["spec"] as StatusSpec).posture_mult
	return clampf(m, 0.25, MAX_POSTURE_MULT)

func get_stamina_regen_mult() -> float:
	var m := 1.0
	for entry in _active:
		m *= (entry["spec"] as StatusSpec).stamina_regen_mult
	return clampf(m, 0.25, MAX_STAMINA_REGEN_MULT)

func get_guard_stamina_mult() -> float:
	var m := 1.0
	for entry in _active:
		m *= (entry["spec"] as StatusSpec).guard_stamina_mult
	return clampf(m, MIN_GUARD_STAMINA_MULT, 2.0)

func get_damage_taken_mult() -> float:
	var m := 1.0
	for entry in _active:
		m *= (entry["spec"] as StatusSpec).damage_taken_mult
	return clampf(m, MIN_DAMAGE_TAKEN_MULT, 2.5)

func has_poise_hyperarmor() -> bool:
	for entry in _active:
		if (entry["spec"] as StatusSpec).poise_hyperarmor:
			return true
	return false

func get_weapon_tint() -> Array[Color]:
	# Returns [core, edge] of the newest status overriding trail/blade glow, or empty if none active.
	for i in range(_active.size() - 1, -1, -1):
		var sp := _active[i]["spec"] as StatusSpec
		if sp.weapon_tint_core.a > 0.05:
			return [sp.weapon_tint_core, sp.weapon_tint_edge]
	return []

func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _active:
		var sp := entry["spec"] as StatusSpec
		out.append({
			"id": sp.id,
			"name": sp.display_name,
			"glyph": sp.glyph,
			"remaining": float(entry["remaining"]),
			"duration": float(entry["duration"]),
			"color": sp.accent_color,
		})
	return out

func push_snapshot() -> void:
	statuses_changed.emit(get_snapshot())
