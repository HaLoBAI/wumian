extends SceneTree

## Headless verification (godot-resources): catalog & .tres typed loading, unique IDs, valid cross-ID links,
## and duplicate_deep(Resource.DEEP_DUPLICATE_ALL) mutation isolation.

var _failed: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		printerr("FAIL [resources]: ", msg)

func _initialize() -> void:
	var cat := load(LoadoutCatalog.DEFAULT_PATH) as LoadoutCatalog
	_assert(cat != null, "loadout_catalog.tres did not load as LoadoutCatalog")
	if cat != null:
		cat.index(true)
		_assert(cat.weapons.size() == 4, "expected 4 weapons, got %d" % cat.weapons.size())
		_assert(cat.items.size() == 4, "expected 4 items, got %d" % cat.items.size())
		_assert(cat.skills.size() == 5, "expected 5 skills, got %d" % cat.skills.size())

		var seen_w: Dictionary = {}
		for w in cat.weapons:
			_assert(w != null and w.id != &"", "weapon has empty id")
			_assert(not seen_w.has(w.id), "duplicate weapon id: %s" % w.id)
			seen_w[w.id] = true
			_assert(w.model_scene != null, "weapon %s missing model_scene" % w.id)
			_assert(w.icon != null, "weapon %s missing icon PNG" % w.id)
			_assert(cat.get_skill(w.signature_skill_id) != null, "weapon %s references missing signature_skill_id %s" % [w.id, w.signature_skill_id])
			_assert(w.combo_durs.size() == 3 and w.combo_speeds.size() == 3 and w.combo_chain_fracs.size() == 3, "weapon %s combo arrays must have length 3" % w.id)

		var seen_i: Dictionary = {}
		for it in cat.items:
			_assert(it != null and it.id != &"", "item has empty id")
			_assert(not seen_i.has(it.id), "duplicate item id: %s" % it.id)
			seen_i[it.id] = true
			_assert(it.max_charges > 0 and it.apply_time < it.anim_dur, "item %s invalid charges/timing" % it.id)
			_assert(it.icon != null, "item %s missing icon PNG" % it.id)

		var seen_s: Dictionary = {}
		for sk in cat.skills:
			_assert(sk != null and sk.id != &"", "skill has empty id")
			_assert(not seen_s.has(sk.id), "duplicate skill id: %s" % sk.id)
			seen_s[sk.id] = true
			_assert(sk.icon != null, "skill %s missing icon PNG" % sk.id)
			if sk.archetype == SkillData.SkillArchetype.MELEE_CHAIN:
				_assert(not sk.hit_events.is_empty(), "melee skill %s has empty hit_events" % sk.id)

		for wid in cat.default_equipped_weapons:
			var w := cat.get_weapon(wid)
			_assert(w != null and w.unlocked_by_default, "default weapon %s missing or locked" % wid)
		for iid in cat.default_equipped_items:
			_assert(cat.get_item(iid) != null, "default item %s missing" % iid)
		for sid in cat.default_equipped_skills:
			var sk := cat.get_skill(sid)
			_assert(sk != null and sk.slot_type == SkillData.SkillSlotType.ACTIVE_SEAL, "default seal %s invalid" % sid)

		# Deep duplication isolation check (both top-level field & nested sub-resource)
		var orig_w := cat.get_weapon(&"silver_blade")
		var copy_w := cat.clone_weapon_unique(&"silver_blade")
		copy_w.light_base_dmg += 99.0
		_assert(not is_equal_approx(orig_w.light_base_dmg, copy_w.light_base_dmg), "clone_weapon_unique shares state with template")

		var orig_i := cat.get_item(&"cinnabar_powder")
		var copy_i := orig_i.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ItemData
		copy_i.status_to_apply.dmg_mult = 9.0
		_assert(not is_equal_approx(orig_i.status_to_apply.dmg_mult, copy_i.status_to_apply.dmg_mult), "duplicate_deep shares embedded StatusSpec")

		var orig_s := cat.get_skill(&"sword_judgment")
		var copy_s := orig_s.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as SkillData
		copy_s.hit_events[0].base_dmg = 999.0
		_assert(not is_equal_approx(orig_s.hit_events[0].base_dmg, copy_s.hit_events[0].base_dmg), "duplicate_deep shares SkillHitEvent")

	print("TEST_LOADOUT_RESOURCES: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)
