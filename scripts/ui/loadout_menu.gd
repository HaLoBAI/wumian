class_name LoadoutMenu
extends Control

## Three-column keyboard/gamepad-accessible prep drawer ("行囊整备") for swapping weapons,
## quick-belt items, and active martial seals, with dual-coded stat comparison vs equipped item.

signal closed()
signal loadout_modified()

var _catalog: LoadoutCatalog
var _equipment: EquipmentComponent
var _inventory: InventoryComponent
var _skills: SkillComponent
var _stats_text: String = ""

var _slot_defs: Array[Dictionary] = [
	{"kind": "weapon", "idx": 0, "label": "主手兵器"},
	{"kind": "weapon", "idx": 1, "label": "副手兵器"},
	{"kind": "item", "idx": 0, "label": "香囊 · 一"},
	{"kind": "item", "idx": 1, "label": "香囊 · 二"},
	{"kind": "item", "idx": 2, "label": "香囊 · 三"},
	{"kind": "skill", "idx": 0, "label": "法印 · Z"},
	{"kind": "skill", "idx": 1, "label": "法印 · X"},
	{"kind": "skill", "idx": 2, "label": "法印 · C"},
]
var _selected_slot_row: int = 0
var _slot_btns: Array[Button] = []
var _cand_box: VBoxContainer
var _cand_btns: Array[Button] = []
var _cand_header: Label
var _detail_title: Label
var _detail_sub: Label
var _detail_passive: Label
var _detail_icon: TextureRect
var _detail_stats: VBoxContainer
var _detail_desc: Label
var _record_lbl: Label
var _close_btn: Button
var _tex_medallion: Texture2D

