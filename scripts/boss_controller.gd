class_name BossController
extends Node3D

signal attack_hit_check(origin: Vector3, radius: float, dmg: float, push_dir: Vector3)
signal blade_hit_check(base_a: Vector3, tip_a: Vector3, base_b: Vector3, tip_b: Vector3, hit_radius: float, dmg: float, push_dir: Vector3, swing_uid: int)
signal camera_punch(dir: Vector3, kick: float, fov_delta: float, roll: float, shake: float)
signal ult_started()
signal ult_line_hit(line_a: Vector3, line_b: Vector3, half_width: float, dmg: float, push_dir: Vector3)
signal ult_cage_snap(cage_center: Vector3, cage_radius: float)
signal phase2_started()
signal posture_broken()
signal defeated()
signal telegraph_flashed(perilous: bool, dur: float)

const TARGET_HEIGHT := 3.62 # matches original 2.22x body scale now that 0.27m rigid baked Meshy wires above the crown are removed
const STRING_SEGS := 8
const MAX_HP := 560.0
const HERO_DMG_MULT := 1.0 / 3.0
const MAX_POSTURE := 225.0
const BODY_RADIUS := 1.48
const LIB_NAME := "boss"

var hp := MAX_HP
var posture := 0.0
var phase2 := false
const PuppetShatter := preload("res://scripts/systems/puppet_shatter.gd")

var state := "idle" # idle | chase | pull_cue | attack | recover | stunned | subdued
var defeat_cg_mode := false
var _bar_dropped := false
var _shatter: PuppetShatter = PuppetShatter.new()
var _skinned_mi: MeshInstance3D
var _saber_r: Node3D
var _saber_l: Node3D
var state_timer := 0.0
var state_duration := 1.0
var attack_kind := "cleave"
var _attack_clip := "cleave"
var last_attack := ""
var _recent_attacks: Array[String] = []
var _chain_depth := 0
var _chained_entry := false
var _slash_side := 1.0
var _delay_jitter := 0.0
var _delay_extended := false
var _bank_roll := 0.0
var _bank_pitch := 0.0
var _yaw_vel := 0.0
var _surge_active := false
var _surge_start_vel := Vector3.ZERO
var _surge_target_vel := Vector3.ZERO
var _surge_t := 0.0
var _surge_dur := 0.085
var _swing_connected := false
var _last_swing_outcome := ""
var _leap_target := Vector3.ZERO
var _hero_prev_pos := Vector3.ZERO
var _hero_prev_valid := false
var _hero_vel_sm := Vector3.ZERO
var _hero_action := "idle"
var _hero_prev_action := "idle"
var _hero_action_timer := 0.0
var _hero_action_dur := 0.35
var _hero_yaw := PI
var _hero_dodge_dir := Vector3.FORWARD
var _hero_dodge_recent := 0.0
var _hero_dodge_spam := 0.0
var _hero_guard_time := 0.0
var _hero_pressure := 0.0
var _read_cd := 0.0
var _pending_read := ""
var _read_delay := 0.0
var _read_expire := 0.0
var _trail_hand_mask := 3
var step_mask := 0
var clip_speed := 1.0
var attack_cooldown := 1.25
var strafe_sign := 1.0
var step_sfx_timer := 0.0

var vel := Vector3.ZERO
var yaw := 0.0 # facing South (+Z) toward player
var hit_flash := 0.0
var recoil_timer := 0.0
var recoil_strength := 0.0
var recoil_dir := Vector3.ZERO

var model_slot: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _active_clip := ""
var _clip_lens: Dictionary = {}
var _flash_mat: Material
var _flash_shader_mat: ShaderMaterial
var _aura_light: OmniLight3D
var _cross_bar: Node3D
var _string_mi: MeshInstance3D
var _string_mesh: ImmediateMesh
var _puppet_strings: Array[Dictionary] = []
var _ceil_strings: Array[Dictionary] = []
var _bar_pos := Vector3.ZERO
var _bar_vel := Vector3.ZERO
var _bar_rot := Vector3.ZERO
var _bar_rot_vel := Vector3.ZERO
var _bar_snap := true
var _side_sign := 1.0
var _pull_dur := 0.14
var _pull_fade := 0.0
var _pull_profile: Dictionary = {}
var _lf_idx := -1
var _rf_idx := -1
var _prev_lf_z := 0.0
var _prev_rf_z := 0.0
var _low_foot := 0
var _prev_sample_foot := 0
var _foot_valid := false
var _foot_speed_sm := 0.0
var hover_y := 0.0
var ult_invulnerable := false
var _ult_invuln_timer := 0.0
var _attack_u := 0.0
var _attack_invuln_broken := false
var _was_attack_invuln := false
var _invuln_cue_fired := false
var _punish_window := 0.0
var _invuln_vis := 0.0
var _invuln_clang_flash := 0.0
var _posture_hold := 0.0
var _sig_cue_cd := 1.2
var _move_is_signature := false
var _unblock_cue_cd := 3.6
var _move_unblockable := false
var _exchanges_done := 0
var _exchanges_target := 2
var _orbit_hits := 0
var _orbit_after_recover := false
var _glint_mask := 0
var _t_glint_mi: MeshInstance3D
var _t_glint_mi_l: MeshInstance3D
var _t_glint_mat: ShaderMaterial
var _t_spark_r: GPUParticles3D
var _t_spark_l: GPUParticles3D
var _t_spark_mat: StandardMaterial3D
var _t_glint_light: OmniLight3D
var _t_glint_peril := false
var _t_glint_t := 0.0
var _t_glint_dur := 0.0
var _t_glint_hand := 3
var _t_glint_world := Vector3.INF
var _t_glint_scale := 2.65
var _ult_cd := 7.0
var _ult_mesh: ImmediateMesh
var _ult_mi: MeshInstance3D
var _ult_lane_from := Vector3.ZERO
var _ult_lane_a := Vector3.ZERO
var _ult_lane_b := Vector3.ZERO
var _ult_lane_mode := 0 # 0=off, 1=telegraph, 2=zip
var _ult_lane_t := 0.0
var _ult_gouge_mask := 0
var _ult_cage_active := false
var _ult_cage_center := Vector3.ZERO
var _ult_cage_r := 4.35
var _ult_cage_t := 0.0
var ult_tethers := 0
var _ult_hero_pos := Vector3.ZERO
var _ult_grab_vis := false
var _ult_grab_target := Vector3.ZERO
var _ult_grab_yaw := 0.0
var _ult_pose_w := 0.0
var _hover_prev_y := 0.0
var _hover_vy_sm := 0.0
var _ult_anchors: Array[Vector3] = []
var _snare: MarionetteSnare
var _chase_time := 0.0
var _is_sprinting := false
var _intro_stalk := 4.8
var _pb: Dictionary = {}
var _pose_name := ""
var _pose_w := 0.0
var _pose_target_w := 0.0
var _pose_timer := 0.0
var _pose_dur := 0.0
var _stalk_w := 0.0
var _stalk_v := 0.0
var _is_pivoting := false
var _tempo_standoff := 0.0
var _combo_bursts := 0
var _stride_diff_sm := 0.0
var _lift_diff_sm := 0.0
var _blade_sway_sm := 0.0
var _grip_y_l := Vector3.UP
var _grip_y_r := Vector3.UP
var _ult_cage_from := Vector3.ZERO
var _ult_cage_y0 := 1.0
var _ult_lane_y0 := 1.0
var _spine2_rest_g_basis := Basis.IDENTITY
var _neck_rest_g_basis := Basis.IDENTITY
var _head_rest_g_basis := Basis.IDENTITY
var _gaze_target := Vector3(0.0, 1.56, 6.0)
var _gaze_neck_yaw := 0.0
var _gaze_neck_pitch := 0.0
var _gaze_yaw := 0.0
var _gaze_pitch := 0.0
var _gaze_w := 1.0
var _pace_sm := 1.0
var _in_last_q: Dictionary = {}
var _in_last_w: Dictionary = {}
var _in_off_r: Dictionary = {}
var _in_off_v: Dictionary = {}
var _in_last_hp := Vector3.ZERO
var _in_last_hv := Vector3.ZERO
var _in_off_hp := Vector3.ZERO
var _in_off_hv := Vector3.ZERO
var _in_valid := false
var _in_pending := false
var _in_halflife := 0.095
var _drag_spark_cd := 0.0
var _last_hero_dist := 8.0
var _glint: Sprite3D
var _trail_r: BladeTrail
var _trail_l: BladeTrail
var _tip_sparks_r: GPUParticles3D
var _tip_sparks_l: GPUParticles3D
var _trail_active_timer := 0.0
var _blade_base_r: Marker3D
var _blade_tip_r: Marker3D
var _blade_base_l: Marker3D
var _blade_tip_l: Marker3D
var _prev_base_r := Vector3.ZERO
var _prev_tip_r := Vector3.ZERO
var _prev_base_l := Vector3.ZERO
var _prev_tip_l := Vector3.ZERO
var _blade_prev_valid := false
var _active_sweep_mask := 0
var _active_sweep_dmg := 24.0
var _active_sweep_push := Vector3.FORWARD
var _blade_sweep_uid := 0
var _finger_curls: Array[Dictionary] = []

var _sfx: SfxBank
var _vfx: VfxManager
var _clock := 0.0

func setup(sfx: SfxBank, vfx: VfxManager) -> void:
	_sfx = sfx
	_vfx = vfx
	model_slot = Node3D.new()
	add_child(model_slot)

	var ov_shader := load("res://shaders/boss_armor_overlay.gdshader") as Shader
	if ov_shader != null:
		_flash_shader_mat = ShaderMaterial.new()
		_flash_shader_mat.shader = ov_shader
		_flash_mat = _flash_shader_mat
	else:
		var fb := StandardMaterial3D.new()
		fb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fb.albedo_color = Color(0, 0, 0, 0)
		fb.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_flash_mat = fb

	var packed := load("res://assets/models/boss-zhang.glb") as PackedScene
	var sc := 1.0
	if packed:
		var inst := packed.instantiate() as Node3D
		model_slot.add_child(inst)
		var box := WeaponFactory._local_mesh_aabb(inst, Transform3D.IDENTITY)
		sc = TARGET_HEIGHT / maxf(0.001, box.size.y)
		var c := box.get_center()
		inst.scale = Vector3.ONE * sc
		inst.position = Vector3(-c.x * sc, -box.position.y * sc, -c.z * sc)
		_collect_nodes(inst)
		_build_sliced_library()
		_lf_idx = WeaponFactory.find_bone_idx(_skel, "leftfoot")
		_rf_idx = WeaponFactory.find_bone_idx(_skel, "rightfoot")
		_cache_pose_bones()

	# Mount bespoke twin cursed opera broadswords to Mixamo right & left hands
	var inv := 1.0 / maxf(0.01, sc)
	var r_idx := WeaponFactory.find_bone_idx(_skel, "righthand")
	var l_idx := WeaponFactory.find_bone_idx(_skel, "lefthand")
	var saber_r := _make_boss_saber(false)
	var saber_l := _make_boss_saber(true)
	_saber_r = saber_r
	_saber_l = saber_l
	if _skel != null:
		for ch: Node in _skel.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).skin != null:
				_skinned_mi = ch as MeshInstance3D
				break
		if _skinned_mi == null and model_slot != null:
			for ch: Node in model_slot.find_children("*", "MeshInstance3D", true, false):
				if (ch as MeshInstance3D).skin != null:
					_skinned_mi = ch as MeshInstance3D
					break

	# Disabled floating billboard tip orb — pre-pull puppet string cue replaces it with a grounded diegetic telegraph
	_glint = Sprite3D.new()
	_glint.visible = false
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	_glint.material_override = gmat
	saber_r.add_child(_glint)

	var tg_shader := load("res://shaders/timing_glint.gdshader") as Shader
	var tg_tex := load("res://assets/vfx/blade_flare_real.png") as Texture2D
	if tg_shader != null:
		_t_glint_mat = ShaderMaterial.new()
		_t_glint_mat.shader = tg_shader
		if tg_tex != null:
			_t_glint_mat.set_shader_parameter("flare_tex", tg_tex)
		_t_glint_mat.render_priority = 24
		var tg_q := QuadMesh.new()
		tg_q.size = Vector2(1.0, 1.0)
		for fi in 2:
			var mi := MeshInstance3D.new()
			mi.top_level = true
			mi.mesh = tg_q
			mi.material_override = _t_glint_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 6.0
			mi.visible = false
			add_child(mi)
			if fi == 0:
				_t_glint_mi = mi
			else:
				_t_glint_mi_l = mi
	_t_spark_mat = StandardMaterial3D.new()
	_t_spark_mat.albedo_texture = load("res://assets/vfx/ember_glow.png") as Texture2D
	_t_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_t_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_t_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_t_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_t_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_t_spark_mat.vertex_color_use_as_albedo = true
	_t_spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_t_spark_mat.render_priority = 23
	for si in 2:
		var gp := GPUParticles3D.new()
		gp.top_level = true
		gp.local_coords = false
		gp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		gp.emitting = false
		gp.one_shot = true
		gp.explosiveness = 0.62
		gp.randomness = 0.45
		gp.amount = 46
		gp.lifetime = 0.40
		gp.visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
		var pm := ParticleProcessMaterial.new()
		pm.particle_flag_align_y = false
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 180.0
		pm.initial_velocity_min = 2.4
		pm.initial_velocity_max = 7.8
		pm.gravity = Vector3(0.0, -3.2, 0.0)
		pm.damping_min = 3.6
		pm.damping_max = 6.8
		pm.scale_min = 0.34
		pm.scale_max = 1.18
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.95, 0.95, 0.95, 0.85), Color(0.5, 0.5, 0.5, 0.0)])
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		pm.color_ramp = gt
		gp.process_material = pm
		var sq := QuadMesh.new()
		sq.size = Vector2(0.036, 0.28)
		sq.material = _t_spark_mat
		gp.draw_pass_1 = sq
		add_child(gp)
		if si == 0:
			_t_spark_r = gp
		else:
			_t_spark_l = gp
	_t_glint_light = OmniLight3D.new()
	_t_glint_light.top_level = true
	_t_glint_light.light_energy = 0.0
	_t_glint_light.omni_range = 9.5
	_t_glint_light.omni_attenuation = 1.25
	_t_glint_light.shadow_enabled = false
	_t_glint_light.visible = false
	add_child(_t_glint_light)

	if _skel and r_idx >= 0:
		var ar := BoneAttachment3D.new()
		ar.bone_idx = r_idx
		_skel.add_child(ar)
		ar.add_child(saber_r)
		_seat_boss_saber(saber_r, inv, false)
	else:
		add_child(saber_r)
		saber_r.position = Vector3(1.15, 2.0, 0.35)

	if _skel and l_idx >= 0:
		var al := BoneAttachment3D.new()
		al.bone_idx = l_idx
		_skel.add_child(al)
		al.add_child(saber_l)
		_seat_boss_saber(saber_l, inv, true)
	else:
		add_child(saber_l)
		saber_l.position = Vector3(-1.15, 2.0, 0.35)

	_init_boss_fist_curl()

	_build_puppet_frame()

	# Real world-space Catmull-Rom dark soot-ink & oxblood-ember trails tethered to BOTH hooked opera broadswords
	var tr_pair: Array = _attach_saber_trail(saber_r)
	_trail_r = tr_pair[0] as BladeTrail
	_tip_sparks_r = tr_pair[1] as GPUParticles3D
	_blade_base_r = tr_pair[2] as Marker3D
	_blade_tip_r = tr_pair[3] as Marker3D
	var tl_pair: Array = _attach_saber_trail(saber_l)
	_trail_l = tl_pair[0] as BladeTrail
	_tip_sparks_l = tl_pair[1] as GPUParticles3D
	_blade_base_l = tl_pair[2] as Marker3D
	_blade_tip_l = tl_pair[3] as Marker3D

	_aura_light = OmniLight3D.new()
	_aura_light.light_color = Color(0.95, 0.78, 0.60)
	_aura_light.light_energy = 1.4
	_aura_light.omni_range = 9.5
	_aura_light.omni_attenuation = 1.35
	_aura_light.position = Vector3(0.0, TARGET_HEIGHT * 0.72, 1.15)
	add_child(_aura_light)

	_play_clip("combat_idle", 0.0, true, 1.0)

func _make_boss_saber(mirror: bool) -> Node3D:
	if ResourceLoader.exists("res://assets/models/weapon-quanzhou-saber.glb"):
		var packed := load("res://assets/models/weapon-quanzhou-saber.glb") as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			inst.set_meta("is_quanzhou_saber", true)
			# Keep crisp full blade silhouette shadow while skipping tiny collar/ring/bead CSM shadow pass duplication
			var stk: Array[Node] = [inst]
			while not stk.is_empty():
				var nd: Node = stk.pop_back()
				if nd is MeshInstance3D and not nd.name.contains("Blade"):
					(nd as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for ch in nd.get_children():
					stk.append(ch)
			return inst
	var n := WeaponFactory.load_normalized_weapon(
		"res://assets/models/weapon-boss-saber.glb",
		1.88,
		0.25,
		mirror
	)
	if n == null:
		n = WeaponFactory.build_fallback_blade(Color(1.0, 0.32, 0.10), 1.85)
	return n

func _boss_grip_frame(is_left: bool) -> Dictionary:
	var prefix := "lefthand" if is_left else "righthand"
	var hi := WeaponFactory.find_bone_idx(_skel, prefix)
	var ii := WeaponFactory.find_bone_idx(_skel, prefix + "index1")
	var mi := WeaponFactory.find_bone_idx(_skel, prefix + "middle1")
	var ri := WeaponFactory.find_bone_idx(_skel, prefix + "ring1")
	var pi := WeaponFactory.find_bone_idx(_skel, prefix + "pinky1")
	var h_inv := _skel.get_bone_global_rest(hi).affine_inverse()
	var sgn := -1.0 if is_left else 1.0
	var p_idx := h_inv * _skel.get_bone_global_rest(ii).origin if ii >= 0 else Vector3(0.022 * sgn, 0.098, -0.013)
	var p_mid := h_inv * _skel.get_bone_global_rest(mi).origin if mi >= 0 else Vector3(-0.001 * sgn, 0.101, -0.004)
	var p_rng := h_inv * _skel.get_bone_global_rest(ri).origin if ri >= 0 else Vector3(-0.014 * sgn, 0.097, 0.002)
	var p_pnk := h_inv * _skel.get_bone_global_rest(pi).origin if pi >= 0 else Vector3(-0.033 * sgn, 0.091, 0.011)

	var knuckle_mid := (p_idx + p_mid + p_rng + p_pnk) * 0.25
	var finger_dir := p_mid.normalized()
	# Slight natural forward tilt along knuckle line keeps all four digits flush around the straight shaft
	var grip_y := ((p_idx - p_pnk).normalized() + finger_dir * 0.14).normalized()
	var edge_z := (finger_dir - grip_y * finger_dir.dot(grip_y)).normalized()
	var side_x := grip_y.cross(edge_z).normalized()
	edge_z = side_x.cross(grip_y).normalized()
	var palm_n := side_x if side_x.z >= 0.0 else -side_x
	# True hilt axis nestled directly inside the cupped wooden palm hollow just behind the MCP knuckles
	var hilt_center := knuckle_mid + palm_n * 0.021 - edge_z * 0.014
	return {
		"hi": hi,
		"h_inv": h_inv,
		"grip_y": grip_y,
		"edge_z": edge_z,
		"side_x": side_x,
		"palm_n": palm_n,
		"hilt_center": hilt_center,
	}

func _seat_boss_saber(saber: Node3D, inv: float, is_left: bool) -> void:
	var gf := _boss_grip_frame(is_left)
	var side_x: Vector3 = gf["side_x"]
	var grip_y: Vector3 = gf["grip_y"]
	if is_left:
		_grip_y_l = grip_y
	else:
		_grip_y_r = grip_y
	var edge_z: Vector3 = gf["edge_z"]
	var hilt_center: Vector3 = gf["hilt_center"]
	if saber.has_meta("is_quanzhou_saber"):
		# Authored directly in real meters around exact centered oval grip (0,0,0), convex cutting edge on +Z, spine+rings on -Z
		saber.basis = Basis(side_x, grip_y, edge_z).scaled_local(Vector3.ONE * inv)
		saber.position = hilt_center
	else:
		var sx := inv * 0.56
		var sy := inv
		var sz := inv * 0.64
		saber.basis = Basis(side_x, grip_y, edge_z).scaled_local(Vector3(sx, sy, sz))
		saber.position = hilt_center - edge_z * (0.026 * sz)

func _aim_finger_chain_local(
	h_inv: Transform3D,
	h_rot_inv: Quaternion,
	bones: Array[int],
	target_dirs_h: Array[Vector3],
	tip_prebend_axis_h: Vector3,
	tip_prebend_rad: float
) -> void:
	if bones.is_empty():
		return
	var g_pose_p := Quaternion.IDENTITY
	var prev_rest_dir_h := Vector3.UP
	for k in bones.size():
		var bi := bones[k]
		if bi < 0:
			break
		var pi := _skel.get_bone_parent(bi)
		var g_rest_p := (h_rot_inv * _skel.get_bone_global_rest(pi).basis.get_rotation_quaternion()).normalized()
		var g_rest_i := (h_rot_inv * _skel.get_bone_global_rest(bi).basis.get_rotation_quaternion()).normalized()
		var rest_local_i := (g_rest_p.inverse() * g_rest_i).normalized()
		var rest_dir_h: Vector3
		if k + 1 < bones.size() and bones[k + 1] >= 0:
			var p0 := h_inv * _skel.get_bone_global_rest(bi).origin
			var p1 := h_inv * _skel.get_bone_global_rest(bones[k + 1]).origin
			rest_dir_h = (p1 - p0).normalized()
			prev_rest_dir_h = rest_dir_h
		else:
			rest_dir_h = prev_rest_dir_h.rotated(tip_prebend_axis_h, tip_prebend_rad).normalized()
		var g_unbent_i := (g_pose_p * rest_local_i).normalized()
		var dir_local := g_rest_i.inverse() * rest_dir_h
		var cur_dir_h := (g_unbent_i * dir_local).normalized()
		var tgt_dir_h := target_dirs_h[k].normalized()
		var delta_h := Quaternion(cur_dir_h, tgt_dir_h).normalized()
		var g_pose_i := (delta_h * g_unbent_i).normalized()
		var local_q_i := (g_pose_p.inverse() * g_pose_i).normalized()
		_finger_curls.append({"idx": bi, "rot": local_q_i})
		g_pose_p = g_pose_i

func _init_boss_fist_curl() -> void:
	if _skel == null:
		return
	_finger_curls.clear()
	for side in ["left", "right"]:
		var is_left: bool = (side == "left")
		var gf := _boss_grip_frame(is_left)
		var hi: int = gf["hi"]
		var h_inv: Transform3D = gf["h_inv"]
		var h_rot_inv := h_inv.basis.get_rotation_quaternion().normalized()
		var grip_y: Vector3 = gf["grip_y"]
		var edge_z: Vector3 = gf["edge_z"]
		var palm_n: Vector3 = gf["palm_n"]
		var hilt_center: Vector3 = gf["hilt_center"]
		var curl_axis := edge_z.cross(palm_n).normalized()

		# Wrap index/middle/ring/pinky perpendicular to the hilt shaft in the (edge_z, palm_n) plane
		var finger_angles := {
			"index": [62.0, 152.0, 238.0],
			"middle": [66.0, 158.0, 244.0],
			"ring": [68.0, 160.0, 246.0],
			"pinky": [54.0, 144.0, 228.0],
		}
		for fname in ["index", "middle", "ring", "pinky"]:
			var bones: Array[int] = [
				WeaponFactory.find_bone_idx(_skel, "%shand%s1" % [side, fname]),
				WeaponFactory.find_bone_idx(_skel, "%shand%s2" % [side, fname]),
				WeaponFactory.find_bone_idx(_skel, "%shand%s3" % [side, fname]),
			]
			var degs: Array = finger_angles[fname]
			var dirs: Array[Vector3] = []
			for deg in degs:
				var a := deg_to_rad(float(deg))
				dirs.append((edge_z * cos(a) + palm_n * sin(a)).normalized())
			_aim_finger_chain_local(h_inv, h_rot_inv, bones, dirs, curl_axis, deg_to_rad(18.0))

		# Lock opposing thumb sequentially across the hilt toward the curled index/middle pads
		var tbones: Array[int] = [
			WeaponFactory.find_bone_idx(_skel, "%shandthumb1" % side),
			WeaponFactory.find_bone_idx(_skel, "%shandthumb2" % side),
			WeaponFactory.find_bone_idx(_skel, "%shandthumb3" % side),
		]
		if tbones[0] >= 0 and tbones[1] >= 0 and tbones[2] >= 0:
			var pt1 := h_inv * _skel.get_bone_global_rest(tbones[0]).origin
			var pt2 := h_inv * _skel.get_bone_global_rest(tbones[1]).origin
			var pt3 := h_inv * _skel.get_bone_global_rest(tbones[2]).origin
			var l1 := pt1.distance_to(pt2)
			var l2 := pt2.distance_to(pt3)
			var tgt1 := hilt_center + grip_y * 0.032 + palm_n * 0.013 - edge_z * 0.016
			var d1 := (tgt1 - pt1).normalized()
			var p2_new := pt1 + d1 * l1
			var tgt2 := hilt_center + grip_y * 0.008 + palm_n * 0.024 + edge_z * 0.003
			var d2 := (tgt2 - p2_new).normalized()
			var p3_new := p2_new + d2 * l2
			var tgt3 := hilt_center - grip_y * 0.016 + palm_n * 0.019 + edge_z * 0.014
			var d3 := (tgt3 - p3_new).normalized()
			var t_axis := d1.cross(d2).normalized()
			if t_axis.length_squared() < 0.01:
				t_axis = curl_axis
			_aim_finger_chain_local(h_inv, h_rot_inv, tbones, [d1, d2, d3], t_axis, deg_to_rad(14.0))
	process_priority = 50
	_apply_fist_curl()

func _process(delta: float) -> void:
	_apply_opera_pose(delta)
	_apply_heavy_stalk_layer(delta)
	_apply_ult_aerial_layer(delta)
	_apply_pose_xfade(delta)
	_apply_head_look_at(delta)
	_apply_fist_curl()
	_tick_blade_sweep(delta)
	_tick_puppet_rig(delta)
	_draw_ult_silks(delta)

static func _quat_to_rotvec(q_in: Quaternion) -> Vector3:
	var q := q_in.normalized()
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var sin_half := v.length()
	if sin_half < 1e-6:
		return v * 2.0
	var angle := 2.0 * atan2(sin_half, q.w)
	return v * (angle / sin_half)

static func _rotvec_to_quat(rv: Vector3) -> Quaternion:
	var angle := rv.length()
	if angle < 1e-6:
		return Quaternion(rv.x * 0.5, rv.y * 0.5, rv.z * 0.5, 1.0).normalized()
	var half := angle * 0.5
	var s := sin(half) / angle
	return Quaternion(rv.x * s, rv.y * s, rv.z * s, cos(half))

func _capture_pose_xfade(dur := 0.28) -> void:
	# Schedule C1 shortest-arc spring-damper inertialization on next pose evaluation (immune to antipodal 180° flips & mid-blend interrupts)
	if not _in_valid:
		return
	_in_pending = true
	_in_halflife = clampf(dur * 0.34, 0.044, 0.155)

func _apply_pose_xfade(raw_dt: float) -> void:
	# Critically damped exponential spring-damper inertialization across all core skeleton joints & hips translation
	if _skel == null:
		return
	var dt := clampf(raw_dt, 0.001, 0.05)
	var hi := _bi("hips")
	if not _in_valid:
		for key in _pb:
			var bi := int(_pb[key])
			if bi >= 0:
				_in_last_q[bi] = _skel.get_bone_pose_rotation(bi).normalized()
				_in_last_w[bi] = Vector3.ZERO
				_in_off_r[bi] = Vector3.ZERO
				_in_off_v[bi] = Vector3.ZERO
		_in_last_hp = _skel.get_bone_pose_position(hi) if hi >= 0 else Vector3.ZERO
		_in_last_hv = Vector3.ZERO
		_in_off_hp = Vector3.ZERO
		_in_off_hv = Vector3.ZERO
		_in_valid = not _in_last_q.is_empty()
		_in_pending = false
		return

	if _in_pending:
		_in_pending = false
		for bi_v in _in_last_q:
			var bi := int(bi_v)
			var src_q := _skel.get_bone_pose_rotation(bi).normalized()
			var old_q := _in_last_q[bi_v] as Quaternion
			var rv := _quat_to_rotvec(src_q.inverse() * old_q)
			var old_w := (_in_last_w[bi_v] as Vector3) * 0.52
			var w_len := old_w.length()
			if w_len > 8.5:
				old_w *= 8.5 / w_len
			_in_off_r[bi] = rv
			_in_off_v[bi] = old_w
		if hi >= 0:
			var src_hp := _skel.get_bone_pose_position(hi)
			var dhp := _in_last_hp - src_hp
			if dhp.length() > 0.65:
				dhp = dhp.normalized() * 0.65
			_in_off_hp = dhp
			var hv := _in_last_hv * 0.45
			if hv.length() > 3.2:
				hv = hv.normalized() * 3.2
			_in_off_hv = hv

	var d := 2.7725887 / maxf(0.025, _in_halflife)
	var eydt := exp(-d * dt)
	for bi_v in _in_last_q:
		var bi := int(bi_v)
		var src_q := _skel.get_bone_pose_rotation(bi).normalized()
		var rx := _in_off_r[bi_v] as Vector3
		var rv := _in_off_v[bi_v] as Vector3
		var out_q := src_q
		if rx.length_squared() > 1e-8 or rv.length_squared() > 1e-6:
			var j1 := rv + rx * d
			rx = (rx + j1 * dt) * eydt
			rv = (rv - j1 * d * dt) * eydt
			_in_off_r[bi] = rx
			_in_off_v[bi] = rv
			out_q = (src_q * _rotvec_to_quat(rx)).normalized()
			_skel.set_bone_pose_rotation(bi, out_q)
		else:
			_in_off_r[bi] = Vector3.ZERO
			_in_off_v[bi] = Vector3.ZERO
		var prev_q := _in_last_q[bi_v] as Quaternion
		var w_inst := _quat_to_rotvec(prev_q.inverse() * out_q) / dt
		var wl := w_inst.length()
		if wl > 14.0:
			w_inst *= 14.0 / wl
		_in_last_w[bi] = (_in_last_w[bi_v] as Vector3).lerp(w_inst, 1.0 - exp(-24.0 * dt))
		_in_last_q[bi] = out_q

	if hi >= 0:
		var src_hp := _skel.get_bone_pose_position(hi)
		var out_hp := src_hp
		if _in_off_hp.length_squared() > 1e-8 or _in_off_hv.length_squared() > 1e-6:
			var jh := _in_off_hv + _in_off_hp * d
			_in_off_hp = (_in_off_hp + jh * dt) * eydt
			_in_off_hv = (_in_off_hv - jh * d * dt) * eydt
			out_hp = src_hp + _in_off_hp
			_skel.set_bone_pose_position(hi, out_hp)
		else:
			_in_off_hp = Vector3.ZERO
			_in_off_hv = Vector3.ZERO
		var hv_inst := (out_hp - _in_last_hp) / dt
		if hv_inst.length() > 4.5:
			hv_inst = hv_inst.normalized() * 4.5
		_in_last_hv = _in_last_hv.lerp(hv_inst, 1.0 - exp(-22.0 * dt))
		_in_last_hp = out_hp

func _cache_pose_bones() -> void:
	_pb.clear()
	if _skel == null:
		return
	var pairs := [
		["hips", "hips"],
		["spine", "spine"], ["spine1", "spine1"], ["spine2", "spine2"],
		["neck", "neck"], ["head", "head"],
		["l_shoulder", "leftshoulder"], ["r_shoulder", "rightshoulder"],
		["l_arm", "leftarm"], ["l_fore", "leftforearm"], ["l_hand", "lefthand"],
		["r_arm", "rightarm"], ["r_fore", "rightforearm"], ["r_hand", "righthand"],
		["l_upleg", "leftupleg"], ["l_leg", "leftleg"], ["l_foot", "leftfoot"], ["l_toe", "lefttoebase"],
		["r_upleg", "rightupleg"], ["r_leg", "rightleg"], ["r_foot", "rightfoot"], ["r_toe", "righttoebase"],
	]
	for p in pairs:
		_pb[String(p[0])] = WeaponFactory.find_bone_idx(_skel, String(p[1]))
	var sp2_i := _bi("spine2")
	var nk_i := _bi("neck")
	var hd_i := _bi("head")
	if sp2_i >= 0:
		_spine2_rest_g_basis = _skel.get_bone_global_rest(sp2_i).basis.orthonormalized()
	if nk_i >= 0:
		_neck_rest_g_basis = _skel.get_bone_global_rest(nk_i).basis.orthonormalized()
	if hd_i >= 0:
		_head_rest_g_basis = _skel.get_bone_global_rest(hd_i).basis.orthonormalized()

func _bi(key: String) -> int:
	return int(_pb.get(key, -1))

func _is_wounded_limp() -> bool:
	return phase2 or hp <= MAX_HP * 0.48

func _walk_clip() -> String:
	return "injured" if _is_wounded_limp() else "walk"

func play_showcase_pose(pose_id: String, duration := 2.8) -> void:
	if state in ["subdued", "executed"]:
		return
	clear_ult_visuals()
	hover_y = 0.0
	vel = Vector3.ZERO
	_capture_pose_xfade(0.28)
	state = "pose_hold"
	_pose_name = pose_id
	_pose_target_w = 1.0
	_pose_timer = 0.0
	_pose_dur = duration
	_foot_valid = false
	_play_clip("opera_walk" if pose_id == "liangxiang" else _walk_clip(), 0.24, false, 0.06)
	if pose_id == "liangxiang":
		_pull_profile = _make_pull_profile("cleave")
		_pull_fade = 0.9
	elif pose_id == "wide_taunt":
		_pull_profile = _make_pull_profile("meteor")
		_pull_fade = 1.0
	elif pose_id == "cross_guard":
		_pull_profile = _make_pull_profile("fireball")
		_pull_fade = 0.75

func _apply_opera_pose(raw_dt: float) -> void:
	if _skel == null:
		return
	var dt := clampf(raw_dt, 0.001, 0.05)
	# Smooth weighted cord-driven blend rates so Boss never jerks or snaps his neck abruptly between poses
	var rate := 2.9 if _pose_target_w > _pose_w else 4.6
	_pose_w = lerpf(_pose_w, _pose_target_w, 1.0 - exp(-rate * dt))
	if _pose_w <= 0.004 or _pose_name == "":
		_pose_w = 0.0
		return
	var w := _pose_w
	var br := sin(_clock * 2.3)
	var sp := _bi("spine"); var sp1 := _bi("spine1"); var sp2 := _bi("spine2")
	var nk := _bi("neck"); var hd := _bi("head")
	var la := _bi("l_arm"); var lf := _bi("l_fore"); var lh := _bi("l_hand")
	var ra := _bi("r_arm"); var rf := _bi("r_fore"); var rh := _bi("r_hand")
	match _pose_name:
		"liangxiang":
			# Classic Minnan martial-opera debut pose (双刀亮戏): right saber swept heroically overhead behind crown, left saber drawn across dragon breastplate
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(-4.0, -10.0, 2.0), w)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-4.0, -10.0, 1.0), w)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-4.0 + br * 1.4, -10.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(4.0, 14.0, 4.0), w)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(2.0, 16.0, 8.0 + br * 1.2), w)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.74, 0.62 + br * 0.03, 0.24), Vector3(0.28, 0.80, 0.42), w, -18.0, 24.0)
			PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.58, -0.26, 0.72), Vector3(-0.76, 0.26 + br * 0.02, 0.56), w, 12.0, -28.0)
		"cross_guard":
			# Poised menacing scissor guard (双刃错锋): upright spine & slight eerily calm head tilt so gaze stays clearly locked forward
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(1.5, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(2.0 + br * 0.9, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-4.0, 0.0, -4.0), w)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-5.0, 3.0, -7.0 + br * 1.4), w)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.46, -0.34, 0.80), Vector3(0.76, 0.22, 0.56), w, 18.0, -24.0)
			PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.46, -0.38, 0.78), Vector3(-0.76, 0.18, 0.58), w, -18.0, 24.0)
		"wide_taunt":
			# Imperious Phase 2 cruciform puppet flare (展翼现相): puppeteer yanks both arms flung wide open beneath tattered opera flags
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(-9.0, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-8.0, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-9.0 + br * 1.8, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-14.0, 0.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-18.0, sin(_clock * 1.7) * 6.0, 5.0), w)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.92, 0.34 + br * 0.03, -0.18), Vector3(-0.78, 0.56, 0.24), w, -25.0, 15.0)
			PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.92, 0.34 + br * 0.03, -0.18), Vector3(0.78, 0.56, 0.24), w, 25.0, -15.0)
		"slack_drop":
			# Uncanny upright bait freeze (垂臂诱斩): both blades drop heavily to hips while head stays eerie, level & staring straight at Hero (no abrupt head-drop)
			var sway := sin(_clock * 2.6) * 0.035
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(1.0, -6.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(0.5, -5.0, -1.0), w)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(1.0 + br * 0.8, -4.0, -1.5), w)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-4.5, 6.0, -2.0), w)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-5.5, 9.0, -4.0 + sin(_clock * 2.1) * 1.6), w)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.26 + sway, -0.92, 0.18), Vector3(-0.18 + sway, -0.94, 0.22), w)
			PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.26 - sway, -0.92, 0.18), Vector3(0.18 - sway, -0.94, 0.22), w)
		"low_draw":
			# Predatory trailing-saber draw stance (侧身拖刀): right blade dragged far behind hip, chest & chin held level eyeing Hero cleanly
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(5.0, -14.0, 1.5), w)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(4.5, -15.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(3.0 + br * 0.9, -15.0, -1.5), w)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-4.0, 18.0, 0.0), w)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-5.0, 22.0, 3.0), w)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.72, -0.50, -0.34), Vector3(-0.76, -0.42, -0.48), w, 10.0, -14.0)
			PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.32, 0.08, 0.94), Vector3(-0.10, 0.14 + br * 0.02, 0.98), w, -10.0, 12.0)

