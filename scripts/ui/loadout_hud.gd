class_name LoadoutHUD
extends Control

## Event-driven dark-wuxia HUD cluster crafted with alpha-transparent bronze medallions,
## chamfered weapon plaques, painted PNG artwork icons, and radial cooldown sweeps.
## Never polls gameplay state per frame.

const TEX_SLOT_MEDALLION := "res://assets/ui/frames/slot_ink_medallion.png"
const TEX_SLOT_ULT := "res://assets/ui/frames/slot_ult_medallion.png"
const TEX_SLOT_PLAQUE := "res://assets/ui/frames/slot_weapon_plaque.png"

const BUFF_ICON_PATHS := {
	&"agarwood_calm": "res://assets/ui/icons/items/agarwood_pill.png",
	&"cinnabar_edge": "res://assets/ui/icons/items/cinnabar_powder.png",
	&"vajra_body": "res://assets/ui/icons/items/vajra_talisman.png",
}

var _tex_medallion: Texture2D
var _tex_ult: Texture2D
var _tex_plaque: Texture2D
var _tex_cd_disc: Texture2D
var _tex_glow_disc: Texture2D
var _buff_icons: Dictionary = {}

var _buff_row: HBoxContainer
var _weapon_cards: Array[Dictionary] = []
var _item_cards: Array[Dictionary] = []
var _skill_cards: Dictionary = {} # StringName (slot_key) -> Dictionary
var _toast_panel: Control
var _toast_bg: TextureRect
var _toast_lbl: Label
var _toast_tween: Tween
var _focus_pips: int = 0
var _is_gamepad: bool = false
var _last_item_selected: int = -1
var _last_weapon_idx: int = -1

func setup(shared_theme: Theme) -> void:
	name = "LoadoutHUD"
	theme = shared_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_tex_medallion = _load_tex(TEX_SLOT_MEDALLION)
	_tex_ult = _load_tex(TEX_SLOT_ULT)
	_tex_plaque = _load_tex(TEX_SLOT_PLAQUE)
	_tex_cd_disc = _make_radial_disc_tex(Color(0.015, 0.011, 0.008, 0.78), 0.88, 0.96)
	_tex_glow_disc = _make_radial_disc_tex(Color(1.0, 0.84, 0.44, 0.36), 0.05, 0.92)
	_buff_icons.clear()
	for sid in BUFF_ICON_PATHS:
		var bt := _load_tex(String(BUFF_ICON_PATHS[sid]))
		if bt != null:
			_buff_icons[sid] = bt

	var margin := MarginContainer.new()
	margin.name = "SafeMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var root_box := Control.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root_box)

	# Bottom-left: floating icon + ink-underline active status buffs strip above HP bars
	_buff_row = HBoxContainer.new()
	_buff_row.name = "BuffRow"
	_buff_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_buff_row.offset_top = -220
	_buff_row.offset_bottom = -184
	_buff_row.offset_right = 480
	_buff_row.add_theme_constant_override("separation", 14)
	root_box.add_child(_buff_row)

	# Bottom-left: chamfered bronze weapon plaques + circular bronze item medallions
	var bl_row := HBoxContainer.new()
	bl_row.name = "WeaponAndBeltRow"
	bl_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bl_row.offset_top = -84
	bl_row.offset_bottom = 0
	bl_row.offset_right = 600
	bl_row.add_theme_constant_override("separation", 8)
	bl_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	root_box.add_child(bl_row)

	_weapon_cards.clear()
	for wi in 2:
		var wc := _make_weapon_card(wi)
		bl_row.add_child(wc["root"] as Control)
		_weapon_cards.append(wc)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 4)
	bl_row.add_child(spacer)

	_item_cards.clear()
	for ii in 3:
		var ic := _make_item_card(ii)
		bl_row.add_child(ic["root"] as Control)
		_item_cards.append(ic)

	# Bottom-right: 3 round bronze martial seal medallions + 1 enlarged gilded lotus signature seal
	var br_row := HBoxContainer.new()
	br_row.name = "SkillSealRow"
	br_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	br_row.offset_left = -418
	br_row.offset_right = 0
	br_row.offset_top = -126
	br_row.offset_bottom = 0
	br_row.add_theme_constant_override("separation", 10)
	br_row.alignment = BoxContainer.ALIGNMENT_END
	root_box.add_child(br_row)

	_skill_cards.clear()
	for skey in SkillComponent.SLOT_KEYS:
		var is_ult := skey == &"skill_ult"
		var sc := _make_skill_card(skey, is_ult)
		br_row.add_child(sc["root"] as Control)
		_skill_cards[skey] = sc

	# Center-bottom transient toast banner mounted over chamfered translucent plaque
	_toast_panel = Control.new()
	_toast_panel.name = "FeedbackToast"
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -190
	_toast_panel.offset_right = 190
	_toast_panel.offset_top = -168
	_toast_panel.offset_bottom = -114
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false
	_toast_bg = _make_tex_rect(_tex_plaque, TextureRect.STRETCH_SCALE)
	_toast_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_bg.self_modulate = Color(1.0, 0.94, 0.84, 0.90)
	_toast_panel.add_child(_toast_bg)
	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_lbl.offset_left = 26
	_toast_lbl.offset_right = -26
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 18)
	_style_outlined_label(_toast_lbl, 4)
	_toast_panel.add_child(_toast_lbl)
	root_box.add_child(_toast_panel)

	_ignore_mouse_recursive(self)
	_apply_safe_area(margin)
	set_input_device(false)

