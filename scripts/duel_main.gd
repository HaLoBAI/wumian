extends Node3D

var _sfx: SfxBank
var _vfx: VfxManager
var _arena: ArenaBuilder
var _hero: HeroController
var _boss: BossController
var _cam: Camera3D

var _phase := "title" # title | playing | paused | victory | defeat
var _locked := true
var _clock := 0.0
var _dawn := 0.0
var _hitstop := 0.0
var _hitstop_max := 0.01
var _hitstop_in_freeze := false
var _hitstop_hero_spd := 1.0
var _hitstop_boss_spd := 1.0
var _slowmo := 0.0

# Persisted graphics & feel configuration (user://settings.cfg)
const SETTINGS_PATH := "user://settings.cfg"
const SCALE_CHOICES: Array[float] = [0.50, 0.58, 0.67, 0.75, 0.85, 1.00]
const FPS_CHOICES: Array[int] = [0, 120, 90, 60]
const VOL_CHOICES: Array[float] = [0.0, 0.20, 0.40, 0.60, 0.75, 0.90, 1.00]
const PRESET_NAMES: Array[String] = ["流 畅", "中", "高", "极 致", "自定义"]
var _gfx := {
	"preset": 2,       # 0=Low 1=Med 2=High (default: >2K QHD FSR-upscaled to fullscreen Retina) 3=Ultra 4=Custom
	"scale_idx": 2,    # 0.67 -> ~2573x1615 on 3840x2410 (auto 1.00 on <=1080p monitors)
	"msaa": 1,         # 0=Off 1=FXAA 2=2x MSAA 3=4x MSAA
	"shadow": 2,       # 0=Low(1024/1) 1=Med(2048/2) 2=High(2048/2 soft) 3=Ultra(4096/4 soft)
	"ssao": 0,         # 0=Off (locks 60+ FPS at >2K FSR fullscreen) 1=Med(half-res) 2=High(full-res)
	"glow": true,
	"sharpen": true,
	"display_mode": 0, # 0=Fullscreen 1=Window 1080p 2=Window 900p
	"fps_idx": 0,      # 0=Uncapped 1=120 2=90 3=60
	"vsync": false,
	"hitstop": 1,      # 0=Off 1=Brisk(0.55x) 2=Standard(1.0x)
	"show_fps": false,
	"music_vol_idx": 4, # 75% default (squared gain curve -> comfortable headroom under parry SFX)
	"sfx_vol_idx": 6,   # 100% default
}
var _sharp_rect: ColorRect
var _fps_lbl: Label
var _fps_accum := 0.0
var _fps_frames := 0
var _settings_layer: Control
var _settings_return_phase := "title"
var _loadout_store: LoadoutStore = LoadoutStore.new()
var _loadout_data: Dictionary = {}
var _screen_stack: ScreenStack = ScreenStack.new()
var _ui_theme: Theme
var _loadout_hud: LoadoutHUD
var _loadout_menu: LoadoutMenu
var _loadout_return_phase := "title"
var _title_start_btn: Button
var _end_unlock_lbl: Label
var _pad_lt_used_chord := false
var _skip_loadout_save := false
var _settings_btns: Array[Button] = []
var _settings_idx := 0
var _settings_val_lbls: Dictionary = {}
var _settings_res_lbl: Label
var _splash_layer: CanvasLayer
var _splash_rect: TextureRect
var _splash_active := false
var _splash_t := 0.0

var _cam_yaw := PI
var _cam_pitch := 0.055
var _cam_pos := Vector3(0.82, 1.80, 9.55)
var _cam_look := Vector3(0.0, 1.94, -1.25)
var _cam_kick := Vector3.ZERO
var _cam_fov_offset := 0.0
var _cam_roll := 0.0
var _shake := 0.0
const BASE_FOV := 43.0

# Minimalist dark-action HUD (zero debug/AI/tutorial clutter)
var _hud_root: Control
var _title_layer: Control
var _pause_layer: Control
var _end_layer: Control
var _cine_bar_top: ColorRect
var _cine_bar_bot: ColorRect
var _cine_bar_a := 0.0
var _ink_slash_rect: ColorRect
var _ink_slash_mat: ShaderMaterial
var _ink_slash_str := 0.0
var _ink_slash_inv := 0.0
var _ink_slash_decay := 3.0
var _end_title: Label
var _end_wanbai_rect: TextureRect
var _tex_defeat_wanbai: Texture2D
var _tex_victory_jibai: Texture2D
var _end_retry_btn: Button
var _end_anim_t := 0.0
var _end_delay_t := 0.0
var _end_is_defeat := false
var _boss_hp_fill: ColorRect
var _boss_hp_trail: ColorRect
var _boss_invuln_frame: Panel
var _boss_posture_fill: ColorRect
var _pause_buttons: Array[Button] = []
var _pause_idx := 0
var _pause_hint_lbl: Label
var _invuln_frame_a := 0.0

# Input device tracking (zero-latency mouse + full Soulsborne gamepad support)
const BLOCK_SRC_MOUSE := 1
const BLOCK_SRC_KEY := 2
const BLOCK_SRC_PAD := 4
const JOY_DEADZONE_MOVE := 0.16
const JOY_DEADZONE_LOOK := 0.15
const JOY_TRIG_ON := 0.45
const JOY_TRIG_OFF := 0.25
var _block_mask := 0
var _active_joy_id := -1
var _using_gamepad := false
var _pad_lt_down := false
var _pad_rt_down := false
var _pad_b_held := false
var _pad_sprint_toggle := false
var _pad_menu_nav_dir := 0
var _pad_menu_nav_cd := 0.0
var _rumble_prio := 0
var _rumble_timer := 0.0
var _hero_hp_fill: ColorRect
var _hero_hp_trail: ColorRect
var _hero_stam_fill: ColorRect
var _gourd_dots: Array[ColorRect] = []
var _focus_dots: Array[Panel] = []
var _focus_pulse := 0.0
var _tele_dot_timer := 0.0
var _tele_dot_peril := false
var _weap_staff_lbl: Label
var _weap_blade_lbl: Label
var _lock_dot: ColorRect
var _exec_mark: Control
var _vignette_flash: ColorRect
var _flash_color := Color(0, 0, 0, 0)
var _boss_trail_ratio := 1.0
var _hero_trail_ratio := 1.0
var _serif_font: Font

# Choreographed cinematic states: player execution (断线绝杀) & caught-in-ultimate grab (提魂绞杀)
var _exec_active := false
var _exec_t := 0.0
var _exec_step := 0
var _exec_origin := Vector3.ZERO
var _exec_fwd := Vector3.FORWARD
var _exec_skid_last := Vector3.ZERO
var _exec_skid_step := 0

var _grab_active := false
var _grab_t := 0.0
var _grab_step := 0
var _grab_center := Vector3.ZERO
var _grab_dir := Vector3.FORWARD
var _grab_boss_start_pos := Vector3.ZERO
var _grab_boss_start_y := 2.48
var _grab_fountain_mask := 0
var _grab_drop_y := 0.92

var _defeat_cg_active := false
var _defeat_cg_t := 0.0
var _defeat_cg_step := 0
var _defeat_cg_dir := Vector3.FORWARD
var _defeat_cg_boss_origin := Vector3.ZERO
var _defeat_cg_boss_reel := Vector3.ZERO
var _defeat_cg_hero_pos := Vector3.ZERO
var _defeat_cg_was_kneel := false

# Choreographed 4-beat 「独臂断魂」 (One-Armed Swordsman, 1969 homage) weapon ultimate
var _oau_active := false
var _oau_t := 0.0
var _oau_step := 0
var _oau_spent := 2
var _oau_mult := 1.0
var _oau_dir := Vector3.FORWARD
var _oau_start_pos := Vector3.ZERO
var _oau_cross_start := Vector3.ZERO
var _oau_cross_end := Vector3.ZERO
var _oau_mark_pos := Vector3.ZERO
var _oau_connected := false
var _oau_skid_mask := 0

var _ult_counter_active := false
var _ult_counter_t := 0.0
var _ult_counter_step := 0
var _uc_start := Vector3.ZERO
var _uc_end := Vector3.ZERO
var _uc_dir := Vector3.FORWARD
var _uc_boss_pos := Vector3.ZERO
var _uc_boss_y := 0.0
var _ult_lane_dir := Vector3.ZERO
var _ult_lane_resolved := false
var _ult_missed_dodge := false
var _resolved_swing_uid := -1

# Optional CLI QA screenshot harness (inactive during normal play)
var _qa_out := ""
var _qa_combat := false
var _qa_elapsed := 0.0
var _qa_triggered := false

func _ready() -> void:
	# Uncap framerate fully to exploit native Metal 4.0 hardware throughput with zero visual quality reduction
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_parse_qa_args()
	_serif_font = SystemFont.new()
	(_serif_font as SystemFont).font_names = PackedStringArray(["Songti SC", "STSong", "Noto Serif CJK SC", "SimSun", "Georgia", "serif"])

	_sfx = SfxBank.new()
	add_child(_sfx)

	_vfx = VfxManager.new()
	add_child(_vfx)

	_arena = ArenaBuilder.new()
	add_child(_arena)
	_arena.build(_vfx.get_ember_texture(), _vfx.get_smoke_texture())

	_cam = Camera3D.new()
	_cam.fov = BASE_FOV
	_cam.near = 0.1
	_cam.far = 160.0
	add_child(_cam)
	_cam.current = true

	InputRegistry.ensure_actions()
	_hero = HeroController.new()
	add_child(_hero)
	_hero.setup(_sfx, _vfx)
	_hero.strike_triggered.connect(_on_hero_strike)
	_hero.dodged.connect(_on_hero_dodged)
	_hero.healed.connect(_on_hero_healed)
	_hero.miracle_saved.connect(_on_hero_miracle)
	_hero.died.connect(_on_hero_died)
	_hero.weapon_changed.connect(_on_weapon_changed)
	_hero.ward_parried.connect(_on_hero_ward_parried)
	_hero.one_arm_ult_started.connect(_start_one_arm_ult)
	_hero.skill_impact_fx.connect(_trigger_ink_slash)
	_load_persistent_loadout()

	_boss = BossController.new()
	add_child(_boss)
	_boss.setup(_sfx, _vfx)
	_boss.attack_hit_check.connect(_on_boss_hit_check)
	_boss.blade_hit_check.connect(_on_boss_blade_hit_check)
	_boss.camera_punch.connect(_punch_camera)
	_boss.ult_started.connect(_on_boss_ult_started)
	_boss.ult_line_hit.connect(_on_boss_ult_line_hit)
	_boss.ult_cage_snap.connect(_on_boss_ult_cage_snap)
	_boss.phase2_started.connect(_on_boss_phase2)
	_boss.posture_broken.connect(_on_boss_posture_broken)
	_boss.defeated.connect(_on_boss_defeated)
	_boss.telegraph_flashed.connect(_on_boss_telegraph_flashed)

	_reset_duel(false)
	_load_graphics_settings()
	_build_minimal_ui()
	_apply_graphics_settings(false)
	_build_boot_splash()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var connected_pads := Input.get_connected_joypads()
	if not connected_pads.is_empty():
		_active_joy_id = connected_pads[0]

	if _qa_out != "":
		_dismiss_boot_splash()
		_begin_duel(false)

func _trigger_hitstop(dur: float) -> void:
	var mode := int(_gfx.get("hitstop", 1))
	if mode <= 0 or dur <= 0.0:
		return
	var mult := 0.42 if mode == 1 else 1.0
	var scaled := dur * mult
	if scaled <= 0.008:
		return
	if not _hitstop_in_freeze:
		_hitstop_in_freeze = true
		_hitstop_hero_spd = _hero._pace_sm if _hero and _hero.is_attacking() else (_hero._anim.speed_scale if (_hero and _hero._anim) else 1.0)
		_hitstop_boss_spd = _boss._anim.speed_scale if (_boss and _boss._anim) else 1.0
		if _hero:
			_hero.anim_frozen = true
	_hitstop = maxf(_hitstop, scaled)
	_hitstop_max = maxf(_hitstop_max, _hitstop)
	var min_spd := 0.48 if mode == 1 else 0.16
	if _hero and _hero._anim:
		_hero._anim.speed_scale = min_spd
	if _boss and _boss._anim:
		_boss._anim.speed_scale = min_spd

func _end_hitstop() -> void:
	if not _hitstop_in_freeze:
		return
	_hitstop_in_freeze = false
	_hitstop_max = 0.01
	if _hero:
		_hero.anim_frozen = false
		if _hero._anim:
			_hero._anim.speed_scale = _hitstop_hero_spd
	if _boss and _boss._anim:
		_boss._anim.speed_scale = _hitstop_boss_spd

func _set_preset_values(preset: int) -> void:
	var scr := DisplayServer.screen_get_size()
	var small_scr := scr.x > 0 and scr.x <= 1920
	_gfx["preset"] = clampi(preset, 0, 3)
	match int(_gfx["preset"]):
		0: # 流畅
			_gfx["scale_idx"] = 2 if small_scr else 0
			_gfx["msaa"] = 0
			_gfx["shadow"] = 0
			_gfx["ssao"] = 0
			_gfx["glow"] = false
			_gfx["sharpen"] = true
		1: # 中
			_gfx["scale_idx"] = 3 if small_scr else 1
			_gfx["msaa"] = 1
			_gfx["shadow"] = 1
			_gfx["ssao"] = 0
			_gfx["glow"] = true
			_gfx["sharpen"] = true
		2: # 高（默认：兼顾超清质感与稳态 60+ 帧流畅）
			_gfx["scale_idx"] = 5 if small_scr else 2
			_gfx["msaa"] = 1
			_gfx["shadow"] = 2
			_gfx["ssao"] = 0
			_gfx["glow"] = true
			_gfx["sharpen"] = true
		3: # 极致
			_gfx["scale_idx"] = 5
			_gfx["msaa"] = 3
			_gfx["shadow"] = 3
			_gfx["ssao"] = 2
			_gfx["glow"] = true
			_gfx["sharpen"] = true

func _load_graphics_settings() -> void:
	_set_preset_values(2)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in _gfx.keys():
		if cfg.has_section_key("graphics", String(k)):
			_gfx[k] = cfg.get_value("graphics", String(k), _gfx[k])
	_gfx["preset"] = clampi(int(_gfx["preset"]), 0, 4)
	_gfx["scale_idx"] = clampi(int(_gfx["scale_idx"]), 0, SCALE_CHOICES.size() - 1)
	_gfx["msaa"] = clampi(int(_gfx["msaa"]), 0, 3)
	_gfx["shadow"] = clampi(int(_gfx["shadow"]), 0, 3)
	_gfx["ssao"] = clampi(int(_gfx["ssao"]), 0, 2)
	_gfx["display_mode"] = clampi(int(_gfx["display_mode"]), 0, 2)
	_gfx["fps_idx"] = clampi(int(_gfx["fps_idx"]), 0, FPS_CHOICES.size() - 1)
	_gfx["hitstop"] = clampi(int(_gfx["hitstop"]), 0, 2)
	_gfx["music_vol_idx"] = clampi(int(_gfx["music_vol_idx"]), 0, VOL_CHOICES.size() - 1)
	_gfx["sfx_vol_idx"] = clampi(int(_gfx["sfx_vol_idx"]), 0, VOL_CHOICES.size() - 1)

func _save_graphics_settings() -> void:
	var cfg := ConfigFile.new()
	for k in _gfx.keys():
		cfg.set_value("graphics", String(k), _gfx[k])
	cfg.save(SETTINGS_PATH)

func _apply_graphics_settings(apply_window := true) -> void:
	var vp := get_viewport()
	var sc: float = SCALE_CHOICES[clampi(int(_gfx["scale_idx"]), 0, SCALE_CHOICES.size() - 1)]
	var msaa_i := int(_gfx["msaa"])
	var shadow_i := int(_gfx["shadow"])
	var ssao_i := int(_gfx["ssao"])
	var glow_on := bool(_gfx["glow"])
	var sharpen_on := bool(_gfx["sharpen"])
	if vp:
		vp.msaa_3d = Viewport.MSAA_2X if msaa_i == 2 else (Viewport.MSAA_4X if msaa_i >= 3 else Viewport.MSAA_DISABLED)
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if msaa_i == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
		if sc < 0.99:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = sc
			vp.fsr_sharpness = 0.28 if sharpen_on else 1.75
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
	# When FSR is active, it performs RCAS sharpening natively; disable the redundant full-res CanvasLayer copy pass
	if _sharp_rect:
		_sharp_rect.visible = sharpen_on and sc >= 0.99
	var sh_sizes: Array[int] = [1024, 2048, 2048, 4096]
	var sh_quals: Array[int] = [
		RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
	]
	RenderingServer.directional_shadow_atlas_set_size(sh_sizes[shadow_i], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(sh_quals[shadow_i])
	if ssao_i == 1:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	elif ssao_i >= 2:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 2, 50.0, 300.0)
	var vfx_scales: Array[float] = [0.50, 0.72, 0.88, 1.00, 0.88]
	var mist_scales: Array[float] = [0.35, 0.60, 0.80, 1.00, 0.80]
	var pi := clampi(int(_gfx["preset"]), 0, 4)
	if _arena:
		_arena.apply_quality(shadow_i, ssao_i, glow_on, mist_scales[pi], vfx_scales[pi])
	if _vfx:
		_vfx.apply_quality(vfx_scales[pi], shadow_i >= 3)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(_gfx["vsync"]) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_CHOICES[clampi(int(_gfx["fps_idx"]), 0, FPS_CHOICES.size() - 1)]
	if _fps_lbl:
		_fps_lbl.visible = bool(_gfx["show_fps"])
	if _sfx:
		_sfx.set_music_volume(VOL_CHOICES[clampi(int(_gfx["music_vol_idx"]), 0, VOL_CHOICES.size() - 1)])
		_sfx.set_sfx_volume(VOL_CHOICES[clampi(int(_gfx["sfx_vol_idx"]), 0, VOL_CHOICES.size() - 1)])
	var cli_args := OS.get_cmdline_args()
	var cli_windowed := ("--windowed" in cli_args) or ("-w" in cli_args)
	if apply_window or not cli_windowed:
		var dm := int(_gfx["display_mode"])
		if dm == 0:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			var target_sz := Vector2i(1920, 1080) if dm == 1 else Vector2i(1440, 810)
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(target_sz)
			var scr_pos := DisplayServer.screen_get_position()
			var scr_sz := DisplayServer.screen_get_size()
			DisplayServer.window_set_position(scr_pos + (scr_sz - target_sz) / 2)
	_refresh_settings_labels()

func _load_persistent_loadout() -> void:
	if _hero == null or _hero.catalog == null:
		return
	var loaded := _loadout_store.load_save(_hero.catalog)
	if loaded.is_empty():
		_loadout_data = _loadout_store.make_default(_hero.catalog)
	else:
		_loadout_data = loaded
	_hero.equipment.apply_saved(
		LoadoutStore.strings_to_sn_array(_loadout_data["unlocked_weapons"] as Array),
		LoadoutStore.strings_to_sn_array(_loadout_data["equipped_weapons"] as Array),
		int(_loadout_data.get("active_weapon_slot", 0))
	)
	_hero.inventory.apply_saved(LoadoutStore.strings_to_sn_array(_loadout_data["equipped_items"] as Array))
	_hero.skills.apply_saved(LoadoutStore.strings_to_sn_array(_loadout_data["equipped_skills"] as Array))

func _save_persistent_loadout() -> void:
	if _skip_loadout_save or _qa_out != "" or _hero == null or _hero.equipment == null:
		return
	var st: Dictionary = _loadout_data.get("stats", {"victories": 0, "attempts": 0}) as Dictionary
	var unlocked: Array[String] = []
	for w in _hero.equipment.unlocked_ids:
		unlocked.append(String(w))
	var eq_w: Array[String] = []
	for w in _hero.equipment.slot_ids:
		eq_w.append(String(w))
	var eq_i: Array[String] = []
	for it in _hero.inventory.belt_ids:
		eq_i.append(String(it))
	var eq_s: Array[String] = []
	for sk in _hero.skills.seal_ids:
		eq_s.append(String(sk))
	_loadout_data = {
		"version": LoadoutStore.SAVE_VERSION,
		"unlocked_weapons": unlocked,
		"equipped_weapons": eq_w,
		"active_weapon_slot": _hero.equipment.active_idx,
		"equipped_items": eq_i,
		"equipped_skills": eq_s,
		"stats": {
			"victories": int(st.get("victories", 0)),
			"attempts": int(st.get("attempts", 0)),
		},
	}
	var err := _loadout_store.save_atomic(_loadout_data)
	if err != OK and _loadout_hud != null:
		_loadout_hud.show_toast("配装保存失败 (%d)" % err, Color(0.95, 0.48, 0.40), 2.4)

func _open_loadout(return_phase: String) -> void:
	if _loadout_menu == null:
		return
	_loadout_return_phase = return_phase
	if return_phase == "playing":
		_phase = "paused"
		_clear_held_inputs()
		_stop_rumble()
		if _sfx:
			_sfx.set_bgm_duck(-8.5, 0.24)
	var st: Dictionary = _loadout_data.get("stats", {"victories": 0, "attempts": 0}) as Dictionary
	_loadout_menu.refresh_all(int(st.get("victories", 0)), int(st.get("attempts", 0)), _using_gamepad)
	_screen_stack.clear()
	if return_phase == "title" and _title_layer:
		_screen_stack.push(_title_layer, _title_start_btn)
	elif return_phase == "paused" and _pause_layer:
		var pf: Control = _pause_buttons[_pause_idx] if not _pause_buttons.is_empty() else null
		_screen_stack.push(_pause_layer, pf)
	_screen_stack.push(_loadout_menu, _loadout_menu.get_initial_focus())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_loadout() -> void:
	if _loadout_menu == null or not _loadout_menu.visible:
		return
	_save_persistent_loadout()
	if _loadout_return_phase == "playing":
		_screen_stack.clear()
		_phase = "playing"
		if _sfx:
			_sfx.set_bgm_duck(0.0, 0.30)
		if get_viewport():
			get_viewport().gui_release_focus()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		var fb: Control = _title_start_btn if _loadout_return_phase == "title" else (_pause_buttons[_pause_idx] if not _pause_buttons.is_empty() else null)
		_screen_stack.pop(fb)

func _trigger_ink_slash(mode: int, strength: float, accent: Color, invert := 0.0, decay := 3.1) -> void:
	if _ink_slash_mat == null:
		return
	_ink_slash_str = maxf(_ink_slash_str, clampf(strength, 0.0, 1.0))
	_ink_slash_inv = maxf(_ink_slash_inv, clampf(invert, 0.0, 1.0))
	_ink_slash_decay = maxf(1.2, decay)
	_ink_slash_mat.set_shader_parameter("slash_mode", float(mode))
	_ink_slash_mat.set_shader_parameter("accent", accent)
	_ink_slash_mat.set_shader_parameter("strength", _ink_slash_str)
	_ink_slash_mat.set_shader_parameter("invert_mix", _ink_slash_inv)
	if _ink_slash_rect:
		_ink_slash_rect.visible = true