func _apply_heavy_stalk_layer(raw_dt: float) -> void:
	# Imperious, towering Soulslike overlord march (Erlang Shen / Pontiff / Malenia presence):
	# full upright 3.62 m height with proud open dragon-armored chest, wide authoritative strides, heavy rolling shoulder weight,
	# cold chin-lifted stare looking down on the Hero, left saber poised loosely open at flank, right saber dragged lazily trailing floor sparks.
	if _skel == null:
		return
	var dt := clampf(raw_dt, 0.001, 0.05)
	var in_recover_settle := state == "recover" and state_timer >= 0.14 and not _is_wounded_limp()
	var want := 1.0 if ((state in ["idle", "orbit"] or in_recover_settle or (state == "chase" and not _is_sprinting and not _is_wounded_limp())) and _pose_target_w < 0.2 and not _is_wounded_limp()) else 0.0
	# Critically damped spring fade gives C1 velocity-continuous arm lowering/raising (zero abrupt shoulder corner)
	var hl := 0.22 if want > _stalk_w else 0.068
	var sd_k := 2.7725887 / hl
	var ey := exp(-sd_k * dt)
	var err_s := _stalk_w - want
	var js := _stalk_v + err_s * sd_k
	_stalk_w = clampf(want + (err_s + js * dt) * ey, 0.0, 1.0)
	_stalk_v = (_stalk_v - js * sd_k * dt) * ey
	var w := _stalk_w * clampf(1.0 - _pose_w * 1.15, 0.0, 1.0)
	if w <= 0.004:
		return

	var hips := _bi("hips")
	var lu := _bi("l_upleg"); var ll := _bi("l_leg"); var lf_b := _bi("l_foot")
	var ru := _bi("r_upleg"); var rl := _bi("r_leg"); var rf_b := _bi("r_foot")
	var sp := _bi("spine"); var sp1 := _bi("spine1"); var sp2 := _bi("spine2")
	var la := _bi("l_arm"); var lf := _bi("l_fore"); var lh := _bi("l_hand")
	var ra := _bi("r_arm"); var rf := _bi("r_fore"); var rh := _bi("r_hand")

	var l_foot_pre := _skel.get_bone_global_pose(lf_b).origin if lf_b >= 0 else Vector3.ZERO
	var r_foot_pre := _skel.get_bone_global_pose(rf_b).origin if rf_b >= 0 else Vector3.ZERO
	var min_y_pre := minf(l_foot_pre.y, r_foot_pre.y)
	var is_moving := state in ["chase", "orbit"] and vel.length() > 0.22
	var raw_stride := clampf((l_foot_pre.z - r_foot_pre.z) * 2.35, -1.0, 1.0) if is_moving else 0.0
	var raw_lift := clampf((l_foot_pre.y - r_foot_pre.y) * 6.5, -1.0, 1.0) if is_moving else 0.0
	var sm_a := 1.0 - exp(-9.0 * dt)
	_stride_diff_sm = lerpf(_stride_diff_sm, raw_stride, sm_a)
	_lift_diff_sm = lerpf(_lift_diff_sm, raw_lift, sm_a)
	_blade_sway_sm = lerpf(_blade_sway_sm, _stride_diff_sm, 1.0 - exp(-5.0 * dt))
	var sd := _stride_diff_sm
	var ld := _lift_diff_sm
	var bsw := _blade_sway_sm
	var br := sin(_clock * 1.65)
	var br_arm := sin(_clock * 1.65 - 0.65)
	var sh_roll := ld * 3.8 + (0.0 if is_moving else br * 0.65)

	# 1. Tall, commanding parallel stride — knees and toes track straight forward (zero duck-footed turnout)
	PoseComposer.rotate_bone_model(_skel, hips, Vector3(-1.5, -sd * 4.2, -ld * 2.2), w)
	PoseComposer.rotate_bone_model(_skel, lu, Vector3(-6.0, 0.0, 3.8), w)
	PoseComposer.rotate_bone_model(_skel, ll, Vector3(12.0, 0.0, -3.8), w)
	PoseComposer.rotate_bone_model(_skel, lf_b, Vector3(-5.5, 0.0, 0.0), w)
	PoseComposer.rotate_bone_model(_skel, ru, Vector3(-6.0, 0.0, -3.8), w)
	PoseComposer.rotate_bone_model(_skel, rl, Vector3(12.0, 0.0, 3.8), w)
	PoseComposer.rotate_bone_model(_skel, rf_b, Vector3(-5.5, 0.0, 0.0), w)

	if hips >= 0 and lf_b >= 0 and rf_b >= 0:
		var min_y_post := minf(_skel.get_bone_global_pose(lf_b).origin.y, _skel.get_bone_global_pose(rf_b).origin.y)
		var hp := _skel.get_bone_pose_position(hips)
		hp.y += (min_y_pre - min_y_post)
		_skel.set_bone_pose_position(hips, hp)

	# 2. Balanced proud chest with genuine human hip-vs-shoulder counter-rotation
	PoseComposer.rotate_bone_model(_skel, sp, Vector3(-1.8, sd * 1.5, sh_roll * 0.30), w)
	PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-1.6, sd * 1.9, sh_roll * 0.50), w)
	PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-1.3 + br * 0.95, sd * 2.4, sh_roll * 0.78), w)

	# 3. Natural relaxed flanking carry for twin 3.14 m slender curved Quanzhou blades (preserves organic mocap shoulder drop, zero back-tuck)
	var sw_u := sd * 0.14
	var sw_f := sd * 0.19
	var arm_w := w * 0.84
	PoseComposer.aim_arm(
		_skel, la, lf, lh,
		Vector3(0.29, -0.94 + br_arm * 0.014, 0.11 - sw_u),
		Vector3(0.35, -0.78 + br_arm * 0.012, 0.48 - sw_f),
		arm_w, 0.0, 0.0
	)
	PoseComposer.aim_arm(
		_skel, ra, rf, rh,
		Vector3(-0.32, -0.93 - br_arm * 0.014, 0.09 + sw_u),
		Vector3(-0.39, -0.75 - br_arm * 0.012, 0.45 + sw_f),
		arm_w, 0.0, 0.0
	)
	# Angle both elongated curved needle tips outward-downward cleanly clearing the red temple bricks with subtle stride drag
	_aim_hand_blade(lh, _grip_y_l, Vector3(0.56, -0.44 - absf(bsw) * 0.02 + br_arm * 0.018, 0.69 - bsw * 0.20), w * 0.88)
	_aim_hand_blade(rh, _grip_y_r, Vector3(-0.58, -0.47 - absf(bsw) * 0.02 - br_arm * 0.018, 0.66 + bsw * 0.20), w * 0.88)

	# Restrained amber brick-scrape sparks only when a broadsword tip actually skims the courtyard stone
	_drag_spark_cd = maxf(0.0, _drag_spark_cd - dt)
	if is_moving and w > 0.75 and _drag_spark_cd <= 0.0 and _tip_sparks_r and _vfx:
		var tip_w := _tip_sparks_r.global_position
		if tip_w.y < 0.28:
			_drag_spark_cd = randf_range(0.24, 0.46)
			var back_dir := (-vel.normalized() + Vector3(randf_range(-0.28, 0.28), 0.34, randf_range(-0.28, 0.28))).normalized()
			_vfx.spawn_sparks(Vector3(tip_w.x, 0.06, tip_w.z), back_dir, Color(2.3, 1.35, 0.42, 1.0), 0.22)

func _aim_hand_blade(hand_bi: int, grip_y_local: Vector3, target_dir_model: Vector3, weight: float) -> void:
	if _skel == null or hand_bi < 0 or weight <= 0.001 or target_dir_model.length_squared() < 1e-6:
		return
	var w := clampf(weight, 0.0, 1.0)
	var cur_g := _skel.get_bone_global_pose(hand_bi).basis.orthonormalized()
	var cur_dir := (cur_g * grip_y_local).normalized()
	var dst_dir := target_dir_model.normalized()
	var swing_m := Quaternion(cur_dir, dst_dir)
	var parent_idx := _skel.get_bone_parent(hand_bi)
	var p_basis := _skel.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var target_g := (Basis(swing_m) * cur_g).orthonormalized()
	var target_local := (p_basis.inverse() * target_g).get_rotation_quaternion()
	var cur_local := _skel.get_bone_pose_rotation(hand_bi)
	_skel.set_bone_pose_rotation(hand_bi, cur_local.slerp(target_local, w))

func _smooth01(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

func _spawn_air_step_puff(bone_key: String) -> void:
	if _vfx == null or _skel == null:
		return
	var bi := _bi(bone_key)
	var pos := _bone_world_pos(bi, Vector3(0.0, -0.05, 0.0)) if bi >= 0 else (global_position + Vector3(0.0, hover_y + 0.35, 0.0))
	for i in 4:
		var ang := (float(i) / 4.0) * TAU + randf_range(-0.25, 0.25)
		var out_dir := Vector3(cos(ang) * 0.85, -0.52, sin(ang) * 0.85).normalized()
		_vfx.spawn_sparks(pos, out_dir, Color(1.45, 1.28, 0.94, 0.85), 0.16)

func _apply_ult_aerial_layer(raw_dt: float) -> void:
	# Authentic weightless Xianxia/wuxia floating leg silhouette over native Basic_Jump mocap (zero high-weight IK warping):
	# brings wide takeoff thighs softly inward into a poised vertical line of action, pairs one long trailing leg with one
	# relaxed asymmetrically bent floating knee, adds full downward ankle/toe plantarflexion + subtle vertical drag lag.
	if _skel == null:
		return
	var dt := clampf(raw_dt, 0.001, 0.05)
	var vy := (hover_y - _hover_prev_y) / dt
	_hover_prev_y = hover_y
	_hover_vy_sm = lerpf(_hover_vy_sm, clampf(vy, -5.0, 5.0), 1.0 - exp(-7.5 * dt))

	var is_air_state := (state == "snare_ult" or state == "executed") and hover_y > 0.08
	var is_float_clip := _active_clip in ["ult_ascend", "ult_glide", "ult_glide_m", "ult_hover"]
	var target_w := _smooth01((hover_y - 0.08) / 0.34) if (is_air_state and is_float_clip) else 0.0
	_ult_pose_w = lerpf(_ult_pose_w, target_w, 1.0 - exp(-(8.5 if target_w > _ult_pose_w else 13.0) * dt))
	if not is_air_state and _ult_pose_w <= 0.004:
		_ult_pose_w = 0.0
		return

	var air_w := _smooth01((hover_y - 0.08) / 0.34) if is_air_state else _ult_pose_w
	var hips := _bi("hips")
	if hips >= 0 and (is_float_clip or _active_clip in ["spin", "spin_m", "combo", "combo_m"]):
		var hp := _skel.get_bone_pose_position(hips)
		hp.y = lerpf(hp.y, clampf(hp.y, 0.62, 0.74), air_w * 0.90)
		_skel.set_bone_pose_position(hips, hp)

	var fw := _ult_pose_w
	if fw > 0.004:
		var mir := _active_clip == "ult_glide_m"
		var is_glide := _active_clip == "ult_glide" or mir
		var glide_f := 1.0 if is_glide else 0.0
		var drag_lag := clampf(_hover_vy_sm * 1.45, -4.5, 5.5)
		var sway_shin := sin(_clock * 1.85 - 0.55) * 2.0
		var sway_foot := sin(_clock * 1.85 - 1.15) * 3.4

		# Lead (gracefully bent/poised) vs trail (long elongated downward line of action) mirrored cleanly on ult_glide_m
		var lead_u := _bi("r_upleg" if mir else "l_upleg")
		var lead_k := _bi("r_leg" if mir else "l_leg")
		var lead_f := _bi("r_foot" if mir else "l_foot")
		var lead_t := _bi("r_toe" if mir else "l_toe")
		var trail_u := _bi("l_upleg" if mir else "r_upleg")
		var trail_k := _bi("l_leg" if mir else "r_leg")
		var trail_f := _bi("l_foot" if mir else "r_foot")
		var trail_t := _bi("l_toe" if mir else "r_toe")
		var ls := 1.0 if mir else -1.0 # +Z adducts right leg inward, -Z adducts left leg inward

		# Subtle pelvis cant sells effortless zero-gravity suspension
		PoseComposer.rotate_bone_model(_skel, hips, Vector3(lerpf(4.0, 9.0, glide_f), 0.0, ls * -3.5), fw * 0.75)

		# Adduct both thighs closer to centerline (eliminates wide flat ground-straddle) with zero extreme armor stretching
		PoseComposer.rotate_bone_model(_skel, lead_u, Vector3(lerpf(-10.0, 3.0, glide_f) + drag_lag * 0.35, ls * 6.0, ls * 11.5), fw)
		PoseComposer.rotate_bone_model(_skel, lead_k, Vector3(lerpf(32.0, 40.0, glide_f) + drag_lag * 0.55 + sway_shin, 0.0, ls * -3.0), fw)
		PoseComposer.rotate_bone_model(_skel, lead_f, Vector3(44.0 + sway_foot, 0.0, ls * 6.0), fw)
		PoseComposer.rotate_bone_model(_skel, lead_t, Vector3(18.0, 0.0, 0.0), fw)

		PoseComposer.rotate_bone_model(_skel, trail_u, Vector3(lerpf(5.0, 15.0, glide_f) + drag_lag * 0.30, -ls * 4.0, -ls * 10.5), fw)
		PoseComposer.rotate_bone_model(_skel, trail_k, Vector3(lerpf(8.0, 16.0, glide_f) + drag_lag * 0.45 - sway_shin * 0.7, 0.0, -ls * -2.5), fw)
		PoseComposer.rotate_bone_model(_skel, trail_f, Vector3(42.0 - sway_foot * 0.8, 0.0, -ls * 5.5), fw)
		PoseComposer.rotate_bone_model(_skel, trail_t, Vector3(18.0, 0.0, 0.0), fw)
	else:
		# Gentle relaxed toe drop during fast aerial zip-slash transitions & dive
		var lf_b := _bi("l_foot")
		var rf_b := _bi("r_foot")
		if lf_b >= 0:
			PoseComposer.rotate_bone_model(_skel, lf_b, Vector3(24.0, 0.0, 0.0), air_w * 0.65)
		if rf_b >= 0:
			PoseComposer.rotate_bone_model(_skel, rf_b, Vector3(24.0, 0.0, 0.0), air_w * 0.65)

func _begin_blade_sweep(hand_mask: int, dmg: float, push_dir: Vector3) -> void:
	_blade_sweep_uid += 1
	_active_sweep_mask = hand_mask
	_active_sweep_dmg = dmg
	_active_sweep_push = push_dir
	_blade_prev_valid = false

func _stop_blade_sweep() -> void:
	_active_sweep_mask = 0
	_blade_prev_valid = false

func _tick_blade_sweep(raw_dt: float) -> void:
	if _active_sweep_mask == 0 or state != "attack":
		_blade_prev_valid = false
		return
	var dt := maxf(0.004, raw_dt)
	var br := _blade_base_r.global_position if _blade_base_r else global_position
	var tr := _blade_tip_r.global_position if _blade_tip_r else global_position
	var bl := _blade_base_l.global_position if _blade_base_l else global_position
	var tl := _blade_tip_l.global_position if _blade_tip_l else global_position
	var pbr := _prev_base_r if _blade_prev_valid else br
	var ptr := _prev_tip_r if _blade_prev_valid else tr
	var pbl := _prev_base_l if _blade_prev_valid else bl
	var ptl := _prev_tip_l if _blade_prev_valid else tl
	var r_fast := (not _blade_prev_valid) or (tr.distance_to(ptr) / dt >= 2.8)
	var l_fast := (not _blade_prev_valid) or (tl.distance_to(ptl) / dt >= 2.8)
	_prev_base_r = br
	_prev_tip_r = tr
	_prev_base_l = bl
	_prev_tip_l = tl
	_blade_prev_valid = true
	if (_active_sweep_mask & 1) != 0 and r_fast and _blade_base_r and _blade_tip_r:
		blade_hit_check.emit(pbr, ptr, br, tr, 0.96, _active_sweep_dmg, _active_sweep_push, _blade_sweep_uid)
	if (_active_sweep_mask & 2) != 0 and l_fast and _blade_base_l and _blade_tip_l:
		blade_hit_check.emit(pbl, ptl, bl, tl, 0.96, _active_sweep_dmg, _active_sweep_push, _blade_sweep_uid)

func _apply_head_look_at(raw_dt: float) -> void:
	# Linked anatomical Spine2 -> Neck (46%) -> rigid Head (54%) gaze lock so neck & collar turn naturally together with zero face warp
	if _skel == null:
		return
	var hd := _bi("head")
	if hd < 0:
		return
	var nk := _bi("neck")
	var sp2 := _bi("spine2")
	var dt := clampf(raw_dt, 0.001, 0.05)
	var want_w := 1.0
	if state in ["stunned", "subdued", "executed"]:
		want_w = 0.0
	elif state == "snare_ult":
		want_w = 0.65
	elif _pose_name == "wide_taunt" and _pose_w > 0.35:
		want_w = 0.30
	_gaze_w = lerpf(_gaze_w, want_w, 1.0 - exp(-10.0 * dt))
	if _gaze_w <= 0.004:
		_gaze_w = 0.0
		return

	var head_w := _bone_world_pos(hd, Vector3(0.0, 0.06, 0.0))
	var to_target_w := _gaze_target - head_w
	if to_target_w.length_squared() < 0.0025:
		return
	var skel_basis_inv := _skel.global_transform.basis.orthonormalized().inverse()
	var dir_m := (skel_basis_inv * to_target_w).normalized()
	var chest_g := (_skel.get_bone_global_pose(sp2).basis.orthonormalized() * _spine2_rest_g_basis.inverse()).orthonormalized() if sp2 >= 0 else Basis.IDENTITY
	var dir_rel := (chest_g.inverse() * dir_m).normalized()
	var horiz_rel := maxf(0.001, sqrt(dir_rel.x * dir_rel.x + dir_rel.z * dir_rel.z))
	var orbit_look := state == "orbit"
	var max_yaw := deg_to_rad(78.0 if orbit_look else 48.0)
	var rel_yaw := clampf(atan2(dir_rel.x, dir_rel.z), -max_yaw, max_yaw)
	var rel_pitch := clampf(atan2(-dir_rel.y, horiz_rel), deg_to_rad(-14.0), deg_to_rad(22.0))

	# Gentle upper-chest anticipation outside active slashes so turning far to track Hero during forward-facing orbit moves shoulders + neck + head smoothly without warping armor
	if sp2 >= 0 and state in ["idle", "chase", "orbit", "recover"]:
		var chest_y := clampf(rel_yaw * (0.28 if orbit_look else 0.20), deg_to_rad(-22.0), deg_to_rad(22.0))
		var chest_follow := Basis.from_euler(Vector3(rel_pitch * 0.12, chest_y, 0.0), EULER_ORDER_YXZ)
		var sp2_p := _skel.get_bone_parent(sp2)
		var sp2_pg := _skel.get_bone_global_pose(sp2_p).basis.orthonormalized() if sp2_p >= 0 else Basis.IDENTITY
		var sp2_cur := _skel.get_bone_global_pose(sp2).basis.orthonormalized()
		var sp2_tgt := (sp2_pg.inverse() * (chest_follow * sp2_cur)).orthonormalized().get_rotation_quaternion()
		_skel.set_bone_pose_rotation(sp2, _skel.get_bone_pose_rotation(sp2).slerp(sp2_tgt, _gaze_w * 0.85))
		chest_g = (_skel.get_bone_global_pose(sp2).basis.orthonormalized() * _spine2_rest_g_basis.inverse()).orthonormalized()
		dir_rel = (chest_g.inverse() * dir_m).normalized()
		horiz_rel = maxf(0.001, sqrt(dir_rel.x * dir_rel.x + dir_rel.z * dir_rel.z))
		var max_head_yaw := deg_to_rad(56.0 if orbit_look else 44.0)
		rel_yaw = clampf(atan2(dir_rel.x, dir_rel.z), -max_head_yaw, max_head_yaw)
		rel_pitch = clampf(atan2(-dir_rel.y, horiz_rel), deg_to_rad(-14.0), deg_to_rad(22.0))

	_gaze_neck_yaw = lerp_angle(_gaze_neck_yaw, rel_yaw * 0.46, 1.0 - exp(-10.5 * dt))
	_gaze_neck_pitch = lerpf(_gaze_neck_pitch, rel_pitch * 0.46, 1.0 - exp(-10.0 * dt))
	_gaze_yaw = lerp_angle(_gaze_yaw, rel_yaw, 1.0 - exp(-14.0 * dt))
	_gaze_pitch = lerpf(_gaze_pitch, rel_pitch, 1.0 - exp(-12.5 * dt))

	var eerie_roll := sin(_clock * 1.9) * deg_to_rad(1.4)
	if (_pose_name == "cross_guard" or _pose_name == "slack_drop") and _pose_w > 0.05:
		eerie_roll -= deg_to_rad(3.6) * _pose_w

	if nk >= 0:
		var nk_p := _skel.get_bone_parent(nk)
		var nk_pg := _skel.get_bone_global_pose(nk_p).basis.orthonormalized() if nk_p >= 0 else Basis.IDENTITY
		var nk_rot := Basis.from_euler(Vector3(_gaze_neck_pitch, _gaze_neck_yaw, eerie_roll * 0.4), EULER_ORDER_YXZ)
		var nk_target_g := (chest_g * nk_rot * _neck_rest_g_basis).orthonormalized()
		var nk_local := (nk_pg.inverse() * nk_target_g).orthonormalized().get_rotation_quaternion()
		_skel.set_bone_pose_rotation(nk, _skel.get_bone_pose_rotation(nk).slerp(nk_local, _gaze_w))

	var parent_idx := _skel.get_bone_parent(hd)
	var parent_g := _skel.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var hd_rot := Basis.from_euler(Vector3(_gaze_pitch, _gaze_yaw, eerie_roll), EULER_ORDER_YXZ)
	var target_head_g := (chest_g * hd_rot * _head_rest_g_basis).orthonormalized()
	var target_local := (parent_g.inverse() * target_head_g).orthonormalized().get_rotation_quaternion()
	_skel.set_bone_pose_rotation(hd, _skel.get_bone_pose_rotation(hd).slerp(target_local, _gaze_w))

func _apply_fist_curl() -> void:
	if _skel == null:
		return
	for fc in _finger_curls:
		_skel.set_bone_pose_rotation(int(fc["idx"]), fc["rot"] as Quaternion)

func _attach_saber_trail(saber_root: Node3D) -> Array:
	var is_qz := saber_root.has_meta("is_quanzhou_saber")
	var hb := Marker3D.new()
	hb.position = Vector3(0.0, 0.36 if is_qz else 0.28, 0.03 if is_qz else 0.0)
	var ht := Marker3D.new()
	ht.position = Vector3(0.0, 2.40 if is_qz else 1.48, -0.15 if is_qz else 0.0)
	saber_root.add_child(hb)
	saber_root.add_child(ht)
	var mb := Marker3D.new()
	mb.position = Vector3(0.0, 1.24 if is_qz else 1.00, 0.14 if is_qz else 0.0)
	var mt := Marker3D.new()
	mt.position = Vector3(0.0, 2.14 if is_qz else 1.48, 0.04 if is_qz else 0.0)
	saber_root.add_child(mb)
	saber_root.add_child(mt)
	var tr := BladeTrail.new()
	add_child(tr)
	tr.setup(mb, mt, Color(0.76, 0.71, 0.63), Color(0.14, 0.05, 0.03), 0.095)

	# Trailing glowing soot embers flaking straight off the whipping hooked saber tip during attacks
	var sp := GPUParticles3D.new()
	sp.emitting = false
	sp.amount = 36
	sp.lifetime = 0.38
	sp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 115.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0.0, -5.8, 0.0)
	pm.damping_min = 2.0
	pm.damping_max = 4.2
	pm.scale_min = 0.25
	pm.scale_max = 0.85
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.82, 0.42, 0.95))
	grad.add_point(0.45, Color(0.92, 0.24, 0.05, 0.78))
	grad.set_color(1, Color(0.22, 0.03, 0.01, 0.0))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	sp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.048, 0.048)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _vfx.get_ember_texture()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color(3.6, 1.85, 0.65, 1.0)
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = smat
	sp.draw_pass_1 = qm
	mt.add_child(sp)
	return [tr, sp, hb, ht]