func setup(shared_theme: Theme, p_catalog: LoadoutCatalog, p_equip: EquipmentComponent, p_inv: InventoryComponent, p_skills: SkillComponent) -> void:
	name = "LoadoutMenu"
	theme = shared_theme
	process_mode = Node.PROCESS_MODE_ALWAYS
	_catalog = p_catalog
	_equipment = p_equip
	_inventory = p_inv
	_skills = p_skills
	_tex_medallion = load("res://assets/ui/frames/slot_ult_medallion.png") as Texture2D if ResourceLoader.exists("res://assets/ui/frames/slot_ult_medallion.png") else null
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.018, 0.013, 0.010, 0.72)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 54)
	margin.add_theme_constant_override("margin_bottom", 54)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var frame := PanelContainer.new()
	frame.name = "DrawerFrame"
	frame.custom_minimum_size = Vector2(1060, 580)
	center.add_child(frame)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	frame.add_child(outer)

	var hdr := HBoxContainer.new()
	outer.add_child(hdr)
	var title := Label.new()
	title.text = "行 囊 整 备"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.96, 0.86, 0.64))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	_record_lbl = Label.new()
	_record_lbl.add_theme_font_size_override("font_size", 18)
	_record_lbl.add_theme_color_override("font_color", Color(0.84, 0.76, 0.62, 0.88))
	hdr.add_child(_record_lbl)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	outer.add_child(cols)

	# Left column: equipped slots
	var left_panel := PanelContainer.new()
	left_panel.theme_type_variation = &"CardPanel"
	left_panel.custom_minimum_size = Vector2(280, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left_panel)
	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_vb)
	var lh := Label.new()
	lh.text = "当前槽位"
	lh.add_theme_font_size_override("font_size", 18)
	lh.add_theme_color_override("font_color", Color(0.90, 0.78, 0.54))
	left_vb.add_child(lh)
	_slot_btns.clear()
	for i in _slot_defs.size():
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(0, 44)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_constant_override("h_separation", 8)
		b.focus_entered.connect(_on_slot_selected.bind(i))
		b.pressed.connect(_on_slot_activated.bind(i))
		left_vb.add_child(b)
		_slot_btns.append(b)

	# Middle column: candidates
	var mid_panel := PanelContainer.new()
	mid_panel.theme_type_variation = &"CardPanel"
	mid_panel.custom_minimum_size = Vector2(330, 0)
	mid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(mid_panel)
	var mid_vb := VBoxContainer.new()
	mid_vb.add_theme_constant_override("separation", 8)
	mid_panel.add_child(mid_vb)
	_cand_header = Label.new()
	_cand_header.text = "可选兵器"
	_cand_header.add_theme_font_size_override("font_size", 18)
	_cand_header.add_theme_color_override("font_color", Color(0.90, 0.78, 0.54))
	mid_vb.add_child(_cand_header)
	_cand_box = VBoxContainer.new()
	_cand_box.add_theme_constant_override("separation", 8)
	_cand_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_vb.add_child(_cand_box)

	# Right column: details & stat diff
	var right_panel := PanelContainer.new()
	right_panel.theme_type_variation = &"CardPanel"
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(right_panel)
	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vb)
	var detail_hdr := HBoxContainer.new()
	detail_hdr.add_theme_constant_override("separation", 14)
	right_vb.add_child(detail_hdr)
	var crest := Control.new()
	crest.custom_minimum_size = Vector2(88, 88)
	detail_hdr.add_child(crest)
	var crest_bg := TextureRect.new()
	crest_bg.texture = _tex_medallion
	crest_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crest.add_child(crest_bg)
	_detail_icon = TextureRect.new()
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_icon.offset_left = 12; _detail_icon.offset_right = -12; _detail_icon.offset_top = 12; _detail_icon.offset_bottom = -12
	crest.add_child(_detail_icon)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 3)
	detail_hdr.add_child(title_col)
	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 26)
	_detail_title.add_theme_color_override("font_color", Color(0.98, 0.89, 0.68))
	title_col.add_child(_detail_title)
	_detail_sub = Label.new()
	_detail_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_sub.add_theme_font_size_override("font_size", 15)
	_detail_sub.add_theme_color_override("font_color", Color(0.78, 0.72, 0.62))
	title_col.add_child(_detail_sub)
	_detail_passive = Label.new()
	_detail_passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_passive.add_theme_font_size_override("font_size", 18)
	_detail_passive.add_theme_color_override("font_color", Color(0.94, 0.80, 0.46))
	right_vb.add_child(_detail_passive)
	_detail_stats = VBoxContainer.new()
	_detail_stats.add_theme_constant_override("separation", 4)
	right_vb.add_child(_detail_stats)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(spacer)
	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 18)
	_detail_desc.add_theme_color_override("font_color", Color(0.88, 0.83, 0.74, 0.94))
	right_vb.add_child(_detail_desc)

	# Footer: controls hint + return button
	var ftr := HBoxContainer.new()
	outer.add_child(ftr)
	var hint := Label.new()
	hint.text = "方向键 / 鼠标切换槽位与藏品 · 回车 / 点击装备 · Esc / B 返回并自动保存"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.78, 0.71, 0.59, 0.86))
	ftr.add_child(hint)
	_close_btn = Button.new()
	_close_btn.text = "返 回"
	_close_btn.custom_minimum_size = Vector2(132, 42)
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.pressed.connect(_on_close_pressed)
	ftr.add_child(_close_btn)
	refresh_all(0, 0)

func get_initial_focus() -> Control:
	return _slot_btns[0] if not _slot_btns.is_empty() else _close_btn

func refresh_all(victories: int, attempts: int, is_gamepad: bool = false) -> void:
	_stats_text = "降伏 %d  /  入殿 %d" % [victories, attempts]
	if _record_lbl:
		_record_lbl.text = _stats_text
	_slot_defs[5]["label"] = "法印 · %s" % InputRegistry.get_prompt_label(&"skill_1", is_gamepad)
	_slot_defs[6]["label"] = "法印 · %s" % InputRegistry.get_prompt_label(&"skill_2", is_gamepad)
	_slot_defs[7]["label"] = "法印 · %s" % InputRegistry.get_prompt_label(&"skill_3", is_gamepad)
	_refresh_slot_labels()
	_rebuild_candidates(_selected_slot_row)