func _start_one_arm_ult(spent_pips: int, extra_mult: float) -> void:
	if _oau_active or _defeat_cg_active or _grab_active or _phase != "playing":
		return
	_exec_active = false
	_ult_counter_active = false
	_clear_held_inputs()
	_oau_active = true
	_oau_t = 0.0
	_oau_step = 0
	_oau_spent = spent_pips
	_oau_mult = extra_mult
	_oau_connected = false
	_oau_skid_mask = 0
	var to_b := Vector3(_boss.global_position.x - _hero.global_position.x, 0.0, _boss.global_position.z - _hero.global_position.z)
	if to_b.length_squared() > 0.04:
		_oau_dir = to_b.normalized()
	else:
		_oau_dir = Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	_oau_start_pos = Vector3(_hero.global_position.x, 0.0, _hero.global_position.z)
	_oau_mark_pos = Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	_hero.vel = Vector3.ZERO
	_hero.suspension_y = 0.0
	_hero.invuln_timer = 2.40
	_hero.yaw = atan2(_oau_dir.x, _oau_dir.z)
	_hero.rotation.y = _hero.yaw
	_hero.one_arm_ult_active = true
	_hero.one_arm_ult_pose = 1
	_hero.begin_cinematic_action("judgment", 2.18)
	_hero.force_pose("idle", 0.35, 0.08, false, false)
	_hero.set_trail_active(true, Color(2.45, 0.96, 0.72), Color(0.58, 0.04, 0.04), 0.42)
	if _hero._rim_light:
		_hero._rim_light.light_energy = 4.6
	if _hud_root:
		_hud_root.visible = false
	if _sfx:
		_sfx.set_bgm_duck(-5.5, 0.14)
		_sfx.play("parry_perfect", 1.9, 0.01, 1.56)
		_sfx.play("dodge_perfect", 0.9, 0.02, 0.86)
	var tip_p := _hero.get_blade_hit_point(0.88)
	_vfx.flash_impact_light(tip_p, Color(1.0, 0.48, 0.28), 5.4, 0.28)
	_vfx.spawn_hit_flare(tip_p, Color(3.6, 1.65, 1.05, 1.0), 3.4, true, _cam.global_basis)
	_vfx.spawn_refract_wave(_oau_start_pos + Vector3(0.0, 1.15, 0.0), 5.6, 0.032, 0.28, Color(0.98, 0.38, 0.22), _cam.global_basis)
	_vfx.spawn_dust_ring(_oau_start_pos, 1.18)
	_vfx.spawn_sparks(tip_p, -_oau_dir + Vector3.UP * 0.45, Color(3.8, 1.95, 1.05, 1.0), 0.95)
	_rumble(0.48, 0.62, 0.22, 4)

func _oau_apply_hit(dmg_base: float, pos_base: float, tier: int, break_armor: bool, lethal_allowed: bool, impulse: Vector3, max_dist: float, hit_pt: Vector3) -> bool:
	if _boss.state == "subdued" or _boss.is_invulnerable():
		if not (break_armor and _boss.hover_y <= 0.15):
			return false
	var d_xz := Vector2(_boss.global_position.x - _hero.global_position.x, _boss.global_position.z - _hero.global_position.z).length()
	if max_dist > 0.0 and d_xz > max_dist:
		return false
	var dmg_m := _hero.statuses.get_dmg_mult() if _hero.statuses != null else 1.0
	var pos_m := _hero.statuses.get_posture_mult() if _hero.statuses != null else 1.0
	var dmg := roundf(dmg_base * _oau_mult * dmg_m)
	var pos := roundf(pos_base * _oau_mult * pos_m)
	if not lethal_allowed and _boss.hp > 1.0:
		dmg = minf(dmg, _boss.hp - 1.0)
	var res := _boss.receive_damage(dmg, pos, impulse.normalized(), tier, _cam.global_basis, true, false, break_armor)
	if res == "invuln":
		return false
	_oau_connected = true
	_vfx.spawn_hit_flare(hit_pt, Color(3.8, 1.78, 1.05, 1.0), 3.6 if tier >= 2 else 2.5, true, _cam.global_basis)
	_vfx.spawn_sparks(hit_pt, impulse.normalized() + Vector3.UP * 0.35, Color(3.9, 1.85, 0.92, 1.0), 1.15 if tier >= 2 else 0.78)
	_vfx.spawn_blood_burst(hit_pt, impulse.normalized(), tier, _cam.global_basis, tier >= 1)
	return true

func _oau_spawn_double_arc(origin: Vector3, arc_yaw: float, pitch_deg: float, roll_deg: float, dir_s: float, sc: float, dur: float, inten := 1.02) -> void:
	# Layered moonlit-steel core crescent wrapped in a bold Shaw Brothers cinnabar-crimson wind veil
	_vfx.spawn_hero_slash_arc(origin, arc_yaw, pitch_deg, roll_deg, dir_s, sc, dur, Color(2.45, 2.48, 2.68), Color(0.95, 0.24, 0.14), inten)
	_vfx.spawn_hero_slash_arc(origin, arc_yaw + 0.10 * dir_s, pitch_deg + 4.0, roll_deg - 7.0 * dir_s, dir_s, sc * 1.16, dur * 1.18, Color(2.35, 0.44, 0.20), Color(0.46, 0.04, 0.04), inten * 0.82)

func _tick_one_arm_ult(raw_dt: float) -> void:
	# 4-beat 「独臂断魂」 homage to Return of the One-Armed Swordsman (1969):
	# 0.00-0.38 coil & crash-zoom | 0.38-1.00 triple spinning single-arm cyclone
	# 1.00-1.44 razor-low flash-through + monochrome ink-slash screen tear
	# 1.44-2.14 serene back-to-back freeze -> blade flick -> delayed crimson-gold X-cross detonation
	_oau_t += raw_dt
	var side := Vector3(-_oau_dir.z, 0.0, _oau_dir.x)
	var b_lim := ArenaBuilder.ARENA_RADIUS - 1.15

	if _oau_t < 0.38:
		var tip := _hero.get_blade_hit_point(0.92)
		if randf() < raw_dt * 24.0:
			_vfx.spawn_sparks(tip, Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.1), randf_range(-1.0, 1.0)), Color(3.6, 1.55, 0.88, 1.0), 0.35)
		_boss.tick_recoil(raw_dt * 0.28)
		_boss.tick(raw_dt * 0.16, _hero.global_position, false, ArenaBuilder.ARENA_RADIUS, {})
		return

	if _oau_t < 1.00:
		if _oau_step == 0:
			_oau_step = 1
			_hero.one_arm_ult_pose = 0
			var to_b := Vector3(_boss.global_position.x - _hero.global_position.x, 0.0, _boss.global_position.z - _hero.global_position.z)
			if to_b.length_squared() > 0.09:
				_oau_dir = to_b.normalized()
			_hero.yaw = atan2(_oau_dir.x, _oau_dir.z)
			_hero.rotation.y = _hero.yaw
			_hero.force_pose("combo_3", 2.15, 0.07, true, true)
			_sfx.play("dodge", 1.2, 0.03, 1.28)
			_vfx.spawn_dust_ring(_hero.global_position, 1.25)
		var to_b_live := Vector3(_boss.global_position.x - _hero.global_position.x, 0.0, _boss.global_position.z - _hero.global_position.z)
		var dist_b := to_b_live.length()
		if dist_b > 0.12:
			_oau_dir = _oau_dir.lerp(to_b_live / dist_b, 1.0 - exp(-8.0 * raw_dt)).normalized()
		if dist_b > 2.38:
			var step_m := minf(dist_b - 2.32, 14.5 * raw_dt)
			var np := Vector2(_hero.global_position.x + _oau_dir.x * step_m, _hero.global_position.z + _oau_dir.z * step_m).limit_length(b_lim)
			_hero.global_position = Vector3(np.x, 0.0, np.y)
		_hero.yaw = atan2(_oau_dir.x, _oau_dir.z)
		_hero.rotation.y = _hero.yaw
		var spin_times: Array[float] = [0.46, 0.65, 0.85]
		var pitches: Array[float] = [-18.0, 22.0, -6.0]
		var rolls: Array[float] = [-24.0, 30.0, -14.0]
		var dirs: Array[float] = [1.0, -1.0, 1.0]
		var scales: Array[float] = [1.68, 1.92, 2.18]
		var dmgs: Array[float] = [18.0, 18.0, 24.0]
		var poss: Array[float] = [16.0, 16.0, 22.0]
		for si: int in 3:
			if _oau_step == si + 1 and _oau_t >= spin_times[si]:
				_oau_step = si + 2
				if si == 1:
					_hero.force_pose("combo_3", 2.25, 0.05, true, true)
				elif si == 2:
					_hero.force_pose("counter", 1.75, 0.06, true, true)
				var arc_o := _hero.global_position + _oau_dir * 0.42 + Vector3(0.0, 1.24 + float(si) * 0.08, 0.0)
				_oau_spawn_double_arc(arc_o, _hero.yaw, pitches[si], rolls[si], dirs[si], scales[si], 0.28, 0.98)
				_sfx.play("swing_heavy" if si == 2 else "swing_blade", 1.8 if si == 2 else 1.3, 0.04, 0.96 + float(si) * 0.14)
				_sfx.play("parry_perfect", -1.5, 0.04, 1.26 + float(si) * 0.14)
				_vfx.spawn_floor_gouge(_hero.global_position + _oau_dir * 1.4, 2.35, _hero.yaw + 0.35 * dirs[si], 0.72)
				var hit_p := _boss.global_position + Vector3(0.0, 1.45 + float(si) * 0.22, 0.0)
				_oau_apply_hit(dmgs[si], poss[si], 1 if si == 2 else 0, si == 2, false, side * dirs[si] + _oau_dir * 0.65, 5.4, hit_p)
				_punch_camera(side * dirs[si], 0.28, -2.4, 0.028 * dirs[si], 0.42)
				_rumble(0.45, 0.55, 0.11, 4)
				if si == 2:
					_trigger_flash(Color(0.96, 0.24, 0.12, 0.14))
		_boss.tick_recoil(raw_dt * 0.55)
		_boss.tick(raw_dt * 0.20, _hero.global_position, false, ArenaBuilder.ARENA_RADIUS, {})
		return

	if _oau_t < 1.44:
		if _oau_step < 5:
			_oau_step = 5
			_oau_cross_start = Vector3(_hero.global_position.x, 0.0, _hero.global_position.z)
			_oau_mark_pos = Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
			var to_m := _oau_mark_pos - _oau_cross_start
			if to_m.length_squared() > 0.09:
				_oau_dir = to_m.normalized()
			side = Vector3(-_oau_dir.z, 0.0, _oau_dir.x)
			var raw_end := _oau_mark_pos + _oau_dir * 3.65 + side * 0.38
			var ev := Vector2(raw_end.x, raw_end.z)
			if ev.length() > b_lim:
				var alt_dir := (_oau_dir.rotated(Vector3.UP, 1.25)).normalized()
				raw_end = _oau_mark_pos + alt_dir * 3.55
				ev = Vector2(raw_end.x, raw_end.z).limit_length(b_lim)
				_oau_dir = (Vector3(ev.x, 0.0, ev.y) - _oau_mark_pos).normalized()
			_oau_cross_end = Vector3(ev.x, 0.0, ev.y)
			_hero.yaw = atan2(_oau_dir.x, _oau_dir.z)
			_hero.rotation.y = _hero.yaw
			_hero.force_pose("slide_fwd", 2.05, 0.05, true, false)
			_sfx.play("dodge_perfect", 2.0, 0.02, 1.38)
			_vfx.spawn_dust_ring(_oau_cross_start, 1.48)
		var du := clampf((_oau_t - 1.03) / 0.28, 0.0, 1.0)
		var de := du * du * (3.0 - 2.0 * du)
		var cur_p := _oau_cross_start.lerp(_oau_cross_end, de)
		var arc_bow := sin(du * PI) * 0.68
		var bowed := Vector2(cur_p.x + side.x * arc_bow, cur_p.z + side.z * arc_bow).limit_length(b_lim)
		_hero.global_position = Vector3(bowed.x, 0.0, bowed.y)
		_hero.model_slot.position.y = -0.07 * sin(du * PI)
		for fi: int in 3:
			var f_t := 1.07 + float(fi) * 0.08
			if (_oau_skid_mask & (1 << fi)) == 0 and _oau_t >= f_t:
				_oau_skid_mask |= (1 << fi)
				_vfx.spawn_floor_fracture(_hero.global_position, 2.25, 0.72, _hero.yaw, true)
				_vfx.spawn_dust_ring(_hero.global_position, 0.88)
		if _oau_step == 5 and _oau_t >= 1.18:
			_oau_step = 6
			var mid_hit := _boss.global_position + Vector3(0.0, 1.62, 0.0)
			_oau_mark_pos = Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
			_trigger_ink_slash(0, 0.96, Color(0.98, 0.20, 0.12), 0.52, 2.9)
			_oau_spawn_double_arc(mid_hit, _hero.yaw, -14.0, 74.0, 1.0, 2.55, 0.44, 1.15)
			_oau_spawn_double_arc(mid_hit + Vector3(0.0, 0.18, 0.0), _hero.yaw, 18.0, -32.0, -1.0, 2.28, 0.48, 0.96)
			_vfx.flash_impact_light(mid_hit, Color(1.0, 0.92, 0.82), 6.2, 0.22)
			_vfx.spawn_refract_wave(mid_hit, 6.6, 0.044, 0.30, Color(1.0, 0.34, 0.18), _cam.global_basis)
			_sfx.play("parry_perfect", 2.4, 0.01, 1.78)
			_sfx.play("swing_heavy", 2.2, 0.02, 0.76)
			_oau_apply_hit(36.0, 28.0, 1, true, false, _oau_dir + Vector3.UP * 0.25, 6.2, mid_hit)
			_punch_camera(-side, 0.62, -6.0, -0.048, 0.88)
			_rumble(0.82, 0.96, 0.24, 5)
			_trigger_hitstop(0.095)
		_boss.tick_recoil(raw_dt * 0.25)
		_boss.tick(raw_dt * 0.06, _hero.global_position, false, ArenaBuilder.ARENA_RADIUS, {})
		return

	# Beat 3: back-to-back stillness -> chiburi glint -> delayed crimson-gold X-cross detonation
	if _oau_step < 7:
		_oau_step = 7
		_hero.global_position = _oau_cross_end
		_hero.model_slot.position = Vector3.ZERO
		_hero.yaw = atan2(_oau_dir.x, _oau_dir.z) # intentionally facing AWAY from Boss!
		_hero.rotation.y = _hero.yaw
		_hero.one_arm_ult_pose = 2
		_hero.force_pose("idle", 0.32, 0.10, false, false)
		_hero.set_trail_active(false)
		_vfx.spawn_dust_ring(_oau_cross_end, 1.05)
	if _oau_step == 7 and _oau_t >= 1.72:
		_oau_step = 8
		var tip_f := _hero.get_blade_hit_point(0.95)
		_vfx.spawn_hit_flare(tip_f, Color(3.6, 3.4, 2.8, 1.0), 2.4, false, _cam.global_basis)
		_sfx.play("parry_perfect", 2.2, 0.01, 1.96)
		var burst_p := (_boss.global_position if _oau_connected else _oau_mark_pos) + Vector3(0.0, 1.66, 0.0)
		var gnd_p := Vector3(burst_p.x, 0.0, burst_p.z)
		_trigger_ink_slash(1, 0.94, Color(1.0, 0.30, 0.14), 0.28, 2.45)
		_oau_spawn_double_arc(burst_p, _hero.yaw, 10.0, 54.0, 1.0, 2.68, 0.38, 1.18)
		_oau_spawn_double_arc(burst_p, _hero.yaw, -10.0, -54.0, -1.0, 2.68, 0.38, 1.18)
		_oau_spawn_double_arc(burst_p + Vector3(0.0, 0.15, 0.0), _hero.yaw, 0.0, 4.0, 1.0, 2.85, 0.34, 1.04)
		_oau_spawn_double_arc(burst_p, _hero.yaw + 0.55, 16.0, -84.0, 1.0, 2.42, 0.36, 0.96)
		_vfx.flash_impact_light(burst_p, Color(1.0, 0.56, 0.24), 6.6, 0.32)
		_vfx.spawn_refract_wave(burst_p, 7.8, 0.048, 0.38, Color(1.0, 0.42, 0.18), _cam.global_basis)
		_vfx.spawn_floor_fracture(gnd_p, 3.85, 1.55, _hero.yaw, true)
		_vfx.spawn_dust_ring(gnd_p, 1.68)
		_sfx.play("boss_slam", 2.4, 0.02, 0.78)
		_sfx.play("posture_break", 2.0, 0.02, 0.88)
		_trigger_flash(Color(0.96, 0.22, 0.10, 0.22))
		_punch_camera(_oau_dir, 0.68, -4.5, 0.036, 0.96)
		_rumble(0.95, 1.0, 0.36, 5)
		if _oau_connected:
			_boss.snap_random_cord(1)
			_oau_apply_hit(64.0, 48.0, 2, true, true, _oau_dir + Vector3.UP * 0.45, -1.0, burst_p)
			if not _oau_active:
				# Lethal detonation seamlessly chained straight into the 11-piece Boss defeat shatter CG
				return
		else:
			_oau_apply_hit(64.0, 48.0, 2, true, true, _oau_dir + Vector3.UP * 0.45, 7.5, burst_p)
			if not _oau_active:
				return
		_slowmo = 0.26

	_boss.tick_recoil(raw_dt)
	_boss.tick(raw_dt * (0.08 if _oau_t < 1.72 else 0.75), _hero.global_position, false, ArenaBuilder.ARENA_RADIUS, {})

	if _oau_t >= 2.14:
		_oau_active = false
		_hero.one_arm_ult_active = false
		_hero.one_arm_ult_pose = 0
		_hero.set_trail_active(false)
		_hero.model_slot.position = Vector3.ZERO
		_hero.action = "idle"
		_hero.action_timer = 0.0
		_hero.force_pose("idle", 1.0, 0.26, false, false)
		if _hero._rim_light:
			_hero._rim_light.light_energy = 1.25
		if _hud_root and _phase == "playing":
			_hud_root.visible = true
		if _sfx:
			_sfx.set_bgm_duck(0.0, 0.38)

func _on_hero_ward_parried(sk: SkillData) -> void:
	_trigger_flash(Color(0.98, 0.88, 0.52, 0.16))
	_punch_camera(Vector3.BACK, 0.24, -1.8, 0.018, 0.44)
	_sfx.play("parry_perfect", 2.0, 0.02, 1.32)
	if _loadout_hud != null and sk != null:
		_loadout_hud.show_toast("金莲震反 · +1 禅意豆", sk.accent_color, 1.3)

func _on_weapon_unlocked_toast(w: WeaponData) -> void:
	if _loadout_hud != null and w != null:
		_loadout_hud.show_toast("解锁新兵器：%s" % w.display_name, Color(0.98, 0.84, 0.46), 3.0)

func _open_settings(return_phase: String) -> void:
	_settings_return_phase = return_phase
	if _title_layer:
		_title_layer.visible = false
	if _pause_layer:
		_pause_layer.visible = false
	_settings_idx = 0
	_refresh_settings_labels()
	if _settings_layer:
		_settings_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _settings_btns.is_empty():
		_settings_btns[0].grab_focus()

func _close_settings() -> void:
	_save_graphics_settings()
	if _settings_layer:
		_settings_layer.visible = false
	if _settings_return_phase == "title":
		if _title_layer:
			_title_layer.visible = true
	else:
		if _pause_layer:
			_pause_layer.visible = true
		if _using_gamepad and not _pause_buttons.is_empty():
			_pause_buttons[_pause_idx].grab_focus()

func _move_settings_selection(step: int) -> void:
	if _settings_btns.is_empty():
		return
	_settings_idx = posmod(_settings_idx + step, _settings_btns.size())
	_settings_btns[_settings_idx].grab_focus()

func _step_setting(key: String, dir: int) -> void:
	var apply_win := false
	match key:
		"preset":
			var nxt := posmod((int(_gfx["preset"]) if int(_gfx["preset"]) < 4 else 2) + dir, 4)
			_set_preset_values(nxt)
		"scale_idx":
			_gfx["scale_idx"] = posmod(int(_gfx["scale_idx"]) + dir, SCALE_CHOICES.size())
			_gfx["preset"] = 4
		"msaa":
			_gfx["msaa"] = posmod(int(_gfx["msaa"]) + dir, 4)
			_gfx["preset"] = 4
		"shadow":
			_gfx["shadow"] = posmod(int(_gfx["shadow"]) + dir, 4)
			_gfx["preset"] = 4
		"ssao":
			_gfx["ssao"] = posmod(int(_gfx["ssao"]) + dir, 3)
			_gfx["preset"] = 4
		"glow":
			_gfx["glow"] = not bool(_gfx["glow"])
			_gfx["preset"] = 4
		"sharpen":
			_gfx["sharpen"] = not bool(_gfx["sharpen"])
		"display_mode":
			_gfx["display_mode"] = posmod(int(_gfx["display_mode"]) + dir, 3)
			apply_win = true
		"fps_idx":
			_gfx["fps_idx"] = posmod(int(_gfx["fps_idx"]) + dir, FPS_CHOICES.size())
		"vsync":
			_gfx["vsync"] = not bool(_gfx["vsync"])
		"hitstop":
			_gfx["hitstop"] = posmod(int(_gfx["hitstop"]) + dir, 3)
		"show_fps":
			_gfx["show_fps"] = not bool(_gfx["show_fps"])
		"music_vol_idx":
			_gfx["music_vol_idx"] = posmod(int(_gfx["music_vol_idx"]) + dir, VOL_CHOICES.size())
		"sfx_vol_idx":
			_gfx["sfx_vol_idx"] = posmod(int(_gfx["sfx_vol_idx"]) + dir, VOL_CHOICES.size())
	_apply_graphics_settings(apply_win)
	_save_graphics_settings()

func _refresh_settings_labels() -> void:
	if _settings_val_lbls.is_empty():
		return
	var sc: float = SCALE_CHOICES[int(_gfx["scale_idx"])]
	var msaa_names := ["关", "FXAA", "2× MSAA", "4× MSAA"]
	var sh_names := ["低", "中", "高", "极 致"]
	var ssao_names := ["关", "中", "高"]
	var dm_names := ["全 屏", "窗口 1080p", "窗口 900p"]
	var fps_val: int = FPS_CHOICES[int(_gfx["fps_idx"])]
	var hs_names := ["关", "轻 快", "标 准"]
	var vals := {
		"preset": PRESET_NAMES[int(_gfx["preset"])],
		"scale_idx": "%d%%" % int(roundf(sc * 100.0)),
		"msaa": msaa_names[int(_gfx["msaa"])],
		"shadow": sh_names[int(_gfx["shadow"])],
		"ssao": ssao_names[int(_gfx["ssao"])],
		"glow": "开" if bool(_gfx["glow"]) else "关",
		"sharpen": "开" if bool(_gfx["sharpen"]) else "关",
		"display_mode": dm_names[int(_gfx["display_mode"])],
		"fps_idx": "无 锁" if fps_val == 0 else "%d FPS" % fps_val,
		"vsync": "开" if bool(_gfx["vsync"]) else "关",
		"hitstop": hs_names[int(_gfx["hitstop"])],
		"show_fps": "开" if bool(_gfx["show_fps"]) else "关",
		"music_vol_idx": "%d%%" % int(roundf(VOL_CHOICES[clampi(int(_gfx["music_vol_idx"]), 0, VOL_CHOICES.size() - 1)] * 100.0)),
		"sfx_vol_idx": "%d%%" % int(roundf(VOL_CHOICES[clampi(int(_gfx["sfx_vol_idx"]), 0, VOL_CHOICES.size() - 1)] * 100.0)),
	}
	for k in vals:
		if _settings_val_lbls.has(k):
			(_settings_val_lbls[k] as Label).text = "<  %s  >" % String(vals[k])
	if _settings_res_lbl:
		var wsz := DisplayServer.window_get_size()
		var rw := int(roundf(float(wsz.x) * sc))
		var rh := int(roundf(float(wsz.y) * sc))
		var up_tag := " · FSR 锐化升采样" if (sc < 0.99 and bool(_gfx["sharpen"])) else (" · FSR 升采样" if sc < 0.99 else " · 原生渲染")
		_settings_res_lbl.text = "输出 %d×%d  |  内部分辨率 %d×%d%s" % [wsz.x, wsz.y, rw, rh, up_tag]

func _build_boot_splash() -> void:
	if not ResourceLoader.exists("res://assets/ui/boot_logo.png"):
		return
	_splash_layer = CanvasLayer.new()
	_splash_layer.layer = 10
	add_child(_splash_layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0235, 0.0196, 0.0196, 1.0)
	_splash_layer.add_child(bg)
	_splash_rect = TextureRect.new()
	_splash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_splash_rect.texture = load("res://assets/ui/boot_logo.png") as Texture2D
	_splash_layer.add_child(_splash_rect)
	_splash_active = true
	_splash_t = 0.0

