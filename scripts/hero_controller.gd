class_name HeroController
extends Node3D

signal strike_triggered(kind: String, weapon_id: String, combo_step: int, center: Vector3, radius: float, dmg: float, posture: float, color: Color, spent_focus: int)
signal dodged(perfect: bool)
signal healed(amount: float)
signal died()
signal miracle_saved()
signal weapon_changed(weapon_id: String)
signal focus_changed(value: float)
signal item_used(item: ItemData)
signal skill_feedback(text: String, color: Color)
signal ward_parried(skill: SkillData)
signal one_arm_ult_started(spent_pips: int, extra_mult: float)
signal skill_impact_fx(mode: int, strength: float, accent: Color)

const TARGET_HEIGHT := 1.98
const HERO_RADIUS := 0.72
const MAX_HP := 160.0
const MAX_STAMINA := 100.0
const SLIDE_STAMINA_COST := 26.0
const SLIDE_STAMINA_DELAY := 0.78
const SLIDE_COOLDOWN := 1.15
const MAX_GOURDS := 3
const MAX_FOCUS := 3.0

var hp := MAX_HP
var stamina := MAX_STAMINA
var stamina_delay := 0.0
var gourds := MAX_GOURDS
var focus := 0.0
var _pending_focus_spent := 0
var _dodge_strike_window := 0.0
var _active_dodge_strike := false
var nose_intact := true
var weapon_id := "blade" # legacy posture tag: "staff" | "blade"
var catalog: LoadoutCatalog
var equipment: EquipmentComponent
var inventory: InventoryComponent
var skills: SkillComponent
var statuses: StatusEffectComponent
var action_buffer: ActionBuffer = ActionBuffer.new(0.18)
var _sim_clock: float = 0.0
var _active_weapon: WeaponData
var _active_item: ItemData
var _active_item_applied: bool = false
var _ward_timer: float = 0.0
var _ward_skill: SkillData
var _buffered_skill_slot: StringName = &""
var _last_arena_r: float = 14.8

var vel := Vector3.ZERO
var yaw := PI # facing North (-Z) toward Boss
var action := "idle"
var action_timer := 0.0
var action_dur := 0.35
var hit_fired := false
var combo_step := 0
var combo_window := 0.0
var buffered_atk := 0.0
var buffered_heavy := 0.0
var buffered_dodge := 0.0
var buffered_block := 0.0
var buffered_drink := 0.0
var counter_window := 0.0
var left_down := false
var left_hold := 0.0
var block_held := false
var block_elapsed := 0.0
var _block_min_timer := 0.0
var _parry_chain_timer := 0.0
var _parry_spam_level := 0
var _parry_spam_reset := 0.0
var _swap_surge_cd := 0.0
var _ghost_active := false
var _ghost_t := 0.0
var _ghost_dur := 0.16
var _ghost_start := Vector3.ZERO
var _ghost_end := Vector3.ZERO
var _ghost_look := Vector3.ZERO
var dodge_dir := Vector3.FORWARD
var dodge_iframes := 0.0
var dodge_cd := 0.0
var _slide_cd := 0.0
var invuln_timer := 0.0
var hit_flash := 0.0
var recoil_timer := 0.0
var recoil_strength := 0.0
var recoil_dir := Vector3.ZERO
var suspension_y := 0.0
var _lf_idx := -1
var _rf_idx := -1
var _low_foot := 0
var _step_cd := 0.0
var _lean_pitch := 0.0
var _lean_roll := 0.0
var _pb: Dictionary = {}
var _demo_pose := ""
var _demo_timer := 0.0
var _chiburi_flicked := false
var _pose_w := 0.0
var _block_poise_w := 0.0
var _is_retreating := false
var _rest_foot_y := 0.0965
var _foot_ground_y := 0.0
var _l_hand_mode := "relaxed"
var _l_hand_w := 0.0
var _l_finger_bones: Array[Dictionary] = []
var _l_meta_bones: Array[Dictionary] = []
var _l_thumb_bones: Array[Dictionary] = []
var _l_palm_c := Vector3(-0.008, 0.095, 0.034)
var _l_grip_y := Vector3.UP
var _l_palm_n := Vector3(-0.64, 0.04, 0.77)
var _walk_swing_s := 0.0
var _walk_swing_lag := 0.0
var _walk_gait_m := 0.0
var _active_pose_id := ""
var _parry_kick := 0.0
var _guard_push := 0.0
var _draw_timer := 0.0
var _drink_healed := false
var _hip_drop := 0.0
var _is_sprinting := false
var _local_dodge := Vector3.FORWARD
var _decapitated := false
var is_dead := false
var last_hit_dir := Vector3.BACK
var _death_t := 0.0
var _death_step := 0
var _death_side := 1.0
var _hips_rest_pos := Vector3.ZERO
var _hips_rest_saved := false
var _is_silverblade := false
var _weapon_base_pos := Vector3(-0.016, 0.046, -0.005)
var _weapon_base_basis := Basis.IDENTITY
var _finger_curls: Array[Dictionary] = []
var _grip_y_r := Vector3.UP
var _slide_dir_flip := false
var _slide_strike_window := 0.0
var _active_slide_strike := false
var _active_plunge := false
var _judgment_mask := 0
var _judgment_pips := 0
var _vault_cd := 0.0
var _slash_fx_fired := false
var _vis_yaw_off := 0.0
var _pace_sm := 1.0
var _poise_w := 1.0
var _upright_walk_w := 0.0
var _limp_w := 0.0
var is_limping := false
var one_arm_ult_active := false
var one_arm_ult_pose := 0 # 0=left-arm behind back only | 1=Beat 0 deep coil | 2=Beat 3 serene back-to-back poise
var _one_arm_w := 0.0
var _loco_walking := false
var _loco_clip_cur := ""
var _loco_switch_cd := 0.0
var _in_valid := false
var _in_pending := false
var _in_dur := 0.14
var _in_q: Array[Quaternion] = []
var _in_prev_q: Array[Quaternion] = []
var _in_off_rv: Array[Vector3] = []
var _in_off_vel: Array[Vector3] = []
var _in_hip_p := Vector3.ZERO
var _in_prev_hip_p := Vector3.ZERO
var _in_hip_off := Vector3.ZERO
var _in_hip_vel := Vector3.ZERO
var _in_last_dt := 0.0167
var _ready_done := false

var model_slot: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _clip_map: Dictionary = {}
var _active_clip := ""
var _weapon_nodes: Dictionary = {}
var _flash_mat: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _weapon_trail: BladeTrail
var _trail_base: Marker3D
var _trail_tip: Marker3D
var _guard_light: OmniLight3D
var _rim_light: OmniLight3D
var _sfx: SfxBank
var _vfx: VfxManager
var _weapon_holder: Node3D

func setup(sfx: SfxBank, vfx: VfxManager) -> void:
	_sfx = sfx
	_vfx = vfx
	model_slot = Node3D.new()
	add_child(model_slot)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(0, 0, 0, 0)
	_flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var use_sb := ResourceLoader.exists("res://assets/models/hero-silverblade.glb")
	var packed := load("res://assets/models/hero-silverblade.glb" if use_sb else "res://assets/models/puzu.glb") as PackedScene
	_is_silverblade = use_sb and packed != null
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
		_bind_clips()
		_lf_idx = WeaponFactory.find_bone_idx(_skel, "leftfoot")
		_rf_idx = WeaponFactory.find_bone_idx(_skel, "rightfoot")
		if _lf_idx >= 0 and _rf_idx >= 0:
			_rest_foot_y = minf(_skel.get_bone_global_rest(_lf_idx).origin.y, _skel.get_bone_global_rest(_rf_idx).origin.y) * sc
		_cache_pose_bones()
		process_priority = 45

	# Attach realistic PBR weapon GLBs directly to Mixamo right hand bone
	var r_idx := WeaponFactory.find_bone_idx(_skel, "righthand")
	var inv := 1.0 / maxf(0.01, sc)
	_weapon_holder = Node3D.new()
	if _skel and r_idx >= 0:
		var att := BoneAttachment3D.new()
		att.bone_idx = r_idx
		_skel.add_child(att)
		att.add_child(_weapon_holder)
		if _is_silverblade:
			_seat_silverblade_weapon(r_idx, inv)
			_init_hero_fist_curl(r_idx)
			_init_left_hand_fingers()
		else:
			_weapon_holder.scale = Vector3.ONE * inv
			_weapon_holder.position = Vector3(-0.016, 0.046, -0.005)
			_weapon_holder.rotation = Vector3(PI * 0.50, 0.0, -0.10)
			_weapon_base_pos = _weapon_holder.position
			_weapon_base_basis = _weapon_holder.basis
	else:
		add_child(_weapon_holder)
		_weapon_holder.position = Vector3(-0.48, 1.15, 0.35)
		_weapon_base_pos = _weapon_holder.position
		_weapon_base_basis = _weapon_holder.basis

	_init_loadout_components()
	_build_weapon_models()

	# Real 3D weapon-base-to-tip spline ribbon trail hugging actual Mixamo bone swing path
	_trail_base = Marker3D.new()
	_trail_tip = Marker3D.new()
	_weapon_holder.add_child(_trail_base)
	_weapon_holder.add_child(_trail_tip)
	_weapon_trail = BladeTrail.new()
	add_child(_weapon_trail)
	_weapon_trail.setup(_trail_base, _trail_tip, Color(0.76, 0.72, 0.64), Color(0.11, 0.09, 0.08), 0.088)
	equipment.select_slot(0 if _is_silverblade else 1, false)
	equipment.push_snapshot()
	inventory.push_snapshot()
	skills.push_snapshot()
	statuses.push_snapshot()

	_guard_light = OmniLight3D.new()
	_guard_light.light_color = Color(1.0, 0.80, 0.42)
	_guard_light.light_energy = 0.0
	_guard_light.omni_range = 3.2
	_guard_light.position = Vector3(0.0, 1.32, 0.65)
	add_child(_guard_light)

	_rim_light = OmniLight3D.new()
	_rim_light.light_color = Color(1.0, 0.76, 0.48)
	_rim_light.light_energy = 1.25
	_rim_light.omni_range = 5.5
	_rim_light.position = Vector3(0.0, 1.85, -1.15)
	add_child(_rim_light)

	_play_clip("idle", 0.0, true)
	_ready_done = true

func _collect_nodes(node: Node) -> void:
	if node is Skeleton3D and _skel == null:
		_skel = node
	elif node is AnimationPlayer and _anim == null:
		_anim = node
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.extra_cull_margin = 2.5
		mi.material_overlay = _flash_mat
		_meshes.append(mi)
	for c in node.get_children():
		_collect_nodes(c)

func _silverblade_grip_frame(r_idx: int) -> Dictionary:
	# On SmartRigArmature, RightHand*1 are rigid palm metacarpals (y~0.03m, seg~65mm); true MCP knuckles are RightHand*2 (y~0.097m),
	# PIP joints are helper bones Bone_046/050/054/058, and DIP tips are leaf bones RightHand*3 (rest pre-bends 10.4-16.4 deg).
	var h_inv := _skel.get_bone_global_rest(r_idx).affine_inverse()
	var i2 := WeaponFactory.find_bone_idx(_skel, "righthandindex2")
	var m2 := WeaponFactory.find_bone_idx(_skel, "righthandmiddle2")
	var r2 := WeaponFactory.find_bone_idx(_skel, "righthandring2")
	var p2 := WeaponFactory.find_bone_idx(_skel, "righthandpinky2")
	var b50 := _skel.find_bone("Bone_050")
	var m3 := WeaponFactory.find_bone_idx(_skel, "righthandmiddle3")
	if i2 < 0 or m2 < 0 or r2 < 0 or p2 < 0 or b50 < 0 or m3 < 0:
		return {}
	var pi2 := h_inv * _skel.get_bone_global_rest(i2).origin
	var pm2 := h_inv * _skel.get_bone_global_rest(m2).origin
	var pr2 := h_inv * _skel.get_bone_global_rest(r2).origin
	var pp2 := h_inv * _skel.get_bone_global_rest(p2).origin
	var pb50 := h_inv * _skel.get_bone_global_rest(b50).origin
	var pm3 := h_inv * _skel.get_bone_global_rest(m3).origin
	var knuckle_mid := (pi2 + pm2 + pr2 + pp2) * 0.25
	var grip_y0 := (pi2 - pp2).normalized()
	var raw_f := pb50 - pm2
	var fd0 := (raw_f - grip_y0 * raw_f.dot(grip_y0)).normalized()
	# Silverblade's rest knuckle line already slants ~18 deg diagonally (Index2 y=105.7 vs Pinky2 y=81.9mm); add +0.04 like Boss's diagonal crease
	var grip_y := (grip_y0 + fd0 * 0.04).normalized()
	var edge_z := (fd0 - grip_y * fd0.dot(grip_y)).normalized()
	var side_x := grip_y.cross(edge_z).normalized()
	edge_z = side_x.cross(grip_y).normalized()
	var raw_curl := pm3 - pb50
	var raw_palm := (raw_curl - grip_y * raw_curl.dot(grip_y) - edge_z * raw_curl.dot(edge_z)).normalized()
	var palm_n := side_x if side_x.dot(raw_palm) >= 0.0 else -side_x
	# Seat hilt deep along the 4-knuckle palmar crease (-2mm behind MCP line, opposite prior +15mm error) and choke fist right up beneath the fuchi ferrule
	var center := knuckle_mid + palm_n * 0.030 - grip_y * 0.030 - edge_z * 0.002
	return {
		"h_inv": h_inv,
		"grip_y": grip_y,
		"f_dir": edge_z,
		"palm_n": palm_n,
		"edge_z": edge_z,
		"side_x": side_x,
		"center": center,
	}

func _seat_silverblade_weapon(r_idx: int, inv: float) -> void:
	var gf := _silverblade_grip_frame(r_idx)
	if not gf.is_empty():
		var side_x: Vector3 = gf["side_x"]
		var grip_y: Vector3 = gf["grip_y"]
		var edge_z: Vector3 = gf["edge_z"]
		_grip_y_r = grip_y
		_weapon_holder.basis = Basis(side_x, grip_y, edge_z).scaled_local(Vector3.ONE * inv)
		_weapon_holder.position = gf["center"] as Vector3
	else:
		_weapon_holder.scale = Vector3.ONE * inv
		_weapon_holder.position = Vector3(0.015, 0.112, 0.028)
		_weapon_holder.rotation = Vector3(PI * 0.50, 0.0, -0.10)
	_weapon_base_pos = _weapon_holder.position
	_weapon_base_basis = _weapon_holder.basis

func _init_hero_fist_curl(r_idx: int) -> void:
	_finger_curls.clear()
	if _skel == null or r_idx < 0:
		return
	var gf := _silverblade_grip_frame(r_idx)
	if gf.is_empty():
		return
	var h_inv: Transform3D = gf["h_inv"]
	var h_rot_inv := h_inv.basis.orthonormalized().get_rotation_quaternion()
	var f_dir: Vector3 = gf["f_dir"]
	var palm_n: Vector3 = gf["palm_n"]
	var grip_y: Vector3 = gf["grip_y"]
	var center: Vector3 = gf["center"]
	var curl_axis := f_dir.cross(palm_n).normalized()
	# Per-digit LBS-fitted saber fist matching Boss's closed wrap using each leaf bone's actual rest tip pre-bend angle
	var finger_defs := [
		["index",  "Bone_046", 16.4, [42.0, 128.0, 176.0]],
		["middle", "Bone_050", 11.1, [52.0, 138.0, 200.0]],
		["ring",   "Bone_054", 12.3, [54.0, 136.0, 188.0]],
		["pinky",  "Bone_058", 10.4, [48.0, 116.0, 184.0]],
	]
	for fd in finger_defs:
		var fname := String(fd[0])
		var pip_name := String(fd[1])
		var tip_bend := float(fd[2])
		var degs: Array = fd[3]
		# Keep palm metacarpal (*1) rigid at its natural flat rest pose so the palm never creases through the hilt
		var b1 := WeaponFactory.find_bone_idx(_skel, "righthand%s1" % fname)
		var prev_g := Quaternion.IDENTITY
		if b1 >= 0:
			var r1 := _skel.get_bone_rest(b1).basis.orthonormalized().get_rotation_quaternion()
			_finger_curls.append({"idx": b1, "rot": r1})
			prev_g = (h_rot_inv * _skel.get_bone_global_rest(b1).basis.orthonormalized().get_rotation_quaternion()).normalized()
		var b2 := WeaponFactory.find_bone_idx(_skel, "righthand%s2" % fname)
		var bpip := _skel.find_bone(pip_name)
		var b3 := WeaponFactory.find_bone_idx(_skel, "righthand%s3" % fname)
		var chain := [b2, bpip, b3]
		var prev_dir := f_dir
		for k in chain.size():
			var bi := int(chain[k])
			if bi < 0:
				break
			var pi := _skel.get_bone_parent(bi)
			var grp := (h_rot_inv * _skel.get_bone_global_rest(pi).basis.orthonormalized().get_rotation_quaternion()).normalized()
			var gri := (h_rot_inv * _skel.get_bone_global_rest(bi).basis.orthonormalized().get_rotation_quaternion()).normalized()
			var rloc := (grp.inverse() * gri).normalized()
			var rdir := prev_dir.rotated(curl_axis, deg_to_rad(tip_bend)).normalized()
			if k + 1 < chain.size() and int(chain[k + 1]) >= 0:
				var o0 := h_inv * _skel.get_bone_global_rest(bi).origin
				var o1 := h_inv * _skel.get_bone_global_rest(int(chain[k + 1])).origin
				if o0.distance_squared_to(o1) > 1e-6:
					rdir = (o1 - o0).normalized()
					prev_dir = rdir
			var unbent := (prev_g * rloc).normalized()
			var cur_d := (unbent * (gri.inverse() * rdir)).normalized()
			var a := deg_to_rad(float(degs[k]))
			var tgt_d := (f_dir * cos(a) + palm_n * sin(a)).normalized()
			var gi := (Quaternion(cur_d, tgt_d).normalized() * unbent).normalized()
			_finger_curls.append({"idx": bi, "rot": (prev_g.inverse() * gi).normalized()})
			prev_g = gi
	# Boss-style sequential segment-length thumb IK (calibrated to Silverblade's 62.1mm Thumb1 + 23.5mm Thumb2) clamping across curled index/middle
	var tb1 := WeaponFactory.find_bone_idx(_skel, "righthandthumb1")
	var tb2 := WeaponFactory.find_bone_idx(_skel, "righthandthumb2")
	var tb3 := WeaponFactory.find_bone_idx(_skel, "righthandthumb3")
	if tb1 >= 0 and tb2 >= 0 and tb3 >= 0:
		var pt1 := h_inv * _skel.get_bone_global_rest(tb1).origin
		var pt2 := h_inv * _skel.get_bone_global_rest(tb2).origin
		var pt3 := h_inv * _skel.get_bone_global_rest(tb3).origin
		var l1 := pt1.distance_to(pt2)
		var l2 := pt2.distance_to(pt3)
		var tgt1 := center + palm_n * 0.022 + grip_y * 0.078 - f_dir * 0.014
		var d1 := (tgt1 - pt1).normalized()
		var p2_new := pt1 + d1 * l1
		var tgt2 := center + palm_n * 0.044 + grip_y * 0.054 - f_dir * 0.004
		var d2 := (tgt2 - p2_new).normalized()
		var p3_new := p2_new + d2 * l2
		var tgt3 := center + palm_n * 0.032 + grip_y * 0.036 + f_dir * 0.016
		var d3 := (tgt3 - p3_new).normalized()
		var t_axis := d1.cross(d2)
		t_axis = curl_axis if t_axis.length_squared() < 1e-4 else t_axis.normalized()
		var tprev := Quaternion.IDENTITY
		var tchain := [tb1, tb2, tb3]
		var tdirs := [d1, d2, d3]
		var tp_dir := f_dir
		for k in tchain.size():
			var bi := int(tchain[k])
			var pi := _skel.get_bone_parent(bi)
			var grp := (h_rot_inv * _skel.get_bone_global_rest(pi).basis.orthonormalized().get_rotation_quaternion()).normalized()
			var gri := (h_rot_inv * _skel.get_bone_global_rest(bi).basis.orthonormalized().get_rotation_quaternion()).normalized()
			var rloc := (grp.inverse() * gri).normalized()
			var rdir := tp_dir.rotated(t_axis, deg_to_rad(10.0)).normalized()
			if k + 1 < tchain.size():
				var o0 := h_inv * _skel.get_bone_global_rest(bi).origin
				var o1 := h_inv * _skel.get_bone_global_rest(int(tchain[k + 1])).origin
				if o0.distance_squared_to(o1) > 1e-6:
					rdir = (o1 - o0).normalized()
					tp_dir = rdir
			var unbent := (tprev * rloc).normalized()
			var cur_d := (unbent * (gri.inverse() * rdir)).normalized()
			var gi := (Quaternion(cur_d, tdirs[k] as Vector3).normalized() * unbent).normalized()
			_finger_curls.append({"idx": bi, "rot": (tprev.inverse() * gi).normalized()})
			tprev = gi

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

func _apply_hero_fist_curl() -> void:
	if _skel == null or _finger_curls.is_empty():
		return
	for fc in _finger_curls:
		_skel.set_bone_pose_rotation(int(fc["idx"]), fc["rot"] as Quaternion)

func _init_left_hand_fingers() -> void:
	# Mirror right-hand safe MCP (*2) -> PIP -> DIP (*3) curl calibration without warping rigid left palm metacarpals (*1),
	# plus adduction/flexion axes for LeftHandThumb1/2 so the thumb never splays upward in relaxed or braced palms.
	_l_finger_bones.clear()
	_l_meta_bones.clear()
	_l_thumb_bones.clear()
	if _skel == null:
		return
	var lh := WeaponFactory.find_bone_idx(_skel, "lefthand")
	if lh < 0:
		return
	var h_inv := _skel.get_bone_global_rest(lh).affine_inverse()
	var i2 := WeaponFactory.find_bone_idx(_skel, "lefthandindex2")
	var m2 := WeaponFactory.find_bone_idx(_skel, "lefthandmiddle2")
	var p2 := WeaponFactory.find_bone_idx(_skel, "lefthandpinky2")
	var m3 := WeaponFactory.find_bone_idx(_skel, "lefthandmiddle3")
	if i2 < 0 or m2 < 0 or p2 < 0 or m3 < 0:
		return
	var pi2 := h_inv * _skel.get_bone_global_rest(i2).origin
	var pm2 := h_inv * _skel.get_bone_global_rest(m2).origin
	var pp2 := h_inv * _skel.get_bone_global_rest(p2).origin
	var pm3 := h_inv * _skel.get_bone_global_rest(m3).origin
	var pip_m := _skel.get_bone_parent(m3)
	var pmid := h_inv * _skel.get_bone_global_rest(pip_m).origin if (pip_m >= 0 and pip_m != m2) else pm2.lerp(pm3, 0.5)
	var across := (pp2 - pi2).normalized()
	var f_dir := (pmid - pm2).normalized()
	var palm_n := (pm3 - pmid) - f_dir * (pm3 - pmid).dot(f_dir)
	var curl_axis_h := f_dir.cross(palm_n).normalized() if palm_n.length_squared() > 1e-6 else across
	var palm_dir := palm_n.normalized() if palm_n.length_squared() > 1e-6 else across.cross(f_dir).normalized()
	_l_grip_y = (pi2 - pp2).normalized()
	_l_palm_n = palm_dir
	_l_palm_c = (pi2 + pp2) * 0.5 + palm_dir * 0.022
	var h_rot := _skel.get_bone_global_rest(lh).basis.orthonormalized().get_rotation_quaternion()
	for fnm in ["lefthandindex", "lefthandmiddle", "lefthandring", "lefthandpinky"]:
		var b1 := WeaponFactory.find_bone_idx(_skel, String(fnm) + "1")
		if b1 >= 0:
			_l_meta_bones.append({"idx": b1, "rest": _skel.get_bone_rest(b1).basis.orthonormalized().get_rotation_quaternion()})
		var b2 := WeaponFactory.find_bone_idx(_skel, String(fnm) + "2")
		var b3 := WeaponFactory.find_bone_idx(_skel, String(fnm) + "3")
		if b2 < 0 or b3 < 0:
			continue
		var chain: Array[int] = [b2]
		var bp := _skel.get_bone_parent(b3)
		if bp >= 0 and bp != b2:
			chain.append(bp)
		chain.append(b3)
		for seg_i in chain.size():
			var bi := chain[seg_i]
			var par_g := _skel.get_bone_global_rest(_skel.get_bone_parent(bi)).basis.orthonormalized().get_rotation_quaternion()
			var loc_axis := (par_g.inverse() * (h_rot * curl_axis_h)).normalized()
			var rloc := _skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
			_l_finger_bones.append({"idx": bi, "rest": rloc, "axis": loc_axis, "seg": seg_i})
	var tb1 := WeaponFactory.find_bone_idx(_skel, "lefthandthumb1")
	var tb2 := WeaponFactory.find_bone_idx(_skel, "lefthandthumb2")
	var tb3 := WeaponFactory.find_bone_idx(_skel, "lefthandthumb3")
	if tb1 >= 0 and tb2 >= 0:
		var pt1 := h_inv * _skel.get_bone_global_rest(tb1).origin
		var pt2 := h_inv * _skel.get_bone_global_rest(tb2).origin
		var t1_dir := (pt2 - pt1).normalized()
		var to_idx := (pi2 - pt1).normalized()
		var add_h := t1_dir.cross(to_idx)
		var flx_h := t1_dir.cross(palm_dir)
		if add_h.length_squared() > 1e-6 and flx_h.length_squared() > 1e-6:
			var p1_g := _skel.get_bone_global_rest(_skel.get_bone_parent(tb1)).basis.orthonormalized().get_rotation_quaternion()
			_l_thumb_bones.append({
				"idx": tb1,
				"seg": 0,
				"rest": _skel.get_bone_rest(tb1).basis.orthonormalized().get_rotation_quaternion(),
				"add_axis": (p1_g.inverse() * (h_rot * add_h.normalized())).normalized(),
				"flex_axis": (p1_g.inverse() * (h_rot * flx_h.normalized())).normalized(),
			})
		if tb3 >= 0:
			var pt3 := h_inv * _skel.get_bone_global_rest(tb3).origin
			var t2_dir := (pt3 - pt2).normalized()
			var bend_t := (palm_dir * 0.72 + to_idx * 0.28).normalized()
			var flx2_h := t2_dir.cross(bend_t)
			if flx2_h.length_squared() > 1e-6:
				var p2_g := _skel.get_bone_global_rest(_skel.get_bone_parent(tb2)).basis.orthonormalized().get_rotation_quaternion()
				_l_thumb_bones.append({
					"idx": tb2,
					"seg": 1,
					"rest": _skel.get_bone_rest(tb2).basis.orthonormalized().get_rotation_quaternion(),
					"flex_axis": (p2_g.inverse() * (h_rot * flx2_h.normalized())).normalized(),
				})

