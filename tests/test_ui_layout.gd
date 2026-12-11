extends SceneTree

## Headless verification (game-ui-ux + godot-ui-control): LoadoutHUD and LoadoutMenu remain strictly inside
## the viewport across 16:9 (1280x720, 1920x1080), 21:9 (2560x1080), and 16:10 (1920x1205) sizes,
## and LoadoutMenu holds valid gamepad focus upon push and restores previous focus cleanly on pop.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1080),
	Vector2i(1920, 1205),
]

func _initialize() -> void:
	InputRegistry.ensure_actions()
	var cat := load(LoadoutCatalog.DEFAULT_PATH) as LoadoutCatalog
	cat.index(true)
	var th := WumianThemeFactory.create_theme(null)
	var failed: int = 0

	for sz in SIZES:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)

		var eq := EquipmentComponent.new(); vp.add_child(eq); eq.setup(cat)
		var inv := InventoryComponent.new(); vp.add_child(inv); inv.setup(cat)
		var sk := SkillComponent.new(); vp.add_child(sk); sk.setup(cat)
		var st := StatusEffectComponent.new(); vp.add_child(st)

		var hud := LoadoutHUD.new()
		vp.add_child(hud)
		hud.setup(th)
		eq.loadout_slots_changed.connect(hud.on_loadout_slots_changed)
		inv.belt_changed.connect(hud.on_belt_changed)
		sk.skills_changed.connect(hud.on_skills_changed)
		st.statuses_changed.connect(hud.on_statuses_changed)
		eq.push_snapshot(); inv.push_snapshot(); sk.push_snapshot(); st.push_snapshot()

		var under_screen := Control.new()
		under_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vp.add_child(under_screen)
		var under_btn := Button.new()
		under_btn.text = "入 殿"
		under_btn.focus_mode = Control.FOCUS_ALL
		under_screen.add_child(under_btn)

		var menu := LoadoutMenu.new()
		vp.add_child(menu)
		menu.setup(th, cat, eq, inv, sk)

		var stack := ScreenStack.new()
		stack.push(under_screen, under_btn)
		stack.push(menu, menu.get_initial_focus())
		await process_frame
		await process_frame

		var screen := Rect2(Vector2(-1.0, -1.0), Vector2(sz) + Vector2(2.0, 2.0))
		for root_ctrl in [hud, menu]:
			for node in (root_ctrl as Control).find_children("*", "Control", true, false):
				var c := node as Control
				if c.is_visible_in_tree() and c.get_global_rect().size.length_squared() > 0.0:
					if not screen.encloses(c.get_global_rect()):
						failed += 1
						printerr("FAIL [ui %s]: %s off-screen rect=%s" % [sz, root_ctrl.get_path_to(c), c.get_global_rect()])

		if vp.gui_get_focus_owner() == null:
			failed += 1
			printerr("FAIL [ui %s]: nothing focused when LoadoutMenu opened" % sz)
		if under_screen.focus_behavior_recursive != Control.FOCUS_BEHAVIOR_DISABLED:
			failed += 1
			printerr("FAIL [ui %s]: underlying screen focus not trapped" % sz)
		stack.pop(under_btn)
		if vp.gui_get_focus_owner() != under_btn:
			failed += 1
			printerr("FAIL [ui %s]: previous button focus not restored on pop" % sz)
		vp.free()

	print("TEST_UI_LAYOUT: %d failed across %d resolutions" % [failed, SIZES.size()])
	quit(1 if failed > 0 else 0)
