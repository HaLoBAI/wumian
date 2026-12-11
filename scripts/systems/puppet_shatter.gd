extends RefCounted

# Breaks a single skinned Mixamo marionette mesh into 11 rigid, textured wooden-puppet
# parts sharing the original GPU texture RIDs (zero extra VRAM, zero stretched seam tris),
# plus dropped ballistic twin sabers and wooden joint-dowel splinters.

const PART_SPECS := [
	{"name": "head", "anchor": "head", "keys": ["head", "neck"], "socket": Vector3(0.0, -0.14, 0.0), "wood": 0.44},
	{"name": "torso", "anchor": "spine2", "keys": ["spine2", "spine1"], "socket": Vector3(0.0, -0.16, 0.0), "wood": 0.36},
	{"name": "pelvis", "anchor": "hips", "keys": ["hips", "spine"], "socket": Vector3(0.0, 0.12, 0.0), "wood": 0.36},
	{"name": "l_forearm", "anchor": "leftforearm", "keys": ["leftforearm", "lefthand"], "socket": Vector3(0.0, -0.12, 0.0), "wood": 0.34},
	{"name": "r_forearm", "anchor": "rightforearm", "keys": ["rightforearm", "righthand"], "socket": Vector3(0.0, -0.12, 0.0), "wood": 0.34},
	{"name": "l_upper_arm", "anchor": "leftarm", "keys": ["leftshoulder", "leftarm"], "socket": Vector3(0.0, -0.10, 0.0), "wood": 0.38},
	{"name": "r_upper_arm", "anchor": "rightarm", "keys": ["rightshoulder", "rightarm"], "socket": Vector3(0.0, -0.10, 0.0), "wood": 0.38},
	{"name": "l_thigh", "anchor": "leftupleg", "keys": ["leftupleg"], "socket": Vector3(0.0, -0.12, 0.0), "wood": 0.38},
	{"name": "r_thigh", "anchor": "rightupleg", "keys": ["rightupleg"], "socket": Vector3(0.0, -0.12, 0.0), "wood": 0.38},
	{"name": "l_shin", "anchor": "leftleg", "keys": ["leftleg", "leftfoot", "lefttoe"], "socket": Vector3(0.0, -0.14, 0.0), "wood": 0.34},
	{"name": "r_shin", "anchor": "rightleg", "keys": ["rightleg", "rightfoot", "righttoe"], "socket": Vector3(0.0, -0.14, 0.0), "wood": 0.34},
]

const SPLINTER_COUNT := 18
const GRAVITY := 17.8

var built := false
var active := false
var _root: Node3D
var _parts: Array[Dictionary] = []
var _sabers: Array[Dictionary] = []
var _splinters: Array[Dictionary] = []
var _sfx: SfxBank
var _sfx_cd := 0.0

func _classify_bone(raw_name: String) -> int:
	var lo := raw_name.to_lower()
	for pid: int in PART_SPECS.size():
		var keys: Array = PART_SPECS[pid]["keys"]
		for k: String in keys:
			if lo.contains(k):
				return pid
	return 1 # fallback torso

