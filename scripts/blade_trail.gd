class_name BladeTrail
extends MeshInstance3D

# True world-space weapon-tip-to-base Catmull-Rom smooth ribbon trail shaded with ink/ember dissolution
const MAX_POINTS := 18
const SUBDIV := 4

var base_marker: Node3D
var tip_marker: Node3D
var trail_lifetime := 0.21
var emitting := false

var _im: ImmediateMesh
var _mat: ShaderMaterial
var _samples: Array[Dictionary] = [] # {tip: Vector3, base: Vector3, age: float}

func setup(base_m: Node3D, tip_m: Node3D, core_col: Color, edge_col: Color, lifetime := 0.21) -> void:
	base_marker = base_m
	tip_marker = tip_m
	trail_lifetime = lifetime
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16.0
	process_priority = 50

	_im = ImmediateMesh.new()
	mesh = _im
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/blade_trail.gdshader")
	_mat.set_shader_parameter("core_color", core_col)
	_mat.set_shader_parameter("edge_color", edge_col)
	_mat.set_shader_parameter("ink_color", Color(0.025, 0.012, 0.010))
	_mat.set_shader_parameter("opacity", 0.90)
	_mat.set_shader_parameter("heat", 1.0)
	material_override = _mat

func set_palette(core_col: Color, edge_col: Color, heat := 1.0, opacity := 0.90) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("core_color", core_col)
	_mat.set_shader_parameter("edge_color", edge_col)
	_mat.set_shader_parameter("heat", heat)
	_mat.set_shader_parameter("opacity", opacity)

func clear() -> void:
	_samples.clear()
	if _im:
		_im.clear_surfaces()

func seed_arc(center: Vector3, radius_in: float, radius_out: float, yaw_start: float, yaw_end: float, height_y: float, tilt: float) -> void:
	# Helper to inject an organic swept blade ribbon arc cleanly if triggered mid-swing
	_samples.clear()
	var count := 12
	for i in count:
		var u := float(i) / float(count - 1) # 0 = newest, 1 = tail
		var ang := lerpf(yaw_end, yaw_start, u)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var dy := sin((u - 0.5) * PI) * tilt
		_samples.append({
			"tip": center + dir * radius_out + Vector3(0.0, height_y + dy, 0.0),
			"base": center + dir * radius_in + Vector3(0.0, height_y + dy * 0.45, 0.0),
			"age": u * trail_lifetime * 0.72,
		})
	_rebuild_mesh()

func _process(dt: float) -> void:
	for i in range(_samples.size() - 1, -1, -1):
		_samples[i]["age"] = float(_samples[i]["age"]) + dt
		if float(_samples[i]["age"]) >= trail_lifetime:
			_samples.remove_at(i)

	if emitting and is_instance_valid(base_marker) and is_instance_valid(tip_marker):
		var tp := tip_marker.global_position
		var bp := base_marker.global_position
		var should_add := _samples.is_empty() or tp.distance_to(_samples[0]["tip"] as Vector3) > 0.035
		if should_add:
			_samples.push_front({"tip": tp, "base": bp, "age": 0.0})
			while _samples.size() > MAX_POINTS:
				_samples.pop_back()

	_rebuild_mesh()

func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _rebuild_mesh() -> void:
	if _im == null:
		return
	_im.clear_surfaces()
	var n := _samples.size()
	if n < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var total_segs := (n - 1) * SUBDIV
	for i in n - 1:
		var i0 := maxi(0, i - 1)
		var i1 := i
		var i2 := i + 1
		var i3 := mini(n - 1, i + 2)
		var steps := SUBDIV + (1 if i == n - 2 else 0)
		for s in steps:
			var f := float(s) / float(SUBDIV)
			var tp := _catmull(_samples[i0]["tip"], _samples[i1]["tip"], _samples[i2]["tip"], _samples[i3]["tip"], f)
			var bp := _catmull(_samples[i0]["base"], _samples[i1]["base"], _samples[i2]["base"], _samples[i3]["base"], f)
			var age_val := lerpf(float(_samples[i1]["age"]), float(_samples[i2]["age"]), f)
			var u := clampf(maxf(age_val / maxf(0.01, trail_lifetime), float(i * SUBDIV + s) / maxf(1.0, float(total_segs)) * 0.85), 0.0, 1.0)
			_im.surface_set_uv(Vector2(u, 0.0))
			_im.surface_add_vertex(tp)
			_im.surface_set_uv(Vector2(u, 1.0))
			_im.surface_add_vertex(bp)
	_im.surface_end()