func _build_puppet_frame() -> void:
	# Clean silhouette with zero floating red back ring — only the dark-lacquer Quanzhou crossbar (勾牌) & fine silk strings

	# Articulated dark-lacquer Quanzhou marionette crossbar (勾牌) with dedicated front hand toggle bar & brass eyelets
	_cross_bar = Node3D.new()
	_cross_bar.top_level = true
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.16, 0.085, 0.058)
	wood.roughness = 0.64
	var gilt := StandardMaterial3D.new()
	gilt.albedo_color = Color(0.54, 0.41, 0.20)
	gilt.metallic = 0.78
	gilt.roughness = 0.46

	for beam in [
		[Vector3(2.00, 0.068, 0.068), Vector3(0.0, 0.0, 0.0)],
		[Vector3(0.068, 0.068, 1.44), Vector3(0.0, 0.0, -0.02)],
		[Vector3(1.74, 0.046, 0.046), Vector3(0.0, -0.036, 0.44)],
		[Vector3(0.50, 0.042, 0.042), Vector3(0.0, -0.024, 0.16)],
	]:
		var bmi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = beam[0] as Vector3
		bmi.mesh = bm
		bmi.material_override = wood
		bmi.position = beam[1] as Vector3
		_cross_bar.add_child(bmi)

	for cap_spec in [
		[Vector3(-1.00, 0.0, 0.0), 0.095],
		[Vector3(1.00, 0.0, 0.0), 0.095],
		[Vector3(0.0, 0.0, -0.74), 0.095],
		[Vector3(0.0, 0.0, 0.70), 0.095],
		[Vector3(-0.87, -0.036, 0.44), 0.068],
		[Vector3(0.87, -0.036, 0.44), 0.068],
	]:
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		var cs: float = float(cap_spec[1])
		cm.size = Vector3(cs, cs, cs)
		cap.mesh = cm
		cap.material_override = gilt
		cap.position = cap_spec[0] as Vector3
		_cross_bar.add_child(cap)
	add_child(_cross_bar)

	# Detect left-shoulder local X sign so left/right pegs never crisscross regardless of rig handedness
	var l_sh := WeaponFactory.find_bone_idx(_skel, "leftshoulder")
	if _skel and l_sh >= 0:
		var l_loc := global_transform.affine_inverse() * (_skel.global_transform * _skel.get_bone_global_pose(l_sh).origin)
		_side_sign = 1.0 if l_loc.x >= 0.0 else -1.0

	_puppet_strings.clear()
	_ceil_strings.clear()
	var s := _side_sign
	var defs := [
		# [peg_local, bone_suffix, bone_local_offset, rest_mult, radius, snap_on_defeat]
		[Vector3(0.20 * s, -0.044, 0.16), "head", Vector3(0.075 * s, 0.145, 0.015), 1.008, 0.0031, false],
		[Vector3(-0.20 * s, -0.044, 0.16), "head", Vector3(-0.075 * s, 0.145, 0.015), 1.008, 0.0031, false],
		[Vector3(0.0, -0.036, -0.56), "spine2", Vector3(0.0, 0.09, -0.095), 1.014, 0.0033, false],
		[Vector3(0.54 * s, -0.036, -0.02), "leftshoulder", Vector3(0.0, 0.085, 0.0), 1.032, 0.0024, false],
		[Vector3(-0.54 * s, -0.036, -0.02), "rightshoulder", Vector3(0.0, 0.085, 0.0), 1.032, 0.0024, false],
		[Vector3(0.92 * s, -0.036, 0.0), "leftforearm", Vector3(0.0, 0.02, 0.0), 1.085, 0.0021, true],
		[Vector3(-0.92 * s, -0.036, 0.0), "rightforearm", Vector3(0.0, 0.02, 0.0), 1.085, 0.0021, false],
		[Vector3(0.80 * s, -0.060, 0.44), "lefthand", Vector3(0.0, 0.015, 0.0), 1.115, 0.0026, true],
		[Vector3(-0.80 * s, -0.060, 0.44), "righthand", Vector3(0.0, 0.015, 0.0), 1.115, 0.0026, true],
		[Vector3(0.36 * s, -0.060, 0.44), "leftleg", Vector3(0.0, 0.02, 0.04), 1.058, 0.0018, false],
		[Vector3(-0.36 * s, -0.060, 0.44), "rightleg", Vector3(0.0, 0.02, 0.04), 1.058, 0.0018, false],
	]
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.011
	eye_mesh.height = 0.022
	eye_mesh.radial_segments = 8
	eye_mesh.rings = 4
	for d in defs:
		var bi := WeaponFactory.find_bone_idx(_skel, String(d[1]))
		if bi < 0:
			continue
		var peg: Vector3 = d[0]
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = gilt
		eye.position = peg
		_cross_bar.add_child(eye)
		var pts := PackedVector3Array()
		var prev := PackedVector3Array()
		pts.resize(STRING_SEGS + 1)
		prev.resize(STRING_SEGS + 1)
		_puppet_strings.append({
			"key": String(d[1]),
			"peg": peg,
			"bone": bi,
			"offset": d[2] as Vector3,
			"rest_mult": float(d[3]),
			"rest_len": 1.6,
			"radius": float(d[4]),
			"snap_on_defeat": bool(d[5]),
			"snapped": false,
			"pts": pts,
			"prev": prev,
		})

	for cx in [-0.28, 0.28]:
		var cpeg := Vector3(cx, 0.040, -0.03)
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = gilt
		eye.position = cpeg
		_cross_bar.add_child(eye)
		var pts := PackedVector3Array()
		var prev := PackedVector3Array()
		pts.resize(STRING_SEGS + 1)
		prev.resize(STRING_SEGS + 1)
		_ceil_strings.append({
			"peg": cpeg,
			"top_off": Vector3(cx * 1.9, 12.0, -0.22),
			"radius": 0.0039,
			"pts": pts,
			"prev": prev,
		})

	# Single batched anisotropic braided-silk ribbon mesh for the 11 Verlet cords + 2 ceiling ropes
	var silk_shader := load("res://shaders/puppet_silk.gdshader") as Shader
	_string_mesh = ImmediateMesh.new()
	_string_mi = MeshInstance3D.new()
	_string_mi.top_level = true
	_string_mi.mesh = _string_mesh
	_string_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_string_mi.extra_cull_margin = 16.0
	var smat := ShaderMaterial.new()
	smat.shader = silk_shader
	smat.set_shader_parameter("braid_scale", 66.0)
	smat.set_shader_parameter("sheen_strength", 0.26)
	smat.set_shader_parameter("shimmer_speed", 3.2)
	smat.set_shader_parameter("height_fade_start", 6.2)
	smat.set_shader_parameter("height_fade_end", 15.2)
	smat.set_shader_parameter("blood_wick", 0.0)
	_string_mi.material_override = smat
	add_child(_string_mi)

	# Dedicated high-tension raw-silk shader mesh for the signature ultimate (悬丝天罗 · 提魂斩)
	_ult_mesh = ImmediateMesh.new()
	_ult_mi = MeshInstance3D.new()
	_ult_mi.top_level = true
	_ult_mi.mesh = _ult_mesh
	_ult_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ult_mi.extra_cull_margin = 36.0
	var umat := ShaderMaterial.new()
	umat.shader = silk_shader
	umat.set_shader_parameter("braid_scale", 48.0)
	umat.set_shader_parameter("sheen_strength", 0.38)
	umat.set_shader_parameter("shimmer_speed", 1.6)
	umat.set_shader_parameter("height_fade_start", 4.2)
	umat.set_shader_parameter("height_fade_end", 12.8)
	umat.set_shader_parameter("blood_wick", 0.48)
	_ult_mi.material_override = umat
	add_child(_ult_mi)

	# Real physically-lit 3D PBR cocoon veil curtain, bronze stakes, braided cinnabar/hemp cables & bound-puppet shroud
	_snare = MarionetteSnare.new()
	add_child(_snare)
	_bar_snap = true

func snap_random_cord(count := 1) -> void:
	var candidates: Array[Dictionary] = []
	for entry in _puppet_strings:
		var k := String(entry["key"])
		if not bool(entry["snapped"]) and k != "head" and k != "spine2":
			candidates.append(entry)
	candidates.shuffle()
	var n := mini(count, candidates.size())
	for i in n:
		candidates[i]["snapped"] = true
	if n > 0:
		_pluck_puppet_strings(Vector3(randf_range(-1.0, 1.0), 0.3, randf_range(-1.0, 1.0)), 1.65)
		_sfx.play("parry_perfect", -6.0, 0.14, 1.55)

func snap_cords_by_keys(keys: Array[String], impulse_dir := Vector3.ZERO) -> Array[Vector3]:
	var pts_out: Array[Vector3] = []
	for entry: Dictionary in _puppet_strings:
		var k := String(entry["key"])
		if (k in keys) and not bool(entry["snapped"]):
			entry["snapped"] = true
			pts_out.append(_bone_world_pos(int(entry["bone"]), entry["offset"] as Vector3))
	if not pts_out.is_empty():
		var imp := impulse_dir if impulse_dir.length_squared() > 0.01 else Vector3(randf_range(-0.8, 0.8), 0.55, randf_range(-0.8, 0.8))
		_pluck_puppet_strings(imp, 2.35)
	return pts_out

func get_head_world_pos() -> Vector3:
	if _skel == null:
		return global_position + Vector3(0.0, 2.65, 0.0)
	var hi := WeaponFactory.find_bone_idx(_skel, "head")
	if hi < 0:
		return global_position + Vector3(0.0, 2.65, 0.0)
	return _bone_world_pos(hi, Vector3(0.0, 0.16, 0.0))

func drop_crossbar(init_vel: Vector3) -> void:
	if _bar_dropped or _cross_bar == null:
		return
	_bar_dropped = true
	_bar_vel = init_vel
	_bar_rot_vel = Vector3(randf_range(2.2, 3.4), randf_range(-1.8, 1.8), randf_range(-3.6, 3.6))

func settle_crossbar_on_floor(offset_world: Vector3) -> void:
	_bar_dropped = true
	_bar_vel = Vector3.ZERO
	_bar_rot_vel = Vector3.ZERO
	_bar_pos = Vector3(global_position.x + offset_world.x, 0.085, global_position.z + offset_world.z)
	_bar_rot = Vector3(0.06, yaw + 0.52, -0.08)
	if _cross_bar != null:
		_cross_bar.global_position = _bar_pos
		_cross_bar.global_rotation = _bar_rot

func play_defeat_clip(clip_key: String, blend := 0.20, force := true, speed := 0.65) -> void:
	_pose_target_w = 0.0
	_pose_w = 0.0
	_play_clip(clip_key, blend, force, speed)

func set_defeat_anim_speed(speed: float) -> void:
	if _anim != null:
		_anim.speed_scale = speed

func shatter_puppet(forward_dir: Vector3, side_dir: Vector3) -> void:
	if _shatter.active:
		return
	if not _shatter.built:
		var wp := get_parent() as Node3D if get_parent() is Node3D else self
		_shatter.build(_skel, _skinned_mi, _saber_r, _saber_l, wp, _sfx)
	if _trail_r:
		_trail_r.emitting = false
		_trail_r.clear()
	if _trail_l:
		_trail_l.emitting = false
		_trail_l.clear()
	_shatter.trigger(_skel, _skinned_mi, forward_dir, side_dir)

func tick_shatter(raw_dt: float, arena_r: float) -> void:
	if _shatter.active:
		_shatter.tick(raw_dt, arena_r)

func is_shattered() -> bool:
	return _shatter.active

func get_shatter_part_count() -> int:
	return _shatter.get_part_count()

func enter_executed() -> void:
	clear_ult_visuals()
	hover_y = 0.0
	state = "executed"
	_pose_target_w = 0.0
	_pose_w = 0.0
	vel = Vector3.ZERO
	_pull_fade = 0.0
	_pull_profile = {}
	_play_clip("kneel", 0.10, false, 0.25)

func set_ult_grab_visual(active: bool, hero_pos: Vector3, hero_yaw := 0.0) -> void:
	_ult_grab_vis = active
	_ult_grab_target = hero_pos
	_ult_grab_yaw = hero_yaw
	if active:
		_ult_lane_mode = 0
		_ult_cage_active = false

func clear_ult_visuals() -> void:
	_ult_lane_mode = 0
	_ult_lane_t = 0.0
	_ult_cage_active = false
	_ult_cage_t = 0.0
	_ult_grab_vis = false
	ult_tethers = 0
	_ult_anchors.clear()
	if _ult_mesh:
		_ult_mesh.clear_surfaces()
	if _snare:
		_snare.hide_all()

static func _is_signature_parry_move(kind: String) -> bool:
	return kind in ["delay_cleave", "delay_cleave_m", "draw_dash", "whirl_2", "whirl_2_m", "spin", "spin_m", "leap"]

static func _is_unblockable_melee_move(kind: String) -> bool:
	return kind in ["draw_dash", "delay_cleave", "delay_cleave_m", "whirl_2", "whirl_2_m"]

func is_unblockable_move() -> bool:
	if not _move_unblockable or not (state in ["pull_cue", "attack"]):
		return false
	if attack_kind.begins_with("whirl_2"):
		return _attack_u >= 0.44
	return true

func is_signature_move() -> bool:
	if not _move_is_signature or not (state in ["pull_cue", "attack"]):
		return false
	if attack_kind.begins_with("whirl_2"):
		return _attack_u >= 0.44
	if attack_kind.begins_with("spin"):
		return _attack_u >= 0.46
	return true

static func _attack_invuln_window(kind: String) -> Vector2:
	# Normalized phase [u0, u1] where RARE blue-glint signature attacks carry iron-silk invulnerability;
	# routine flowing sword attacks stay unhindered for high-tempo Phantom Blade Zero exchanges.
	match kind:
		"delay_cleave", "delay_cleave_m", "draw_dash":
			return Vector2(0.0, 0.56)
		"spin", "spin_m":
			return Vector2(0.42, 0.78)
		"whirl_2", "whirl_2_m":
			return Vector2(0.40, 0.72)
		"leap":
			return Vector2(0.10, 0.60)
	return Vector2(-1.0, -1.0)

func is_attack_invulnerable() -> bool:
	if not _move_is_signature or _attack_invuln_broken:
		return false
	var w := _attack_invuln_window(attack_kind)
	if w.y <= w.x:
		return false
	if state == "pull_cue":
		return w.x <= 0.06
	if state == "attack":
		return _attack_u >= w.x and _attack_u <= w.y
	return false

func interrupt_signature_deflect(push_dir: Vector3) -> void:
	# Deflecting a rare blue-glint signature killer breaks the entire combo chain into a crisp punish stagger
	if state == "subdued" or state == "stunned" or state == "executed":
		return
	_capture_pose_xfade(0.20)
	_stop_blade_sweep()
	_clear_timing_glint()
	_surge_active = false
	_move_is_signature = false
	_move_unblockable = false
	_attack_invuln_broken = true
	_was_attack_invuln = false
	_punish_window = maxf(_punish_window, 1.05)
	_last_swing_outcome = "parry"
	_chain_depth = 0
	_chained_entry = false
	vel = push_dir.normalized() * 7.2
	_pluck_puppet_strings(push_dir, 1.85)
	_vfx.spawn_dust_ring(global_position, 0.72)
	state = "recover"
	state_timer = 0.0
	state_duration = 0.78 if phase2 else 0.98
	attack_cooldown = 0.38 if phase2 else 0.55
	_orbit_after_recover = true
	_pose_name = ""
	_pose_target_w = 0.0
	_play_clip("injured" if _is_wounded_limp() else "combat_idle", 0.22, false, 0.42 if _is_wounded_limp() else 0.78)

func is_invulnerable() -> bool:
	return ult_invulnerable or _ult_invuln_timer > 0.0 or (state == "snare_ult" and (step_mask & 1024) == 0) or is_attack_invulnerable()

func is_punish_window() -> bool:
	return _punish_window > 0.0 and not is_invulnerable() and state != "subdued"

func _update_attack_invuln_state() -> void:
	var active := is_attack_invulnerable()
	if active and not _was_attack_invuln:
		_was_attack_invuln = true
		if not _invuln_cue_fired:
			_invuln_cue_fired = true
			_twang_cued_strings(["head", "spine2", "leftshoulder", "rightshoulder", "lefthand", "righthand"], 0.72)
			_sfx.play("parry_guard", -11.5, 0.04, 1.38)
	elif not active and _was_attack_invuln:
		_was_attack_invuln = false
		if not _attack_invuln_broken:
			_punish_window = maxf(_punish_window, 1.05)

func grant_post_ult_invuln(dur: float) -> void:
	ult_invulnerable = false
	_ult_invuln_timer = maxf(_ult_invuln_timer, dur)

func interrupt_ult_to_stagger(dmg: float, posture_gain: float, push_dir: Vector3, cam_basis: Basis) -> void:
	# Triggered strictly when the player lands a flying perfect-dodge counter against snare_ult
	_capture_pose_xfade(0.24)
	ult_invulnerable = false
	_ult_invuln_timer = 0.0
	_attack_invuln_broken = true
	_was_attack_invuln = false
	_punish_window = maxf(_punish_window, 1.60)
	_clear_timing_glint()
	clear_ult_visuals()
	hover_y = 0.0
	_bank_roll = 0.0
	_bank_pitch = 0.0
	vel = push_dir * 4.8
	_pose_name = ""
	_pose_target_w = 0.0
	_stop_blade_sweep()
	snap_random_cord(1)
	receive_damage(dmg, posture_gain, push_dir, 2, cam_basis, true, true)
	if hp > 0.0 and state != "subdued":
		state = "stunned"
		state_timer = 0.0
		state_duration = 2.35
		attack_cooldown = 0.55
		_play_clip("kneel_enter", 0.22, true, 1.28)
		_sfx.play("posture_break", 1.8, 0.02)
		_vfx.spawn_dust_ring(global_position, 0.85)
		posture_broken.emit()

func get_tether_pull_vel(hero_pos: Vector3) -> Vector3:
	if ult_tethers <= 0:
		return Vector3.ZERO
	var anchor := _ult_cage_center if _ult_cage_active else global_position
	var to_a := Vector3(anchor.x - hero_pos.x, 0.0, anchor.z - hero_pos.z)
	var d := to_a.length()
	if d < 0.85:
		return Vector3.ZERO
	return (to_a / d) * (1.85 * float(mini(ult_tethers, 2)))

func _emit_mesh_ribbon(mesh: ImmediateMesh, pts: PackedVector3Array, half_w: float, base_col: Color, cam_pos: Vector3, fade_ends := false, uv_offset := 0.0, fade_top := false) -> void:
	var n := pts.size()
	if n < 2:
		return
	var dist_acc := uv_offset
	for k in range(n - 1):
		var p0 := pts[k]
		var p1 := pts[k + 1]
		var seg_d := p0.distance_to(p1)
		var d0 := dist_acc
		var d1 := dist_acc + seg_d
		dist_acc = d1
		var t0 := pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]
		var t1 := pts[mini(k + 2, n - 1)] - pts[k]
		var v0 := cam_pos - p0
		var v1 := cam_pos - p1
		var cam_d0 := maxf(1.2, v0.length())
		var cam_d1 := maxf(1.2, v1.length())
		# Expand feathered cylindrical quad gently at sub-pixel distances while conserving energy (zero dashed aliasing)
		var target_w := half_w * 1.65
		var eff_w0 := maxf(target_w, cam_d0 * 0.00105)
		var eff_w1 := maxf(target_w, cam_d1 * 0.00105)
		var s0 := t0.cross(v0)
		var s1 := t1.cross(v1)
		s0 = (s0.normalized() if s0.length_squared() > 1e-6 else Vector3.RIGHT) * eff_w0
		s1 = (s1.normalized() if s1.length_squared() > 1e-6 else Vector3.RIGHT) * eff_w1
		var n0 := t0.normalized() if t0.length_squared() > 1e-6 else Vector3.UP
		var n1 := t1.normalized() if t1.length_squared() > 1e-6 else Vector3.UP
		var c0 := base_col
		var c1 := base_col
		c0.a *= clampf(target_w / eff_w0, 0.24, 1.0)
		c1.a *= clampf(target_w / eff_w1, 0.24, 1.0)
		var u0 := float(k) / float(n - 1)
		var u1 := float(k + 1) / float(n - 1)
		if fade_ends:
			c0.a *= pow(sin(clampf(u0, 0.0, 1.0) * PI), 0.55)
			c1.a *= pow(sin(clampf(u1, 0.0, 1.0) * PI), 0.55)
		if fade_top:
			c0.a *= pow(1.0 - u0, 1.45)
			c1.a *= pow(1.0 - u1, 1.45)
		mesh.surface_set_normal(n0)
		mesh.surface_set_color(c0)
		mesh.surface_set_uv(Vector2(0.0, d0))
		mesh.surface_add_vertex(p0 - s0)
		mesh.surface_set_uv(Vector2(1.0, d0))
		mesh.surface_add_vertex(p0 + s0)
		mesh.surface_set_normal(n1)
		mesh.surface_set_color(c1)
		mesh.surface_set_uv(Vector2(1.0, d1))
		mesh.surface_add_vertex(p1 + s1)
		mesh.surface_set_normal(n0)
		mesh.surface_set_color(c0)
		mesh.surface_set_uv(Vector2(0.0, d0))
		mesh.surface_add_vertex(p0 - s0)
		mesh.surface_set_normal(n1)
		mesh.surface_set_color(c1)
		mesh.surface_set_uv(Vector2(1.0, d1))
		mesh.surface_add_vertex(p1 + s1)
		mesh.surface_set_uv(Vector2(0.0, d1))
		mesh.surface_add_vertex(p1 - s1)

func _draw_vibrating_strand(p0: Vector3, p1: Vector3, half_w: float, col: Color, vib_amp: float, phase: float, cam_pos: Vector3, segs := 6, fade_ends := false) -> void:
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	var axis := p1 - p0
	var side := axis.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	for k in range(segs + 1):
		var u := float(k) / float(segs)
		var env := sin(u * PI)
		var off := side * (sin(_clock * 14.0 + u * 6.5 + phase) * vib_amp * env)
		pts[k] = p0.lerp(p1, u) + off
	_emit_mesh_ribbon(_ult_mesh, pts, half_w, col, cam_pos, fade_ends, phase * 0.73, false)

func _draw_helix_wrap(p0: Vector3, p1: Vector3, orbit_r: float, turns: float, half_w: float, col: Color, phase: float, cam_pos: Vector3, segs := 18) -> void:
	var pts := PackedVector3Array()
	pts.resize(segs + 1)
	var axis := p1 - p0
	var fwd := axis.normalized() if axis.length_squared() > 1e-6 else Vector3.FORWARD
	var u_ax := fwd.cross(Vector3.UP)
	if u_ax.length_squared() < 0.001:
		u_ax = fwd.cross(Vector3.RIGHT)
	u_ax = u_ax.normalized()
	var v_ax := fwd.cross(u_ax).normalized()
	for k in range(segs + 1):
		var u := float(k) / float(segs)
		var env := sin(u * PI)
		var ang := u * turns * TAU + phase
		pts[k] = p0.lerp(p1, u) + (u_ax * cos(ang) + v_ax * sin(ang)) * (orbit_r * env)
	_emit_mesh_ribbon(_ult_mesh, pts, half_w, col, cam_pos, true, phase, false)

func _draw_ult_silks(raw_dt := 0.016) -> void:
	var dt := clampf(raw_dt, 0.001, 0.05)
	if _snare:
		_snare.update_lane(_ult_lane_mode, _ult_lane_a, _ult_lane_b, _ult_lane_t)
		_snare.update_cage(_ult_cage_active, _ult_cage_center, _ult_cage_r, _ult_cage_t, dt)
		_snare.update_grab(_ult_grab_vis, _ult_grab_target, _ult_grab_yaw, dt)
	if _ult_mesh == null or not is_inside_tree():
		return
	var active := (not _ult_anchors.is_empty()) or _ult_lane_mode > 0 or _ult_cage_active or _ult_grab_vis or ult_tethers > 0
	if not active:
		if _ult_mesh.get_surface_count() > 0:
			_ult_mesh.clear_surfaces()
		return
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else (global_position + Vector3(0.0, 3.0, 9.0))
	_ult_mesh.clear_surfaces()
	_ult_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	var ult_fade := clampf(state_timer / 0.36, 0.0, 1.0) if state == "snare_ult" else 1.0
	var silk_dim := Color(0.46, 0.39, 0.30, 0.38 * ult_fade)
	var silk_mid := Color(0.64, 0.56, 0.44, 0.72 * ult_fade)
	var silk_taut := Color(0.80, 0.71, 0.57, 0.88 * ult_fade)

	# 1. Six faint weathered perimeter anchor filaments drawn up into the dark hall dome
	for i in _ult_anchors.size():
		var gp := _ult_anchors[i]
		var top := Vector3(gp.x * 0.72, 14.5, gp.z * 0.72)
		_draw_vibrating_strand(gp, top, 0.0038, silk_dim, 0.005, float(i) * 1.3, cam_pos, 5, false)

	# 2. Twisted braided diagonal zip-wire slash lane (悬丝轨) + soft-feathered stone floor sightlines
	if _ult_lane_mode > 0:
		var u := clampf(_ult_lane_t, 0.0, 1.0)
		var hot := _ult_lane_mode == 2
		var dir := (_ult_lane_b - _ult_lane_a).normalized()
		var side := Vector3(-dir.z, 0.0, dir.x)
		var lane_in := u * u * (3.0 - 2.0 * u)
		var alpha := 0.88 if hot else lerpf(0.0, 0.80, lane_in)
		var core_col := silk_mid.lerp(silk_taut, 1.0 if hot else u)
		core_col.a = alpha
		var sub_col := Color(0.56, 0.48, 0.37, alpha * 0.62)
		var vib := 0.002 if hot else lerpf(0.009, 0.003, u)
		var pa_c := _ult_lane_a + Vector3(0.0, 1.48, 0.0)
		var pb_c := _ult_lane_b + Vector3(0.0, 0.44, 0.0)
		# Primary braided suspension wire + twin spiraling silk satellite threads tightening around it
		_draw_vibrating_strand(pa_c, pb_c, 0.0088 if hot else 0.0068, core_col, vib, 0.4, cam_pos, 10, false)
		var helix_r := 0.055 if hot else lerpf(0.28, 0.065, u)
		_draw_helix_wrap(pa_c, pb_c, helix_r, 3.2, 0.0038, sub_col, _clock * 4.5, cam_pos, 22)
		_draw_helix_wrap(pa_c, pb_c, helix_r * 1.35, -2.4, 0.0028, Color(0.50, 0.43, 0.34, alpha * 0.50), -_clock * 3.8 + 1.9, cam_pos, 20)
		# Upper rafter tie-offs anchoring the start & tail cleanly out of darkness
		for k in [-1, 0, 1]:
			var off := side * (float(k) * 0.22)
			_draw_vibrating_strand(pa_c + off * 0.35, pa_c + off * 3.2 - dir * 2.5 + Vector3(0.0, 11.8, 0.0), 0.0036 if k == 0 else 0.0024, Color(0.52, 0.45, 0.36, alpha * 0.56), vib * 0.6, float(k) * 1.7, cam_pos, 5, false)
		# Delicate frayed silk floor guide strands faded softly at ends (readable lane width, never flat laser bars)
		for sgn: float in [-1.0, 0.0, 1.0]:
			var is_mid := sgn == 0.0
			var w := 0.0085 if is_mid else 0.0040
			var g_col := Color(0.72, 0.63, 0.50, alpha * (0.68 if is_mid else 0.36))
			var goff: Vector3 = side * (sgn * 1.95)
			_draw_vibrating_strand(_ult_lane_a + goff + Vector3(0.0, 0.045, 0.0), _ult_lane_b + goff + Vector3(0.0, 0.045, 0.0), w, g_col, 0.008, sgn * 2.3, cam_pos, 12, true)
			if is_mid:
				_draw_helix_wrap(_ult_lane_a + Vector3(0.0, 0.055, 0.0), _ult_lane_b + Vector3(0.0, 0.055, 0.0), 0.09, 4.0, 0.0026, Color(0.58, 0.50, 0.39, alpha * 0.42), 0.8, cam_pos, 20)

	# 3. Delicate whisper-fine fluttering raw-silk overlay threads accentuating the solid 3D PBR MarionetteSnare curtain & braided cables
	if _ult_cage_active:
		var cu := clampf(_ult_cage_t, 0.0, 1.0)
		var col_fine := Color(0.58, 0.50, 0.40, lerpf(0.18, 0.44, cu))
		var vib := lerpf(0.030, 0.006, cu)
		for i in 8:
			var fi := float(i)
			var a := (fi / 8.0) * TAU + cu * 0.24 + 0.36
			var base := _ult_cage_center + Vector3(cos(a) * (_ult_cage_r * 0.96), 0.12, sin(a) * (_ult_cage_r * 0.96))
			var top := _ult_cage_center + Vector3(cos(a - 0.34) * (_ult_cage_r * 0.52), 13.0, sin(a - 0.34) * (_ult_cage_r * 0.52))
			_draw_vibrating_strand(base, top, 0.0024, col_fine, vib, fi * 1.1, cam_pos, 6, false)

	# 4. Persistent braided binding silk tethers (缚魂丝) latched onto player from un-dodged zip-slashes
	if ult_tethers > 0 and not _ult_grab_vis:
		var bar_xf := _cross_bar.global_transform
		var count := mini(ult_tethers * 2, 4)
		for i in count:
			var sgn := -1.0 if i % 2 == 0 else 1.0
			var peg := bar_xf * Vector3(sgn * 0.46, -0.04, 0.25)
			var dst := _ult_hero_pos + Vector3(sgn * 0.24, 1.15 + float(i / 2) * 0.28, 0.0)
			var pts := PackedVector3Array()
			pts.resize(10)
			for k in 10:
				var u := float(k) / 9.0
				var sag := -sin(u * PI) * 0.28
				var sway := sin(_clock * 14.0 + u * 6.0 + float(i)) * 0.025 * sin(u * PI)
				pts[k] = peg.lerp(dst, u) + Vector3(sway, sag, sway * 0.6)
			_emit_mesh_ribbon(_ult_mesh, pts, 0.0038, Color(0.68, 0.60, 0.48, 0.74), cam_pos, false, float(i) * 2.2, false)

	# 5. Subtle fine quivering secondary stray filaments alongside the volumetric PBR bound-puppet shroud & ropes
	if _ult_grab_vis:
		for i in 6:
			var ang := (float(i) / 6.0) * TAU + 0.42
			var p_dst := _ult_grab_target + Vector3(cos(ang) * 0.32, 0.95 + fmod(float(i) * 0.17, 0.52), sin(ang) * 0.25)
			var p_top := _ult_grab_target + Vector3(cos(ang) * 2.05, 13.0, sin(ang) * 2.05)
			_draw_vibrating_strand(p_dst, p_top, 0.0022, Color(0.66, 0.58, 0.46, 0.48), 0.009, float(i) * 1.3, cam_pos, 5, false)

	_ult_mesh.surface_end()