func _refresh_slot_labels() -> void:
	for i in _slot_defs.size():
		var sd: Dictionary = _slot_defs[i]
		var idx: int = int(sd["idx"])
		var cur_nm := "空"
		var cur_ic: Texture2D = null
		match String(sd["kind"]):
			"weapon":
				var w := _equipment.get_slot_weapon(idx)
				if w != null:
					cur_nm = w.display_name
					cur_ic = w.icon
			"item":
				var it := _inventory.get_slot_item(idx)
				if it != null:
					cur_nm = it.display_name
					cur_ic = it.icon
			"skill":
				var sk := _skills.get_skill_for_slot(SkillComponent.SLOT_KEYS[idx])
				if sk != null:
					cur_nm = sk.display_name
					cur_ic = sk.icon
		_slot_btns[i].icon = cur_ic
		_slot_btns[i].text = "%s：%s" % [String(sd["label"]), cur_nm]

func _on_slot_selected(row: int) -> void:
	_selected_slot_row = row
	_rebuild_candidates(row)

func _on_slot_activated(row: int) -> void:
	_selected_slot_row = row
	_rebuild_candidates(row)
	if not _cand_btns.is_empty():
		_cand_btns[0].grab_focus()

func _rebuild_candidates(row: int) -> void:
	for ch in _cand_box.get_children():
		_cand_box.remove_child(ch)
		ch.queue_free()
	_cand_btns.clear()
	var sd: Dictionary = _slot_defs[row]
	var kind := String(sd["kind"])
	var idx := int(sd["idx"])
	var in_tree := is_inside_tree()
	var left_path := _slot_btns[row].get_path() if in_tree else NodePath()

	if kind == "weapon":
		_cand_header.text = "可选兵器（%s）" % String(sd["label"])
		var cur_w := _equipment.get_slot_weapon(idx)
		for w in _catalog.weapons:
			var unlocked := _equipment.is_unlocked(w.id)
			var is_cur := cur_w != null and cur_w.id == w.id
			var tag := " [已装]" if is_cur else ("" if unlocked else " [未解锁]")
			var b := _make_cand_button("%s%s" % [w.display_name, tag], w.icon, left_path)
			b.focus_entered.connect(_show_weapon_detail.bind(w, cur_w, unlocked))
			b.mouse_entered.connect(_show_weapon_detail.bind(w, cur_w, unlocked))
			b.pressed.connect(_equip_weapon.bind(idx, w.id))
			if not unlocked:
				b.modulate = Color(0.68, 0.64, 0.60, 0.78)
			_cand_box.add_child(b)
			_cand_btns.append(b)
		if cur_w != null:
			_show_weapon_detail(cur_w, cur_w, true)
	elif kind == "item":
		_cand_header.text = "可选道具（%s）" % String(sd["label"])
		var cur_i := _inventory.get_slot_item(idx)
		for it in _catalog.items:
			var is_cur := cur_i != null and cur_i.id == it.id
			var tag := " [已装]" if is_cur else ""
			var b := _make_cand_button("%s ×%d%s" % [it.display_name, it.max_charges, tag], it.icon, left_path)
			b.focus_entered.connect(_show_item_detail.bind(it))
			b.mouse_entered.connect(_show_item_detail.bind(it))
			b.pressed.connect(_equip_item.bind(idx, it.id))
			_cand_box.add_child(b)
			_cand_btns.append(b)
		if cur_i != null:
			_show_item_detail(cur_i)
	else:
		_cand_header.text = "可选法印（%s）" % String(sd["label"])
		var cur_s := _skills.get_skill_for_slot(SkillComponent.SLOT_KEYS[idx])
		for sk in _catalog.get_active_seal_skills():
			var is_cur := cur_s != null and cur_s.id == sk.id
			var tag := " [已装]" if is_cur else ""
			var cost_t := "%d豆" % sk.focus_pip_cost if sk.focus_pip_cost > 0 else "免豆"
			var b := _make_cand_button("%s · %s%s" % [sk.display_name, cost_t, tag], sk.icon, left_path)
			b.focus_entered.connect(_show_skill_detail.bind(sk))
			b.mouse_entered.connect(_show_skill_detail.bind(sk))
			b.pressed.connect(_equip_skill.bind(idx, sk.id))
			_cand_box.add_child(b)
			_cand_btns.append(b)
		if cur_s != null:
			_show_skill_detail(cur_s)

	if in_tree and not _cand_btns.is_empty():
		var first_p := _cand_btns[0].get_path()
		for sb in _slot_btns:
			sb.focus_neighbor_right = first_p

