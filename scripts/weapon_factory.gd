class_name WeaponFactory
extends RefCounted

static func find_bone_idx(skel: Skeleton3D, suffix_lower: String) -> int:
	if skel == null:
		return -1
	for i in skel.get_bone_count():
		var bname := skel.get_bone_name(i).to_lower()
		var clean := ""
		for ch in bname:
			if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
				clean += ch
		if clean.ends_with(suffix_lower):
			return i
	return -1

static func compute_model_bounds(root: Node3D) -> AABB:
	var combined := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh != null:
			var aabb := (n as MeshInstance3D).get_aabb()
			var xform := root.global_transform.affine_inverse() * (n as Node3D).global_transform
			var t_aabb := xform * aabb
			if not has_any:
				combined = t_aabb
				has_any = true
			else:
				combined = combined.merge(t_aabb)
		for child in n.get_children():
			stack.append(child)
	return combined if has_any else AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 1.8, 0.6))

static func load_normalized_weapon(glb_path: String, target_len: float, grip_ratio := 0.24, mirror_x := false, glow_tint := Color(0, 0, 0, 0)) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		return null
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	var holder := Node3D.new()
	holder.add_child(inst)
	var aabb := _local_mesh_aabb(inst, Transform3D.IDENTITY)
	var h := maxf(0.001, aabb.size.y)
	var sc := target_len / h
	var center := aabb.get_center()
	inst.scale = Vector3(-sc if mirror_x else sc, sc, sc)
	inst.position = Vector3(
		(center.x if mirror_x else -center.x) * sc,
		-(aabb.position.y + aabb.size.y * grip_ratio) * sc,
		-center.z * sc
	)
	_tune_weapon_materials(inst, glow_tint)
	return holder

static func _local_mesh_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var xf := parent_xform
	if node is Node3D:
		xf = parent_xform * (node as Node3D).transform
	var box := AABB()
	var init := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		box = xf * (node as MeshInstance3D).mesh.get_aabb()
		init = true
	for c in node.get_children():
		var cb := _local_mesh_aabb(c, xf)
		if cb.size.length_squared() > 0.0:
			box = cb if not init else box.merge(cb)
			init = true
	return box

static func _tune_weapon_materials(node: Node, glow_tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var m := mi.mesh
		if m != null:
			for s in m.get_surface_count():
				var sm := mi.get_active_material(s)
				if sm is StandardMaterial3D:
					var dup := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.albedo_color = Color(0.58, 0.53, 0.48)
					dup.metallic = 0.28
					dup.roughness = 0.74
					dup.metallic_specular = 0.20
					dup.emission_enabled = false
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_tune_weapon_materials(c, glow_tint)

static func build_fallback_staff() -> Node3D:
	var g := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.16, 0.10, 0.07)
	wood.roughness = 0.68
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.76, 0.58, 0.28)
	bronze.metallic = 0.88
	bronze.roughness = 0.28
	bronze.emission_enabled = true
	bronze.emission = Color(0.95, 0.62, 0.22)
	bronze.emission_energy_multiplier = 0.6

	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.026
	cm.bottom_radius = 0.030
	cm.height = 2.25
	shaft.mesh = cm
	shaft.material_override = wood
	shaft.position.y = 0.42
	g.add_child(shaft)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.18
	tm.outer_radius = 0.23
	ring.mesh = tm
	ring.material_override = bronze
	ring.rotation.x = PI * 0.5
	ring.scale = Vector3(0.78, 1.0, 1.25)
	ring.position.y = 1.78
	g.add_child(ring)
	return g

static func build_fallback_blade(ember_color: Color, length := 1.48) -> Node3D:
	var g := Node3D.new()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.22, 0.20, 0.19)
	iron.metallic = 0.9
	iron.roughness = 0.24
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(1.0, 0.88, 0.66)
	edge.emission_enabled = true
	edge.emission = ember_color
	edge.emission_energy_multiplier = 2.4

	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.024
	gm.bottom_radius = 0.028
	gm.height = 0.34
	grip.mesh = gm
	grip.material_override = iron
	grip.position.y = -0.14
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.026, length, 0.14)
	blade.mesh = bm
	blade.material_override = iron
	blade.position = Vector3(0.0, length * 0.5, 0.02)
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.032, length * 0.98, 0.032)
	strip.mesh = sm
	strip.material_override = edge
	strip.position = Vector3(0.0, length * 0.5, 0.095)
	g.add_child(grip)
	g.add_child(blade)
	g.add_child(strip)
	return g

static func make_slash_ribbon(slash_tex: Texture2D, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 0.72
	cm.height = height
	cm.radial_segments = 28
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = slash_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.0)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	return mi