func _apply_left_hand_pose() -> void:
	if _skel == null or _l_finger_bones.is_empty() or _l_hand_w <= 0.01:
		return
	# Note: Silverblade's left-hand rest pose already has ~38 deg natural PIP/DIP curve.
	var degs: Array[float] = [20.0, 28.0, 24.0] # relaxed loose warrior curl (fingers softly cupped inward)
	var t_add := 32.0
	var t_flex := 24.0
	var t_tip := 22.0
	match _l_hand_mode:
		"salute":
			degs = [-18.0, -28.0, -22.0] # flatten pre-bent fingers into an open upright martial palm (扶腕掌)
			t_add = 28.0
			t_flex = 14.0
			t_tip = 8.0
		"fist":
			degs = [48.0, 66.0, 58.0] # grounded martial half-fist
			t_add = 40.0
			t_flex = 38.0
			t_tip = 34.0
		"grip":
			degs = [56.0, 78.0, 72.0] # tight wrap around miaodao pommel or staff shaft
			t_add = 44.0
			t_flex = 42.0
			t_tip = 36.0
	var w := clampf(_l_hand_w, 0.0, 1.0)
	for mb in _l_meta_bones:
		var mbi := int(mb["idx"])
		_skel.set_bone_pose_rotation(mbi, _skel.get_bone_pose_rotation(mbi).slerp(mb["rest"] as Quaternion, w * 0.90))
	for fb in _l_finger_bones:
		var bi := int(fb["idx"])
		var seg := mini(int(fb["seg"]), 2)
		var rloc: Quaternion = fb["rest"]
		var ax: Vector3 = fb["axis"]
		var tgt := (Quaternion(ax, deg_to_rad(degs[seg])) * rloc).normalized()
		_skel.set_bone_pose_rotation(bi, _skel.get_bone_pose_rotation(bi).slerp(tgt, w))
	for tb in _l_thumb_bones:
		var bi := int(tb["idx"])
		var rloc: Quaternion = tb["rest"]
		var tgt := rloc
		if int(tb["seg"]) == 0:
			var qa := Quaternion(tb["add_axis"] as Vector3, deg_to_rad(t_add))
			var qf := Quaternion(tb["flex_axis"] as Vector3, deg_to_rad(t_flex))
			tgt = (qf * qa * rloc).normalized()
		else:
			tgt = (Quaternion(tb["flex_axis"] as Vector3, deg_to_rad(t_tip)) * rloc).normalized()
		_skel.set_bone_pose_rotation(bi, _skel.get_bone_pose_rotation(bi).slerp(tgt, w))

func _solve_left_hand_grip_ik(la: int, lfa: int, lh: int, shaft_pt: Vector3, shaft_dir: Vector3, pole_hint: Vector3, weight: float, upper_twist := -10.0, fore_twist := 6.0) -> void:
	# Two-pass palm-crease-compensated IK so the curled left palm (not the wrist pivot ~95mm behind it) locks directly onto the shaft.
	if _skel == null or la < 0 or lfa < 0 or lh < 0 or weight <= 0.001:
		return
	var w := clampf(weight, 0.0, 1.0)
	PoseComposer.solve_two_bone_ik(_skel, la, lfa, lh, shaft_pt, pole_hint, w, upper_twist, fore_twist)
	_aim_hand_blade(lh, _l_grip_y, shaft_dir, w)
	for _it: int in 2:
		var lh_b := _skel.get_bone_global_pose(lh).basis.orthonormalized()
		var wrist_tgt := shaft_pt - lh_b * _l_palm_c
		PoseComposer.solve_two_bone_ik(_skel, la, lfa, lh, wrist_tgt, pole_hint, w, upper_twist, fore_twist)
		_aim_hand_blade(lh, _l_grip_y, shaft_dir, w)
		# Roll wrist cleanly around the shaft axis so the inner palm faces away from the left elbow into the grip
		var b_now := _skel.get_bone_global_pose(lh).basis.orthonormalized()
		var cur_pn := (b_now * _l_palm_n)
		var cur_pn_p := cur_pn - shaft_dir * cur_pn.dot(shaft_dir)
		var p_el := _skel.get_bone_global_pose(lfa).origin
		var want_pn := (shaft_pt - p_el)
		var want_pn_p := want_pn - shaft_dir * want_pn.dot(shaft_dir)
		if cur_pn_p.length_squared() > 1e-5 and want_pn_p.length_squared() > 1e-5:
			var roll_q := Quaternion(cur_pn_p.normalized(), want_pn_p.normalized())
			var par_b := _skel.get_bone_global_pose(_skel.get_bone_parent(lh)).basis.orthonormalized()
			var tgt_q := (par_b.inverse() * (Basis(roll_q) * b_now).orthonormalized()).get_rotation_quaternion()
			_skel.set_bone_pose_rotation(lh, _skel.get_bone_pose_rotation(lh).slerp(tgt_q, w))

func _apply_clavicle_poise(l_sh: int, r_sh: int, l_drop_deg: float, l_protract_deg: float, r_drop_deg: float, r_protract_deg: float, weight: float, reset_w := 0.86) -> void:
	# Scapulohumeral girdle helper (沉肩坠肘 · 肩肱节律) in model space (+X left, +Y up, +Z forward):
	# Right-hand rule: -Z depresses left shoulder, +Z depresses right shoulder; -Y protracts left forward, +Y protracts right forward.
	var w := clampf(weight, 0.0, 1.0)
	if _skel == null or w <= 0.001:
		return
	if l_sh >= 0:
		var lrq := _skel.get_bone_rest(l_sh).basis.orthonormalized().get_rotation_quaternion()
		_skel.set_bone_pose_rotation(l_sh, _skel.get_bone_pose_rotation(l_sh).slerp(lrq, w * reset_w))
		PoseComposer.rotate_bone_model(_skel, l_sh, Vector3(0.0, -l_protract_deg, -l_drop_deg), w)
	if r_sh >= 0:
		var rrq := _skel.get_bone_rest(r_sh).basis.orthonormalized().get_rotation_quaternion()
		_skel.set_bone_pose_rotation(r_sh, _skel.get_bone_pose_rotation(r_sh).slerp(rrq, w * reset_w))
		PoseComposer.rotate_bone_model(_skel, r_sh, Vector3(0.0, r_protract_deg, r_drop_deg), w)

func _weapon_style_key() -> String:
	if _active_weapon == null:
		return "staff" if weapon_id == "staff" else "blade"
	match _active_weapon.weapon_class:
		WeaponData.WeaponClass.STAFF: return "staff"
		WeaponData.WeaponClass.LONG_SABER: return "miaodao"
		WeaponData.WeaponClass.HEAVY_BLADE: return "jiedao"
	return "blade"

func _weapon_point_model(local_pt: Vector3) -> Vector3:
	var rh := _bi("r_hand")
	if _skel == null or _weapon_holder == null or rh < 0:
		return Vector3(0.0, 1.15, 0.45)
	return (_skel.get_bone_global_pose(rh) * _weapon_holder.transform) * local_pt

func _apply_foot_ground_clamp(dt: float) -> void:
	# Inspired by toyxyz_RGBMocap floor-contact correction: gently keep lowest ankle flush with calibrated sole clearance
	var want_y := 0.0
	if _skel != null and _lf_idx >= 0 and _rf_idx >= 0 and suspension_y <= 0.02 and recoil_timer <= 0.0 and action in ["idle", "march", "block"]:
		var sk_par := _skel.get_parent() as Node3D
		var sc_y: float = sk_par.scale.y if sk_par != null else 1.0
		var base_off_y: float = sk_par.position.y if sk_par != null else 0.0
		var ly: float = base_off_y + _skel.get_bone_global_pose(_lf_idx).origin.y * sc_y
		var ry: float = base_off_y + _skel.get_bone_global_pose(_rf_idx).origin.y * sc_y
		var min_foot := minf(ly, ry)
		want_y = clampf(_rest_foot_y - min_foot, -0.09, 0.14)
	_foot_ground_y = lerpf(_foot_ground_y, want_y, 1.0 - exp(-18.0 * dt))
	if absf(_foot_ground_y) < 0.0005:
		_foot_ground_y = 0.0
	if recoil_timer <= 0.0 and model_slot != null:
		model_slot.position.y = suspension_y + (0.0 if suspension_y > 0.02 else _foot_ground_y)

func _bind_clips() -> void:
	if _anim == null:
		return
	_clip_map.clear()
	if _is_silverblade and ResourceLoader.exists("res://assets/models/hero_mocap_lib.res"):
		var lib := load("res://assets/models/hero_mocap_lib.res") as AnimationLibrary
		if lib != null:
			if _anim.has_animation_library("hero"):
				_anim.remove_animation_library("hero")
			_anim.add_animation_library("hero", lib)
			for an in lib.get_animation_list():
				var key := String(an)
				# Keep strictly monotonic 60 Hz spherical linear interpolation (neg_dot=0) to avoid cubic tangent overshoot at swing boundaries
				_clip_map[key] = "hero/" + key
			if _clip_map.has("ultimate"):
				_clip_map["flourish"] = _clip_map["ultimate"]
			if _clip_map.has("run_fast"):
				_clip_map["march"] = _clip_map["run_fast"]
			print("HERO_MOCAP_LIB clips=%d" % _clip_map.size())
			return
	var names := _anim.get_animation_list()
	var rules := {
		"idle": ["idle", "stand", "breath"],
		"march": ["march", "walk", "run", "stride"],
		"dodge": ["dodge", "roll", "dash"],
		"combo_1": ["combo_1", "slash1", "light"],
		"combo_2": ["combo_2", "slash2", "outward"],
		"combo_3": ["combo_3", "spin", "360", "sweep"],
		"block": ["block", "guard", "parry"],
		"counter": ["counter", "thrust", "riposte"],
		"charge": ["charge", "ready"],
		"slam": ["slam", "heavy", "overhead"],
		"flourish": ["ultimate", "flourish", "art"],
	}
	var looping := ["idle", "march", "block", "charge"]
	for key in rules:
		var chosen := ""
		for pat in rules[key]:
			for raw in names:
				var lo := raw.to_lower().get_slice("/", 1) if "/" in raw else raw.to_lower()
				if lo == pat or pat in lo:
					chosen = raw
					break
			if chosen != "":
				break
		if chosen == "" and key == "idle" and names.size() > 0:
			chosen = names[0]
		if chosen != "":
			var a := _anim.get_animation(chosen)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR if key in looping else Animation.LOOP_NONE
			_clip_map[key] = chosen

static func _quat_to_rotvec(q_in: Quaternion) -> Vector3:
	var q := q_in.normalized()
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var sh := v.length()
	if sh < 1e-6:
		return v * 2.0
	return v * (2.0 * atan2(sh, q.w) / sh)

static func _rotvec_to_quat(rv: Vector3) -> Quaternion:
	var ang := rv.length()
	if ang < 1e-6:
		return Quaternion(rv.x * 0.5, rv.y * 0.5, rv.z * 0.5, 1.0).normalized()
	var h := ang * 0.5
	var s := sin(h) / ang
	return Quaternion(rv.x * s, rv.y * s, rv.z * s, cos(h)).normalized()

var anim_frozen := false
var _in_t := 0.0
var _in_base_rv: Array[Vector3] = []
var _in_base_hip_off := Vector3.ZERO
var _sp_hi := -1
var _sp0 := -1
var _sp1 := -1
var _sp2 := -1

func _capture_pose_xfade(dur := 0.16) -> void:
	if not _in_valid or _skel == null:
		return
	_in_pending = true
	_in_t = 0.0
	_in_dur = clampf(dur, 0.055, 0.34)

func _apply_pose_xfade(dt: float) -> void:
	if _skel == null:
		return
	var n := _skel.get_bone_count()
	if _sp_hi < 0:
		_sp_hi = _bi("hips"); _sp0 = _bi("spine"); _sp1 = _bi("spine1"); _sp2 = _bi("spine2")
	var hi := _sp_hi
	if _in_q.size() != n:
		_in_q.resize(n); _in_prev_q.resize(n); _in_off_rv.resize(n); _in_off_vel.resize(n); _in_base_rv.resize(n)
		for i in n:
			var r0 := _skel.get_bone_pose_rotation(i).normalized()
			_in_q[i] = r0; _in_prev_q[i] = r0; _in_off_rv[i] = Vector3.ZERO; _in_off_vel[i] = Vector3.ZERO; _in_base_rv[i] = Vector3.ZERO
		var hp0 := _skel.get_bone_pose_position(hi) if hi >= 0 else Vector3.ZERO
		_in_hip_p = hp0; _in_prev_hip_p = hp0; _in_hip_off = Vector3.ZERO; _in_hip_vel = Vector3.ZERO; _in_base_hip_off = Vector3.ZERO
		_in_valid = true
		_in_pending = false
		_in_t = _in_dur
		_in_last_dt = maxf(0.004, dt)
		return
	if _in_pending:
		_in_pending = false
		_in_t = 0.0
		var attacking_now := is_attacking()
		for i in n:
			var cur := _skel.get_bone_pose_rotation(i).normalized()
			var dq := (_in_q[i] * cur.inverse()).normalized()
			var rv := _quat_to_rotvec(dq)
			if attacking_now and (i == _sp_hi or i == _sp0 or i == _sp1 or i == _sp2):
				# Prevent stacked spine/hip pitch-roll bow without clamping yaw twists (no 1-frame torso snap)
				var max_tilt := 0.44
				rv.x = clampf(rv.x, -max_tilt, max_tilt)
				rv.z = clampf(rv.z, -max_tilt, max_tilt)
			_in_base_rv[i] = rv
			_in_off_rv[i] = rv
		if hi >= 0:
			_in_base_hip_off = (_in_hip_p - _skel.get_bone_pose_position(hi)).limit_length(0.55)
			_in_hip_off = _in_base_hip_off
	# Normalized zero-flat-start exponential shortest-arc crossfade: moves immediately on frame 1 (no w'(0)=0 reversal stall) and lands strictly at 0
	_in_t = minf(_in_t + dt, _in_dur)
	var s_limb := clampf(_in_t / maxf(0.05, _in_dur), 0.0, 1.0)
	var s_core := clampf(_in_t / maxf(0.05, _in_dur * 0.86), 0.0, 1.0)
	var k_decay := 2.6 if is_attacking() else 2.2
	var ek := exp(-k_decay)
	var inv_span := 1.0 / (1.0 - ek)
	var w_limb := (exp(-k_decay * s_limb) - ek) * inv_span
	var w_core := (exp(-k_decay * s_core) - ek) * inv_span
	for i in n:
		var target := _skel.get_bone_pose_rotation(i).normalized()
		var base_rv := _in_base_rv[i]
		var w_b := w_core if (i == _sp_hi or i == _sp0 or i == _sp1 or i == _sp2) else w_limb
		if w_b > 1e-4 and base_rv.length_squared() > 1e-7:
			var off := base_rv * w_b
			_in_off_rv[i] = off
			var blended := (_rotvec_to_quat(off) * target).normalized()
			_skel.set_bone_pose_rotation(i, blended)
			_in_q[i] = blended
		else:
			_in_off_rv[i] = Vector3.ZERO
			_in_q[i] = target
	if hi >= 0:
		var thp := _skel.get_bone_pose_position(hi)
		if w_core > 1e-4 and _in_base_hip_off.length_squared() > 1e-7:
			_in_hip_off = _in_base_hip_off * w_core
			var bhp := thp + _in_hip_off
			_skel.set_bone_pose_position(hi, bhp)
			_in_hip_p = bhp
		else:
			_in_hip_off = Vector3.ZERO
			_in_hip_p = thp