func _bone_world_pos(bi: int, local_off := Vector3.ZERO) -> Vector3:
	if _skel == null or bi < 0:
		return global_position + Vector3(0.0, TARGET_HEIGHT * 0.7, 0.0)
	var gpose := _skel.get_bone_global_pose(bi)
	return _skel.global_transform * (gpose * local_off)

func _pluck_puppet_strings(dir: Vector3, strength: float) -> void:
	var side := Vector3(dir.z, 0.0, -dir.x)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	for entry in _puppet_strings:
		var prev: PackedVector3Array = entry["prev"]
		var n := prev.size()
		var jitter := randf_range(-0.6, 0.6)
		var imp := (dir.normalized() * 0.65 + side * jitter) * strength * 0.032
		for k in range(1, n - 1):
			var w := sin(PI * float(k) / float(n - 1))
			prev[k] -= imp * w
		entry["prev"] = prev
	_bar_vel += dir.normalized() * strength * 1.4
	_bar_rot_vel += Vector3(randf_range(-1.1, 1.1), randf_range(-1.4, 1.4), randf_range(-1.2, 1.2)) * strength

func _tick_puppet_rig(raw_dt: float) -> void:
	if _cross_bar == null or _skel == null or _string_mesh == null or not is_inside_tree():
		return
	var dt := clampf(raw_dt, 0.001, 0.036)
	var p_head := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "head"), Vector3(0.0, 0.14, 0.0))
	var p_spine := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "spine2"), Vector3(0.0, 0.06, 0.0))
	var p_sh_l := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "leftshoulder"))
	var p_sh_r := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "rightshoulder"))
	var p_hn_l := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "lefthand"))
	var p_hn_r := _bone_world_pos(WeaponFactory.find_bone_idx(_skel, "righthand"))

	var clear_h := 1.32 if state == "stunned" else (1.46 if state == "subdued" else 1.64)
	var hand_peak := maxf(p_hn_l.y, p_hn_r.y)
	var target_pos := Vector3(
		lerpf(p_spine.x, p_head.x, 0.58),
		maxf(p_head.y + clear_h, hand_peak + 0.96),
		lerpf(p_spine.z, p_head.z, 0.58)
	)
	var sh_vec := (p_sh_l - p_sh_r) * _side_sign
	var sh_yaw := yaw
	if sh_vec.x * sh_vec.x + sh_vec.z * sh_vec.z > 0.01:
		sh_yaw = atan2(-sh_vec.z, sh_vec.x)
	var target_yaw := lerp_angle(yaw, sh_yaw, 0.62)
	var target_roll := clampf(((p_hn_l.y - p_hn_r.y) * 0.36 + (p_sh_l.y - p_sh_r.y) * 0.28) * _side_sign, -0.46, 0.46)
	var hand_rel := (p_hn_l.y + p_hn_r.y) * 0.5 - p_spine.y
	var head_lean := (p_head.y - p_spine.y) - 0.62
	var target_pitch := clampf(-hand_rel * 0.30 - head_lean * 0.42 + (0.24 if state in ["stunned", "subdued"] else 0.0), -0.38, 0.42)
	if state == "attack":
		target_roll += sin(_clock * 11.5) * 0.055
		target_pitch += cos(_clock * 9.2) * 0.04

	# "Pull string BEFORE limb moves" telegraph: puppeteer sharply yanks the matching wing of the crossbar ahead of windup
	var pull_w := 0.0
	if state == "pull_cue":
		var pu := clampf(state_timer / maxf(0.01, _pull_dur), 0.0, 1.0)
		pull_w = 1.0 - pow(1.0 - pu, 3.0)
	elif _pull_fade > 0.0:
		_pull_fade = maxf(0.0, _pull_fade - dt / 0.15)
		pull_w = _pull_fade * _pull_fade
	if pull_w > 0.001 and not _pull_profile.is_empty():
		target_pos.y += float(_pull_profile.get("lift", 0.0)) * pull_w
		target_roll = clampf(target_roll + float(_pull_profile.get("roll", 0.0)) * _side_sign * pull_w, -0.76, 0.76)
		target_pitch = clampf(target_pitch + float(_pull_profile.get("pitch", 0.0)) * pull_w, -0.68, 0.56)
		target_yaw += float(_pull_profile.get("yaw_kick", 0.0)) * pull_w
	var target_rot := Vector3(target_pitch, target_yaw, target_roll)

	if _bar_dropped:
		if _bar_pos.y > 0.085 or _bar_vel.y > 0.05:
			_bar_vel.y -= 17.5 * dt
			_bar_vel.x *= exp(-1.4 * dt)
			_bar_vel.z *= exp(-1.4 * dt)
			_bar_pos += _bar_vel * dt
			_bar_rot += _bar_rot_vel * dt
			if _bar_pos.y <= 0.085:
				_bar_pos.y = 0.085
				if absf(_bar_vel.y) > 1.35:
					_bar_vel.y = absf(_bar_vel.y) * 0.24
					_bar_vel.x *= 0.45
					_bar_vel.z *= 0.45
					_bar_rot_vel *= 0.38
					_sfx.play("boss_step", -1.5, 0.08, 1.25)
				else:
					_bar_vel = Vector3.ZERO
					_bar_rot_vel = Vector3.ZERO
					_bar_rot.x = lerpf(_bar_rot.x, 0.04, 0.65)
					_bar_rot.z = lerpf(_bar_rot.z, -0.05, 0.65)
		_cross_bar.global_position = _bar_pos
		_cross_bar.global_rotation = _bar_rot
	elif _bar_snap or _bar_pos.distance_to(target_pos) > 3.6:
		_bar_pos = target_pos
		_bar_vel = Vector3.ZERO
		_bar_rot = target_rot
		_bar_rot_vel = Vector3.ZERO
		_cross_bar.global_position = _bar_pos
		_cross_bar.global_rotation = _bar_rot
		var xf0 := _cross_bar.global_transform
		for entry in _puppet_strings:
			var a := xf0 * (entry["peg"] as Vector3)
			var b := _bone_world_pos(int(entry["bone"]), entry["offset"] as Vector3)
			entry["rest_len"] = maxf(0.45, a.distance_to(b) * float(entry["rest_mult"]))
			var pts: PackedVector3Array = entry["pts"]
			var prev: PackedVector3Array = entry["prev"]
			for k in range(STRING_SEGS + 1):
				var p := a.lerp(b, float(k) / float(STRING_SEGS))
				pts[k] = p
				prev[k] = p
			entry["pts"] = pts
			entry["prev"] = prev
		for ce in _ceil_strings:
			var ca := xf0 * (ce["peg"] as Vector3)
			var cb := _bar_pos + (ce["top_off"] as Vector3)
			var pts: PackedVector3Array = ce["pts"]
			var prev: PackedVector3Array = ce["prev"]
			for k in range(STRING_SEGS + 1):
				var p := ca.lerp(cb, float(k) / float(STRING_SEGS))
				pts[k] = p
				prev[k] = p
			ce["pts"] = pts
			ce["prev"] = prev
		_bar_snap = false
	else:
		# Damped second-order spring gives heavy lacquer crossbar inertia, snapping crisply during pre-attack yank cues
		var cue_active := state == "pull_cue"
		var k_pos := 132.0 if cue_active else (36.0 if state == "attack" else 22.0)
		var d_pos := 14.5 if cue_active else 8.8
		_bar_vel += ((target_pos - _bar_pos) * k_pos - _bar_vel * d_pos) * dt
		_bar_pos += _bar_vel * dt

		var k_rot := 124.0 if cue_active else (34.0 if state == "attack" else 19.0)
		var d_rot := 13.8 if cue_active else 8.0
		var err := Vector3(
			angle_difference(_bar_rot.x, target_rot.x),
			angle_difference(_bar_rot.y, target_rot.y),
			angle_difference(_bar_rot.z, target_rot.z)
		)
		_bar_rot_vel += (err * k_rot - _bar_rot_vel * d_rot) * dt
		_bar_rot += _bar_rot_vel * dt
		_cross_bar.global_position = _bar_pos
		_cross_bar.global_rotation = _bar_rot

	var bar_xf := _cross_bar.global_transform
	var grav := Vector3(0.0, -16.5, 0.0) * (dt * dt)
	var damp := 0.945

	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam else (_bar_pos + Vector3(0.0, 0.0, 8.0))
	_string_mesh.clear_surfaces()
	_string_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Solve & draw bone-anchored Verlet marionette strings
	var cued_keys: Array = _pull_profile.get("keys", []) if pull_w > 0.12 else []
	for entry in _puppet_strings:
		var a := bar_xf * (entry["peg"] as Vector3)
		var b := _bone_world_pos(int(entry["bone"]), entry["offset"] as Vector3)
		var snapped: bool = bool(entry["snapped"])
		var is_cued := (not snapped) and (String(entry["key"]) in cued_keys)
		var rest_len: float = float(entry["rest_len"])
		if is_cued:
			rest_len = minf(rest_len, a.distance_to(b) * lerpf(1.0, 0.96, pull_w))
		var seg_len := rest_len / float(STRING_SEGS)
		var pts: PackedVector3Array = entry["pts"]
		var prev: PackedVector3Array = entry["prev"]
		var end_idx := STRING_SEGS + 1 if snapped else STRING_SEGS
		for k in range(1, end_idx):
			var cur := pts[k]
			var v := (cur - prev[k]) * damp
			prev[k] = cur
			var nxt := cur + v + grav
			if nxt.y < 0.016:
				nxt.y = 0.016
			pts[k] = nxt
		for _it in range(6):
			pts[0] = a
			if not snapped:
				pts[STRING_SEGS] = b
			for k in range(STRING_SEGS):
				var p0 := pts[k]
				var p1 := pts[k + 1]
				var diff := p1 - p0
				var dist := diff.length()
				if dist < 0.0001:
					continue
				var delta_l := (dist - seg_len) / dist
				var pin0 := (k == 0)
				var pin1 := (not snapped and k + 1 == STRING_SEGS)
				if pin0 and not pin1:
					pts[k + 1] = p1 - diff * delta_l
				elif pin1 and not pin0:
					pts[k] = p0 + diff * delta_l
				elif not pin0 and not pin1:
					var corr := diff * (delta_l * 0.5)
					pts[k] = p0 + corr
					pts[k + 1] = p1 - corr
		pts[0] = a
		if not snapped:
			pts[STRING_SEGS] = b
		entry["pts"] = pts
		entry["prev"] = prev
		var tension := 0.0 if snapped else clampf((a.distance_to(b) / maxf(0.1, rest_len) - 0.90) / 0.10, 0.0, 1.0)
		var col := Color(0.22, 0.18, 0.13, 0.34).lerp(Color(0.46, 0.39, 0.30, 0.60), tension)
		var rad := float(entry["radius"])
		if is_cued:
			col = col.lerp(Color(0.76, 0.69, 0.56, 0.86), pull_w)
			rad *= lerpf(1.0, 1.32, pull_w)
		if not snapped and (_invuln_vis > 0.02 or _t_glint_dur > 0.0):
			var glint_w := clampf(sin(clampf(_t_glint_t / maxf(0.01, _t_glint_dur), 0.0, 1.0) * PI) * 1.45, 0.0, 1.0) if _t_glint_dur > 0.0 else 0.0
			var cord_tint := Color(1.0, 0.24, 0.16, 0.98) if _t_glint_peril else Color(0.32, 0.90, 1.0, 0.98)
			var base_inv := Color(0.36, 0.88, 1.0, 0.96) if _move_is_signature else Color(0.88, 0.92, 0.98, 0.94)
			var mix_col := base_inv.lerp(cord_tint, glint_w)
			var w_eff := maxf(_invuln_vis * 0.92, glint_w)
			col = col.lerp(mix_col, w_eff)
			rad *= lerpf(1.0, 1.52, w_eff)
		_emit_cord_ribbon(pts, rad, col, cam_pos, false)

	# 2. Solve & draw upper ceiling suspension ropes disappearing into the dark hall rafters (hidden once crossbar drops)
	if not _bar_dropped:
		for ce in _ceil_strings:
			var a := bar_xf * (ce["peg"] as Vector3)
			var b := _bar_pos + (ce["top_off"] as Vector3) - _bar_vel * 0.22
			var seg_len := (a.distance_to(b) * 1.003) / float(STRING_SEGS)
			var pts: PackedVector3Array = ce["pts"]
			var prev: PackedVector3Array = ce["prev"]
			for k in range(1, STRING_SEGS):
				var cur := pts[k]
				var v := (cur - prev[k]) * 0.92
				prev[k] = cur
				pts[k] = cur + v + grav * 0.45
			for _it in range(4):
				pts[0] = a
				pts[STRING_SEGS] = b
				for k in range(STRING_SEGS):
					var diff := pts[k + 1] - pts[k]
					var dist := diff.length()
					if dist < 0.0001:
						continue
					var corr := diff * ((dist - seg_len) / dist)
					if k == 0:
						pts[k + 1] -= corr
					elif k + 1 == STRING_SEGS:
						pts[k] += corr
					else:
						pts[k] += corr * 0.5
						pts[k + 1] -= corr * 0.5
			pts[0] = a
			pts[STRING_SEGS] = b
			ce["pts"] = pts
			ce["prev"] = prev
			_emit_cord_ribbon(pts, float(ce["radius"]), Color(0.24, 0.19, 0.14, 0.42), cam_pos, true)

	_string_mesh.surface_end()

func _emit_cord_ribbon(pts: PackedVector3Array, half_w: float, base_col: Color, cam_pos: Vector3, fade_top: bool) -> void:
	_emit_mesh_ribbon(_string_mesh, pts, half_w, base_col, cam_pos, false, 0.0, fade_top)

func _collect_nodes(node: Node) -> void:
	if node is Skeleton3D and _skel == null:
		_skel = node
	elif node is AnimationPlayer and _anim == null:
		_anim = node
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.extra_cull_margin = 4.0
		mi.material_overlay = _flash_mat
		var m := mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_collect_nodes(c)

func _find_raw_anim(prefix_lower: String) -> Animation:
	if _anim == null:
		return null
	for raw in _anim.get_animation_list():
		var base := raw.to_lower().get_slice("/", 1) if "/" in raw else raw.to_lower()
		if base == prefix_lower or base.begins_with(prefix_lower):
			return _anim.get_animation(raw)
	return null

func _make_loop_seamless(an: Animation) -> Animation:
	# Distribute residual start-to-end loop mismatch smoothly across LOOP_LINEAR tracks so stride wraps with 0.00 deg pop
	if an == null or an.length <= 0.02:
		return an
	var dur := an.length
	for ti in an.get_track_count():
		var kc := an.track_get_key_count(ti)
		if kc < 2:
			continue
		var tt := an.track_get_type(ti)
		if tt == Animation.TYPE_ROTATION_3D:
			var q0 := an.rotation_track_interpolate(ti, 0.0).normalized()
			var q1 := an.rotation_track_interpolate(ti, dur).normalized()
			if q0.dot(q1) < 0.0:
				q1 = -q1
			var err := (q1.inverse() * q0).normalized()
			var prev_q := Quaternion.IDENTITY
			for ki in kc:
				var u := clampf(an.track_get_key_time(ti, ki) / dur, 0.0, 1.0)
				var q := (an.track_get_key_value(ti, ki) as Quaternion).normalized()
				var corr := Quaternion.IDENTITY.slerp(err, u * u * (3.0 - 2.0 * u))
				var out_q := (q * corr).normalized()
				if ki > 0 and prev_q.dot(out_q) < 0.0:
					out_q = -out_q
				prev_q = out_q
				an.track_set_key_value(ti, ki, out_q)
		elif tt == Animation.TYPE_POSITION_3D:
			var p0 := an.position_track_interpolate(ti, 0.0)
			var p1 := an.position_track_interpolate(ti, dur)
			var dp := p0 - p1
			for ki in kc:
				var u := clampf(an.track_get_key_time(ti, ki) / dur, 0.0, 1.0)
				var p := an.track_get_key_value(ti, ki) as Vector3
				an.track_set_key_value(ti, ki, p + dp * (u * u * (3.0 - 2.0 * u)))
	return an

func _normalize_clip_hip_y(an: Animation, y_start: float, y_end: float) -> Animation:
	if an == null:
		return an
	var dur := maxf(0.001, an.length)
	for ti in an.get_track_count():
		if an.track_get_type(ti) != Animation.TYPE_POSITION_3D:
			continue
		var sub := String(an.track_get_path(ti).get_concatenated_subnames()).to_lower()
		if "hips" not in sub:
			continue
		for ki in an.track_get_key_count(ti):
			var kt := an.track_get_key_time(ti, ki)
			var u := _smooth01(kt / dur)
			var p: Vector3 = an.track_get_key_value(ti, ki)
			p.y = lerpf(y_start, y_end, u)
			an.track_set_key_value(ti, ki, p)
	return an

static func _resample_smooth_clip(src: Animation, hz: float, dur_out: float, cosine_cycle: bool) -> Animation:
	# Dense 60 Hz quaternion/position resampling eliminates sparse linear-keyframe stutter & sharp ping-pong turnaround snaps
	var dst := Animation.new()
	dst.length = maxf(0.10, dur_out)
	dst.step = 1.0 / hz
	dst.loop_mode = Animation.LOOP_LINEAR if cosine_cycle else Animation.LOOP_NONE
	var steps := maxi(4, int(roundf(dur_out * hz)))
	var slen := maxf(0.01, src.length)
	for ti in src.get_track_count():
		var ttype := src.track_get_type(ti)
		if ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_POSITION_3D:
			continue
		var nt := dst.add_track(ttype)
		dst.track_set_path(nt, src.track_get_path(ti))
		dst.track_set_interpolation_type(nt, Animation.INTERPOLATION_LINEAR)
		var prev_q := Quaternion.IDENTITY
		var has_q := false
		for k in steps + 1:
			var frac := float(k) / float(steps)
			var u := (0.5 - 0.5 * cos(frac * TAU)) if cosine_cycle else (frac * frac * (3.0 - 2.0 * frac))
			var st := clampf(u * slen, 0.0, slen)
			var dt_k := frac * dur_out
			if ttype == Animation.TYPE_ROTATION_3D:
				var q := src.rotation_track_interpolate(ti, st).normalized()
				if has_q and q.dot(prev_q) < 0.0:
					q = -q
				prev_q = q
				has_q = true
				dst.rotation_track_insert_key(nt, dt_k, q)
			else:
				dst.position_track_insert_key(nt, dt_k, src.position_track_interpolate(ti, st))
	return dst

func _build_sliced_library() -> void:
	if _anim == null:
		return
	var t_start := Time.get_ticks_usec()
	var lib := AnimationLibrary.new()
	var c_inj := _find_raw_anim("injured_walk")
	var c_sty := _find_raw_anim("stylish_walk")
	var c_run := _find_raw_anim("running")
	var c_walk := _find_raw_anim("walking")
	var c_atk := _find_raw_anim("attack")
	var c_cmb := _find_raw_anim("double_combo_attack")
	var c_jmp := _find_raw_anim("basic_jump")
	var c_spn := _find_raw_anim("double_blade_spin")
	var fallback := c_inj if c_inj else (c_walk if c_walk else c_atk)
	if fallback == null:
		return

	var a_src := c_atk if c_atk else fallback
	var c_src := c_cmb if c_cmb else fallback
	var s_src := c_spn if c_spn else fallback
	var j_src := c_jmp if c_jmp else fallback

	var cleave_r := WeaponFactory.slice_animation(a_src, 0.071, 0.700, Animation.LOOP_NONE)
	var combo_r := WeaponFactory.slice_animation(c_src, 0.024, 0.780, Animation.LOOP_NONE)
	var spin_r := WeaponFactory.slice_animation(s_src, 0.006, 0.392, Animation.LOOP_NONE)

	var cleave_l := WeaponFactory.mirror_animation(cleave_r, _skel, 30.0)
	var combo_l := WeaponFactory.mirror_animation(combo_r, _skel, 30.0)
	var spin_l := WeaponFactory.mirror_animation(spin_r, _skel, 30.0)
	var ult_ascend := _normalize_clip_hip_y(WeaponFactory.slice_animation(j_src, 0.299, 0.306, Animation.LOOP_PINGPONG), 0.70, 0.70)
	var ult_glide_r := _normalize_clip_hip_y(WeaponFactory.slice_animation(j_src, 0.306, 0.313, Animation.LOOP_PINGPONG), 0.68, 0.68)
	var ult_glide_l := _normalize_clip_hip_y(WeaponFactory.mirror_animation(ult_glide_r, _skel, 30.0), 0.68, 0.68)
	ult_glide_l.loop_mode = Animation.LOOP_PINGPONG
	var ult_hover := _normalize_clip_hip_y(WeaponFactory.slice_animation(j_src, 0.298, 0.304, Animation.LOOP_PINGPONG), 0.70, 0.70)
	var ult_drop := _normalize_clip_hip_y(WeaponFactory.slice_animation(j_src, 0.382, 0.404, Animation.LOOP_NONE), 0.68, 0.75)
	var combat_idle := WeaponFactory.slice_animation(j_src, 0.720, 0.980, Animation.LOOP_PINGPONG)

	var clips := {
		"combat_idle": combat_idle,
		"injured": _make_loop_seamless(WeaponFactory.slice_animation(c_inj if c_inj else fallback, 0.0, 1.0, Animation.LOOP_LINEAR)),
		"walk": _make_loop_seamless(WeaponFactory.slice_animation(c_walk if c_walk else fallback, 0.0, 1.0, Animation.LOOP_LINEAR)),
		"opera_walk": _make_loop_seamless(WeaponFactory.slice_animation(c_sty if c_sty else fallback, 0.0, 1.0, Animation.LOOP_LINEAR)),
		"run": _make_loop_seamless(WeaponFactory.slice_animation(c_run if c_run else fallback, 0.0, 1.0, Animation.LOOP_LINEAR)),
		"kneel_enter": _resample_smooth_clip(WeaponFactory.slice_animation(s_src, 0.258, 0.390, Animation.LOOP_NONE), 60.0, 0.72, false),
		"kneel": _resample_smooth_clip(WeaponFactory.slice_animation(s_src, 0.382, 0.692, Animation.LOOP_NONE), 60.0, 2.20, true),
		"cleave": cleave_r,
		"cleave_m": cleave_l,
		"combo": combo_r,
		"combo_m": combo_l,
		# Slices centered tightly around measured peak blade-velocity strike frames (eliminates late hits & dead tails)
		"slash_a": WeaponFactory.slice_animation(combo_r, 0.000, 0.425, Animation.LOOP_NONE),
		"slash_a_m": WeaponFactory.slice_animation(combo_l, 0.000, 0.425, Animation.LOOP_NONE),
		"slash_b": WeaponFactory.slice_animation(combo_r, 0.340, 0.700, Animation.LOOP_NONE),
		"slash_b_m": WeaponFactory.slice_animation(combo_l, 0.340, 0.700, Animation.LOOP_NONE),
		"spin": spin_r,
		"spin_m": spin_l,
		"whirl_1": WeaponFactory.slice_animation(spin_r, 0.000, 0.310, Animation.LOOP_NONE),
		"whirl_1_m": WeaponFactory.slice_animation(spin_l, 0.000, 0.310, Animation.LOOP_NONE),
		"whirl_2": WeaponFactory.slice_animation(spin_r, 0.420, 0.880, Animation.LOOP_NONE),
		"whirl_2_m": WeaponFactory.slice_animation(spin_l, 0.420, 0.880, Animation.LOOP_NONE),
		"fireball": WeaponFactory.slice_animation(a_src, 0.095, 0.680, Animation.LOOP_NONE),
		"leap": WeaponFactory.slice_animation(j_src, 0.221, 0.580, Animation.LOOP_NONE),
		"meteor": WeaponFactory.slice_animation(j_src, 0.221, 0.550, Animation.LOOP_NONE),
		"ult_jump": WeaponFactory.slice_animation(j_src, 0.218, 0.296, Animation.LOOP_NONE),
		"ult_ascend": ult_ascend,
		"ult_glide": ult_glide_r,
		"ult_glide_m": ult_glide_l,
		"ult_hover": ult_hover,
		"ult_drop": ult_drop,
		"ult_land": WeaponFactory.slice_animation(j_src, 0.404, 0.640, Animation.LOOP_NONE),
	}
	for k in clips:
		var an: Animation = clips[k]
		lib.add_animation(k, an)
		_clip_lens[k] = an.length
	if _anim.has_animation_library(LIB_NAME):
		_anim.remove_animation_library(LIB_NAME)
	_anim.add_animation_library(LIB_NAME, lib)
	var ms := float(Time.get_ticks_usec() - t_start) / 1000.0
	print("BOSS_MOCAP_LIB clips=%d mirror_build_ms=%.1f" % [clips.size(), ms])

func _play_clip(key: String, blend := 0.28, force := false, speed := 1.0) -> void:
	if _anim == null:
		return
	var full := "%s/%s" % [LIB_NAME, key]
	if not _anim.has_animation(full):
		return
	var same := _active_clip == key
	if same and not force:
		_anim.speed_scale = speed
		return
	# Hand off every discrete clip transition through shortest-arc C1 spring inertialization (zero antipodal hip flips)
	if blend > 0.01 and _in_valid:
		_capture_pose_xfade(blend)
	elif blend <= 0.01:
		_in_valid = false
		_in_pending = false
	_anim.play(full, 0.0, speed)
	if force or not same:
		_anim.seek(0.0, false)
	_active_clip = key

