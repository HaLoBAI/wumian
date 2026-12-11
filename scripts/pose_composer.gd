class_name PoseComposer
extends RefCounted

# Character-space procedural martial pose layer (+X = character left, +Y = up, +Z = forward).
# Runs post-AnimationPlayer with smooth blending so any Mixamo rig (52- or 69-bone) holds clean,
# anatomically grounded opera & wuxia silhouettes regardless of differing bone local roll axes.

static func rotate_bone_model(skel: Skeleton3D, bi: int, euler_deg: Vector3, weight: float) -> void:
	if skel == null or bi < 0 or weight <= 0.001:
		return
	var w := clampf(weight, 0.0, 1.0)
	var parent_idx := skel.get_bone_parent(bi)
	var p_basis := skel.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var cur_g := skel.get_bone_global_pose(bi).basis.orthonormalized()
	var delta_m := Basis.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)), EULER_ORDER_YXZ)
	var target_g := (delta_m * cur_g).orthonormalized()
	var target_local := (p_basis.inverse() * target_g).get_rotation_quaternion()
	var cur_local := skel.get_bone_pose_rotation(bi)
	skel.set_bone_pose_rotation(bi, cur_local.slerp(target_local, w))

static func aim_bone_dir(skel: Skeleton3D, bi: int, child_bi: int, target_dir_model: Vector3, weight: float, twist_deg := 0.0) -> void:
	if skel == null or bi < 0 or child_bi < 0 or weight <= 0.001:
		return
	if target_dir_model.length_squared() < 1e-6:
		return
	var w := clampf(weight, 0.0, 1.0)
	var g_self := skel.get_bone_global_pose(bi)
	var g_child := skel.get_bone_global_pose(child_bi)
	var cur_dir := g_child.origin - g_self.origin
	if cur_dir.length_squared() < 1e-6:
		return
	cur_dir = cur_dir.normalized()
	var dst_dir := target_dir_model.normalized()
	var swing_m := Quaternion(cur_dir, dst_dir)
	var twist_m := Quaternion(dst_dir, deg_to_rad(twist_deg)) if absf(twist_deg) > 0.01 else Quaternion.IDENTITY
	var delta_m := Basis(twist_m * swing_m)
	var parent_idx := skel.get_bone_parent(bi)
	var p_basis := skel.get_bone_global_pose(parent_idx).basis.orthonormalized() if parent_idx >= 0 else Basis.IDENTITY
	var target_g := (delta_m * g_self.basis.orthonormalized()).orthonormalized()
	var target_local := (p_basis.inverse() * target_g).get_rotation_quaternion()
	var cur_local := skel.get_bone_pose_rotation(bi)
	skel.set_bone_pose_rotation(bi, cur_local.slerp(target_local, w))

static func aim_arm(skel: Skeleton3D, arm_bi: int, fore_bi: int, hand_bi: int, upper_dir: Vector3, fore_dir: Vector3, weight: float, upper_twist := 0.0, fore_twist := 0.0) -> void:
	if weight <= 0.001:
		return
	aim_bone_dir(skel, arm_bi, fore_bi, upper_dir, weight, upper_twist)
	aim_bone_dir(skel, fore_bi, hand_bi, fore_dir, weight, fore_twist)

static func solve_two_bone_ik(skel: Skeleton3D, root_bi: int, mid_bi: int, tip_bi: int, target_model: Vector3, pole_hint_model: Vector3, weight: float, upper_twist := 0.0, fore_twist := 0.0) -> void:
	## Closed-form analytic law-of-cosines 2-bone limb IK in skeleton model space (+X left, +Y up, +Z forward).
	if skel == null or root_bi < 0 or mid_bi < 0 or tip_bi < 0 or weight <= 0.001:
		return
	var p_root := skel.get_bone_global_pose(root_bi).origin
	var p_mid := skel.get_bone_global_pose(mid_bi).origin
	var p_tip := skel.get_bone_global_pose(tip_bi).origin
	var l1 := p_root.distance_to(p_mid)
	var l2 := p_mid.distance_to(p_tip)
	if l1 < 1e-4 or l2 < 1e-4:
		return
	var to_t := target_model - p_root
	var dist := to_t.length()
	if dist < 1e-4:
		return
	var dir := to_t / dist
	# Keep a subtle safety margin below full extension so elbows stay athletic and never pop straight
	var min_d := absf(l1 - l2) + 0.025
	var max_d := (l1 + l2) * 0.988
	var d := clampf(dist, min_d, max_d)
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var bend := pole_hint_model - dir * pole_hint_model.dot(dir)
	if bend.length_squared() < 1e-5:
		bend = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	bend = bend.normalized()
	var upper_dir := (dir * cos_a + bend * sin_a).normalized()
	var elbow_pos := p_root + upper_dir * l1
	var end_pos := p_root + dir * d
	var fore_dir := (end_pos - elbow_pos).normalized()
	aim_arm(skel, root_bi, mid_bi, tip_bi, upper_dir, fore_dir, weight, upper_twist, fore_twist)