func _apply_silverblade_upright_poise(dt: float) -> void:
	# Per-weapon authentic Chinese martial-arts posture layer (一兵一架: 含胸拔背 · 沉肩坠肘 · 气沉丹田)
	# blade: 单刀/唐刀垂刃按鞘 | miaodao: 苗刀双手正反分把 | jiedao: 少林重戒刀沉肩顶背 | staff: 佛门禅杖单门立杖问禅
	var want_idle := 1.0 if (action == "idle" and suspension_y <= 0.02) else 0.0
	var limping_walk := is_limping and _clip_map.has("walk_wounded")
	var want_walk := 0.0 if limping_walk else ((0.58 if _is_sprinting else 1.0) if (action == "march" and suspension_y <= 0.02) else 0.0)
	var want_block := 1.0 if (action == "block" and suspension_y <= 0.02) else 0.0
	_poise_w = lerpf(_poise_w, want_idle, 1.0 - exp(-7.8 * dt))
	_upright_walk_w = lerpf(_upright_walk_w, want_walk, 1.0 - exp(-8.8 * dt))
	_limp_w = lerpf(_limp_w, 1.0 if is_limping else 0.0, 1.0 - exp(-8.2 * dt))
	_block_poise_w = lerpf(_block_poise_w, want_block, 1.0 - exp(-15.5 * dt))
	var wstyle := _weapon_style_key()
	var sp := _bi("spine"); var sp1 := _bi("spine1"); var sp2 := _bi("spine2")
	var nk := _bi("neck"); var hd := _bi("head")
	var hi_p := _bi("hips")
	var lsh_b := _bi("l_sh"); var rsh_b := _bi("r_sh")
	var la := _bi("l_arm"); var lfa := _bi("l_fore"); var lh := _bi("l_hand")
	var ra := _bi("r_arm"); var rfa := _bi("r_fore"); var rh := _bi("r_hand")
	var br := sin(float(Time.get_ticks_msec()) * 0.0020)
	_l_hand_w = 0.0

	if _poise_w > 0.005:
		var w := _poise_w * _poise_w * (3.0 - 2.0 * _poise_w)
		for b_nm in ["l_arm", "l_fore", "l_hand", "r_arm", "r_fore", "r_hand", "spine", "spine1", "spine2", "neck", "head"]:
			var bi := _bi(String(b_nm))
			if bi >= 0:
				var rq := _skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
				_skel.set_bone_pose_rotation(bi, _skel.get_bone_pose_rotation(bi).slerp(rq, w * 0.92))
		for sh_nm in ["l_sh", "r_sh"]:
			var sbi := _bi(String(sh_nm))
			if sbi >= 0:
				var srq := _skel.get_bone_rest(sbi).basis.orthonormalized().get_rotation_quaternion()
				_skel.set_bone_pose_rotation(sbi, _skel.get_bone_pose_rotation(sbi).slerp(srq, w * 0.90))
		match wstyle:
			"staff":
				# 「单门立杖 · 竖掌问禅」: upright khakkhara planted cleanly outside right shoulder so face and chest salute stay unobscured
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(-2.5, 4.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-2.5, 3.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-3.5 + br * 0.9, 3.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, nk, Vector3(2.0, -5.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(3.0 - br * 0.3, -5.0, 0.0), w)
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.66, -0.70, 0.27), Vector3(-0.56, -0.06 + br * 0.015, 0.83), w * 0.94, 10.0, 0.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(-0.08, 0.99, 0.06), w * 0.96)
				# Left upright open palm centered in front of sternum (沉肘竖掌)
				var chest_salute := _skel.get_bone_global_pose(sp2).origin + Vector3(0.08, 0.10 + br * 0.008, 0.30)
				PoseComposer.solve_two_bone_ik(_skel, la, lfa, lh, chest_salute, Vector3(0.76, -0.58, 0.18), w * 0.92, -8.0, 0.0)
				if lh >= 0:
					PoseComposer.rotate_bone_model(_skel, lh, Vector3(-62.0, -18.0, -14.0), w * 0.85)
				_l_hand_mode = "salute"
				_l_hand_w = w * 0.94
			"miaodao":
				# 「明代苗刀 · 宽肩外掠垂锋势」: author for rear gameplay camera — wide daylight under both arms,
				# full dragon-collar blade and crimson pommel silhouetted boldly out to the right-forward flank
				if hi_p >= 0 and _hips_rest_saved:
					_skel.set_bone_pose_position(hi_p, _skel.get_bone_pose_position(hi_p).lerp(_hips_rest_pos + Vector3(0.0, -0.026, 0.0), w * 0.68))
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(-3.0, 12.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-2.5, 8.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-4.0 + br * 0.9, 9.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, nk, Vector3(2.5, -13.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(3.5 - br * 0.3, -15.0, 0.0), w)
				_apply_clavicle_poise(lsh_b, rsh_b, 10.5 - br * 0.7, 0.0, 12.2 - br * 0.7, -1.0, w, 0.94)
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.26, -0.96, -0.04).normalized(), Vector3(-0.33, -0.87 + br * 0.012, 0.36).normalized(), w * 0.92, 8.0, 4.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(-0.52, -0.52 + br * 0.012, 0.68).normalized(), w * 0.94)
				PoseComposer.aim_arm(_skel, la, lfa, lh, Vector3(0.26, -0.96, -0.06).normalized(), Vector3(0.33, -0.89 - br * 0.010, 0.30).normalized(), w * 0.90, -6.0, 0.0)
				_l_hand_mode = "relaxed"
				_l_hand_w = w * 0.88
			"jiedao":
				# 「少林戒刀 · 沉肩负锋势」: heavy grounded root, natural dropped shoulders with weighted right blade side
				if hi_p >= 0 and _hips_rest_saved:
					_skel.set_bone_pose_position(hi_p, _skel.get_bone_pose_position(hi_p).lerp(_hips_rest_pos + Vector3(0.0, -0.040, 0.0), w * 0.70))
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(-2.5, 10.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-2.5, 7.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-4.0 + br * 1.1, 7.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, nk, Vector3(2.5, -11.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(3.5 - br * 0.4, -13.0, 0.0), w)
				_apply_clavicle_poise(lsh_b, rsh_b, 9.5 - br * 1.0, 2.5, 13.0 - br * 1.0, -1.0, w, 0.88)
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.28, -0.95, 0.06).normalized(), Vector3(-0.34, -0.88 + br * 0.012, 0.32).normalized(), w * 0.90, 10.0, 4.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(-0.44, -0.62 + br * 0.012, 0.64).normalized(), w * 0.92)
				PoseComposer.aim_arm(_skel, la, lfa, lh, Vector3(0.28, -0.95, 0.12).normalized(), Vector3(0.32, -0.80 - br * 0.012, 0.50).normalized(), w * 0.88, -8.0, 0.0)
				_l_hand_mode = "fist"
				_l_hand_w = w * 0.90
			_:
				# 「唐刀/单刀 · 垂刃按鞘势」: slender relaxed wuxia silhouette (沉肩坠肘) matching natural ~15 deg humerus drape
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(-4.0, 9.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-3.5, 6.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-5.0 + br * 1.1, 7.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, nk, Vector3(3.5, -10.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(4.5 - br * 0.4, -12.0, 0.0), w)
				_apply_clavicle_poise(lsh_b, rsh_b, 10.5 - br * 0.7, 0.0, 12.0 - br * 0.7, -1.0, w, 0.94)
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.25, -0.97, -0.04).normalized(), Vector3(-0.32, -0.91 + br * 0.012, 0.26).normalized(), w * 0.90, 8.0, 4.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(-0.38, -0.64 + br * 0.012, 0.66).normalized(), w * 0.90)
				PoseComposer.aim_arm(_skel, la, lfa, lh, Vector3(0.26, -0.96, -0.06).normalized(), Vector3(0.32, -0.90 - br * 0.010, 0.28).normalized(), w * 0.88, -6.0, 0.0)
				_l_hand_mode = "relaxed"
				_l_hand_w = w * 0.84
		if _limp_w > 0.005:
			# Subtle winded list while standing injured (cleared cleanly as soon as player rolls)
			var lw := w * _limp_w * _limp_w * (3.0 - 2.0 * _limp_w)
			var gasp := sin(float(Time.get_ticks_msec()) * 0.0044)
			if hi_p >= 0 and _hips_rest_saved:
				var cur_hp := _skel.get_bone_pose_position(hi_p)
				_skel.set_bone_pose_position(hi_p, cur_hp + Vector3(-0.022, -0.036 + gasp * 0.006, 0.012) * lw)
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(5.2, -3.5, -4.4), lw)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(5.8 + gasp * 1.4, -2.5, -3.8), lw)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(6.2 + gasp * 1.8, -2.0, -2.6), lw)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-4.5 - gasp * 0.8, 3.0, 3.8), lw)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-6.8 - gasp * 0.6, 3.5, 4.2), lw)

	var raw_stride := 0.0
	if _upright_walk_w > 0.005:
		var lf_sw := _bi("l_foot"); var rf_sw := _bi("r_foot")
		var lk_sw := _bi("l_leg"); var rk_sw := _bi("r_leg")
		if lf_sw >= 0 and rf_sw >= 0:
			var f_diff := (_skel.get_bone_global_pose(rf_sw).origin.z - _skel.get_bone_global_pose(lf_sw).origin.z) + 0.055
			var k_diff := (_skel.get_bone_global_pose(rk_sw).origin.z - _skel.get_bone_global_pose(lk_sw).origin.z) + 0.060 if (lk_sw >= 0 and rk_sw >= 0) else f_diff * 0.6
			raw_stride = clampf((f_diff * 0.65 + k_diff * 0.58) / 0.62, -1.0, 1.0)
	_walk_swing_s = lerpf(_walk_swing_s, raw_stride, 1.0 - exp(-44.0 * dt))
	# ~69 ms pendulum lag mirroring Bandai Namco DS1 walk_active forearm/elbow lag (+67 ms)
	_walk_swing_lag = lerpf(_walk_swing_lag, _walk_swing_s, 1.0 - exp(-14.5 * dt))
	var hspd_loco := Vector2(vel.x, vel.z).length()
	var tgt_gait := 1.0 if _is_sprinting else (0.0 if _is_retreating else clampf((hspd_loco - 2.65) / 3.85, 0.0, 0.72))
	_walk_gait_m = lerpf(_walk_gait_m, tgt_gait, 1.0 - exp(-9.5 * dt))

	if _upright_walk_w > 0.005:
		var ww := _upright_walk_w * _upright_walk_w * (3.0 - 2.0 * _upright_walk_w) * (1.0 - _poise_w * 0.85)
		if ww > 0.005:
			# Combat-stalk & advance biomechanics calibrated against Bandai Namco DS1 optical mocap
			# (walk_angry lean +7.6 deg, pelvY +-8.0 deg, pelvR +-6.1 deg, chestY +-10.4 deg, chestR +-3.1 deg,
			#  headY +-2.9 deg stabilized; walk_active +67 ms forearm pendulum lag & dynamic elbow fold).
			var g := _walk_gait_m
			var s := _walk_swing_s
			var sl := _walk_swing_lag
			var s2 := s * s
			var whip := clampf(s - sl, -0.65, 0.65)
			for b_nm in ["spine", "spine1", "spine2"]:
				var bi := _bi(String(b_nm))
				if bi >= 0:
					var rq := _skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(bi, _skel.get_bone_pose_rotation(bi).slerp(rq, ww * 0.86))
			for h_nm in ["neck", "head"]:
				var hbi := _bi(String(h_nm))
				if hbi >= 0:
					var hrq := _skel.get_bone_rest(hbi).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(hbi, _skel.get_bone_pose_rotation(hbi).slerp(hrq, ww * 0.92))
			for sh_nm in ["l_sh", "r_sh"]:
				var sbi := _bi(String(sh_nm))
				if sbi >= 0:
					var srq := _skel.get_bone_rest(sbi).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(sbi, _skel.get_bone_pose_rotation(sbi).slerp(srq, ww * 0.88))
			# Preserve athletic hip roll/yaw elasticity for organic weight shift; center backpedal twist bias
			if hi_p >= 0:
				var h_rest := _skel.get_bone_rest(hi_p).basis.orthonormalized().get_rotation_quaternion()
				var h_cur := _skel.get_bone_pose_rotation(hi_p).normalized()
				var h_eul := (h_rest.inverse() * h_cur).get_euler()
				h_eul.z *= (1.0 - ww * 0.44)
				h_eul.y *= (1.0 - ww * (0.76 if _is_retreating else 0.42))
				_skel.set_bone_pose_rotation(hi_p, (h_rest * Quaternion.from_euler(h_eul)).normalized())
				if _hips_rest_saved:
					var base_sink := -0.036 if _is_retreating else -lerpf(0.026, 0.048, g)
					var step_dip := -lerpf(0.012, 0.018, g) * s2
					var cur_hp_w := _skel.get_bone_pose_position(hi_p)
					_skel.set_bone_pose_position(hi_p, cur_hp_w + Vector3(0.0, (base_sink + step_dip) * ww, 0.0))
			var lean_tot := (7.0 if _is_retreating else lerpf(6.8, 15.2, g)) + (s2 - 0.5) * lerpf(2.2, 3.4, g)
			var blade_base := 11.5 if wstyle == "miaodao" else 9.0
			var blade_yaw := 12.0 if _is_retreating else lerpf(blade_base, 3.2, g)
			var tw_tot := (-5.8 if _is_retreating else -lerpf(8.0, 12.8, g)) * s
			var yaw_tot := blade_yaw + tw_tot
			var roll_tot := (-2.2 if _is_retreating else lerpf(3.2, 4.6, g)) * sl
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(lean_tot * 0.28, yaw_tot * 0.24, roll_tot * 0.25), ww)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(lean_tot * 0.34, yaw_tot * 0.34, roll_tot * 0.35), ww)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(lean_tot * 0.38, yaw_tot * 0.42, roll_tot * 0.40), ww)
			# Counter-stabilize neck & head (slight fierce chin-tuck, eyes locked straight downrange)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-lean_tot * 0.46, -yaw_tot * 0.44, -roll_tot * 0.45), ww)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-lean_tot * 0.42, -yaw_tot * 0.48, -roll_tot * 0.48), ww)
			var carry_w := ww * (0.76 if _is_sprinting else 0.90)
			# Dropped coiled clavicles with elastic weight-acceptance settle and opposing shoulder glide
			var step_settle := sl * sl * 1.4
			var sh_tilt := s * lerpf(1.1, 1.8, g)
			var sh_prot := s * (1.8 if _is_retreating else lerpf(3.2, 5.0, g))
			var cl_base_l := lerpf(9.6, 8.2, g)
			var cl_base_r := lerpf(11.8, 10.2, g)
			_apply_clavicle_poise(lsh_b, rsh_b, cl_base_l + step_settle - sh_tilt, sh_prot + (1.6 if blade_yaw > 6.0 else 0.0), cl_base_r + step_settle + sh_tilt, -sh_prot - (1.4 if blade_yaw > 6.0 else 0.0), ww, 0.88)
			var sw_r := -s * lerpf(0.14, 0.24, g)
			var sw_r_lag := -sl * lerpf(0.14, 0.24, g)
			var scab_flare := maxf(0.0, -s) * 0.16
			var fwd_bend := clampf((sl + 0.36) * 0.76, 0.0, 1.0)
			var l_ux := lerpf(0.27, 0.31, g) + scab_flare * 0.24 - maxf(0.0, s) * 0.04
			var l_uz := lerpf(-0.10, -0.02, g) + s * (0.14 if _is_retreating else lerpf(0.28, 0.46, g))
			var l_fx := lerpf(0.35, 0.30, g) + scab_flare * 0.88 - fwd_bend * 0.09
			var l_fy := lerpf(-0.91, -0.76, g) + fwd_bend * lerpf(0.18, 0.32, g)
			var l_fz := l_uz + lerpf(0.24, 0.40, g) + fwd_bend * lerpf(0.26, 0.34, g)
			if wstyle == "staff" and not _is_sprinting:
				# 「行者抱月斜行杖」: two-handed diagonal temple-monk iron staff combat carriage
				_apply_clavicle_poise(lsh_b, rsh_b, 7.0 + step_settle, 6.5 + sh_prot * 0.4, 8.5 + step_settle, 5.5 - sh_prot * 0.4, carry_w, 0.84)
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.30, -0.84, 0.45 + sw_r * 0.25).normalized(), Vector3(-0.08, -0.34 + sl * 0.04, 0.94 + sw_r_lag * 0.20), carry_w, 10.0, 0.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(0.56, 0.44 + whip * 0.08, 0.70), carry_w)
				var staff_mid := _weapon_point_model(Vector3(0.0, 0.34, 0.0))
				var staff_dir := (_weapon_point_model(Vector3(0.0, 0.56, 0.0)) - staff_mid).normalized()
				_solve_left_hand_grip_ik(la, lfa, lh, staff_mid, staff_dir, Vector3(0.76, -0.60, 0.14), carry_w * 0.98, -10.0, 4.0)
				_l_hand_mode = "grip"
				_l_hand_w = maxf(_l_hand_w, carry_w)
			elif wstyle == "miaodao" and not _is_sprinting:
				# 「苗刀半身沉步拖锋」: coiled bladed advance, lagged open-palm left counterbalance, weighty dragging saber tip
				for ab_nm: String in ["l_arm", "l_fore", "l_hand", "r_arm", "r_fore"]:
					var abi := _bi(ab_nm)
					if abi >= 0:
						_skel.set_bone_pose_rotation(abi, _skel.get_bone_pose_rotation(abi).slerp(_skel.get_bone_rest(abi).basis.orthonormalized().get_rotation_quaternion(), ww * 0.80))
				PoseComposer.aim_arm(_skel, la, lfa, lh,
					Vector3(l_ux, -0.94, l_uz).normalized(),
					Vector3(l_fx, l_fy, l_fz).normalized(),
					ww * 0.90, -5.0, -2.0)
				if lh >= 0:
					var lhrq_m := _skel.get_bone_rest(lh).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(lh, _skel.get_bone_pose_rotation(lh).slerp(lhrq_m, ww * 0.76))
					PoseComposer.rotate_bone_model(_skel, lh, Vector3(-whip * 20.0 + fwd_bend * 8.0, -7.0 - fwd_bend * 5.0, -4.0 + sl * 5.0), ww * 0.74)
				if _is_retreating:
					PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.28, -0.88, 0.34 + sw_r * 0.35).normalized(), Vector3(-0.28, -0.48 + sl * 0.05, 0.82 + sw_r_lag * 0.38).normalized(), carry_w, 8.0, 2.0)
					_aim_hand_blade(rh, _grip_y_r, Vector3(-0.42, -0.06 + sw_r_lag * 0.12 + whip * 0.08, 0.90).normalized(), carry_w)
				else:
					var r_uz := lerpf(-0.14, -0.22, g) + sw_r
					var r_fz := r_uz - lerpf(0.11, 0.18, g) + sw_r_lag * 0.55
					PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.29, -0.93, r_uz).normalized(), Vector3(-0.37, -0.86, r_fz).normalized(), carry_w * 0.94, 6.0, 4.0)
					_aim_hand_blade(rh, _grip_y_r, Vector3(-0.42 + sl * 0.05, -0.45 + sw_r_lag * 0.16 + whip * 0.14, -0.79 + sw_r_lag * 0.22).normalized(), carry_w * 0.90)
				_l_hand_mode = "relaxed"
				_l_hand_w = maxf(_l_hand_w, ww * 0.88)
			else:
				# Single-hand swordsman combat gait: dynamic elbow pendulum lag and weighted trailing blade
				for ab_nm: String in ["l_arm", "l_fore", "l_hand", "r_arm", "r_fore"]:
					var abi := _bi(ab_nm)
					if abi >= 0:
						_skel.set_bone_pose_rotation(abi, _skel.get_bone_pose_rotation(abi).slerp(_skel.get_bone_rest(abi).basis.orthonormalized().get_rotation_quaternion(), ww * (0.68 if _is_sprinting else 0.80)))
				PoseComposer.aim_arm(_skel, la, lfa, lh,
					Vector3(l_ux, -0.93, l_uz).normalized(),
					Vector3(l_fx, l_fy, l_fz).normalized(),
					ww * (0.82 if _is_sprinting else 0.90), -5.0, -2.0)
				if lh >= 0:
					var lhrq := _skel.get_bone_rest(lh).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(lh, _skel.get_bone_pose_rotation(lh).slerp(lhrq, ww * (0.72 if _is_sprinting else 0.78)))
					PoseComposer.rotate_bone_model(_skel, lh, Vector3(-whip * 20.0 + fwd_bend * 8.0, -6.0 - fwd_bend * 5.0, -4.0 + sl * 5.0), ww * 0.72)
				if _is_retreating and not _is_sprinting:
					# Locked-on retreat keeps blade point forward guarding center gate ("虚步提锋警戒")
					PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.26, -0.85, 0.42 + sw_r * 0.35).normalized(), Vector3(-0.14, -0.43 + sl * 0.05, 0.89 + sw_r_lag * 0.35).normalized(), carry_w, 8.0, 2.0)
					_aim_hand_blade(rh, _grip_y_r, Vector3(0.14, 0.10 + sw_r_lag * 0.10 + whip * 0.08, 0.98).normalized(), carry_w)
				else:
					var rear_z := (-0.24 if _is_sprinting else lerpf(-0.14, -0.22, g)) + sw_r
					var fore_z := rear_z - (0.18 if _is_sprinting else lerpf(0.11, 0.16, g)) + sw_r_lag * 0.55
					PoseComposer.aim_arm(_skel, ra, rfa, rh,
						Vector3(-0.29, -0.93, rear_z).normalized(),
						Vector3(-0.36, -0.86, fore_z).normalized(),
						carry_w * 0.93, 6.0, 4.0)
					var trail_d := Vector3(-0.26, -0.40 + sw_r_lag * 0.15 + whip * 0.12, -0.88 + sw_r_lag * 0.22).normalized() if wstyle == "staff" else Vector3(-0.30 + sl * 0.04, -0.56 + sw_r_lag * 0.16 + whip * 0.14, -0.77 + sw_r_lag * 0.24).normalized()
					_aim_hand_blade(rh, _grip_y_r, trail_d, carry_w * 0.89)
				_l_hand_mode = "fist" if (wstyle == "jiedao" or _is_sprinting) else "relaxed"
				_l_hand_w = maxf(_l_hand_w, ww * 0.84)

	if _block_poise_w > 0.005:
		var bw := _block_poise_w * _block_poise_w * (3.0 - 2.0 * _block_poise_w)
		var recoil_j := clampf(_parry_kick * 0.24 + _guard_push * 0.14, 0.0, 0.34)
		# Crisp high half-turned Chinese three-seven empty-bow stance (三七步 · 杜绝低蹲塌腰)
		if hi_p >= 0 and _hips_rest_saved:
			var drop_b := -0.072 if wstyle in ["jiedao", "miaodao"] else -0.052
			var hp_cur := _skel.get_bone_pose_position(hi_p)
			_skel.set_bone_pose_position(hi_p, hp_cur.lerp(_hips_rest_pos + Vector3(0.0, drop_b, -0.03 * recoil_j), bw * 0.84))
			var hq_rest := _skel.get_bone_rest(hi_p).basis.orthonormalized().get_rotation_quaternion()
			_skel.set_bone_pose_rotation(hi_p, _skel.get_bone_pose_rotation(hi_p).slerp(hq_rest, bw * 0.78))
		for leg_nm in ["l_upleg", "l_leg", "l_foot", "r_upleg", "r_leg", "r_foot"]:
			var lbi := _bi(String(leg_nm))
			if lbi >= 0:
				var lrq := _skel.get_bone_rest(lbi).basis.orthonormalized().get_rotation_quaternion()
				_skel.set_bone_pose_rotation(lbi, _skel.get_bone_pose_rotation(lbi).slerp(lrq, bw * 0.74))
		var lu_b := _bi("l_upleg"); var ll_b := _bi("l_leg"); var lf_b := _bi("l_foot")
		var ru_b := _bi("r_upleg"); var rl_b := _bi("r_leg"); var rf_b := _bi("r_foot")
		PoseComposer.aim_bone_dir(_skel, lu_b, ll_b, Vector3(0.11, -0.89, 0.44), bw * 0.76)
		PoseComposer.aim_bone_dir(_skel, ll_b, lf_b, Vector3(0.08, -0.97, 0.14), bw * 0.76)
		PoseComposer.aim_bone_dir(_skel, ru_b, rl_b, Vector3(-0.14, -0.91, -0.39), bw * 0.76)
		PoseComposer.aim_bone_dir(_skel, rl_b, rf_b, Vector3(-0.12, -0.90, -0.42), bw * 0.76)
		for ub_nm in ["spine", "spine1", "spine2", "neck", "head", "l_sh", "r_sh", "l_arm", "l_fore", "l_hand", "r_arm", "r_fore", "r_hand"]:
			var ubi := _bi(String(ub_nm))
			if ubi >= 0:
				var urq := _skel.get_bone_rest(ubi).basis.orthonormalized().get_rotation_quaternion()
				_skel.set_bone_pose_rotation(ubi, _skel.get_bone_pose_rotation(ubi).slerp(urq, bw * 0.90))
		var twist_kick := recoil_j * 22.0
		PoseComposer.rotate_bone_model(_skel, sp, Vector3(3.0 - recoil_j * 8.0, -16.0 - twist_kick * 0.4, 0.0), bw)
		PoseComposer.rotate_bone_model(_skel, sp1, Vector3(2.0 - recoil_j * 6.0, -12.0 - twist_kick * 0.3, 0.0), bw)
		PoseComposer.rotate_bone_model(_skel, sp2, Vector3(1.5 - recoil_j * 6.0, -10.0 - twist_kick * 0.3, 0.0), bw)
		PoseComposer.rotate_bone_model(_skel, nk, Vector3(-2.5, 17.0 + twist_kick * 0.4, 0.0), bw)
		PoseComposer.rotate_bone_model(_skel, hd, Vector3(-4.0, 21.0 + twist_kick * 0.5, 0.0), bw)
		# Scapulohumeral protraction following forward guard arms so shoulders stay rounded & anchored instead of flat-pinned
		_apply_clavicle_poise(lsh_b, rsh_b, 5.5, 11.0, 4.8, 10.0 - recoil_j * 5.0, bw, 0.90)
		match wstyle:
			"miaodao":
				# 「苗刀双手右斜挂格势」: right hand upper-right, left palm crease locked strictly around lower hilt above pommel
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.50 - recoil_j * 0.14, -0.40 + recoil_j * 0.14, 0.76).normalized(), Vector3(-0.10 - recoil_j * 0.11, 0.28 + recoil_j * 0.18, 0.95).normalized(), bw * 0.96, 8.0, -6.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(-0.56 - recoil_j * 0.14, 0.75 + recoil_j * 0.14, 0.34).normalized(), bw * 0.98)
				var pom_b := _weapon_point_model(Vector3(0.0, -0.22, 0.0))
				var pom_dir := (_weapon_point_model(Vector3(0.0, 0.06, 0.0)) - pom_b).normalized()
				_solve_left_hand_grip_ik(la, lfa, lh, pom_b, pom_dir, Vector3(0.90, -0.38, 0.18), bw * 0.99, -10.0, 6.0)
				_l_hand_mode = "grip"
			"staff":
				# 「少林禅杖 · 双手拦门抱月架」: twin-hand braced diagonal iron bar blocking entire center gate
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.34 - recoil_j * 0.16, -0.58 + recoil_j * 0.14, 0.74), Vector3(-0.08 - recoil_j * 0.14, 0.04 + recoil_j * 0.20, 0.99), bw * 0.95, 8.0, -4.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(0.62 - recoil_j * 0.16, 0.70 + recoil_j * 0.16, 0.36), bw * 0.96)
				var staff_hi := _weapon_point_model(Vector3(0.0, 0.44, 0.0))
				var staff_hdir := (_weapon_point_model(Vector3(0.0, 0.66, 0.0)) - staff_hi).normalized()
				_solve_left_hand_grip_ik(la, lfa, lh, staff_hi, staff_hdir, Vector3(0.78, -0.58, 0.18), bw * 0.98, -10.0, 6.0)
				_l_hand_mode = "grip"
			"jiedao":
				# 「重戒刀 · 左掌顶背铁门架」: wide high cross-brace with open left palm pressing against dull thick blade spine
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.36 - recoil_j * 0.18, -0.50 + recoil_j * 0.14, 0.79), Vector3(-0.10 - recoil_j * 0.16, 0.16 + recoil_j * 0.22, 0.98), bw * 0.95, 8.0, -6.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(0.84 - recoil_j * 0.16, 0.42 + recoil_j * 0.20, 0.34), bw * 0.96)
				var spine_pt := _weapon_point_model(Vector3(0.0, 0.42, -0.055))
				PoseComposer.solve_two_bone_ik(_skel, la, lfa, lh, spine_pt, Vector3(0.74, -0.62, 0.20), bw * 0.92, -10.0, 4.0)
				_l_hand_mode = "salute"
			_:
				# 「单刀斜格 · 左掌扶腕」: bring right wrist comfortably inside left arm reach so open left palm seats flush on right inner forearm cuff
				PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.22 - recoil_j * 0.11, -0.50 + recoil_j * 0.12, 0.83).normalized(), Vector3(0.06 - recoil_j * 0.09, 0.14 + recoil_j * 0.18, 0.98).normalized(), bw * 0.95, 8.0, -6.0)
				_aim_hand_blade(rh, _grip_y_r, Vector3(0.72 - recoil_j * 0.18, 0.62 + recoil_j * 0.20, 0.31).normalized(), bw * 0.96)
				var p_rf := _skel.get_bone_global_pose(rfa).origin
				var p_rh := _skel.get_bone_global_pose(rh).origin
				var wrist_support := p_rh.lerp(p_rf, 0.30) + Vector3(0.025, -0.015, -0.028)
				PoseComposer.solve_two_bone_ik(_skel, la, lfa, lh, wrist_support, Vector3(0.78, -0.58, 0.16), bw * 0.98, -8.0, 6.0)
				_aim_hand_blade(lh, Vector3(0.0, 1.0, 0.0), Vector3(-0.30, 0.86, 0.40), bw * 0.92)
				_l_hand_mode = "salute"
		_l_hand_w = maxf(_l_hand_w, bw * 0.94)

	# 「独臂刀王」 signature discipline: pin empty left arm rigidly behind lower back during the entire ultimate
	_one_arm_w = lerpf(_one_arm_w, 1.0 if one_arm_ult_active else 0.0, 1.0 - exp(-22.0 * dt))
	if _one_arm_w > 0.005:
		var ow := _one_arm_w * _one_arm_w * (3.0 - 2.0 * _one_arm_w)
		if one_arm_ult_pose == 1:
			# Deep coiled one-armed draw stance (藏臂沉腰蓄锋)
			if hi_p >= 0 and _hips_rest_saved:
				var chp := _skel.get_bone_pose_position(hi_p)
				_skel.set_bone_pose_position(hi_p, chp.lerp(_hips_rest_pos + Vector3(0.0, -0.105, 0.04), ow * 0.88))
			for ub_nm: String in ["spine", "spine1", "spine2", "neck", "head", "l_sh", "r_sh", "l_arm", "l_fore", "l_hand", "r_arm", "r_fore", "r_hand"]:
				var ubi := _bi(ub_nm)
				if ubi >= 0:
					var urq := _skel.get_bone_rest(ubi).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(ubi, _skel.get_bone_pose_rotation(ubi).slerp(urq, ow * 0.88))
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(7.5, 16.0, -2.5), ow)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(6.5, 12.0, -2.0), ow)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(4.5, 10.0, -1.5), ow)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(-7.0, -17.0, 2.0), ow)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(-9.5, -21.0, 2.5), ow)
			_apply_clavicle_poise(lsh_b, rsh_b, 10.5, -8.0, 12.0, -5.0, ow, 0.88)
			PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.34, -0.84, -0.42).normalized(), Vector3(-0.42, -0.60, -0.68).normalized(), ow * 0.96, 12.0, 6.0)
			_aim_hand_blade(rh, _grip_y_r, Vector3(-0.30, -0.22, 0.93).normalized(), ow * 0.96)
		elif one_arm_ult_pose == 2:
			# Serene icy-calm back-to-back swordsman finish (背身垂锋定势): low relaxed dropped shoulders, graceful tapered silhouette
			for ub_nm: String in ["spine", "spine1", "spine2", "neck", "head", "l_sh", "r_sh", "l_arm", "l_fore", "l_hand", "r_arm", "r_fore", "r_hand"]:
				var ubi := _bi(ub_nm)
				if ubi >= 0:
					var urq := _skel.get_bone_rest(ubi).basis.orthonormalized().get_rotation_quaternion()
					_skel.set_bone_pose_rotation(ubi, _skel.get_bone_pose_rotation(ubi).slerp(urq, ow * 0.92))
			PoseComposer.rotate_bone_model(_skel, sp, Vector3(-3.0, 14.0, 0.0), ow)
			PoseComposer.rotate_bone_model(_skel, sp1, Vector3(-3.0, 10.0, 0.0), ow)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-4.0, 10.0, 0.0), ow)
			PoseComposer.rotate_bone_model(_skel, nk, Vector3(1.5, -16.0, 0.0), ow)
			PoseComposer.rotate_bone_model(_skel, hd, Vector3(2.0, -22.0, 0.0), ow)
			_apply_clavicle_poise(lsh_b, rsh_b, 11.5, -10.0, 13.5, -2.0, ow, 0.90)
			PoseComposer.aim_arm(_skel, ra, rfa, rh, Vector3(-0.29, -0.95, -0.06).normalized(), Vector3(-0.36, -0.91, 0.20).normalized(), ow * 0.96, 10.0, 4.0)
			_aim_hand_blade(rh, _grip_y_r, Vector3(-0.56, -0.68, -0.47).normalized(), ow * 0.96)
		# Lock empty left arm cleanly across lower back with depressed (-Z, not shrugged +Z) left clavicle
		if lsh_b >= 0:
			var lsrq := _skel.get_bone_rest(lsh_b).basis.orthonormalized().get_rotation_quaternion()
			_skel.set_bone_pose_rotation(lsh_b, _skel.get_bone_pose_rotation(lsh_b).slerp(lsrq, ow * 0.88))
			PoseComposer.rotate_bone_model(_skel, lsh_b, Vector3(0.0, 10.0, -11.5), ow * 0.88)
		PoseComposer.aim_arm(_skel, la, lfa, lh, Vector3(0.19, -0.82, -0.54).normalized(), Vector3(-0.54, -0.48, -0.69).normalized(), ow * 0.97, 12.0, 0.0)
		_l_hand_mode = "fist"
		_l_hand_w = maxf(_l_hand_w, ow * 0.98)