func _apply_safe_area(margin: MarginContainer) -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win := Rect2(Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size()))
	if win.size.x <= 0.0 or win.size.y <= 0.0:
		return
	var inner := safe.intersection(win)
	var to_ui := get_viewport_rect().size / win.size
	margin.add_theme_constant_override("margin_left", maxi(44, int((inner.position.x - win.position.x) * to_ui.x)))
	margin.add_theme_constant_override("margin_right", maxi(44, int((win.end.x - inner.end.x) * to_ui.x)))
	margin.add_theme_constant_override("margin_top", maxi(28, int((inner.position.y - win.position.y) * to_ui.y)))
	margin.add_theme_constant_override("margin_bottom", maxi(24, int((win.end.y - inner.end.y) * to_ui.y)))

func _make_weapon_card(slot_idx: int) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(154, 72)
	root.size_flags_vertical = Control.SIZE_SHRINK_END
	root.offset_transform_enabled = true
	root.pivot_offset_ratio = Vector2(0.5, 0.5)

	var frame := _make_tex_rect(_tex_plaque, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_top = 4
	frame.offset_bottom = -2
	root.add_child(frame)

	var glow := _make_tex_rect(_tex_glow_disc, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	glow.position = Vector2(10, 4)
	glow.size = Vector2(68, 64)
	glow.visible = false
	root.add_child(glow)

	var icon_rect := _make_tex_rect(null, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	icon_rect.position = Vector2(9, 2)
	icon_rect.size = Vector2(70, 64)
	root.add_child(icon_rect)

	var glyph := Label.new()
	glyph.position = Vector2(20, 14)
	glyph.size = Vector2(46, 40)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 24)
	glyph.visible = false
	_style_outlined_label(glyph, 4)
	root.add_child(glyph)

	var nm := Label.new()
	nm.position = Vector2(72, 22)
	nm.size = Vector2(68, 28)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 13)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.max_lines_visible = 1
	_style_outlined_label(nm, 3)
	root.add_child(nm)

	var key_lbl := Label.new()
	key_lbl.text = str(slot_idx + 1)
	key_lbl.position = Vector2(10, 4)
	key_lbl.size = Vector2(36, 18)
	key_lbl.add_theme_font_size_override("font_size", 12)
	key_lbl.add_theme_color_override("font_color", Color(0.95, 0.87, 0.68, 0.95))
	_style_outlined_label(key_lbl, 4)
	root.add_child(key_lbl)

	return {"root": root, "frame": frame, "glow": glow, "icon": icon_rect, "glyph": glyph, "name": nm, "key": key_lbl}

func _make_item_card(_slot_idx: int) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(78, 78)
	root.size_flags_vertical = Control.SIZE_SHRINK_END
	root.offset_transform_enabled = true
	root.pivot_offset_ratio = Vector2(0.5, 0.5)

	var frame := _make_tex_rect(_tex_medallion, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(frame)

	var glow := _make_tex_rect(_tex_glow_disc, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.offset_left = 8; glow.offset_right = -8; glow.offset_top = 8; glow.offset_bottom = -8
	glow.visible = false
	root.add_child(glow)

	var icon_rect := _make_tex_rect(null, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 12; icon_rect.offset_right = -12; icon_rect.offset_top = 11; icon_rect.offset_bottom = -13
	root.add_child(icon_rect)

	var glyph := Label.new()
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 24)
	glyph.visible = false
	_style_outlined_label(glyph, 4)
	root.add_child(glyph)

	var cd_radial := _make_radial_cd(9.0)
	root.add_child(cd_radial)

	var cd_lbl := Label.new()
	cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.add_theme_font_size_override("font_size", 18)
	cd_lbl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82))
	cd_lbl.visible = false
	_style_outlined_label(cd_lbl, 5)
	root.add_child(cd_lbl)

	var key_lbl := Label.new()
	key_lbl.position = Vector2(3, 1)
	key_lbl.size = Vector2(38, 18)
	key_lbl.add_theme_font_size_override("font_size", 12)
	key_lbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68, 0.96))
	_style_outlined_label(key_lbl, 4)
	root.add_child(key_lbl)

	var cnt := Label.new()
	cnt.position = Vector2(40, 50)
	cnt.size = Vector2(31, 24)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cnt.add_theme_font_size_override("font_size", 18)
	_style_outlined_label(cnt, 5)
	root.add_child(cnt)

	return {
		"root": root, "frame": frame, "glow": glow, "icon": icon_rect,
		"glyph": glyph, "key": key_lbl, "count": cnt, "cd_radial": cd_radial, "cd_lbl": cd_lbl,
	}