func _dismiss_boot_splash() -> void:
	_splash_active = false
	if _splash_layer:
		_splash_layer.queue_free()
		_splash_layer = null
		_splash_rect = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_held_inputs()
		_stop_rumble()

func _set_mouse_ignore(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_set_mouse_ignore(c)

func _clear_held_inputs() -> void:
	_block_mask = 0
	_pad_lt_down = false
	_pad_rt_down = false
	_pad_b_held = false
	_pad_sprint_toggle = false
	if _hero:
		_hero.left_down = false
		_hero.left_hold = 0.0
		_hero.buffered_heavy = 0.0
		_hero.end_block(true)

func _set_block_source(src: int, down: bool) -> void:
	if down:
		var was_down := (_block_mask & src) != 0
		_block_mask |= src
		if not was_down:
			_hero.begin_block(_boss.global_position if _locked else Vector3.INF)
	else:
		_block_mask &= ~src
		if _block_mask == 0:
			_hero.end_block()

func _trigger_light_attack() -> void:
	if _hero.request_light_attack(_boss.global_position, _boss.state == "stunned", BossController.BODY_RADIUS):
		_execute_boss()

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		if _active_joy_id < 0:
			_active_joy_id = device
	elif device == _active_joy_id:
		_clear_held_inputs()
		_stop_rumble()
		var pads := Input.get_connected_joypads()
		_active_joy_id = pads[0] if not pads.is_empty() else -1
		if _using_gamepad and _phase == "playing":
			_set_paused(true)

func _set_input_mode(gamepad: bool, joy_id := -1) -> void:
	if gamepad and joy_id >= 0:
		_active_joy_id = joy_id
	if _using_gamepad != gamepad:
		_using_gamepad = gamepad
		_update_pause_hint()
		if _loadout_hud != null:
			_loadout_hud.set_input_device(gamepad)

func _rumble(weak: float, strong: float, dur: float, prio := 1) -> void:
	if not _using_gamepad or _active_joy_id < 0:
		return
	if _rumble_timer > 0.0 and prio < _rumble_prio:
		return
	_rumble_prio = prio
	_rumble_timer = dur
	Input.start_joy_vibration(_active_joy_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), dur)

func _stop_rumble() -> void:
	_rumble_timer = 0.0
	_rumble_prio = 0
	if _active_joy_id >= 0:
		Input.stop_joy_vibration(_active_joy_id)

func _get_pad_stick(axis_x: JoyAxis, axis_y: JoyAxis, deadzone: float) -> Vector2:
	if _active_joy_id < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_active_joy_id, axis_x), Input.get_joy_axis(_active_joy_id, axis_y))
	var mag := v.length()
	if mag <= deadzone:
		return Vector2.ZERO
	return (v / mag) * clampf((mag - deadzone) / maxf(0.01, 1.0 - deadzone), 0.0, 1.0)

func _move_pause_selection(step: int) -> void:
	if _pause_buttons.is_empty():
		return
	_pause_idx = posmod(_pause_idx + step, _pause_buttons.size())
	_pause_buttons[_pause_idx].grab_focus()

func _update_pause_hint() -> void:
	if _pause_hint_lbl == null:
		return
	if _using_gamepad:
		_pause_hint_lbl.text = "左摇杆 移动   RB 轻击   RT 重击   LB 格挡/弹反   LT+X/Y/A 法印   LT+RB/轻按LT 绝学   B 闪避   A 腾跃/处决   X/↑ 用道具   ↓ 切道具   Y/←→ 切兵器"
	else:
		_pause_hint_lbl.text = "WASD 移动   左键 轻击   右键 格挡/弹反   E 重击   Z/X/C 法印(步/破/莲)   V/侧键2 武器绝学   Q 用道具   G/3 切道具   1/2/滚轮 切兵器   I/B 行囊整备"

func _parse_qa_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_qa_out = arg.substr(7)
		elif arg == "--combat":
			_qa_combat = true

func _reset_duel(capture_mouse: bool) -> void:
	_vfx.clear_transient(true)
	_exec_active = false
	_grab_active = false
	_defeat_cg_active = false
	_defeat_cg_t = 0.0
	_defeat_cg_step = 0
	_oau_active = false
	_oau_t = 0.0
	_oau_step = 0
	_oau_connected = false
	_ink_slash_str = 0.0
	_ink_slash_inv = 0.0
	if _ink_slash_rect:
		_ink_slash_rect.visible = false
	_cine_bar_a = 0.0
	_grab_fountain_mask = 0
	_end_anim_t = 0.0
	_end_delay_t = 0.0
	_end_is_defeat = false
	_hero.reset_state(Vector3(0.0, 0.0, 5.2))
	_boss.reset_state(Vector3(0.0, 0.0, -4.6))
	_boss_trail_ratio = 1.0
	_hero_trail_ratio = 1.0
	_invuln_frame_a = 0.0
	_focus_pulse = 0.0
	_tele_dot_timer = 0.0
	_tele_dot_peril = false
	_clear_held_inputs()
	_stop_rumble()
	_dawn = 0.0
	_end_hitstop()
	_hitstop = 0.0
	_slowmo = 0.0
	_shake = 0.0
	_ult_counter_active = false
	_ult_counter_t = 0.0
	_ult_counter_step = 0
	_ult_lane_dir = Vector3.ZERO
	_ult_lane_resolved = false
	_ult_missed_dodge = false
	_resolved_swing_uid = -1
	_cam_kick = Vector3.ZERO
	_cam_fov_offset = 0.0
	_cam_roll = 0.0
	_cam_yaw = PI
	_cam_pitch = 0.055
	_locked = true
	_cam_pos = Vector3(0.82, 1.80, 9.55)
	_cam_look = Vector3(0.0, 1.94, -1.25)
	_flash_color = Color(0, 0, 0, 0)
	if _sfx:
		_sfx.set_bgm_duck(0.0, 0.18)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _begin_duel(capture_mouse := true) -> void:
	_screen_stack.clear()
	_reset_duel(capture_mouse)
	_phase = "playing"
	if _loadout_data.get("stats") is Dictionary:
		var st := _loadout_data["stats"] as Dictionary
		st["attempts"] = int(st.get("attempts", 0)) + 1
	_boss.start_combat()
	if _sfx:
		_sfx.start_duel_bgm()
	_on_weapon_changed(_hero.weapon_id)
	if _end_unlock_lbl:
		_end_unlock_lbl.visible = false
	if _title_layer:
		_title_layer.visible = false
	if _pause_layer:
		_pause_layer.visible = false
	if _end_layer:
		_end_layer.visible = false
	if _hud_root:
		_hud_root.visible = true
	if get_viewport():
		get_viewport().gui_release_focus()

func _set_paused(p: bool) -> void:
	if p and _phase == "playing":
		_phase = "paused"
		_clear_held_inputs()
		_stop_rumble()
		_pad_menu_nav_dir = 0
		_pad_menu_nav_cd = 0.0
		_pause_idx = 0
		_update_pause_hint()
		_pause_layer.visible = true
		if _sfx:
			_sfx.set_bgm_duck(-8.5, 0.24)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _using_gamepad and not _pause_buttons.is_empty():
			_pause_buttons[0].grab_focus()
	elif not p and _phase == "paused":
		_phase = "playing"
		_clear_held_inputs()
		_pause_layer.visible = false
		if _sfx:
			_sfx.set_bgm_duck(0.0, 0.30)
		if get_viewport():
			get_viewport().gui_release_focus()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_set_input_mode(false)
		if _splash_active:
			if _splash_t >= 0.22:
				_dismiss_boot_splash()
			return
		var kc: Key = event.keycode
		if _loadout_menu and _loadout_menu.visible:
			if kc == KEY_ESCAPE or kc == KEY_I or kc == KEY_B:
				_close_loadout()
				get_viewport().set_input_as_handled()
			return
		if _settings_layer and _settings_layer.visible:
			if kc == KEY_ESCAPE:
				_close_settings()
			elif kc == KEY_UP or kc == KEY_W:
				_move_settings_selection(-1)
			elif kc == KEY_DOWN or kc == KEY_S:
				_move_settings_selection(1)
			elif kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D:
				var cur_b := _settings_btns[_settings_idx]
				if cur_b.has_meta("setting_key"):
					_step_setting(String(cur_b.get_meta("setting_key")), -1 if (kc == KEY_LEFT or kc == KEY_A) else 1)
			return
		if kc == KEY_ESCAPE:
			if _phase == "playing":
				_set_paused(true)
			elif _phase == "paused":
				_set_paused(false)
			return
		if _phase == "paused":
			if kc == KEY_UP or kc == KEY_W:
				_move_pause_selection(-1)
			elif kc == KEY_DOWN or kc == KEY_S:
				_move_pause_selection(1)
			return
		if _phase == "title" and (kc == KEY_I or kc == KEY_B):
			_open_loadout("title")
			return
		if _phase == "title" and (kc == KEY_ENTER or kc == KEY_SPACE):
			_begin_duel(true)
			return
		if _defeat_cg_active and _defeat_cg_t >= 0.75 and (kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_ESCAPE or kc == KEY_R):
			_finish_defeat_cg(true)
			return
		if _phase in ["victory", "defeat"] and _end_layer and _end_layer.visible and _end_anim_t >= 0.45 and (kc == KEY_R or kc == KEY_ENTER or kc == KEY_SPACE):
			_begin_duel(true)
			return
		if _phase != "playing":
			return
		if (_exec_active or _grab_active or _ult_counter_active or _oau_active) and kc != KEY_R and kc != KEY_M:
			if _exec_active and _exec_t >= 0.84 and kc == KEY_J:
				_hero.buffered_atk = 0.36
			return
		var tgt := _boss.global_position if _locked else Vector3.INF
		match kc:
			KEY_1:
				_hero.select_weapon_slot(0)
			KEY_2:
				_hero.select_weapon_slot(1)
			KEY_QUOTELEFT:
				_hero.cycle_weapon()
			KEY_3, KEY_G:
				_hero.cycle_item(1)
			KEY_TAB:
				_locked = not _locked
			KEY_SPACE:
				_hero.request_dodge(_get_move_vec())
			KEY_ALT:
				_hero.request_vault(_get_move_vec())
			KEY_E:
				_hero.request_heavy_press(tgt)
			KEY_Q:
				_hero.request_use_item()
			KEY_F:
				if _hero.can_execute(_boss.global_position, _boss.state == "stunned", BossController.BODY_RADIUS):
					_execute_boss()
				else:
					_hero.request_vault(_get_move_vec())
			KEY_J:
				_trigger_light_attack()
			KEY_K:
				_set_block_source(BLOCK_SRC_KEY, true)
			KEY_Z:
				_hero.request_skill(&"skill_1", tgt, ArenaBuilder.ARENA_RADIUS)
			KEY_X:
				_hero.request_skill(&"skill_2", tgt, ArenaBuilder.ARENA_RADIUS)
			KEY_C:
				_hero.request_skill(&"skill_3", tgt, ArenaBuilder.ARENA_RADIUS)
			KEY_V:
				_hero.request_flourish(tgt)
			KEY_I, KEY_B:
				_open_loadout("playing")
			KEY_F2:
				_hero.request_showcase_pose("salute", tgt)
			KEY_F3:
				_hero.request_showcase_pose("guard_aim", tgt)
			KEY_F4:
				_hero.request_showcase_pose("chiburi", tgt)
			KEY_H:
				if _hud_root:
					_hud_root.visible = not _hud_root.visible
			KEY_F5:
				_boss.play_showcase_pose("liangxiang", 3.2)
			KEY_F6:
				_boss.play_showcase_pose("cross_guard", 3.2)
			KEY_F7:
				_boss.play_showcase_pose("wide_taunt", 3.0)
			KEY_F8:
				_boss.start_ultimate()
			KEY_F9:
				_boss.play_showcase_pose("low_draw", 3.2)
			KEY_F10:
				_boss.play_showcase_pose("slack_drop", 3.2)
			KEY_M:
				_sfx.set_muted(not _sfx.muted)
			KEY_R:
				_begin_duel(true)
	elif event is InputEventKey and not event.pressed:
		if event.keycode == KEY_E:
			_hero.request_heavy_release(_boss.global_position if _locked else Vector3.INF)
		elif event.keycode == KEY_K:
			_set_block_source(BLOCK_SRC_KEY, false)
	elif event is InputEventMouseMotion and _phase == "playing":
		if event.relative.length_squared() > 4.0:
			_set_input_mode(false)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _locked:
			_cam_yaw -= event.relative.x * 0.0024
			_cam_pitch = clampf(_cam_pitch + event.relative.y * 0.0019, -0.10, 0.56)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_set_block_source(BLOCK_SRC_MOUSE, false)
			elif mb.button_index == MOUSE_BUTTON_XBUTTON1:
				_hero.request_heavy_release(_boss.global_position if _locked else Vector3.INF)
			return
		_set_input_mode(false)
		if _splash_active:
			if _splash_t >= 0.22:
				_dismiss_boot_splash()
			return
		if _settings_layer and _settings_layer.visible:
			return
		if _phase != "playing" or _exec_active or _grab_active or _ult_counter_active or _oau_active:
			if _phase == "playing" and _exec_active and _exec_t >= 0.84 and mb.button_index == MOUSE_BUTTON_LEFT:
				_hero.buffered_atk = 0.36
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_trigger_light_attack()
			MOUSE_BUTTON_RIGHT:
				_set_block_source(BLOCK_SRC_MOUSE, true)
			MOUSE_BUTTON_XBUTTON1:
				_hero.request_heavy_press(_boss.global_position if _locked else Vector3.INF)
			MOUSE_BUTTON_XBUTTON2:
				_hero.request_flourish(_boss.global_position if _locked else Vector3.INF)
			MOUSE_BUTTON_MIDDLE:
				_locked = not _locked
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_hero.cycle_weapon()
	elif event is InputEventJoypadButton:
		_handle_joy_button(event as InputEventJoypadButton)
	elif event is InputEventJoypadMotion:
		_handle_joy_motion(event as InputEventJoypadMotion)

func _handle_joy_button(ev: InputEventJoypadButton) -> void:
	var btn: JoyButton = ev.button_index
	if ev.pressed:
		_set_input_mode(true, ev.device)
		if _splash_active:
			if _splash_t >= 0.22:
				_dismiss_boot_splash()
			return
	if _loadout_menu and _loadout_menu.visible:
		if ev.pressed and (btn == JOY_BUTTON_B or btn == JOY_BUTTON_START):
			_close_loadout()
		return
	if _settings_layer and _settings_layer.visible:
		if not ev.pressed:
			return
		var cur_sb := _settings_btns[_settings_idx] if not _settings_btns.is_empty() else null
		if btn == JOY_BUTTON_B or btn == JOY_BUTTON_START:
			_close_settings()
		elif btn == JOY_BUTTON_DPAD_UP:
			_move_settings_selection(-1)
		elif btn == JOY_BUTTON_DPAD_DOWN:
			_move_settings_selection(1)
		elif btn == JOY_BUTTON_DPAD_LEFT and cur_sb and cur_sb.has_meta("setting_key"):
			_step_setting(String(cur_sb.get_meta("setting_key")), -1)
		elif btn == JOY_BUTTON_DPAD_RIGHT and cur_sb and cur_sb.has_meta("setting_key"):
			_step_setting(String(cur_sb.get_meta("setting_key")), 1)
		elif btn == JOY_BUTTON_A and cur_sb:
			cur_sb.emit_signal("pressed")
		return
	if btn == JOY_BUTTON_B:
		_pad_b_held = ev.pressed
		if ev.pressed:
			if _phase == "paused":
				_set_paused(false)
			elif _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				_hero.request_dodge(_get_move_vec())
		return
	if btn == JOY_BUTTON_LEFT_SHOULDER:
		if not ev.pressed:
			_set_block_source(BLOCK_SRC_PAD, false)
		elif _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
			_set_block_source(BLOCK_SRC_PAD, true)
		return
	if not ev.pressed:
		return
	match btn:
		JOY_BUTTON_START:
			if _phase == "title" or (_phase in ["victory", "defeat"] and _end_layer and _end_layer.visible and _end_anim_t >= 0.45):
				_begin_duel(true)
			elif _phase == "playing":
				_set_paused(true)
			elif _phase == "paused":
				_set_paused(false)
		JOY_BUTTON_A:
			if _phase == "title" or (_phase in ["victory", "defeat"] and _end_layer and _end_layer.visible and _end_anim_t >= 0.45):
				_begin_duel(true)
			elif _phase == "paused" and _pause_idx >= 0 and _pause_idx < _pause_buttons.size():
				_pause_buttons[_pause_idx].emit_signal("pressed")
			elif _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				if _pad_lt_down:
					_pad_lt_used_chord = true
					_hero.request_skill(&"skill_3", _boss.global_position if _locked else Vector3.INF, ArenaBuilder.ARENA_RADIUS)
				elif _hero.can_execute(_boss.global_position, _boss.state == "stunned", BossController.BODY_RADIUS):
					_execute_boss()
				else:
					_hero.request_vault(_get_move_vec())
		JOY_BUTTON_DPAD_UP:
			if _phase == "paused":
				_move_pause_selection(-1)
			elif _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				_hero.request_use_item()
		JOY_BUTTON_DPAD_DOWN:
			if _phase == "paused":
				_move_pause_selection(1)
			elif _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				_hero.cycle_item(1)
		JOY_BUTTON_RIGHT_SHOULDER:
			if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				if _pad_lt_down:
					_pad_lt_used_chord = true
					_hero.request_flourish(_boss.global_position if _locked else Vector3.INF)
				else:
					_trigger_light_attack()
			elif _phase == "playing" and _exec_active and _exec_t >= 0.84:
				_hero.buffered_atk = 0.36
		JOY_BUTTON_X:
			if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				if _pad_lt_down:
					_pad_lt_used_chord = true
					_hero.request_skill(&"skill_1", _boss.global_position if _locked else Vector3.INF, ArenaBuilder.ARENA_RADIUS)
				else:
					_hero.request_use_item()
		JOY_BUTTON_Y:
			if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				if _pad_lt_down:
					_pad_lt_used_chord = true
					_hero.request_skill(&"skill_2", _boss.global_position if _locked else Vector3.INF, ArenaBuilder.ARENA_RADIUS)
				else:
					_hero.cycle_weapon()
		JOY_BUTTON_DPAD_LEFT:
			if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				_hero.select_weapon_slot(0)
		JOY_BUTTON_DPAD_RIGHT:
			if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
				_hero.select_weapon_slot(1)
		JOY_BUTTON_RIGHT_STICK:
			if _phase == "playing":
				_locked = not _locked
		JOY_BUTTON_LEFT_STICK:
			if _phase == "playing":
				_pad_sprint_toggle = not _pad_sprint_toggle
		JOY_BUTTON_BACK:
			if _phase == "playing" and _hud_root:
				_hud_root.visible = not _hud_root.visible

func _handle_joy_motion(ev: InputEventJoypadMotion) -> void:
	var val := ev.axis_value
	if absf(val) >= 0.25:
		_set_input_mode(true, ev.device)
	match ev.axis:
		JOY_AXIS_TRIGGER_RIGHT:
			if not _pad_rt_down and val >= JOY_TRIG_ON:
				_pad_rt_down = true
				if _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
					_hero.request_heavy_press(_boss.global_position if _locked else Vector3.INF)
			elif _pad_rt_down and val <= JOY_TRIG_OFF:
				_pad_rt_down = false
				if _phase == "playing":
					_hero.request_heavy_release(_boss.global_position if _locked else Vector3.INF)
		JOY_AXIS_TRIGGER_LEFT:
			if not _pad_lt_down and val >= JOY_TRIG_ON:
				_pad_lt_down = true
				_pad_lt_used_chord = false
			elif _pad_lt_down and val <= JOY_TRIG_OFF:
				_pad_lt_down = false
				if not _pad_lt_used_chord and _phase == "playing" and not (_exec_active or _grab_active or _ult_counter_active or _oau_active):
					_hero.request_flourish(_boss.global_position if _locked else Vector3.INF)

func _get_move_vec() -> Vector3:
	var fwd := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var out := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		out += fwd
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		out -= fwd
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		out += right
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		out -= right
	var stick := _get_pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_DEADZONE_MOVE)
	if stick.length_squared() > 0.0:
		out += fwd * (-stick.y) + right * stick.x
	var mag := out.length()
	if mag > 1.0:
		return out / mag
	return out if mag > 0.02 else Vector3.ZERO

func _process(raw_delta: float) -> void:
	var raw_dt := minf(0.05, raw_delta)
	if _fps_lbl and _fps_lbl.visible:
		_fps_accum += raw_delta
		_fps_frames += 1
		if _fps_accum >= 0.25:
			_fps_lbl.text = "%d FPS" % int(roundf(float(_fps_frames) / maxf(0.001, _fps_accum)))
			_fps_accum = 0.0
			_fps_frames = 0
	if _splash_active:
		_splash_t += raw_dt
		if _splash_rect:
			_splash_rect.pivot_offset = _splash_rect.size * 0.5
			var z := lerpf(1.0, 1.032, clampf(_splash_t / 1.18, 0.0, 1.0))
			_splash_rect.scale = Vector2.ONE * z
		if _splash_t >= 0.62:
			var fu := clampf((_splash_t - 0.62) / 0.54, 0.0, 1.0)
			var a := 1.0 - fu * fu * (3.0 - 2.0 * fu)
			for ch in _splash_layer.get_children():
				if ch is CanvasItem:
					(ch as CanvasItem).modulate.a = a
			if fu >= 1.0:
				_dismiss_boot_splash()
	if _rumble_timer > 0.0:
		_rumble_timer = maxf(0.0, _rumble_timer - raw_dt)
		if _rumble_timer <= 0.0:
			_rumble_prio = 0
	if _phase == "paused":
		var nav_y := _get_pad_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.55).y
		var dir := 1 if nav_y > 0.0 else (-1 if nav_y < 0.0 else 0)
		if dir == 0:
			_pad_menu_nav_dir = 0
			_pad_menu_nav_cd = 0.0
		elif dir != _pad_menu_nav_dir or _pad_menu_nav_cd <= 0.0:
			_pad_menu_nav_dir = dir
			_pad_menu_nav_cd = 0.24
			_move_pause_selection(dir)
		else:
			_pad_menu_nav_cd -= raw_dt
		return

	if _qa_out != "":
		_tick_qa(raw_dt)

	if _hitstop > 0.0:
		_hitstop -= raw_dt
		var hu := clampf(_hitstop / maxf(0.008, _hitstop_max), 0.0, 1.0)
		if _exec_active and _hero._anim:
			var base_spd := 0.54 if _exec_step <= 1 else (0.31 if _exec_step == 2 else 1.0)
			_hero._anim.speed_scale = lerpf(base_spd, 0.18, hu)
		elif _hitstop_in_freeze:
			var min_spd := 0.48 if int(_gfx.get("hitstop", 1)) == 1 else 0.16
			if _hero._anim:
				_hero._anim.speed_scale = lerpf(_hitstop_hero_spd, min_spd, hu)
			if _boss._anim:
				_boss._anim.speed_scale = lerpf(_hitstop_boss_spd, min_spd, hu)
		_boss.tick_recoil(raw_dt)
		_hero.tick_recoil(raw_dt)
		if _exec_active:
			_hero.model_slot.position.y = _hero.suspension_y
		_vfx.tick(raw_dt * 0.42, _cam.global_basis)
		_update_camera(raw_dt)
		_update_ui(raw_dt)
		if _hitstop <= 0.0:
			_end_hitstop()
		return
	elif _hitstop_in_freeze:
		_end_hitstop()

	_slowmo = maxf(0.0, _slowmo - raw_dt)
	# Smooth ease-out time-scale recovery avoids jarring step-like stutter right after heavy impacts
	var time_scale := lerpf(1.0, 0.48, clampf(_slowmo / 0.24, 0.0, 1.0)) if _slowmo > 0.0 else 1.0
	var dt := raw_dt * time_scale
	_clock += dt
	if _phase == "victory":
		_dawn = minf(1.0, _dawn + raw_dt * 0.45)

	if _exec_active:
		_tick_execution(raw_dt)
	elif _ult_counter_active:
		_tick_ult_counter(raw_dt)
	elif _grab_active:
		_tick_ult_grab(raw_dt)
	elif _oau_active:
		_tick_one_arm_ult(raw_dt)
	elif _defeat_cg_active:
		_tick_defeat_cg(raw_dt)
	else:
		if _phase == "playing":
			if not _locked:
				var look := _get_pad_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_DEADZONE_LOOK)
				if look.length_squared() > 0.0:
					var lmag := pow(look.length(), 1.55)
					var lv := look.normalized() * lmag
					_cam_yaw -= lv.x * 2.75 * raw_dt
					_cam_pitch = clampf(_cam_pitch + lv.y * 1.95 * raw_dt, -0.10, 0.56)
			var move_vec := _get_move_vec()
			if move_vec.length() < 0.20:
				_pad_sprint_toggle = false
			var sprint := Input.is_key_pressed(KEY_SHIFT) or _pad_b_held or _pad_sprint_toggle
			var target := _boss.global_position if (_locked and _boss.state != "subdued") else Vector3.INF
			_hero.tick(dt, move_vec, sprint, target, ArenaBuilder.ARENA_RADIUS)
			if _boss.ult_tethers > 0 and _hero.dodge_iframes <= 0.0:
				var pull_v := _boss.get_tether_pull_vel(_hero.global_position)
				_hero.global_position += pull_v * dt
		elif _phase == "defeat" and _hero.is_dead and not _hero.is_decapitated():
			_hero.tick_death(dt, ArenaBuilder.ARENA_RADIUS)
		elif _phase == "victory" and _boss.is_shattered():
			_boss.tick_shatter(raw_dt, ArenaBuilder.ARENA_RADIUS)
		var hero_ctx := {
			"vel": _hero.vel,
			"action": _hero.action,
			"action_timer": _hero.action_timer,
			"action_dur": _hero.action_dur,
			"yaw": _hero.yaw,
			"dodge_dir": _hero.dodge_dir,
			"dodge_iframes": _hero.dodge_iframes,
		}
		_boss.tick(dt, _hero.global_position, _phase == "playing", ArenaBuilder.ARENA_RADIUS, hero_ctx)
		_resolve_actor_collision()
	_tick_projectiles(dt)
	_tick_meteors(dt)
	_vfx.tick(dt, _cam.global_basis)
	_arena.tick(_clock, _dawn)
	_update_camera(raw_dt)
	_update_ui(raw_dt)