func _snap_yaw(new_yaw: float) -> void:
	# Instant zero-latency gameplay heading change paired with smooth exponential visual catch-up on model_slot.rotation.y
	var diff := angle_difference(new_yaw, yaw)
	yaw = new_yaw
	_vis_yaw_off = clampf(wrapf(_vis_yaw_off + diff, -PI, PI), -PI, PI)

func _spawn_swing_slash_vfx(kind: String) -> void:
	if _vfx == null or not _vfx.has_method("spawn_hero_slash_arc"):
		return
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var origin := global_position + fwd * 0.28 + Vector3(0.0, 1.24, 0.0)
	var edge := Color(1.52, 1.72, 2.08)   # crisp cold moonlit silver glint
	var body := Color(0.26, 0.36, 0.52)   # whisper-thin ink-slate draft
	var inten := 0.58
	var sc := 0.96
	var dur := 0.17
	var pitch := 0.0
	var roll := -22.0
	var dsign := 1.0
	if _active_plunge or _pending_focus_spent >= 2:
		edge = Color(1.75, 1.48, 0.84)
		body = Color(0.46, 0.30, 0.16)
		inten = 0.78
		sc = 1.16
		dur = 0.21
	elif _active_slide_strike or _active_dodge_strike:
		edge = Color(1.18, 1.74, 1.92)
		body = Color(0.18, 0.40, 0.48)
		inten = 0.68
		sc = 1.04
	elif kind == "counter" or _pending_focus_spent == 1:
		edge = Color(1.68, 1.56, 1.12)
		body = Color(0.38, 0.34, 0.22)
		inten = 0.74
		sc = 1.08
	match action:
		"combo_1":
			pitch = 4.0; roll = -14.0; dsign = 1.0; origin.y = 1.20
		"combo_2":
			pitch = -6.0; roll = 16.0; dsign = -1.0; sc *= 1.18; origin.y = 1.24
		"combo_3":
			pitch = 2.0; roll = -10.0; dsign = 1.0; sc *= 1.24; inten += 0.14; dur = 0.24; origin.y = 1.26
		"counter":
			pitch = 16.0; roll = 48.0; dsign = -1.0; sc *= 1.12; origin.y = 1.28
		"slam":
			pitch = 14.0; roll = -72.0; dsign = 1.0; sc *= 1.22; dur = 0.22; origin.y = 1.38
		"flourish":
			pitch = 6.0; roll = 28.0; dsign = -1.0; sc *= 1.14; dur = 0.21; origin.y = 1.26
	_vfx.spawn_hero_slash_arc(origin, yaw, pitch, roll, dsign, sc, dur, edge, body, inten)
	_vfx.spawn_sparks(origin + fwd * (1.55 * sc), fwd.rotated(Vector3.UP, dsign * 0.65) + Vector3.UP * 0.18, Color(edge.r * 1.1, edge.g * 1.1, edge.b * 1.1, 1.0), 0.20)

static func _clip_active_start(key: String) -> float:
	# The 5 retargeted KungfuAthleteBot GVHMR wushu attacks start tightly on their anticipation coil (0.0s).
	if key == "sword_judgment":
		return 0.060
	return 0.0

func _full_arc_speed(key: String, dur: float, fallback: float) -> float:
	# Span the full 0..anim.length GVHMR martial-arts arc (coil -> whip cut -> zanshin settle) cleanly inside action_dur.
	if _is_silverblade and _anim != null and _clip_map.has(key) and key in ["combo_1", "combo_2", "combo_3", "counter", "slam"]:
		var a := _anim.get_animation(String(_clip_map[key]))
		if a != null and a.length > 0.05:
			return clampf(a.length / maxf(0.18, dur), 0.72, 2.45)
	return fallback

func _finish_attack_to_loco(move_vec: Vector3) -> void:
	# Immediately kick off the locomotion/idle crossfade on the exact exit frame to prevent a 1-frame clamped tail freeze
	if move_vec.length_squared() > 0.01:
		action = "march"
		_loco_walking = true
		var clip_k := "walk_wounded" if (_is_silverblade and is_limping and _clip_map.has("walk_wounded")) else ("sprint_lean" if (_is_sprinting and _clip_map.has("sprint_lean")) else ("run_fast" if _is_silverblade else "march"))
		_loco_clip_cur = clip_k
		_play_clip(clip_k, 0.16, false, 1.0)
	else:
		action = "idle"
		_loco_walking = false
		_loco_clip_cur = ""
		_play_clip("idle", 0.20, false, 1.0)

func _play_clip(key: String, blend := 0.14, force := false, speed := 1.0, start_t: float = 0.0) -> void:
	if _anim == null:
		return
	var k := key if _clip_map.has(key) else "idle"
	if not _clip_map.has(k):
		return
	var aname: String = _clip_map[k]
	var same := _active_clip == aname
	if same and not force:
		_anim.speed_scale = speed
		return
	if blend > 0.001:
		# Capture exact live displayed skeleton pose for shortest-arc inertialization instead of hard-snapping
		_capture_pose_xfade(maxf(0.08, blend))
		if _in_valid:
			if action != "idle":
				_poise_w = 0.0
			if action != "march" or _is_sprinting:
				_upright_walk_w = 0.0
			if action != "block":
				_block_poise_w = 0.0
	# Always keep AnimationPlayer custom_speed at 1.0 and drive playback solely via speed_scale
	# (passing custom_speed != 1.0 AND setting speed_scale squared the rate, e.g. 0.52^2 = 0.27x, AND shrank advance(start_t)!)
	var use_in := _in_valid and blend > 0.001
	var safe_start := maxf(0.0, start_t)
	if same and force:
		_anim.stop(false)
		_anim.play(aname, 0.0, 1.0)
		_anim.speed_scale = speed
		if use_in or safe_start > 0.0:
			_anim.seek(safe_start, true)
	else:
		_anim.play(aname, 0.0 if use_in else blend, 1.0)
		_anim.speed_scale = speed
		if use_in:
			_anim.seek(safe_start, true)
		elif safe_start > 0.0:
			_anim.advance(safe_start / maxf(0.05, absf(speed)))
		elif blend <= 0.001 and force:
			_anim.seek(0.0, true)
	_active_clip = aname