func _make_skill_card(_slot_key: StringName, is_ult: bool) -> Dictionary:
	var disc_sz := 104 if is_ult else 84
	var root := Control.new()
	root.custom_minimum_size = Vector2(disc_sz, disc_sz + 20)
	root.size_flags_vertical = Control.SIZE_SHRINK_END
	root.offset_transform_enabled = true
	root.pivot_offset_ratio = Vector2(0.5, 0.45)

	var disc := Control.new()
	disc.position = Vector2.ZERO
	disc.size = Vector2(disc_sz, disc_sz)
	root.add_child(disc)

	var frame := _make_tex_rect(_tex_ult if is_ult else _tex_medallion, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disc.add_child(frame)

	var glow := _make_tex_rect(_tex_glow_disc, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	var gpad := 10.0 if is_ult else 8.0
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.offset_left = gpad; glow.offset_right = -gpad; glow.offset_top = gpad; glow.offset_bottom = -gpad
	glow.visible = false
	disc.add_child(glow)

	var icon_rect := _make_tex_rect(null, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	var ipad := 16.0 if is_ult else 12.0
	icon_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = ipad; icon_rect.offset_right = -ipad; icon_rect.offset_top = ipad; icon_rect.offset_bottom = -ipad
	disc.add_child(icon_rect)

	var glyph := Label.new()
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 30 if is_ult else 25)
	glyph.visible = false
	_style_outlined_label(glyph, 4)
	disc.add_child(glyph)

	var cd_radial := _make_radial_cd(13.0 if is_ult else 9.0)
	disc.add_child(cd_radial)

	var cd_lbl := Label.new()
	cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.add_theme_font_size_override("font_size", 24 if is_ult else 20)
	cd_lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.84))
	cd_lbl.visible = false
	_style_outlined_label(cd_lbl, 5)
	disc.add_child(cd_lbl)

	var key_lbl := Label.new()
	key_lbl.position = Vector2(2, 1)
	key_lbl.size = Vector2(disc_sz - 4, 18)
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	key_lbl.add_theme_font_size_override("font_size", 13)
	key_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 0.96))
	_style_outlined_label(key_lbl, 4)
	disc.add_child(key_lbl)

	var cost_lbl := Label.new()
	cost_lbl.position = Vector2(0, disc_sz)
	cost_lbl.size = Vector2(disc_sz, 20)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 12)
	_style_outlined_label(cost_lbl, 4)
	root.add_child(cost_lbl)

	return {
		"root": root, "frame": frame, "glow": glow, "icon": icon_rect,
		"glyph": glyph, "key": key_lbl, "cost": cost_lbl,
		"cd_radial": cd_radial, "cd_lbl": cd_lbl,
		"accent": Color(0.92, 0.78, 0.44), "pip_cost": 0, "was_cd": false, "is_ult": is_ult,
	}

