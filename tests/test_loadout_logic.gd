extends SceneTree

## Headless verification (godot-signals-groups + input-systems): Equipment swap/unlock/surge CD,
## Inventory charges/cooldown/full-HP guard, Skill cost/CD/partial refund/hit bitmask, StatusEffect capping,
## and ActionBuffer game-time expiry & fixed priority.

var _failed: int = 0
var _surge_count: int = 0
var _hit_count: int = 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		printerr("FAIL [logic]: ", msg)

func _on_surge(_gain: float) -> void:
	_surge_count += 1

func _on_hit(_sk: SkillData, _ev: SkillHitEvent, _pips: int) -> void:
	_hit_count += 1

func _initialize() -> void:
	var cat := load(LoadoutCatalog.DEFAULT_PATH) as LoadoutCatalog
	cat.index(true)

	# EquipmentComponent
	var eq := EquipmentComponent.new()
	eq.setup(cat)
	eq.swap_surge_triggered.connect(_on_surge)
	_assert(eq.get_active_weapon().id == &"silver_blade", "default active weapon should be silver_blade")
	_assert(not eq.is_unlocked(&"zhang_miaodao"), "zhang_miaodao should start locked")
	_assert(not eq.equip_to_slot(0, &"zhang_miaodao"), "must reject equipping locked weapon")
	_assert(eq.cycle_slot(true) and eq.get_active_weapon().id == &"qingyan_staff", "cycle_slot should switch to qingyan_staff")
	_assert(_surge_count == 1, "first weapon swap must trigger swap surge once")
	_assert(eq.cycle_slot(true) and _surge_count == 1, "swap surge must respect cooldown")
	eq.tick(EquipmentComponent.SWAP_SURGE_COOLDOWN + 0.1)
	_assert(eq.cycle_slot(true) and _surge_count == 2, "swap surge should fire again after cooldown")
	_assert(eq.unlock_weapon(&"zhang_miaodao") and not eq.unlock_weapon(&"zhang_miaodao"), "unlock_weapon must return true only once")
	_assert(eq.equip_to_slot(0, &"zhang_miaodao") and eq.get_slot_weapon(0).id == &"zhang_miaodao", "unlocked weapon should equip cleanly")
	eq.free()

	# InventoryComponent
	var inv := InventoryComponent.new()
	inv.setup(cat)
	var gourd := inv.get_selected_item()
	_assert(inv.can_begin_use(gourd, 160.0, 160.0) == &"full_health", "pure heal blocked at full HP")
	_assert(inv.can_begin_use(gourd, 100.0, 160.0) == &"", "pure heal allowed when injured")
	_assert(inv.commit_consume(gourd) == 2, "gourd should drop from 3 to 2")
	_assert(inv.can_begin_use(gourd, 80.0, 160.0) == &"on_cooldown", "gourd cooldown enforced")
	inv.tick(gourd.cooldown + 0.1)
	_assert(inv.can_begin_use(gourd, 80.0, 160.0) == &"", "gourd usable after cooldown")
	inv.refill_all(false)
	_assert(inv.get_charges(&"qingyan_gourd") == 3, "refill_all restores charges to max")
	inv.free()

	# SkillComponent
	var skc := SkillComponent.new()
	skc.setup(cat)
	skc.skill_hit_requested.connect(_on_hit)
	var ult := skc.get_skill_for_slot(&"skill_ult")
	_assert(skc.check_can_cast(ult, 1, 100.0) == &"no_focus", "sword_judgment requires >=2 focus pips")
	_assert(skc.check_can_cast(ult, 2, 100.0) == &"", "sword_judgment castable at 2 pips")
	skc.begin_cast(ult, 2)
	_assert(skc.check_can_cast(ult, 3, 100.0) == &"on_cooldown", "skill cooldown enforced right after cast")
	skc.process_active_hits(0.25)
	skc.process_active_hits(0.50)
	skc.process_active_hits(0.85)
	skc.process_active_hits(0.95)
	_assert(_hit_count == 3, "sword_judgment must fire exactly 3 hit pulses, got %d" % _hit_count)
	var ward := skc.get_skill_for_slot(&"skill_3")
	skc.begin_cast(ward, 0)
	skc.refund_cooldown_ratio(ward.id, 0.5)
	_assert(is_equal_approx(skc.get_cooldown(ward.id), ward.cooldown * 0.5), "ward 50%% cooldown refund mismatch")
	skc.free()

	# StatusEffectComponent refresh & multiplier cap
	var st := StatusEffectComponent.new()
	var s1 := StatusSpec.new(); s1.id = &"a"; s1.duration = 5.0; s1.dmg_mult = 1.5; s1.damage_taken_mult = 0.5
	var s2 := StatusSpec.new(); s2.id = &"b"; s2.duration = 5.0; s2.dmg_mult = 1.5; s2.damage_taken_mult = 0.5
	st.apply_status(s1)
	st.apply_status(s2)
	_assert(is_equal_approx(st.get_dmg_mult(), StatusEffectComponent.MAX_DMG_MULT), "dmg_mult must clamp at MAX_DMG_MULT")
	_assert(is_equal_approx(st.get_damage_taken_mult(), StatusEffectComponent.MIN_DAMAGE_TAKEN_MULT), "damage_taken_mult must clamp at MIN_DAMAGE_TAKEN_MULT")
	st.tick(3.0)
	st.apply_status(s1) # refresh duration instead of duplicating
	_assert(st.get_snapshot().size() == 2, "reapplying same status id must refresh without duplicating")
	st.tick(2.5)
	_assert(st.get_snapshot().size() == 1 and st.get_snapshot()[0]["id"] == &"a", "expired status removed while refreshed remains")
	st.free()

	# ActionBuffer game-time expiry & priority
	var buf := ActionBuffer.new(0.16)
	buf.press(&"attack_light", 1.00)
	buf.press(&"dodge", 1.04)
	_assert(buf.consume_highest([&"attack_light", &"dodge"], 1.12) == &"dodge", "dodge must outrank attack_light")
	_assert(buf.consume(&"attack_light", 1.17) == false, "buffered press must expire after window")
	buf.press(&"item_use", 2.00)
	buf.clear()
	_assert(buf.consume(&"item_use", 2.02) == false, "clear() must wipe queued actions")

	print("TEST_LOADOUT_LOGIC: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)