func reset_state(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	vel = Vector3.ZERO
	yaw = PI
	rotation.y = yaw
	hp = MAX_HP
	stamina = MAX_STAMINA
	stamina_delay = 0.0
	gourds = MAX_GOURDS
	focus = 0.0
	_sim_clock = 0.0
	anim_frozen = false
	_active_item = null
	_active_item_applied = false
	_ward_timer = 0.0
	_ward_skill = null
	_buffered_skill_slot = &""
	action_buffer.clear()
	if statuses:
		statuses.clear_all()
	if inventory:
		inventory.refill_all(false)
		gourds = inventory.get_charges(&"qingyan_gourd")
	if skills:
		skills.reset_duel()
	if equipment:
		equipment.reset_duel()
	_pending_focus_spent = 0
	_dodge_strike_window = 0.0
	_active_dodge_strike = false
	_slide_strike_window = 0.0
	_active_slide_strike = false
	_active_plunge = false
	_judgment_mask = 0
	_judgment_pips = 0
	_vault_cd = 0.0
	_slash_fx_fired = false
	_vis_yaw_off = 0.0
	_pace_sm = 1.0
	_poise_w = 1.0
	_upright_walk_w = 0.0
	_limp_w = 0.0
	is_limping = false
	one_arm_ult_active = false
	one_arm_ult_pose = 0
	_one_arm_w = 0.0
	_block_poise_w = 0.0
	_loco_walking = false
	_loco_clip_cur = ""
	_loco_switch_cd = 0.0
	_in_valid = false
	_in_pending = false
	nose_intact = true
	action = "idle"
	action_timer = 0.0
	hit_fired = false
	combo_step = 0
	combo_window = 0.0
	buffered_atk = 0.0
	buffered_heavy = 0.0
	buffered_dodge = 0.0
	buffered_block = 0.0
	buffered_drink = 0.0
	counter_window = 0.0
	left_down = false
	left_hold = 0.0
	block_held = false
	block_elapsed = 0.0
	_block_min_timer = 0.0
	_parry_chain_timer = 0.0
	_parry_spam_level = 0
	_parry_spam_reset = 0.0
	_swap_surge_cd = 0.0
	_ghost_active = false
	_ghost_t = 0.0
	dodge_iframes = 0.0
	dodge_cd = 0.0
	_slide_cd = 0.0
	invuln_timer = 0.0
	hit_flash = 0.0
	recoil_timer = 0.0
	suspension_y = 0.0
	_step_cd = 0.0
	_lean_pitch = 0.0
	_lean_roll = 0.0
	_demo_pose = ""
	_demo_timer = 0.0
	_pose_w = 0.0
	_active_pose_id = ""
	_parry_kick = 0.0
	_guard_push = 0.0
	_draw_timer = 0.0
	_drink_healed = false
	_hip_drop = 0.0
	_is_sprinting = false
	set_decapitated(false)
	is_dead = false
	last_hit_dir = Vector3.BACK
	_death_t = 0.0
	_death_step = 0
	_death_side = 1.0
	if _skel != null and _hips_rest_saved:
		var hi_r := _bi("hips")
		if hi_r >= 0:
			_skel.set_bone_pose_position(hi_r, _hips_rest_pos)
	if _weapon_holder:
		_weapon_holder.position = _weapon_base_pos
		_weapon_holder.basis = _weapon_base_basis
	if _rim_light:
		_rim_light.light_energy = 1.25
	model_slot.position = Vector3.ZERO
	model_slot.rotation = Vector3.ZERO
	if _weapon_trail:
		_weapon_trail.emitting = false
		_weapon_trail.clear()
	_play_clip("idle", 0.0, true)
	focus_changed.emit(focus)
	_ready_done = true

func focus_pips() -> int:
	return int(floor(focus + 0.0001))

func add_focus(amount: float) -> int:
	if amount <= 0.0:
		return 0
	var prev_pips := focus_pips()
	focus = clampf(focus + amount, 0.0, MAX_FOCUS)
	focus_changed.emit(focus)
	return maxi(0, focus_pips() - prev_pips)

func _consume_focus_pips() -> int:
	var pips := focus_pips()
	if pips > 0:
		focus = maxf(0.0, focus - float(pips))
		focus_changed.emit(focus)
	return pips

func _init_loadout_components() -> void:
	if catalog == null:
		if ResourceLoader.exists(LoadoutCatalog.DEFAULT_PATH):
			catalog = load(LoadoutCatalog.DEFAULT_PATH) as LoadoutCatalog
		else:
			catalog = LoadoutCatalog.new()
	catalog.index()
	equipment = EquipmentComponent.new()
	equipment.name = "EquipmentComponent"
	add_child(equipment)
	equipment.setup(catalog)
	equipment.active_weapon_changed.connect(_on_equipment_weapon_changed)
	equipment.swap_surge_triggered.connect(_on_swap_surge_triggered)

	inventory = InventoryComponent.new()
	inventory.name = "InventoryComponent"
	add_child(inventory)
	inventory.setup(catalog)
	inventory.item_consumed.connect(_on_inventory_item_consumed)

	skills = SkillComponent.new()
	skills.name = "SkillComponent"
	add_child(skills)
	skills.setup(catalog)
	skills.skill_hit_requested.connect(_on_skill_hit_requested)

	statuses = StatusEffectComponent.new()
	statuses.name = "StatusEffectComponent"
	add_child(statuses)

func _build_weapon_models() -> void:
	_weapon_nodes.clear()
	for w in catalog.weapons:
		if w == null or w.id == &"":
			continue
		var node: Node3D = null
		if w.use_normalized_loader and w.model_scene != null:
			node = WeaponFactory.load_normalized_weapon(w.model_scene.resource_path, w.norm_length, w.norm_grip_ratio, false)
		elif w.model_scene != null:
			node = w.model_scene.instantiate() as Node3D
		if node == null:
			node = WeaponFactory.build_fallback_staff() if w.is_staff_like() else WeaponFactory.build_fallback_blade(Color(1.0, 0.78, 0.36), 1.52)
		node.scale = w.model_scale_vec
		node.position = w.grip_offset
		node.rotation_degrees = w.grip_euler_deg
		node.visible = false
		_weapon_holder.add_child(node)
		_weapon_nodes[String(w.id)] = node

func _on_equipment_weapon_changed(w: WeaponData, _slot_idx: int) -> void:
	if w == null:
		return
	_active_weapon = w
	weapon_id = "staff" if w.is_staff_like() else "blade"
	combo_step = 0
	var key := String(w.id)
	for k in _weapon_nodes:
		(_weapon_nodes[k] as Node3D).visible = (k == key)
	if _trail_base and _trail_tip:
		if not _is_silverblade and w.id == &"silver_blade":
			_trail_base.position = Vector3(0.0, 0.94, 0.0)
			_trail_tip.position = Vector3(0.0, 1.42, 0.0)
		else:
			_trail_base.position = w.trail_base_local
			_trail_tip.position = w.trail_tip_local
		if _weapon_trail:
			_weapon_trail.clear()
	if skills:
		skills.set_signature_skill(w.signature_skill_id)
	if _ready_done:
		_capture_pose_xfade(0.20)
		_draw_timer = 0.30
		if is_attacking() and action_timer >= action_dur * 0.48:
			action = "idle"
		if _sfx:
			_sfx.play(String(w.swing_sfx_key), -6.0, 0.12, 1.12)
	weapon_changed.emit(String(w.id))

func _on_swap_surge_triggered(gain: float) -> void:
	if not _ready_done:
		return
	stamina = minf(MAX_STAMINA, stamina + gain)
	stamina_delay = 0.0
	if _vfx:
		_vfx.spawn_sparks(global_position + Vector3(0.0, 1.25, 0.0), Vector3.UP, Color(0.76, 0.96, 0.94, 1.0), 0.28)

func _on_inventory_item_consumed(_item: ItemData, _remaining: int) -> void:
	gourds = inventory.get_charges(&"qingyan_gourd")

func get_active_weapon() -> WeaponData:
	return _active_weapon

func get_execute_dmg_mult() -> float:
	var w_mult := _active_weapon.execute_dmg_mult if _active_weapon != null else 1.0
	var s_mult := statuses.get_dmg_mult() if statuses != null else 1.0
	return w_mult * s_mult

func select_weapon_slot(idx: int) -> void:
	if equipment:
		equipment.select_slot(idx, _ready_done)

func cycle_weapon() -> void:
	if equipment:
		equipment.cycle_slot(_ready_done)

func select_weapon(wid: String) -> void:
	if equipment == null:
		return
	if wid == "blade":
		if not equipment.select_by_id(&"silver_blade", _ready_done):
			equipment.select_slot(0, _ready_done)
	elif wid == "staff":
		if not equipment.select_by_id(&"qingyan_staff", _ready_done):
			equipment.select_slot(1, _ready_done)
	else:
		var sn := StringName(wid)
		if not equipment.select_by_id(sn, _ready_done):
			equipment.equip_to_slot(equipment.active_idx, sn)

func cycle_item(dir: int = 1) -> void:
	if inventory:
		inventory.cycle_slot(dir)

func request_use_item() -> bool:
	if inventory == null or action in ["drink", "skill", "judgment", "dead", "hurt", "execute"]:
		return false
	var item := inventory.get_selected_item()
	var reason := inventory.can_begin_use(item, hp, MAX_HP)
	if reason != &"":
		inventory.report_rejected(item, reason)
		if reason == &"no_charges":
			skill_feedback.emit("%s已耗尽" % (item.display_name if item else "道具"), Color(0.86, 0.54, 0.42))
		elif reason == &"full_health":
			skill_feedback.emit("气血已满", Color(0.68, 0.86, 0.78))
		return false
	if is_attacking() or action in ["dodge", "slide", "vault"]:
		buffered_drink = 0.24
		action_buffer.press(&"item_use", _sim_clock)
		return false
	buffered_drink = 0.0
	_active_item = item
	_active_item_applied = false
	_drink_healed = false
	action = "drink"
	action_timer = 0.0
	action_dur = item.anim_dur
	_block_min_timer = 0.0
	_demo_pose = ""
	_play_clip("idle", 0.14, false, 0.42)
	return true

func request_skill(slot_key: StringName, lock_target: Vector3 = Vector3.INF, arena_r: float = -1.0) -> bool:
	if skills == null or action in ["dead", "hurt", "execute", "skill", "judgment"]:
		return false
	var sk := skills.get_skill_for_slot(slot_key)
	var reason := skills.check_can_cast(sk, focus_pips(), stamina)
	if reason != &"":
		skills.report_rejected(sk, reason)
		if reason == &"no_focus":
			skill_feedback.emit("%s需 %d 颗禅意豆" % [sk.display_name, sk.focus_pip_cost], Color(0.95, 0.76, 0.38))
		elif reason == &"on_cooldown":
			skill_feedback.emit("%s调息中 %.1fs" % [sk.display_name, skills.get_cooldown(sk.id)], Color(0.76, 0.78, 0.84))
		elif reason == &"no_stamina":
			skill_feedback.emit("精力不足", Color(0.88, 0.56, 0.42))
		return false
	if is_attacking() or action in ["dodge", "slide", "vault", "drink"]:
		_buffered_skill_slot = slot_key
		action_buffer.press(slot_key, _sim_clock)
		return false
	return _execute_skill_data(sk, lock_target, arena_r if arena_r > 0.0 else _last_arena_r)

func _spend_focus_for_skill(sk: SkillData) -> int:
	if sk.consume_all_pips:
		return _consume_focus_pips()
	if sk.focus_pip_cost <= 0:
		return 0
	var take := mini(focus_pips(), sk.focus_pip_cost)
	focus = maxf(0.0, focus - float(take))
	focus_changed.emit(focus)
	return take

func _execute_skill_data(sk: SkillData, lock_target: Vector3, arena_r: float) -> bool:
	if sk.stamina_cost > 0.0 and not _spend_stamina(sk.stamina_cost):
		return false
	var spent := _spend_focus_for_skill(sk)
	_buffered_skill_slot = &""
	_demo_pose = ""
	_block_min_timer = 0.0
	_ward_timer = 0.0
	_ward_skill = null
	if lock_target != Vector3.INF:
		_face_point(lock_target)
	skills.begin_cast(sk, spent)
	if sk.id == &"sword_judgment":
		# Hand off directly to the choreographed 4-beat 「独臂断魂」 (One-Armed Swordsman) Shawscope ultimate
		var extra_p := maxi(0, spent - sk.focus_pip_cost) if sk.consume_all_pips else 0
		var mult := 1.0 + float(extra_p) * sk.extra_pip_dmg_mult
		_clear_limp(false)
		one_arm_ult_active = true
		one_arm_ult_pose = 1
		invuln_timer = maxf(invuln_timer, 2.35)
		skills.end_cast()
		one_arm_ult_started.emit(spent, mult)
		return true
	if sk.status_to_apply != null and statuses != null:
		statuses.apply_status(sk.status_to_apply)
	if _sfx and sk.start_sfx_key != &"":
		_sfx.play(String(sk.start_sfx_key), sk.start_sfx_db, 0.03, sk.start_sfx_pitch)
	if _vfx:
		if sk.start_dust_scale > 0.01:
			_vfx.spawn_dust_ring(global_position, sk.start_dust_scale)
		_vfx.spawn_sparks(global_position + Vector3(0.0, 1.25, 0.0), Vector3.UP, sk.spark_color, 0.62)

	match sk.archetype:
		SkillData.SkillArchetype.GHOSTSTEP_FLANK:
			var dist := Vector2(lock_target.x - global_position.x, lock_target.z - global_position.z).length() if lock_target != Vector3.INF else 999.0
			if lock_target != Vector3.INF and dist <= 10.5:
				var to_h := Vector3(global_position.x - lock_target.x, 0.0, global_position.z - lock_target.z)
				var base_dir := to_h.normalized() if to_h.length_squared() > 0.002 else -Vector3(sin(yaw), 0.0, cos(yaw))
				var sgn := 1.0 if randf() >= 0.5 else -1.0
				var flank := base_dir.rotated(Vector3.UP, sgn * 2.05).normalized()
				var dest := lock_target + flank * 2.75
				var d2 := Vector2(dest.x, dest.z)
				if d2.length() > arena_r - 0.85:
					d2 = d2.normalized() * (arena_r - 0.85)
				_ghost_active = true
				_clear_limp(true)
				_ghost_t = 0.0
				_ghost_dur = maxf(0.14, sk.duration)
				_ghost_start = global_position
				_ghost_end = Vector3(d2.x, 0.0, d2.y)
				_ghost_look = lock_target
			else:
				var fwd_g := Vector3(sin(yaw), 0.0, cos(yaw))
				var dest_f := global_position + fwd_g * sk.lunge_speed
				var df2 := Vector2(dest_f.x, dest_f.z)
				if df2.length() > arena_r - 0.85:
					df2 = df2.normalized() * (arena_r - 0.85)
				_ghost_active = true
				_clear_limp(true)
				_ghost_t = 0.0
				_ghost_dur = maxf(0.14, sk.duration)
				_ghost_start = global_position
				_ghost_end = Vector3(df2.x, 0.0, df2.y)
				_ghost_look = _ghost_end + fwd_g * 4.0
			dodge_iframes = maxf(dodge_iframes, sk.invuln_dur)
			invuln_timer = maxf(invuln_timer, sk.invuln_dur * 0.85)
			counter_window = maxf(counter_window, 1.45)
			_parry_spam_level = 0
			_play_clip(String(sk.clip_key), 0.06, true, 2.0)
			if _vfx:
				_vfx.spawn_refract_wave(global_position + Vector3(0.0, 1.15, 0.0), 4.4, 0.028, 0.22, sk.accent_color, Basis.IDENTITY)
			skills.end_cast()
			return true

		SkillData.SkillArchetype.PARRY_WARD:
			action = "block"
			block_elapsed = 0.0
			_block_min_timer = sk.ward_window
			_ward_timer = sk.ward_window
			_ward_skill = sk
			_parry_spam_level = 0
			_parry_spam_reset = 0.0
			_play_clip("block", sk.clip_blend, true, 1.0)
			if _vfx:
				_vfx.spawn_refract_wave(global_position + Vector3(0.0, 1.28, 0.0), 3.8, 0.022, 0.24, sk.accent_color, Basis.IDENTITY)
			skills.end_cast()
			return true

		_:
			action = "skill"
			action_timer = 0.0
			action_dur = sk.duration
			invuln_timer = maxf(invuln_timer, sk.invuln_dur)
			vel = Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(lock_target, sk.lunge_speed)
			var use_clip := String(sk.clip_key) if _clip_map.has(String(sk.clip_key)) else String(sk.fallback_clip_key)
			_play_clip(use_clip, sk.clip_blend, true, sk.clip_speed, _clip_active_start(use_clip))
			return true

func _on_skill_hit_requested(sk: SkillData, ev: SkillHitEvent, spent_pips: int) -> void:
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var center := global_position + fwd * ev.forward_offset
	var extra_pips := maxi(0, spent_pips - sk.focus_pip_cost) if sk.consume_all_pips else 0
	var pip_mult := 1.0 + float(extra_pips) * sk.extra_pip_dmg_mult
	var dmg_mult := statuses.get_dmg_mult() if statuses != null else 1.0
	var pos_mult := statuses.get_posture_mult() if statuses != null else 1.0
	if _sfx:
		if ev.extra_slam_sfx:
			_sfx.play("boss_slam", 1.8, 0.02, 1.06)
		if ev.sfx_key != &"":
			_sfx.play(String(ev.sfx_key), ev.sfx_volume_db, 0.03, ev.sfx_pitch)
	if _vfx:
		var edge := sk.edge_color
		var body := sk.body_color
		var tint := statuses.get_weapon_tint() if statuses != null else []
		if tint.size() == 2:
			edge = edge.lerp(tint[0], 0.55)
			body = body.lerp(tint[1], 0.55)
		_vfx.spawn_hero_slash_arc(
			global_position + fwd * ev.arc_forward + Vector3(0.0, ev.arc_height, 0.0),
			yaw, ev.arc_pitch_deg, ev.arc_roll_deg, ev.arc_dir_sign,
			ev.arc_scale, ev.arc_duration, edge, body, ev.arc_intensity
		)
		_vfx.spawn_sparks(center + Vector3(0.0, 1.25, 0.0), fwd + Vector3.UP * 0.35, sk.spark_color, 0.55)
		if ev.spawn_fracture:
			_vfx.spawn_floor_fracture(center, ev.fracture_length, ev.fracture_width, yaw, not (_active_weapon and _active_weapon.is_staff_like()))
		if ev.spawn_gouge:
			_vfx.spawn_floor_gouge(center, ev.gouge_length, yaw + 0.22, 0.92)
		if ev.spawn_dust_ring > 0.01:
			_vfx.spawn_dust_ring(center, ev.spawn_dust_ring)
		if ev.spawn_refract:
			_vfx.spawn_refract_wave(center + Vector3(0.0, 0.72, 0.0), ev.refract_radius, 0.034, 0.26, sk.accent_color, Basis.IDENTITY)
	var break_focus := maxi(spent_pips, 2) if ev.breaks_ground_armor else 0
	if sk.id == &"staff_subdue":
		skill_impact_fx.emit(2, 0.68, sk.accent_color)
	elif sk.id == &"thunder_snap":
		skill_impact_fx.emit(2, 0.36, sk.accent_color)
	strike_triggered.emit(
		String(ev.strike_kind), weapon_id, ev.combo_step_tag, center, ev.radius,
		roundf(ev.base_dmg * pip_mult * dmg_mult),
		roundf(ev.base_posture * pip_mult * pos_mult),
		sk.spark_color, break_focus
	)

func _try_consume_buffered_skill(lock_target: Vector3, arena_r: float) -> bool:
	if _buffered_skill_slot == &"" or not action_buffer.consume(_buffered_skill_slot, _sim_clock):
		return false
	var skey := _buffered_skill_slot
	_buffered_skill_slot = &""
	var sk := skills.get_skill_for_slot(skey) if skills else null
	if sk != null and skills.check_can_cast(sk, focus_pips(), stamina) == &"":
		return _execute_skill_data(sk, lock_target, arena_r)
	return false

func trigger_ghoststep(boss_pos: Vector3, arena_r: float) -> void:
	# Phantom Blade Zero "鬼步": brisk arc slide onto Boss's flank/rear opening right off a perfect dodge or blue-glint parry
	var to_h := Vector3(global_position.x - boss_pos.x, 0.0, global_position.z - boss_pos.z)
	var dist := to_h.length()
	if dist > 6.2 or dist < 0.05:
		return
	var base_dir := to_h / dist
	var side_ref := Vector3(-base_dir.z, 0.0, base_dir.x)
	var sgn := 1.0 if dodge_dir.dot(side_ref) >= 0.0 else -1.0
	var flank_dir := base_dir.rotated(Vector3.UP, sgn * 1.92).normalized()
	var dest := Vector3(boss_pos.x, 0.0, boss_pos.z) + flank_dir * (BossController.BODY_RADIUS + 1.55)
	var d2 := Vector2(dest.x, dest.z)
	if d2.length() > arena_r - 0.85:
		d2 = d2.normalized() * (arena_r - 0.85)
		dest = Vector3(d2.x, 0.0, d2.y)
	_ghost_active = true
	_clear_limp(true)
	_ghost_t = 0.0
	_ghost_dur = 0.15
	_ghost_start = global_position
	_ghost_end = dest
	_ghost_look = boss_pos
	dodge_iframes = maxf(dodge_iframes, 0.24)
	invuln_timer = maxf(invuln_timer, 0.22)
	_parry_spam_level = 0
	if _clip_map.has("slide_fwd"):
		_slide_dir_flip = sgn < 0.0
		_play_clip("slide_fwd_m" if _slide_dir_flip else "slide_fwd", 0.05, true, 1.95)
		if _vfx:
			_vfx.spawn_dust_ring(global_position, 0.58)

func is_attacking() -> bool:
	return action in ["combo_1", "combo_2", "combo_3", "counter", "slam", "flourish", "judgment", "skill", "execute"]

func _current_parry_window() -> float:
	# Generous crisp base window; rapid panic-tapping without deflecting narrows it like Phantom Blade Zero
	match _parry_spam_level:
		0: return 0.34
		1: return 0.24
		2: return 0.15
	return 0.08

func is_perfect_guarding() -> bool:
	return action == "block" and (_ward_timer > 0.0 or block_elapsed <= _current_parry_window() or _parry_chain_timer > 0.0)

func _enter_limp() -> void:
	if is_limping or hp <= 0.0:
		return
	is_limping = true
	_is_sprinting = false
	_loco_switch_cd = 0.0
	skill_feedback.emit("负伤瘸步 · 翻滚稳姿", Color(0.92, 0.46, 0.36))

func _clear_limp(show_cue := true) -> void:
	if not is_limping:
		return
	is_limping = false
	_loco_switch_cd = 0.0
	if show_cue:
		skill_feedback.emit("稳住身形", Color(0.76, 0.90, 0.78))

func _spend_stamina(cost: float, delay := 0.48) -> bool:
	if stamina < cost * 0.42:
		return false
	stamina = maxf(0.0, stamina - cost)
	stamina_delay = delay
	return true

func can_execute(boss_pos: Vector3, boss_stunned: bool, boss_radius: float) -> bool:
	if not boss_stunned or action == "dodge":
		return false
	return Vector2(boss_pos.x - global_position.x, boss_pos.z - global_position.z).length() <= boss_radius + 2.15

func _smart_lunge(boss_pos: Vector3, base_spd: float) -> float:
	if boss_pos == Vector3.INF:
		return base_spd
	var d := Vector2(boss_pos.x - global_position.x, boss_pos.z - global_position.z).length()
	var stop_d := HERO_RADIUS + BossController.BODY_RADIUS + 0.12
	if d <= stop_d:
		return 0.0
	return base_spd * clampf((d - stop_d) / 1.95, 0.18, 1.0)

func request_light_attack(boss_pos: Vector3, boss_stunned: bool, boss_radius: float) -> bool:
	if can_execute(boss_pos, boss_stunned, boss_radius) and not is_attacking():
		return true
	if action == "vault" and action_timer >= 0.10:
		_start_vault_plunge(boss_pos)
		return false
	if action == "slide" and action_timer >= 0.14:
		_slide_strike_window = 0.25
		action = "idle"
		_run_combo(boss_pos)
		return false
	if counter_window > 0.0 and not is_attacking() and action != "hurt":
		counter_window = 0.0
		_block_min_timer = 0.0
		buffered_atk = 0.0
		buffered_heavy = 0.0
		_face_point(boss_pos)
		vel = Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(boss_pos, 11.4)
		action = "counter"
		action_timer = 0.0
		var w_c := _active_weapon
		action_dur = (w_c.counter_dur if w_c != null else 0.28) * (1.70 if _is_silverblade else 1.0)
		var c_spd := _full_arc_speed("counter", action_dur, w_c.counter_speed if w_c != null else 0.41)
		_pace_sm = c_spd
		hit_fired = false
		_slash_fx_fired = false
		_sfx.play("parry_perfect", -4.0, 0.05)
		_sfx.play("swing_blade", 0.5, 0.05)
		_play_clip("counter", 0.075, true, c_spd, _clip_active_start("counter"))
		return false
	if is_attacking() or action in ["dodge", "slide", "vault", "drink", "hurt"]:
		buffered_atk = 0.28
		return false
	_run_combo(boss_pos)
	return false

func request_heavy_press(boss_pos: Vector3) -> void:
	if action == "vault" and action_timer >= 0.10:
		_start_vault_plunge(boss_pos)
		return
	if action in ["dodge", "slide", "vault", "drink", "hurt"] or is_attacking():
		buffered_heavy = 0.30
		return
	buffered_heavy = 0.0
	_block_min_timer = 0.0
	begin_charge(boss_pos)

func request_heavy_release(boss_pos: Vector3) -> void:
	if action == "charge":
		release_heavy(boss_pos)

func apply_clang_recoil(push_dir: Vector3) -> void:
	# Tactile bounce when slashing Boss's invulnerable armor; stays cancelable into block/dodge for reactive play
	recoil_timer = 0.13
	recoil_strength = 0.64
	recoil_dir = push_dir.rotated(Vector3.UP, -yaw)
	vel = push_dir * 2.6
	stamina_delay = maxf(stamina_delay, 0.34)

func begin_cinematic_action(act: String, dur: float) -> void:
	action = act
	action_timer = 0.0
	action_dur = dur
	hit_fired = true
	_slash_fx_fired = true
	_poise_w = 0.0
	_upright_walk_w = 0.0
	_block_poise_w = 0.0
	_vis_yaw_off = 0.0
	_lean_pitch = 0.0
	_lean_roll = 0.0
	if model_slot:
		model_slot.rotation = Vector3.ZERO

func get_blade_hit_point(frac := 0.60) -> Vector3:
	var rh := _bi("r_hand")
	if _skel != null and _weapon_holder != null and _trail_base != null and _trail_tip != null and rh >= 0:
		_skel.force_update_all_bone_transforms()
		var rh_xf := _skel.global_transform * _skel.get_bone_global_pose(rh) * _weapon_holder.transform
		return rh_xf * _trail_base.position.lerp(_trail_tip.position, clampf(frac, 0.0, 1.0))
	return global_position + Vector3(sin(yaw), 0.0, cos(yaw)) * 1.15 + Vector3(0.0, suspension_y + 1.28, 0.0)

func force_pose(clip_key: String, speed := 1.0, blend := 0.06, restart := true, use_active_start := true) -> void:
	_play_clip(clip_key, blend, restart, speed, _clip_active_start(clip_key) if use_active_start else 0.0)

func request_vault(move_vec: Vector3) -> bool:
	# Acrobatic vault leap (Jump_Over_Obstacle_2) — clears low sweeps/tornado lanes & cancels mid-air into plunge slam
	if _vault_cd > 0.0 or action in ["vault", "dodge", "slide", "judgment", "dead"]:
		return false
	if is_attacking() and action_timer < action_dur * 0.56:
		return false
	if action == "hurt" and action_timer < 0.22:
		return false
	if not _spend_stamina(18.0):
		return false
	buffered_dodge = 0.0
	_block_min_timer = 0.0
	_demo_pose = ""
	if move_vec.length_squared() > 0.01:
		dodge_dir = move_vec.normalized()
		_snap_yaw(atan2(dodge_dir.x, dodge_dir.z))
	else:
		dodge_dir = Vector3(sin(yaw), 0.0, cos(yaw))
	action = "vault"
	action_timer = 0.0
	action_dur = 0.54
	dodge_iframes = 0.40
	_vault_cd = 0.68
	_parry_spam_level = 0
	_sfx.play("dodge", -0.8, 0.06, 1.24)
	_vfx.spawn_dust_ring(global_position, 0.52)
	_play_clip("vault_leap" if _clip_map.has("vault_leap") else "dodge", 0.13, true, 1.38)
	dodged.emit(false)
	return true

func _start_vault_plunge(boss_pos: Vector3) -> void:
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	_active_plunge = true
	_pending_focus_spent = _consume_focus_pips() if focus_pips() >= 1 else 0
	action = "slam"
	action_timer = 0.0
	action_dur = 0.58 if _is_silverblade else 0.34
	var p_spd := _full_arc_speed("slam", action_dur, 0.42)
	_pace_sm = p_spd
	hit_fired = false
	_slash_fx_fired = false
	buffered_atk = 0.0
	buffered_heavy = 0.0
	vel = vel * 0.35 + Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(boss_pos, 10.6)
	_sfx.play("swing_heavy", 1.4, 0.04, 1.14)
	_play_clip("slam", 0.085, true, p_spd, _clip_active_start("slam"))

func set_decapitated(val: bool) -> void:
	_decapitated = val
	if _skel == null:
		return
	var hd := _bi("head")
	if hd >= 0:
		_skel.set_bone_pose_scale(hd, Vector3(0.002, 0.002, 0.002) if val else Vector3.ONE)
	var b19 := _skel.find_bone("Bone_019")
	if b19 >= 0:
		_skel.set_bone_pose_scale(b19, Vector3(0.002, 0.002, 0.002) if val else Vector3.ONE)
	var top := WeaponFactory.find_bone_idx(_skel, "headtop")
	if top >= 0:
		_skel.set_bone_pose_scale(top, Vector3(0.002, 0.002, 0.002) if val else Vector3.ONE)

func get_neck_world_pos() -> Vector3:
	if _skel != null:
		var nk := _bi("neck")
		if nk >= 0:
			return _skel.global_transform * _skel.get_bone_global_pose(nk).origin
	return global_position + Vector3(0.0, suspension_y + 1.56, 0.0)

func _cache_pose_bones() -> void:
	_pb.clear()
	if _skel == null:
		return
	for p in [
		["hips", "hips"],
		["spine", "spine"], ["spine1", "spine1"], ["spine2", "spine2"],
		["neck", "neck"], ["head", "head"],
		["l_sh", "leftshoulder"], ["r_sh", "rightshoulder"],
		["l_upleg", "leftupleg"], ["l_leg", "leftleg"], ["l_foot", "leftfoot"],
		["r_upleg", "rightupleg"], ["r_leg", "rightleg"], ["r_foot", "rightfoot"],
		["l_arm", "leftarm"], ["l_fore", "leftforearm"], ["l_hand", "lefthand"],
		["r_arm", "rightarm"], ["r_fore", "rightforearm"], ["r_hand", "righthand"],
	]:
		_pb[String(p[0])] = WeaponFactory.find_bone_idx(_skel, String(p[1]))
	var hi := _bi("hips")
	if hi >= 0:
		_hips_rest_pos = _skel.get_bone_rest(hi).origin
		_hips_rest_saved = true

func is_decapitated() -> bool:
	return _decapitated

func play_death(hit_dir: Vector3 = Vector3.INF) -> void:
	if is_dead:
		return
	is_dead = true
	action = "dead"
	action_timer = 0.0
	_death_t = 0.0
	_death_step = 0
	_demo_pose = ""
	_ghost_active = false
	is_limping = false
	_limp_w = 0.0
	one_arm_ult_active = false
	one_arm_ult_pose = 0
	_one_arm_w = 0.0
	block_held = false
	left_down = false
	recoil_timer = 0.0
	buffered_atk = 0.0
	buffered_heavy = 0.0
	buffered_dodge = 0.0
	buffered_block = 0.0
	buffered_drink = 0.0
	if _weapon_trail:
		_weapon_trail.emitting = false
	var hd := Vector3(hit_dir.x, 0.0, hit_dir.z) if hit_dir != Vector3.INF else Vector3(last_hit_dir.x, 0.0, last_hit_dir.z)
	if hd.length_squared() < 0.001:
		hd = -Vector3(sin(yaw), 0.0, cos(yaw))
	else:
		hd = hd.normalized()
	var local_h := hd.rotated(Vector3.UP, -yaw)
	_death_side = 1.0 if local_h.x >= 0.0 else -1.0
	vel = hd * (2.6 if _is_silverblade else 3.6)
	if _is_silverblade and _clip_map.has("death_mocap"):
		_play_clip("death_mocap", 0.14, true, 1.22)
	else:
		_play_clip("idle", 0.16, false, 0.004)

func tick_death(dt: float, arena_r: float) -> void:
	if not is_dead or _decapitated:
		return
	_death_t += dt
	# Quick stumble slide halting cleanly once both knees strike the flagstones
	var brake := 7.6 if _death_t < 0.52 else 18.5
	vel *= exp(-brake * dt)
	if vel.length_squared() < 0.0016:
		vel = Vector3.ZERO
	global_position += vel * dt
	var r2 := Vector2(global_position.x, global_position.z)
	if r2.length() > arena_r - 0.85:
		r2 = r2.normalized() * (arena_r - 0.85)
		global_position.x = r2.x
		global_position.z = r2.y
	global_position.y = 0.0
	rotation.y = yaw
	hit_flash = maxf(0.0, hit_flash - dt * 8.5)
	if _flash_mat:
		_flash_mat.albedo_color = Color(0.85, 0.18, 0.14, hit_flash * 0.22) if hit_flash > 0.04 else Color(0, 0, 0, 0)
	var knee_t := 0.34 if (_is_silverblade and _clip_map.has("death_mocap")) else 0.52
	var fall_t := 0.76 if (_is_silverblade and _clip_map.has("death_mocap")) else 1.04
	if _death_step == 0 and _death_t >= knee_t:
		_death_step = 1
		if _sfx:
			_sfx.play("boss_step", -9.2, 0.08, 1.32)
		if _vfx:
			_vfx.spawn_dust_ring(global_position, 0.42)
	elif _death_step == 1 and _death_t >= fall_t:
		_death_step = 2
		if _sfx:
			_sfx.play("boss_step", -5.0, 0.06, 0.90)
			_sfx.play("parry_guard", -9.0, 0.12, 0.78)
		if _vfx:
			var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
			var left_v := Vector3(-fwd.z, 0.0, fwd.x)
			var drop_pt := global_position + fwd * 0.46 + left_v * (_death_side * 0.24)
			_vfx.spawn_dust_ring(drop_pt, 0.76)
			_vfx.spawn_blood_decal(drop_pt, yaw + _death_side * 0.35, 0.92)

func _flatten_hero_weapon(flat_w: float) -> void:
	if _weapon_holder == null:
		return
	_weapon_holder.position = _weapon_base_pos
	_weapon_holder.basis = _weapon_base_basis
	if flat_w <= 0.005:
		return
	var gb_raw := _weapon_holder.global_transform.basis
	var w_sc := Vector3(gb_raw.x.length(), gb_raw.y.length(), gb_raw.z.length())
	var gb := gb_raw.orthonormalized()
	var shaft := gb.y
	var horiz := Vector3(shaft.x, 0.0, shaft.z)
	horiz = horiz.normalized() if horiz.length_squared() >= 0.001 else Vector3(sin(yaw), 0.0, cos(yaw))
	var align_flat := Quaternion(shaft, horiz)
	var target_b := (Basis(Quaternion.IDENTITY.slerp(align_flat, flat_w)) * gb).orthonormalized()
	_weapon_holder.global_transform.basis = target_b.scaled_local(w_sc)

func _apply_death_pose() -> void:
	if _is_silverblade and _clip_map.has("death_mocap"):
		# Native full-body Silverblade mocap death collapse (1.16-2.94s trimmed), safely ground-clamped with flattened weapon
		_apply_hero_fist_curl()
		var t_clip := clampf(_death_t * 1.22, 0.0, 1.77)
		if _anim:
			var an: String = _clip_map["death_mocap"]
			if _anim.current_animation != an:
				_anim.play(an, 0.10, 0.0)
			else:
				_anim.speed_scale = 0.0
			_anim.seek(t_clip, true)
		model_slot.rotation = Vector3.ZERO
		model_slot.position = Vector3.ZERO
		_skel.force_update_all_bone_transforms()
		var min_y := 99.0
		for k_nm in ["hips", "spine2", "head", "l_leg", "r_leg", "l_foot", "r_foot"]:
			var bi_c := _bi(String(k_nm))
			if bi_c >= 0:
				min_y = minf(min_y, (_skel.global_transform * _skel.get_bone_global_pose(bi_c).origin).y)
		var fall_u := smoothstep(0.45, 0.92, _death_t)
		var clearance := lerpf(0.06, 0.085, fall_u)
		if min_y < clearance and min_y < 90.0:
			model_slot.position.y += (clearance - min_y)
		_flatten_hero_weapon(fall_u)
		if _rim_light:
			_rim_light.light_energy = lerpf(1.25, 0.25, smoothstep(0.10, 0.65, _death_t))
		return
	# Fallback 4-beat procedural martial collapse (for rigs without death_mocap)
	var t := _death_t
	var s := _death_side
	var w_in := smoothstep(0.0, 0.12, t)
	var u_stag := sin(clampf(t / 0.32, 0.0, 1.0) * PI)
	var u_kneel_raw := clampf((t - 0.12) / 0.44, 0.0, 1.0)
	var u_kneel := pow(u_kneel_raw * u_kneel_raw * (3.0 - 2.0 * u_kneel_raw), 1.35)
	var u_fall_raw := clampf((t - 0.66) / 0.40, 0.0, 1.0)
	var u_fall := pow(u_fall_raw, 2.15)
	var u_settle := clampf((t - 1.06) / 0.32, 0.0, 1.0)
	var bounce := sin(u_settle * PI) * (1.0 - u_settle)

	var hi := _bi("hips")
	var sp := _bi("spine"); var sp1 := _bi("spine1"); var sp2 := _bi("spine2")
	var nk := _bi("neck"); var hd := _bi("head")
	var lu := _bi("l_upleg"); var ll := _bi("l_leg"); var lf := _bi("l_foot")
	var ru := _bi("r_upleg"); var rl := _bi("r_leg"); var rf := _bi("r_foot")
	var la := _bi("l_arm"); var lfa := _bi("l_fore"); var lh := _bi("l_hand")
	var ra := _bi("r_arm"); var rfa := _bi("r_fore"); var rh := _bi("r_hand")

	# Legs fold onto both knees, then slightly uncoil unevenly as the body topples flat
	var leg_w := clampf(u_kneel * 1.05, 0.0, 1.0)
	if leg_w > 0.005:
		var lead_l := s > 0.0
		var l_thigh := Vector3(0.22, -0.46, 0.86).lerp(Vector3(0.26, -0.82, 0.50) if lead_l else Vector3(0.10, -0.98, 0.16), u_fall)
		var l_shin := Vector3(0.14, -0.26, -0.95).lerp(Vector3(0.20, -0.76, -0.62) if lead_l else Vector3(0.08, -0.98, -0.18), u_fall)
		var r_thigh := Vector3(-0.22, -0.48, 0.85).lerp(Vector3(-0.10, -0.98, 0.16) if lead_l else Vector3(-0.26, -0.82, 0.50), u_fall)
		var r_shin := Vector3(-0.14, -0.26, -0.95).lerp(Vector3(-0.08, -0.98, -0.18) if lead_l else Vector3(-0.20, -0.76, -0.62), u_fall)
		PoseComposer.aim_bone_dir(_skel, lu, ll, l_thigh, leg_w)
		PoseComposer.aim_bone_dir(_skel, ll, lf, l_shin, leg_w)
		PoseComposer.aim_bone_dir(_skel, ru, rl, r_thigh, leg_w)
		PoseComposer.aim_bone_dir(_skel, rl, rf, r_shin, leg_w)

	# Spine arches back from slash, bows heavily on knees, then loosens flat with slight twist
	var tremble := sin(t * 28.0) * 1.6 * clampf((t - 0.50) / 0.08, 0.0, 1.0) * (1.0 - clampf((t - 0.64) / 0.08, 0.0, 1.0))
	var sp_p := -16.0 * u_stag + lerpf(24.0, 6.0, u_fall) * u_kneel - bounce * 5.0
	var sp2_p := -18.0 * u_stag + lerpf(26.0, 4.0, u_fall) * u_kneel - bounce * 4.0
	var sp_y := s * (16.0 * u_stag + lerpf(6.0, 18.0, u_fall) * u_kneel) + tremble
	var hd_p := -24.0 * u_stag + lerpf(32.0, -8.0, u_fall) * u_kneel
	var hd_y := s * (-14.0 * u_stag - 34.0 * u_fall)
	var hd_r := s * (10.0 * u_kneel + 22.0 * u_fall + bounce * 6.0)
	PoseComposer.rotate_bone_model(_skel, sp, Vector3(sp_p, sp_y * 0.55, s * 5.0 * u_kneel), w_in)
	PoseComposer.rotate_bone_model(_skel, sp1, Vector3(sp_p * 0.35, sp_y * 0.25, 0.0), w_in)
	PoseComposer.rotate_bone_model(_skel, sp2, Vector3(sp2_p, sp_y * 0.45, s * 6.0 * u_kneel), w_in)
	PoseComposer.rotate_bone_model(_skel, nk, Vector3(hd_p * 0.42, hd_y * 0.42, hd_r * 0.35), w_in)
	PoseComposer.rotate_bone_model(_skel, hd, Vector3(hd_p * 0.58, hd_y * 0.58, hd_r * 0.65), w_in)

	# Left arm throws wide on stagger, reaches blindly toward floor while kneeling, then splays limp
	var lu_dir := Vector3(0.76, -0.34, 0.42).lerp(Vector3(0.46, -0.78, 0.42), u_kneel).lerp(Vector3(0.74, -0.18, 0.64), u_fall)
	var lf_dir := Vector3(0.68, 0.14, 0.72).lerp(Vector3(0.24, -0.92, 0.30), u_kneel).lerp(Vector3(0.42, -0.10, 0.90), u_fall)
	# Right weapon arm drops loose to the side and spills forward onto the flagstones
	var ru_dir := Vector3(-0.78, -0.46, 0.18).lerp(Vector3(-0.56, -0.80, 0.18), u_kneel).lerp(Vector3(-0.84, -0.32, 0.44), u_fall)
	var rf_dir := Vector3(-0.72, -0.58, 0.36).lerp(Vector3(-0.46, -0.82, 0.34), u_kneel).lerp(Vector3(-0.62, -0.26, 0.74), u_fall)
	PoseComposer.aim_arm(_skel, la, lfa, lh, lu_dir, lf_dir, w_in)
	PoseComposer.aim_arm(_skel, ra, rfa, rh, ru_dir, rf_dir, w_in, 18.0 * u_fall, -24.0 * u_fall)

	# Forward-side whole-body collapse onto shoulder/flank, ground-clamping across feet + knees + torso + head so shins never sink during stagger and body lies flat at rest
	var pitch_rad := deg_to_rad(lerpf(0.0, 88.0, u_fall) - bounce * 3.8)
	var roll_rad := deg_to_rad(-s * (lerpf(0.0, 62.0, u_fall) + bounce * 2.2))
	var yaw_off := deg_to_rad(s * 16.0 * u_fall)
	model_slot.rotation = Vector3(pitch_rad, yaw_off, roll_rad)
	model_slot.position = Vector3(s * 0.14 * u_fall, 0.0, 0.20 * u_fall)
	_skel.force_update_all_bone_transforms()
	var min_y := 99.0
	for bi_c in [hi, sp2, hd, ll, rl, lf, rf]:
		if bi_c >= 0:
			var wy := (_skel.global_transform * _skel.get_bone_global_pose(bi_c).origin).y
			min_y = minf(min_y, wy)
	var clearance := lerpf(0.075, 0.088, u_fall)
	if min_y < 90.0:
		model_slot.position.y += (clearance - min_y)
	# Relax weapon shaft onto the horizontal stone plane as the body hits the ground so staff/blade never stabs vertically into the floor
	_flatten_hero_weapon(smoothstep(0.45, 0.98, u_fall))
	if _rim_light:
		_rim_light.light_energy = lerpf(1.25, 0.25, u_kneel)

func _bi(key: String) -> int:
	return int(_pb.get(key, -1))

func request_showcase_pose(pose_id: String, lock_target := Vector3.INF) -> void:
	if is_attacking() or action in ["dodge", "block", "charge"]:
		return
	if _demo_pose == pose_id and pose_id != "chiburi":
		_demo_pose = ""
		return
	if lock_target != Vector3.INF:
		_face_point(lock_target)
	_demo_pose = pose_id
	_demo_timer = 0.0
	_chiburi_flicked = false
	vel = Vector3.ZERO
	_play_clip("idle", 0.16, false, 0.35)

func request_flourish(lock_target := Vector3.INF) -> void:
	if skills != null:
		var sig := skills.get_skill_for_slot(&"skill_ult")
		if sig != null and skills.check_can_cast(sig, focus_pips(), stamina) == &"":
			request_skill(&"skill_ult", lock_target, _last_arena_r)
			return
		elif sig != null and focus_pips() < sig.focus_pip_cost and is_attacking():
			skills.report_rejected(sig, &"no_focus")
			return
	if is_attacking() or action in ["dodge", "slide", "vault", "hurt", "dead"]:
		return
	if skills != null:
		var sig_fb := skills.get_skill_for_slot(&"skill_ult")
		if sig_fb != null and focus_pips() < sig_fb.focus_pip_cost:
			skill_feedback.emit("%s需 %d 颗禅意豆" % [sig_fb.display_name, sig_fb.focus_pip_cost], Color(0.95, 0.72, 0.38))
	_demo_pose = ""
	_block_min_timer = 0.0
	_pending_focus_spent = _consume_focus_pips()
	if lock_target != Vector3.INF:
		_face_point(lock_target)
	vel = vel * 0.35 + Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(lock_target, 9.2 + float(_pending_focus_spent) * 1.4)
	action = "flourish"
	action_timer = 0.0
	action_dur = 0.72
	hit_fired = false
	_slash_fx_fired = false
	_sfx.play("swing_heavy" if _pending_focus_spent >= 1 else (String(_active_weapon.swing_sfx_key) if _active_weapon else "swing_blade"), 1.0, 0.04)
	_play_clip("flourish", 0.13, true, 1.14)

func _swing_curve(u: float, t_peak_wind: float, t_hit: float) -> float:
	# Crisp martial arts envelope: taut coil -> razor whip-crack cut -> dead-stop anchored finish (no wavy rebound)
	if u < t_peak_wind:
		var w := clampf(u / maxf(0.01, t_peak_wind), 0.0, 1.0)
		return -sin(w * PI * 0.5)
	if u < t_hit:
		var s := clampf((u - t_peak_wind) / maxf(0.01, t_hit - t_peak_wind), 0.0, 1.0)
		var snap := 1.0 - pow(1.0 - s, 4.4)
		return lerpf(-1.0, 1.0, snap)
	var r := clampf((u - t_hit) / maxf(0.01, 1.0 - t_hit), 0.0, 1.0)
	return lerpf(1.0, 0.90, r * r)

static func _gauss(u: float, center: float, width: float) -> float:
	var d := (u - center) / maxf(0.01, width)
	return exp(-d * d)

func _hero_pace_mult(act: String, u: float) -> float:
	# Cinematic wuxia C-infinity Gaussian tempo envelope (unit-area ~1.0): taut coil -> explosive whip-crack cut -> anchored zanshin finish
	if act in ["combo_1", "combo_2"]:
		return clampf(0.88 - 0.16 * _gauss(u, 0.12, 0.13) + 0.44 * _gauss(u, 0.42, 0.14) - 0.18 * _gauss(u, 0.85, 0.16), 0.66, 1.32)
	if act == "counter":
		return clampf(0.92 + 0.46 * _gauss(u, 0.36, 0.14) - 0.20 * _gauss(u, 0.84, 0.16), 0.68, 1.38)
	if act == "combo_3":
		return clampf(0.90 - 0.14 * _gauss(u, 0.11, 0.13) + 0.38 * _gauss(u, 0.50, 0.16) - 0.18 * _gauss(u, 0.87, 0.15), 0.68, 1.28)
	if act == "slam":
		return clampf(0.84 - 0.18 * _gauss(u, 0.22, 0.15) + 0.56 * _gauss(u, 0.58, 0.15) - 0.22 * _gauss(u, 0.89, 0.14), 0.62, 1.40)
	if act == "flourish":
		return clampf(0.99 + 0.14 * _gauss(u, 0.46, 0.24), 0.95, 1.14)
	return 1.0

func _pose_key_blend(sp: int, sp2: int, hd: int, la: int, lf: int, lh: int, ra: int, rf: int, rh: int, k0: Array, k1: Array, s01: float, w: float) -> void:
	var t := clampf(s01, 0.0, 1.0)
	PoseComposer.rotate_bone_model(_skel, sp, (k0[0] as Vector3).lerp(k1[0] as Vector3, t), w)
	PoseComposer.rotate_bone_model(_skel, sp2, (k0[1] as Vector3).lerp(k1[1] as Vector3, t), w)
	PoseComposer.rotate_bone_model(_skel, hd, (k0[2] as Vector3).lerp(k1[2] as Vector3, t), w)
	PoseComposer.aim_arm(_skel, ra, rf, rh, (k0[3] as Vector3).lerp(k1[3] as Vector3, t), (k0[4] as Vector3).lerp(k1[4] as Vector3, t), w, lerpf(float(k0[7]), float(k1[7]), t), lerpf(float(k0[8]), float(k1[8]), t))
	PoseComposer.aim_arm(_skel, la, lf, lh, (k0[5] as Vector3).lerp(k1[5] as Vector3, t), (k0[6] as Vector3).lerp(k1[6] as Vector3, t), w)

func _process(delta: float) -> void:
	if _skel == null:
		return
	if _decapitated:
		var hd_cut := _bi("head")
		if hd_cut >= 0:
			_skel.set_bone_pose_scale(hd_cut, Vector3(0.002, 0.002, 0.002))
		return
	if is_dead:
		_apply_death_pose()
		return
	if _is_silverblade:
		var dt_sb := clampf(delta, 0.001, 0.05)
		_apply_silverblade_upright_poise(dt_sb)
		_apply_pose_xfade(dt_sb)
		_apply_hero_fist_curl()
		_apply_left_hand_pose()
		_apply_foot_ground_clamp(dt_sb)
		_parry_kick = maxf(0.0, _parry_kick - dt_sb * 4.6)
		_guard_push = maxf(0.0, _guard_push - dt_sb * 5.8)
		_draw_timer = maxf(0.0, _draw_timer - dt_sb)
		_hip_drop = _foot_ground_y
		return
	if suspension_y > 0.02:
		return
	var dt := clampf(delta, 0.001, 0.05)
	_parry_kick = maxf(0.0, _parry_kick - dt * 4.6)
	_guard_push = maxf(0.0, _guard_push - dt * 5.8)
	_draw_timer = maxf(0.0, _draw_timer - dt)

	var t := float(Time.get_ticks_msec()) * 0.0022
	var br := sin(t)
	var sp := _bi("spine"); var sp1 := _bi("spine1"); var sp2 := _bi("spine2"); var hd := _bi("head")
	var la := _bi("l_arm"); var lf := _bi("l_fore"); var lh := _bi("l_hand")
	var ra := _bi("r_arm"); var rf := _bi("r_fore"); var rh := _bi("r_hand")
	var prog := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
	var is_blade := (weapon_id == "blade")
	var target_drop := 0.0

	if action == "idle":
		var desired := _demo_pose if _demo_pose != "" else ("idle_blade" if is_blade else "idle_staff")
		if desired != _active_pose_id:
			_pose_w = lerpf(_pose_w, 0.25, 0.5)
			_active_pose_id = desired
		var spd_in := 12.0 if desired == "chiburi" else 7.2
		_pose_w = lerpf(_pose_w, 1.0, 1.0 - exp(-spd_in * dt))
		if _demo_pose == "chiburi":
			_demo_timer += dt
			if not _chiburi_flicked and _demo_timer >= 0.26:
				_chiburi_flicked = true
				_sfx.play("swing_blade", -5.5, 0.12)
				var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
				var right := Vector3(-fwd.z, 0.0, fwd.x)
				_vfx.spawn_sparks(global_position + right * 0.72 + fwd * 0.45 + Vector3(0.0, 0.92, 0.0), right - Vector3.UP * 0.5, Color(1.6, 1.45, 1.2, 1.0), 0.18)
			if _demo_timer >= 1.28:
				_demo_pose = ""
		var w := _pose_w
		match _active_pose_id:
			"idle_staff":
				target_drop = -0.04 + br * 0.012
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(3.0, 8.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-3.0 + br * 1.1, 12.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(1.0, -20.0, 0.0), w)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.56, -0.66, 0.48), Vector3(-0.30, -0.02 + br * 0.02, 0.94), w, -8.0, 8.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.28, -0.74, 0.58), Vector3(-0.64, 0.58 + br * 0.02, 0.50), w, 10.0, 15.0)
			"idle_blade":
				target_drop = -0.07 + br * 0.014
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(5.0, -14.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(4.0 + br * 1.1, -18.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-5.0, 32.0, 0.0), w)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.52, -0.72, -0.44), Vector3(-0.38, -0.58, 0.72), w, 14.0, -14.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.42, -0.44, 0.78), Vector3(-0.22, 0.34 + br * 0.02, 0.90), w)
			"salute":
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(4.0, 8.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(4.0 + br * 0.7, 8.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(4.0, -16.0, 0.0), w)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.30, -0.68, 0.66), Vector3(-0.72, 0.64, 0.26), w, 8.0, 18.0)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.54, -0.68, 0.46), Vector3(-0.26, -0.04, 0.96), w, -8.0, 6.0)
			"guard_aim":
				target_drop = -0.10
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(10.0, -16.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(9.0 + br * 0.9, -18.0, 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-14.0, 34.0, 0.0), w)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.44, 0.10, 0.88), Vector3(0.18, 0.16 + br * 0.02, 0.96), w, -18.0, -16.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.48, -0.26, 0.82), Vector3(-0.72, 0.36, 0.58), w)
			"chiburi":
				var flick := smoothstep(0.18, 0.34, _demo_timer)
				var u_dir := Vector3(-0.28, -0.22, 0.92).lerp(Vector3(-0.82, -0.46, 0.28), flick)
				var f_dir := Vector3(0.66, 0.38, 0.64).lerp(Vector3(-0.74, -0.62, -0.18), flick)
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(2.0, lerpf(14.0, -18.0, flick), 0.0), w)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(1.0, lerpf(16.0, -20.0, flick), 0.0), w)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-1.0, lerpf(-28.0, 36.0, flick), 0.0), w)
				PoseComposer.aim_arm(_skel, ra, rf, rh, u_dir, f_dir, w, lerpf(24.0, -26.0, flick), lerpf(-18.0, 28.0, flick))
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.44, -0.68, 0.56), Vector3(-0.32, 0.24, 0.90), w)
		if _draw_timer > 0.0:
			var du := sin((_draw_timer / 0.30) * PI)
			PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-4.0, -18.0, 0.0), du * 0.85)
			PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.76, 0.12, 0.56), Vector3(-0.48, 0.42, 0.72), du * 0.88, -28.0, 22.0)
	else:
		_demo_pose = ""
		_pose_w = lerpf(_pose_w, 0.0, 1.0 - exp(-10.0 * dt))
		var env := sin(clampf(prog, 0.0, 1.0) * PI)
		var act_w := clampf(env * 1.45, 0.0, 0.96)
		match action:
			"march":
				# Martial sweeping weapon carry while moving/sprinting (trailing Khakkhara / swept-back ready Dao)
				var sp_f := 1.0 if _is_sprinting else 0.45
				var bob := sin(t * (3.6 if _is_sprinting else 2.4)) * 0.04
				target_drop = -0.09 if _is_sprinting else -0.03
				var mw := 0.78 if _is_sprinting else 0.58
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(lerpf(4.0, 14.0, sp_f), lerpf(-6.0, -12.0, sp_f), 0.0), mw)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(lerpf(2.0, 10.0, sp_f), lerpf(-8.0, -14.0, sp_f), 0.0), mw)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(lerpf(-4.0, -18.0, sp_f), lerpf(12.0, 24.0, sp_f), 0.0), mw)
				if is_blade:
					PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.56, -0.62 + bob, lerpf(-0.34, -0.76, sp_f)), Vector3(-0.36, -0.46, lerpf(0.62, -0.82, sp_f)), mw, 16.0, -18.0)
				else:
					PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.62, -0.48 + bob, lerpf(-0.22, -0.68, sp_f)), Vector3(-0.32, -0.30, lerpf(0.74, -0.72, sp_f)), mw, -10.0, -14.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.46, -0.52 - bob, 0.68), Vector3(-0.42, 0.24, 0.86), mw)
			"combo_1":
				var s := _swing_curve(prog, 0.18, 0.44) * 0.5 + 0.5
				target_drop = -0.14 * sin(prog * PI)
				if is_blade:
					# 斜撩问禅: brisk low-right -> high-left rising diagonal Dao draw-slash
					var k0 := [Vector3(10, -24, -4), Vector3(10, -28, -6), Vector3(-12, 46, 4), Vector3(-0.68, -0.64, -0.34), Vector3(-0.58, -0.68, 0.42), Vector3(0.38, -0.44, 0.80), Vector3(-0.28, 0.26, 0.90), 22.0, -24.0]
					var k1 := [Vector3(-4, 24, 6), Vector3(-6, 30, 8), Vector3(6, -48, -6), Vector3(-0.18, 0.54, 0.80), Vector3(0.74, 0.52, 0.40), Vector3(0.76, -0.34, -0.52), Vector3(0.68, -0.18, -0.68), -32.0, 26.0]
					_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
				else:
					# 横扫千军: wide low horizontal crescent Khakkhara sweep
					var k0 := [Vector3(11, -28, -5), Vector3(10, -32, -5), Vector3(-12, 54, 4), Vector3(-0.78, -0.42, -0.46), Vector3(-0.66, -0.28, 0.68), Vector3(0.34, -0.52, 0.78), Vector3(-0.58, 0.22, 0.76), 14.0, -20.0]
					var k1 := [Vector3(4, 30, 5), Vector3(2, 34, 6), Vector3(-4, -56, -5), Vector3(0.28, -0.14, 0.94), Vector3(0.84, 0.08, 0.52), Vector3(0.80, -0.28, -0.50), Vector3(0.72, 0.06, -0.66), -36.0, 28.0]
					_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
			"combo_2":
				var s := _swing_curve(prog, 0.17, 0.42) * 0.5 + 0.5
				target_drop = -0.16 * sin(prog * PI)
				if is_blade:
					# 回身平抹: sharp reverse left-to-right horizontal Dao cleave
					var k0 := [Vector3(6, 26, 5), Vector3(6, 30, 6), Vector3(-8, -50, -5), Vector3(0.16, 0.14, 0.96), Vector3(0.84, 0.10, 0.50), Vector3(0.64, -0.40, 0.62), Vector3(-0.24, 0.28, 0.92), -34.0, 20.0]
					var k1 := [Vector3(8, -28, -6), Vector3(6, -34, -8), Vector3(-8, 56, 6), Vector3(-0.88, -0.16, -0.40), Vector3(-0.78, -0.22, -0.56), Vector3(0.28, -0.32, 0.90), Vector3(-0.58, 0.44, 0.66), 34.0, -28.0]
					_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
				else:
					# 中平点煞: crisp coiled two-handed lunging bronze-ring staff thrust straight forward
					var k0 := [Vector3(8, -26, -3), Vector3(8, -28, -3), Vector3(-10, 48, 2), Vector3(-0.54, -0.32, -0.78), Vector3(-0.24, 0.02, 0.96), Vector3(0.36, -0.28, 0.88), Vector3(-0.52, 0.18, 0.82), 8.0, -10.0]
					var k1 := [Vector3(14, 20, 4), Vector3(12, 24, 4), Vector3(-18, -40, -3), Vector3(-0.18, 0.08, 0.98), Vector3(0.06, 0.08, 0.99), Vector3(0.68, -0.38, -0.60), Vector3(0.56, -0.16, -0.80), -14.0, 14.0]
					_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
			"combo_3", "slam":
				var is_heavy := (action == "slam")
				var s := _swing_curve(prog, 0.26 if is_heavy else 0.24, 0.52) * 0.5 + 0.5
				# Brief airy rise during overhead coil -> weighty horse-stance crash on vertical split
				target_drop = lerpf(0.08, -0.22 if is_heavy else -0.18, s) * act_w
				var k0 := [Vector3(-12, -16, -2), Vector3(-14, -18, -2), Vector3(14, 30, 0), Vector3(-0.46, 0.86, -0.18), Vector3(0.08, 0.94, -0.30), Vector3(0.44, 0.78, 0.42), Vector3(-0.52, 0.74, 0.38), -18.0, 16.0]
				var k1 := [Vector3(18, 18, 5), Vector3(18, 22, 6), Vector3(-24, -36, -4), Vector3(-0.26, -0.52, 0.80), Vector3(0.18, -0.72, 0.66), Vector3(0.74, -0.36, -0.54), Vector3(0.68, -0.28, -0.66), 28.0, -30.0]
				_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
			"counter":
				var s := _swing_curve(prog, 0.16, 0.48) * 0.5 + 0.5
				target_drop = -0.18 * sin(prog * PI)
				var k0 := [Vector3(10, -30, -4), Vector3(8, -32, -4), Vector3(-12, 56, 3), Vector3(-0.66, -0.24, -0.70), Vector3(-0.30, 0.06, 0.95), Vector3(0.42, -0.20, 0.88), Vector3(-0.52, 0.28, 0.80), 18.0, -18.0]
				var k1 := [Vector3(12, 28, 6), Vector3(10, 32, 6), Vector3(-16, -54, -5), Vector3(-0.08, 0.26, 0.96), Vector3(0.54, 0.28, 0.78), Vector3(0.80, -0.26, -0.52), Vector3(0.74, 0.08, -0.66), -36.0, 30.0]
				_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, act_w)
			"flourish":
				# Dramatic rising-to-crashing martial storm flourish (禅风回刃 / 伏魔旋杖)
				var s := _swing_curve(prog, 0.28, 0.68) * 0.5 + 0.5
				target_drop = -0.18 * sin(prog * PI)
				var k0 := [Vector3(-10, -34, -6), Vector3(-12, -36, -6), Vector3(12, 60, 4), Vector3(-0.84, 0.46, -0.28), Vector3(-0.52, 0.76, 0.36), Vector3(0.56, 0.42, 0.70), Vector3(-0.46, 0.58, 0.66), -26.0, 22.0]
				var k1 := [Vector3(16, 32, 8), Vector3(14, 36, 8), Vector3(-20, -60, -6), Vector3(0.14, -0.44, 0.88), Vector3(0.68, -0.52, 0.50), Vector3(0.82, -0.24, -0.50), Vector3(0.76, 0.14, -0.62), 34.0, -32.0]
				_pose_key_blend(sp, sp2, hd, la, lf, lh, ra, rf, rh, k0, k1, s, clampf(env * 1.3, 0.0, 0.90))
			"charge":
				# Deep coiled isometric draw-back with subtle high-tension muscle tremor
				var vib := sin(t * 28.0) * 1.4
				target_drop = -0.17
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(12.0, -26.0 + vib, -4.0), 0.94)
				PoseComposer.rotate_bone_model(_skel, sp1, Vector3(8.0, -14.0, -2.0), 0.94)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(10.0, -22.0 - vib * 0.5, -4.0), 0.94)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-22.0, 56.0, 4.0), 0.94)
				if is_blade:
					PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.62, -0.50, -0.60), Vector3(-0.44, -0.42, -0.78), 0.95, 24.0, -22.0)
				else:
					PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.72, 0.32, -0.60), Vector3(-0.42, 0.58, -0.68), 0.95, -18.0, 14.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.36, -0.24, 0.90), Vector3(-0.48, 0.36, 0.80), 0.95)
			"block":
				# Unyielding cross-body fortress guard + crisp upward-outward perfect deflect snap ("弹反挑架")
				var pk := _parry_kick * _parry_kick
				var gp := _guard_push * _guard_push
				target_drop = -0.10 - gp * 0.09
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(6.0 - pk * 14.0 + gp * 10.0, -10.0 - pk * 26.0, gp * -5.0), 0.94)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(5.0 - pk * 12.0 + gp * 8.0, -12.0 - pk * 28.0, pk * -8.0), 0.94)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-8.0 + pk * 18.0 - gp * 10.0, 22.0 + pk * 46.0, 0.0), 0.94)
				var ru := Vector3(-0.34, 0.14, 0.92).lerp(Vector3(-0.76, 0.62, 0.18), pk)
				var rf_d := Vector3(0.68, 0.42, 0.58).lerp(Vector3(-0.54, 0.78, 0.30), pk)
				PoseComposer.aim_arm(_skel, ra, rf, rh, ru, rf_d, 0.96, lerpf(-22.0, -48.0, pk), lerpf(24.0, 40.0, pk))
				var lu := Vector3(0.40, -0.06, 0.90).lerp(Vector3(0.76, 0.24, 0.58), pk)
				var lf_d := Vector3(-0.62, 0.52, 0.58).lerp(Vector3(0.34, 0.42, 0.84), pk)
				PoseComposer.aim_arm(_skel, la, lf, lh, lu, lf_d, 0.94)
			"dodge":
				# Low agile ghost-step crouched close to the wet bricks with sleek trailing weapon silhouette
				var dw := clampf(sin(prog * PI) * 1.65, 0.0, 0.94)
				target_drop = -0.24 * sin(prog * PI)
				var roll_s := clampf(-_local_dodge.x * 18.0, -16.0, 16.0)
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(18.0, -16.0, roll_s * 0.6), dw)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(16.0, -18.0, roll_s), dw)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-26.0, 30.0, -roll_s * 0.7), dw)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.68, -0.44, -0.58), Vector3(-0.48, -0.32, -0.82), dw, 22.0, -24.0)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.46, -0.36, 0.80), Vector3(-0.18, 0.22, 0.94), dw)
			"drink":
				# Authentic poised monk gourd-drink raising left hand toward upturned chin while weapon guards right flank
				var lift := sin(clampf(prog, 0.0, 1.0) * PI)
				var hold := clampf(lift * 1.55, 0.0, 1.0)
				target_drop = -0.04 * hold
				PoseComposer.rotate_bone_model(_skel, sp, Vector3(-6.0, 8.0, 0.0), hold)
				PoseComposer.rotate_bone_model(_skel, sp2, Vector3(-8.0, 10.0, -3.0), hold)
				PoseComposer.rotate_bone_model(_skel, hd, Vector3(-20.0, -12.0, 4.0), hold)
				PoseComposer.aim_arm(_skel, la, lf, lh, Vector3(0.28, 0.14, 0.94), Vector3(-0.62, 0.76, -0.14), hold, -22.0, 28.0)
				PoseComposer.aim_arm(_skel, ra, rf, rh, Vector3(-0.56, -0.68, 0.44), Vector3(-0.30, -0.10, 0.94), hold)

	_hip_drop = lerpf(_hip_drop, target_drop, 1.0 - exp(-15.0 * dt))