func build(skel: Skeleton3D, skinned_mi: MeshInstance3D, saber_r: Node3D, saber_l: Node3D, world_parent: Node3D, sfx: SfxBank) -> void:
	if built or skel == null or skinned_mi == null or skinned_mi.mesh == null or world_parent == null:
		return
	var t0 := Time.get_ticks_usec()
	_sfx = sfx
	_root = Node3D.new()
	_root.name = "BossPuppetShatter"
	_root.top_level = true
	_root.visible = false
	world_parent.add_child(_root)

	var arrays := skinned_mi.mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var has_uv := uvs.size() == verts.size()
	var tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var has_tan := tans.size() == verts.size() * 4
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vcount := verts.size()
	if vcount == 0 or bones.is_empty():
		return
	var stride := bones.size() / vcount
	if stride <= 0:
		return

	var skin := skinned_mi.skin
	var slot_count := skin.get_bind_count() if skin != null else skel.get_bone_count()
	var slot_part := PackedInt32Array()
	slot_part.resize(slot_count)
	var slot_rest: Array[Transform3D] = []
	slot_rest.resize(slot_count)
	var fallback_xf := skel.global_transform.affine_inverse() * skinned_mi.global_transform
	for j: int in slot_count:
		var bi := skin.get_bind_bone(j) if skin != null else j
		if bi < 0 and skin != null:
			var bname := String(skin.get_bind_name(j))
			bi = skel.find_bone(bname) if bname != "" else 0
		bi = clampi(bi, 0, skel.get_bone_count() - 1)
		slot_part[j] = _classify_bone(skel.get_bone_name(bi))
		if skin != null:
			slot_rest[j] = skel.get_bone_global_rest(bi) * skin.get_bind_pose(j)
		else:
			slot_rest[j] = fallback_xf

	var v_pid := PackedInt32Array()
	v_pid.resize(vcount)
	var v_bw := PackedFloat32Array()
	v_bw.resize(vcount)
	var v_rest := PackedVector3Array()
	v_rest.resize(vcount)
	var n_rest := PackedVector3Array()
	n_rest.resize(vcount)
	for vi: int in vcount:
		var base := vi * stride
		var best_j := 0
		var best_w := -1.0
		var p_acc := Vector3.ZERO
		var n_acc := Vector3.ZERO
		var w_sum := 0.0
		var vm := verts[vi]
		var nm := norms[vi]
		for k: int in stride:
			var w := weights[base + k]
			if w <= 0.0001:
				continue
			var sl := clampi(bones[base + k], 0, slot_count - 1)
			if w > best_w:
				best_w = w
				best_j = sl
			var xf := slot_rest[sl]
			p_acc += (xf * vm) * w
			n_acc += (xf.basis * nm) * w
			w_sum += w
		v_pid[vi] = slot_part[best_j]
		v_bw[vi] = maxf(0.001, best_w)
		if w_sum > 0.001:
			v_rest[vi] = p_acc / w_sum
			n_rest[vi] = n_acc.normalized()
		else:
			v_rest[vi] = slot_rest[0] * vm
			n_rest[vi] = (slot_rest[0].basis * nm).normalized()

	var pcnt := PART_SPECS.size()
	var b_verts: Array[PackedVector3Array] = []
	var b_norms: Array[PackedVector3Array] = []
	var b_uvs: Array[PackedVector2Array] = []
	var b_tans: Array[PackedFloat32Array] = []
	var b_idx: Array[PackedInt32Array] = []
	var b_map: Array[PackedInt32Array] = []
	var anchor_bones := PackedInt32Array()
	var anchor_invs: Array[Transform3D] = []
	for pid: int in pcnt:
		b_verts.append(PackedVector3Array())
		b_norms.append(PackedVector3Array())
		b_uvs.append(PackedVector2Array())
		b_tans.append(PackedFloat32Array())
		b_idx.append(PackedInt32Array())
		var mp := PackedInt32Array()
		mp.resize(vcount)
		mp.fill(-1)
		b_map.append(mp)
		var abi := WeaponFactory.find_bone_idx(skel, String(PART_SPECS[pid]["anchor"]))
		if abi < 0:
			abi = 0
		anchor_bones.append(abi)
		anchor_invs.append(skel.get_bone_global_rest(abi).affine_inverse())

	var tcount := indices.size() / 3
	for ti: int in tcount:
		var i0 := indices[ti * 3]
		var i1 := indices[ti * 3 + 1]
		var i2 := indices[ti * 3 + 2]
		var p0 := v_pid[i0]
		var p1 := v_pid[i1]
		var p2 := v_pid[i2]
		var pid := p0
		if p0 != p1 or p0 != p2:
			var w0 := v_bw[i0] + (v_bw[i1] if p1 == p0 else 0.0) + (v_bw[i2] if p2 == p0 else 0.0)
			var w1 := v_bw[i1] + (v_bw[i2] if p2 == p1 else 0.0)
			var w2 := v_bw[i2]
			pid = p0
			var wm := w0
			if w1 > wm:
				wm = w1
				pid = p1
			if w2 > wm:
				pid = p2
		var mp: PackedInt32Array = b_map[pid]
		var bv: PackedVector3Array = b_verts[pid]
		var bn: PackedVector3Array = b_norms[pid]
		var bu: PackedVector2Array = b_uvs[pid]
		var bt: PackedFloat32Array = b_tans[pid]
		var bi_arr: PackedInt32Array = b_idx[pid]
		var ainv := anchor_invs[pid]
		var tri_i := [i0, i1, i2]
		for c: int in 3:
			var orig: int = tri_i[c]
			var mapped := mp[orig]
			if mapped < 0:
				mapped = bv.size()
				mp[orig] = mapped
				bv.append(ainv * v_rest[orig])
				bn.append((ainv.basis * n_rest[orig]).normalized())
				if has_uv:
					bu.append(uvs[orig])
				if has_tan:
					var tb := orig * 4
					var tv := (ainv.basis * Vector3(tans[tb], tans[tb + 1], tans[tb + 2])).normalized()
					bt.append(tv.x)
					bt.append(tv.y)
					bt.append(tv.z)
					bt.append(tans[tb + 3])
			bi_arr.append(mapped)

	var base_mat := skinned_mi.get_active_material(0)
	var part_mat: Material = null
	if base_mat is BaseMaterial3D:
		var dup := (base_mat as BaseMaterial3D).duplicate(false) as BaseMaterial3D
		dup.cull_mode = BaseMaterial3D.CULL_DISABLED
		part_mat = dup
	else:
		part_mat = base_mat

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.11, 0.072, 0.044)
	wood_mat.roughness = 0.90
	wood_mat.metallic = 0.05
	var plug_sphere := SphereMesh.new()
	plug_sphere.radial_segments = 10
	plug_sphere.rings = 6

	_parts.clear()
	for pid: int in pcnt:
		var bv: PackedVector3Array = b_verts[pid]
		var bi_arr: PackedInt32Array = b_idx[pid]
		if bv.size() < 3 or bi_arr.size() < 3:
			continue
		var mn := bv[0]
		var mx := bv[0]
		for k: int in range(1, bv.size()):
			var p := bv[k]
			mn = mn.min(p)
			mx = mx.max(p)
		var center := (mn + mx) * 0.5
		var half := (mx - mn) * 0.5
		for k: int in bv.size():
			bv[k] -= center
		var sa := []
		sa.resize(Mesh.ARRAY_MAX)
		sa[Mesh.ARRAY_VERTEX] = bv
		sa[Mesh.ARRAY_NORMAL] = b_norms[pid]
		if has_uv:
			sa[Mesh.ARRAY_TEX_UV] = b_uvs[pid]
		if has_tan:
			sa[Mesh.ARRAY_TANGENT] = b_tans[pid]
		sa[Mesh.ARRAY_INDEX] = bi_arr
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
		var pnode := Node3D.new()
		pnode.name = "Part_" + String(PART_SPECS[pid]["name"])
		var pmi := MeshInstance3D.new()
		pmi.mesh = am
		if part_mat != null:
			pmi.material_override = part_mat
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		pnode.add_child(pmi)
		# Dark carved antique-wood interior dowel plug hides hollow seams on broken joints
		var min_h := minf(half.x, minf(half.y, half.z))
		if min_h > 0.015:
			var plug := MeshInstance3D.new()
			plug.mesh = plug_sphere
			plug.material_override = wood_mat
			var pr := min_h * float(PART_SPECS[pid]["wood"]) * 1.45
			plug.scale = Vector3(pr, pr * 0.85, pr)
			plug.position = -center * 0.55
			pnode.add_child(plug)
		_root.add_child(pnode)
		_parts.append({
			"name": String(PART_SPECS[pid]["name"]),
			"node": pnode,
			"bone": anchor_bones[pid],
			"center": center,
			"half": half,
			"scale": Vector3.ONE,
			"vel": Vector3.ZERO,
			"avel": Vector3.ZERO,
			"bounces": 0,
			"settled": false,
		})

	# Duplicate the live twin Quanzhou sabers for independent ground clatter on shatter
	_sabers.clear()
	for pair: Array in [[saber_r, "saber_r"], [saber_l, "saber_l"]]:
		var src := pair[0] as Node3D
		if src == null:
			continue
		var dup_s := src.duplicate(0) as Node3D
		dup_s.name = "Drop_" + String(pair[1])
		for ch: Node in dup_s.find_children("*", "GPUParticles3D", true, false):
			(ch as Node).queue_free()
		for ch: Node in dup_s.find_children("*", "Sprite3D", true, false):
			(ch as Node).visible = false
		_root.add_child(dup_s)
		_sabers.append({
			"name": String(pair[1]),
			"src": src,
			"node": dup_s,
			"vel": Vector3.ZERO,
			"avel": Vector3.ZERO,
			"bounces": 0,
			"settled": false,
		})

	# Carved dark-cedar joint splinters & tarnished brass puppet pins bursting from sockets
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.68, 0.50, 0.24)
	brass_mat.metallic = 0.85
	brass_mat.roughness = 0.36
	var box_m := BoxMesh.new()
	box_m.size = Vector3(0.055, 0.036, 0.20)
	var pin_m := CylinderMesh.new()
	pin_m.top_radius = 0.016
	pin_m.bottom_radius = 0.016
	pin_m.height = 0.14
	pin_m.radial_segments = 8
	_splinters.clear()
	for si: int in SPLINTER_COUNT:
		var smi := MeshInstance3D.new()
		var is_pin := (si % 3) == 0
		smi.mesh = pin_m if is_pin else box_m
		smi.material_override = brass_mat if is_pin else wood_mat
		var sc_f := randf_range(0.68, 1.42)
		smi.scale = Vector3(sc_f, sc_f * randf_range(0.7, 1.2), sc_f * randf_range(0.8, 1.55))
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(smi)
		_splinters.append({
			"node": smi,
			"vel": Vector3.ZERO,
			"avel": Vector3.ZERO,
			"half_y": 0.028 * sc_f,
			"settled": false,
		})

	built = true
	print("BOSS_SHATTER_BUILT parts=%d tris=%d ms=%.1f" % [_parts.size(), tcount, float(Time.get_ticks_usec() - t0) * 0.001])