func _resolve_actor_collision() -> void:
	# Allow clearing underneath only while Boss is hoisted high aloft during snare_ult
	if _boss.hover_y >= 1.25:
		return
	var min_sep := HeroController.HERO_RADIUS + BossController.BODY_RADIUS
	var delta := Vector2(_hero.global_position.x - _boss.global_position.x, _hero.global_position.z - _boss.global_position.z)
	var dist := delta.length()
	if dist >= min_sep:
		return
	var n := delta / dist if dist > 0.001 else Vector2(-sin(_hero.yaw), -cos(_hero.yaw))
	var overlap := min_sep - dist
	# Weighted pushback: towering 3.6 m Boss resists (22%) while nimble Hero slides cleanly aside (78%)
	var h_share := 0.78 if _boss.state != "subdued" else 1.0
	var b_share := 1.0 - h_share
	var h_pos := Vector2(_hero.global_position.x, _hero.global_position.z) + n * (overlap * h_share)
	var b_pos := Vector2(_boss.global_position.x, _boss.global_position.z) - n * (overlap * b_share)
	var h_lim := ArenaBuilder.ARENA_RADIUS - 0.75
	var b_lim := ArenaBuilder.ARENA_RADIUS - 1.25
	if h_pos.length() > h_lim:
		h_pos = h_pos.normalized() * h_lim
		var rem := min_sep - h_pos.distance_to(b_pos)
		if rem > 0.0:
			var bn := (b_pos - h_pos).normalized() if h_pos.distance_to(b_pos) > 0.001 else -n
			b_pos += bn * rem
	if b_pos.length() > b_lim:
		b_pos = b_pos.normalized() * b_lim
		var rem := min_sep - h_pos.distance_to(b_pos)
		if rem > 0.0:
			var hn := (h_pos - b_pos).normalized() if h_pos.distance_to(b_pos) > 0.001 else n
			h_pos += hn * rem
	_hero.global_position.x = h_pos.x
	_hero.global_position.z = h_pos.y
	_boss.global_position.x = b_pos.x
	_boss.global_position.z = b_pos.y
	# Strip strictly inward closing velocity while preserving full tangential glide around Boss's flank
	var h_vn := _hero.vel.x * n.x + _hero.vel.z * n.y
	if h_vn < 0.0:
		_hero.vel.x -= n.x * h_vn
		_hero.vel.z -= n.y * h_vn
	var b_vn := _boss.vel.x * (-n.x) + _boss.vel.z * (-n.y)
	if b_vn < 0.0:
		_boss.vel.x += n.x * b_vn
		_boss.vel.z += n.y * b_vn

func _tick_qa(raw_dt: float) -> void:
	_qa_elapsed += raw_dt
	if _qa_combat:
		_hero.global_position = Vector3(0.0, 0.0, 2.35)
		_boss.global_position = Vector3(0.0, 0.0, -1.65)
		_hero.yaw = PI
		_boss.yaw = 0.0
		_hero.rotation.y = PI
		_boss.rotation.y = 0.0
		if not _qa_triggered and _qa_elapsed >= 0.45:
			_qa_triggered = true
			var push := Vector3(0.72, 0.0, -0.70).normalized()
			_boss.receive_damage(86.0, 68.0, push, 2, _cam.global_basis, true)
			_vfx.spawn_blood_decal(Vector3(-1.25, 0.0, -2.2), 0.35, 3.65)
			_vfx.spawn_blood_decal(Vector3(1.55, 0.0, -0.9), -0.42, 3.35)
			_vfx.spawn_blood_decal(Vector3(0.25, 0.0, -1.7), 0.15, 4.1)
			_vfx.spawn_blood_decal(Vector3(2.1, 0.0, -2.5), 0.8, 2.75)
			_vfx.spawn_floor_fracture(Vector3(0.05, 0.0, -0.85), 2.55, 1.22, 0.28, true)
			_vfx.spawn_floor_gouge(Vector3(-1.35, 0.0, 0.35), 2.35, 0.82, 0.92)
			_vfx.spawn_dust_ring(_boss.global_position, 0.45)
			_hero._weapon_trail.set_palette(Color(1.38, 1.15, 0.82), Color(0.24, 0.10, 0.06), 0.90, 0.54)
			_hero._weapon_trail.seed_arc(_hero.global_position, 1.25, 2.65, PI - 1.05, PI + 0.92, 1.56, 0.48)
			_boss.hit_flash = 0.0
			_hitstop = 0.0
		if _qa_elapsed >= 0.58:
			_save_qa_and_quit()
	else:
		if _qa_elapsed >= 0.65:
			_save_qa_and_quit()

func _save_qa_and_quit() -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(_qa_out)
	get_tree().quit()

func _execute_boss() -> void:
	if _exec_active or _grab_active or _boss.state == "subdued":
		return
	var to_b := Vector3(_boss.global_position.x - _hero.global_position.x, 0.0, _boss.global_position.z - _hero.global_position.z)
	_exec_fwd = to_b.normalized() if to_b.length_squared() > 0.001 else Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	_exec_origin = _boss.global_position
	_exec_active = true
	_exec_t = 0.0
	_exec_step = 0
	_hero.yaw = atan2(_exec_fwd.x, _exec_fwd.z)
	_hero.rotation.y = _hero.yaw
	_hero.vel = Vector3.ZERO
	_hero.invuln_timer = 1.65
	_clear_held_inputs()
	_boss.enter_executed()
	_boss.yaw = atan2(-_exec_fwd.x, -_exec_fwd.z)
	_boss.rotation.y = _boss.yaw
	_hero.begin_cinematic_action("execute", 1.18)
	_hero.force_pose("combo_1", 0.54, 0.09, true)
	_exec_skid_last = _exec_origin
	_exec_skid_step = 0
	_hero.set_trail_active(true, Color(0.78, 0.74, 0.66), Color(0.14, 0.07, 0.05), 0.26)
	_sfx.play("swing_blade", 0.6, 0.04)
	_sfx.set_bgm_duck(-4.5, 0.14)

func _tick_execution(raw_dt: float) -> void:
	# Continuous 3-beat close-quarters marionette execution (断线绝杀) synced to 60 Hz grounded Wukong footwork:
	# 0.00-0.19 sliding bow-step cross-chest cut | 0.19-0.28 upward follow-through | 0.28-0.74 tiger-leap cleave | 0.74-1.18 elastic settle & shove-back
	_exec_t += raw_dt
	if _hero._anim:
		_hero._anim.speed_scale = 0.54 if _exec_step < 2 else (0.31 if _exec_step == 2 else 1.0)
	var right_v := Vector3(-_exec_fwd.z, 0.0, _exec_fwd.x)
	var stand1 := _exec_origin - _exec_fwd * 1.62
	var stand2 := _exec_origin - _exec_fwd * 1.56 + right_v * 0.30
	if _exec_t < 0.19:
		var u := clampf(_exec_t / 0.19, 0.0, 1.0)
		_hero.global_position = _hero.global_position.lerp(stand1, 1.0 - exp(-26.0 * raw_dt))
		_hero.suspension_y = sin(u * PI) * 0.04
	elif _exec_step == 0:
		_exec_step = 1
		_hero.global_position = stand1
		_hero.suspension_y = 0.0
		_trigger_hitstop(0.072)
		_punch_camera(_exec_fwd, 0.42, -5.2, -0.046, 0.72)
		_boss.snap_random_cord(2)
		var exec_m := _hero.get_execute_dmg_mult()
		var first_dmg := minf(roundf(55.0 * exec_m), maxf(0.0, _boss.hp - 1.0)) if _boss.hp > 1.0 else 0.0
		_boss.receive_damage(first_dmg, 0.0, _exec_fwd, 1, _cam.global_basis, true, true)
		_rumble(0.62, 0.55, 0.16, 4)
		var cut_pt := _hero.get_blade_hit_point(0.66)
		_vfx.spawn_hero_slash_arc(stand1 + _exec_fwd * 0.24 + Vector3(0.0, 1.18, 0.0), _hero.yaw, 8.0, -28.0, -1.0, 0.78, 0.19, Color(1.66, 1.80, 2.12), Color(0.26, 0.36, 0.52), 0.72)
		_vfx.spawn_sparks(cut_pt, -_exec_fwd + Vector3.UP * 0.45, Color(3.8, 2.9, 1.5, 1.0), 0.90)
		_vfx.spawn_blood_burst(cut_pt, _exec_fwd.rotated(Vector3.UP, 0.62), 2, _cam.global_basis, true)
	elif _exec_t < 0.28:
		_hero.global_position = stand1
		_hero.suspension_y = 0.0
	elif _exec_step == 1:
		_exec_step = 2
		_hero.force_pose("slam", 0.31, 0.10, true)
		_sfx.play("swing_heavy", 1.2, 0.04, 1.06)
	elif _exec_t < 0.74:
		var u := clampf((_exec_t - 0.28) / 0.46, 0.0, 1.0)
		var su := u * u * (3.0 - 2.0 * u)
		# Modest additive vault height layered smoothly on top of slam's baked hipY leap (0.74 -> 1.15 m)
		_hero.suspension_y = sin(u * PI) * 0.18
		_hero.global_position = stand1.lerp(stand2, su)
	elif _exec_step == 2:
		_exec_step = 3
		_hero.global_position = stand2
		_hero.suspension_y = 0.0
		_trigger_hitstop(0.135)
		_slowmo = 0.24
		_punch_camera(_exec_fwd, 0.78, -6.8, 0.052, 1.0)
		_trigger_flash(Color(0.62, 0.05, 0.04, 0.22))
		_sfx.play("boss_slam", 2.0, 0.02)
		var cut_pt := _hero.get_blade_hit_point(0.66)
		var impact_xz := Vector3(cut_pt.x, 0.0, cut_pt.z)
		_vfx.spawn_hero_slash_arc(stand2 + _exec_fwd * 0.30 + Vector3(0.0, 1.22, 0.0), _hero.yaw, 12.0, -82.0, 1.0, 0.86, 0.22, Color(1.86, 1.56, 0.90), Color(0.46, 0.30, 0.16), 0.84)
		_vfx.spawn_sparks(cut_pt, -_exec_fwd + Vector3.UP * 0.55, Color(3.9, 2.85, 1.35, 1.0), 1.05)
		_vfx.spawn_floor_fracture(impact_xz, 2.85, 1.28, _hero.yaw, true)
		_vfx.spawn_dust_ring(impact_xz, 0.88)
		_vfx.spawn_blood_burst(cut_pt, _exec_fwd.rotated(Vector3.UP, 0.45), 2, _cam.global_basis, true)
		_vfx.spawn_blood_burst(cut_pt, _exec_fwd.rotated(Vector3.UP, -0.58), 2, _cam.global_basis, false)
		for k in 3:
			var ang := _hero.yaw + randf_range(-0.9, 0.9)
			_vfx.spawn_blood_decal(impact_xz + Vector3(sin(ang), 0.0, cos(ang)) * randf_range(0.5, 1.8), ang, randf_range(2.6, 3.8))
		_boss.posture = 0.0
		_boss.receive_damage(roundf(135.0 * _hero.get_execute_dmg_mult()), 0.0, _exec_fwd, 2, _cam.global_basis, true, true)
		if not _exec_active:
			return
		_rumble(0.88, 1.0, 0.34, 5)
		_hero.set_trail_active(false)
		# Begin smooth recovery out of slam apex so Hero never freezes stiff while Boss skids backward
		_hero.force_pose("idle", 1.0, 0.36, false, false)
		_exec_skid_last = Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
		_exec_skid_step = 0
		_vfx.spawn_drag_skid_step(_exec_skid_last + _exec_fwd * 0.18, _exec_fwd, 0.56, 0.48, 1.36, true)
	elif _exec_step >= 3:
		# Heavy knockback slide carving twin parallel scraped stone furrows underneath kneeling Boss's knees/greaves
		var pu := clampf((_exec_t - 0.74) / 0.42, 0.0, 1.0)
		var pe := 1.0 - pow(1.0 - pu, 2.7)
		var boss_dest := _exec_origin + _exec_fwd * (2.35 * pe)
		var b2 := Vector2(boss_dest.x, boss_dest.z)
		var b_lim := ArenaBuilder.ARENA_RADIUS - 1.3
		if b2.length() > b_lim:
			b2 = b2.normalized() * b_lim
			boss_dest = Vector3(b2.x, 0.0, b2.y)
		_boss.global_position = boss_dest
		var cur_xz := Vector3(boss_dest.x, 0.0, boss_dest.z)
		var moved := cur_xz.distance_to(_exec_skid_last)
		if moved >= 0.38:
			var mid := _exec_skid_last.lerp(cur_xz, 0.5)
			_vfx.spawn_drag_skid_step(mid, _exec_fwd, moved, 0.48, lerpf(1.36, 0.94, pu), (_exec_skid_step % 2) == 0)
			_exec_skid_last = cur_xz
			_exec_skid_step += 1
		var sep_need := (HeroController.HERO_RADIUS + BossController.BODY_RADIUS + 0.06) * clampf(pe * 1.4, 0.0, 1.0)
		var away := Vector2(_hero.global_position.x - _boss.global_position.x, _hero.global_position.z - _boss.global_position.z)
		var cur_sep := away.length()
		if cur_sep < sep_need:
			var away_n := away / cur_sep if cur_sep > 0.001 else Vector2(-_exec_fwd.x, -_exec_fwd.z)
			var h2 := (Vector2(_boss.global_position.x, _boss.global_position.z) + away_n * sep_need).limit_length(ArenaBuilder.ARENA_RADIUS - 0.8)
			_hero.global_position = Vector3(h2.x, 0.0, h2.y)
	_boss.tick_recoil(raw_dt)
	_hero.tick_recoil(raw_dt)
	_hero.model_slot.position.y = _hero.suspension_y
	var early_chain := _exec_t >= 1.08 and _hero.buffered_atk > 0.0 and _boss.hp > 0.0
	if _exec_t >= 1.18 or early_chain:
		_exec_active = false
		if _sfx and _phase == "playing":
			_sfx.set_bgm_duck(0.0, 0.38)
		_hero.suspension_y = 0.0
		_hero.model_slot.position = Vector3.ZERO
		_hero.set_trail_active(false)
		if _boss.hp > 0.0:
			_boss.state = "recover"
			_boss.state_timer = 0.0
			_boss.state_duration = 0.95
			_boss.attack_cooldown = 1.15
		if early_chain:
			_hero.action = "idle"
			_hero.combo_step = 0
			_hero._run_combo(_boss.global_position)
			if not _hero.is_attacking():
				_hero.force_pose("idle", 1.0, 0.24, false)
		else:
			_hero.action = "idle"
			_hero.force_pose("idle", 1.0, 0.24, false)

func _on_boss_ult_started() -> void:
	_ult_lane_dir = Vector3.ZERO
	_ult_lane_resolved = false
	_ult_missed_dodge = false
	_resolved_swing_uid = -1

func _start_ult_counter(boss_override := Vector3.INF) -> void:
	if _ult_counter_active or _exec_active or _grab_active:
		return
	_ult_counter_active = true
	_ult_counter_t = 0.0
	_ult_counter_step = 0
	_uc_start = Vector3(_hero.global_position.x, 0.0, _hero.global_position.z)
	var bpos := _boss.global_position if boss_override == Vector3.INF else boss_override
	_uc_boss_pos = Vector3(bpos.x, 0.0, bpos.z)
	_uc_boss_y = maxf(0.0, _boss.hover_y)
	var delta := _uc_boss_pos - _uc_start
	_uc_dir = delta.normalized() if delta.length_squared() > 0.01 else Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	var stand_dist := BossController.BODY_RADIUS + 0.96
	_uc_end = _uc_boss_pos - _uc_dir * stand_dist
	var e2 := Vector2(_uc_end.x, _uc_end.z)
	if e2.length() > ArenaBuilder.ARENA_RADIUS - 0.9:
		e2 = e2.normalized() * (ArenaBuilder.ARENA_RADIUS - 0.9)
		_uc_end = Vector3(e2.x, 0.0, e2.y)

	_hero.vel = Vector3.ZERO
	_clear_held_inputs()
	_hero.invuln_timer = 1.25
	_hero.stamina = HeroController.MAX_STAMINA
	_hero.yaw = atan2(_uc_dir.x, _uc_dir.z)
	_hero.rotation.y = _hero.yaw
	_hero.begin_cinematic_action("counter", 0.74)
	_hero.force_pose("vault_leap", 1.32, 0.08, true)
	_hero.set_trail_active(true)

	_boss.state = "executed" # suspend mid-air cleanly while Hero launches the flying break-strike
	_boss.ult_invulnerable = true
	_boss.vel = Vector3.ZERO
	_boss.global_position = _uc_boss_pos
	_boss.hover_y = _uc_boss_y
	_boss.yaw = atan2(-_uc_dir.x, -_uc_dir.z)
	_boss.rotation.y = _boss.yaw

	_hitstop = 0.075
	_slowmo = 0.16
	_sfx.play("dodge_perfect", 1.6, 0.02)
	_vfx.spawn_refract_wave(_uc_start + Vector3(0.0, 1.15, 0.0), 5.6, 0.032, 0.26, Color(0.60, 0.96, 0.92), _cam.global_basis)
	_vfx.spawn_dust_ring(_uc_start, 0.78)
	_punch_camera(-_uc_dir, 0.24, 3.2, 0.024, 0.36)

func _tick_ult_counter(raw_dt: float) -> void:
	_ult_counter_t += raw_dt
	var strike_t := 0.34
	if _ult_counter_t < strike_t:
		var u := clampf(_ult_counter_t / strike_t, 0.0, 1.0)
		var fly := u * u * (3.0 - 2.0 * u)
		_hero.global_position = _uc_start.lerp(_uc_end, fly)
		var peak_y := maxf(1.38, _uc_boss_y + 0.58)
		_hero.suspension_y = sin(u * PI) * peak_y
		_hero.model_slot.position = Vector3(0.0, _hero.suspension_y, 0.0)
		_hero.model_slot.rotation = Vector3(lerpf(0.30, -0.14, u), 0.0, 0.0)
		if _ult_counter_step == 0 and u >= 0.58:
			_ult_counter_step = 1
			_hero.force_pose("slam", 1.35, 0.08, true)
			_sfx.play("swing_heavy", 0.9, 0.04)
	elif _ult_counter_step < 2:
		_ult_counter_step = 2
		_hero.global_position = _uc_end
		_hero.suspension_y = maxf(0.18, _uc_boss_y * 0.22)
		_hero.model_slot.position = Vector3(0.0, _hero.suspension_y, 0.0)
		_hero.model_slot.rotation = Vector3.ZERO
		_boss.global_position = _uc_boss_pos
		_boss.interrupt_ult_to_stagger(46.0, 64.0, _uc_dir, _cam.global_basis)
		_vfx.spawn_floor_fracture(_uc_boss_pos, 3.45, 1.32, _hero.yaw, true)
		_vfx.spawn_refract_wave(_uc_boss_pos + Vector3(0.0, 1.45, 0.0), 6.2, 0.036, 0.28, Color(0.95, 0.90, 0.72), _cam.global_basis)
		_hitstop = 0.11
		_slowmo = 0.22
		_sfx.play("boss_slam", 2.0, 0.02)
		_punch_camera(_uc_dir, 0.68, -4.8, -0.042, 0.88)
		_rumble(0.86, 0.96, 0.30, 5)
	else:
		var lu := clampf((_ult_counter_t - strike_t) / 0.40, 0.0, 1.0)
		_hero.suspension_y = lerpf(_hero.suspension_y, 0.0, 1.0 - exp(-18.0 * raw_dt))
		_hero.model_slot.position = Vector3(0.0, _hero.suspension_y, 0.0)
		_hero.model_slot.rotation = _hero.model_slot.rotation.lerp(Vector3.ZERO, 1.0 - exp(-16.0 * raw_dt))
		_boss.global_position += _uc_dir * (3.2 * raw_dt * (1.0 - lu))
		var b2 := Vector2(_boss.global_position.x, _boss.global_position.z)
		if b2.length() > ArenaBuilder.ARENA_RADIUS - 1.3:
			b2 = b2.normalized() * (ArenaBuilder.ARENA_RADIUS - 1.3)
			_boss.global_position = Vector3(b2.x, 0.0, b2.y)
	_boss.tick_recoil(raw_dt)
	_hero.tick_recoil(raw_dt)
	if _ult_counter_t >= 0.74:
		_ult_counter_active = false
		_hero.suspension_y = 0.0
		_hero.model_slot.position = Vector3.ZERO
		_hero.model_slot.rotation = Vector3.ZERO
		_hero.action = "idle"
		_hero.set_trail_active(false)

func _point_seg_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa := Vector2(p.x - a.x, p.z - a.z)
	var ba := Vector2(b.x - a.x, b.z - a.z)
	var h := clampf(pa.dot(ba) / maxf(0.0001, ba.length_squared()), 0.0, 1.0)
	return (pa - ba * h).length()