func set_trail_active(active: bool, core := Color(0.78, 0.74, 0.66), edge := Color(0.12, 0.07, 0.05), opacity := 0.26) -> void:
	if _weapon_trail:
		_weapon_trail.emitting = active
		if active:
			_weapon_trail.set_palette(core, edge, 0.96, opacity)
		else:
			_weapon_trail.clear()

func apply_ult_slam_damage(dmg: float, push_dir: Vector3, cam_basis: Basis) -> String:
	var hit_pt := global_position + Vector3(0.0, 1.25, 0.0)
	if hp - dmg <= 0.0 and nose_intact:
		nose_intact = false
		hp = roundf(MAX_HP * 0.26)
		stamina = MAX_STAMINA
		is_limping = false
		invuln_timer = 1.65
		_sfx.play("parry_perfect", 2.0, 0.02)
		_vfx.flash_impact_light(global_position + Vector3(0.0, 1.5, 0.0), Color(1.0, 0.86, 0.58), 3.6, 0.14)
		_vfx.spawn_dust_ring(global_position, 0.78)
		_vfx.spawn_sparks(global_position + Vector3(0.0, 1.4, 0.0), Vector3.UP, Color(2.8, 2.1, 1.1, 1.0), 0.65)
		miracle_saved.emit()
		return "miracle"
	hp = maxf(0.0, hp - dmg)
	invuln_timer = 1.15
	hit_flash = 1.0
	recoil_timer = 0.28
	recoil_strength = 1.35
	recoil_dir = push_dir.rotated(Vector3.UP, -yaw)
	last_hit_dir = push_dir.normalized() if push_dir.length_squared() > 0.0001 else -Vector3(sin(yaw), 0.0, cos(yaw))
	vel = push_dir * 7.8
	action = "idle"
	_sfx.play("hurt", 1.8, 0.04)
	_vfx.spawn_blood_burst(hit_pt, push_dir, 2, cam_basis, false)
	if hp <= 0.0:
		died.emit()
		return "dead"
	_enter_limp()
	return "hit"

