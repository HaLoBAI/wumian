class_name LoadoutStore
extends RefCounted

## Plain-data, versioned, crash-safe JSON persistence for player unlocks, equipped loadout, and duel totals.
## Never serializes Nodes, Resources, or Variant objects; writes .tmp -> preserves .bak -> renames atomically.

const DEFAULT_PATH := "user://loadout.json"
const SAVE_VERSION := 1

var last_error: String = ""
var loaded_from_backup: bool = false
var refused_newer_version: int = 0

func make_default(catalog: LoadoutCatalog) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"unlocked_weapons": _sn_array_to_strings(catalog.get_default_unlocked_weapons()),
		"equipped_weapons": _sn_array_to_strings(catalog.default_equipped_weapons),
		"active_weapon_slot": 0,
		"equipped_items": _sn_array_to_strings(catalog.default_equipped_items),
		"equipped_skills": _sn_array_to_strings(catalog.default_equipped_skills),
		"stats": {
			"victories": 0,
			"attempts": 0,
		},
	}

func save_atomic(data: Dictionary, path: String = DEFAULT_PATH) -> Error:
	last_error = ""
	var payload := data.duplicate(true)
	payload["version"] = SAVE_VERSION
	var text := JSON.stringify(payload, "  ")
	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := abs_path + ".tmp"
	var abs_bak := abs_path + ".bak"
	var dir_path := abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		var mk_err := DirAccess.make_dir_recursive_absolute(dir_path)
		if mk_err != OK:
			last_error = "Failed to create save directory (%d)" % mk_err
			return mk_err
	var f := FileAccess.open(abs_tmp, FileAccess.WRITE)
	if f == null:
		var oerr := FileAccess.get_open_error()
		last_error = "Failed to open temp save (%d)" % oerr
		return oerr
	if not f.store_string(text):
		f.close()
		last_error = "Failed to write temp save payload"
		return ERR_FILE_CANT_WRITE
	f.close()
	if FileAccess.file_exists(abs_path):
		var bak_err := DirAccess.rename_absolute(abs_path, abs_bak)
		if bak_err != OK:
			last_error = "Failed to rotate backup save (%d)" % bak_err
			return bak_err
	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if ren_err != OK:
		last_error = "Failed to promote temp save (%d)" % ren_err
	return ren_err

func load_save(catalog: LoadoutCatalog, path: String = DEFAULT_PATH) -> Dictionary:
	last_error = ""
	loaded_from_backup = false
	refused_newer_version = 0
	var abs_path := ProjectSettings.globalize_path(path)
	var candidates := [abs_path, abs_path + ".bak"]
	var saw_file := false
	for idx in candidates.size():
		var p: String = candidates[idx]
		if not FileAccess.file_exists(p):
			continue
		saw_file = true
		var raw := FileAccess.get_file_as_string(p)
		var parser := JSON.new()
		if parser.parse(raw) != OK:
			last_error = "Corrupt save %s line %d: %s" % [p.get_file(), parser.get_error_line(), parser.get_error_message()]
			continue
		if not (parser.data is Dictionary):
			last_error = "Save root is not a Dictionary"
			continue
		var d := parser.data as Dictionary
		var ver := int(d.get("version", 1))
		if ver > SAVE_VERSION:
			refused_newer_version = ver
			last_error = "Refused newer save version %d (supported %d)" % [ver, SAVE_VERSION]
			return {}
		while ver < SAVE_VERSION:
			d = _migrate_step(d, ver)
			ver += 1
		d["version"] = SAVE_VERSION
		loaded_from_backup = (idx == 1)
		return sanitize(d, catalog)
	if not saw_file:
		return make_default(catalog)
	return {}

func _migrate_step(data: Dictionary, from_version: int) -> Dictionary:
	# Pure additive step migrations kept permanently once older schema versions ship.
	var out := data.duplicate(true)
	match from_version:
		_:
			pass
	return out

func sanitize(raw: Dictionary, catalog: LoadoutCatalog) -> Dictionary:
	catalog.index()
	var def := make_default(catalog)
	var unlocked: Array[String] = []
	for s in def["unlocked_weapons"]:
		unlocked.append(String(s))
	if raw.get("unlocked_weapons") is Array:
		for entry in (raw["unlocked_weapons"] as Array):
			var sid := String(entry)
			if catalog.get_weapon(StringName(sid)) != null and not (sid in unlocked):
				unlocked.append(sid)

	var eq_weapons := _sanitize_slot_list(raw.get("equipped_weapons"), def["equipped_weapons"] as Array, 2, func(id_s: String) -> bool:
		return catalog.get_weapon(StringName(id_s)) != null and (id_s in unlocked)
	)
	var eq_items := _sanitize_slot_list(raw.get("equipped_items"), def["equipped_items"] as Array, 3, func(id_s: String) -> bool:
		return id_s == "" or catalog.get_item(StringName(id_s)) != null
	)
	var eq_skills := _sanitize_slot_list(raw.get("equipped_skills"), def["equipped_skills"] as Array, 3, func(id_s: String) -> bool:
		if id_s == "":
			return true
		var sk := catalog.get_skill(StringName(id_s))
		return sk != null and sk.slot_type == SkillData.SkillSlotType.ACTIVE_SEAL
	)
	var raw_stats: Dictionary = raw.get("stats") as Dictionary if raw.get("stats") is Dictionary else {}
	return {
		"version": SAVE_VERSION,
		"unlocked_weapons": unlocked,
		"equipped_weapons": eq_weapons,
		"active_weapon_slot": clampi(int(raw.get("active_weapon_slot", 0)), 0, 1),
		"equipped_items": eq_items,
		"equipped_skills": eq_skills,
		"stats": {
			"victories": maxi(0, int(raw_stats.get("victories", 0))),
			"attempts": maxi(0, int(raw_stats.get("attempts", 0))),
		},
	}

static func strings_to_sn_array(arr: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for v in arr:
		out.append(StringName(String(v)))
	return out

static func _sn_array_to_strings(arr: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for v in arr:
		out.append(String(v))
	return out

static func _sanitize_slot_list(raw_val: Variant, fallback: Array, count: int, is_valid: Callable) -> Array[String]:
	var src: Array = raw_val as Array if raw_val is Array else []
	var out: Array[String] = []
	for i in count:
		var fb := String(fallback[i]) if i < fallback.size() else ""
		var cand := String(src[i]) if i < src.size() else fb
		out.append(cand if bool(is_valid.call(cand)) else fb)
	return out