func _on_boss_ult_line_hit(line_a: Vector3, line_b: Vector3, half_width: float, dmg: float, push_dir: Vector3) -> void:
	if _phase != "playing" or _exec_active or _grab_active or _ult_counter_active or _oau_active:
		return
	if _ult_lane_dir.length_squared() < 0.01 or _ult_lane_dir.dot(push_dir) < 0.94:
		_ult_lane_dir = push_dir
		_ult_lane_resolved = false
	if _ult_lane_resolved:
		return
	if _point_seg_dist_xz(_hero.global_position, line_a, line_b) > half_width:
		return
	# Ultimate silk slashes are unblockable — Hero must dodge; perfect dodge triggers flying shatter-counter!
	var res := _hero.apply_damage(dmg, push_dir, _cam.global_basis, true)
	match res:
		"dodge":
			_ult_lane_resolved = true
			if _hero.is_perfect_dodge():
				_start_ult_counter()
			else:
				_hitstop = 0.055
				_slowmo = 0.16
				_punch_camera(push_dir, 0.14, 2.2, 0.014, 0.16)
		"hit", "miracle":
			_ult_lane_resolved = true
			_ult_missed_dodge = true
			_boss.ult_invulnerable = true
			_boss.ult_tethers = mini(_boss.ult_tethers + 1, 2)
			_hitstop = 0.075
			_punch_camera(push_dir, 0.46, 2.8, 0.034, 0.68)
			_trigger_flash(Color(0.45, 0.02, 0.02, 0.16))

func _on_boss_ult_cage_snap(cage_center: Vector3, cage_radius: float) -> void:
	if _phase != "playing" or _ult_counter_active or _exec_active:
		return
	var d := Vector2(_hero.global_position.x - cage_center.x, _hero.global_position.z - cage_center.z).length()
	var inside := d <= cage_radius + 0.35
	# Closing silk cage cannot be blocked or parried — only dodging avoids capture; perfect dodge launches flying counter!
	if _hero.dodge_iframes > 0.0:
		if inside and _hero.is_perfect_dodge():
			_start_ult_counter(cage_center)
			return
		_boss.ult_invulnerable = false
		_sfx.play("parry_perfect", -4.5, 0.16)
		_punch_camera(Vector3.BACK, 0.24, -1.8, 0.016, 0.42)
		_boss.posture = minf(BossController.MAX_POSTURE - 1.0, _boss.posture + 24.0)
		return
	if not inside and _boss.ult_tethers == 0 and not _ult_missed_dodge:
		_boss.ult_invulnerable = false
		_sfx.play("parry_perfect", -5.2, 0.18)
		_punch_camera(Vector3.BACK, 0.22, -1.6, 0.014, 0.38)
		_boss.posture = minf(BossController.MAX_POSTURE - 1.0, _boss.posture + 24.0)
		return
	# Failed to dodge closing silk cage: Boss triggers lethal puppet-snare decapitation CG -> arterial blood fountain -> 「完败」
	_boss.ult_invulnerable = true
	_grab_active = true
	_grab_t = 0.0
	_grab_step = 0
	_grab_fountain_mask = 0
	_grab_drop_y = 0.92
	_grab_center = cage_center
	_grab_boss_start_pos = _boss.global_position
	_grab_boss_start_y = maxf(1.2, _boss.hover_y)
	var dd := Vector3(_hero.global_position.x - cage_center.x, 0.0, _hero.global_position.z - cage_center.z)
	if dd.length_squared() < 0.04:
		dd = Vector3(sin(_boss.yaw), 0.0, cos(_boss.yaw))
	_grab_dir = dd.normalized()
	_hero.vel = Vector3.ZERO
	_clear_held_inputs()
	_hero.yaw = atan2(_grab_dir.x, _grab_dir.z)
	_hero.rotation.y = _hero.yaw
	_hero.begin_cinematic_action("grabbed", 2.45)
	_hero.force_pose("dodge", 0.14, 0.08, true)
	if _hud_root:
		_hud_root.visible = false
	_boss.state = "executed" # pause normal AI while decapitation choreography runs
	_boss._clear_timing_glint()
	_boss._play_clip("ult_hover", 0.18, false, 0.04)
	_boss.set_ult_grab_visual(true, _hero.global_position + Vector3(0.0, 0.45, 0.0), _hero.yaw)
	_sfx.play("posture_break", 1.4, 0.08)

func _tick_ult_grab(raw_dt: float) -> void:
	# 4-beat lethal marionette decapitation CG:
	# 0.00-0.48 hoist bound in taut silk while Boss descends behind | 0.48-0.74 neck-line razor glint & blazing horizontal twin-blade decapitation slash
	# 0.74-1.88 severed neck vertical arterial blood fountain CG & slack-cord collapse onto wet bricks | 1.88+ splash-ink 「完败」 slam reveal
	_grab_t += raw_dt
	var side := Vector3(-_grab_dir.z, 0.0, _grab_dir.x)
	var behind_pos := _grab_center - _grab_dir * 2.02 - side * 0.52
	var cross_pos := _grab_center - _grab_dir * 1.48 + side * 1.32
	if _grab_t < 0.48:
		var u := clampf(_grab_t / 0.48, 0.0, 1.0)
		var lift := 1.0 - pow(1.0 - u, 2.5)
		_hero.global_position = _hero.global_position.lerp(_grab_center, 1.0 - exp(-15.0 * raw_dt))
		_hero.suspension_y = lerpf(0.0, _grab_drop_y, lift)
		_hero.model_slot.position = Vector3(sin(_grab_t * 48.0) * 0.022, _hero.suspension_y, 0.0)
		_hero.model_slot.rotation = Vector3(0.08 * lift, 0.0, sin(_grab_t * 28.0) * 0.045)
		_boss.global_position = _grab_boss_start_pos.lerp(behind_pos, lift)
		_boss.yaw = lerp_angle(_boss.yaw, atan2(_grab_dir.x, _grab_dir.z), 1.0 - exp(-14.0 * raw_dt))
		_boss.rotation.y = _boss.yaw
		_boss.hover_y = lerpf(_grab_boss_start_y, 0.0, lift)
		_boss.set_ult_grab_visual(true, Vector3(_hero.global_position.x, _hero.suspension_y, _hero.global_position.z), _hero.yaw)
	elif _grab_t < 0.74:
		var neck := _hero.get_neck_world_pos()
		if _grab_step == 0:
			_grab_step = 1
			_boss._play_clip("slash_b", 0.05, true, 0.42)
			_boss._spawn_timing_glint(3, 0.20, true, neck, 1.58)
		if _grab_step == 1 and _grab_t >= 0.63:
			_grab_step = 2
			_boss._play_clip("slash_b", 0.02, true, 2.38)
			_boss._trigger_arc(Color(2.4, 0.86, 0.44), Color(0.58, 0.02, 0.02), 0.34, 1.25, 3)
			_sfx.play("boss_slash_heavy", 2.4, 0.02, 1.08)
		var su := clampf((_grab_t - 0.63) / 0.11, 0.0, 1.0)
		var se := 1.0 - pow(1.0 - su, 2.6)
		_boss.global_position = behind_pos.lerp(cross_pos, se)
		_boss.hover_y = 0.0
		_boss.yaw = lerp_angle(_boss.yaw, atan2(_grab_dir.x + side.x * 0.55, _grab_dir.z + side.z * 0.55), 1.0 - exp(-18.0 * raw_dt))
		_boss.rotation.y = _boss.yaw
		_hero.model_slot.position = Vector3(sin(_grab_t * 58.0) * 0.015, _hero.suspension_y, 0.0)
		_boss.set_ult_grab_visual(true, Vector3(_hero.global_position.x, _hero.suspension_y, _hero.global_position.z), _hero.yaw)
	elif _grab_step < 3:
		_grab_step = 3
		_boss.global_position = cross_pos
		_boss._clear_timing_glint()
		if _boss._anim:
			_boss._anim.speed_scale = 0.16
		var neck := _hero.get_neck_world_pos()
		_hero.set_decapitated(true)
		_trigger_hitstop(0.135)
		_slowmo = 0.28
		_sfx.play("boss_slam", 2.8, 0.01, 0.88)
		_sfx.play("parry_perfect", 1.8, 0.02, 1.62)
		_sfx.play("hurt", 2.4, 0.03, 0.82)
		_punch_camera(side, 0.72, -5.8, -0.056, 0.96)
		_trigger_flash(Color(0.52, 0.02, 0.02, 0.22))
		_vfx.spawn_hit_flare(neck, Color(3.4, 0.86, 0.62, 1.0), 4.2, true, _cam.global_basis)
		_vfx.spawn_refract_wave(neck, 5.4, 0.036, 0.24, Color(0.86, 0.16, 0.12), _cam.global_basis)
		_vfx.spawn_sparks(neck, side + Vector3.UP * 0.4, Color(3.4, 1.10, 0.50, 1.0), 0.70)
		_vfx.spawn_blood_burst(neck, (side * 0.92 + Vector3.UP * 0.38).normalized(), 1, _cam.global_basis, true)
		_vfx.spawn_blood_fountain(neck, (Vector3.UP + side * 0.14).normalized(), _cam.global_basis, 0.92)
		_rumble(0.95, 1.0, 0.38, 5)
	else:
		var neck_live := _hero.get_neck_world_pos()
		# Focused, tapering post-decapitation arterial pulses settling before the final ink reveal
		var pulse_times: Array[float] = [0.98, 1.24, 1.54]
		var pulse_str: Array[float] = [0.76, 0.52, 0.30]
		for pi in pulse_times.size():
			if (_grab_fountain_mask & (1 << pi)) == 0 and _grab_t >= pulse_times[pi]:
				_grab_fountain_mask |= (1 << pi)
				var spray_up := (Vector3.UP + side * (0.20 if pi % 2 == 0 else -0.14) + _grab_dir * 0.12).normalized()
				_vfx.spawn_blood_fountain(neck_live, spray_up, _cam.global_basis, pulse_str[pi])
				_sfx.play("hurt", -1.2 - float(pi) * 1.4, 0.10, 0.92 + float(pi) * 0.06)
				_punch_camera(Vector3.UP, 0.16, -0.8, 0.012 * (1.0 if pi % 2 == 0 else -1.0), 0.24)
		if _grab_t < 1.28:
			# Eerie brief vertical hang suspended by taut silk cords while fountain erupts straight upward
			var sway := sin((_grab_t - 0.74) * 18.0) * 0.032
			_hero.model_slot.position = Vector3(sway, _hero.suspension_y, 0.0)
			_hero.model_slot.rotation = Vector3(lerpf(0.08, 0.26, (_grab_t - 0.74) / 0.54), 0.0, sway * 1.6)
			_boss.set_ult_grab_visual(true, Vector3(_hero.global_position.x, _hero.suspension_y, _hero.global_position.z), _hero.yaw)
		else:
			if _grab_step == 3:
				_grab_step = 4
				_boss.set_ult_grab_visual(false, Vector3.ZERO)
				_sfx.play("parry_perfect", -2.5, 0.06, 1.44)
			var fu := clampf((_grab_t - 1.28) / 0.30, 0.0, 1.0)
			var fall := fu * fu
			_hero.suspension_y = lerpf(_grab_drop_y, 0.14, fall)
			_hero.model_slot.position = Vector3(0.0, _hero.suspension_y, fall * 0.42)
			_hero.model_slot.rotation = Vector3(lerpf(0.26, 1.48, fall), 0.0, lerpf(0.0, 0.18, fall))
			if _grab_step == 4 and fu >= 1.0:
				_grab_step = 5
				_sfx.play("boss_step", 2.2, 0.04, 0.66)
				_vfx.spawn_dust_ring(_hero.global_position + _grab_dir * 0.55, 0.86)
				_vfx.spawn_blood_decal(_hero.global_position + _grab_dir * 0.95, _hero.yaw, 2.45)
				_punch_camera(Vector3.DOWN, 0.30, 0.0, 0.018, 0.42)
		if _grab_t >= 1.88 and _phase == "playing":
			_trigger_decap_defeat()
	_boss.tick_recoil(raw_dt)
	if _grab_t >= 2.45:
		_grab_active = false
		_boss.clear_ult_visuals()
		_boss.hover_y = 0.0
		_boss._play_clip("combat_idle", 0.45, false, 0.55)

func _trigger_decap_defeat() -> void:
	_hero.nose_intact = false
	_hero.hp = 0.0
	_on_hero_died(true)
	_sfx.play("boss_slam", 2.4, 0.01, 0.72)
	_shake = maxf(_shake, 0.76)

func _on_boss_telegraph_flashed(perilous: bool, dur: float) -> void:
	_tele_dot_timer = maxf(_tele_dot_timer, dur)
	_tele_dot_peril = perilous
	if perilous:
		_trigger_flash(Color(0.98, 0.10, 0.06, 0.18))
		_rumble(0.42, 0.28, 0.12, 2)
	else:
		_trigger_flash(Color(0.20, 0.76, 1.0, 0.14))
		_rumble(0.30, 0.16, 0.09, 2)

func _grant_hero_focus(amount: float) -> void:
	var gained := _hero.add_focus(amount)
	if gained > 0:
		_focus_pulse = 1.0
		_sfx.play("parry_perfect", -11.8, 0.02, 1.48 + float(_hero.focus_pips()) * 0.10)

func _on_hero_strike(kind: String, weapon_id: String, combo_step: int, center: Vector3, radius: float, dmg: float, posture: float, _color: Color, spent_focus := 0) -> void:
	var fwd := Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	var finisher := combo_step == 3 and kind == "light"
	if kind == "heavy":
		_sfx.play("boss_slam", -2.5, 0.08)
		_vfx.spawn_dust_ring(center, 0.78)
	elif finisher:
		_vfx.spawn_dust_ring(center, 0.45)

	# Electrified storm tornadoes cannot be slashed away or deflected — only dodged
	for p in _vfx.projectiles:
		if p["from_hero"] or bool(p.get("is_tornado", false)):
			continue
		var node: Node3D = p["node"]
		var pd_xz := Vector2(node.global_position.x - center.x, node.global_position.z - center.z).length()
		if pd_xz <= radius + 1.15:
			_reflect_projectile(p)

	if _boss.state == "subdued":
		return
	var boss_hit_r := 0.72
	var dist := Vector2(_boss.global_position.x - center.x, _boss.global_position.z - center.z).length()
	if dist <= radius + boss_hit_r:
		var tier := 2 if (kind == "counter" or spent_focus >= 2) else (1 if (kind == "heavy" or finisher or spent_focus >= 1) else 0)
		var swing_dir := fwd.rotated(Vector3.UP, 0.45 if combo_step == 1 else (-0.45 if combo_step == 2 else 0.0)).normalized()
		var hit_res := _boss.receive_damage(dmg, posture, swing_dir, tier, _cam.global_basis, true, false, spent_focus >= 2)
		if hit_res == "invuln":
			_hero.apply_clang_recoil(-fwd)
			_trigger_hitstop(0.036)
			_punch_camera(-fwd, 0.18, 1.3, (0.016 if combo_step % 2 == 1 else -0.016), 0.26)
			_trigger_flash(Color(0.74, 0.84, 1.0, 0.06))
			_rumble(0.54, 0.12, 0.11, 2)
			return
		var rsign := -1.0 if combo_step == 2 else 1.0
		if hit_res == "armor_break":
			_trigger_hitstop(0.115)
			_slowmo = maxf(_slowmo, 0.22)
			_vfx.spawn_refract_wave(_boss.global_position + Vector3(0.0, 1.75, 0.0), 5.8, 0.036, 0.26, Color(1.0, 0.84, 0.46), _cam.global_basis)
			_punch_camera(fwd, 0.56, -4.4, 0.038 * rsign, 0.84)
			_trigger_flash(Color(1.0, 0.84, 0.48, 0.14))
			_rumble(0.88, 0.90, 0.26, 4)
			return
		if kind == "light":
			_grant_hero_focus(0.45 if hit_res == "punish" else 0.28)
		elif hit_res == "punish" and spent_focus == 0:
			_grant_hero_focus(0.45)
		if spent_focus >= 2:
			_vfx.spawn_refract_wave(_boss.global_position + Vector3(0.0, 1.65, 0.0), 4.6, 0.028, 0.22, Color(1.0, 0.82, 0.44), _cam.global_basis)
		if hit_res == "punish":
			_trigger_flash(Color(0.98, 0.84, 0.54, 0.07))
			_rumble(0.68, 0.56, 0.20, 3)
		var boss_stunned := _boss.state == "stunned"
		var std_hitstop := int(_gfx.get("hitstop", 1)) >= 2
		if boss_stunned:
			# Keep rapid punish combos on a kneeling Boss completely fluid with zero freeze on light taps
			if tier >= 1 or std_hitstop:
				_trigger_hitstop(0.036 if tier >= 2 else (0.022 if tier == 1 else 0.014))
			_punch_camera(fwd, 0.30 if tier >= 2 else 0.18, -2.0 if tier >= 2 else -1.2, (0.020 if tier >= 2 else 0.011) * rsign, 0.42 if tier >= 2 else 0.24)
			_rumble(0.54 if tier >= 2 else 0.36, 0.42 if tier >= 2 else 0.26, 0.12, 2)
		elif tier >= 2:
			_trigger_hitstop(0.064)
			_slowmo = maxf(_slowmo, 0.09)
			_punch_camera(fwd, 0.46, -3.6, 0.032 * rsign, 0.72)
			_rumble(0.64, 0.52, 0.18, 3)
		elif tier == 1 or hit_res == "punish":
			# Keep combo_3 loop crisp without muddy time-scale dips during continuous light slashing
			if kind != "light" or std_hitstop:
				_trigger_hitstop(0.044)
			if kind != "light":
				_slowmo = maxf(_slowmo, 0.06)
			_punch_camera(fwd, 0.30, -2.1, 0.020 * rsign, 0.48)
			_rumble(0.48, 0.42, 0.14, 2)
		else:
			# Routine light slashes confirm hits via Boss recoil, sparks, audio, and micro camera kick — no loop-halting freeze in brisk mode
			if std_hitstop:
				_trigger_hitstop(0.030 if weapon_id == "staff" else 0.024)
			_punch_camera(fwd, 0.14, -0.9, 0.009 * rsign, 0.22)
			_rumble(0.20, 0.12, 0.07, 1)

func _reflect_projectile(p: Dictionary) -> void:
	p["from_hero"] = true
	(p["smat"] as ShaderMaterial).set_shader_parameter("reflected", 1.0)
	if p.has("omat"):
		(p["omat"] as ShaderMaterial).set_shader_parameter("reflected", 1.0)
	(p["hmat"] as StandardMaterial3D).albedo_color = Color(0.28, 1.35, 1.22, 0.10)
	var pos := (p["node"] as Node3D).global_position
	var aim_xz := Vector3(_boss.global_position.x - pos.x, 0.0, _boss.global_position.z - pos.z)
	var aim := aim_xz.normalized() if aim_xz.length_squared() > 0.001 else Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	p["vel"] = aim * 21.5
	p["damage"] = 52.0
	p["life"] = minf(float(p["life"]), 1.2)
	var hit_mid := Vector3(pos.x, 1.45, pos.z)
	_sfx.play("parry_perfect", 1.5, 0.04)
	_hitstop = maxf(_hitstop, 0.085)
	_punch_camera(aim, 0.34, -3.0, 0.026, 0.56)
	_trigger_flash(Color(0.52, 0.98, 0.92, 0.20))
	_vfx.flash_impact_light(hit_mid, Color(0.52, 0.98, 0.90), 6.2, 0.14)
	_vfx.spawn_hit_flare(hit_mid, Color(0.65, 3.4, 3.1, 1.0), 4.0, true, _cam.global_basis)
	_vfx.spawn_sparks(hit_mid, aim, Color(0.75, 3.6, 3.2, 1.0), 0.9)

func _tick_projectiles(dt: float) -> void:
	for i in range(_vfx.projectiles.size() - 1, -1, -1):
		var p := _vfx.projectiles[i]
		p["life"] += dt
		var node: Node3D = p["node"]
		var vel: Vector3 = p["vel"]
		node.global_position += vel * dt
		if bool(p.get("is_tornado", false)):
			node.global_position.y = 0.0
			_vfx.update_tornado_visual(p, dt, _cam.global_position)
		var pos := node.global_position
		var hit_mid := Vector3(pos.x, 1.42, pos.z)
		var push_dir := Vector3(vel.x, 0.0, vel.z).normalized() if (vel.x * vel.x + vel.z * vel.z) > 0.001 else Vector3.BACK
		var remove: bool = float(p["life"]) > 4.2 or Vector2(pos.x, pos.z).length() > ArenaBuilder.ARENA_RADIUS + 4.0
		if not remove and p["from_hero"] and _boss.state != "subdued":
			var bd_xz := Vector2(pos.x - _boss.global_position.x, pos.z - _boss.global_position.z).length()
			if bd_xz <= BossController.BODY_RADIUS + 1.05:
				_boss.receive_damage(p["damage"], 36.0, push_dir, 1, _cam.global_basis, true)
				_vfx.spawn_dust_ring(pos, 0.72)
				_vfx.flash_impact_light(hit_mid, Color(0.48, 0.96, 0.88), 6.4, 0.16)
				_vfx.spawn_sparks(hit_mid, -push_dir, Color(0.85, 3.4, 3.1, 1.0), 0.78)
				remove = true
		elif not remove and not p["from_hero"] and _phase == "playing":
			var is_torn := bool(p.get("is_tornado", false))
			var hd_xz := Vector2(pos.x - _hero.global_position.x, pos.z - _hero.global_position.z).length()
			if hd_xz <= (1.04 if is_torn else 1.25):
				if not is_torn and _hero.is_perfect_guarding():
					_reflect_projectile(p)
					continue
				if _hero.dodge_iframes > 0.0 and not p["dodged"]:
					p["dodged"] = true
					_hero.apply_damage(0.0, push_dir, _cam.global_basis, is_torn)
					continue
				# Lightning tornadoes are strictly unblockable (guard/parry broken through — dodge only)
				_on_boss_hit_check(pos, 2.5, p["damage"], push_dir, is_torn)
				_vfx.spawn_dust_ring(pos, 0.68)
				_vfx.flash_impact_light(hit_mid, Color(0.62, 0.86, 1.0), 4.6, 0.14)
				_vfx.spawn_sparks(hit_mid, -push_dir, Color(1.45, 2.45, 4.45, 1.0), 0.80)
				remove = true
		if remove:
			_vfx.release_projectile(p)
			_vfx.projectiles.remove_at(i)

func _tick_meteors(dt: float) -> void:
	for i in range(_vfx.meteors.size() - 1, -1, -1):
		var m := _vfx.meteors[i]
		m["elapsed"] += dt
		var u: float = clampf(m["elapsed"] / m["duration"], 0.0, 1.0)
		var cmat: ShaderMaterial = m["cmat"]
		var rock: Node3D = m["rock"]
		var target: Vector3 = m["target"]
		var r: float = m["radius"]
		cmat.set_shader_parameter("progress", u)
		rock.global_position = target + Vector3(0.0, lerpf(17.5, 0.5, u * u), 0.0)
		rock.rotation += Vector3(2.4, 3.1, 1.5) * dt
		if u >= 1.0:
			_sfx.play("boss_slam", 0.5, 0.09)
			_vfx.spawn_dust_ring(target, 0.92)
			_vfx.spawn_sparks(target + Vector3(0.0, 0.35, 0.0), Vector3.UP, Color(2.8, 1.45, 0.55, 1.0), 0.65)
			_vfx.spawn_floor_fracture(target, r * 1.08, 1.32, randf_range(0.0, TAU), false)
			if _phase == "playing":
				var hd := Vector2(_hero.global_position.x - target.x, _hero.global_position.z - target.z).length()
				if hd <= r + 0.35:
					var push := (_hero.global_position - target).normalized()
					_on_boss_hit_check(target, r + 0.5, 34.0, push)
			(m["crack"] as Node3D).queue_free()
			rock.queue_free()
			_vfx.meteors.remove_at(i)