func _start_execution(boss_pos: Vector3, boss_radius: float) -> void:
	_face_point(boss_pos)
	var snap := boss_radius + 1.55
	global_position.x = boss_pos.x - sin(yaw) * snap
	global_position.z = boss_pos.z - cos(yaw) * snap
	vel = Vector3.ZERO
	invuln_timer = 0.95
	action = "counter"
	action_timer = 0.0
	action_dur = 0.50 if _is_silverblade else 0.30
	var cc_spd := _full_arc_speed("counter", action_dur, 0.38)
	_pace_sm = cc_spd
	hit_fired = true
	_play_clip("counter", 0.06, true, cc_spd, _clip_active_start("counter"))

func _run_combo(boss_pos: Vector3) -> void:
	var chaining := is_attacking()
	var w := _active_weapon
	var cost := w.stamina_light if w != null else (7.0 if weapon_id == "staff" else 5.5)
	if chaining:
		cost *= 0.80
	if not _spend_stamina(cost, 0.34):
		return
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	combo_step = (combo_step % 3) + 1 if combo_window > 0.0 else 1
	_active_dodge_strike = _dodge_strike_window > 0.0
	_active_slide_strike = _slide_strike_window > 0.0
	_dodge_strike_window = 0.0
	_slide_strike_window = 0.0
	_active_plunge = false
	_pending_focus_spent = 0
	action = "combo_%d" % combo_step
	action_timer = 0.0
	var raw_cdur: float = w.get_combo_dur(combo_step) if w != null else (0.50 if combo_step == 3 else 0.30)
	var dur_scale := (1.48 if combo_step == 3 else 1.88) if _is_silverblade else 1.0
	action_dur = raw_cdur * dur_scale
	hit_fired = false
	_slash_fx_fired = false
	combo_window = action_dur + 0.62
	buffered_atk = 0.0
	buffered_heavy = 0.0
	_block_min_timer = 0.0
	var base_dash := w.combo_lunge_base if w != null else 5.2
	var dash := base_dash * (1.24 if combo_step == 3 else 1.0) * (1.58 if _active_slide_strike else (1.36 if _active_dodge_strike else 1.0))
	var tgt_vel := Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(boss_pos, dash)
	vel = vel.lerp(tgt_vel, 0.56 if chaining else 0.78)
	_sfx.play(String(w.swing_sfx_key) if w != null else "swing_blade", -1.0, 0.08)
	var fb_spd: float = w.get_combo_speed(combo_step) if w != null else (1.19 if combo_step == 3 else (0.53 if combo_step == 2 else 0.52))
	var base_spd := _full_arc_speed(action, action_dur, fb_spd)
	_pace_sm = base_spd
	_play_clip(action, 0.11 if chaining else 0.095, true, base_spd, _clip_active_start(action))

func begin_charge(boss_pos: Vector3) -> void:
	if action == "dodge" or is_attacking() or action == "drink":
		return
	_block_min_timer = 0.0
	action = "charge"
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	_play_clip("charge", 0.12, false, 1.0)

func release_heavy(boss_pos: Vector3) -> void:
	buffered_heavy = 0.0
	_block_min_timer = 0.0
	var w := _active_weapon
	var cost := w.stamina_heavy if w != null else (16.0 if weapon_id == "staff" else 14.0)
	if not _spend_stamina(cost, 0.44):
		action = "idle"
		return
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	_pending_focus_spent = _consume_focus_pips()
	var dash := (w.heavy_lunge_base if w != null else 12.4) + float(_pending_focus_spent) * 1.5
	vel = Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(boss_pos, dash)
	action = "slam"
	action_timer = 0.0
	var focus_rate := 1.0 + float(_pending_focus_spent) * 0.05
	action_dur = ((w.heavy_dur if w != null else 0.36) * (1.92 if _is_silverblade else 1.0)) / focus_rate
	hit_fired = false
	_slash_fx_fired = false
	_sfx.play("swing_heavy", 1.1 if _pending_focus_spent >= 1 else 0.4, 0.04, 1.0 + float(_pending_focus_spent) * 0.06)
	var h_spd := _full_arc_speed("slam", action_dur, (w.heavy_speed if w != null else 0.40) * focus_rate)
	_pace_sm = h_spd
	_play_clip("slam", 0.09, true, h_spd, _clip_active_start("slam"))

func begin_block(boss_pos: Vector3) -> void:
	block_held = true
	if action == "dodge" or (is_attacking() and action_timer < action_dur * 0.32) or (action == "drink" and action_timer < action_dur * 0.56):
		buffered_block = 0.26
		return
	if _parry_spam_reset > 0.0 and _parry_chain_timer <= 0.0:
		_parry_spam_level = mini(_parry_spam_level + 1, 3)
	_parry_spam_reset = 0.56
	buffered_block = 0.0
	block_elapsed = 0.0
	_block_min_timer = 0.22
	action = "block"
	left_down = false
	left_hold = 0.0
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	_play_clip("block", 0.11, true, 1.0)

func _resume_passive_guard(boss_pos: Vector3) -> void:
	# Keeps guard raised when guard button remains held after a dodge/attack without granting free fresh parry frames
	block_elapsed = 0.40
	_block_min_timer = 0.0
	action = "block"
	if boss_pos != Vector3.INF:
		_face_point(boss_pos)
	_play_clip("block", 0.08, false, 1.0)

func end_block(immediate := false) -> void:
	block_held = false
	if immediate:
		_block_min_timer = 0.0
		buffered_block = 0.0
	if action == "block" and _block_min_timer <= 0.0:
		action = "idle"

func request_dodge(move_vec: Vector3) -> bool:
	if dodge_cd > 0.0 or action in ["dodge", "slide", "vault", "judgment", "dead"]:
		buffered_dodge = 0.26
		return false
	if is_attacking() and action_timer < action_dur * 0.52:
		buffered_dodge = 0.26
		return false
	if action == "hurt" and action_timer < 0.20:
		buffered_dodge = 0.26
		return false
	if action == "drink" and action_timer < action_dur * 0.56:
		buffered_dodge = 0.26
		return false
	var want_slide := _is_sprinting and _clip_map.has("slide_fwd")
	var do_slide := false
	if want_slide:
		# Prevent infinite knee-slides while sprinting stays free: require full slide stamina + dedicated cooldown
		if _slide_cd <= 0.0 and stamina >= SLIDE_STAMINA_COST:
			stamina = maxf(0.0, stamina - SLIDE_STAMINA_COST)
			stamina_delay = SLIDE_STAMINA_DELAY
			_slide_cd = SLIDE_COOLDOWN
			do_slide = true
		elif _slide_cd > 0.0 and stamina >= 16.0:
			if not _spend_stamina(16.0):
				return false
		else:
			return false
	elif not _spend_stamina(16.0):
		return false
	_clear_limp(true)
	buffered_dodge = 0.0
	var prev_yaw := yaw
	if move_vec.length_squared() > 0.01:
		dodge_dir = move_vec.normalized()
		_snap_yaw(atan2(dodge_dir.x, dodge_dir.z))
	else:
		dodge_dir = Vector3(sin(yaw), 0.0, cos(yaw))
	_local_dodge = dodge_dir.rotated(Vector3.UP, -prev_yaw)
	_parry_spam_level = 0
	_parry_spam_reset = 0.0
	_block_min_timer = 0.0
	# Dodging out of a wuxia sprint bursts into a low power knee-slide (cancelable into Slide Rising Slash!)
	if do_slide:
		_slide_dir_flip = not _slide_dir_flip
		action = "slide"
		action_timer = 0.0
		action_dur = 0.48
		dodge_iframes = 0.36
		dodge_cd = 0.50
		_sfx.play("dodge", -0.6, 0.06, 0.88)
		_vfx.spawn_dust_ring(global_position, 0.66)
		_play_clip("slide_fwd_m" if _slide_dir_flip else "slide_fwd", 0.13, true, 2.25)
		dodged.emit(false)
		return true
	action = "dodge"
	action_timer = 0.0
	dodge_iframes = 0.35
	_sfx.play("dodge", -1.5, 0.08)
	if _clip_map.has("roll_fwd"):
		if _local_dodge.z >= 0.45:
			action_dur = 0.42
			dodge_cd = 0.45
			_play_clip("roll_fwd", 0.12, true, 1.82)
		elif _local_dodge.x > 0.38 and _clip_map.has("roll_diag_l"):
			action_dur = 0.44
			dodge_cd = 0.47
			_play_clip("roll_diag_l", 0.13, true, 2.18)
		elif _local_dodge.x < -0.38 and _clip_map.has("roll_diag_r"):
			action_dur = 0.44
			dodge_cd = 0.47
			_play_clip("roll_diag_r", 0.13, true, 2.18)
		else:
			action_dur = 0.44
			dodge_cd = 0.47
			_play_clip("roll_alt" if _clip_map.has("roll_alt") else "roll_fwd", 0.13, true, 2.12)
	else:
		action_dur = 0.33
		dodge_cd = 0.38
		_play_clip("dodge", 0.10, true, 1.35)
	dodged.emit(false)
	return true

func drink_gourd() -> void:
	request_use_item()

func is_perfect_dodge() -> bool:
	return dodge_iframes >= 0.09

func apply_damage(dmg: float, push_dir: Vector3, cam_basis: Basis, unblockable := false, is_signature := false) -> String:
	if invuln_timer > 0.0 or hp <= 0.0:
		return "none"
	if dodge_iframes > 0.0:
		stamina = minf(MAX_STAMINA, stamina + 38.0)
		counter_window = 1.45 if (is_signature or unblockable) else 1.25
		_parry_spam_level = 0
		_parry_spam_reset = 0.0
		_sfx.play("dodge_perfect", 0.5, 0.04)
		_vfx.spawn_refract_wave(global_position + Vector3(0.0, 1.15, 0.0), 4.6, 0.028, 0.22, Color(0.55, 0.95, 0.90), cam_basis)
		_vfx.spawn_dust_ring(global_position, 0.55)
		dodged.emit(true)
		return "dodge"
	if action == "block" and not unblockable:
		var hit_pt := global_position + Vector3(0.0, 1.35, 0.0) + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.65
		if is_perfect_guarding():
			stamina = minf(MAX_STAMINA, stamina + (44.0 if is_signature else 32.0))
			counter_window = 1.50 if is_signature else 1.35
			_parry_chain_timer = 0.0 if is_signature else 0.48
			_parry_spam_level = 0
			_parry_spam_reset = 0.0
			invuln_timer = 0.24
			_parry_kick = 1.0
			if _active_weapon != null and _active_weapon.passive_id == WeaponData.PassiveId.PARRY_FOCUS_BONUS:
				add_focus(_active_weapon.passive_value)
			if _ward_timer > 0.0 and _ward_skill != null:
				var wsk := _ward_skill
				_ward_timer = 0.0
				_ward_skill = null
				add_focus(wsk.ward_focus_refund)
				if skills:
					skills.refund_cooldown_ratio(wsk.id, wsk.ward_cd_refund_ratio)
				ward_parried.emit(wsk)
				skill_feedback.emit("金莲震反 +1豆 调息减半", wsk.accent_color)
			_sfx.play("parry_perfect", 2.4 if is_signature else 1.8, 0.03, 1.16 if is_signature else 1.0)
			_vfx.flash_impact_light(hit_pt, Color(0.58, 0.92, 1.0) if is_signature else Color(1.0, 0.86, 0.58), 4.8 if is_signature else 3.6, 0.10)
			_vfx.spawn_hit_flare(hit_pt, Color(0.82, 2.55, 3.45, 1.0) if is_signature else Color(2.6, 2.15, 1.35, 1.0), 3.0 if is_signature else 2.2, true, cam_basis)
			_vfx.spawn_sparks(hit_pt, -push_dir, Color(1.15, 2.85, 3.95, 1.0) if is_signature else Color(3.6, 2.6, 1.35, 1.0), 1.15 if is_signature else 0.92)
			return "parry"
		var w_chip := _active_weapon.sig_guard_chip_ratio if (_active_weapon != null and is_signature) else (_active_weapon.guard_chip_ratio if _active_weapon != null else (0.48 if is_signature else 0.25))
		var g_stam_mult := statuses.get_guard_stamina_mult() if statuses != null else 1.0
		hp = maxf(1.0, hp - roundf(dmg * w_chip))
		stamina = maxf(0.0, stamina - (56.0 if is_signature else 22.0) * g_stam_mult)
		invuln_timer = 0.20
		_guard_push = 1.45 if is_signature else 1.08
		if is_signature or stamina <= 0.0:
			vel += push_dir * (7.2 if is_signature else 5.4)
		if stamina <= 0.0:
			# Guard-broken out of passive turtling when stamina runs dry
			_block_min_timer = 0.0
			action = "hurt"
			action_timer = 0.0
			action_dur = 0.34
			_play_clip("hurt", 0.08, true, 1.05)
		_sfx.play("parry_guard", 1.2 if is_signature else 0.0, 0.06, 0.86 if is_signature else 1.0)
		_vfx.spawn_sparks(hit_pt, -push_dir, Color(3.0, 2.0, 0.9, 1.0), 0.78 if is_signature else 0.55)
		return "guard"

	var taken_mult := statuses.get_damage_taken_mult() if statuses != null else 1.0
	var final_dmg := roundf(dmg * taken_mult)
	# Once-per-duel death-defying miraculous save (落鼻替劫)
	if hp - final_dmg <= 0.0 and nose_intact:
		nose_intact = false
		hp = roundf(MAX_HP * 0.26)
		stamina = MAX_STAMINA
		is_limping = false
		invuln_timer = 1.65
		_sfx.play("parry_perfect", 2.0, 0.02)
		_vfx.flash_impact_light(global_position + Vector3(0.0, 1.5, 0.0), Color(1.0, 0.86, 0.58), 3.6, 0.14)
		_vfx.spawn_dust_ring(global_position, 0.78)
		_vfx.spawn_sparks(global_position + Vector3(0.0, 1.4, 0.0), Vector3.UP, Color(2.8, 2.1, 1.1, 1.0), 0.65)
		miracle_saved.emit()
		return "miracle"

	hp = maxf(0.0, hp - final_dmg)
	invuln_timer = 0.78
	hit_flash = 1.0
	recoil_timer = 0.16
	recoil_strength = 0.95
	recoil_dir = push_dir.rotated(Vector3.UP, -yaw)
	last_hit_dir = push_dir.normalized() if push_dir.length_squared() > 0.0001 else -Vector3(sin(yaw), 0.0, cos(yaw))
	var has_poise := statuses != null and statuses.has_poise_hyperarmor()
	vel += push_dir * (2.4 if has_poise else 5.8)
	_sfx.play("hurt", 1.2, 0.06)
	var wound := global_position + Vector3(0.0, 1.32, 0.0)
	_vfx.spawn_blood_burst(wound, push_dir, 1 if has_poise else 1, cam_basis, true)
	if hp <= 0.0:
		if skills:
			skills.end_cast()
		died.emit()
	else:
		_enter_limp()
		if not has_poise and _clip_map.has("hit_react_r") and not (action in ["judgment", "skill"]):
			_active_item = null
			action = "hurt"
			action_timer = 0.0
			action_dur = 0.30
			var react_clip := "hit_react_r" if recoil_dir.x >= 0.0 else "hit_react_l"
			_play_clip(react_clip, 0.09, true, 2.10)
	return "hit"

func _face_point(pt: Vector3) -> void:
	var dx := pt.x - global_position.x
	var dz := pt.z - global_position.z
	if dx * dx + dz * dz > 0.0001:
		_snap_yaw(atan2(dx, dz))

func tick_recoil(raw_dt: float) -> void:
	if is_dead:
		return
	if recoil_timer > 0.0:
		recoil_timer = maxf(0.0, recoil_timer - raw_dt)
		var env := pow(recoil_timer / 0.16, 1.5)
		var vib := sin(recoil_timer * 340.0) * 0.12 * recoil_strength * env
		model_slot.position = Vector3(recoil_dir.x * 0.2 * env + vib, 0.0, recoil_dir.z * 0.2 * env)
	else:
		var k := 1.0 - exp(-22.0 * raw_dt)
		model_slot.position = model_slot.position.lerp(Vector3.ZERO, k)