func trigger(skel: Skeleton3D, skinned_mi: MeshInstance3D, forward_dir: Vector3, side_dir: Vector3) -> void:
	if not built or skel == null:
		return
	active = true
	_sfx_cd = 0.0
	if skinned_mi != null:
		skinned_mi.visible = false
	_root.visible = true

	var sk_xf := skel.global_transform
	var sk_sc := sk_xf.basis.get_scale()
	var fwd := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized() if forward_dir.length_squared() > 0.001 else Vector3.FORWARD
	var side := Vector3(side_dir.x, 0.0, side_dir.z).normalized() if side_dir.length_squared() > 0.001 else Vector3(-fwd.z, 0.0, fwd.x)

	# Tightly composed radial breakup velocities so all iconic puppet pieces remain legible in frame
	var impulses := {
		"head":        -fwd * 1.95 - side * 0.55 + Vector3(0.0, 3.05, 0.0),
		"torso":        fwd * 0.95 + side * 0.42 + Vector3(0.0, 2.05, 0.0),
		"pelvis":       fwd * 0.25 - side * 0.18 + Vector3(0.0, 1.15, 0.0),
		"l_upper_arm":  side * 2.25 - fwd * 0.35 + Vector3(0.0, 2.45, 0.0),
		"r_upper_arm": -side * 2.35 + fwd * 0.25 + Vector3(0.0, 2.35, 0.0),
		"l_forearm":    side * 3.15 - fwd * 1.10 + Vector3(0.0, 2.70, 0.0),
		"r_forearm":   -side * 3.05 - fwd * 0.95 + Vector3(0.0, 2.55, 0.0),
		"l_thigh":      side * 1.55 + fwd * 0.85 + Vector3(0.0, 1.45, 0.0),
		"r_thigh":     -side * 1.50 + fwd * 0.92 + Vector3(0.0, 1.40, 0.0),
		"l_shin":       side * 2.10 + fwd * 1.45 + Vector3(0.0, 1.65, 0.0),
		"r_shin":      -side * 2.05 + fwd * 1.38 + Vector3(0.0, 1.60, 0.0),
	}
	var origin_center := Vector3.ZERO
	for entry: Dictionary in _parts:
		var bi := int(entry["bone"])
		var center_l: Vector3 = entry["center"]
		var node := entry["node"] as Node3D
		var live_xf := sk_xf * skel.get_bone_global_pose(bi) * Transform3D(Basis.IDENTITY, center_l)
		node.global_transform = live_xf
		var pname := String(entry["name"])
		if pname == "torso":
			origin_center = live_xf.origin
		entry["scale"] = sk_sc
		var base_v: Vector3 = impulses.get(pname, Vector3(0.0, 1.8, 0.0))
		entry["vel"] = base_v + Vector3(randf_range(-0.32, 0.32), randf_range(-0.18, 0.24), randf_range(-0.32, 0.32))
		if pname == "head":
			entry["avel"] = Vector3(2.8, 3.6, -2.4)
		elif pname == "torso":
			entry["avel"] = Vector3(2.9, -1.2, -1.6)
		else:
			entry["avel"] = Vector3(randf_range(-6.2, 6.2), randf_range(-5.4, 5.4), randf_range(-6.2, 6.2))
		entry["bounces"] = 0
		entry["settled"] = false

	for se: Dictionary in _sabers:
		var src := se["src"] as Node3D
		var dup_s := se["node"] as Node3D
		var is_r := String(se["name"]) == "saber_r"
		var xf_s := src.global_transform
		src.visible = false
		dup_s.visible = true
		dup_s.global_transform = xf_s
		var sgn := -1.0 if is_r else 1.0
		se["vel"] = side * (sgn * 2.75) - fwd * (0.85 if is_r else 0.35) + Vector3(0.0, 2.35, 0.0)
		se["avel"] = Vector3(randf_range(2.4, 4.2), sgn * randf_range(3.2, 4.8), sgn * randf_range(1.8, 3.4))
		se["bounces"] = 0
		se["settled"] = false

	if origin_center == Vector3.ZERO:
		origin_center = sk_xf.origin + Vector3(0.0, 1.25, 0.0)
	for si: int in _splinters.size():
		var sp: Dictionary = _splinters[si]
		var smi := sp["node"] as MeshInstance3D
		var ang := (float(si) / float(SPLINTER_COUNT)) * TAU + randf_range(-0.22, 0.22)
		var rdir := Vector3(cos(ang), 0.0, sin(ang))
		smi.global_position = origin_center + rdir * randf_range(0.18, 0.58) + Vector3(0.0, randf_range(-0.48, 0.56), 0.0)
		smi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		sp["vel"] = rdir * randf_range(1.6, 4.6) + Vector3(0.0, randf_range(1.8, 4.4), 0.0)
		sp["avel"] = Vector3(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0), randf_range(-11.0, 11.0))
		sp["settled"] = false