func reset_state(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	vel = Vector3.ZERO
	yaw = 0.0
	rotation.y = yaw
	hp = MAX_HP
	posture = 0.0
	phase2 = false
	state = "idle"
	defeat_cg_mode = false
	_bar_dropped = false
	_bar_snap = true
	_shatter.reset(_skinned_mi)
	state_timer = 0.0
	attack_cooldown = 1.25
	last_attack = ""
	_recent_attacks.clear()
	_chain_depth = 0
	_chained_entry = false
	_slash_side = 1.0
	_delay_jitter = 0.0
	_delay_extended = false
	_attack_clip = "cleave"
	_bank_roll = 0.0
	_bank_pitch = 0.0
	_yaw_vel = 0.0
	_surge_active = false
	_surge_start_vel = Vector3.ZERO
	_surge_target_vel = Vector3.ZERO
	_surge_t = 0.0
	_swing_connected = false
	_last_swing_outcome = ""
	_leap_target = Vector3.ZERO
	_hero_prev_pos = Vector3.ZERO
	_hero_prev_valid = false
	_hero_vel_sm = Vector3.ZERO
	_hero_action = "idle"
	_hero_prev_action = "idle"
	_hero_action_timer = 0.0
	_hero_action_dur = 0.35
	_hero_yaw = PI
	_hero_dodge_dir = Vector3.FORWARD
	_hero_dodge_recent = 0.0
	_hero_dodge_spam = 0.0
	_hero_guard_time = 0.0
	_hero_pressure = 0.0
	_read_cd = 0.45
	_pending_read = ""
	_read_delay = 0.0
	_read_expire = 0.0
	_trail_hand_mask = 3
	_stop_blade_sweep()
	step_mask = 0
	strafe_sign = 1.0
	hit_flash = 0.0
	recoil_timer = 0.0
	_trail_active_timer = 0.0
	if _trail_r:
		_trail_r.emitting = false
		_trail_r.clear()
	if _trail_l:
		_trail_l.emitting = false
		_trail_l.clear()
	model_slot.position = Vector3.ZERO
	model_slot.rotation = Vector3.ZERO
	if _aura_light:
		_aura_light.light_color = Color(0.95, 0.78, 0.60)
		_aura_light.light_energy = 1.4
	_play_clip("combat_idle", 0.0, true, 1.0)
	for entry in _puppet_strings:
		entry["snapped"] = false
	_pull_fade = 0.0
	_pull_profile = {}
	hover_y = 0.0
	_ult_pose_w = 0.0
	_hover_prev_y = 0.0
	_hover_vy_sm = 0.0
	ult_invulnerable = false
	_ult_invuln_timer = 0.0
	_attack_u = 0.0
	_attack_invuln_broken = false
	_was_attack_invuln = false
	_invuln_cue_fired = false
	_punish_window = 0.0
	_invuln_vis = 0.0
	_invuln_clang_flash = 0.0
	_posture_hold = 0.0
	_sig_cue_cd = 1.4
	_move_is_signature = false
	_unblock_cue_cd = 3.6
	_move_unblockable = false
	_exchanges_done = 0
	_exchanges_target = 2
	_orbit_hits = 0
	_orbit_after_recover = false
	_glint_mask = 0
	_clear_timing_glint()
	_ult_cd = 7.0
	_pace_sm = 1.0
	_in_valid = false
	_in_pending = false
	_in_last_q.clear()
	_in_last_w.clear()
	_in_off_r.clear()
	_in_off_v.clear()
	_in_off_hp = Vector3.ZERO
	_in_off_hv = Vector3.ZERO
	_stalk_v = 0.0
	_is_pivoting = false
	_tempo_standoff = 0.0
	_combo_bursts = 0
	_foot_valid = false
	_low_foot = 0
	_foot_speed_sm = 0.0
	_chase_time = 0.0
	_is_sprinting = false
	_intro_stalk = 4.8
	_pose_name = ""
	_pose_w = 0.0
	_pose_target_w = 0.0
	_stalk_w = 1.0
	_stride_diff_sm = 0.0
	_lift_diff_sm = 0.0
	_blade_sway_sm = 0.0
	_bank_roll = 0.0
	_bank_pitch = 0.0
	_gaze_neck_yaw = 0.0
	_gaze_neck_pitch = 0.0
	_gaze_yaw = 0.0
	_gaze_pitch = 0.0
	_gaze_w = 1.0
	clear_ult_visuals()
	_bar_snap = true

func start_combat() -> void:
	attack_cooldown = 1.85
	last_attack = ""
	_recent_attacks.clear()
	_chain_depth = 0
	_chained_entry = false
	_bank_roll = 0.0
	_trail_hand_mask = 3
	_stop_blade_sweep()
	state = "chase"
	_pose_name = ""
	_pose_w = 0.0
	_pose_target_w = 0.0
	_stalk_w = 1.0
	_stride_diff_sm = 0.0
	_lift_diff_sm = 0.0
	_blade_sway_sm = 0.0
	_bank_pitch = 0.0
	_chase_time = 0.0
	_is_sprinting = false
	_intro_stalk = 2.35
	_foot_valid = false
	_yaw_vel = 0.0
	_surge_active = false
	_pending_read = ""
	_read_cd = 0.45
	_play_clip("walk", 0.32, false, 0.68)

func _weighted_pick(pool: Array, use_history := true) -> String:
	var weights: Array[float] = []
	var total := 0.0
	var n := _recent_attacks.size()
	for item in pool:
		var k := String(item[0])
		var wt := float(item[1])
		if use_history:
			var rec_idx := -1
			for ri in range(n - 1, -1, -1):
				if _recent_attacks[ri] == k:
					rec_idx = n - 1 - ri
					break
			match rec_idx:
				0: wt = 0.0
				1: wt *= 0.22
				2: wt *= 0.52
				3: wt *= 0.78
				_: wt *= 1.25
		weights.append(wt)
		total += wt
	if total <= 0.0001:
		return String(pool[randi() % pool.size()][0])
	var r := randf() * total
	for i in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return String(pool[i][0])
	return String(pool[pool.size() - 1][0])

func _clip_for_move(kind: String, side := 1.0) -> String:
	match kind:
		"delay_cleave": return "cleave"
		"delay_cleave_m": return "cleave_m"
		"step_slash": return "slash_a" if side >= 0.0 else "slash_a_m"
		"lunge_slash": return "slash_b" if side >= 0.0 else "slash_b_m"
		"draw_dash": return "cleave" if side >= 0.0 else "cleave_m"
		"feint_slash": return "combo" if side >= 0.0 else "combo_m"
	return kind

func notify_attack_outcome(outcome: String) -> void:
	_last_swing_outcome = outcome
	if outcome in ["hit", "guard", "parry", "miracle"]:
		_swing_connected = true
	if outcome == "parry" and state in ["pull_cue", "attack"]:
		var had_armor := is_attack_invulnerable() or _attack_invuln_window(attack_kind).y > 0.0
		_attack_invuln_broken = true
		_was_attack_invuln = false
		_posture_hold = maxf(_posture_hold, 1.4 if phase2 else 1.9)
		_punish_window = maxf(_punish_window, 1.40 if had_armor else 1.10)
		_clear_timing_glint()
		if had_armor:
			_invuln_clang_flash = 0.88
			var back_dir := Vector3(-sin(yaw), 0.25, -cos(yaw)).normalized()
			_pluck_puppet_strings(back_dir, 1.55)
			_vfx.spawn_sparks(global_position + Vector3(0.0, 1.88, 0.0), -back_dir, Color(3.6, 3.1, 2.0, 1.0), 0.72)
	if outcome == "dodge":
		_hero_dodge_recent = maxf(_hero_dodge_recent, 0.95)
		_hero_dodge_spam = minf(3.0, _hero_dodge_spam + 0.75)
		if state in ["pull_cue", "attack"]:
			var had_armor_d := is_attack_invulnerable() or _attack_invuln_window(attack_kind).y > 0.0
			_attack_invuln_broken = true
			_was_attack_invuln = false
			_punish_window = maxf(_punish_window, 1.30 if had_armor_d else 0.95)

func _queue_read(kind: String, base_delay: float, expire := 0.72, priority := false) -> void:
	if _read_cd > 0.0 and not priority:
		return
	if _pending_read != "" and not priority:
		return
	var scale := 0.74 if phase2 else 1.0
	_pending_read = kind
	_read_delay = maxf(0.06, base_delay * scale * randf_range(0.84, 1.18))
	_read_expire = expire

func _update_hero_intel(dt: float, hero_pos: Vector3, hero_ctx: Dictionary, dir_to: Vector3, dist: float, rel_ang: float) -> void:
	var raw_vel := Vector3.ZERO
	if hero_ctx.has("vel"):
		raw_vel = hero_ctx["vel"] as Vector3
		raw_vel.y = 0.0
	elif _hero_prev_valid and dt > 0.0005:
		raw_vel = (hero_pos - _hero_prev_pos) / dt
		raw_vel.y = 0.0
	_hero_prev_pos = hero_pos
	_hero_prev_valid = true
	_hero_vel_sm = _hero_vel_sm.lerp(raw_vel, 1.0 - exp(-12.5 * dt))

	_hero_prev_action = _hero_action
	_hero_action = String(hero_ctx.get("action", "idle"))
	_hero_action_timer = float(hero_ctx.get("action_timer", 0.0))
	_hero_action_dur = maxf(0.05, float(hero_ctx.get("action_dur", 0.35)))
	_hero_yaw = float(hero_ctx.get("yaw", _hero_yaw))
	if hero_ctx.has("dodge_dir"):
		var dd := hero_ctx["dodge_dir"] as Vector3
		dd.y = 0.0
		if dd.length_squared() > 0.001:
			_hero_dodge_dir = dd.normalized()

	_read_cd = maxf(0.0, _read_cd - dt)
	_hero_dodge_recent = maxf(0.0, _hero_dodge_recent - dt)
	_hero_dodge_spam = maxf(0.0, _hero_dodge_spam - dt * 0.44)
	_hero_pressure = maxf(0.0, _hero_pressure - dt * 0.42)
	if _hero_action == "block" and dist <= 7.8:
		_hero_guard_time += dt
	else:
		_hero_guard_time = maxf(0.0, _hero_guard_time - dt * 1.4)

	if _pending_read != "":
		_read_delay = maxf(0.0, _read_delay - dt)
		_read_expire -= dt
		if _read_expire <= 0.0:
			_pending_read = ""

	var changed := _hero_action != _hero_prev_action
	if changed:
		if _hero_action == "drink":
			_intro_stalk = 0.0
			_queue_read("drink", 0.14, 0.78, true)
		elif _hero_action == "dodge":
			_hero_dodge_recent = 0.92
			_hero_dodge_spam = minf(3.0, _hero_dodge_spam + 1.0)
			# Dynamic delayed roll-catch: if Hero panic-rolls early under delay_cleave apex, slightly stretch the hold
			if state == "attack" and attack_kind.begins_with("delay_cleave") and not _delay_extended and _anim:
				var u_cur := _anim.current_animation_position / maxf(0.01, state_duration)
				if u_cur >= 0.22 and u_cur <= 0.40:
					_delay_extended = true
					_delay_jitter = minf(0.085, _delay_jitter + 0.048)
			var away_dot := _hero_dodge_dir.dot(dir_to)
			if absf(rel_ang) > 0.98 and dist <= 6.2:
				_queue_read("dodge_behind", 0.12, 0.58, false)
			elif away_dot > 0.48 and dist <= 8.2:
				_queue_read("dodge_away", 0.14, 0.64, false)
			elif dist <= 6.2:
				_queue_read("dodge_side", 0.13, 0.58, false)
		elif _hero_action in ["charge", "flourish", "slam"]:
			_intro_stalk = 0.0
			_hero_pressure = minf(3.5, _hero_pressure + 0.9)
			if dist <= 10.5:
				_queue_read("heavy_windup", 0.14, 0.68, true)
		elif _hero_action in ["combo_1", "combo_2", "combo_3", "counter"]:
			_intro_stalk = 0.0
			if dist <= 4.75:
				_hero_pressure = minf(3.5, _hero_pressure + 0.95)
				if _hero_pressure >= 1.35 or randf() < (0.52 if phase2 else 0.36):
					_queue_read("close_swing", 0.11, 0.52, _hero_pressure >= 2.1)
			elif dist <= 8.6:
				_queue_read("whiff_attack", 0.14, 0.62, false)

func _predict_hero_pos(hero_pos: Vector3, lead_sec: float, arena_r: float) -> Vector3:
	var t := clampf(lead_sec, 0.0, 0.68)
	var disp := Vector3.ZERO
	if _hero_action == "dodge":
		var rem := clampf(_hero_action_dur - _hero_action_timer, 0.0, t)
		var u0 := clampf(_hero_action_timer / _hero_action_dur, 0.0, 1.0)
		var u1 := clampf((_hero_action_timer + rem) / _hero_action_dur, 0.0, 1.0)
		var avg_spd := 14.8 * (1.0 - 0.21 * (u0 + u1))
		disp = _hero_dodge_dir * (avg_spd * rem)
		var tail := maxf(0.0, t - rem)
		disp += _hero_dodge_dir * (tail * 1.4)
	elif _hero_action in ["drink", "slam", "flourish", "combo_1", "combo_2", "combo_3", "counter"]:
		disp = _hero_vel_sm * (t * 0.20)
	else:
		disp = _hero_vel_sm * (t * 0.80)
	disp.y = 0.0
	if disp.length() > 4.6:
		disp = disp.normalized() * 4.6
	var out := Vector3(hero_pos.x + disp.x, 0.0, hero_pos.z + disp.z)
	var v2 := Vector2(out.x, out.z)
	if v2.length() > arena_r - 1.0:
		v2 = v2.normalized() * (arena_r - 1.0)
		out.x = v2.x
		out.z = v2.y
	return out

func _turn_toward(target_yaw: float, dt: float, max_rate: float, accel := 28.0, add_roll := false) -> void:
	var err := angle_difference(yaw, target_yaw)
	var desired_v := clampf(err * (max_rate * 1.95), -max_rate, max_rate)
	_yaw_vel = lerpf(_yaw_vel, desired_v, 1.0 - exp(-accel * dt))
	var step := _yaw_vel * dt
	if absf(step) > absf(err) and err * step > 0.0:
		yaw = target_yaw
		_yaw_vel *= 0.25
	else:
		yaw = wrapf(yaw + step, -PI, PI)
	if add_roll:
		var turn_bank := clampf(-_yaw_vel * 0.022, -0.055, 0.055)
		_bank_roll = lerpf(_bank_roll, turn_bank, 1.0 - exp(-8.0 * dt))

func _launch_surge(target_vel: Vector3, ramp_dur := 0.085) -> void:
	_surge_active = true
	_surge_start_vel = vel
	_surge_target_vel = Vector3(target_vel.x, 0.0, target_vel.z)
	_surge_t = 0.0
	_surge_dur = maxf(0.03, ramp_dur)

func _calibrated_rush(pred_dist: float, sweet_spot: float, drag: float, min_spd: float, max_spd: float, travel_frac := 0.72) -> float:
	# Compute grounded initial drive impulse so Boss lands cleanly in saber range without whiffing short or skating past Hero
	var need := maxf(0.0, pred_dist - sweet_spot)
	var req := (need * drag) / maxf(0.25, travel_frac)
	return clampf(req, min_spd, max_spd)

func _side_sweep(base: String, rel_ang: float) -> String:
	# Match each raw Mixamo clip's actual measured entry hemisphere (+X = rel_ang >= 0 = Boss left, -X = Boss right)
	if base in ["whirl_1", "whirl_2", "spin"]:
		return (base + "_m") if rel_ang >= 0.0 else base
	return base if rel_ang >= 0.0 else (base + "_m")

func _best_step_side(hero_lat_sign: float, dir_to: Vector3, arena_r: float) -> float:
	# Slip opposite Hero's drift while steering clear of the outer temple balustrade
	var pref := -hero_lat_sign
	var right := Vector3(-dir_to.z, 0.0, dir_to.x)
	var probe := global_position + right * (-pref * 3.8)
	if Vector2(probe.x, probe.z).length() > arena_r - 1.8:
		pref = -pref
	return pref

func _idle_breath_speed() -> float:
	if _anim == null:
		return 0.92
	var clen := maxf(0.1, float(_clip_lens.get("combat_idle", 1.5)))
	var u := clampf(_anim.current_animation_position / clen, 0.0, 1.0)
	return 0.54 + 0.56 * sin(u * PI)

func _move_max_reach(kind: String) -> float:
	match kind:
		"slash_a", "slash_a_m", "whirl_2", "whirl_2_m":
			return 4.65
		"slash_b", "slash_b_m", "cleave", "cleave_m", "delay_cleave", "delay_cleave_m", "combo", "combo_m", "feint_slash":
			return 5.45
		"whirl_1", "whirl_1_m", "spin", "spin_m":
			return 5.75
		"step_slash":
			return 6.75
		"lunge_slash", "draw_dash":
			return 9.6
		"leap":
			return 14.0
		"fireball", "meteor":
			return 22.0
		"snare_ult":
			return 18.0
	return 5.4

func _pick_read_response(read_kind: String, dist: float, pred_dist: float, rel_ang: float) -> String:
	var eff := lerpf(dist, pred_dist, 0.65)
	var abs_a := absf(rel_ang)
	match read_kind:
		"drink":
			if eff <= 4.7:
				return _side_sweep("slash_a", rel_ang)
			if eff <= 9.6:
				return "draw_dash" if randf() < 0.56 else "lunge_slash"
			if eff <= 13.8 and randf() < 0.54:
				return "leap"
			return "fireball"
		"close_swing":
			if abs_a > 1.02 and dist <= 5.7:
				return _side_sweep("whirl_1", rel_ang)
			if dist <= 5.4:
				if randf() < (0.58 if phase2 else 0.50):
					return "step_slash"
				return _side_sweep("spin" if (phase2 and randf() < 0.35) else "slash_a", rel_ang)
			return ""
		"whiff_attack":
			if eff <= 4.8:
				return _side_sweep("cleave", rel_ang)
			if eff <= 9.4:
				return "lunge_slash" if randf() < 0.58 else "draw_dash"
			return ""
		"heavy_windup":
			if eff <= 6.2:
				return "step_slash" if randf() < 0.62 else _side_sweep("whirl_1", rel_ang)
			if eff <= 10.2:
				return "draw_dash" if randf() < 0.65 else "leap"
			return ""
		"dodge_behind":
			if dist <= 5.9:
				return _side_sweep("spin" if (phase2 and randf() < 0.42) else "whirl_1", rel_ang)
			return ""
		"dodge_away":
			if eff >= 4.5 and eff <= 9.6:
				return "lunge_slash" if randf() < 0.55 else "draw_dash"
			if eff > 9.6 and eff <= 13.6:
				return "leap" if randf() < 0.62 else "fireball"
			return ""
		"dodge_side":
			if eff <= 5.6:
				if _hero_dodge_spam >= 1.4 or randf() < 0.52:
					return _side_sweep("delay_cleave", rel_ang)
				return _side_sweep("whirl_1", rel_ang)
			if eff <= 8.4:
				return "step_slash"
			return ""
	return ""

func _pick_move(dist: float, pred_dist := -1.0, rel_ang := 0.0) -> String:
	var eff := dist if pred_dist < 0.0 else lerpf(dist, pred_dist, 0.58)
	var abs_a := absf(rel_ang)
	var radial_v := _hero_vel_sm.dot(Vector3(sin(yaw + rel_ang), 0.0, cos(yaw + rel_ang)))
	if _recent_attacks.is_empty():
		var openers: Array = []
		if eff > 9.4:
			openers = [["leap", 34.0], ["fireball", 32.0], ["draw_dash", 20.0]]
		elif eff > 5.4:
			openers = [["lunge_slash", 32.0], ["draw_dash", 30.0], ["step_slash", 22.0], ["fireball", 14.0]]
		else:
			openers = [["slash_a", 22.0], ["slash_a_m", 22.0], ["delay_cleave", 20.0], ["delay_cleave_m", 18.0], ["step_slash", 20.0], ["whirl_1", 16.0], ["whirl_1_m", 16.0]]
		return _weighted_pick(openers, false)

	# Guard-break / pressure ascension ultimate (unblockable)
	var ult_chance := (0.56 if phase2 else 0.36) + (0.20 if _hero_guard_time > 0.85 else 0.0)
	if _ult_cd <= 0.0 and hp <= MAX_HP * 0.85 and last_attack != "snare_ult" and dist <= 16.5:
		if randf() < minf(0.76, ult_chance):
			return "snare_ult"

	# Immediate anti-flank sweeping pivot whenever Hero hugs Boss's flank or blind spot
	if abs_a > 0.96 and dist <= 5.85:
		var flank_pool: Array = [
			[_side_sweep("whirl_1", rel_ang), 42.0],
			[_side_sweep("spin", rel_ang), 28.0 if phase2 else 18.0],
			[_side_sweep("whirl_2", rel_ang), 22.0],
		]
		return _weighted_pick(flank_pool, true)

	var pool: Array = []
	var roll_bias := 1.65 if (_hero_dodge_spam >= 1.35 or _hero_dodge_recent > 0.0) else 1.0
	var guard_bias := 1.65 if _hero_guard_time > 0.78 else 1.0
	if eff <= 4.55 and radial_v < 2.8:
		pool = [
			[_side_sweep("slash_a", rel_ang), 24.0], ["slash_a", 14.0], ["slash_a_m", 14.0],
			["slash_b", 16.0], ["slash_b_m", 16.0],
			[_side_sweep("whirl_1", rel_ang), 22.0 * roll_bias],
			["whirl_2", 14.0], ["whirl_2_m", 14.0],
			["cleave", 14.0], ["cleave_m", 14.0],
			[_side_sweep("delay_cleave", rel_ang), 22.0 * roll_bias * guard_bias],
			["step_slash", 22.0 * guard_bias],
			["combo", 15.0], ["combo_m", 15.0],
			["spin", 14.0 if phase2 else 10.0], ["spin_m", 14.0 if phase2 else 10.0],
			["feint_slash", 16.0 * roll_bias * guard_bias],
		]
	elif eff <= 5.55:
		pool = [
			["step_slash", 26.0 * guard_bias],
			["lunge_slash", 26.0 if radial_v > 1.2 else 18.0],
			["draw_dash", 24.0 if radial_v > 1.2 else 16.0],
			[_side_sweep("delay_cleave", rel_ang), 20.0 * roll_bias * guard_bias],
			[_side_sweep("whirl_1", rel_ang), 20.0 * roll_bias],
			["slash_b", 16.0], ["slash_b_m", 16.0],
			["combo", 14.0], ["combo_m", 14.0],
			["feint_slash", 16.0 * guard_bias],
		]
	elif eff <= 9.5:
		pool = [
			["lunge_slash", 32.0],
			["draw_dash", 30.0],
			["leap", 22.0 if eff >= 6.4 else 8.0],
			["fireball", 22.0 if eff >= 6.8 else 10.0],
		]
		if eff <= 6.65:
			pool.append(["step_slash", 22.0])
	elif phase2:
		pool = [["fireball", 30.0], ["meteor", 26.0], ["leap", 28.0 if eff <= 14.0 else 8.0]]
	else:
		pool = [["fireball", 32.0], ["leap", 32.0 if eff <= 14.0 else 8.0]]
	var filtered := pool.filter(func(it): return eff <= _move_max_reach(String(it[0])) and _clip_for_move(String(it[0]), 1.0) != _attack_clip)
	if filtered.is_empty():
		filtered = pool.filter(func(it): return eff <= _move_max_reach(String(it[0])))
	return _weighted_pick(filtered, true) if not filtered.is_empty() else ""

func _pick_chain_followup(from_kind: String, dist: float, pred_dist := -1.0, rel_ang := 0.0) -> String:
	# Deliberate martial phrasing: P1 sticks to clean 1-2 move exchanges; P2 rises to occasional 3-move climaxes
	var max_links := 2 if phase2 else 1
	var eff := dist if pred_dist < 0.0 else lerpf(dist, pred_dist, 0.62)
	if _chain_depth >= max_links or eff > 7.6:
		return ""
	# A rare blue-glint signature killer move always closes the phrase with an honest punish beat
	if _move_is_signature:
		return ""
	# Respect clean disengage after a missed close swing instead of gluing endlessly onto the player
	if eff > 5.35:
		var chase_p := (0.34 if phase2 else 0.20) if (_hero_dodge_recent > 0.0 or _hero_action == "drink") else (0.18 if phase2 else 0.10)
		if not _swing_connected and _hero_action != "drink":
			chase_p *= 0.60
		if randf() >= chase_p:
			return ""
		var closers: Array = [["lunge_slash", 34.0], ["draw_dash", 32.0]]
		if eff <= 6.65:
			closers.append(["step_slash", 24.0])
		return _weighted_pick(closers, true)

	# Reward smart flank/rear dodges most of the time; only turn-sweep occasionally so positioning matters
	if absf(rel_ang) > 0.96 and eff <= 5.4:
		var turn_p := 0.48 if phase2 else 0.34
		if _last_swing_outcome == "parry":
			turn_p *= 0.45
		if randf() < turn_p:
			return _side_sweep("whirl_1" if from_kind.begins_with("slash") else "whirl_2", rel_ang)
		return ""

	var branches: Dictionary = {
		"slash_a": [0.70, [["slash_b_m", 28.0], ["whirl_1_m", 24.0], ["delay_cleave_m", 24.0], ["cleave_m", 18.0], ["whirl_2", 18.0], ["step_slash", 18.0]]],
		"slash_a_m": [0.70, [["slash_b", 28.0], ["whirl_1", 24.0], ["delay_cleave", 24.0], ["cleave", 18.0], ["whirl_2_m", 18.0], ["step_slash", 18.0]]],
		"slash_b": [0.52, [["whirl_1_m", 26.0], ["slash_a_m", 22.0], ["delay_cleave", 24.0], ["step_slash", 20.0], ["cleave_m", 16.0]]],
		"slash_b_m": [0.52, [["whirl_1", 26.0], ["slash_a", 22.0], ["delay_cleave_m", 24.0], ["step_slash", 20.0], ["cleave", 16.0]]],
		"whirl_1": [0.64, [["cleave_m", 24.0], ["slash_b_m", 26.0], ["delay_cleave", 24.0], ["whirl_2_m", 22.0], ["slash_a_m", 18.0]]],
		"whirl_1_m": [0.64, [["cleave", 24.0], ["slash_b", 26.0], ["delay_cleave_m", 24.0], ["whirl_2", 22.0], ["slash_a", 18.0]]],
		"whirl_2": [0.42, [["slash_a_m", 24.0], ["delay_cleave_m", 28.0], ["step_slash", 24.0], ["lunge_slash", 20.0]]],
		"whirl_2_m": [0.42, [["slash_a", 24.0], ["delay_cleave", 28.0], ["step_slash", 24.0], ["lunge_slash", 20.0]]],
		"step_slash": [0.64, [["whirl_1", 22.0], ["whirl_1_m", 22.0], ["slash_b", 22.0], ["slash_b_m", 22.0], ["delay_cleave", 20.0], ["delay_cleave_m", 20.0]]],
		"lunge_slash": [0.58, [["whirl_1", 22.0], ["whirl_1_m", 22.0], ["slash_a", 20.0], ["slash_a_m", 20.0], ["delay_cleave", 20.0], ["delay_cleave_m", 20.0]]],
		"cleave": [0.38, [["whirl_1_m", 28.0], ["slash_a_m", 24.0], ["slash_b_m", 24.0], ["step_slash", 22.0]]],
		"cleave_m": [0.38, [["whirl_1", 28.0], ["slash_a", 24.0], ["slash_b", 24.0], ["step_slash", 22.0]]],
		"delay_cleave": [0.36, [["slash_a_m", 30.0], ["whirl_2_m", 26.0], ["step_slash", 24.0]]],
		"delay_cleave_m": [0.36, [["slash_a", 30.0], ["whirl_2", 26.0], ["step_slash", 24.0]]],
		"combo": [0.44, [["whirl_2_m", 28.0], ["delay_cleave_m", 26.0], ["cleave_m", 22.0], ["step_slash", 20.0]]],
		"combo_m": [0.44, [["whirl_2", 28.0], ["delay_cleave", 26.0], ["cleave", 22.0], ["step_slash", 20.0]]],
		"draw_dash": [0.50, [["whirl_1", 24.0], ["whirl_1_m", 24.0], ["slash_b", 22.0], ["slash_b_m", 22.0], ["step_slash", 20.0]]],
		"feint_slash": [0.40, [["whirl_2", 24.0], ["whirl_2_m", 24.0], ["delay_cleave", 24.0], ["delay_cleave_m", 24.0]]],
		"spin": [0.32, [["lunge_slash", 28.0], ["delay_cleave_m", 26.0], ["slash_b_m", 24.0]]],
		"spin_m": [0.32, [["lunge_slash", 28.0], ["delay_cleave", 26.0], ["slash_b", 24.0]]],
	}
	if not branches.has(from_kind):
		return ""
	var spec: Array = branches[from_kind]
	var base_p := float(spec[0]) - (0.04 if phase2 else 0.16) - float(_chain_depth) * 0.24
	if _swing_connected and _last_swing_outcome != "parry":
		base_p += 0.08
	elif _last_swing_outcome == "parry":
		base_p *= (0.62 if phase2 else 0.42)
	if _hero_dodge_recent > 0.0:
		base_p += 0.06
	if randf() >= clampf(base_p, 0.0, 0.72 if phase2 else 0.58):
		return ""
	var weighted: Array = []
	for it in (spec[1] as Array):
		var mk := String(it[0])
		var wt := float(it[1])
		if mk == from_kind or _clip_for_move(mk, _slash_side) == _attack_clip:
			continue
		if eff > _move_max_reach(mk):
			continue
		if _sig_cue_cd <= 0.0 and _chain_depth >= 1 and _is_signature_parry_move(mk):
			# Classic Phantom Blade Zero phrase cadence: quick flowing openers culminating in a rare bold blue-glint finisher
			wt *= 2.65
		if _hero_dodge_recent > 0.0 and (mk.begins_with("delay_cleave") or mk.begins_with("whirl_")):
			wt *= 1.65
		if _last_swing_outcome == "parry" and (mk.begins_with("delay_cleave") or mk == "step_slash"):
			wt *= 1.55
		weighted.append([mk, wt])
	return _weighted_pick(weighted, true) if not weighted.is_empty() else ""

func _make_pull_profile(kind: String) -> Dictionary:
	var mir := kind.ends_with("_m") or (kind in ["step_slash", "lunge_slash", "draw_dash", "feint_slash"] and _slash_side < 0.0)
	var ms := -1.0 if mir else 1.0
	var r_keys := ["lefthand", "leftforearm", "leftshoulder"] if mir else ["righthand", "rightforearm", "rightshoulder"]
	var l_keys := ["righthand", "rightforearm"] if mir else ["lefthand", "leftforearm"]
	match kind:
		"cleave", "cleave_m", "draw_dash":
			return {"lift": 0.56, "roll": -0.58 * ms, "pitch": -0.20, "yaw_kick": -0.16 * ms, "keys": r_keys}
		"delay_cleave", "delay_cleave_m":
			return {"lift": 0.74, "roll": -0.66 * ms, "pitch": -0.24, "yaw_kick": -0.20 * ms, "keys": r_keys}
		"slash_a", "slash_a_m", "combo", "combo_m":
			return {"lift": 0.38, "roll": 0.50 * ms, "pitch": -0.18, "yaw_kick": 0.22 * ms, "keys": l_keys}
		"slash_b", "slash_b_m", "lunge_slash", "combo_2":
			return {"lift": 0.46, "roll": -0.56 * ms, "pitch": -0.22, "yaw_kick": -0.24 * ms, "keys": r_keys}
		"step_slash":
			return {"lift": 0.36, "roll": -0.56 * ms, "pitch": -0.16, "yaw_kick": -0.44 * ms, "keys": r_keys}
		"whirl_1", "whirl_1_m", "whirl_2", "whirl_2_m", "spin", "spin_m":
			return {"lift": 0.44, "roll": 0.28 * ms, "pitch": -0.14, "yaw_kick": 0.66 * ms, "keys": ["lefthand", "righthand", "leftforearm", "rightforearm"]}
		"feint_slash":
			return {"lift": 0.28, "roll": 0.24 * ms, "pitch": -0.10, "yaw_kick": 0.18 * ms, "keys": ["righthand", "lefthand"]}
		"leap":
			return {"lift": 0.86, "roll": 0.0, "pitch": -0.34, "yaw_kick": 0.0, "keys": ["head", "spine2", "lefthand", "righthand", "leftleg", "rightleg"]}
		"fireball":
			return {"lift": 0.36, "roll": 0.0, "pitch": -0.46, "yaw_kick": 0.0, "keys": ["lefthand", "righthand"]}
		"meteor":
			return {"lift": 0.72, "roll": 0.0, "pitch": -0.54, "yaw_kick": 0.0, "keys": ["head", "spine2", "lefthand", "righthand"]}
		"snare_ult":
			return {"lift": 1.12, "roll": 0.0, "pitch": -0.38, "yaw_kick": 0.45, "keys": ["head", "spine2", "lefthand", "righthand", "leftforearm", "rightforearm", "leftleg", "rightleg"]}
	return {"lift": 0.40, "roll": -0.40 * ms, "pitch": -0.16, "yaw_kick": 0.0, "keys": r_keys}

func _twang_cued_strings(keys: Array, amp := 0.55) -> void:
	for entry in _puppet_strings:
		if bool(entry["snapped"]) or not (String(entry["key"]) in keys):
			continue
		var prev: PackedVector3Array = entry["prev"]
		var side := Vector3(randf_range(-1.0, 1.0), 0.25, randf_range(-1.0, 1.0)).normalized()
		for k in range(1, prev.size() - 1):
			prev[k] -= side * (sin(PI * float(k) / float(prev.size() - 1)) * amp * 0.022)
		entry["prev"] = prev

func _start_move(kind: String, is_chain := false, prefer_side := 0.0) -> void:
	if kind == "":
		return
	var speeds := {
		"slash_a": [1.38, 1.54], "slash_a_m": [1.38, 1.54],
		"slash_b": [1.24, 1.40], "slash_b_m": [1.24, 1.40],
		"whirl_1": [1.18, 1.34], "whirl_1_m": [1.18, 1.34],
		"whirl_2": [1.34, 1.50], "whirl_2_m": [1.34, 1.50],
		"cleave": [1.36, 1.52], "cleave_m": [1.36, 1.52],
		"delay_cleave": [1.30, 1.46], "delay_cleave_m": [1.30, 1.46],
		"combo": [1.32, 1.48], "combo_m": [1.32, 1.48],
		"spin": [1.32, 1.48], "spin_m": [1.32, 1.48],
		"step_slash": [1.44, 1.60],
		"lunge_slash": [1.28, 1.44],
		"draw_dash": [1.42, 1.58],
		"feint_slash": [1.32, 1.48],
		"leap": [1.24, 1.38],
		"fireball": [1.30, 1.45],
		"meteor": [1.14, 1.28],
	}
	var sp: Array = speeds.get(kind, [1.08, 1.22])
	_stop_blade_sweep()
	_surge_active = false
	_swing_connected = false
	_last_swing_outcome = ""
	_delay_extended = false
	_pending_read = ""
	_attack_u = 0.0
	_attack_invuln_broken = false
	_was_attack_invuln = false
	_invuln_cue_fired = false
	_punish_window = 0.0
	_glint_mask = 0
	_clear_timing_glint()
	_move_is_signature = false
	_move_unblockable = false
	if _is_unblockable_melee_move(kind) and _unblock_cue_cd <= 0.0:
		_move_unblockable = true
		_unblock_cue_cd = 5.2 if phase2 else 7.2
		_sig_cue_cd = maxf(_sig_cue_cd, 2.2)
	elif _is_signature_parry_move(kind) and _sig_cue_cd <= 0.0:
		_move_is_signature = true
		_sig_cue_cd = 3.5 if phase2 else 4.8
		_unblock_cue_cd = maxf(_unblock_cue_cd, 2.4)
	attack_kind = kind
	last_attack = kind
	_recent_attacks.append(kind)
	if _recent_attacks.size() > 4:
		_recent_attacks.pop_front()
	_chained_entry = is_chain
	_chain_depth = (_chain_depth + 1) if is_chain else 0
	var cand_side := (1.0 if prefer_side >= 0.0 else -1.0) if absf(prefer_side) > 0.01 else (-1.0 if randf() < 0.5 else 1.0)
	if _clip_for_move(kind, cand_side) == _active_clip:
		cand_side = -cand_side
	_slash_side = cand_side
	_attack_clip = _clip_for_move(kind, _slash_side)
	var extra_delay := 0.024 if (_hero_dodge_spam >= 1.35 or _hero_dodge_recent > 0.0) else 0.0
	_delay_jitter = (randf_range(-0.018, 0.042) + extra_delay) if kind.begins_with("delay_cleave") else 0.0
	state = "pull_cue"
	state_timer = 0.0
	step_mask = 0
	clip_speed = float(sp[1] if phase2 else sp[0]) * randf_range(0.97, 1.04)
	state_duration = float(_clip_lens.get(_attack_clip, 1.4))
	_pull_dur = (0.068 if phase2 else 0.092) if is_chain else (0.14 if phase2 else 0.19)
	_pull_fade = 1.0
	_pull_profile = _make_pull_profile(kind)
	_twang_cued_strings(_pull_profile.get("keys", []) as Array, 0.76 if is_chain else 0.66)
	_sfx.play("boss_step", -7.2, 0.26)
	_update_attack_invuln_state()
	# Seamless wuxia combo carry-through: preserve velocity momentum & kinetic speed scale across chained forms
	if is_chain:
		vel *= 0.55
	if kind != "snare_ult":
		var blend_c := (0.20 if phase2 else 0.22) if is_chain else (0.16 if phase2 else 0.19)
		_pose_target_w = 0.0
		_pace_sm = clampf(maxf(_pace_sm * 0.68, 0.78), 0.72, 1.35) if is_chain else 0.58
		_play_clip(_attack_clip, blend_c, true, clip_speed * _pace_sm)
		step_mask |= 2048

static func _gauss(u: float, center: float, width: float) -> float:
	var d := (u - center) / maxf(0.01, width)
	return exp(-d * d)

func _attack_pace_mult(kind: String, u: float) -> float:
	# High-contrast lethal whip-crack curves (readable taut coil -> blistering 3.1-3.95x strike flash -> crisp anchored bite)
	match kind:
		"delay_cleave", "delay_cleave_m":
			var hold := 0.34 + _delay_jitter
			return clampf(1.08 - 0.86 * _gauss(u, hold, 0.078) + 2.85 * _gauss(u, 0.49, 0.068) - 0.48 * _gauss(u, 0.65, 0.10), 0.22, 3.95)
		"cleave", "cleave_m", "draw_dash":
			return clampf(1.12 - 0.52 * _gauss(u, 0.31, 0.080) + 2.60 * _gauss(u, 0.49, 0.070) - 0.50 * _gauss(u, 0.66, 0.11), 0.54, 3.75)
		"slash_a", "slash_a_m", "step_slash":
			return clampf(1.02 - 0.28 * _gauss(u, 0.26, 0.10) + 2.35 * _gauss(u, 0.64, 0.105) - 0.36 * _gauss(u, 0.88, 0.10), 0.64, 3.40)
		"slash_b", "slash_b_m", "lunge_slash":
			return clampf(1.00 - 0.36 * _gauss(u, 0.19, 0.095) + 2.48 * _gauss(u, 0.48, 0.098) - 0.40 * _gauss(u, 0.78, 0.11), 0.58, 3.50)
		"feint_slash":
			return clampf(1.06 - 0.74 * _gauss(u, 0.14, 0.062) + 2.15 * _gauss(u, 0.28, 0.058) - 0.36 * _gauss(u, 0.40, 0.048) + 2.42 * _gauss(u, 0.52, 0.060) + 2.25 * _gauss(u, 0.80, 0.065), 0.30, 3.50)
		"combo", "combo_m":
			return clampf(1.06 - 0.34 * _gauss(u, 0.13, 0.058) + 2.18 * _gauss(u, 0.28, 0.058) - 0.36 * _gauss(u, 0.40, 0.048) + 2.42 * _gauss(u, 0.52, 0.060) - 0.34 * _gauss(u, 0.66, 0.054) + 2.26 * _gauss(u, 0.80, 0.064) - 0.36 * _gauss(u, 0.93, 0.06), 0.62, 3.50)
		"whirl_1", "whirl_1_m":
			return clampf(1.02 - 0.28 * _gauss(u, 0.19, 0.095) + 2.15 * _gauss(u, 0.52, 0.108) - 0.34 * _gauss(u, 0.82, 0.10), 0.64, 3.20)
		"whirl_2", "whirl_2_m":
			return clampf(1.04 - 0.30 * _gauss(u, 0.13, 0.070) + 2.12 * _gauss(u, 0.38, 0.076) - 0.22 * _gauss(u, 0.50, 0.050) + 2.52 * _gauss(u, 0.65, 0.078) - 0.46 * _gauss(u, 0.86, 0.095), 0.58, 3.60)
		"spin", "spin_m":
			return clampf(1.10 + 1.98 * _gauss(u, 0.16, 0.058) + 0.28 * _gauss(u, 0.38, 0.088) + 2.02 * _gauss(u, 0.59, 0.062) + 2.42 * _gauss(u, 0.72, 0.064) - 0.50 * _gauss(u, 0.89, 0.08), 0.58, 3.55)
		"leap":
			return clampf(1.18 - 0.38 * _gauss(u, 0.29, 0.082) + 2.05 * _gauss(u, 0.52, 0.080) - 0.48 * _gauss(u, 0.72, 0.10), 0.64, 3.25)
		"fireball":
			return clampf(1.12 - 0.38 * _gauss(u, 0.27, 0.082) + 2.28 * _gauss(u, 0.47, 0.072) - 0.40 * _gauss(u, 0.68, 0.11), 0.64, 3.40)
		"meteor":
			return clampf(1.08 - 0.32 * _gauss(u, 0.26, 0.082) + 1.65 * _gauss(u, 0.44, 0.076) - 0.36 * _gauss(u, 0.70, 0.11), 0.66, 2.75)
	return 1.0

func _trigger_arc(_core_col: Color, _edge_col: Color, dur := 0.18, _heat := 0.62, hand_mask := 3) -> void:
	# Restrained thin cold-steel & soot air wake — hand_mask: 1=right, 2=left, 3=both
	_trail_active_timer = maxf(_trail_active_timer, minf(dur, 0.22))
	_trail_hand_mask = hand_mask
	var col_core := Color(0.76, 0.72, 0.64)
	var col_edge := Color(0.14, 0.05, 0.03)
	if _trail_r:
		_trail_r.set_palette(col_core, col_edge, 0.62, 0.22)
	if _trail_l:
		_trail_l.set_palette(col_core, col_edge, 0.62, 0.22)

func _spawn_timing_glint(hand_mask: int, dur: float, perilous := false, world_override := Vector3.INF, scale_sz := 0.0) -> void:
	# Authentic optical anamorphic starburst flare + GPU radiant spark particle burst anchored right onto the raised saber tip(s)
	_t_glint_t = 0.0
	_t_glint_dur = maxf(0.30, dur)
	_t_glint_peril = perilous
	_t_glint_hand = hand_mask
	_t_glint_world = world_override
	_t_glint_scale = scale_sz if scale_sz > 0.0 else (3.15 if perilous else 3.05)
	if _skel != null:
		_skel.force_update_all_bone_transforms()
	var tip_r := _saber_glint_pos(false)
	var tip_l := _saber_glint_pos(true)
	if _t_glint_mat != null:
		_t_glint_mat.set_shader_parameter("progress", 0.0)
		if perilous:
			_t_glint_mat.set_shader_parameter("outer_color", Color(3.40, 0.20, 0.11))
			_t_glint_mat.set_shader_parameter("core_color", Color(4.30, 2.25, 1.55))
		else:
			_t_glint_mat.set_shader_parameter("outer_color", Color(0.14, 1.24, 3.95))
			_t_glint_mat.set_shader_parameter("core_color", Color(3.85, 4.40, 4.95))
	if _t_spark_mat != null:
		_t_spark_mat.albedo_color = Color(4.10, 0.36, 0.20, 1.0) if perilous else Color(0.32, 1.55, 4.10, 1.0)
	var use_world := world_override != Vector3.INF
	var show_r := use_world or (hand_mask & 1) != 0
	var show_l := (not use_world) and (hand_mask & 2) != 0
	var pos_r := world_override if use_world else tip_r
	if _t_glint_mi != null:
		_t_glint_mi.visible = show_r
		if show_r:
			_t_glint_mi.global_position = pos_r
			_t_glint_mi.scale = Vector3.ONE * _t_glint_scale
	if _t_glint_mi_l != null:
		_t_glint_mi_l.visible = show_l
		if show_l:
			_t_glint_mi_l.global_position = tip_l
			_t_glint_mi_l.scale = Vector3.ONE * (_t_glint_scale * 0.92)
	if _t_spark_r != null and show_r:
		_t_spark_r.global_position = pos_r
		_t_spark_r.restart()
		_t_spark_r.emitting = true
	if _t_spark_l != null and show_l:
		_t_spark_l.global_position = tip_l
		_t_spark_l.restart()
		_t_spark_l.emitting = true
	if _t_glint_light != null:
		_t_glint_light.global_position = pos_r.lerp(tip_l, 0.5) if (show_r and show_l) else (pos_r if show_r else tip_l)
		_t_glint_light.light_color = Color(1.0, 0.20, 0.12) if perilous else Color(0.24, 0.88, 1.0)
		_t_glint_light.light_energy = 7.0 if perilous else 6.2
		_t_glint_light.visible = true
	if perilous:
		_sfx.play("posture_break", -5.8, 0.02, 1.54)
		_sfx.play("boss_cast", -7.4, 0.02, 1.42)
	else:
		_sfx.play("parry_perfect", -6.8, 0.02, 1.66)
	telegraph_flashed.emit(perilous, _t_glint_dur)

func _clear_timing_glint() -> void:
	_t_glint_dur = 0.0
	_t_glint_t = 0.0
	_t_glint_peril = false
	if _t_glint_mi != null:
		_t_glint_mi.visible = false
	if _t_glint_mi_l != null:
		_t_glint_mi_l.visible = false
	if _t_glint_light != null:
		_t_glint_light.light_energy = 0.0
		_t_glint_light.visible = false

func _saber_tip_pos(is_left: bool) -> Vector3:
	if is_left and _blade_base_l and _blade_tip_l:
		return _blade_base_l.global_position.lerp(_blade_tip_l.global_position, 0.90)
	if not is_left and _blade_base_r and _blade_tip_r:
		return _blade_base_r.global_position.lerp(_blade_tip_r.global_position, 0.90)
	return global_position + Vector3(0.0, hover_y + 2.25, 0.0)

func _saber_glint_pos(is_left: bool) -> Vector3:
	var b_m := _blade_base_l if is_left else _blade_base_r
	var t_m := _blade_tip_l if is_left else _blade_tip_r
	if b_m == null or t_m == null:
		return _saber_tip_pos(is_left)
	var bp := b_m.global_position
	var tp := t_m.global_position
	var p := bp.lerp(tp, 0.88)
	var vp := get_viewport()
	if vp == null:
		return p
	var cam := vp.get_camera_3d()
	if cam == null:
		return p
	var vr := vp.get_visible_rect().size
	if vr.y <= 1.0 or cam.is_position_behind(p):
		return p
	var margin_top := vr.y * 0.12
	var margin_x := vr.x * 0.06
	var sp := cam.unproject_position(p)
	if sp.y >= margin_top and sp.x >= margin_x and sp.x <= vr.x - margin_x:
		return p
	# Overhead raise can lift the 3.14 m blade tip past the top edge: slide glint down strictly along the real steel edge
	var t := 0.82
	while t >= 0.06:
		var cand := bp.lerp(tp, t)
		if not cam.is_position_behind(cand):
			var cs := cam.unproject_position(cand)
			if cs.y >= margin_top and cs.x >= margin_x and cs.x <= vr.x - margin_x:
				return cand
		t -= 0.06
	return bp.lerp(tp, 0.08)

func _glint_anchor_pos() -> Vector3:
	if _t_glint_world != Vector3.INF:
		return _t_glint_world
	if _t_glint_hand == 2:
		return _saber_tip_pos(true)
	return _saber_tip_pos(false)

func _pulse_glint(_u: float, _u0: float, _u1: float, _max_scale := 1.0) -> void:
	pass

func start_ultimate() -> void:
	_start_move("snare_ult")

func _begin_ult_lane(hero_pos: Vector3, angle_offset: float) -> void:
	var base_ang := atan2(hero_pos.z - global_position.z, hero_pos.x - global_position.x) + angle_offset
	var dir := Vector3(cos(base_ang), 0.0, sin(base_ang)).normalized()
	var mid := Vector3(hero_pos.x, 0.0, hero_pos.z)
	if Vector2(mid.x, mid.z).length() > 8.6:
		var c2 := Vector2(mid.x, mid.z).normalized() * 8.6
		mid = Vector3(c2.x, 0.0, c2.y)
	_ult_lane_a = mid - dir * 6.8
	_ult_lane_b = mid + dir * 6.8
	for arr_idx in 2:
		var pt := _ult_lane_a if arr_idx == 0 else _ult_lane_b
		var v2 := Vector2(pt.x, pt.z)
		if v2.length() > 13.4:
			v2 = v2.normalized() * 13.4
			if arr_idx == 0:
				_ult_lane_a = Vector3(v2.x, 0.0, v2.y)
			else:
				_ult_lane_b = Vector3(v2.x, 0.0, v2.y)
	_ult_lane_from = global_position
	_ult_lane_y0 = hover_y
	_ult_lane_mode = 1
	_ult_lane_t = 0.0
	_ult_gouge_mask = 0
	_sfx.play("parry_perfect", -8.5, 0.28)
	_pull_profile = _make_pull_profile("combo" if angle_offset >= 0.0 else "combo_2")
	_pull_fade = 1.0

func _sample_planted_foot_speed(dt: float, clip_speed_cur: float, fallback_speed: float) -> float:
	if _skel == null or _lf_idx < 0 or _rf_idx < 0 or dt <= 0.0005:
		return fallback_speed
	var m_inv := model_slot.global_transform.affine_inverse()
	var lf := m_inv * (_skel.global_transform * _skel.get_bone_global_pose(_lf_idx).origin)
	var rf := m_inv * (_skel.global_transform * _skel.get_bone_global_pose(_rf_idx).origin)
	var low := -1 if lf.y <= rf.y else 1
	var low_y := lf.y if low == -1 else rf.y
	if _foot_valid and low != _low_foot and low_y <= 0.44 and step_sfx_timer <= 0.0:
		_low_foot = low
		step_sfx_timer = 0.34 if clip_speed_cur < 0.80 else (0.24 if clip_speed_cur < 1.25 else 0.19)
		var prox := clampf(1.0 - _last_hero_dist / 16.0, 0.18, 1.0)
		var vol_db := lerpf(-8.5, -2.6, prox) if not _is_sprinting else lerpf(-7.0, -1.8, prox)
		_sfx.play("boss_step", vol_db, 0.08)
		# Weighty grounded presence: subtle proximity-scaled sub-bass camera thud, crossbar heave & thin foot-ash wisp
		if state in ["chase", "orbit"]:
			var thud := (0.095 if not _is_sprinting else 0.125) * prox
			camera_punch.emit(Vector3.DOWN, thud, -0.34 * prox, float(low) * 0.0042 * prox, 0.24)
			_bar_vel.y -= 0.44
			_bar_vel.x += float(low) * 0.18
	elif not _foot_valid:
		_low_foot = low
		_prev_sample_foot = low
		_foot_speed_sm = fallback_speed
	var inst_spd := _foot_speed_sm
	var contact_y := 0.36 if _is_sprinting else 0.42
	var grounded_sample := _foot_valid and low == _prev_sample_foot and low_y <= contact_y
	if grounded_sample:
		var dz := (_prev_lf_z - lf.z) if low == -1 else (_prev_rf_z - rf.z)
		if absf(dz) < 0.52 and ((not _is_sprinting) or dz > 0.02):
			inst_spd = clampf(dz / dt, 0.0, fallback_speed * 1.35)
	_prev_lf_z = lf.z
	_prev_rf_z = rf.z
	_prev_sample_foot = low
	_foot_valid = true
	var resp := 28.0 if grounded_sample else 6.0
	_foot_speed_sm = lerpf(_foot_speed_sm, inst_spd, 1.0 - exp(-resp * dt))
	return _foot_speed_sm

func receive_damage(dmg: float, posture_gain: float, push_dir: Vector3, tier: int, cam_basis: Basis, with_blood := true, force_ult_break := false, armor_break := false) -> String:
	if state == "subdued":
		return "none"
	var broke_armor := false
	var ult_locked := ult_invulnerable or _ult_invuln_timer > 0.0 or (state == "snare_ult" and (step_mask & 1024) == 0)
	if armor_break and is_attack_invulnerable() and not ult_locked:
		_attack_invuln_broken = true
		_was_attack_invuln = false
		_punish_window = maxf(_punish_window, 1.45)
		_invuln_clang_flash = 1.0
		_clear_timing_glint()
		var brk_pt := global_position - push_dir * (BODY_RADIUS * 0.45) + Vector3(0.0, 1.92, 0.0)
		_sfx.play("posture_break", 0.9, 0.04, 1.24)
		_vfx.spawn_sparks(brk_pt, -push_dir, Color(4.0, 2.9, 1.35, 1.0), 0.96)
		_vfx.spawn_hit_flare(brk_pt, Color(3.2, 2.45, 1.28, 1.0), 2.5, true, cam_basis)
		_pluck_puppet_strings(push_dir, 1.75)
		broke_armor = true
	if is_invulnerable() and not force_ult_break:
		# Invulnerable armor phase (selected heavy/rush attacks or aerial ultimate): clang off cleanly
		_invuln_clang_flash = 1.0
		var guard_pt := global_position - push_dir * (BODY_RADIUS * 0.55) + Vector3(0.0, hover_y + 1.85, 0.0)
		_sfx.play("parry_guard", 1.2, 0.08, 1.32)
		_vfx.spawn_sparks(guard_pt, -push_dir, Color(0.86, 0.95, 1.18, 1.0), 0.58)
		if tier >= 1:
			_vfx.spawn_hit_flare(guard_pt, Color(1.45, 1.75, 2.35, 1.0), 1.45, false, cam_basis)
		_pluck_puppet_strings(push_dir, 0.55)
		return "invuln"
	var punish_hit := (broke_armor or _punish_window > 0.0) and not force_ult_break and state != "stunned" and with_blood
	if punish_hit:
		dmg = roundf(dmg * (1.36 if broke_armor else 1.30))
		posture_gain = roundf(posture_gain * (1.50 if broke_armor else 1.35))
	_posture_hold = maxf(_posture_hold, 1.4 if phase2 else 1.9)
	_intro_stalk = 0.0
	_hero_pressure = minf(3.5, _hero_pressure + (0.95 if tier >= 1 else 0.60))
	if state == "orbit":
		_orbit_hits += 1
		if _orbit_hits >= 2 or tier >= 1:
			state = "chase"
			state_timer = 0.0
			_chase_time = 0.0
			attack_cooldown = 0.38
	if state == "pose_hold" and _pose_name != "wide_taunt":
		_pose_target_w = 0.0
		state = "chase"
	if dmg > 0.0:
		dmg = maxf(1.0, roundf(dmg * HERO_DMG_MULT))
	hp = maxf(0.0, hp - dmg)
	posture = minf(MAX_POSTURE, posture + posture_gain)
	hit_flash = 1.0
	recoil_timer = 0.18
	recoil_strength = 1.38 if tier >= 2 else (1.02 if tier == 1 else 0.72)
	recoil_dir = push_dir.rotated(Vector3.UP, -yaw)
	vel += push_dir * (3.1 * (1.45 if tier >= 2 else (1.2 if tier == 1 else 0.85)))
	_sfx.play_hit(tier)

	var wound := global_position - push_dir * (BODY_RADIUS * 0.42) + Vector3(randf_range(-0.32, 0.32), TARGET_HEIGHT * randf_range(0.44, 0.58), randf_range(-0.32, 0.32))
	_pluck_puppet_strings(push_dir, 1.35 if tier >= 2 else (0.95 if tier == 1 else 0.55))
	if with_blood:
		_vfx.spawn_blood_burst(wound, push_dir, tier, cam_basis, true)
	var spark_col := Color(4.0, 2.95, 1.45, 1.0) if punish_hit else (Color(3.4, 2.45, 1.25, 1.0) if tier >= 1 else Color(2.4, 1.7, 0.9, 1.0))
	_vfx.spawn_sparks(wound, -push_dir.lerp(push_dir, 0.25), spark_col, 0.46 if punish_hit else (0.22 if tier == 0 else (0.48 if tier == 1 else 0.78)))
	if tier >= 1 or punish_hit:
		_vfx.spawn_hit_flare(wound, Color(2.8, 2.25, 1.38, 1.0) if punish_hit else Color(2.4, 1.95, 1.25, 1.0), 1.9 if (tier >= 2 or punish_hit) else 1.35, tier >= 2 or punish_hit, cam_basis)
	if tier >= 2:
		_vfx.spawn_dust_ring(global_position, 0.48)

	if hp <= 0.0:
		_clear_timing_glint()
		clear_ult_visuals()
		hover_y = 0.0
		_surge_active = false
		_pending_read = ""
		_stop_blade_sweep()
		_pose_target_w = 0.0
		state = "subdued"
		defeat_cg_mode = true
		(_glint.material_override as StandardMaterial3D).albedo_color.a = 0.0
		_pluck_puppet_strings(push_dir, 1.8)
		if _aura_light:
			_aura_light.light_color = Color(0.95, 0.80, 0.52)
			_aura_light.light_energy = 1.85
		defeated.emit()
		return "armor_break" if broke_armor else ("punish" if punish_hit else "hit")

	if not phase2 and hp <= MAX_HP * 0.55:
		phase2 = true
		if _aura_light:
			_aura_light.light_color = Color(0.88, 0.62, 0.44)
			_aura_light.light_energy = 1.65
		_sfx.play("phase2", 1.8, 0.02)
		_vfx.spawn_dust_ring(global_position, 0.92)
		_vfx.spawn_floor_fracture(global_position, 2.75, 1.15, yaw, false)
		_vfx.spawn_blood_burst(global_position + Vector3(0.0, 2.1, 0.0), push_dir, 2, cam_basis, true)
		camera_punch.emit(-push_dir, 0.42, -3.2, 0.028, 0.72)
		play_showcase_pose("wide_taunt", 1.08)
		phase2_started.emit()
		return "armor_break" if broke_armor else ("punish" if punish_hit else "hit")

	if posture >= MAX_POSTURE and state != "stunned" and state != "executed":
		_clear_timing_glint()
		clear_ult_visuals()
		hover_y = 0.0
		_surge_active = false
		_pending_read = ""
		_stop_blade_sweep()
		_pose_target_w = 0.0
		state = "stunned"
		state_timer = 0.0
		state_duration = 2.15
		_sfx.play("posture_break", 2.0, 0.02)
		_vfx.spawn_dust_ring(global_position, 0.62)
		_vfx.spawn_sparks(global_position + Vector3(0.0, 1.9, 0.0), Vector3.UP, Color(3.4, 2.5, 1.3, 1.0), 0.72)
		_play_clip("kneel_enter", 0.22, true, 1.28)
		posture_broken.emit()
	return "armor_break" if broke_armor else ("punish" if punish_hit else "hit")

func tick_recoil(raw_dt: float) -> void:
	if defeat_cg_mode:
		return
	if recoil_timer > 0.0:
		recoil_timer = maxf(0.0, recoil_timer - raw_dt)
		var env := pow(recoil_timer / 0.18, 1.5)
		var is_kneeling := state in ["stunned", "subdued"]
		var vib := sin(recoil_timer * (135.0 if is_kneeling else 340.0)) * (0.042 if is_kneeling else 0.18) * recoil_strength * env
		var push_s := (0.11 if is_kneeling else 0.26) * recoil_strength * env
		model_slot.position = Vector3(recoil_dir.x * push_s + vib * 0.9, hover_y, recoil_dir.z * push_s + vib * 0.45)
		model_slot.rotation = Vector3(-recoil_dir.z * (0.032 if is_kneeling else 0.075) * recoil_strength * env, 0.0, recoil_dir.x * (0.040 if is_kneeling else 0.09) * recoil_strength * env)
	else:
		var k := 1.0 - exp(-20.0 * raw_dt)
		model_slot.position = model_slot.position.lerp(Vector3(0.0, hover_y, 0.0), k)
		model_slot.rotation = model_slot.rotation.lerp(Vector3(_bank_pitch, 0.0, _bank_roll), k)

func _spawn_fan(angles: Array, target_pos: Vector3, speed_center: float, speed_side: float) -> void:
	var flat_to := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	var base_dir := flat_to.normalized() if flat_to.length_squared() > 0.01 else Vector3(sin(yaw), 0.0, cos(yaw))
	var flash_pt := global_position + base_dir * 2.1 + Vector3(0.0, 1.75, 0.0)
	_vfx.flash_impact_light(flash_pt, Color(0.62, 0.86, 1.0), 5.6, 0.16)
	_vfx.spawn_sparks(flash_pt, base_dir, Color(1.45, 2.55, 4.85, 1.0), 0.68)
	_vfx.spawn_dust_ring(global_position + base_dir * 1.4, 0.72)
	for ang in angles:
		var d := base_dir.rotated(Vector3.UP, float(ang)).normalized()
		var spawn_p := Vector3(global_position.x + d.x * 2.55, 0.0, global_position.z + d.z * 2.55)
		_vfx.spawn_tornado(spawn_p, d * (speed_center if is_zero_approx(float(ang)) else speed_side), 42.0 if phase2 else 36.0)

func _enter_standoff_orbit() -> void:
	_exchanges_done = 0
	_exchanges_target = randi_range(2, 3) if phase2 else 2
	_orbit_hits = 0
	_orbit_after_recover = false
	_is_sprinting = false
	_foot_valid = false
	_pose_name = ""
	_pose_target_w = 0.0
	_pending_read = ""
	strafe_sign = -strafe_sign if randf() < 0.72 else strafe_sign
	state = "orbit"
	state_timer = 0.0
	state_duration = randf_range(1.3, 2.1) if phase2 else randf_range(1.8, 2.8)
	attack_cooldown = state_duration
	var wounded := _is_wounded_limp()
	_play_clip("injured" if wounded else "walk", 0.44, false, 1.12 if wounded else 0.62)

func _finish_attack_to_recover(aborted := false) -> void:
	_stop_blade_sweep()
	_clear_timing_glint()
	_surge_active = false
	var was_sig := _move_is_signature or _move_unblockable
	_move_is_signature = false
	_move_unblockable = false
	_attack_u = 1.0
	if _was_attack_invuln and not _attack_invuln_broken:
		_was_attack_invuln = false
		_punish_window = maxf(_punish_window, 1.35)
	var heavy_finisher := was_sig or attack_kind in ["cleave", "cleave_m", "delay_cleave", "delay_cleave_m", "spin", "spin_m", "leap", "meteor"]
	var chain_depth_done := _chain_depth
	var chain_bonus := float(chain_depth_done) * (0.20 if phase2 else 0.28)
	_chain_depth = 0
	_chained_entry = false
	if randf() < 0.62:
		strafe_sign = -strafe_sign
	if aborted:
		state = "chase"
		state_timer = 0.0
		_chase_time = 0.35
		_is_sprinting = _last_hero_dist > (7.2 if phase2 else 8.4)
		_pose_name = ""
		_pose_target_w = 0.0
		_foot_valid = false
		attack_cooldown = randf_range(0.54, 0.84) if phase2 else randf_range(0.76, 1.12)
		_play_clip("run" if _is_sprinting else _walk_clip(), 0.34, false, 1.04 if _is_sprinting else 0.70)
		return
	# Give the player space to read and dodge the wide lightning tornadoes before Boss closes in again
	if attack_kind == "fireball":
		state = "chase"
		state_timer = 0.0
		_chase_time = 0.20
		_is_sprinting = _last_hero_dist > 10.2
		_pose_name = ""
		_pose_target_w = 0.0
		_foot_valid = false
		_tempo_standoff = 0.72 if phase2 else 1.05
		attack_cooldown = randf_range(1.12, 1.60) if phase2 else randf_range(1.48, 2.05)
		_play_clip("run" if _is_sprinting else _walk_clip(), 0.38, false, 1.04 if _is_sprinting else 0.68)
		return
	# Honor the visible post-swing punish recovery FIRST, then smoothly transition into calm standoff orbit circling
	_exchanges_done += 2 if (chain_depth_done >= 1 or heavy_finisher) else 1
	_orbit_after_recover = _exchanges_done >= _exchanges_target
	_combo_bursts += 1 if chain_depth_done >= 1 else 0
	var breathe_beat := 0.0
	if _combo_bursts >= (2 if phase2 else 1):
		_combo_bursts = 0
		breathe_beat = randf_range(0.28, 0.54) if phase2 else randf_range(0.42, 0.76)
	state = "recover"
	state_timer = 0.0
	var show_guard := randf() < 0.20 and not _is_wounded_limp()
	var base_rec := (0.58 if heavy_finisher else 0.44) if phase2 else (0.76 if heavy_finisher else 0.56)
	if _last_swing_outcome == "parry":
		base_rec += 0.14 if phase2 else 0.20
	state_duration = (base_rec + chain_bonus * 0.65) * randf_range(0.90, 1.08)
	_pose_name = "cross_guard" if show_guard else ""
	_pose_target_w = 0.78 if show_guard else 0.0
	# Cooldown only ticks after recover finishes (in chase), keeping crisp high-tension duel rhythm
	attack_cooldown = (randf_range(0.32, 0.62) if phase2 else randf_range(0.46, 0.82)) + breathe_beat * 0.55
	_tempo_standoff = maxf(0.45 if phase2 else 0.68, breathe_beat)
	_foot_valid = false
	_play_clip("injured" if _is_wounded_limp() else "combat_idle", 0.42, false, 0.46 if _is_wounded_limp() else _idle_breath_speed())

func tick(dt: float, hero_pos: Vector3, fighting: bool, arena_r: float, hero_ctx: Dictionary = {}) -> void:
	_clock += dt
	_ult_hero_pos = hero_pos
	_gaze_target = hero_pos + Vector3(0.0, 1.56, 0.0)
	(_glint.material_override as StandardMaterial3D).albedo_color.a = 0.0

	if state == "executed":
		_update_visual_extras(dt)
		return

	if state == "subdued":
		hover_y = lerpf(hover_y, 0.0, 1.0 - exp(-12.0 * dt))
		if not defeat_cg_mode:
			_play_clip("kneel", 0.24, false, 0.36)
		_update_visual_extras(dt)
		return

	# Only count down inter-exchange attack cooldown during neutral pacing (never drain it while Boss is mid-swing or recovering)
	if state in ["idle", "chase", "orbit"]:
		attack_cooldown = maxf(0.0, attack_cooldown - dt)
	_ult_cd = maxf(0.0, _ult_cd - dt)
	_ult_invuln_timer = maxf(0.0, _ult_invuln_timer - dt)
	_punish_window = maxf(0.0, _punish_window - dt)
	_posture_hold = maxf(0.0, _posture_hold - dt)
	_sig_cue_cd = maxf(0.0, _sig_cue_cd - dt)
	_unblock_cue_cd = maxf(0.0, _unblock_cue_cd - dt)
	step_sfx_timer = maxf(0.0, step_sfx_timer - dt)
	# Hold posture steady briefly after any strike/parry and slow recovery once wounded (Sekiro vitality-posture cadence)
	if state != "stunned" and posture > 0.0 and _posture_hold <= 0.0:
		var decay_mult := 0.65 if hp <= MAX_HP * 0.50 else 1.0
		posture = maxf(0.0, posture - dt * 8.8 * decay_mult)

	var to_hero := hero_pos - global_position
	to_hero.y = 0.0
	var dist := to_hero.length()
	_last_hero_dist = dist
	if state != "snare_ult" and state != "attack":
		_bank_pitch = lerpf(_bank_pitch, 0.0, 1.0 - exp(-9.0 * dt))
	var dir_to := to_hero / maxf(0.001, dist)
	var yaw_to := atan2(dir_to.x, dir_to.z)
	var rel_ang := angle_difference(yaw, yaw_to)
	if fighting:
		_update_hero_intel(dt, hero_pos, hero_ctx, dir_to, dist, rel_ang)

	var pred_short := _predict_hero_pos(hero_pos, 0.28, arena_r) if fighting else hero_pos
	var to_pred_s := Vector3(pred_short.x - global_position.x, 0.0, pred_short.z - global_position.z)
	var pred_dist := to_pred_s.length()
	var yaw_pred := atan2(to_pred_s.x, to_pred_s.z) if pred_dist > 0.12 else yaw_to
	var radial_vel := _hero_vel_sm.dot(dir_to)
	var lateral_dir := Vector3(-dir_to.z, 0.0, dir_to.x)
	var hero_lat_sign := 1.0 if _hero_vel_sm.dot(lateral_dir) >= 0.0 else -1.0

	if state == "idle":
		_pose_name = ""
		_pose_target_w = 0.0
		_yaw_vel *= exp(-10.0 * dt)
		_bank_roll = lerpf(_bank_roll, 0.0, 1.0 - exp(-8.0 * dt))
		_play_clip("combat_idle", 0.38, false, _idle_breath_speed())
		vel *= exp(-8.0 * dt)
	elif state == "pose_hold":
		_pose_timer += dt
		vel *= exp(-12.0 * dt)
		_turn_toward(yaw_to, dt, 2.8, 12.0, false)
		var early_exit := _pose_name == "liangxiang" and dist <= 4.8 and _pose_timer >= 0.45
		if _pose_timer >= _pose_dur or early_exit:
			_pose_target_w = 0.0
			state = "chase"
			_chase_time = 0.0
			_is_sprinting = false
	elif state == "stunned":
		state_timer += dt
		_yaw_vel *= exp(-10.0 * dt)
		if _active_clip == "kneel_enter" and state_timer < 0.56 and _anim and _anim.is_playing():
			_anim.speed_scale = 1.28
		else:
			_play_clip("kneel", 0.26, false, 1.0)
		vel *= exp(-12.0 * dt)
		if state_timer >= state_duration:
			_capture_pose_xfade(0.36)
			state = "chase"
			_pose_target_w = 0.0
			_chase_time = 0.0
			_is_sprinting = false
			posture = 0.0
	elif state == "orbit":
		# Classic soulslike/samurai standoff circling breather between fierce exchanges (lets player recover stamina & heal cleanly)
		state_timer += dt
		hover_y = lerpf(hover_y, 0.0, 1.0 - exp(-10.0 * dt))
		_is_sprinting = false
		_pose_name = ""
		_pose_target_w = 0.0
		var edge_probe_o := global_position + lateral_dir * (float(strafe_sign) * 3.2)
		if Vector2(edge_probe_o.x, edge_probe_o.z).length() > arena_r - 2.3:
			strafe_sign = -strafe_sign
		var pref_r := 5.6 if phase2 else 6.4
		var rad_push := clampf((dist - pref_r) * 0.52, -0.78, 0.88)
		var move_dir_o := (lateral_dir * (float(strafe_sign) * 1.0) + dir_to * rad_push).normalized()
		# Align pelvis/feet strictly to arc travel heading so the forward walk stride never crab-slides sideways (chest/head gaze stays locked onto Hero)
		var travel_yaw := atan2(move_dir_o.x, move_dir_o.z)
		_turn_toward(travel_yaw, dt, 5.6, 18.0, true)
		var align_o := clampf(cos(angle_difference(yaw, travel_yaw)), 0.0, 1.0)
		var wounded_o := _is_wounded_limp()
		var base_rate_o := 1.12 if wounded_o else 0.62
		var rate_o := base_rate_o * lerpf(0.55, 1.0, align_o)
		_play_clip("injured" if wounded_o else "walk", 0.42, false, rate_o)
		var fb_spd := (0.57 if wounded_o else 2.52) * rate_o
		var f_spd := _sample_planted_foot_speed(dt, rate_o, fb_spd)
		var max_o := (0.92 if wounded_o else 3.10) * rate_o
		var body_fwd_o := Vector3(sin(yaw), 0.0, cos(yaw))
		var g_spd := clampf(f_spd, 0.0, max_o) * smoothstep(0.18, 0.92, align_o)
		vel = vel.lerp(body_fwd_o * g_spd, 1.0 - exp(-24.0 * dt))
		var hero_rushed := state_timer >= 1.15 and dist <= 3.15
		if state_timer >= state_duration or hero_rushed:
			state = "chase"
			state_timer = 0.0
			_chase_time = 0.0
			_foot_valid = false
			attack_cooldown = 0.32 if hero_rushed else randf_range(0.48, 0.82)
	elif state == "chase":
		_tempo_standoff = maxf(0.0, _tempo_standoff - dt)
		_chase_time += dt
		_intro_stalk = maxf(0.0, _intro_stalk - dt)
		# Purposeful transition from towering slow stalk into pressing run whenever Hero tries to kite or space far away
		var run_delay := 0.72 if phase2 else 1.15
		var run_enter_dist := (6.2 if radial_vel > 1.5 else 7.4) if phase2 else (7.0 if radial_vel > 1.7 else 8.6)
		if not _is_sprinting:
			if dist > 11.4 or (_intro_stalk <= 0.0 and _tempo_standoff <= 0.0 and ((_chase_time >= run_delay and dist > run_enter_dist) or (attack_cooldown <= 0.05 and dist > 7.8))):
				_is_sprinting = true
				_foot_valid = false
		elif dist <= 4.25:
			_is_sprinting = false
			_chase_time = 0.0
			_foot_valid = false
		var sprinting := _is_sprinting
		var wounded := _is_wounded_limp()
		var walk_name := "injured" if wounded else "walk"
		# Subtle hysteresis prevents close-range idle/walk jitter when hovering right on the spacing threshold
		var stand_band := 3.45 if attack_cooldown <= 0.1 else 4.05
		if dist > stand_band:
			_is_pivoting = false
			# Cut off Hero's circling angle & stay clear of courtyard outer walls while keeping body heading glued to forward stride vector
			var lat_spd := _hero_vel_sm.dot(lateral_dir)
			if not sprinting and absf(lat_spd) > 2.2 and dist < 7.8:
				strafe_sign = 1.0 if lat_spd > 0.0 else -1.0
			var edge_probe := global_position + lateral_dir * (float(strafe_sign) * 3.0)
			if Vector2(edge_probe.x, edge_probe.z).length() > arena_r - 2.0:
				strafe_sign = -strafe_sign
			var aim_dir := (to_pred_s.normalized() if (sprinting and pred_dist > 0.5) else dir_to)
			var stalk_ang := (float(strafe_sign) * (0.36 if _tempo_standoff > 0.0 else 0.22)) if (not sprinting and dist > 4.2 and dist < 10.6) else 0.0
			var move_dir := aim_dir.rotated(Vector3.UP, stalk_ang)
			var move_yaw := atan2(move_dir.x, move_dir.z)
			_turn_toward(move_yaw, dt, 7.2 if sprinting else 5.8, 24.0, true)
			var align_c := clampf(cos(angle_difference(yaw, move_yaw)), 0.0, 1.0)
			var base_rate := (0.94 if phase2 else 0.86) if sprinting else ((1.38 if phase2 else 1.24) if wounded else (0.76 if attack_cooldown <= 0.12 else 0.64))
			var rate := base_rate * lerpf(0.55, 1.0, align_c)
			_play_clip("run" if sprinting else walk_name, 0.34, false, rate)
			var fallback_spd := (8.65 if sprinting else (0.57 if wounded else 2.52)) * rate
			var foot_spd := _sample_planted_foot_speed(dt, rate, fallback_spd)
			var max_c := (10.4 if sprinting else (0.92 if wounded else 3.10)) * rate
			var ground_spd := clampf(foot_spd, 0.0, max_c) * smoothstep(0.18, 0.92, align_c)
			var body_fwd := Vector3(sin(yaw), 0.0, cos(yaw))
			vel = vel.lerp(body_fwd * ground_spd, 1.0 - exp(-(28.0 if sprinting else 24.0) * dt))
		else:
			_turn_toward(yaw_to, dt, 5.4, 22.0, true)
			_foot_valid = false
			vel *= exp(-18.0 * dt)
			if vel.length_squared() < 0.0036:
				vel = Vector3.ZERO
			if not _is_pivoting and absf(_yaw_vel) > 0.72:
				_is_pivoting = true
			elif _is_pivoting and absf(_yaw_vel) < 0.38:
				_is_pivoting = false
			if _is_pivoting:
				_play_clip(walk_name, 0.32, false, clampf(absf(_yaw_vel) * 0.30, 0.36, 0.68))
			else:
				_play_clip("injured" if wounded else "combat_idle", 0.40, false, 0.38 if wounded else _idle_breath_speed())

		var triggered := false
		var read_gate := 0.34 if (_pending_read == "drink" and dist <= 6.2) else 0.20
		if fighting and _pending_read != "" and _read_delay <= 0.0 and _tempo_standoff <= 0.0 and attack_cooldown <= read_gate:
			var dodge_ang := angle_difference(yaw, atan2(_hero_dodge_dir.x, _hero_dodge_dir.z)) if _pending_read == "dodge_side" else rel_ang
			var react_move := _pick_read_response(_pending_read, dist, pred_dist, dodge_ang)
			if react_move != "":
				_foot_valid = false
				_chase_time = 0.0
				_is_sprinting = false
				_tempo_standoff = 0.0
				_read_cd = 1.95 if phase2 else 2.65
				var side_pref := _best_step_side(hero_lat_sign, dir_to, arena_r) if react_move == "step_slash" else (1.0 if dodge_ang >= 0.0 else -1.0)
				_start_move(react_move, false, side_pref)
				triggered = true
		var can_engage := _intro_stalk <= 0.0 or dist <= 5.8
		if not triggered and fighting and can_engage and attack_cooldown <= 0.0 and dist <= 22.0:
			var chosen := _pick_move(dist, pred_dist, rel_ang)
			if chosen != "":
				_foot_valid = false
				_chase_time = 0.0
				_is_sprinting = false
				var side_pref := _best_step_side(hero_lat_sign, dir_to, arena_r) if chosen == "step_slash" else (1.0 if rel_ang >= 0.0 else -1.0)
				_start_move(chosen, false, side_pref)
	elif state == "pull_cue":
		state_timer += dt
		_turn_toward(yaw_pred, dt, 7.6 if _chained_entry else 6.8, 26.0, true)
		vel *= exp(-5.2 * dt)
		if state_timer >= _pull_dur:
			state_timer = 0.0
			var pre_started := (step_mask & 2048) != 0
			step_mask = 0
			_pull_fade = 1.0
			if attack_kind == "snare_ult":
				state = "snare_ult"
				ult_invulnerable = true
				_ult_cd = 15.5 if phase2 else 18.5
				_ult_lane_mode = 0
				_ult_lane_t = 0.0
				_ult_cage_active = false
				_ult_cage_t = 0.0
				ult_tethers = 0
				_ult_anchors.clear()
				for i in 6:
					var a := (float(i) / 6.0) * TAU + 0.28
					_ult_anchors.append(Vector3(cos(a) * 10.6, 0.0, sin(a) * 10.6))
				_play_clip("ult_jump", 0.22, true, 1.08)
				_twang_cued_strings(["leftleg", "rightleg", "spine2", "head"], 0.72)
				_sfx.play("phase2", 0.8, 0.06)
				ult_started.emit()
			else:
				state = "attack"
				_pose_target_w = 0.0
				state_duration = float(_clip_lens.get(_attack_clip, 1.4))
				if not pre_started:
					var blend_t := 0.28
					_pace_sm = _attack_pace_mult(attack_kind, 0.0)
					_play_clip(_attack_clip, blend_t, true, clip_speed * _pace_sm)
	elif state == "snare_ult":
		# Signature marionette ultimate: 《悬丝天罗 · 悬空掠斩》
		# 100% pure native Basic_Jump / Spin / Combo mocap — zero mid-air running, zero rubber-clay limb warping:
		# ult_jump deep crouch launch -> ult_ascend wire-hoisted regal soar -> ult_glide banked swoop arc -> spin zip-slash 1
		# -> ult_glide_m mirrored swoop arc -> combo_m zip-slash 2 -> ult_hover towering suspended verdict inside silk veil
		# -> ult_drop rapid dive -> ult_land heavy crouch impact & stand-up into combat_idle
		state_timer += dt
		vel = Vector3.ZERO
		ult_invulnerable = (step_mask & 1024) == 0
		if state_timer < 0.42:
			# Beat 0: Native Basic_Jump squat coil & explosive launch off the courtyard bricks
			var push := _smooth01((state_timer - 0.30) / 0.12)
			hover_y = lerpf(0.0, 0.24, push)
			_bank_roll = lerpf(_bank_roll, 0.0, 1.0 - exp(-10.0 * dt))
			_bank_pitch = lerpf(_bank_pitch, 0.07 * (1.0 - push), 1.0 - exp(-10.0 * dt))
			_turn_toward(yaw_to, dt, 6.8, 22.0, false)
			if (step_mask & 1) == 0 and state_timer >= 0.32:
				step_mask |= 1
				_vfx.spawn_dust_ring(global_position, 0.92)
				_sfx.play("boss_step", 1.2, 0.06)
				_twang_cued_strings(["head", "spine2", "lefthand", "righthand", "leftleg", "rightleg"], 0.92)
				camera_punch.emit(Vector3.DOWN, 0.16, -1.1, 0.008, 0.28)
		elif state_timer < 1.18:
			# Beat 1: Majestic vertical wire-hoisted levitation (Basic_Jump soaring ascent frame arc — legs gracefully trailing, zero running!)
			var au := clampf((state_timer - 0.42) / 0.76, 0.0, 1.0)
			var rise_e := 1.0 - pow(1.0 - au, 2.35)
			hover_y = lerpf(hover_y, lerpf(0.24, 1.92, rise_e), 1.0 - exp(-11.0 * dt))
			_bank_roll = lerpf(_bank_roll, sin(au * PI) * -0.045, 1.0 - exp(-6.5 * dt))
			_bank_pitch = lerpf(_bank_pitch, lerpf(-0.12, -0.06, au), 1.0 - exp(-7.0 * dt))
			_turn_toward(yaw_to, dt, 5.8, 18.0, false)
			_play_clip("ult_ascend", 0.24, false, 0.05)
			if (step_mask & 2) == 0:
				step_mask |= 2
				_pull_profile = {"lift": 1.28, "roll": 0.18, "pitch": -0.36, "yaw_kick": 0.14, "keys": ["head", "spine2", "lefthand", "righthand"]}
				_pull_fade = 1.0
			if (step_mask & 4) == 0 and state_timer >= 0.78:
				step_mask |= 4
				_pull_profile = {"lift": 1.32, "roll": -0.18, "pitch": -0.40, "yaw_kick": -0.16, "keys": ["head", "spine2", "righthand"]}
				_pull_fade = 1.0
				_twang_cued_strings(["head", "spine2", "righthand", "lefthand"], 0.76)
				_sfx.play("parry_perfect", -10.8, 0.18)
		elif state_timer < 1.78:
			# Beat 2: Wire-towed banked parabolic glide onto predictive silk lane 1 (Basic_Jump apex hang — zero knee pumping)
			if (step_mask & 8) == 0:
				step_mask |= 8
				_begin_ult_lane(_predict_hero_pos(hero_pos, 0.28, arena_r), 0.30)
			_ult_lane_t = clampf((state_timer - 1.18) / 0.60, 0.0, 1.0)
			if (_glint_mask & 1) == 0 and state_timer >= 1.34:
				_glint_mask |= 1
				_spawn_timing_glint(3, 0.46, true)
			var ge := _smooth01((state_timer - 1.18) / 0.42)
			_play_clip("ult_glide", 0.28, false, 0.05)
			var arc_bump := sin(ge * PI) * 0.42
			var lateral := (_ult_lane_a - _ult_lane_from).cross(Vector3.UP)
			var lat_off := (lateral.normalized() * sin(ge * PI) * 0.92) if lateral.length_squared() > 0.04 else Vector3.ZERO
			global_position = _ult_lane_from.lerp(_ult_lane_a, ge) + lat_off
			hover_y = lerpf(hover_y, lerpf(_ult_lane_y0, 1.26, ge) + arc_bump, 1.0 - exp(-11.0 * dt))
			_bank_roll = lerpf(_bank_roll, -0.22 * sin(ge * PI), 1.0 - exp(-8.5 * dt))
			_bank_pitch = lerpf(_bank_pitch, lerpf(0.14, 0.22, _smooth01((_ult_lane_t - 0.50) / 0.40)), 1.0 - exp(-8.5 * dt))
			var lane_yaw := atan2(_ult_lane_b.x - _ult_lane_a.x, _ult_lane_b.z - _ult_lane_a.z)
			_turn_toward(lane_yaw, dt, 10.5, 32.0, false)
		elif state_timer < 2.10:
			# Beat 3: Pure native mocap spinning zip-slash 1
			var prev_p := global_position
			var ldir := (_ult_lane_b - _ult_lane_a).normalized()
			if (step_mask & 16) == 0:
				step_mask |= 16
				_ult_lane_mode = 2
				_play_clip("spin", 0.18, true, 1.58)
				_sfx.play("boss_slash_heavy", 1.2, 0.06)
				_trigger_arc(Color.WHITE, Color.BLACK, 0.30, 0.90, 3)
				camera_punch.emit(ldir, 0.30, -2.4, 0.026, 0.46)
			var zu := clampf((state_timer - 1.78) / 0.32, 0.0, 1.0)
			var ze := 1.0 - pow(1.0 - zu, 2.15)
			global_position = _ult_lane_a.lerp(_ult_lane_b, ze)
			hover_y = lerpf(hover_y, lerpf(1.16, 0.28, sin(zu * PI)), 1.0 - exp(-14.5 * dt))
			_bank_roll = lerpf(_bank_roll, 0.18 * sin(zu * PI), 1.0 - exp(-12.0 * dt))
			_bank_pitch = lerpf(_bank_pitch, 0.18 * sin(zu * PI), 1.0 - exp(-12.0 * dt))
			var lyaw := atan2(ldir.x, ldir.z)
			yaw = lerp_angle(yaw, lyaw, 1.0 - exp(-16.0 * dt))
			ult_line_hit.emit(prev_p, global_position + ldir * 0.9, 2.25, 40.0 if phase2 else 34.0, ldir)
			if state != "snare_ult":
				return
			for gi in 3:
				if (_ult_gouge_mask & (1 << gi)) == 0 and zu >= 0.18 + float(gi) * 0.28:
					_ult_gouge_mask |= (1 << gi)
					_vfx.spawn_floor_gouge(global_position, 2.65, lyaw, 0.88)
					_vfx.spawn_sparks(global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP, Color(3.6, 2.8, 1.6, 1.0), 0.44)
		elif state_timer < 2.72:
			# Beat 4: Mirrored wire-towed banked glide onto predictive silk lane 2 (ult_glide_m — left blade raised skyward)
			if (step_mask & 32) == 0:
				step_mask |= 32
				_begin_ult_lane(_predict_hero_pos(hero_pos, 0.28, arena_r), -0.56)
			_ult_lane_t = clampf((state_timer - 2.10) / 0.62, 0.0, 1.0)
			if (_glint_mask & 2) == 0 and state_timer >= 2.28:
				_glint_mask |= 2
				_spawn_timing_glint(3, 0.46, true)
			var ge := _smooth01((state_timer - 2.10) / 0.42)
			_play_clip("ult_glide_m", 0.28, false, 0.05)
			var arc_bump := sin(ge * PI) * 0.50
			var lateral := (_ult_lane_a - _ult_lane_from).cross(Vector3.UP)
			var lat_off := (-lateral.normalized() * sin(ge * PI) * 0.92) if lateral.length_squared() > 0.04 else Vector3.ZERO
			global_position = _ult_lane_from.lerp(_ult_lane_a, ge) + lat_off
			hover_y = lerpf(hover_y, lerpf(_ult_lane_y0, 1.32, ge) + arc_bump, 1.0 - exp(-11.0 * dt))
			_bank_roll = lerpf(_bank_roll, 0.22 * sin(ge * PI), 1.0 - exp(-8.5 * dt))
			_bank_pitch = lerpf(_bank_pitch, lerpf(0.13, 0.22, _smooth01((_ult_lane_t - 0.50) / 0.40)), 1.0 - exp(-8.5 * dt))
			var lane_yaw := atan2(_ult_lane_b.x - _ult_lane_a.x, _ult_lane_b.z - _ult_lane_a.z)
			_turn_toward(lane_yaw, dt, 10.5, 32.0, false)
		elif state_timer < 3.04:
			# Beat 5: Pure native mirrored combo zip-slash 2
			var prev_p := global_position
			var ldir := (_ult_lane_b - _ult_lane_a).normalized()
			if (step_mask & 64) == 0:
				step_mask |= 64
				_ult_lane_mode = 2
				_play_clip("combo_m" if _clip_lens.has("combo_m") else "combo", 0.18, true, 1.62)
				_sfx.play("boss_slash_heavy", 1.5, 0.04)
				_trigger_arc(Color.WHITE, Color.BLACK, 0.30, 0.95, 3)
				camera_punch.emit(ldir, 0.34, -2.7, -0.028, 0.52)
			var zu := clampf((state_timer - 2.72) / 0.32, 0.0, 1.0)
			var ze := 1.0 - pow(1.0 - zu, 2.15)
			global_position = _ult_lane_a.lerp(_ult_lane_b, ze)
			hover_y = lerpf(hover_y, lerpf(1.20, 0.26, sin(zu * PI)), 1.0 - exp(-14.5 * dt))
			_bank_roll = lerpf(_bank_roll, -0.18 * sin(zu * PI), 1.0 - exp(-12.0 * dt))
			_bank_pitch = lerpf(_bank_pitch, 0.18 * sin(zu * PI), 1.0 - exp(-12.0 * dt))
			var lyaw := atan2(ldir.x, ldir.z)
			yaw = lerp_angle(yaw, lyaw, 1.0 - exp(-16.0 * dt))
			ult_line_hit.emit(prev_p, global_position + ldir * 0.9, 2.25, 46.0 if phase2 else 38.0, ldir)
			if state != "snare_ult":
				return
			for gi in 3:
				if (_ult_gouge_mask & (1 << gi)) == 0 and zu >= 0.18 + float(gi) * 0.28:
					_ult_gouge_mask |= (1 << gi)
					_vfx.spawn_floor_gouge(global_position, 2.75, lyaw, 0.94)
					_vfx.spawn_sparks(global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP, Color(3.6, 2.6, 1.4, 1.0), 0.48)
		elif state_timer < 3.92:
			# Beat 6: Towering serene wire-suspended deity hover inside the tightening golden silk veil (zero leg cycling!)
			if (step_mask & 128) == 0:
				step_mask |= 128
				_ult_lane_mode = 0
				_ult_cage_active = true
				_ult_cage_from = global_position
				_ult_cage_y0 = hover_y
				_ult_cage_center = _predict_hero_pos(hero_pos, 0.22, 11.6)
				_pull_profile = {"lift": 1.32, "roll": -0.18, "pitch": -0.38, "yaw_kick": -0.14, "keys": ["head", "spine2", "lefthand", "righthand"]}
				_pull_fade = 1.0
				_twang_cued_strings(["head", "spine2", "lefthand", "righthand"], 0.82)
				_sfx.play("boss_slam", -1.5, 0.10)
				_sfx.play("parry_perfect", -6.0, 0.18)
				_vfx.spawn_dust_ring(_ult_cage_center, 0.65)
				for si in 4:
					var sa := (float(si) / 4.0) * TAU
					var sp := _ult_cage_center + Vector3(cos(sa) * 4.1, 0.0, sin(sa) * 4.1)
					_vfx.spawn_floor_gouge(sp, 0.95, sa, 0.52)
			if (step_mask & 256) == 0 and state_timer >= 3.46:
				step_mask |= 256
				_pull_profile = {"lift": 1.40, "roll": 0.16, "pitch": -0.44, "yaw_kick": 0.14, "keys": ["head", "spine2", "righthand"]}
				_pull_fade = 1.0
				_twang_cued_strings(["head", "spine2", "righthand"], 0.86)
				_sfx.play("parry_perfect", -10.0, 0.22)
			var cu := clampf((state_timer - 3.04) / 0.88, 0.0, 1.0)
			if (_glint_mask & 4) == 0 and state_timer >= 3.42:
				_glint_mask |= 4
				_spawn_timing_glint(3, 0.50, true, _ult_cage_center + Vector3(0.0, 1.65, 0.0), 3.15)
			_play_clip("ult_hover", 0.30, false, 0.04)
			var ce := _smooth01(clampf(cu / 0.68, 0.0, 1.0))
			_ult_cage_t = cu
			_ult_cage_r = lerpf(4.35, 3.55, 1.0 - pow(1.0 - cu, 1.8))
			global_position = _ult_cage_from.lerp(_ult_cage_center, ce)
			var float_bob := sin(cu * TAU) * 0.09
			hover_y = lerpf(hover_y, lerpf(_ult_cage_y0, 2.34, ce) + float_bob, 1.0 - exp(-9.0 * dt))
			_bank_roll = lerpf(_bank_roll, sin(cu * PI) * -0.04, 1.0 - exp(-6.0 * dt))
			_bank_pitch = lerpf(_bank_pitch, lerpf(-0.11, -0.05, cu), 1.0 - exp(-6.5 * dt))
			_turn_toward(yaw_to, dt, 6.2, 20.0, false)
		elif state_timer < 4.90:
			# Beat 7: Emit cage snap once aloft; if Hero escaped, dive with native ult_drop into weighty ult_land crouch & stand-up
			if (step_mask & 512) == 0:
				step_mask |= 512
				var center := _ult_cage_center
				var rad := _ult_cage_r
				_ult_cage_y0 = hover_y
				_ult_cage_active = false
				_ult_cage_t = 0.0
				_ult_lane_mode = 0
				_ult_lane_t = 0.0
				ult_cage_snap.emit(center, rad)
				if state != "snare_ult":
					return
				_ult_anchors.clear()
				ult_tethers = 0
				_play_clip("ult_drop", 0.14, true, 0.70)
			if state_timer < 4.18:
				var du := clampf((state_timer - 3.92) / 0.26, 0.0, 1.0)
				hover_y = lerpf(_ult_cage_y0, 0.0, pow(du, 2.25))
				_bank_roll = lerpf(_bank_roll, 0.0, 1.0 - exp(-14.0 * dt))
				_bank_pitch = lerpf(_bank_pitch, 0.14 * sin(du * PI), 1.0 - exp(-12.0 * dt))
			else:
				hover_y = 0.0
				_bank_roll = lerpf(_bank_roll, 0.0, 1.0 - exp(-14.0 * dt))
				_bank_pitch = lerpf(_bank_pitch, 0.0, 1.0 - exp(-12.0 * dt))
				if (step_mask & 1024) == 0:
					step_mask |= 1024
					ult_invulnerable = false
					_play_clip("ult_land", 0.10, true, 1.72)
					_sfx.play("boss_slam", 2.3, 0.02)
					_vfx.spawn_floor_fracture(global_position, 3.65, 1.38, yaw, true)
					_vfx.spawn_dust_ring(global_position, 1.08)
					_vfx.spawn_sparks(global_position + Vector3(0.0, 0.30, 0.0), Vector3.UP, Color(3.4, 2.3, 1.0, 1.0), 0.68)
					camera_punch.emit(Vector3.DOWN, 0.54, -3.8, 0.032, 0.88)
		else:
			hover_y = 0.0
			_bank_roll = 0.0
			_bank_pitch = 0.0
			ult_invulnerable = false
			_ult_anchors.clear()
			_play_clip("injured" if _is_wounded_limp() else "combat_idle", 0.42, false, 0.48 if _is_wounded_limp() else 0.95)
			state = "recover"
			state_timer = 0.0
			state_duration = 1.25
			attack_cooldown = 1.35
			_orbit_after_recover = true
			ult_tethers = 0
	elif state == "attack":
		state_timer += dt
		var cur_t := _anim.current_animation_position if (_anim and _anim.is_playing()) else state_duration
		var u := clampf(cur_t / maxf(0.01, state_duration), 0.0, 1.0)
		_attack_u = u
		_update_attack_invuln_state()
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var mir := _attack_clip.ends_with("_m")
		var main_hand := 2 if mir else 1
		var ms := -1.0 if mir else 1.0
		var air_glide := attack_kind == "leap" and u >= 0.14 and u < 0.58
		var drag := 0.55 if air_glide else (3.6 if attack_kind == "step_slash" and u < 0.42 else 4.7)
		if _surge_active:
			_surge_t += dt
			var su := clampf(_surge_t / _surge_dur, 0.0, 1.0)
			vel = _surge_start_vel.lerp(_surge_target_vel, _smooth01(su))
			if su >= 1.0:
				_surge_active = false
		else:
			vel *= exp(-drag * dt)
		var want_bank := (-0.13 * ms * sin(clampf(u / 0.48, 0.0, 1.0) * PI)) if attack_kind == "step_slash" else clampf(-_yaw_vel * 0.016, -0.045, 0.045)
		_bank_roll = lerpf(_bank_roll, want_bank, 1.0 - exp(-9.5 * dt))
		var fwd_spd := vel.dot(fwd)
		var want_pitch := clampf((fwd_spd - 4.0) * 0.0052, 0.0, 0.072) if not air_glide else 0.0
		_bank_pitch = lerpf(_bank_pitch, want_pitch, 1.0 - exp(-9.5 * dt))
		if _anim and _anim.is_playing():
			var pace_tgt := _attack_pace_mult(attack_kind, u)
			# Asymmetric kinetic tracking: snap instantaneously into decisive strike acceleration, settle smoothly into heavy follow-through
			var pace_rate := 56.0 if pace_tgt > _pace_sm else 16.5
			_pace_sm = lerpf(_pace_sm, pace_tgt, 1.0 - exp(-pace_rate * dt))
			_anim.speed_scale = clip_speed * _pace_sm

		var aborted_now := false
		match attack_kind:
			"slash_a", "slash_a_m", "step_slash":
				# Diagonal strike 1 peaks at u=0.66; slight -0.25*ms yaw bias pulls the sweeping curved blade straight through Hero's torso
				var aim_a := wrapf(yaw_pred - 0.25 * ms, -PI, PI)
				if u < 0.54:
					_turn_toward(aim_a, dt, 10.2 if attack_kind == "step_slash" else 9.0, 34.0, false)
				elif u < 0.63:
					_turn_toward(aim_a, dt, 2.8, 18.0, false)
				if attack_kind == "step_slash" and (step_mask & 16) == 0:
					step_mask |= 16
					var slip_fwd := _calibrated_rush(pred_dist, 3.6, 3.6, 1.8, 7.2, 0.52)
					_launch_surge(right * (-ms * 8.6) + fwd * slip_fwd, 0.070)
					_vfx.spawn_dust_ring(global_position, 0.45)
					_sfx.play("boss_step", -4.2, 0.18)
				if (step_mask & 32) == 0 and u >= (0.30 if attack_kind == "step_slash" else 0.37):
					step_mask |= 32
					var p_aim := _predict_hero_pos(hero_pos, 0.14, arena_r)
					var pd := Vector2(p_aim.x - global_position.x, p_aim.z - global_position.z).length()
					var rush := _calibrated_rush(pd, 2.22, drag, 4.8, 25.0 if attack_kind == "step_slash" else (18.2 if phase2 else 15.6), 0.56)
					_launch_surge(fwd * rush, 0.042)
				if (step_mask & 1) == 0 and u >= 0.46:
					step_mask |= 1
					_sfx.play("boss_slash", 0.3, 0.05)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.20, 0.72, main_hand)
					_begin_blade_sweep(3, 17.0 if phase2 else 13.0, fwd)
				if (step_mask & 2) == 0 and u >= 0.65:
					step_mask |= 2
					var imp := global_position + fwd * 2.35
					_vfx.spawn_sparks(imp + Vector3(0.0, 1.15, 0.0), fwd, Color(3.8, 2.3, 0.88, 1.0), 0.44)
					camera_punch.emit(-fwd, 0.18, -1.3, 0.016 * ms, 0.30)
				if u >= 0.82:
					_stop_blade_sweep()
			"slash_b", "slash_b_m", "lunge_slash":
				# Razor chest-high horizontal execution slice peaks dead-center at u=0.50 (70+ m/s)
				var aim_b := wrapf(yaw_pred - 0.08 * ms, -PI, PI)
				if u < 0.43:
					_turn_toward(aim_b, dt, 10.6 if attack_kind == "lunge_slash" else 9.2, 34.0, false)
				elif u < 0.50:
					_turn_toward(aim_b, dt, 3.0, 20.0, false)
				if (step_mask & 32) == 0 and u >= (0.14 if attack_kind == "lunge_slash" else 0.22):
					step_mask |= 32
					var p_aim := _predict_hero_pos(hero_pos, 0.15, arena_r)
					var pd := Vector2(p_aim.x - global_position.x, p_aim.z - global_position.z).length()
					var rush := _calibrated_rush(pd, 2.28, drag, 12.5 if attack_kind == "lunge_slash" else 5.0, 37.0 if attack_kind == "lunge_slash" else (20.2 if phase2 else 17.4), 0.52)
					_launch_surge(fwd * rush, 0.042)
					if attack_kind == "lunge_slash":
						_vfx.spawn_dust_ring(global_position, 0.62)
				if (step_mask & 1) == 0 and u >= 0.35:
					step_mask |= 1
					_sfx.play("boss_slash_heavy", 0.6, 0.04)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.22, 0.78, 3)
					_begin_blade_sweep(3, 20.0 if phase2 else 16.0, fwd)
				if (step_mask & 2) == 0 and u >= 0.51:
					step_mask |= 2
					var imp := global_position + fwd * 2.55
					_vfx.spawn_dust_ring(imp, 0.54)
					_vfx.spawn_floor_gouge(imp, 2.45, yaw + 0.28 * ms, 0.82)
					_vfx.spawn_sparks(imp + Vector3(0.0, 0.98, 0.0), fwd, Color(4.0, 2.1, 0.72, 1.0), 0.60)
					camera_punch.emit(-fwd, 0.28, -2.1, -0.024 * ms, 0.48)
				if u >= 0.68:
					_stop_blade_sweep()
			"cleave", "cleave_m", "delay_cleave", "delay_cleave_m", "draw_dash":
				# Guillotine twin-blade overhead smash peaks at u=0.51 (84.5 m/s) — surge drives into the chop, impact slams at u=0.52
				if u < 0.465:
					var max_r := 7.6 if (attack_kind.begins_with("delay_cleave") and u > 0.20 and u < 0.42) else (11.0 if attack_kind == "draw_dash" else 9.0)
					_turn_toward(yaw_pred, dt, max_r, 34.0, false)
				elif u < 0.51:
					_turn_toward(yaw_pred, dt, 2.8, 18.0, false)
				if attack_kind.begins_with("delay_cleave") and (step_mask & 16) == 0 and u >= 0.24:
					step_mask |= 16
					_twang_cued_strings(_pull_profile.get("keys", []) as Array, 0.46)
				if (step_mask & 32) == 0 and u >= (0.22 if attack_kind == "draw_dash" else 0.33):
					step_mask |= 32
					var p_aim := _predict_hero_pos(hero_pos, 0.16, arena_r)
					var pd := Vector2(p_aim.x - global_position.x, p_aim.z - global_position.z).length()
					var rush := _calibrated_rush(pd, 2.28, drag, 13.0 if attack_kind == "draw_dash" else 5.4, 38.0 if attack_kind == "draw_dash" else (21.5 if phase2 else 18.2), 0.52)
					_launch_surge(fwd * rush, 0.042)
					if attack_kind == "draw_dash":
						_vfx.spawn_dust_ring(global_position, 0.58)
				var cleave_glint_u := (0.22 + _delay_jitter) if attack_kind.begins_with("delay_cleave") else 0.14
				if (_move_is_signature or _move_unblockable) and (_glint_mask & 1) == 0 and u >= cleave_glint_u:
					_glint_mask |= 1
					_spawn_timing_glint(3, 0.44 if attack_kind.begins_with("delay_cleave") else 0.42, _move_unblockable)
					if _move_unblockable:
						_sfx.play("boss_step", 2.0, 0.03, 1.65)
				if (step_mask & 1) == 0 and u >= 0.42:
					step_mask |= 1
					if attack_kind.begins_with("delay_cleave"):
						_twang_cued_strings(_pull_profile.get("keys", []) as Array, 0.92)
					var lethal_cue := _move_is_signature or _move_unblockable
					_sfx.play("boss_slash_heavy", 1.5 if lethal_cue else 0.85, 0.04)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.20, 0.84, 3)
					var cleave_dmg := (58.0 if phase2 else 50.0) if (lethal_cue and attack_kind.begins_with("delay_cleave")) else ((54.0 if phase2 else 46.0) if lethal_cue else (25.0 if phase2 else 20.0))
					_begin_blade_sweep(3, cleave_dmg, fwd)
				if (step_mask & 2) == 0 and u >= 0.52:
					step_mask |= 2
					vel *= 0.26
					var imp := global_position + fwd * 2.55
					_sfx.play("boss_slam", 0.95, 0.04)
					_vfx.spawn_dust_ring(imp, 0.84)
					_vfx.spawn_sparks(imp + Vector3(0.0, 0.30, 0.0), fwd, Color(3.6, 2.1, 0.80, 1.0), 0.58)
					_vfx.spawn_floor_fracture(imp, 2.25, 1.12, yaw, true)
					camera_punch.emit(-fwd, 0.34, -2.5, 0.026 * ms, 0.62)
					if phase2 and (attack_kind == "cleave" or attack_kind == "cleave_m"):
						var lead_p := _predict_hero_pos(hero_pos, clampf(dist / 12.2, 0.14, 0.42), arena_r)
						_spawn_fan([-0.58, 0.58], lead_p, 12.2, 11.8)
				if u >= 0.59:
					_stop_blade_sweep()
			"combo", "combo_m", "feint_slash":
				# Authentic 3-beat flowing sword phrase aligned to real velocity peaks at u=0.28, u=0.52 & u=0.80
				if u < 0.22:
					_turn_toward(wrapf(yaw_pred - 0.24 * ms, -PI, PI), dt, 8.2, 28.0, false)
				elif u > 0.35 and u < 0.47:
					_turn_toward(wrapf(yaw_pred - 0.08 * ms, -PI, PI), dt, 8.6, 30.0, false)
				elif u > 0.59 and u < 0.74:
					_turn_toward(wrapf(yaw_pred + 0.24 * ms, -PI, PI), dt, 8.4, 28.0, false)
				# Hit 1 (peak u=0.28)
				if (step_mask & 1) == 0 and u >= 0.17:
					step_mask |= 1
					var rush1 := _calibrated_rush(pred_dist, 2.40, drag, 3.0, 15.0 if attack_kind == "feint_slash" else 12.4, 0.66)
					_launch_surge(fwd * rush1, 0.058)
					_sfx.play("boss_slash", 0.2, 0.05)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.19, 0.70, main_hand)
					_begin_blade_sweep(3, 14.0 if phase2 else 11.0, fwd)
				if (step_mask & 2) == 0 and u >= 0.28:
					step_mask |= 2
					var p1 := global_position + fwd * 2.25
					_vfx.spawn_sparks(p1 + Vector3(0.0, 1.20, 0.0), fwd, Color(4.0, 2.3, 0.82, 1.0), 0.46)
				if u >= 0.35 and u < 0.46:
					_stop_blade_sweep()
				# Mid-phrase whiff check 1 before Hit 2
				if (step_mask & 512) == 0 and u >= 0.39:
					step_mask |= 512
					if not _swing_connected and pred_dist > 6.6:
						if fighting and pred_dist <= 9.6 and randf() < (0.66 if phase2 else 0.48):
							_start_move("lunge_slash" if randf() < 0.55 else "draw_dash", true, 1.0 if rel_ang >= 0.0 else -1.0)
						else:
							_finish_attack_to_recover(true)
						aborted_now = true
				# Hit 2 (chest-high horizontal rip, peak u=0.52)
				if not aborted_now:
					if (step_mask & 16) == 0 and u >= 0.40:
						step_mask |= 16
						_swing_connected = false
						_pull_profile = _make_pull_profile("combo_2")
						_pull_fade = 1.0
						_twang_cued_strings(_pull_profile.get("keys", []) as Array, 0.54)
						var rush2 := _calibrated_rush(pred_dist, 2.45, drag, 3.2, 14.8, 0.64)
						_launch_surge(fwd * rush2, 0.058)
					if (step_mask & 4) == 0 and u >= 0.46:
						step_mask |= 4
						_sfx.play("boss_slash_heavy", 0.55, 0.04)
						_trigger_arc(Color.WHITE, Color.BLACK, 0.19, 0.78, 3)
						_begin_blade_sweep(3, 18.0 if phase2 else 14.0, fwd)
					if (step_mask & 8) == 0 and u >= 0.53:
						step_mask |= 8
						var p2 := global_position + fwd * 2.45
						_vfx.spawn_dust_ring(p2, 0.50)
						_vfx.spawn_floor_gouge(p2, 2.30, yaw + 0.30 * ms, 0.76)
						_vfx.spawn_sparks(p2 + Vector3(0.0, 1.05, 0.0), fwd, Color(4.2, 2.0, 0.68, 1.0), 0.56)
						camera_punch.emit(-fwd, 0.24, -1.8, -0.020 * ms, 0.42)
					if u >= 0.59 and u < 0.73:
						_stop_blade_sweep()
				# Mid-phrase check 2 before Hit 3 finisher (stop cleanly if Hero backed away or parried Hit 2)
				if not aborted_now and (step_mask & 1024) == 0 and u >= 0.63:
					step_mask |= 1024
					if _last_swing_outcome == "parry" or pred_dist > 6.2:
						if fighting and pred_dist > 6.2 and pred_dist <= 9.6 and _last_swing_outcome != "parry" and randf() < (0.58 if phase2 else 0.38):
							_start_move("draw_dash", true, 1.0 if rel_ang >= 0.0 else -1.0)
						else:
							_finish_attack_to_recover(pred_dist > 6.6)
						aborted_now = true
				# Hit 3 (reverse downward finisher, peak u=0.80)
				if not aborted_now:
					if (step_mask & 32) == 0 and u >= 0.69:
						step_mask |= 32
						_swing_connected = false
						var rush3 := _calibrated_rush(pred_dist, 2.35, drag, 3.0, 14.2, 0.64)
						_launch_surge(fwd * rush3, 0.060)
					if (step_mask & 64) == 0 and u >= 0.73:
						step_mask |= 64
						_sfx.play("boss_slash_heavy", 0.75, 0.04)
						_trigger_arc(Color.WHITE, Color.BLACK, 0.20, 0.82, 3)
						_begin_blade_sweep(3, 22.0 if phase2 else 18.0, fwd)
					if (step_mask & 128) == 0 and u >= 0.81:
						step_mask |= 128
						var p3 := global_position + fwd * 2.40
						_vfx.spawn_dust_ring(p3, 0.58)
						_vfx.spawn_floor_gouge(p3, 2.45, yaw - 0.34 * ms, 0.84)
						_vfx.spawn_sparks(p3 + Vector3(0.0, 0.92, 0.0), fwd, Color(4.2, 2.0, 0.68, 1.0), 0.64)
						camera_punch.emit(-fwd, 0.30, -2.2, 0.024 * ms, 0.50)
					if u >= 0.88:
						_stop_blade_sweep()
			"whirl_1", "whirl_1_m":
				# Swift opening counter-whirl centered at u=0.52 (entry from -X on un-mirrored clip)
				var aim_w1 := wrapf(yaw_pred + 0.14 * ms, -PI, PI)
				if u < 0.36:
					_turn_toward(aim_w1, dt, 9.2, 32.0, false)
				if (step_mask & 32) == 0 and u >= 0.24:
					step_mask |= 32
					var rush := _calibrated_rush(pred_dist, 2.45, drag, 3.0, 15.2, 0.66)
					_launch_surge(fwd * rush, 0.058)
				if (step_mask & 1) == 0 and u >= 0.35:
					step_mask |= 1
					_sfx.play("boss_slash_heavy", 0.55, 0.04)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.24, 0.76, 3)
					_begin_blade_sweep(3, 18.0 if phase2 else 14.0, dir_to)
				if (step_mask & 2) == 0 and u >= 0.53:
					step_mask |= 2
					_vfx.spawn_dust_ring(global_position, 0.60)
					_vfx.spawn_floor_gouge(global_position + fwd * 1.95, 2.40, yaw + PI * 0.42 * ms, 0.74)
					_vfx.spawn_sparks(global_position + Vector3(0.0, 1.35, 0.0), fwd, Color(4.0, 2.2, 0.76, 1.0), 0.60)
					camera_punch.emit(-fwd, 0.22, -1.6, 0.020 * ms, 0.38)
				if u >= 0.74:
					_stop_blade_sweep()
			"whirl_2", "whirl_2_m":
				# Twin-handed scissor cross finisher: left lash peaks u=0.39, heavy right rip peaks u=0.65 (63 m/s, 3.7 m reach)
				if u < 0.34 or (u > 0.44 and u < 0.58):
					_turn_toward(yaw_pred, dt, 10.8, 34.0, false)
				if (step_mask & 32) == 0 and u >= 0.22:
					step_mask |= 32
					var rush_a := _calibrated_rush(pred_dist, 2.38, drag, 4.0, 17.5, 0.66)
					_launch_surge(fwd * rush_a, 0.058)
				if (step_mask & 1) == 0 and u >= 0.29:
					step_mask |= 1
					_sfx.play("boss_slash", 0.45, 0.04)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.22, 0.76, 3 - main_hand)
					_begin_blade_sweep(3, 17.0 if phase2 else 13.0, dir_to)
				if (_move_is_signature or _move_unblockable) and (_glint_mask & 2) == 0 and u >= 0.30:
					_glint_mask |= 2
					_spawn_timing_glint(3, 0.42, _move_unblockable)
					if _move_unblockable:
						_sfx.play("boss_step", 2.0, 0.03, 1.65)
				if (step_mask & 4) == 0 and u >= 0.51:
					step_mask |= 4
					var rush_b := _calibrated_rush(pred_dist, 2.38, drag, 4.4, 19.2, 0.66)
					_launch_surge(fwd * rush_b, 0.055)
					var w_lethal := _move_is_signature or _move_unblockable
					_sfx.play("boss_slash_heavy", 1.5 if w_lethal else 0.8, 0.03)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.22, 0.84, 3)
					_begin_blade_sweep(3, (54.0 if phase2 else 46.0) if w_lethal else (26.0 if phase2 else 21.0), dir_to)
				if (step_mask & 2) == 0 and u >= 0.66:
					step_mask |= 2
					vel *= 0.32
					_sfx.play("boss_slam", 1.05, 0.04)
					_vfx.spawn_dust_ring(global_position, 0.80)
					_vfx.spawn_floor_fracture(global_position, 2.45, 1.12, yaw, false)
					camera_punch.emit(-fwd, 0.34, -2.5, 0.028 * ms, 0.64)
				if u >= 0.78:
					_stop_blade_sweep()
			"spin", "spin_m":
				# Full storm whirl: opening twin slash at u=0.16, deep scissor cross at u=0.60 & u=0.72
				if u < 0.16 or (u > 0.36 and u < 0.57):
					_turn_toward(yaw_pred, dt, 10.4, 32.0, false)
				if (step_mask & 1) == 0 and u >= 0.09:
					step_mask |= 1
					var rush1 := _calibrated_rush(pred_dist, 2.35, drag, 4.2, 19.0, 0.66)
					_launch_surge(fwd * rush1, 0.058)
					_sfx.play("boss_slash_heavy", 0.55, 0.04)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.24, 0.74, 3)
					_begin_blade_sweep(3, 18.0 if phase2 else 14.0, dir_to)
				if (step_mask & 2) == 0 and u >= 0.18:
					step_mask |= 2
					_vfx.spawn_dust_ring(global_position, 0.62)
					_vfx.spawn_floor_gouge(global_position + fwd * 1.85, 2.35, yaw + PI * 0.42 * ms, 0.72)
				if u >= 0.26 and u < 0.53:
					_stop_blade_sweep()
				if (step_mask & 512) == 0 and u >= 0.40:
					step_mask |= 512
					if not _swing_connected and not phase2 and pred_dist > 7.0:
						if fighting and pred_dist <= 9.6 and randf() < 0.54:
							_start_move("lunge_slash", true, 1.0 if rel_ang >= 0.0 else -1.0)
						else:
							_finish_attack_to_recover(true)
						aborted_now = true
				if not aborted_now:
					if (step_mask & 32) == 0 and u >= 0.48:
						step_mask |= 32
						var rush2 := _calibrated_rush(pred_dist, 2.60, drag, 3.2, 14.8, 0.66)
						_launch_surge(fwd * rush2, 0.060)
					if _move_is_signature and (_glint_mask & 2) == 0 and u >= 0.34:
						_glint_mask |= 2
						_spawn_timing_glint(3, 0.44, false)
					if (step_mask & 4) == 0 and u >= 0.54:
						step_mask |= 4
						_swing_connected = false
						_sfx.play("boss_slash_heavy", 1.45 if _move_is_signature else 0.85, 0.03)
						_trigger_arc(Color.WHITE, Color.BLACK, 0.26, 0.84, 3)
						_begin_blade_sweep(3, (56.0 if phase2 else 48.0) if _move_is_signature else (27.0 if phase2 else 22.0), dir_to)
					if (step_mask & 8) == 0 and u >= 0.72:
						step_mask |= 8
						vel *= 0.30
						_sfx.play("boss_slam", 1.25, 0.04)
						_vfx.spawn_dust_ring(global_position, 0.88)
						_vfx.spawn_floor_fracture(global_position, 2.60, 1.22, yaw, false)
						camera_punch.emit(-fwd, 0.38, -2.9, 0.032 * ms, 0.74)
						if phase2:
							var lead_p := _predict_hero_pos(hero_pos, 0.28, arena_r)
							_spawn_fan([-PI * 0.5, 0.0, PI * 0.5, PI], lead_p, 11.4, 11.4)
					if u >= 0.81:
						_stop_blade_sweep()
			"leap":
				var air_sec := (0.43 * state_duration) / maxf(0.4, clip_speed)
				if u < 0.15:
					_leap_target = _predict_hero_pos(hero_pos, clampf(air_sec * 0.62, 0.18, 0.54), arena_r)
					var to_lt := Vector3(_leap_target.x - global_position.x, 0.0, _leap_target.z - global_position.z)
					var ly := atan2(to_lt.x, to_lt.z) if to_lt.length_squared() > 0.04 else yaw_pred
					_turn_toward(ly, dt, 8.6, 28.0, false)
				if (step_mask & 1) == 0 and u >= 0.143:
					step_mask |= 1
					var to_lt := Vector3(_leap_target.x - global_position.x, 0.0, _leap_target.z - global_position.z)
					var l_dist := to_lt.length()
					var l_dir := to_lt / maxf(0.01, l_dist)
					yaw = atan2(l_dir.x, l_dir.z)
					var exp_factor := (1.0 - exp(-0.55 * air_sec)) / 0.55
					vel = l_dir * clampf((l_dist - 2.25) / maxf(0.22, exp_factor), 2.4, 21.0)
					_sfx.play("boss_slash_heavy", 0.5, 0.05)
					_trigger_arc(Color.WHITE, Color.BLACK, air_sec + 0.15, 0.72, 3)
					_begin_blade_sweep(3, (56.0 if phase2 else 48.0) if _move_is_signature else (27.0 if phase2 else 22.0), l_dir)
					_vfx.spawn_dust_ring(global_position, 0.65)
					_vfx.spawn_floor_fracture(global_position, 1.45, 0.58, yaw, false)
					_vfx.spawn_telegraph(_leap_target, 3.8, air_sec + 0.06)
				if _move_is_signature and (_glint_mask & 1) == 0 and u >= 0.22:
					_glint_mask |= 1
					_spawn_timing_glint(3, 0.46, false)
				if (step_mask & 2) == 0 and u >= 0.574:
					step_mask |= 2
					_stop_blade_sweep()
					vel *= 0.18
					_sfx.play("boss_slam", 2.0, 0.03)
					_vfx.spawn_dust_ring(global_position, 0.95)
					_vfx.spawn_sparks(global_position + Vector3(0.0, 0.30, 0.0), Vector3.UP, Color(3.6, 2.1, 0.82, 1.0), 0.62)
					_vfx.spawn_floor_fracture(global_position, 3.15, 1.42, yaw, true)
					camera_punch.emit(-fwd, 0.46, -3.4, 0.034, 0.86)
					attack_hit_check.emit(global_position, 3.85, (58.0 if phase2 else 50.0) if _move_is_signature else (28.0 if phase2 else 23.0), dir_to)
			"fireball":
				var lead_f := _predict_hero_pos(hero_pos, clampf(dist / 12.0, 0.14, 0.50), arena_r)
				if u < 0.45:
					var tf := Vector3(lead_f.x - global_position.x, 0.0, lead_f.z - global_position.z)
					var fy := atan2(tf.x, tf.z) if tf.length_squared() > 0.04 else yaw_pred
					_turn_toward(fy, dt, 7.8, 26.0, false)
				if (_glint_mask & 1) == 0 and u >= 0.14:
					_glint_mask |= 1
					_spawn_timing_glint(3, 0.48, true)
				if (step_mask & 1) == 0 and u >= 0.475:
					step_mask |= 1
					_sfx.play("boss_cast", 0.8, 0.05)
					_trigger_arc(Color.WHITE, Color.BLACK, 0.24, 0.65, 3)
					camera_punch.emit(-fwd, 0.24, -1.6, 0.018, 0.40)
					# Widely spaced towering unblockable lightning tornadoes with clear dodge corridors (3 in P1, 4 in P2)
					var spread := [-0.78, -0.26, 0.26, 0.78] if phase2 else [-0.54, 0.0, 0.54]
					_spawn_fan(spread, lead_f, 12.6 if phase2 else 12.0, 11.8 if phase2 else 11.2)
			"meteor":
				if u < 0.36:
					_turn_toward(yaw_pred, dt, 6.2, 20.0, false)
				if (step_mask & 1) == 0 and u >= 0.373:
					step_mask |= 1
					var lead_m := _predict_hero_pos(hero_pos, 0.66, arena_r)
					_sfx.play("boss_cast", 1.2, 0.04)
					_vfx.spawn_meteor(lead_m)
					for k in 3:
						var ang := (float(k) / 3.0) * TAU + randf_range(0.0, 0.55)
						var rad := randf_range(3.4, 6.8)
						_vfx.spawn_meteor(lead_m + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad))
				if (step_mask & 2) == 0 and u >= 0.605:
					step_mask |= 2
					_sfx.play("boss_slam", 0.9, 0.05)
					_vfx.spawn_dust_ring(global_position, 0.85)
					_vfx.spawn_floor_fracture(global_position, 2.18, 0.92, yaw, false)
					camera_punch.emit(-fwd, 0.28, -2.0, 0.022, 0.52)
					attack_hit_check.emit(global_position, 3.65, 24.0, dir_to)

		if not aborted_now:
			var chained_now := false
			var chain_u := 0.62 if attack_kind in ["cleave", "cleave_m", "delay_cleave", "delay_cleave_m", "draw_dash"] else (0.69 if attack_kind in ["slash_b", "slash_b_m", "lunge_slash", "whirl_1", "whirl_1_m"] else (0.73 if attack_kind in ["slash_a", "slash_a_m", "step_slash", "whirl_2", "whirl_2_m"] else 0.81))
			if fighting and (step_mask & 256) == 0 and u >= chain_u:
				step_mask |= 256
				var next_kind := _pick_chain_followup(attack_kind, dist, pred_dist, rel_ang)
				if next_kind != "":
					var side_pref := _best_step_side(hero_lat_sign, dir_to, arena_r) if next_kind == "step_slash" else (1.0 if rel_ang >= 0.0 else -1.0)
					_start_move(next_kind, true, side_pref)
					chained_now = true

			if not chained_now and (cur_t >= state_duration - 0.14 or (_anim and not _anim.is_playing())):
				_finish_attack_to_recover(false)
	elif state == "recover":
		state_timer += dt
		hover_y = lerpf(hover_y, 0.0, 1.0 - exp(-10.0 * dt))
		_foot_valid = false
		_turn_toward(yaw_to, dt, 4.4, 15.0, true)
		vel *= exp(-16.5 * dt)
		if vel.length_squared() < 0.0036:
			vel = Vector3.ZERO
		var wounded := _is_wounded_limp()
		if absf(_yaw_vel) > 0.72:
			_play_clip("injured" if wounded else "walk", 0.36, false, clampf(absf(_yaw_vel) * 0.30, 0.36, 0.66))
		else:
			_play_clip("injured" if wounded else "combat_idle", 0.42, false, 0.40 if wounded else _idle_breath_speed())
		# Keep the full recovery pose honest so the player always reads a genuine punish turn; then circle or resume stalking
		if state_timer >= state_duration:
			_pose_target_w = 0.0
			_chase_time = 0.0
			_is_sprinting = false
			if _orbit_after_recover:
				_enter_standoff_orbit()
			else:
				state = "chase"

	# Brake inward attack ram velocity right before minimum body contact so blades clash cleanly without jitter-clipping
	if state == "attack" and dist <= BODY_RADIUS + 1.02:
		var closing := vel.dot(dir_to)
		if closing > 0.0:
			vel -= dir_to * closing
	global_position += vel * dt
	var r2 := Vector2(global_position.x, global_position.z)
	if r2.length() > arena_r - 1.2:
		r2 = r2.normalized() * (arena_r - 1.2)
		global_position.x = r2.x
		global_position.z = r2.y
	global_position.y = 0.0
	rotation.y = yaw
	_update_visual_extras(dt)