func tick(dt: float, move_vec: Vector3, sprinting_in: bool, lock_target: Vector3, arena_r: float) -> void:
	invuln_timer = maxf(0.0, invuln_timer - dt)
	dodge_iframes = maxf(0.0, dodge_iframes - dt)
	dodge_cd = maxf(0.0, dodge_cd - dt)
	_slide_cd = maxf(0.0, _slide_cd - dt)
	combo_window = maxf(0.0, combo_window - dt)
	if combo_window <= 0.0 and not is_attacking():
		combo_step = 0
	buffered_atk = maxf(0.0, buffered_atk - dt)
	buffered_heavy = maxf(0.0, buffered_heavy - dt)
	buffered_dodge = maxf(0.0, buffered_dodge - dt)
	buffered_block = maxf(0.0, buffered_block - dt)
	buffered_drink = maxf(0.0, buffered_drink - dt)
	_dodge_strike_window = maxf(0.0, _dodge_strike_window - dt)
	_slide_strike_window = maxf(0.0, _slide_strike_window - dt)
	_vault_cd = maxf(0.0, _vault_cd - dt)
	_block_min_timer = maxf(0.0, _block_min_timer - dt)
	_parry_chain_timer = maxf(0.0, _parry_chain_timer - dt)
	_swap_surge_cd = maxf(0.0, _swap_surge_cd - dt)
	if _parry_spam_reset > 0.0:
		_parry_spam_reset = maxf(0.0, _parry_spam_reset - dt)
		if _parry_spam_reset <= 0.0:
			_parry_spam_level = 0
	counter_window = maxf(0.0, counter_window - dt)
	if not block_held and _block_min_timer <= 0.0:
		_parry_chain_timer = 0.0

	if _ghost_active:
		_ghost_t += dt
		var gu := clampf(_ghost_t / _ghost_dur, 0.0, 1.0)
		var ge := 1.0 - pow(1.0 - gu, 3.0)
		global_position = _ghost_start.lerp(_ghost_end, ge)
		_face_point(_ghost_look)
		rotation.y = yaw
		vel = Vector3.ZERO
		if _weapon_trail:
			_weapon_trail.emitting = true
			_weapon_trail.set_palette(Color(0.62, 0.96, 1.0), Color(0.08, 0.22, 0.30), 0.88, 0.42)
		if gu >= 1.0:
			_ghost_active = false
			action = "idle"
			_dodge_strike_window = 0.36
			if buffered_atk > 0.0:
				request_light_attack(_ghost_look, false, BossController.BODY_RADIUS)
		return

	_sim_clock += dt
	_last_arena_r = arena_r
	if _ward_timer > 0.0:
		_ward_timer = maxf(0.0, _ward_timer - dt)
		if _ward_timer <= 0.0:
			_ward_skill = null
	if equipment:
		equipment.tick(dt)
	if inventory:
		inventory.tick(dt)
	if skills:
		skills.tick_cooldowns(dt)
	if statuses:
		statuses.tick(dt)
	if stamina_delay > 0.0:
		stamina_delay -= dt
	else:
		var regen_mult := statuses.get_stamina_regen_mult() if statuses != null else 1.0
		stamina = minf(MAX_STAMINA, stamina + dt * (15.0 if action == "block" else 40.0) * regen_mult)

	if left_down and not is_attacking() and action != "block" and action != "dodge":
		left_hold += dt
		if left_hold >= 0.24 and action != "charge":
			begin_charge(lock_target)

	if action == "dodge":
		action_timer += dt
		vel = dodge_dir * (14.8 * (1.0 - (action_timer / action_dur) * 0.42))
		if action_timer >= action_dur:
			action = "idle"
			_dodge_strike_window = 0.28
			if buffered_block > 0.0:
				var keep_held := block_held
				begin_block(lock_target)
				block_held = keep_held
			elif buffered_heavy > 0.0:
				release_heavy(lock_target)
			elif buffered_atk > 0.0:
				_run_combo(lock_target)
			elif buffered_drink > 0.0:
				drink_gourd()
			elif block_held:
				_resume_passive_guard(lock_target)
	elif action == "slide":
		action_timer += dt
		var su := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
		vel = dodge_dir * lerpf(16.4, 4.4, su * su)
		if action_timer >= 0.14 and buffered_atk > 0.0:
			_slide_strike_window = 0.25
			action = "idle"
			_run_combo(lock_target)
		elif action_timer >= action_dur * 0.72 and buffered_block > 0.0:
			var keep_s := block_held
			begin_block(lock_target)
			block_held = keep_s
		elif action_timer >= action_dur:
			action = "idle"
			_slide_strike_window = 0.28
			if block_held:
				_resume_passive_guard(lock_target)
	elif action == "vault":
		action_timer += dt
		var vu := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
		vel = dodge_dir * lerpf(10.8, 5.4, vu)
		if action_timer >= 0.10 and (buffered_atk > 0.0 or buffered_heavy > 0.0):
			_start_vault_plunge(lock_target)
		elif action_timer >= action_dur:
			action = "idle"
			_dodge_strike_window = 0.26
			if block_held:
				_resume_passive_guard(lock_target)
	elif action == "hurt":
		action_timer += dt
		vel *= exp(-10.5 * dt)
		if action_timer >= 0.20 and buffered_block > 0.0:
			var keep_h := block_held
			begin_block(lock_target)
			block_held = keep_h
		elif action_timer >= 0.20 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur:
			action = "idle"
			if block_held:
				_resume_passive_guard(lock_target)
	elif action == "judgment":
		action_timer += dt
		var ju := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
		if lock_target != Vector3.INF and ju < 0.44:
			_face_point(lock_target)
		vel = (Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(lock_target, 7.2)) if ju < 0.40 else (vel * exp(-10.0 * dt))
		var fwd_j := Vector3(sin(yaw), 0.0, cos(yaw))
		var mult_j := 1.24 if _judgment_pips >= 3 else 1.0
		if (_judgment_mask & 1) == 0 and ju >= 0.24:
			_judgment_mask |= 1
			_sfx.play("swing_blade", 1.2, 0.03, 1.22)
			var c1 := global_position + fwd_j * 2.1
			_vfx.spawn_hero_slash_arc(global_position + fwd_j * 0.3 + Vector3(0.0, 1.38, 0.0), yaw, 10.0, -28.0, -1.0, 1.18, 0.21, Color(1.62, 1.76, 2.10), Color(0.28, 0.38, 0.56), 0.72)
			_vfx.spawn_sparks(c1 + Vector3(0.0, 1.35, 0.0), fwd_j + Vector3.UP * 0.4, Color(3.0, 2.35, 1.25, 1.0), 0.45)
			strike_triggered.emit("light", weapon_id, 1, c1, 4.4, roundf(30.0 * mult_j), roundf(22.0 * mult_j), Color(3.2, 2.35, 1.05, 1.0), 0)
		if (_judgment_mask & 2) == 0 and ju >= 0.48:
			_judgment_mask |= 2
			_sfx.play("boss_slam", 1.8, 0.02, 1.06)
			_sfx.play("swing_heavy", 1.6, 0.02, 0.94)
			var c2 := global_position + fwd_j * 2.55
			_vfx.spawn_hero_slash_arc(global_position + fwd_j * 0.45 + Vector3(0.0, 1.42, 0.0), yaw, 12.0, -82.0, 1.0, 1.34, 0.24, Color(1.88, 1.56, 0.88), Color(0.50, 0.34, 0.16), 0.86)
			_vfx.spawn_floor_fracture(c2, 3.10, 1.42, yaw, true)
			_vfx.spawn_dust_ring(c2, 1.35)
			_vfx.spawn_refract_wave(c2 + Vector3(0.0, 0.65, 0.0), 5.8, 0.038, 0.28, Color(1.0, 0.78, 0.34), Basis.IDENTITY)
			strike_triggered.emit("heavy", weapon_id, 3, c2, 5.4, roundf(74.0 * mult_j), roundf(64.0 * mult_j), Color(3.6, 1.85, 0.52, 1.0), _judgment_pips)
		if (_judgment_mask & 4) == 0 and ju >= 0.80:
			_judgment_mask |= 4
			_sfx.play("swing_blade", 1.5, 0.02, 1.12)
			var c3 := global_position + fwd_j * 2.4
			_vfx.spawn_hero_slash_arc(global_position + fwd_j * 0.35 + Vector3(0.0, 1.24, 0.0), yaw, -6.0, 20.0, 1.0, 1.26, 0.22, Color(1.78, 1.66, 1.22), Color(0.42, 0.36, 0.24), 0.78)
			_vfx.spawn_floor_gouge(c3, 2.65, yaw + 0.22, 0.92)
			strike_triggered.emit("counter", weapon_id, 3, c3, 4.8, roundf(46.0 * mult_j), roundf(36.0 * mult_j), Color(3.4, 2.20, 0.96, 1.0), 0)
		if ju >= 0.86 and buffered_block > 0.0:
			var keep_j := block_held
			begin_block(lock_target)
			block_held = keep_j
		elif ju >= 0.86 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur:
			if block_held:
				_resume_passive_guard(lock_target)
			else:
				_finish_attack_to_loco(move_vec)
	elif action == "skill":
		action_timer += dt
		var ask := skills.active_skill if skills != null else null
		if ask == null:
			action = "idle"
		else:
			var sku := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
			if lock_target != Vector3.INF and sku < ask.track_target_until_u:
				_face_point(lock_target)
			vel = (Vector3(sin(yaw), 0.0, cos(yaw)) * _smart_lunge(lock_target, ask.lunge_speed)) if sku < ask.lunge_until_u else (vel * exp(-ask.brake_drag * dt))
			skills.process_active_hits(sku)
			if sku >= ask.cancel_block_u and buffered_block > 0.0:
				skills.end_cast()
				var keep_sk := block_held
				begin_block(lock_target)
				block_held = keep_sk
			elif sku >= ask.cancel_dodge_u and buffered_dodge > 0.0:
				skills.end_cast()
				request_dodge(move_vec)
			elif action_timer >= action_dur:
				skills.end_cast()
				if not _try_consume_buffered_skill(lock_target, arena_r):
					if block_held:
						_resume_passive_guard(lock_target)
					else:
						_finish_attack_to_loco(move_vec)
	elif action == "drink":
		action_timer += dt
		var ait := _active_item
		var mspd := ait.move_speed if ait != null else 1.65
		var apply_t := ait.apply_time if ait != null else 0.26
		var cfrac := ait.cancel_frac if ait != null else 0.56
		vel = vel.lerp(move_vec * mspd, 1.0 - exp(-10.0 * dt))
		if not _active_item_applied and action_timer >= apply_t:
			_active_item_applied = true
			_drink_healed = true
			if ait != null and inventory != null:
				inventory.commit_consume(ait)
				var gain := roundf(MAX_HP * ait.heal_ratio + ait.heal_flat)
				if gain > 0.0:
					hp = minf(MAX_HP, hp + gain)
					healed.emit(gain)
				if ait.stamina_restore > 0.0:
					stamina = minf(MAX_STAMINA, stamina + ait.stamina_restore)
					stamina_delay = 0.0
				if ait.focus_gain > 0.0:
					add_focus(ait.focus_gain)
				if ait.status_to_apply != null and statuses != null:
					statuses.apply_status(ait.status_to_apply)
				if _sfx and ait.sfx_key != &"":
					_sfx.play(String(ait.sfx_key), 0.0, 0.03)
				if _vfx:
					_vfx.spawn_sparks(global_position + Vector3(0.0, 1.48, 0.0), Vector3.UP, ait.spark_color, 0.44)
				item_used.emit(ait)
				if ait.status_to_apply != null:
					skill_feedback.emit("%s · %.0fs" % [ait.status_to_apply.display_name, ait.status_to_apply.duration], ait.accent_color)
			else:
				gourds = max(0, gourds - 1)
				var gain_fb := roundf(MAX_HP * 0.56)
				hp = minf(MAX_HP, hp + gain_fb)
				healed.emit(gain_fb)
		if action_timer >= action_dur * cfrac and buffered_block > 0.0:
			_active_item = null
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif action_timer >= action_dur * cfrac and buffered_dodge > 0.0:
			_active_item = null
			request_dodge(move_vec)
		elif action_timer >= action_dur:
			_active_item = null
			action = "idle"
			if block_held:
				_resume_passive_guard(lock_target)
	elif action in ["combo_1", "combo_2", "combo_3"]:
		action_timer += dt
		vel *= exp(-4.6 * dt)
		if not hit_fired and action_timer >= action_dur * 0.44:
			hit_fired = true
			_emit_strike("light")
		var chain_frac := _active_weapon.get_combo_chain_frac(combo_step) if _active_weapon != null else (0.90 if action == "combo_3" else 0.80)
		if action_timer >= action_dur * 0.36 and buffered_block > 0.0:
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif action_timer >= action_dur * 0.54 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur * chain_frac and _try_consume_buffered_skill(lock_target, arena_r):
			pass
		elif action_timer >= action_dur * chain_frac and buffered_drink > 0.0:
			request_use_item()
		elif action_timer >= action_dur * chain_frac and buffered_heavy > 0.0:
			release_heavy(lock_target)
		elif action_timer >= action_dur * chain_frac and buffered_atk > 0.0:
			_run_combo(lock_target)
		elif action_timer >= action_dur:
			if not _try_consume_buffered_skill(lock_target, arena_r):
				if block_held:
					_resume_passive_guard(lock_target)
				else:
					_finish_attack_to_loco(move_vec)
	elif action == "counter":
		action_timer += dt
		vel *= exp(-5.4 * dt)
		if not hit_fired and action_timer >= action_dur * (0.36 if _is_silverblade else 0.28):
			hit_fired = true
			_emit_strike("counter")
		if action_timer >= action_dur * 0.36 and buffered_block > 0.0:
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif action_timer >= action_dur * 0.52 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur * 0.78 and buffered_heavy > 0.0:
			release_heavy(lock_target)
		elif action_timer >= action_dur * 0.78 and buffered_atk > 0.0:
			_run_combo(lock_target)
		elif action_timer >= action_dur:
			if block_held:
				_resume_passive_guard(lock_target)
			else:
				_finish_attack_to_loco(move_vec)
	elif action == "slam":
		action_timer += dt
		vel *= exp(-5.2 * dt)
		if not hit_fired and action_timer >= action_dur * (0.58 if _is_silverblade else 0.30):
			hit_fired = true
			_emit_strike("heavy")
		if action_timer >= action_dur * 0.40 and buffered_block > 0.0:
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif action_timer >= action_dur * 0.54 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur * 0.82 and buffered_heavy > 0.0:
			release_heavy(lock_target)
		elif action_timer >= action_dur * 0.82 and buffered_atk > 0.0:
			_run_combo(lock_target)
		elif action_timer >= action_dur:
			if block_held:
				_resume_passive_guard(lock_target)
			else:
				_finish_attack_to_loco(move_vec)
	elif action == "flourish":
		action_timer += dt
		vel *= exp(-6.8 * dt)
		if not hit_fired and action_timer >= action_dur * 0.42:
			hit_fired = true
			var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
			_vfx.spawn_floor_gouge(global_position + fwd * 2.2, 2.35, yaw, 0.82)
			_emit_strike("heavy")
		if action_timer >= action_dur * 0.56 and buffered_block > 0.0:
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif action_timer >= action_dur * 0.72 and buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif action_timer >= action_dur:
			if block_held:
				_resume_passive_guard(lock_target)
			else:
				_finish_attack_to_loco(move_vec)
	elif action == "charge":
		vel = vel.lerp(move_vec * 2.2, 1.0 - exp(-10.0 * dt))
		if lock_target != Vector3.INF:
			yaw = lerp_angle(yaw, atan2(lock_target.x - global_position.x, lock_target.z - global_position.z), 1.0 - exp(-12.0 * dt))
	elif action == "block":
		block_elapsed += dt
		vel = vel.lerp(move_vec * 2.7, 1.0 - exp(-10.0 * dt))
		if lock_target != Vector3.INF:
			yaw = lerp_angle(yaw, atan2(lock_target.x - global_position.x, lock_target.z - global_position.z), 1.0 - exp(-12.0 * dt))
		var loc_mv := move_vec.rotated(Vector3.UP, -yaw)
		if _clip_map.has("guard_back") and loc_mv.z < -0.25:
			_play_clip("guard_back", 0.12, false, 1.18)
		else:
			_play_clip("block", 0.10, false, 1.0)
		if not block_held and _block_min_timer <= 0.0:
			action = "idle"
	else:
		var moving := move_vec.length_squared() > 0.01
		var stick_mag := clampf(move_vec.length(), 0.0, 1.0)
		var sprint := sprinting_in and moving and not is_limping
		_is_sprinting = sprint
		var to_lock := Vector3(lock_target.x - global_position.x, 0.0, lock_target.z - global_position.z) if lock_target != Vector3.INF else Vector3.ZERO
		var lock_fwd := to_lock.normalized() if to_lock.length_squared() > 0.01 else Vector3(sin(yaw), 0.0, cos(yaw))
		var wounded_walk := _is_silverblade and is_limping and _clip_map.has("walk_wounded")
		var retreating := _is_silverblade and (not sprint) and (not wounded_walk) and moving and lock_target != Vector3.INF and move_vec.normalized().dot(lock_fwd) < -0.58 and to_lock.length() < 9.5
		_is_retreating = retreating
		var gentle_walk := _is_silverblade and (not sprint) and stick_mag < 0.56
		var spd := 7.45 if sprint else (2.75 if wounded_walk else (3.55 if retreating else (2.65 if gentle_walk else 5.10)))
		vel = vel.lerp(move_vec * spd, 1.0 - exp(-(11.5 if moving else 15.5) * dt))
		var hspd := Vector2(vel.x, vel.z).length()
		if _loco_walking:
			if hspd < 0.20 and not moving:
				_loco_walking = false
		else:
			if hspd > 0.42 or moving:
				_loco_walking = true
		var walking := _loco_walking
		var target_act := "march" if walking else "idle"
		action = target_act
		_loco_switch_cd = maxf(0.0, _loco_switch_cd - dt)
		if walking and _is_silverblade:
			var want_clip := "run_fast"
			var loco_rate := clampf(hspd / 4.45, 0.68, 1.48)
			if sprint:
				want_clip = "run_urgent" if (stamina < 22.0 and _clip_map.has("run_urgent")) else "sprint_lean"
				loco_rate = clampf(hspd / 5.8, 0.94, 1.44)
			elif retreating:
				want_clip = "walk_back"
				loco_rate = clampf(hspd / 2.65, 0.74, 1.46)
			elif wounded_walk:
				want_clip = "walk_wounded"
				loco_rate = clampf(hspd / 2.20, 0.80, 1.24)
			elif gentle_walk:
				want_clip = "walk_fwd"
				loco_rate = clampf(hspd / 2.48, 0.66, 1.24)
			if _loco_clip_cur == "" or want_clip == _loco_clip_cur or _loco_switch_cd <= 0.0:
				if want_clip != _loco_clip_cur:
					_loco_clip_cur = want_clip
					_loco_switch_cd = 0.13
				_play_clip(want_clip, 0.22, false, loco_rate)
			elif _anim:
				_anim.speed_scale = lerpf(_anim.speed_scale, loco_rate, 1.0 - exp(-12.0 * dt))
		else:
			_loco_clip_cur = ""
			var march_rate := clampf(hspd / 2.38, 0.48, 2.45)
			_play_clip(target_act, 0.24, false, march_rate if walking else 1.0)
		var ys := 1.0 - exp(-12.5 * dt)
		# Keep hips aligned to travel heading (facing Boss on locked-on armed backpedal!) so boots never moonwalk sideways
		if moving:
			var move_yaw := atan2(lock_fwd.x, lock_fwd.z) if retreating else atan2(move_vec.x, move_vec.z)
			var yaw_err := angle_difference(yaw, move_yaw)
			yaw = lerp_angle(yaw, move_yaw, ys)
			var want_pitch := 0.068 if sprint else (-0.008 if retreating else (0.018 if gentle_walk else 0.040))
			_lean_pitch = lerpf(_lean_pitch, want_pitch if _is_silverblade else (0.065 if sprint else -0.012), 1.0 - exp(-9.0 * dt))
			_lean_roll = lerpf(_lean_roll, clampf(-yaw_err * 0.20, -0.14, 0.14), 1.0 - exp(-9.0 * dt))
		else:
			if lock_target != Vector3.INF:
				yaw = lerp_angle(yaw, atan2(lock_target.x - global_position.x, lock_target.z - global_position.z), ys * 0.85)
			_lean_pitch = lerpf(_lean_pitch, 0.0, 1.0 - exp(-11.0 * dt))
			_lean_roll = lerpf(_lean_roll, 0.0, 1.0 - exp(-11.0 * dt))
		# Soft subtle footstep SFX synced to real planted left/right foot crossings
		_step_cd = maxf(0.0, _step_cd - dt)
		if walking and _skel and _lf_idx >= 0 and _rf_idx >= 0:
			var ly := _skel.get_bone_global_pose(_lf_idx).origin.y
			var ry := _skel.get_bone_global_pose(_rf_idx).origin.y
			var low := -1 if ly < ry - 0.012 else (1 if ry < ly - 0.012 else _low_foot)
			if low != 0 and low != _low_foot and _step_cd <= 0.0:
				_low_foot = low
				_step_cd = 0.20 if sprint else 0.30
				_sfx.play("boss_step", -19.5 if sprint else -22.5, 0.42)
		if not walking:
			_low_foot = 0
		if buffered_block > 0.0:
			var keep_held := block_held
			begin_block(lock_target)
			block_held = keep_held
		elif buffered_dodge > 0.0:
			request_dodge(move_vec)
		elif buffered_heavy > 0.0:
			release_heavy(lock_target)
		elif buffered_atk > 0.0:
			_run_combo(lock_target)
		elif _try_consume_buffered_skill(lock_target, arena_r):
			pass
		elif buffered_drink > 0.0:
			request_use_item()
		elif block_held:
			_resume_passive_guard(lock_target)

	global_position += vel * dt
	var r2 := Vector2(global_position.x, global_position.z)
	if r2.length() > arena_r - 0.7:
		r2 = r2.normalized() * (arena_r - 0.7)
		global_position.x = r2.x
		global_position.z = r2.y
	global_position.y = 0.0
	rotation.y = yaw

	# Toggle restrained moon-silver blade trail + smooth C-infinity Gaussian swing velocity
	var prog := clampf(action_timer / maxf(0.01, action_dur), 0.0, 1.0)
	var fx_at := (0.50 if action == "slam" else 0.37) if _is_silverblade else 0.30
	if is_attacking() and not (action in ["judgment", "skill"]) and not _slash_fx_fired and prog >= fx_at:
		_slash_fx_fired = true
		var sk := "counter" if action == "counter" else ("heavy" if action in ["slam", "flourish"] else "light")
		_spawn_swing_slash_vfx(sk)
	if not anim_frozen and is_attacking() and not (action in ["judgment", "skill"]) and _anim and _anim.is_playing():
		var w_p := _active_weapon
		var clip_base := 1.0
		if w_p != null:
			if action in ["combo_1", "combo_2", "combo_3"]:
				clip_base = w_p.get_combo_speed(combo_step)
			elif action == "slam":
				clip_base = w_p.heavy_speed
			elif action == "counter":
				clip_base = w_p.counter_speed
			else:
				clip_base = 1.12
		else:
			clip_base = 1.19 if action == "combo_3" else (0.40 if action == "slam" else (0.41 if action == "counter" else (0.53 if action == "combo_2" else 0.52)))
		var tgt_spd := _full_arc_speed(action, action_dur, clip_base) * _hero_pace_mult(action, prog)
		_pace_sm = lerpf(_pace_sm, tgt_spd, 1.0 - exp(-22.0 * dt))
		_anim.speed_scale = _pace_sm
	elif not anim_frozen and action == "skill" and _anim and _anim.is_playing() and skills != null and skills.active_skill != null:
		var ask_spd := skills.active_skill.clip_speed
		if skills.active_skill.clip_key == &"sword_judgment":
			# Smoothly bridge the baked 1.20-1.50s low-velocity pause between Hit 2 and Hit 3
			ask_spd *= 1.0 + 1.85 * _gauss(_anim.current_animation_position, 1.34, 0.16)
		_anim.speed_scale = ask_spd
	elif not anim_frozen:
		_pace_sm = lerpf(_pace_sm, 1.0, 1.0 - exp(-14.0 * dt))
	if _weapon_trail:
		var ask_t := skills.active_skill if (action == "skill" and skills != null) else null
		var swinging := (action == "judgment" and prog >= 0.16 and prog <= 0.88) or (ask_t != null and prog >= ask_t.trail_start_u and prog <= ask_t.trail_end_u) or (is_attacking() and not (action in ["judgment", "skill"]) and prog >= 0.12 and prog <= 0.86)
		_weapon_trail.emitting = swinging
		if swinging:
			var heavy_swing := action in ["slam", "counter", "flourish", "judgment", "skill"]
			var tint := statuses.get_weapon_tint() if statuses != null else []
			if tint.size() == 2:
				_weapon_trail.set_palette(tint[0], tint[1], 0.88, 0.28 if heavy_swing else 0.22)
			elif ask_t != null:
				_weapon_trail.set_palette(ask_t.edge_color, ask_t.body_color, 0.86, 0.28)
			elif action == "judgment" or _pending_focus_spent >= 2 or _active_plunge:
				_weapon_trail.set_palette(Color(1.56, 1.30, 0.72), Color(0.42, 0.26, 0.12), 0.82, 0.28)
			elif _active_slide_strike or _active_dodge_strike:
				_weapon_trail.set_palette(Color(1.06, 1.54, 1.72), Color(0.16, 0.34, 0.42), 0.72, 0.21)
			elif _pending_focus_spent == 1 or action == "counter":
				_weapon_trail.set_palette(Color(1.50, 1.38, 0.98), Color(0.32, 0.28, 0.18), 0.76, 0.24)
			elif _active_weapon != null:
				_weapon_trail.set_palette(_active_weapon.trail_core_color, _active_weapon.trail_edge_color, 0.68, 0.22 if heavy_swing else 0.16)
			else:
				_weapon_trail.set_palette(Color(1.36, 1.52, 1.82), Color(0.18, 0.24, 0.34), 0.66, 0.21 if heavy_swing else 0.15)

	if _guard_light:
		_guard_light.light_energy = 2.6 * clampf(_ward_timer / 0.55, 0.0, 1.0) if _ward_timer > 0.0 else 0.0

	hit_flash = maxf(0.0, hit_flash - dt * 14.0)
	_flash_mat.albedo_color = Color(0.85, 0.18, 0.14, hit_flash * 0.22) if hit_flash > 0.04 else Color(0, 0, 0, 0)
	_vis_yaw_off *= exp(-21.0 * dt)
	if absf(_vis_yaw_off) < 0.001:
		_vis_yaw_off = 0.0
	tick_recoil(dt)
	if recoil_timer <= 0.0:
		model_slot.position.y = suspension_y + (0.0 if suspension_y > 0.02 else _hip_drop)
		model_slot.rotation = Vector3(_lean_pitch, _vis_yaw_off, _lean_roll)

func _emit_strike(kind: String) -> void:
	var w := _active_weapon
	var reach := w.reach if w != null else (2.60 if weapon_id == "staff" else 2.25)
	var finisher := action == "combo_3"
	var spent := _pending_focus_spent if kind == "heavy" else 0
	var is_dodge_atk := _active_dodge_strike and kind == "light"
	var is_slide_atk := _active_slide_strike and kind == "light"
	var is_plunge := _active_plunge and kind == "heavy"
	_pending_focus_spent = 0
	_active_dodge_strike = false
	_active_slide_strike = false
	_active_plunge = false
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var center := global_position + fwd * (reach * 0.50)
	var is_blade_like := (w != null and not w.is_staff_like()) or (w == null and weapon_id == "blade")
	if kind == "heavy":
		_vfx.spawn_floor_fracture(center, (2.20 if is_plunge else 1.75) + float(spent) * 0.36, (1.15 if is_plunge else 0.88) + float(spent) * 0.14, yaw, is_blade_like)
		if spent >= 2 or is_plunge:
			_vfx.spawn_dust_ring(center, 1.10 if is_plunge else 0.96)
	elif finisher or is_slide_atk:
		_vfx.spawn_floor_gouge(center, 1.85, yaw + 0.26, 0.65)
	# Match melee hit sphere tightly to physical blade/staff tip (paired with Boss trunk radius 0.72 m in _on_hero_strike)
	var radius := reach * (0.76 if is_plunge else 0.68) + float(spent) * 0.16 if kind == "heavy" else reach * 0.55 * (1.12 if (finisher or is_slide_atk) else (1.06 if is_dodge_atk else 1.0))
	var base := 22.0
	var posture := 19.0
	var fin_mult := 1.45
	if w != null:
		base = w.counter_base_dmg if kind == "counter" else (w.heavy_base_dmg if kind == "heavy" else w.light_base_dmg)
		posture = w.counter_base_posture if kind == "counter" else (w.heavy_base_posture if kind == "heavy" else w.light_base_posture)
		fin_mult = w.finisher_dmg_mult
		if kind == "heavy" and w.passive_id == WeaponData.PassiveId.HEAVY_POSTURE_BREAK:
			posture *= (1.0 + w.passive_value)
		if finisher and w.passive_id == WeaponData.PassiveId.FINISHER_SPARK_WAVE:
			radius += w.passive_value * 0.55
			if _vfx:
				_vfx.spawn_hero_slash_arc(global_position + fwd * 0.55 + Vector3(0.0, 1.26, 0.0), yaw, 0.0, -6.0, -1.0, 1.32, 0.24, w.trail_core_color, w.trail_edge_color, 0.86)
				_vfx.spawn_sparks(center + fwd * 0.9 + Vector3(0.0, 1.2, 0.0), fwd, Color(3.6, 2.55, 1.15, 1.0), 0.62)
	else:
		base = 58.0 if kind == "counter" else (68.0 if kind == "heavy" else (26.0 if weapon_id == "staff" else 22.0))
		posture = 48.0 if kind == "counter" else (44.0 if kind == "heavy" else (22.0 if weapon_id == "staff" else 19.0))
	if kind == "counter" and is_blade_like:
		combo_step = 1
		combo_window = 0.72
	var style_mult := 1.38 if is_plunge else (1.28 if is_slide_atk else (1.18 if is_dodge_atk else 1.0))
	var buff_dmg := statuses.get_dmg_mult() if statuses != null else 1.0
	var buff_pos := statuses.get_posture_mult() if statuses != null else 1.0
	var dmg := base * (fin_mult if finisher else 1.0) * style_mult * (1.0 + 0.24 * float(spent)) * buff_dmg
	posture *= (1.45 if is_plunge else style_mult) * (1.0 + 0.30 * float(spent)) * buff_pos
	var col := Color(3.4, 1.25, 0.35, 1.0) if kind == "heavy" else Color(3.2, 2.45, 1.22, 1.0)
	strike_triggered.emit(kind, weapon_id, combo_step, center, radius, roundf(dmg), roundf(posture), col, spent)