func tick(raw_dt: float, arena_r: float) -> void:
	if not active or not built:
		return
	var dt := clampf(raw_dt, 0.001, 0.036)
	_sfx_cd = maxf(0.0, _sfx_cd - dt)
	var lim := arena_r - 0.9

	for entry: Dictionary in _parts:
		if bool(entry["settled"]):
			continue
		var node := entry["node"] as Node3D
		var vel: Vector3 = entry["vel"]
		var avel: Vector3 = entry["avel"]
		var half: Vector3 = entry["half"]
		var sc: Vector3 = entry["scale"]
		var pname := String(entry["name"])
		vel.y -= GRAVITY * dt
		var pos := node.global_position + vel * dt
		var rot_b := node.global_transform.basis.orthonormalized()
		var ang_spd := avel.length()
		if ang_spd > 0.001:
			rot_b = Basis(avel / ang_spd, ang_spd * dt) * rot_b
			rot_b = rot_b.orthonormalized()
		var hx := half.x * sc.x
		var hy := half.y * sc.y
		var hz := half.z * sc.z
		var eff_y := (absf(rot_b.x.y) * hx + absf(rot_b.y.y) * hy + absf(rot_b.z.y) * hz) * (0.72 if pname == "torso" else 0.66)
		var min_y := maxf(0.055, eff_y)
		if pos.y <= min_y:
			pos.y = min_y
			if vel.y < -1.25:
				vel.y = -vel.y * (0.32 if pname == "head" else 0.24)
				vel.x *= 0.64
				vel.z *= 0.64
				avel *= 0.56
				entry["bounces"] = int(entry["bounces"]) + 1
				if _sfx != null and _sfx_cd <= 0.0:
					_sfx_cd = 0.058
					if pname == "torso":
						_sfx.play("boss_slam", 1.2, 0.05, 0.84)
					else:
						_sfx.play("boss_step", -1.2, 0.14, 1.32 if pname == "head" else randf_range(1.42, 1.98))
			else:
				vel.y = 0.0
				vel.x *= exp(-7.2 * dt)
				vel.z *= exp(-7.2 * dt)
				avel *= exp(-8.5 * dt)
				# Gently lay elongated limb pieces flat onto the stone flagstones once rolling dies down
				if pname != "head" and hy >= maxf(hx, hz) * 1.15:
					var axis_y := rot_b.y.normalized()
					if absf(axis_y.y) > 0.16:
						var flat_y := Vector3(axis_y.x, 0.0, axis_y.z)
						flat_y = flat_y.normalized() if flat_y.length_squared() > 0.001 else Vector3.RIGHT
						var q_fix := Quaternion(axis_y, flat_y)
						rot_b = (Basis(Quaternion.IDENTITY.slerp(q_fix, 1.0 - exp(-9.0 * dt))) * rot_b).orthonormalized()
				if Vector2(vel.x, vel.z).length() < 0.06 and avel.length() < 0.18 and int(entry["bounces"]) >= 1:
					vel = Vector3.ZERO
					avel = Vector3.ZERO
					entry["settled"] = true
		var p2 := Vector2(pos.x, pos.z)
		if p2.length() > lim:
			p2 = p2.normalized() * lim
			pos.x = p2.x
			pos.z = p2.y
			vel.x *= -0.35
			vel.z *= -0.35
		node.global_transform = Transform3D(rot_b.scaled(sc), pos)
		entry["vel"] = vel
		entry["avel"] = avel

	for se: Dictionary in _sabers:
		if bool(se["settled"]):
			continue
		var node := se["node"] as Node3D
		var vel: Vector3 = se["vel"]
		var avel: Vector3 = se["avel"]
		var sc_s := node.global_transform.basis.get_scale()
		vel.y -= GRAVITY * dt
		var pos := node.global_position + vel * dt
		var rot_b := node.global_transform.basis.orthonormalized()
		var ang_spd := avel.length()
		if ang_spd > 0.001:
			rot_b = Basis(avel / ang_spd, ang_spd * dt) * rot_b
			rot_b = rot_b.orthonormalized()
		if pos.y <= 0.048:
			pos.y = 0.048
			# Tip blade axis (+Y in weapon-quanzhou-saber.glb) flat across the flagstones
			var by := rot_b.y.normalized()
			var flat := Vector3(by.x, 0.0, by.z)
			flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.RIGHT
			var q_lay := Quaternion(by, flat)
			rot_b = (Basis(Quaternion.IDENTITY.slerp(q_lay, 1.0 - exp(-14.0 * dt))) * rot_b).orthonormalized()
			if vel.y < -1.15:
				vel.y = -vel.y * 0.22
				vel.x *= 0.56
				vel.z *= 0.56
				avel *= 0.35
				se["bounces"] = int(se["bounces"]) + 1
				if _sfx != null:
					_sfx.play("parry_perfect", -2.5, 0.06, 1.18 if String(se["name"]) == "saber_r" else 1.04)
			else:
				vel.y = 0.0
				vel.x *= exp(-8.5 * dt)
				vel.z *= exp(-8.5 * dt)
				avel *= exp(-10.0 * dt)
				if absf(rot_b.y.y) < 0.08 and Vector2(vel.x, vel.z).length() < 0.05 and avel.length() < 0.15:
					vel = Vector3.ZERO
					avel = Vector3.ZERO
					se["settled"] = true
		var s2 := Vector2(pos.x, pos.z)
		if s2.length() > lim:
			s2 = s2.normalized() * lim
			pos.x = s2.x
			pos.z = s2.y
		node.global_transform = Transform3D(rot_b.scaled(sc_s), pos)
		se["vel"] = vel
		se["avel"] = avel

	for sp: Dictionary in _splinters:
		if bool(sp["settled"]):
			continue
		var smi := sp["node"] as MeshInstance3D
		var vel: Vector3 = sp["vel"]
		var avel: Vector3 = sp["avel"]
		var hy: float = float(sp["half_y"])
		vel.y -= GRAVITY * dt
		var pos := smi.global_position + vel * dt
		smi.rotation += avel * dt
		if pos.y <= hy:
			pos.y = hy
			if vel.y < -0.9:
				vel.y = -vel.y * 0.34
				vel.x *= 0.62
				vel.z *= 0.62
				avel *= 0.55
			else:
				vel = Vector3.ZERO
				avel = Vector3.ZERO
				sp["settled"] = true
		smi.global_position = pos
		sp["vel"] = vel
		sp["avel"] = avel

func reset(skinned_mi: MeshInstance3D) -> void:
	active = false
	if _root != null:
		_root.visible = false
	if skinned_mi != null:
		skinned_mi.visible = true
	for se: Dictionary in _sabers:
		var src := se["src"] as Node3D
		if src != null:
			src.visible = true
		var dup_s := se["node"] as Node3D
		if dup_s != null:
			dup_s.visible = false

func get_part_count() -> int:
	return _parts.size()