static func slice_animation(src: Animation, u_start: float, u_end: float, loop_mode: Animation.LoopMode) -> Animation:
	var t0 := clampf(u_start, 0.0, 0.99) * src.length
	var t1 := clampf(u_end, u_start + 0.02, 1.0) * src.length
	var dst := Animation.new()
	dst.length = maxf(0.05, t1 - t0)
	dst.step = src.step
	dst.loop_mode = loop_mode
	for ti in src.get_track_count():
		var ttype := src.track_get_type(ti)
		var nt := dst.add_track(ttype)
		dst.track_set_path(nt, src.track_get_path(ti))
		dst.track_set_interpolation_type(nt, src.track_get_interpolation_type(ti))
		dst.track_set_interpolation_loop_wrap(nt, src.track_get_interpolation_loop_wrap(ti))
		var kc := src.track_get_key_count(ti)
		if kc == 0:
			continue
		for ki in kc:
			var kt := src.track_get_key_time(ti, ki)
			if kt >= t0 - 0.0005 and kt <= t1 + 0.0005:
				var tr := src.track_get_key_transition(ti, ki)
				match ttype:
					Animation.TYPE_POSITION_3D:
						dst.position_track_insert_key(nt, clampf(kt - t0, 0.0, dst.length), src.position_track_interpolate(ti, kt))
					Animation.TYPE_ROTATION_3D:
						dst.rotation_track_insert_key(nt, clampf(kt - t0, 0.0, dst.length), src.rotation_track_interpolate(ti, kt))
					Animation.TYPE_SCALE_3D:
						dst.scale_track_insert_key(nt, clampf(kt - t0, 0.0, dst.length), src.scale_track_interpolate(ti, kt))
					_:
						dst.track_insert_key(nt, clampf(kt - t0, 0.0, dst.length), src.track_get_key_value(ti, ki), tr)
		# Guarantee exact start & end boundary poses when source keyframes straddle t0/t1
		if dst.track_get_key_count(nt) == 0 or dst.track_get_key_time(nt, 0) > 0.015:
			match ttype:
				Animation.TYPE_POSITION_3D:
					dst.position_track_insert_key(nt, 0.0, src.position_track_interpolate(ti, t0))
				Animation.TYPE_ROTATION_3D:
					dst.rotation_track_insert_key(nt, 0.0, src.rotation_track_interpolate(ti, t0))
				Animation.TYPE_SCALE_3D:
					dst.scale_track_insert_key(nt, 0.0, src.scale_track_interpolate(ti, t0))
		if dst.track_get_key_time(nt, dst.track_get_key_count(nt) - 1) < dst.length - 0.015:
			match ttype:
				Animation.TYPE_POSITION_3D:
					dst.position_track_insert_key(nt, dst.length, src.position_track_interpolate(ti, t1))
				Animation.TYPE_ROTATION_3D:
					dst.rotation_track_insert_key(nt, dst.length, src.rotation_track_interpolate(ti, t1))
				Animation.TYPE_SCALE_3D:
					dst.scale_track_insert_key(nt, dst.length, src.scale_track_interpolate(ti, t1))
		if ttype == Animation.TYPE_ROTATION_3D:
			var nkc := dst.track_get_key_count(nt)
			var prev_q := Quaternion.IDENTITY
			for ki in nkc:
				var q: Quaternion = dst.track_get_key_value(nt, ki)
				if ki > 0 and prev_q.dot(q) < 0.0:
					q = -q
					dst.track_set_key_value(nt, ki, q)
				prev_q = q
	return dst

static func _swap_lr_name(bname: String) -> String:
	if bname.find("Left") != -1:
		return bname.replace("Left", "Right")
	if bname.find("Right") != -1:
		return bname.replace("Right", "Left")
	if bname.find("left") != -1:
		return bname.replace("left", "right")
	if bname.find("right") != -1:
		return bname.replace("right", "left")
	return bname