func set_input_device(is_gamepad: bool) -> void:
	_is_gamepad = is_gamepad
	if _weapon_cards.size() >= 2:
		(_weapon_cards[0]["key"] as Label).text = InputRegistry.get_prompt_label(&"weapon_slot_1", is_gamepad)
		(_weapon_cards[1]["key"] as Label).text = InputRegistry.get_prompt_label(&"weapon_slot_2", is_gamepad)
	for skey in _skill_cards:
		var c: Dictionary = _skill_cards[skey]
		(c["key"] as Label).text = InputRegistry.get_prompt_label(skey as StringName, is_gamepad)
	_refresh_item_keys()

func _refresh_item_keys() -> void:
	var use_txt := InputRegistry.get_prompt_label(&"item_use", _is_gamepad)
	var cyc_txt := InputRegistry.get_prompt_label(&"item_cycle", _is_gamepad)
	for i in _item_cards.size():
		var c: Dictionary = _item_cards[i]
		(c["key"] as Label).text = use_txt if i == _last_item_selected else (cyc_txt if i == (_last_item_selected + 1) % _item_cards.size() else "")

func on_loadout_slots_changed(main_w: WeaponData, sub_w: WeaponData, active_idx: int) -> void:
	var pair: Array[WeaponData] = [main_w, sub_w]
	for i in mini(2, _weapon_cards.size()):
		var w := pair[i]
		var c: Dictionary = _weapon_cards[i]
		var root := c["root"] as Control
		var frame := c["frame"] as TextureRect
		var glow := c["glow"] as TextureRect
		var icon_r := c["icon"] as TextureRect
		var glyph := c["glyph"] as Label
		var nm := c["name"] as Label
		var active := i == active_idx
		if w != null:
			var has_tex := w.icon != null
			icon_r.texture = w.icon
			icon_r.visible = has_tex
			glyph.visible = not has_tex
			glyph.text = w.short_glyph
			nm.text = w.display_name.get_slice("·", 0)
			frame.self_modulate = Color(1.14, 1.06, 0.92, 0.98) if active else Color(0.62, 0.58, 0.54, 0.68)
			icon_r.self_modulate = Color(1.16, 1.12, 1.08, 1.0) if active else Color(0.76, 0.73, 0.70, 0.78)
			glow.visible = active
			glow.self_modulate = Color(w.accent_color.r, w.accent_color.g, w.accent_color.b, 0.85)
			nm.add_theme_color_override("font_color", Color(0.99, 0.94, 0.82, 1.0) if active else Color(0.80, 0.75, 0.66, 0.78))
			root.offset_transform_scale = Vector2.ONE if active else Vector2(0.91, 0.91)
		if active and _last_weapon_idx >= 0 and _last_weapon_idx != active_idx:
			_pop_control(root, 1.09, Vector2.ONE)
	_last_weapon_idx = active_idx