static func _seg_seg_closest(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> Array:
	# Exact 3D closest points & Euclidean distance between two line segments (Ericson, Real-Time Collision Detection)
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-6 and e <= 1e-6:
		return [p1.distance_to(p2), p1]
	if a <= 1e-6:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-6:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom != 0.0:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var c1 := p1 + d1 * s
	var c2 := p2 + d2 * t
	return [c1.distance_to(c2), c1.lerp(c2, 0.5)]

func _on_boss_blade_hit_check(base_a: Vector3, tip_a: Vector3, base_b: Vector3, tip_b: Vector3, hit_radius: float, dmg: float, push_dir: Vector3, swing_uid: int) -> void:
	# Physical swept blade-edge capsule check: damage applies strictly when steel intersects Hero's body
	if _phase != "playing" or _exec_active or _grab_active or _ult_counter_active or _oau_active:
		return
	if swing_uid == _resolved_swing_uid:
		return
	var cap_bot := Vector3(_hero.global_position.x, _hero.suspension_y + 0.18, _hero.global_position.z)
	var cap_top := Vector3(_hero.global_position.x, _hero.suspension_y + 1.88, _hero.global_position.z)
	var best_d := 1e9
	var best_pt := cap_top
	for si in 9:
		var u := float(si) * 0.125
		var sb := base_a.lerp(base_b, u)
		var st := tip_a.lerp(tip_b, u)
		var res_seg := _seg_seg_closest(sb, st, cap_bot, cap_top)
		var d := float(res_seg[0])
		if d < best_d:
			best_d = d
			best_pt = res_seg[1] as Vector3
	if best_d > hit_radius:
		return
	_resolved_swing_uid = swing_uid
	var is_sig := _boss.is_signature_move()
	var is_unblk := _boss.is_unblockable_move() if _boss.has_method("is_unblockable_move") else false
	var res := _hero.apply_damage(dmg, push_dir, _cam.global_basis, is_unblk, is_sig)
	_boss.notify_attack_outcome(res)
	match res:
		"parry":
			_hitstop = 0.155 if is_sig else 0.105
			_slowmo = 0.24 if is_sig else 0.13
			_vfx.spawn_sparks(best_pt, -push_dir, Color(1.05, 2.85, 4.10, 1.0) if is_sig else Color(4.0, 2.8, 1.35, 1.0), 1.08 if is_sig else 0.78)
			_punch_camera(push_dir, 0.56 if is_sig else 0.38, -4.6 if is_sig else -3.4, 0.036 if is_sig else 0.026, 0.86 if is_sig else 0.62)
			_trigger_flash(Color(0.45, 0.88, 1.0, 0.18) if is_sig else Color(0.95, 0.86, 0.64, 0.08))
			_rumble(0.92 if is_sig else 0.76, 0.72 if is_sig else 0.46, 0.22 if is_sig else 0.15, 4)
			_grant_hero_focus(1.0)
			if Vector2(_boss.global_position.x - _hero.global_position.x, _boss.global_position.z - _hero.global_position.z).length() <= 6.8:
				_boss.receive_damage(28.0 if is_sig else 14.0, 68.0 if is_sig else 38.0, -push_dir, 2 if is_sig else 1, _cam.global_basis, false)
			if is_sig:
				_boss.interrupt_signature_deflect(-push_dir)
		"guard":
			_rumble(0.56 if is_sig else 0.30, 0.48 if is_sig else 0.22, 0.16 if is_sig else 0.11, 2)
		"dodge":
			_trigger_hitstop(0.072) if is_sig else 0.052
			_slowmo = 0.22 if is_sig else 0.16
			_punch_camera(push_dir, 0.18, 2.4, 0.016, 0.22)
			_rumble(0.46 if is_sig else 0.32, 0.24 if is_sig else 0.16, 0.12 if is_sig else 0.09, 2)
			_grant_hero_focus(1.0)
			if is_sig:
				_hero.trigger_ghoststep(_boss.global_position, ArenaBuilder.ARENA_RADIUS)
		"hit":
			_vfx.spawn_sparks(best_pt, push_dir, Color(3.6, 1.9, 0.72, 1.0), 0.82 if is_sig else 0.48)
			_hitstop = 0.098 if is_sig else 0.058
			_punch_camera(push_dir, 0.64 if is_sig else 0.40, 3.6 if is_sig else 2.2, (1.0 if randi() % 2 == 0 else -1.0) * (0.044 if is_sig else 0.028), 0.90 if is_sig else 0.58)
			_trigger_flash(Color(0.58, 0.02, 0.02, 0.28) if is_sig else Color(0.45, 0.02, 0.02, 0.13))
			_rumble(0.84 if is_sig else 0.50, 0.94 if is_sig else 0.62, 0.28 if is_sig else 0.18, 3)

func _on_boss_hit_check(origin: Vector3, radius: float, dmg: float, push_dir: Vector3, unblockable := false) -> void:
	if _phase != "playing":
		return
	var d := Vector2(_hero.global_position.x - origin.x, _hero.global_position.z - origin.z).length()
	if d > radius:
		return
	var is_sig := (not unblockable) and _boss.is_signature_move()
	var res := _hero.apply_damage(dmg, push_dir, _cam.global_basis, unblockable, is_sig)
	_boss.notify_attack_outcome(res)
	match res:
		"parry":
			_hitstop = 0.155 if is_sig else 0.11
			_slowmo = 0.24 if is_sig else 0.14
			_punch_camera(push_dir, 0.56 if is_sig else 0.40, -4.6 if is_sig else -3.4, 0.036 if is_sig else 0.028, 0.86 if is_sig else 0.64)
			_trigger_flash(Color(0.45, 0.88, 1.0, 0.18) if is_sig else Color(0.95, 0.86, 0.64, 0.08))
			_rumble(0.92 if is_sig else 0.78, 0.72 if is_sig else 0.48, 0.22 if is_sig else 0.16, 4)
			_grant_hero_focus(1.0)
			if Vector2(_boss.global_position.x - _hero.global_position.x, _boss.global_position.z - _hero.global_position.z).length() <= 6.8:
				_boss.receive_damage(28.0 if is_sig else 14.0, 68.0 if is_sig else 38.0, -push_dir, 2 if is_sig else 1, _cam.global_basis, false)
			if is_sig:
				_boss.interrupt_signature_deflect(-push_dir)
		"guard":
			_rumble(0.56 if is_sig else 0.30, 0.48 if is_sig else 0.22, 0.16 if is_sig else 0.11, 2)
		"dodge":
			_trigger_hitstop(0.072) if (is_sig or unblockable) else 0.056
			_slowmo = 0.22 if (is_sig or unblockable) else 0.18
			_punch_camera(push_dir, 0.18, 2.4, 0.016, 0.20)
			_rumble(0.46 if (is_sig or unblockable) else 0.32, 0.24 if (is_sig or unblockable) else 0.16, 0.12 if (is_sig or unblockable) else 0.09, 2)
			_grant_hero_focus(1.0)
			if is_sig or unblockable:
				_hero.trigger_ghoststep(_boss.global_position, ArenaBuilder.ARENA_RADIUS)
		"hit":
			_hitstop = 0.098 if (is_sig or unblockable) else 0.062
			_punch_camera(push_dir, 0.64 if (is_sig or unblockable) else 0.44, 3.6 if (is_sig or unblockable) else 2.6, (1.0 if randi() % 2 == 0 else -1.0) * (0.044 if (is_sig or unblockable) else 0.030), 0.90 if (is_sig or unblockable) else 0.64)
			_trigger_flash(Color(0.50, 0.02, 0.02, 0.18) if (is_sig or unblockable) else Color(0.38, 0.02, 0.02, 0.09))
			_rumble(0.84 if (is_sig or unblockable) else 0.52, 0.94 if (is_sig or unblockable) else 0.66, 0.28 if (is_sig or unblockable) else 0.18, 3)

func _on_hero_dodged(perfect: bool) -> void:
	if not perfect:
		_cam_fov_offset = minf(5.4, _cam_fov_offset + 3.4)

func _on_hero_healed(_amount: float) -> void:
	pass

func _on_hero_miracle() -> void:
	_hitstop = 0.13
	_slowmo = 0.36
	_punch_camera(Vector3.BACK, 0.45, -4.0, 0.0, 0.72)

func _on_boss_phase2() -> void:
	if _sfx:
		_sfx.set_bgm_phase(2, 1.65)

func _on_boss_posture_broken() -> void:
	_hitstop = 0.042
	_slowmo = 0.10
	_rumble(0.84, 0.92, 0.24, 5)

func _start_defeat_cg() -> void:
	var was_exec := _exec_active
	_exec_active = false
	_ult_counter_active = false
	_grab_active = false
	if _oau_active:
		_oau_active = false
		_hero.one_arm_ult_active = false
		_hero.one_arm_ult_pose = 0
		if _hero._rim_light:
			_hero._rim_light.light_energy = 1.25
		_sfx.set_bgm_duck(0.0, 0.25)
	_defeat_cg_active = true
	_defeat_cg_t = 0.0
	_defeat_cg_step = 0
	_defeat_cg_was_kneel = was_exec
	var delta_xz := Vector3(_boss.global_position.x - _hero.global_position.x, 0.0, _boss.global_position.z - _hero.global_position.z)
	if delta_xz.length_squared() < 0.09:
		delta_xz = Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
	_defeat_cg_dir = delta_xz.normalized()
	_defeat_cg_boss_origin = Vector3(_boss.global_position.x, 0.0, _boss.global_position.z)
	var b_lim := ArenaBuilder.ARENA_RADIUS - 1.9
	var reel_v := Vector2(_defeat_cg_boss_origin.x + _defeat_cg_dir.x * 0.95, _defeat_cg_boss_origin.z + _defeat_cg_dir.z * 0.95).limit_length(b_lim)
	_defeat_cg_boss_reel = Vector3(reel_v.x, 0.0, reel_v.y)
	var h_sep := clampf(delta_xz.length(), 3.25, 4.45)
	var h_v := Vector2(_defeat_cg_boss_origin.x - _defeat_cg_dir.x * h_sep, _defeat_cg_boss_origin.z - _defeat_cg_dir.z * h_sep).limit_length(ArenaBuilder.ARENA_RADIUS - 1.1)
	_defeat_cg_hero_pos = Vector3(h_v.x, 0.0, h_v.y)

	_hero.vel = Vector3.ZERO
	_hero.suspension_y = 0.0
	_hero.model_slot.position = Vector3.ZERO
	_hero.model_slot.rotation = Vector3.ZERO
	_hero.set_trail_active(false)
	_hero.yaw = atan2(_defeat_cg_dir.x, _defeat_cg_dir.z)
	_hero.rotation.y = _hero.yaw
	_hero.begin_cinematic_action("idle", 3.6)
	_hero.force_pose("idle", 1.0, 0.30, false, false)

	_boss.defeat_cg_mode = true
	_boss.vel = Vector3.ZERO
	_boss.hover_y = 0.0
	_boss.yaw = atan2(-_defeat_cg_dir.x, -_defeat_cg_dir.z)
	_boss.rotation.y = _boss.yaw
	_boss.play_defeat_clip("kneel" if was_exec else "injured", 0.14, true, 0.34 if was_exec else 0.42)
	_spawn_cord_snap_burst(["lefthand", "righthand", "leftforearm", "rightforearm"], _defeat_cg_dir + Vector3.UP * 0.45, 1.32)
	var chest_pt := _defeat_cg_boss_origin + Vector3(0.0, 1.85, 0.0)
	_vfx.spawn_hit_flare(chest_pt, Color(2.8, 2.25, 1.25, 1.0), 3.4, true, _cam.global_basis)
	_vfx.spawn_refract_wave(chest_pt, 4.8, 0.030, 0.24, Color(0.95, 0.80, 0.46), _cam.global_basis)
	_punch_camera(_defeat_cg_dir, 0.48, -4.2, -0.032, 0.72)
	_rumble(0.75, 0.85, 0.28, 5)
	_trigger_hitstop(0.11)

func _spawn_cord_snap_burst(keys: Array[String], impulse_dir: Vector3, pitch: float) -> void:
	var pts: Array[Vector3] = _boss.snap_cords_by_keys(keys, impulse_dir)
	for p: Vector3 in pts:
		_vfx.spawn_sparks(p, impulse_dir, Color(3.2, 2.45, 1.18, 1.0), 0.78)
		_vfx.spawn_hit_flare(p, Color(2.9, 2.28, 1.28, 1.0), 1.65, false, _cam.global_basis)
	if not pts.is_empty():
		_sfx.play("parry_perfect", 0.6, 0.04, pitch)

func _tick_defeat_cg(raw_dt: float) -> void:
	# 4-beat marionette defeat CG (断线伏诛):
	# 0.00-0.70 recoil & forearm/hand strings snap | 0.70-1.60 shoulder/leg strings snap & drop to kneel
	# 1.60-2.68 twin head/spine master cords shatter, crossbar crashes down, lifeless forward collapse
	# 2.68-3.30 sunlit wide tableau -> golden 「击败」 reveal
	_defeat_cg_t += raw_dt
	var side := Vector3(-_defeat_cg_dir.z, 0.0, _defeat_cg_dir.x)
	_hero.global_position = _hero.global_position.lerp(_defeat_cg_hero_pos, 1.0 - exp(-5.2 * raw_dt))
	_hero.yaw = lerp_angle(_hero.yaw, atan2(_defeat_cg_dir.x, _defeat_cg_dir.z), 1.0 - exp(-8.0 * raw_dt))
	_hero.rotation.y = _hero.yaw
	_hero.tick_recoil(raw_dt)

	if _defeat_cg_t < 0.70:
		var u0 := 1.0 - pow(1.0 - clampf(_defeat_cg_t / 0.70, 0.0, 1.0), 2.5)
		_boss.global_position = _defeat_cg_boss_origin.lerp(_defeat_cg_boss_reel, u0)
	elif _defeat_cg_step < 1:
		_defeat_cg_step = 1
		_boss.global_position = _defeat_cg_boss_reel
		_spawn_cord_snap_burst(["leftshoulder", "rightshoulder", "leftleg", "rightleg"], side * 0.65 + Vector3.UP * 0.55, 1.44)
		_sfx.play("posture_break", 1.2, 0.03, 0.92)
		_punch_camera(side, 0.30, -3.8, 0.022, 0.44)
		_rumble(0.45, 0.58, 0.20, 4)
		if not _defeat_cg_was_kneel:
			_boss.play_defeat_clip("kneel_enter", 0.16, true, 0.92)
		else:
			_boss.play_defeat_clip("kneel", 0.20, false, 0.42)
	elif _defeat_cg_step < 2 and _defeat_cg_t >= 1.22:
		_defeat_cg_step = 2
		_boss.play_defeat_clip("kneel", 0.18, false, 0.28)
		var knee_pt := _boss.global_position + Vector3(0.0, 0.02, 0.0)
		_sfx.play("boss_slam", 0.85, 0.04, 0.88)
		_vfx.spawn_dust_ring(knee_pt, 0.82)
		_vfx.spawn_floor_fracture(knee_pt, 1.95, 0.82, _boss.yaw, false)
		_punch_camera(Vector3.DOWN, 0.22, -1.8, 0.015, 0.42)
		_rumble(0.35, 0.62, 0.18, 4)
	elif _defeat_cg_step < 3 and _defeat_cg_t >= 1.64:
		_defeat_cg_step = 3
		var head_p := _boss.get_head_world_pos()
		var core_p := _boss.global_position + Vector3(0.0, 1.25, 0.0)
		_spawn_cord_snap_burst(["head", "spine2"], -_defeat_cg_dir * 0.4 + Vector3.UP * 0.95, 1.62)
		_boss.drop_crossbar(_defeat_cg_dir * 1.85 + side * 1.15 + Vector3(0.0, 1.65, 0.0))
		_boss.set_defeat_anim_speed(0.0)
		_boss.shatter_puppet(_defeat_cg_dir, side)
		_sfx.play("gourd", 2.0, 0.01, 0.86)
		_sfx.play("posture_break", 2.0, 0.03, 0.78)
		_trigger_flash(Color(0.98, 0.84, 0.46, 0.26))
		_vfx.flash_impact_light(head_p, Color(1.0, 0.86, 0.52), 5.6, 0.30)
		_vfx.spawn_hit_flare(head_p, Color(3.2, 2.55, 1.38, 1.0), 4.0, true, _cam.global_basis)
		_vfx.spawn_refract_wave(core_p, 6.8, 0.042, 0.36, Color(0.98, 0.84, 0.46), _cam.global_basis)
		_vfx.spawn_sparks(core_p, Vector3.UP, Color(3.4, 2.65, 1.30, 1.0), 1.35)
		_vfx.spawn_dust_ring(_boss.global_position, 1.28)
		_punch_camera(-_defeat_cg_dir, 0.52, -5.0, -0.028, 0.84)
		_rumble(0.86, 1.0, 0.34, 5)
		if _boss._aura_light:
			_boss._aura_light.light_color = Color(0.84, 0.76, 0.62)
			_boss._aura_light.light_energy = 0.50

	if _boss.is_shattered():
		_boss.tick_shatter(raw_dt, ArenaBuilder.ARENA_RADIUS)
		if _defeat_cg_step < 4 and _defeat_cg_t >= 2.18:
			_defeat_cg_step = 4
			var drop_pt := _boss.global_position + Vector3(0.0, 0.02, 0.0)
			_sfx.play("boss_slam", 2.2, 0.02, 0.78)
			_vfx.spawn_dust_ring(drop_pt, 1.52)
			_vfx.spawn_floor_fracture(drop_pt, 3.15, 1.22, _boss.yaw, true)
			_punch_camera(Vector3.DOWN, 0.36, -2.0, 0.022, 0.62)
			_rumble(0.62, 0.82, 0.24, 4)

	_boss.tick_recoil(raw_dt)
	_boss.tick(raw_dt, _hero.global_position, false, ArenaBuilder.ARENA_RADIUS, {})

	if _defeat_cg_t >= 3.30:
		_finish_defeat_cg(false)

func _finish_defeat_cg(skipped: bool) -> void:
	if not _defeat_cg_active:
		return
	_defeat_cg_active = false
	var side := Vector3(-_defeat_cg_dir.z, 0.0, _defeat_cg_dir.x)
	_boss.snap_cords_by_keys(["lefthand", "righthand", "leftforearm", "rightforearm", "leftshoulder", "rightshoulder", "leftleg", "rightleg", "head", "spine2"], Vector3.UP)
	if skipped:
		_boss.global_position = _defeat_cg_boss_reel
		_boss.play_defeat_clip("kneel", 0.0, true, 0.0)
		_boss.settle_crossbar_on_floor(_defeat_cg_dir * 1.45 + side * 0.72)
		_dawn = 0.85
	_boss.set_defeat_anim_speed(0.0)
	if not _boss.is_shattered():
		_boss.shatter_puppet(_defeat_cg_dir, side)
	if skipped:
		for _i: int in 48:
			_boss.tick_shatter(0.03, ArenaBuilder.ARENA_RADIUS)
	_hero.global_position = _defeat_cg_hero_pos
	_hero.action = "idle"
	_hero.action_timer = 0.0
	_sfx.play("gourd", 1.4, 0.01, 1.02)
	_trigger_flash(Color(0.95, 0.78, 0.34, 0.24))
	_end_anim_t = 0.0
	_end_layer.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_boss_defeated() -> void:
	if _phase == "victory":
		return
	_phase = "victory"
	_end_is_defeat = false
	_end_anim_t = 0.0
	_clear_held_inputs()
	_stop_rumble()
	if _hud_root:
		_hud_root.visible = false
	_sfx.stop_duel_bgm(3.4)
	var has_art := _end_wanbai_rect != null and _tex_victory_jibai != null
	if _end_wanbai_rect:
		_end_wanbai_rect.texture = _tex_victory_jibai
		_end_wanbai_rect.visible = has_art
		_end_wanbai_rect.scale = Vector2.ONE * 1.92
		_end_wanbai_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_end_title.visible = not has_art
	_end_title.text = "击 败"
	_end_title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.38))
	if _end_retry_btn:
		_end_retry_btn.modulate.a = 0.0
	if _loadout_data.get("stats") is Dictionary:
		var st := _loadout_data["stats"] as Dictionary
		st["victories"] = int(st.get("victories", 0)) + 1
	var unlocked_new := _hero.equipment.unlock_weapon(&"zhang_miaodao") if _hero.equipment != null else false
	if _end_unlock_lbl:
		_end_unlock_lbl.visible = unlocked_new
		if unlocked_new:
			_end_unlock_lbl.text = "习得遗兵：张将遗刃·苗刀（可在「行囊整备」装备）"
	_save_persistent_loadout()
	_end_layer.visible = false
	_start_defeat_cg()

func _on_hero_died(immediate_overlay := false) -> void:
	if _phase == "defeat":
		return
	_phase = "defeat"
	if _sfx:
		_sfx.stop_duel_bgm(2.0)
	_end_is_defeat = true
	_end_anim_t = 0.0
	_clear_held_inputs()
	_stop_rumble()
	if _hud_root:
		_hud_root.visible = false
	_slowmo = 0.42
	_trigger_flash(Color(0.54, 0.02, 0.02, 0.28))
	if not immediate_overlay:
		_hero.play_death(_hero.last_hit_dir)
		_end_delay_t = 1.18
	else:
		_end_delay_t = 0.0
	var has_art := _end_wanbai_rect != null and _tex_defeat_wanbai != null
	if _end_wanbai_rect:
		_end_wanbai_rect.texture = _tex_defeat_wanbai
		_end_wanbai_rect.visible = has_art
		_end_wanbai_rect.scale = Vector2.ONE * 1.92
		_end_wanbai_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_end_title.visible = not has_art
	_end_title.text = "完 败"
	_end_title.add_theme_color_override("font_color", Color(0.84, 0.14, 0.10))
	if _end_retry_btn:
		_end_retry_btn.modulate.a = 0.0
	_end_layer.visible = immediate_overlay
	if immediate_overlay:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_weapon_changed(wid: String) -> void:
	if _weap_staff_lbl == null:
		return
	var active := Color(0.98, 0.84, 0.52, 0.98)
	var dim := Color(0.76, 0.68, 0.56, 0.64)
	_weap_staff_lbl.add_theme_color_override("font_color", active if wid == "staff" else dim)
	_weap_blade_lbl.add_theme_color_override("font_color", active if wid == "blade" else dim)

func _punch_camera(dir: Vector3, kick: float, fov_delta: float, roll: float, shake_val: float) -> void:
	_cam_kick += Vector3(dir.x, 0.0, dir.z) * kick
	if _cam_kick.length() > 1.05:
		_cam_kick = _cam_kick.normalized() * 1.05
	_cam_fov_offset = clampf(_cam_fov_offset + fov_delta, -5.5, 5.2)
	_cam_roll = clampf(_cam_roll + roll, -0.068, 0.068)
	_shake = maxf(_shake, shake_val)

func _trigger_flash(col: Color) -> void:
	_flash_color = col