func _make_cand_button(text_val: String, icon_tex: Texture2D, left_path: NodePath) -> Button:
	var b := Button.new()
	b.text = text_val
	b.icon = icon_tex
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 32)
	b.add_theme_constant_override("h_separation", 10)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 50)
	if not left_path.is_empty():
		b.focus_neighbor_left = left_path
	return b

func _equip_weapon(slot_idx: int, wid: StringName) -> void:
	if not _equipment.is_unlocked(wid):
		return
	if _equipment.equip_to_slot(slot_idx, wid):
		_refresh_slot_labels()
		_rebuild_candidates(_selected_slot_row)
		loadout_modified.emit()

func _equip_item(slot_idx: int, iid: StringName) -> void:
	if _inventory.equip_to_slot(slot_idx, iid):
		_refresh_slot_labels()
		_rebuild_candidates(_selected_slot_row)
		loadout_modified.emit()

func _equip_skill(slot_idx: int, sid: StringName) -> void:
	if _skills.equip_seal(slot_idx, sid):
		_refresh_slot_labels()
		_rebuild_candidates(_selected_slot_row)
		loadout_modified.emit()

func _clear_stats() -> void:
	for ch in _detail_stats.get_children():
		_detail_stats.remove_child(ch)
		ch.queue_free()

func _add_stat_diff(label_txt: String, val: float, ref_val: float, fmt: String = "%.0f", lower_is_better: bool = false, suffix: String = "") -> void:
	var row := HBoxContainer.new()
	var k := Label.new()
	k.text = label_txt
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_font_size_override("font_size", 18)
	k.add_theme_color_override("font_color", Color(0.82, 0.77, 0.68))
	row.add_child(k)
	var v := Label.new()
	var diff := val - ref_val
	var better := (diff < -0.005) if lower_is_better else (diff > 0.005)
	var worse := (diff > 0.005) if lower_is_better else (diff < -0.005)
	var mark := " ▲" if better else (" ▼" if worse else " •")
	v.text = (fmt % val) + suffix + mark
	v.add_theme_font_size_override("font_size", 18)
	v.add_theme_color_override("font_color", Color(0.56, 0.92, 0.68) if better else (Color(0.95, 0.56, 0.48) if worse else Color(0.94, 0.90, 0.80)))
	row.add_child(v)
	_detail_stats.add_child(row)

func _show_weapon_detail(w: WeaponData, cur_w: WeaponData, unlocked: bool) -> void:
	var ref := cur_w if cur_w != null else w
	if _detail_icon:
		_detail_icon.texture = w.icon
		_detail_icon.self_modulate = Color.WHITE if unlocked else Color(0.55, 0.52, 0.50, 0.78)
	_detail_title.text = w.display_name
	var sig := _catalog.get_skill(w.signature_skill_id)
	_detail_sub.text = "%s · 绝学「%s」%s" % [w.subtitle, sig.display_name if sig else "—", "" if unlocked else " · 🔒 未解锁"]
	_detail_passive.text = w.passive_label if unlocked else ("解锁条件：%s" % w.unlock_hint)
	_clear_stats()
	_add_stat_diff("轻击伤害（约实伤）", w.light_base_dmg / 3.0, ref.light_base_dmg / 3.0, "%.1f")
	_add_stat_diff("重击伤害（约实伤）", w.heavy_base_dmg / 3.0, ref.heavy_base_dmg / 3.0, "%.1f")
	_add_stat_diff("轻 / 重架势削减", w.light_base_posture, ref.light_base_posture, "%.0f", false, " / %.0f" % w.heavy_base_posture)
	_add_stat_diff("攻击距离", w.reach, ref.reach, "%.2f", false, " m")
	_add_stat_diff("格挡削血比例", w.guard_chip_ratio * 100.0, ref.guard_chip_ratio * 100.0, "%.0f", true, "%")
	_add_stat_diff("处决伤害倍率", w.execute_dmg_mult * 100.0, ref.execute_dmg_mult * 100.0, "%.0f", false, "%")
	_add_stat_diff("轻击耗精", w.stamina_light, ref.stamina_light, "%.0f", true)
	_detail_desc.text = w.description