func _update_visual_extras(dt: float) -> void:
	# Subtle single micro catch-light on steel strike — zero disco strobe flashes
	hit_flash = maxf(0.0, hit_flash - dt * 14.0)
	_invuln_clang_flash = maxf(0.0, _invuln_clang_flash - dt * 8.8)
	var inv_tgt := 1.0 if is_invulnerable() else 0.0
	_invuln_vis = lerpf(_invuln_vis, inv_tgt, 1.0 - exp(-(24.0 if inv_tgt > _invuln_vis else 15.0) * dt))
	var hc := Color(1.25, 1.15, 1.02, hit_flash * 0.26) if hit_flash > 0.05 else Color(0, 0, 0, 0)
	if _flash_shader_mat != null:
		var g_pulse := sin(clampf(_t_glint_t / maxf(0.01, _t_glint_dur), 0.0, 1.0) * PI) if _t_glint_dur > 0.0 else 0.0
		var rim_col := Color(2.85, 0.18, 0.12) if (_move_unblockable or (_t_glint_dur > 0.0 and _t_glint_peril)) else (Color(0.24, 0.92, 2.35) if (_move_is_signature or _t_glint_dur > 0.0) else Color(0.76, 0.84, 0.96))
		_flash_shader_mat.set_shader_parameter("hit_color", hc)
		_flash_shader_mat.set_shader_parameter("rim_color", rim_col)
		_flash_shader_mat.set_shader_parameter("invuln_strength", clampf(maxf(_invuln_vis, g_pulse), 0.0, 1.0))
		_flash_shader_mat.set_shader_parameter("clang_flash", _invuln_clang_flash)
	elif _flash_mat is StandardMaterial3D:
		(_flash_mat as StandardMaterial3D).albedo_color = hc

	tick_recoil(dt)

	if _t_glint_dur > 0.0:
		_t_glint_t += dt
		if _t_glint_t >= _t_glint_dur:
			_clear_timing_glint()
		else:
			var gu := clampf(_t_glint_t / _t_glint_dur, 0.0, 1.0)
			var use_w := _t_glint_world != Vector3.INF
			var pos_r := _t_glint_world if use_w else _saber_glint_pos(false)
			var pos_l := _saber_glint_pos(true)
			if _t_glint_mi != null and _t_glint_mi.visible:
				_t_glint_mi.global_position = pos_r
			if _t_glint_mi_l != null and _t_glint_mi_l.visible:
				_t_glint_mi_l.global_position = pos_l
			if _t_spark_r != null and _t_spark_r.emitting:
				_t_spark_r.global_position = pos_r
			if _t_spark_l != null and _t_spark_l.emitting:
				_t_spark_l.global_position = pos_l
			if _t_glint_mat != null:
				_t_glint_mat.set_shader_parameter("progress", gu)
			if _t_glint_light != null:
				var lpos := pos_r.lerp(pos_l, 0.5) if (_t_glint_mi_l != null and _t_glint_mi_l.visible) else pos_r
				_t_glint_light.global_position = lpos
				var l_env := sin(gu * PI) * (1.0 + exp(-pow((gu - 0.72) / 0.15, 2.0)) * 0.65)
				_t_glint_light.light_energy = (7.0 if _t_glint_peril else 6.2) * l_env

	if _trail_active_timer > 0.0:
		_trail_active_timer = maxf(0.0, _trail_active_timer - dt)
	var emit_trails := _trail_active_timer > 0.0 and state == "attack"
	if _trail_r:
		_trail_r.emitting = emit_trails and (_trail_hand_mask & 1) != 0
	if _trail_l:
		_trail_l.emitting = emit_trails and (_trail_hand_mask & 2) != 0
	if _tip_sparks_r:
		_tip_sparks_r.emitting = false
	if _tip_sparks_l:
		_tip_sparks_l.emitting = false
	# Keep all 30 wooden finger joints firmly clenched around the twin wrapped opera saber hilts
	_apply_fist_curl()