func on_belt_changed(selected_idx: int, slots: Array[Dictionary]) -> void:
	var changed_sel := _last_item_selected >= 0 and _last_item_selected != selected_idx
	_last_item_selected = selected_idx
	for i in mini(slots.size(), _item_cards.size()):
		var s: Dictionary = slots[i]
		var c: Dictionary = _item_cards[i]
		var root := c["root"] as Control
		var frame := c["frame"] as TextureRect
		var glow := c["glow"] as TextureRect
		var icon_r := c["icon"] as TextureRect
		var glyph := c["glyph"] as Label
		var cnt := c["count"] as Label
		var cd_rad := c["cd_radial"] as TextureProgressBar
		var cd_lbl := c["cd_lbl"] as Label
		var sel := bool(s["selected"])
		var ch := int(s["charges"])
		var cd := float(s["cd"])
		var max_cd := maxf(0.01, float(s["max_cd"]))
		var col: Color = s["color"]
		var tex := s.get("icon", null) as Texture2D
		icon_r.texture = tex
		icon_r.visible = tex != null
		glyph.visible = tex == null
		glyph.text = String(s["glyph"])
		cnt.text = str(ch) if int(s["max_charges"]) > 0 else "—"
		var empty := ch <= 0
		frame.self_modulate = Color(1.14, 1.06, 0.90, 0.98) if sel else Color(0.66, 0.62, 0.58, 0.72)
		if empty:
			icon_r.self_modulate = Color(0.42, 0.40, 0.38, 0.52)
			glyph.add_theme_color_override("font_color", Color(0.46, 0.42, 0.38, 0.52))
			glow.visible = false
		else:
			icon_r.self_modulate = Color(1.06, 1.04, 1.02, 1.0) if sel else Color(0.76, 0.73, 0.70, 0.80)
			glyph.add_theme_color_override("font_color", col if sel else col.darkened(0.25))
			glow.visible = sel
			glow.self_modulate = Color(col.r, col.g, col.b, 0.52)
		cnt.add_theme_color_override("font_color", Color(0.72, 0.44, 0.38, 0.80) if empty else Color(0.98, 0.94, 0.84, 0.98))
		cd_rad.visible = cd > 0.02
		cd_lbl.visible = cd > 0.02
		if cd > 0.02:
			cd_rad.value = clampf(cd / max_cd, 0.0, 1.0) * 100.0
			cd_lbl.text = "%.1f" % cd
		var rest_sc := Vector2(1.04, 1.04) if sel else Vector2(0.89, 0.89)
		if sel and changed_sel:
			_pop_control(root, 1.13, rest_sc)
		else:
			root.offset_transform_scale = rest_sc
	_refresh_item_keys()

func on_skills_changed(slots: Array[Dictionary]) -> void:
	for s in slots:
		var skey: StringName = s["slot_key"]
		if not _skill_cards.has(skey):
			continue
		var c: Dictionary = _skill_cards[skey]
		c["accent"] = s["color"]
		c["pip_cost"] = int(s["pip_cost"])
		var tex := s.get("icon", null) as Texture2D
		var icon_r := c["icon"] as TextureRect
		var glyph := c["glyph"] as Label
		icon_r.texture = tex
		icon_r.visible = tex != null
		glyph.visible = tex == null
		glyph.text = String(s["glyph"])
		on_skill_cooldown_tick(skey, float(s["cd"]), float(s["max_cd"]))
	_refresh_skill_affordance()

func on_skill_cooldown_tick(slot_key: StringName, remaining: float, duration: float) -> void:
	if not _skill_cards.has(slot_key):
		return
	var c: Dictionary = _skill_cards[slot_key]
	var rad := c["cd_radial"] as TextureProgressBar
	var lbl := c["cd_lbl"] as Label
	var active_cd := remaining > 0.02
	rad.visible = active_cd
	lbl.visible = active_cd
	if active_cd:
		rad.value = clampf(remaining / maxf(0.01, duration), 0.0, 1.0) * 100.0
		lbl.text = "%d" % int(ceilf(remaining)) if remaining >= 1.0 else "%.1f" % remaining
	elif bool(c["was_cd"]):
		_pop_control(c["root"] as Control, 1.13, Vector2.ONE)
	c["was_cd"] = active_cd
	_refresh_skill_affordance()

func on_focus_changed(value: float) -> void:
	var pips := int(floor(value + 0.0001))
	if pips == _focus_pips:
		return
	var gained := pips > _focus_pips
	_focus_pips = pips
	_refresh_skill_affordance(gained)