func _show_item_detail(it: ItemData) -> void:
	if _detail_icon:
		_detail_icon.texture = it.icon
		_detail_icon.self_modulate = Color.WHITE
	_detail_title.text = it.display_name
	_detail_sub.text = "快捷香囊道具 · 每局入殿补满" if it.refill_on_reset else "快捷香囊道具"
	_detail_passive.text = "附带状态：%s（%.0f 秒）" % [it.status_to_apply.display_name, it.status_to_apply.duration] if it.status_to_apply != null else "瞬时回复类道具"
	_clear_stats()
	_add_stat_diff("单局可用次数", float(it.max_charges), float(it.max_charges), "%.0f")
	_add_stat_diff("使用冷却", it.cooldown, it.cooldown, "%.1f", false, " s")
	_add_stat_diff("生效前摇", it.apply_time, it.apply_time, "%.2f", false, " s")
	if it.heal_ratio > 0.0:
		_add_stat_diff("回复生命比例", it.heal_ratio * 100.0, it.heal_ratio * 100.0, "%.0f", false, "%")
	if it.stamina_restore > 0.0:
		_add_stat_diff("立复精力", it.stamina_restore, it.stamina_restore, "%.0f")
	_detail_desc.text = it.description

func _show_skill_detail(sk: SkillData) -> void:
	if _detail_icon:
		_detail_icon.texture = sk.icon
		_detail_icon.self_modulate = Color.WHITE
	_detail_title.text = "%s「%s」" % [sk.display_name, sk.seal_glyph]
	_detail_sub.text = "主动法印 · 可自由替换至三个印槽"
	var cost_txt := ("%d 颗禅意豆" % sk.focus_pip_cost) if sk.focus_pip_cost > 0 else "免禅意豆"
	_detail_passive.text = "消耗：%s · %s" % [cost_txt, ("精力 %.0f" % sk.stamina_cost) if sk.stamina_cost > 0.0 else "免精力"]
	_clear_stats()
	_add_stat_diff("调息冷却", sk.cooldown, sk.cooldown, "%.1f", false, " s")
	_add_stat_diff("招式时长", sk.duration, sk.duration, "%.2f", false, " s")
	if not sk.hit_events.is_empty():
		var ev := sk.hit_events[0]
		_add_stat_diff("基础伤害（约实伤）", ev.base_dmg / 3.0, ev.base_dmg / 3.0, "%.1f")
		_add_stat_diff("基础架势削减", ev.base_posture, ev.base_posture, "%.0f")
		_add_stat_diff("可破地面霸体", 1.0 if ev.breaks_ground_armor else 0.0, 1.0 if ev.breaks_ground_armor else 0.0, "%.0f")
	elif sk.ward_window > 0.0:
		_add_stat_diff("金莲弹反窗", sk.ward_window, sk.ward_window, "%.2f", false, " s")
		_add_stat_diff("弹反返还禅意", sk.ward_focus_refund, sk.ward_focus_refund, "%.1f", false, " 豆")
	_detail_desc.text = sk.description

func _on_close_pressed() -> void:
	closed.emit()
