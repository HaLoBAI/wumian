extends SceneTree

## Headless verification (save-systems): round-trip persistence with int version coercion,
## truncated primary fallback to .bak, invalid ID sanitization, and refusal of newer save versions.

const TEST_PATH := "/tmp/wumian_test_loadout_save.json"

var _failed: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		printerr("FAIL [save]: ", msg)

func _initialize() -> void:
	var cat := load(LoadoutCatalog.DEFAULT_PATH) as LoadoutCatalog
	cat.index(true)
	var store := LoadoutStore.new()

	var first := store.make_default(cat)
	first["stats"]["victories"] = 1
	first["unlocked_weapons"] = ["silver_blade", "qingyan_staff", "iron_jiedao", "zhang_miaodao"]
	first["equipped_weapons"] = ["zhang_miaodao", "iron_jiedao"]
	var second := first.duplicate(true)
	second["stats"]["victories"] = 4
	second["active_weapon_slot"] = 1

	_assert(store.save_atomic(first, TEST_PATH) == OK, "first save_atomic failed: %s" % store.last_error)
	_assert(store.save_atomic(second, TEST_PATH) == OK, "second save_atomic failed: %s" % store.last_error)
	var loaded := store.load_save(cat, TEST_PATH)
	_assert(loaded.get("version") is int and int(loaded["version"]) == LoadoutStore.SAVE_VERSION, "version must reload as int")
	_assert(int(loaded["stats"]["victories"]) == 4 and int(loaded["active_weapon_slot"]) == 1, "round-trip fields mismatch")
	_assert(loaded["equipped_weapons"] == ["zhang_miaodao", "iron_jiedao"], "equipped_weapons round-trip mismatch")
	_assert(not store.loaded_from_backup, "healthy primary should not trigger backup load")

	# Corrupt primary -> must fall back transparently to .bak (victories == 1)
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"stats\": {\"vict")
	f.close()
	var recovered := store.load_save(cat, TEST_PATH)
	_assert(store.loaded_from_backup and int(recovered["stats"]["victories"]) == 1, "truncated primary failed to recover from .bak")

	# Newer version -> must refuse cleanly with empty Dictionary
	var fn := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	fn.store_string("{\"version\": 99, \"stats\": {}}")
	fn.close()
	var refused := store.load_save(cat, TEST_PATH)
	_assert(refused.is_empty() and store.refused_newer_version == 99, "newer save version was not refused")

	# Invalid / locked weapon IDs -> sanitized back to defaults
	var dirty := {
		"version": 1,
		"unlocked_weapons": ["silver_blade"],
		"equipped_weapons": ["zhang_miaodao", "nonexistent_weapon"],
		"equipped_items": ["bad_item", "agarwood_pill", "cinnabar_powder"],
		"equipped_skills": ["sword_judgment", "thunder_snap", "lotus_ward"],
		"active_weapon_slot": 7,
	}
	var clean := store.sanitize(dirty, cat)
	_assert(clean["equipped_weapons"][0] == "silver_blade" and clean["equipped_weapons"][1] == "qingyan_staff", "locked/invalid weapon not sanitized")
	_assert(clean["equipped_items"][0] == "qingyan_gourd", "invalid item not sanitized")
	_assert(clean["equipped_skills"][0] == "wumian_ghoststep", "signature skill inside active seal slot not sanitized")
	_assert(int(clean["active_weapon_slot"]) == 1, "active_weapon_slot not clamped")

	for p in [TEST_PATH, TEST_PATH + ".bak", TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	print("TEST_LOADOUT_SAVE: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)