func _refresh_skill_affordance(pulse_ready := false) -> void:
	for skey in _skill_cards:
		var c: Dictionary = _skill_cards[skey]
		var cost := int(c["pip_cost"])
		var in_cd := bool(c["was_cd"])
		var has_pips := _focus_pips >= cost
		var ready := has_pips and not in_cd
		var accent: Color = c["accent"]
		var is_ult := bool(c["is_ult"])
		var frame := c["frame"] as TextureRect
		var glow := c["glow"] as TextureRect
		var icon_r := c["icon"] as TextureRect
		var glyph := c["glyph"] as Label
		var cost_lbl := c["cost"] as Label
		if cost <= 0:
			cost_lbl.text = "免豆"
		elif has_pips:
			cost_lbl.text = "◆%d豆" % cost
		else:
			cost_lbl.text = "缺 %d/%d" % [_focus_pips, cost]
		if ready:
			frame.self_modulate = Color(1.18, 1.10, 0.92, 1.0) if is_ult else Color(1.08, 1.04, 0.95, 0.98)
			icon_r.self_modulate = Color(1.06, 1.05, 1.02, 1.0)
			glyph.add_theme_color_override("font_color", accent)
			glow.visible = true
			glow.self_modulate = Color(accent.r, accent.g, accent.b, 0.82 if is_ult else 0.44)
		else:
			frame.self_modulate = Color(0.62, 0.58, 0.54, 0.78)
			icon_r.self_modulate = Color(0.50, 0.47, 0.44, 0.70)
			glyph.add_theme_color_override("font_color", Color(0.50, 0.46, 0.42, 0.58))
			glow.visible = false
		cost_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58, 0.98) if has_pips else Color(0.84, 0.56, 0.46, 0.86))
		if pulse_ready and ready and cost > 0 and _focus_pips == cost:
			_pop_control(c["root"] as Control, 1.12, Vector2.ONE)

func on_statuses_changed(entries: Array[Dictionary]) -> void:
	for ch in _buff_row.get_children():
		ch.queue_free()
	for e in entries:
		var col: Color = e["color"]
		var sid: StringName = e["id"]
		var wrap := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.022, 0.016, 0.46)
		sb.border_color = col
		sb.border_width_bottom = 2
		sb.border_width_top = 0
		sb.border_width_left = 0
		sb.border_width_right = 0
		sb.content_margin_left = 6.0
		sb.content_margin_right = 8.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		wrap.add_theme_stylebox_override("panel", sb)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(hb)
		if _buff_icons.has(sid):
			var bi := _make_tex_rect(_buff_icons[sid] as Texture2D, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
			bi.custom_minimum_size = Vector2(24, 24)
			bi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(bi)
		var lbl := Label.new()
		lbl.text = "%s %ds" % [String(e["name"]), maxi(1, int(ceilf(float(e["remaining"]))))]
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", col.lightened(0.28))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_outlined_label(lbl, 4)
		hb.add_child(lbl)
		_buff_row.add_child(wrap)

func show_toast(text: String, color: Color = Color(0.96, 0.86, 0.62), hold_sec: float = 1.55) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = text
	_toast_lbl.add_theme_color_override("font_color", color)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_interval(hold_sec)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.34)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)

func _pop_control(ctrl: Control, peak: float, rest_scale: Vector2 = Vector2.ONE) -> void:
	if not is_inside_tree():
		return
	ctrl.offset_transform_scale = Vector2(peak, peak)
	var tw := create_tween()
	tw.tween_property(ctrl, "offset_transform_scale", rest_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _make_radial_cd(inset: float) -> TextureProgressBar:
	var bar := TextureProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_left = inset
	bar.offset_right = -inset
	bar.offset_top = inset
	bar.offset_bottom = -inset
	bar.nine_patch_stretch = true
	bar.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.step = 0.5
	bar.texture_progress = _tex_cd_disc
	bar.visible = false
	return bar

static func _make_tex_rect(tex: Texture2D, stretch: TextureRect.StretchMode) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = stretch
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return tr

static func _style_outlined_label(lbl: Label, outline_px: int) -> void:
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.014, 0.010, 0.94))
	lbl.add_theme_constant_override("outline_size", outline_px)

static func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

static func _make_radial_disc_tex(tint: Color, inner_stop: float, outer_stop: float) -> GradientTexture2D:
	var gt := GradientTexture2D.new()
	gt.width = 96
	gt.height = 96
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, inner_stop, outer_stop, 1.0])
	g.colors = PackedColorArray([tint, tint, Color(tint.r, tint.g, tint.b, 0.0), Color(tint.r, tint.g, tint.b, 0.0)])
	gt.gradient = g
	return gt

static func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in node.get_children():
		_ignore_mouse_recursive(ch)