func _update_camera(raw_dt: float) -> void:
	var desired_pos := Vector3.ZERO
	var desired_look := Vector3.ZERO
	if _phase == "title":
		var a := _clock * 0.18
		desired_pos = Vector3(sin(a) * 7.6, 2.38, cos(a) * 7.6 - 2.0)
		desired_look = Vector3(0.0, 2.30, -4.2)
	elif _phase == "defeat" and not _grab_active and _hero.is_dead:
		var fwd_d := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
		var right_d := Vector3(-fwd_d.z, 0.0, fwd_d.x)
		var du := clampf(_hero._death_t / 1.15, 0.0, 1.0)
		var ease_d := 1.0 - pow(1.0 - du, 2.2)
		var dist_d := lerpf(4.35, 3.85, ease_d)
		desired_pos = _hero.global_position - fwd_d * dist_d + right_d * lerpf(1.05, 1.95, ease_d) + Vector3(0.0, lerpf(1.62, 1.16, ease_d), 0.0)
		desired_look = (_hero.global_position + Vector3(0.0, lerpf(1.22, 0.34, ease_d), 0.0)).lerp(_boss.global_position + Vector3(0.0, 1.55, 0.0), 0.24)
	elif _defeat_cg_active:
		var side := Vector3(-_defeat_cg_dir.z, 0.0, _defeat_cg_dir.x)
		var b_pos := _boss.global_position
		var h_pos := _hero.global_position
		var head_p := _boss.get_head_world_pos()
		if _defeat_cg_t < 0.70:
			# Beat 0: heroic low over-the-shoulder two-shot gazing up as forearm & hand strings rupture
			var u0 := smoothstep(0.0, 0.70, _defeat_cg_t)
			desired_pos = h_pos - _defeat_cg_dir * lerpf(2.35, 2.70, u0) + side * lerpf(1.22, 1.58, u0) + Vector3(0.0, lerpf(1.22, 1.38, u0), 0.0)
			desired_look = head_p.lerp(b_pos + Vector3(0.0, 1.88, 0.0), 0.36)
		elif _defeat_cg_t < 1.60:
			# Beat 1: low right-to-front crane sweep tracking 张将 dropping onto his knees (crown safely framed)
			var u1 := smoothstep(0.70, 1.60, _defeat_cg_t)
			var ang := lerpf(0.95, 0.18, u1)
			var rad := lerpf(5.05, 4.05, u1)
			var horiz := (-_defeat_cg_dir * cos(ang) + side * sin(ang)) * rad
			desired_pos = b_pos + horiz + Vector3(0.0, lerpf(1.66, 1.42, u1), 0.0)
			desired_look = b_pos + Vector3(0.0, lerpf(2.42, 1.78, u1), 0.0)
		elif _defeat_cg_t < 2.68:
			# Beat 2: dramatic pull-out capturing master cords shattering & entire wooden puppet bursting apart onto the stone
			var u2 := smoothstep(1.60, 2.68, _defeat_cg_t)
			var drop_f := smoothstep(0.08, 0.85, u2)
			desired_pos = b_pos - _defeat_cg_dir * lerpf(3.75, 5.15, drop_f) - side * lerpf(0.75, 2.15, drop_f) + Vector3(0.0, lerpf(1.48, 2.08, drop_f), 0.0)
			desired_look = b_pos + Vector3(0.0, lerpf(1.76, 0.44, drop_f), 0.0)
		else:
			# Beat 3: wide sunlit tableau framing upright swordsman facing scattered wooden limbs, head, twin blades & crossbar
			var u3 := smoothstep(2.68, 3.35, _defeat_cg_t)
			var mid := h_pos.lerp(b_pos, 0.56)
			desired_pos = h_pos - _defeat_cg_dir * lerpf(3.15, 3.85, u3) + side * lerpf(2.65, 3.35, u3) + Vector3(0.0, lerpf(1.92, 2.28, u3), 0.0)
			desired_look = mid + Vector3(0.0, lerpf(0.62, 0.72, u3), 0.0)
	elif _phase == "victory":
		var a := _clock * 0.20
		var mid_v := _hero.global_position.lerp(_boss.global_position, 0.52)
		var side_v := Vector3(-_defeat_cg_dir.z, 0.0, _defeat_cg_dir.x)
		desired_pos = mid_v + (-_defeat_cg_dir * cos(0.60 + sin(a) * 0.28) + side_v * sin(0.60 + sin(a) * 0.28)) * 5.9 + Vector3(0.0, 2.36, 0.0)
		desired_look = mid_v + Vector3(0.0, 0.66, 0.0)
	elif _exec_active:
		var side := Vector3(-_exec_fwd.z, 0.0, _exec_fwd.x)
		var au := smoothstep(0.32, 0.72, _exec_t)
		var ang := lerpf(-1.22, 1.24, au)
		var cam_r := lerpf(4.30, 4.55, au)
		var focus_pt := _exec_origin - _exec_fwd * 0.56
		desired_pos = focus_pt + (side * sin(ang) - _exec_fwd * cos(ang)) * cam_r + Vector3(0.0, lerpf(1.60, 1.72, au), 0.0)
		desired_look = focus_pt + Vector3(0.0, 1.38 + _hero.suspension_y * 0.42, 0.0)
	elif _ult_counter_active:
		var side := Vector3(-_uc_dir.z, 0.0, _uc_dir.x)
		var mid := (_hero.global_position + Vector3(0.0, _hero.suspension_y + 1.25, 0.0)).lerp(_boss.global_position + Vector3(0.0, _boss.hover_y + 1.85, 0.0), 0.56)
		desired_pos = _hero.global_position - _uc_dir * 4.4 + side * 2.85 + Vector3(0.0, 1.55 + _hero.suspension_y * 0.45, 0.0)
		desired_look = mid
	elif _grab_active:
		var side := Vector3(-_grab_dir.z, 0.0, _grab_dir.x)
		if _grab_t < 0.74:
			var push_u := clampf(_grab_t / 0.74, 0.0, 1.0)
			desired_pos = _grab_center + side * lerpf(3.45, 2.55, push_u) + _grab_dir * lerpf(2.85, 2.15, push_u) + Vector3(0.0, lerpf(1.75, 2.08, push_u), 0.0)
			desired_look = _grab_center - _grab_dir * 0.35 + Vector3(0.0, 2.18, 0.0)
		else:
			var pull_u := clampf((_grab_t - 0.74) / 1.45, 0.0, 1.0)
			var ease_p := 1.0 - pow(1.0 - pull_u, 2.2)
			desired_pos = _grab_center + side * lerpf(3.15, 2.40, ease_p) + _grab_dir * lerpf(3.05, 5.25, ease_p) + Vector3(0.0, lerpf(1.52, 1.78, ease_p), 0.0)
			desired_look = _grab_center - _grab_dir * 0.45 + Vector3(0.0, lerpf(2.35, 1.92, ease_p), 0.0)
	elif _oau_active:
		var side_o := Vector3(-_oau_dir.z, 0.0, _oau_dir.x)
		var hp_o := _hero.global_position
		var bp_o := _boss.global_position
		if _oau_t < 0.38:
			# Beat 0: Shaw Brothers crash-zoom front-right onto one-armed crouch coil & gleaming blade
			var u0 := 1.0 - pow(1.0 - clampf(_oau_t / 0.38, 0.0, 1.0), 2.8)
			desired_pos = hp_o + _oau_dir * lerpf(3.35, 2.28, u0) - side_o * lerpf(1.78, 1.22, u0) + Vector3(0.0, lerpf(1.52, 1.12, u0), 0.0)
			desired_look = hp_o - side_o * 0.14 + Vector3(0.0, lerpf(1.26, 1.16, u0), 0.0)
			_cam_fov_offset = lerpf(_cam_fov_offset, -9.2 * u0, 1.0 - exp(-14.0 * raw_dt))
		elif _oau_t < 1.00:
			# Beat 1: ferocious low side orbit sweeping wide around the triple crimson-silver whirlwind slashes
			var u1 := smoothstep(0.38, 1.00, _oau_t)
			var ang := lerpf(-1.32, 0.98, u1)
			var mid_1 := hp_o.lerp(bp_o, 0.48)
			var rad_1 := lerpf(4.35, 5.10, sin(u1 * PI))
			desired_pos = mid_1 + (side_o * sin(ang) - _oau_dir * cos(ang)) * rad_1 + Vector3(0.0, lerpf(1.32, 1.62, u1), 0.0)
			desired_look = mid_1 + Vector3(0.0, 1.38, 0.0)
			_cam_fov_offset = lerpf(_cam_fov_offset, 5.5, 1.0 - exp(-10.0 * raw_dt))
		elif _oau_t < 1.44:
			# Beat 2: dramatic low broadside pan capturing the razor-low skim flash-through across the courtyard
			var u2 := smoothstep(1.00, 1.44, _oau_t)
			var mid_2 := _oau_cross_start.lerp(_oau_cross_end, 0.50)
			desired_pos = mid_2 + side_o * lerpf(5.35, 4.45, u2) + _oau_dir * lerpf(-0.9, 1.85, u2) + Vector3(0.0, lerpf(1.18, 1.04, u2), 0.0)
			desired_look = hp_o.lerp(_oau_mark_pos, 0.45) + Vector3(0.0, 1.18, 0.0)
			_cam_fov_offset = lerpf(_cam_fov_offset, 7.8 * (1.0 - u2), 1.0 - exp(-14.0 * raw_dt))
		else:
			# Beat 3: iconic back-to-back Shawscope tableau — low beside Hero's lowered blade looking straight back at frozen Boss
			var u3 := smoothstep(1.44, 2.14, _oau_t)
			var boom_f := smoothstep(0.40, 0.62, u3)
			desired_pos = hp_o + _oau_dir * lerpf(2.25, 2.85, boom_f) - side_o * lerpf(1.22, 1.68, u3) + Vector3(0.0, lerpf(0.98, 1.24, boom_f), 0.0)
			desired_look = hp_o.lerp(bp_o, lerpf(0.56, 0.72, boom_f)) + Vector3(0.0, lerpf(1.18, 1.44, boom_f), 0.0)
			_cam_fov_offset = lerpf(_cam_fov_offset, lerpf(-6.5, 3.8, boom_f), 1.0 - exp(-11.0 * raw_dt))
	elif _hero.action == "skill" and _hero.skills != null and _hero.skills.active_skill != null and _hero.skills.active_skill.id == &"staff_subdue" and _phase == "playing":
		var sf := Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
		var sr := Vector3(-sf.z, 0.0, sf.x)
		var su_c := clampf(_hero.action_timer / maxf(0.01, _hero.action_dur), 0.0, 1.0)
		var swell_s := sin(clampf(su_c / 0.62, 0.0, 1.0) * PI)
		desired_pos = _hero.global_position - sf * lerpf(4.2, 5.5, swell_s) + sr * lerpf(1.6, 2.8, su_c) + Vector3(0.0, lerpf(1.25, 2.25, swell_s), 0.0)
		desired_look = (_hero.global_position + Vector3(0.0, 1.38 + swell_s * 0.45, 0.0)).lerp(_boss.global_position + Vector3(0.0, 1.55, 0.0), 0.48)
		_cam_fov_offset = lerpf(_cam_fov_offset, lerpf(-6.0, 5.2, smoothstep(0.48, 0.64, su_c)), 1.0 - exp(-12.0 * raw_dt))
	elif _hero.action == "judgment" and _phase == "playing":
		var jf := Vector3(sin(_hero.yaw), 0.0, cos(_hero.yaw))
		var jr := Vector3(-jf.z, 0.0, jf.x)
		var ju := clampf(_hero.action_timer / maxf(0.01, _hero.action_dur), 0.0, 1.0)
		var swell := sin(clampf(ju / 0.56, 0.0, 1.0) * PI)
		desired_pos = _hero.global_position - jf * lerpf(4.6, 5.8, swell) + jr * lerpf(1.25, 2.35, ju) + Vector3(0.0, lerpf(1.52, 2.15, swell), 0.0)
		desired_look = (_hero.global_position + Vector3(0.0, lerpf(1.35, 1.85, swell), 0.0)).lerp(_boss.global_position + Vector3(0.0, 1.72, 0.0), 0.42)
	else:
		var to_boss := _boss.global_position - _hero.global_position
		var sep := Vector2(to_boss.x, to_boss.z).length()
		var ult_cam_t := clampf(_boss.hover_y / 1.45, 0.0, 1.0) if _boss.state == "snare_ult" else 0.0
		if _locked and _boss.state != "subdued":
			var want := atan2(to_boss.x, to_boss.z)
			_cam_yaw = lerp_angle(_cam_yaw, want, 1.0 - exp(-9.5 * raw_dt))
			var base_pitch := lerpf(0.02, 0.055, clampf((sep - 2.8) / 4.2, 0.0, 1.0))
			var target_pitch := lerpf(base_pitch, 0.018, ult_cam_t)
			_cam_pitch = lerpf(_cam_pitch, target_pitch, 1.0 - exp(-5.8 * raw_dt))
		var close_relief := lerpf(0.60, 0.0, clampf((sep - 2.6) / 3.8, 0.0, 1.0))
		var dist := lerpf(4.35 + close_relief, 7.45, ult_cam_t) if _locked else 3.95
		var shoulder := 0.82
		var fwd := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		desired_pos = Vector3(
			_hero.global_position.x - fwd.x * dist * cos(_cam_pitch) + right.x * shoulder,
			1.56 + dist * sin(_cam_pitch),
			_hero.global_position.z - fwd.z * dist * cos(_cam_pitch) + right.z * shoulder
		)
		if _locked:
			var hero_anchor := _hero.global_position + Vector3(0.0, 1.42, 0.0)
			var boss_anchor := _boss.global_position + Vector3(0.0, (2.22 if sep < 5.5 else 2.08) + _boss.hover_y * 0.58, 0.0)
			desired_look = hero_anchor.lerp(boss_anchor, lerpf(0.66, 0.72, ult_cam_t))
		else:
			desired_look = _hero.global_position + fwd * 12.0 + Vector3(0.0, 1.88 - _cam_pitch * 3.4, 0.0)

	_cam_pos = _cam_pos.lerp(desired_pos, 1.0 - exp(-11.5 * raw_dt))
	_cam_look = _cam_look.lerp(desired_look, 1.0 - exp(-14.0 * raw_dt))
	_cam_kick *= exp(-14.0 * raw_dt)
	_cam_roll *= exp(-15.0 * raw_dt)
	_cam_fov_offset *= exp(-11.5 * raw_dt)
	_cam.fov = BASE_FOV + _cam_fov_offset

	_shake = maxf(0.0, _shake - raw_dt * 2.5)
	var s := _shake * _shake * 0.40
	var jitter := Vector3(randf_range(-0.5, 0.5) * s, randf_range(-0.42, 0.42) * s, randf_range(-0.5, 0.5) * s)
	_cam.global_position = _cam_pos + _cam_kick + jitter
	if _cam.global_position.distance_squared_to(_cam_look) > 0.001:
		_cam.look_at(_cam_look, Vector3.UP)
	if absf(_cam_roll) > 0.0005:
		_cam.rotate_object_local(Vector3.BACK, _cam_roll)

func _style_button(btn: Button, size_px := 22) -> void:
	btn.add_theme_font_override("font", _serif_font)
	btn.add_theme_font_size_override("font_size", size_px)
	btn.add_theme_color_override("font_color", Color(0.94, 0.84, 0.62))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.82))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.07, 0.045, 0.038, 0.78)
	normal.border_color = Color(0.76, 0.58, 0.30, 0.62)
	normal.set_border_width_all(1)
	normal.set_content_margin_all(12)
	normal.content_margin_left = 40
	normal.content_margin_right = 40
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.07, 0.05, 0.88)
	hover.border_color = Color(0.98, 0.82, 0.48, 0.92)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.82))