static func mirror_animation(src: Animation, skel: Skeleton3D, fps := 30.0) -> Animation:
	# Exact rest-pose-invariant midsagittal (X=0) quaternion mirror preserving full native motion-capture dynamics
	if src == null or skel == null:
		return src
	var bc := skel.get_bone_count()
	if bc <= 0:
		return src

	var parents: PackedInt32Array = PackedInt32Array()
	var mirror_idx: PackedInt32Array = PackedInt32Array()
	var src_rot_tr: PackedInt32Array = PackedInt32Array()
	var src_pos_tr: PackedInt32Array = PackedInt32Array()
	var rest_l: Array[Quaternion] = []
	var rest_g: Array[Quaternion] = []
	var rest_g_inv: Array[Quaternion] = []
	parents.resize(bc)
	mirror_idx.resize(bc)
	src_rot_tr.resize(bc)
	src_pos_tr.resize(bc)
	rest_l.resize(bc)
	rest_g.resize(bc)
	rest_g_inv.resize(bc)
	for i in bc:
		parents[i] = skel.get_bone_parent(i)
		var bname := skel.get_bone_name(i)
		var mi := skel.find_bone(_swap_lr_name(bname))
		mirror_idx[i] = mi if mi >= 0 else i
		src_rot_tr[i] = -1
		src_pos_tr[i] = -1
		rest_l[i] = skel.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()

	var order: PackedInt32Array = PackedInt32Array()
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(bc)
	while order.size() < bc:
		var progressed := false
		for i in bc:
			if visited[i] == 1:
				continue
			var p := parents[i]
			if p < 0 or visited[p] == 1:
				visited[i] = 1
				order.append(i)
				progressed = true
		if not progressed:
			break
	for i in order:
		var p := parents[i]
		rest_g[i] = (rest_g[p] * rest_l[i]).normalized() if p >= 0 else rest_l[i]
		rest_g_inv[i] = rest_g[i].inverse()

	var node_prefix := ""
	for ti in src.get_track_count():
		var np := src.track_get_path(ti)
		if np.get_subname_count() <= 0:
			continue
		var bsub := String(np.get_concatenated_subnames())
		var bi := skel.find_bone(bsub)
		if bi < 0:
			continue
		if node_prefix == "":
			node_prefix = String(np.get_concatenated_names())
		var tt := src.track_get_type(ti)
		if tt == Animation.TYPE_ROTATION_3D:
			src_rot_tr[bi] = ti
		elif tt == Animation.TYPE_POSITION_3D:
			src_pos_tr[bi] = ti

	var dst := Animation.new()
	dst.length = src.length
	dst.step = 1.0 / maxf(15.0, fps)
	dst.loop_mode = src.loop_mode

	var dst_rot_tr: PackedInt32Array = PackedInt32Array()
	var dst_pos_tr: PackedInt32Array = PackedInt32Array()
	var prev_q: Array[Quaternion] = []
	dst_rot_tr.resize(bc)
	dst_pos_tr.resize(bc)
	prev_q.resize(bc)
	for i in bc:
		dst_rot_tr[i] = -1
		dst_pos_tr[i] = -1
		prev_q[i] = Quaternion.IDENTITY
		var mi := mirror_idx[i]
		var tpath := NodePath("%s:%s" % [node_prefix, skel.get_bone_name(i)])
		if src_rot_tr[mi] >= 0 or src_rot_tr[i] >= 0:
			var nt := dst.add_track(Animation.TYPE_ROTATION_3D)
			dst.track_set_path(nt, tpath)
			dst.track_set_interpolation_type(nt, Animation.INTERPOLATION_LINEAR)
			dst_rot_tr[i] = nt
		if parents[i] < 0 and src_pos_tr[mi] >= 0:
			var pt := dst.add_track(Animation.TYPE_POSITION_3D)
			dst.track_set_path(pt, tpath)
			dst.track_set_interpolation_type(pt, Animation.INTERPOLATION_LINEAR)
			dst_pos_tr[i] = pt

	var steps := maxi(2, int(round(src.length * fps)))
	var g_src: Array[Quaternion] = []
	var d_src: Array[Quaternion] = []
	var g_dst: Array[Quaternion] = []
	g_src.resize(bc)
	d_src.resize(bc)
	g_dst.resize(bc)
	for si in range(steps + 1):
		var t := (float(si) / float(steps)) * src.length
		for i in order:
			var rt := src_rot_tr[i]
			var ql := src.rotation_track_interpolate(rt, t).normalized() if rt >= 0 else rest_l[i]
			var p := parents[i]
			var gs := (g_src[p] * ql).normalized() if p >= 0 else ql
			g_src[i] = gs
			d_src[i] = (gs * rest_g_inv[i]).normalized()
		for i in order:
			var ds := d_src[mirror_idx[i]]
			# Conjugate model-space delta rotation across the X=0 plane: (x, -y, -z, w)
			var dd := Quaternion(ds.x, -ds.y, -ds.z, ds.w)
			var gd := (dd * rest_g[i]).normalized()
			g_dst[i] = gd
			var nt := dst_rot_tr[i]
			if nt >= 0:
				var p := parents[i]
				var qd := (g_dst[p].inverse() * gd).normalized() if p >= 0 else gd
				if si > 0 and prev_q[i].dot(qd) < 0.0:
					qd = -qd
				prev_q[i] = qd
				dst.rotation_track_insert_key(nt, t, qd)
			var pt := dst_pos_tr[i]
			if pt >= 0:
				var ps := src.position_track_interpolate(src_pos_tr[mirror_idx[i]], t)
				dst.position_track_insert_key(pt, t, Vector3(-ps.x, ps.y, ps.z))
	return dst