func _build_minimal_ui() -> void:
	# Subtle RCAS local contrast sharpening pass strictly behind UI layers (leaves crisp native serif fonts untouched)
	var sharp_shader := load("res://shaders/screen_sharpen.gdshader") as Shader
	if sharp_shader != null:
		var sharp_layer := CanvasLayer.new()
		sharp_layer.layer = 0
		add_child(sharp_layer)
		var sharp_rect := ColorRect.new()
		sharp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		sharp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var smat := ShaderMaterial.new()
		smat.shader = sharp_shader
		smat.set_shader_parameter("strength", 0.40)
		smat.set_shader_parameter("clamp_limit", 0.12)
		sharp_rect.material = smat
		sharp_layer.add_child(sharp_rect)
		_sharp_rect = sharp_rect

	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)

	_vignette_flash = ColorRect.new()
	_vignette_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_flash.color = Color(0, 0, 0, 0)
	layer.add_child(_vignette_flash)

	# --- Combat HUD: restrained Sekiro/Wukong hairlines only ---
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	layer.add_child(_hud_root)

	# Boss bar (top center)
	var b_wrap := Control.new()
	b_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	b_wrap.offset_left = -310
	b_wrap.offset_right = 310
	b_wrap.offset_top = 34
	b_wrap.offset_bottom = 86
	_hud_root.add_child(b_wrap)

	var b_name := Label.new()
	b_name.text = "张 将"
	b_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_name.set_anchors_preset(Control.PRESET_TOP_WIDE)
	b_name.add_theme_font_override("font", _serif_font)
	b_name.add_theme_font_size_override("font_size", 24)
	b_name.add_theme_color_override("font_color", Color(0.93, 0.85, 0.72, 0.96))
	b_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
	b_name.add_theme_constant_override("shadow_offset_y", 2)
	b_wrap.add_child(b_name)

	var b_bg := ColorRect.new()
	b_bg.color = Color(0.05, 0.03, 0.025, 0.78)
	b_bg.position = Vector2(0, 34)
	b_bg.size = Vector2(620, 9)
	b_wrap.add_child(b_bg)

	_boss_hp_trail = ColorRect.new()
	_boss_hp_trail.color = Color(0.92, 0.78, 0.50, 0.85)
	_boss_hp_trail.position = Vector2(1, 35)
	_boss_hp_trail.size = Vector2(618, 7)
	b_wrap.add_child(_boss_hp_trail)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.color = Color(0.68, 0.14, 0.10, 0.98)
	_boss_hp_fill.position = Vector2(1, 35)
	_boss_hp_fill.size = Vector2(618, 7)
	b_wrap.add_child(_boss_hp_fill)

	_boss_invuln_frame = Panel.new()
	_boss_invuln_frame.position = Vector2(-2, 32)
	_boss_invuln_frame.size = Vector2(624, 13)
	var ifs := StyleBoxFlat.new()
	ifs.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ifs.border_color = Color(0.86, 0.92, 1.0, 0.94)
	ifs.set_border_width_all(2)
	_boss_invuln_frame.add_theme_stylebox_override("panel", ifs)
	_boss_invuln_frame.modulate = Color(1.0, 1.0, 1.0, 0.0)
	b_wrap.add_child(_boss_invuln_frame)

	var bp_bg := ColorRect.new()
	bp_bg.color = Color(0.05, 0.04, 0.03, 0.65)
	bp_bg.position = Vector2(120, 47)
	bp_bg.size = Vector2(380, 3)
	b_wrap.add_child(bp_bg)

	_boss_posture_fill = ColorRect.new()
	_boss_posture_fill.color = Color(0.94, 0.76, 0.36, 0.96)
	_boss_posture_fill.position = Vector2(310, 47)
	_boss_posture_fill.size = Vector2(0, 3)
	b_wrap.add_child(_boss_posture_fill)

	# Player vitals (bottom left — pure hairline bars + 3 golden focus diamonds above LoadoutHUD weapon/item strip)
	var h_wrap := Control.new()
	h_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	h_wrap.offset_left = 44
	h_wrap.offset_top = -178
	h_wrap.offset_right = 370
	h_wrap.offset_bottom = -120
	_hud_root.add_child(h_wrap)

	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.05, 0.03, 0.025, 0.76)
	hp_bg.position = Vector2(0, 8)
	hp_bg.size = Vector2(268, 8)
	h_wrap.add_child(hp_bg)

	_hero_hp_trail = ColorRect.new()
	_hero_hp_trail.color = Color(0.92, 0.80, 0.56, 0.82)
	_hero_hp_trail.position = Vector2(1, 9)
	_hero_hp_trail.size = Vector2(266, 6)
	h_wrap.add_child(_hero_hp_trail)

	_hero_hp_fill = ColorRect.new()
	_hero_hp_fill.color = Color(0.72, 0.19, 0.13, 0.96)
	_hero_hp_fill.position = Vector2(1, 9)
	_hero_hp_fill.size = Vector2(266, 6)
	h_wrap.add_child(_hero_hp_fill)

	var st_bg := ColorRect.new()
	st_bg.color = Color(0.05, 0.04, 0.03, 0.68)
	st_bg.position = Vector2(0, 21)
	st_bg.size = Vector2(210, 4)
	h_wrap.add_child(st_bg)

	_hero_stam_fill = ColorRect.new()
	_hero_stam_fill.color = Color(0.76, 0.70, 0.54, 0.92)
	_hero_stam_fill.position = Vector2(1, 22)
	_hero_stam_fill.size = Vector2(208, 2)
	h_wrap.add_child(_hero_stam_fill)

	_gourd_dots.clear()
	for i in HeroController.MAX_GOURDS:
		var dot := ColorRect.new()
		dot.color = Color(0.45, 0.88, 0.82, 0.94)
		dot.position = Vector2(i * 18, 35)
		dot.size = Vector2(10, 10)
		dot.visible = false
		h_wrap.add_child(dot)
		_gourd_dots.append(dot)

	_weap_staff_lbl = Label.new()
	_weap_staff_lbl.text = "杖"
	_weap_staff_lbl.visible = false
	_weap_staff_lbl.position = Vector2(78, 29)
	_weap_staff_lbl.add_theme_font_override("font", _serif_font)
	_weap_staff_lbl.add_theme_font_size_override("font_size", 17)
	h_wrap.add_child(_weap_staff_lbl)

	_weap_blade_lbl = Label.new()
	_weap_blade_lbl.text = "刀"
	_weap_blade_lbl.visible = false
	_weap_blade_lbl.position = Vector2(106, 29)
	_weap_blade_lbl.add_theme_font_override("font", _serif_font)
	_weap_blade_lbl.add_theme_font_size_override("font_size", 17)
	h_wrap.add_child(_weap_blade_lbl)
	_on_weapon_changed(_hero.weapon_id)

	# 3 minimalist rotated amber focus diamonds (禅势金珠: ≥2 pips shatter Boss's armored attacks on heavy/ult)
	_focus_dots.clear()
	for fi in int(HeroController.MAX_FOCUS):
		var fp := Panel.new()
		fp.position = Vector2(2 + fi * 20, 34)
		fp.size = Vector2(9, 9)
		fp.pivot_offset = Vector2(4.5, 4.5)
		fp.rotation = PI * 0.25
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color(0.18, 0.14, 0.09, 0.36)
		fs.border_color = Color(0.84, 0.68, 0.36, 0.58)
		fs.set_border_width_all(1)
		fp.add_theme_stylebox_override("panel", fs)
		h_wrap.add_child(fp)
		_focus_dots.append(fp)

	# Single subtle white lock-on dot (pulses gold when posture-broken)
	_lock_dot = ColorRect.new()
	_lock_dot.size = Vector2(8, 8)
	_lock_dot.color = Color(0.98, 0.94, 0.86, 0.86)
	_hud_root.add_child(_lock_dot)

	# Wordless Sekiro-style pulsing dark-crimson double-diamond reticle when Boss is posture-broken & ready to execute
	_exec_mark = Control.new()
	_exec_mark.size = Vector2(36, 36)
	var outer_d := Panel.new()
	outer_d.size = Vector2(22, 22)
	outer_d.position = Vector2(7, 7)
	outer_d.pivot_offset = Vector2(11, 11)
	outer_d.rotation = PI * 0.25
	var ods := StyleBoxFlat.new()
	ods.bg_color = Color(0.18, 0.02, 0.02, 0.36)
	ods.border_color = Color(0.90, 0.18, 0.13, 0.92)
	ods.set_border_width_all(2)
	outer_d.add_theme_stylebox_override("panel", ods)
	_exec_mark.add_child(outer_d)
	var inner_d := ColorRect.new()
	inner_d.size = Vector2(9, 9)
	inner_d.position = Vector2(13.5, 13.5)
	inner_d.pivot_offset = Vector2(4.5, 4.5)
	inner_d.rotation = PI * 0.25
	inner_d.color = Color(0.96, 0.22, 0.15, 0.98)
	_exec_mark.add_child(inner_d)
	_exec_mark.visible = false
	_hud_root.add_child(_exec_mark)
	_set_mouse_ignore(_hud_root)

	_ui_theme = WumianThemeFactory.create_theme(_serif_font)
	_loadout_hud = LoadoutHUD.new()
	_hud_root.add_child(_loadout_hud)
	_loadout_hud.setup(_ui_theme)
	_hero.equipment.loadout_slots_changed.connect(_loadout_hud.on_loadout_slots_changed)
	_hero.equipment.weapon_unlocked.connect(_on_weapon_unlocked_toast)
	_hero.inventory.belt_changed.connect(_loadout_hud.on_belt_changed)
	_hero.skills.skills_changed.connect(_loadout_hud.on_skills_changed)
	_hero.skills.skill_cooldown_tick.connect(_loadout_hud.on_skill_cooldown_tick)
	_hero.statuses.statuses_changed.connect(_loadout_hud.on_statuses_changed)
	_hero.focus_changed.connect(_loadout_hud.on_focus_changed)
	_hero.skill_feedback.connect(_loadout_hud.show_toast)
	_hero.equipment.push_snapshot()
	_hero.inventory.push_snapshot()
	_hero.skills.push_snapshot()
	_hero.statuses.push_snapshot()
	_loadout_hud.on_focus_changed(_hero.focus)

	# --- Title Screen: live 3D hall + 「乌面」 + 「入殿」 ONLY ---
	_title_layer = Control.new()
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_title_layer)
	var tv := ColorRect.new()
	tv.set_anchors_preset(Control.PRESET_FULL_RECT)
	tv.color = Color(0.03, 0.018, 0.014, 0.36)
	_title_layer.add_child(tv)
	var t_box := VBoxContainer.new()
	t_box.set_anchors_preset(Control.PRESET_CENTER)
	t_box.offset_left = -220
	t_box.offset_right = 220
	t_box.offset_top = -110
	t_box.offset_bottom = 120
	t_box.alignment = BoxContainer.ALIGNMENT_CENTER
	t_box.add_theme_constant_override("separation", 34)
	_title_layer.add_child(t_box)
	var t_lbl := Label.new()
	t_lbl.text = "乌  面"
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", _serif_font)
	t_lbl.add_theme_font_size_override("font_size", 88)
	t_lbl.add_theme_color_override("font_color", Color(0.94, 0.86, 0.70))
	t_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	t_lbl.add_theme_constant_override("shadow_offset_y", 5)
	t_box.add_child(t_lbl)
	var start_btn := Button.new()
	start_btn.text = "入 殿"
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(start_btn, 24)
	start_btn.pressed.connect(func(): _begin_duel(true))
	t_box.add_child(start_btn)
	_title_start_btn = start_btn
	var title_bag_btn := Button.new()
	title_bag_btn.text = "行 囊 整 备"
	title_bag_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(title_bag_btn, 18)
	title_bag_btn.pressed.connect(func(): _open_loadout("title"))
	t_box.add_child(title_bag_btn)
	var title_cfg_btn := Button.new()
	title_cfg_btn.text = "画 质 设 置"
	title_cfg_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(title_cfg_btn, 18)
	title_cfg_btn.pressed.connect(func(): _open_settings("title"))
	t_box.add_child(title_cfg_btn)

	# --- Pause Menu ---
	_pause_layer = Control.new()
	_pause_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.visible = false
	layer.add_child(_pause_layer)
	var pv := ColorRect.new()
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.color = Color(0.02, 0.015, 0.012, 0.62)
	_pause_layer.add_child(pv)
	var p_box := VBoxContainer.new()
	p_box.set_anchors_preset(Control.PRESET_CENTER)
	p_box.offset_left = -120
	p_box.offset_right = 120
	p_box.offset_top = -100
	p_box.offset_bottom = 100
	p_box.alignment = BoxContainer.ALIGNMENT_CENTER
	p_box.add_theme_constant_override("separation", 16)
	_pause_layer.add_child(p_box)
	_pause_buttons.clear()
	var pause_entries := [["续 战", func(): _set_paused(false)], ["行 囊 整 备", func(): _open_loadout("paused")], ["画 质", func(): _open_settings("paused")], ["再 战", func(): _begin_duel(true)], ["退 出", func(): get_tree().quit()]]
	for pi in pause_entries.size():
		var entry: Array = pause_entries[pi]
		var b := Button.new()
		b.text = entry[0]
		_style_button(b, 20)
		b.pressed.connect(entry[1])
		var idx := pi
		b.focus_entered.connect(func(): _pause_idx = idx)
		p_box.add_child(b)
		_pause_buttons.append(b)
	_pause_hint_lbl = Label.new()
	_pause_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_pause_hint_lbl.offset_top = -172
	_pause_hint_lbl.offset_bottom = -146
	_pause_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint_lbl.add_theme_font_override("font", _serif_font)
	_pause_hint_lbl.add_theme_font_size_override("font_size", 14)
	_pause_hint_lbl.add_theme_color_override("font_color", Color(0.88, 0.81, 0.68, 0.78))
	_pause_layer.add_child(_pause_hint_lbl)
	var rule_hint := Label.new()
	rule_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rule_hint.offset_top = -148
	rule_hint.offset_bottom = -124
	rule_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule_hint.add_theme_font_override("font", _serif_font)
	rule_hint.add_theme_font_size_override("font_size", 13)
	rule_hint.add_theme_color_override("font_color", Color(0.80, 0.68, 0.46, 0.64))
	rule_hint.text = "刀尖蓝芒：弹反中断连段 (右键/LB)   刀尖红芒：不可格挡须闪避或「乌面鬼步」(Z/LT+X)   法印：Z步 / X破(碎霸体) / C莲(宽窗震反)   ≥2金珠 V 武器绝学 · 换兵回精"
	_pause_layer.add_child(rule_hint)
	_update_pause_hint()

	# --- Fullscreen Shaw-Ink Slash Impact Frame ---
	_ink_slash_rect = ColorRect.new()
	_ink_slash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink_slash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink_slash_rect.visible = false
	var ink_sh := load("res://shaders/ult_ink_slash.gdshader") as Shader
	if ink_sh != null:
		_ink_slash_mat = ShaderMaterial.new()
		_ink_slash_mat.shader = ink_sh
		_ink_slash_rect.material = _ink_slash_mat
	layer.add_child(_ink_slash_rect)

	# --- Cinematic Letterbox Bars (Boss defeat CG) ---
	_cine_bar_top = ColorRect.new()
	_cine_bar_top.color = Color(0.01, 0.008, 0.008, 1.0)
	_cine_bar_top.anchor_left = 0.0
	_cine_bar_top.anchor_right = 1.0
	_cine_bar_top.anchor_top = 0.0
	_cine_bar_top.anchor_bottom = 0.0
	_cine_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_bar_top.visible = false
	layer.add_child(_cine_bar_top)
	_cine_bar_bot = ColorRect.new()
	_cine_bar_bot.color = Color(0.01, 0.008, 0.008, 1.0)
	_cine_bar_bot.anchor_left = 0.0
	_cine_bar_bot.anchor_right = 1.0
	_cine_bar_bot.anchor_top = 1.0
	_cine_bar_bot.anchor_bottom = 1.0
	_cine_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_bar_bot.visible = false
	layer.add_child(_cine_bar_bot)

	# --- End Screen ---
	_end_layer = Control.new()
	_end_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_layer.visible = false
	layer.add_child(_end_layer)
	var ev := ColorRect.new()
	ev.set_anchors_preset(Control.PRESET_FULL_RECT)
	ev.color = Color(0.02, 0.012, 0.010, 0.56)
	_end_layer.add_child(ev)
	var e_box := VBoxContainer.new()
	e_box.set_anchors_preset(Control.PRESET_CENTER)
	e_box.offset_left = -360
	e_box.offset_right = 360
	e_box.offset_top = -205
	e_box.offset_bottom = 205
	e_box.alignment = BoxContainer.ALIGNMENT_CENTER
	e_box.add_theme_constant_override("separation", 24)
	_end_layer.add_child(e_box)
	_end_wanbai_rect = TextureRect.new()
	_end_wanbai_rect.custom_minimum_size = Vector2(780, 360)
	_end_wanbai_rect.size = Vector2(780, 360)
	_end_wanbai_rect.pivot_offset = Vector2(390, 180)
	_end_wanbai_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_end_wanbai_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_end_wanbai_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/defeat_wanbai.png"):
		_tex_defeat_wanbai = load("res://assets/ui/defeat_wanbai.png") as Texture2D
		_end_wanbai_rect.texture = _tex_defeat_wanbai
	if ResourceLoader.exists("res://assets/ui/victory_jibai.png"):
		_tex_victory_jibai = load("res://assets/ui/victory_jibai.png") as Texture2D
	_end_wanbai_rect.visible = false
	e_box.add_child(_end_wanbai_rect)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_override("font", _serif_font)
	_end_title.add_theme_font_size_override("font_size", 76)
	_end_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.94))
	_end_title.add_theme_constant_override("shadow_offset_y", 4)
	e_box.add_child(_end_title)
	_end_unlock_lbl = Label.new()
	_end_unlock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_unlock_lbl.add_theme_font_override("font", _serif_font)
	_end_unlock_lbl.add_theme_font_size_override("font_size", 22)
	_end_unlock_lbl.add_theme_color_override("font_color", Color(0.98, 0.85, 0.48))
	_end_unlock_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_end_unlock_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_end_unlock_lbl.visible = false
	e_box.add_child(_end_unlock_lbl)
	_end_retry_btn = Button.new()
	_end_retry_btn.text = "再 战"
	_end_retry_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(_end_retry_btn, 22)
	_end_retry_btn.pressed.connect(func(): _begin_duel(true))
	e_box.add_child(_end_retry_btn)

	_loadout_menu = LoadoutMenu.new()
	layer.add_child(_loadout_menu)
	_loadout_menu.setup(_ui_theme, _hero.catalog, _hero.equipment, _hero.inventory, _hero.skills)
	_loadout_menu.closed.connect(_close_loadout)

	# Optional minimal top-right FPS counter (off by default)
	_fps_lbl = Label.new()
	_fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_lbl.offset_left = -124
	_fps_lbl.offset_right = -24
	_fps_lbl.offset_top = 18
	_fps_lbl.offset_bottom = 44
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_lbl.add_theme_font_override("font", _serif_font)
	_fps_lbl.add_theme_font_size_override("font_size", 16)
	_fps_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66, 0.86))
	_fps_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_fps_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_fps_lbl.visible = bool(_gfx["show_fps"])
	layer.add_child(_fps_lbl)

	# --- Graphics & Combat Feel Settings Panel ---
	_settings_layer = Control.new()
	_settings_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_layer.visible = false
	layer.add_child(_settings_layer)
	var sv := ColorRect.new()
	sv.set_anchors_preset(Control.PRESET_FULL_RECT)
	sv.color = Color(0.018, 0.013, 0.011, 0.74)
	_settings_layer.add_child(sv)
	var spanel := Panel.new()
	spanel.set_anchors_preset(Control.PRESET_CENTER)
	spanel.offset_left = -320
	spanel.offset_right = 320
	spanel.offset_top = -346
	spanel.offset_bottom = 346
	var sbox_style := StyleBoxFlat.new()
	sbox_style.bg_color = Color(0.055, 0.040, 0.033, 0.94)
	sbox_style.border_color = Color(0.76, 0.58, 0.30, 0.68)
	sbox_style.set_border_width_all(1)
	spanel.add_theme_stylebox_override("panel", sbox_style)
	_settings_layer.add_child(spanel)
	var svbox := VBoxContainer.new()
	svbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	svbox.offset_left = 36
	svbox.offset_right = -36
	svbox.offset_top = 18
	svbox.offset_bottom = -16
	svbox.add_theme_constant_override("separation", 5)
	spanel.add_child(svbox)
	var stitle := Label.new()
	stitle.text = "画 质 与 设 置"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.add_theme_font_override("font", _serif_font)
	stitle.add_theme_font_size_override("font_size", 26)
	stitle.add_theme_color_override("font_color", Color(0.95, 0.86, 0.68))
	svbox.add_child(stitle)
	var rows := [
		["preset", "画质预设"],
		["display_mode", "显示模式"],
		["scale_idx", "渲染分辨率缩放"],
		["msaa", "抗锯齿"],
		["shadow", "阴影品质"],
		["ssao", "环境光遮蔽 SSAO"],
		["glow", "辉光 Bloom"],
		["sharpen", "锐化增强"],
		["fps_idx", "帧率上限"],
		["vsync", "垂直同步 V-Sync"],
		["hitstop", "命中顿帧手感"],
		["show_fps", "右上角显示帧率"],
		["music_vol_idx", "背景音乐音量"],
		["sfx_vol_idx", "音效与环境音量"],
	]
	_settings_btns.clear()
	_settings_val_lbls.clear()
	var row_norm := StyleBoxFlat.new()
	row_norm.bg_color = Color(0.08, 0.058, 0.048, 0.42)
	row_norm.set_content_margin_all(6)
	var row_hi := StyleBoxFlat.new()
	row_hi.bg_color = Color(0.20, 0.085, 0.058, 0.82)
	row_hi.border_color = Color(0.96, 0.80, 0.46, 0.85)
	row_hi.set_border_width_all(1)
	row_hi.set_content_margin_all(5)
	for ri in rows.size():
		var rkey := String(rows[ri][0])
		var rlabel := String(rows[ri][1])
		var rb := Button.new()
		rb.custom_minimum_size = Vector2(0, 32)
		rb.set_meta("setting_key", rkey)
		rb.add_theme_stylebox_override("normal", row_norm)
		rb.add_theme_stylebox_override("hover", row_hi)
		rb.add_theme_stylebox_override("pressed", row_hi)
		rb.add_theme_stylebox_override("focus", row_hi)
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 14
		hb.offset_right = -14
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rb.add_child(hb)
		var kl := Label.new()
		kl.text = rlabel
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_font_override("font", _serif_font)
		kl.add_theme_font_size_override("font_size", 16)
		kl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.68))
		hb.add_child(kl)
		var vl := Label.new()
		vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vl.add_theme_font_override("font", _serif_font)
		vl.add_theme_font_size_override("font_size", 16)
		vl.add_theme_color_override("font_color", Color(0.99, 0.86, 0.56))
		hb.add_child(vl)
		var cap_k := rkey
		var cap_i := ri
		rb.pressed.connect(func(): _step_setting(cap_k, 1))
		rb.focus_entered.connect(func(): _settings_idx = cap_i)
		svbox.add_child(rb)
		_settings_btns.append(rb)
		_settings_val_lbls[rkey] = vl
	_settings_res_lbl = Label.new()
	_settings_res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_res_lbl.add_theme_font_override("font", _serif_font)
	_settings_res_lbl.add_theme_font_size_override("font_size", 13)
	_settings_res_lbl.add_theme_color_override("font_color", Color(0.80, 0.72, 0.58, 0.78))
	svbox.add_child(_settings_res_lbl)
	var foot_hb := HBoxContainer.new()
	foot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	foot_hb.add_theme_constant_override("separation", 24)
	svbox.add_child(foot_hb)
	var reset_b := Button.new()
	reset_b.text = "恢复默认"
	_style_button(reset_b, 16)
	var rst_idx := _settings_btns.size()
	reset_b.pressed.connect(func():
		_set_preset_values(2)
		_gfx["display_mode"] = 0
		_gfx["fps_idx"] = 0
		_gfx["vsync"] = false
		_gfx["hitstop"] = 1
		_gfx["show_fps"] = false
		_gfx["music_vol_idx"] = 4
		_gfx["sfx_vol_idx"] = 6
		_apply_graphics_settings(true)
		_save_graphics_settings()
	)
	reset_b.focus_entered.connect(func(): _settings_idx = rst_idx)
	foot_hb.add_child(reset_b)
	_settings_btns.append(reset_b)
	var back_b := Button.new()
	back_b.text = "返 回"
	_style_button(back_b, 16)
	var bk_idx := _settings_btns.size()
	back_b.pressed.connect(_close_settings)
	back_b.focus_entered.connect(func(): _settings_idx = bk_idx)
	foot_hb.add_child(back_b)
	_settings_btns.append(back_b)
	_refresh_settings_labels()

func _update_ui(raw_dt: float) -> void:
	if _flash_color.a > 0.002:
		_flash_color.a *= exp(-7.8 * raw_dt)
		_vignette_flash.color = _flash_color
	else:
		_vignette_flash.color = Color(0, 0, 0, 0)

	if _ink_slash_rect and _ink_slash_mat:
		if _ink_slash_str > 0.004:
			_ink_slash_str = maxf(0.0, _ink_slash_str - raw_dt * _ink_slash_decay)
			_ink_slash_inv = maxf(0.0, _ink_slash_inv - raw_dt * 6.8)
			_ink_slash_mat.set_shader_parameter("strength", _ink_slash_str * _ink_slash_str * (3.0 - 2.0 * _ink_slash_str))
			_ink_slash_mat.set_shader_parameter("invert_mix", _ink_slash_inv)
			_ink_slash_rect.visible = true
		elif _ink_slash_rect.visible:
			_ink_slash_rect.visible = false
			_ink_slash_mat.set_shader_parameter("strength", 0.0)

	if _cine_bar_top and _cine_bar_bot:
		var in_staff_ult := _hero != null and _hero.action == "skill" and _hero.skills != null and _hero.skills.active_skill != null and _hero.skills.active_skill.id == &"staff_subdue"
		var want_bar := 1.0 if (_defeat_cg_active or _oau_active) else (0.72 if in_staff_ult else (0.58 if (_phase == "victory" and _end_layer and _end_layer.visible) else 0.0))
		_cine_bar_a = lerpf(_cine_bar_a, want_bar, 1.0 - exp(-(12.0 if _oau_active else 6.8) * raw_dt))
		var show_bar := _cine_bar_a > 0.004
		_cine_bar_top.visible = show_bar
		_cine_bar_bot.visible = show_bar
		if show_bar:
			var frac := _cine_bar_a * 0.105
			_cine_bar_top.anchor_bottom = frac
			_cine_bar_bot.anchor_top = 1.0 - frac

	if _phase == "defeat" and _end_is_defeat and _end_layer and not _end_layer.visible:
		_end_delay_t = maxf(0.0, _end_delay_t - raw_dt)
		if _end_delay_t <= 0.0:
			_save_persistent_loadout()
			_end_layer.visible = true
			_end_anim_t = 0.0
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _end_layer and _end_layer.visible:
		_end_anim_t += raw_dt
		var su := clampf(_end_anim_t / 0.24, 0.0, 1.0)
		var slam := 1.0 - pow(1.0 - su, 3.6)
		if _end_wanbai_rect and _end_wanbai_rect.visible:
			_end_wanbai_rect.pivot_offset = _end_wanbai_rect.size * 0.5
			_end_wanbai_rect.scale = Vector2.ONE * lerpf(1.92, 1.0, slam)
			_end_wanbai_rect.modulate = Color(1.0, 1.0, 1.0, clampf(su * 1.45, 0.0, 1.0))
		if _end_retry_btn:
			_end_retry_btn.modulate.a = clampf((_end_anim_t - 0.52) / 0.35, 0.0, 1.0)

	if not _hud_root.visible:
		return

	var b_ratio := clampf(_boss.hp / BossController.MAX_HP, 0.0, 1.0)
	_boss_trail_ratio = lerpf(_boss_trail_ratio, b_ratio, 1.0 - exp(-3.6 * raw_dt)) if _boss_trail_ratio > b_ratio else b_ratio
	_boss_hp_fill.size.x = 618.0 * b_ratio
	_boss_hp_trail.size.x = 618.0 * _boss_trail_ratio
	if _boss_invuln_frame:
		var inv_a_tgt := 1.0 if _boss.is_invulnerable() else 0.0
		_invuln_frame_a = lerpf(_invuln_frame_a, inv_a_tgt, 1.0 - exp(-(22.0 if inv_a_tgt > _invuln_frame_a else 14.0) * raw_dt))
		_boss_invuln_frame.modulate.a = _invuln_frame_a
		_boss_hp_fill.color = Color(0.68, 0.14, 0.10, 0.98).lerp(Color(0.46, 0.50, 0.56, 0.98), _invuln_frame_a * 0.58)
	var bp := clampf(_boss.posture / BossController.MAX_POSTURE, 0.0, 1.0)
	var bpw := 380.0 * bp
	_boss_posture_fill.position.x = 310.0 - bpw * 0.5
	_boss_posture_fill.size.x = bpw

	var h_ratio := clampf(_hero.hp / HeroController.MAX_HP, 0.0, 1.0)
	_hero_trail_ratio = lerpf(_hero_trail_ratio, h_ratio, 1.0 - exp(-4.2 * raw_dt)) if _hero_trail_ratio > h_ratio else h_ratio
	_hero_hp_fill.size.x = 266.0 * h_ratio
	_hero_hp_trail.size.x = 266.0 * _hero_trail_ratio
	_hero_stam_fill.size.x = 208.0 * clampf(_hero.stamina / HeroController.MAX_STAMINA, 0.0, 1.0)
	for i in _gourd_dots.size():
		_gourd_dots[i].color = Color(0.45, 0.88, 0.82, 0.95) if i < _hero.gourds else Color(0.28, 0.25, 0.22, 0.34)
	_focus_pulse = maxf(0.0, _focus_pulse - raw_dt * 3.8)
	_tele_dot_timer = maxf(0.0, _tele_dot_timer - raw_dt)
	for fi in _focus_dots.size():
		var fill_amt := clampf(_hero.focus - float(fi), 0.0, 1.0)
		var full := fill_amt >= 0.999
		var fp := _focus_dots[fi]
		var fs := fp.get_theme_stylebox("panel") as StyleBoxFlat
		if fs:
			if full:
				fs.bg_color = Color(0.98, 0.80, 0.36, 0.98)
				fs.border_color = Color(1.0, 0.95, 0.76, 1.0)
			elif fill_amt > 0.02:
				fs.bg_color = Color(0.76, 0.56, 0.24, 0.24 + fill_amt * 0.44)
				fs.border_color = Color(0.88, 0.72, 0.38, 0.74)
			else:
				fs.bg_color = Color(0.16, 0.13, 0.09, 0.34)
				fs.border_color = Color(0.62, 0.52, 0.34, 0.44)
		var sc := (1.16 + _focus_pulse * 0.28) if full else 1.0
		fp.scale = Vector2.ONE * sc

	var stun_ready := _boss.state == "stunned" and _phase == "playing" and not _exec_active and not _grab_active
	if stun_ready:
		var wp_s := _boss.global_position + Vector3(0.0, 1.72, 0.0)
		if not _cam.is_position_behind(wp_s):
			var sp_s := _cam.unproject_position(wp_s)
			var in_rng := _hero.can_execute(_boss.global_position, true, BossController.BODY_RADIUS)
			var pulse := 1.0 + sin(_clock * 11.0) * 0.12
			_exec_mark.position = sp_s - _exec_mark.size * 0.5
			_exec_mark.pivot_offset = _exec_mark.size * 0.5
			_exec_mark.scale = Vector2.ONE * (pulse * (1.16 if in_rng else 0.88))
			_exec_mark.modulate = Color(1.0, 1.0, 1.0, 0.98) if in_rng else Color(0.9, 0.65, 0.55, 0.62)
			_exec_mark.visible = true
		else:
			_exec_mark.visible = false
	elif _exec_mark:
		_exec_mark.visible = false

	if _locked and _boss.state != "subdued" and _phase == "playing" and not _exec_active and not _grab_active and not stun_ready:
		var wp := _boss.global_position + Vector3(0.0, 2.08 + _boss.hover_y, 0.0)
		if not _cam.is_position_behind(wp):
			var sp := _cam.unproject_position(wp)
			var counter_ready := _hero.counter_window > 0.0 or _boss.is_punish_window()
			var dot_sz := 14.0 if _tele_dot_timer > 0.0 else ((9.5 + sin(_clock * 14.0) * 1.1) if counter_ready else 7.0)
			_lock_dot.size = Vector2(dot_sz, dot_sz)
			_lock_dot.position = sp - _lock_dot.size * 0.5
			if _tele_dot_timer > 0.0:
				_lock_dot.color = Color(1.0, 0.18, 0.12, 1.0) if _tele_dot_peril else Color(0.38, 0.92, 1.0, 1.0)
			else:
				_lock_dot.color = Color(1.0, 0.87, 0.48, 0.96) if counter_ready else Color(0.98, 0.94, 0.86, 0.82)
			_lock_dot.visible = true
		else:
			_lock_dot.visible = false
	else:
		_lock_dot.visible = false
