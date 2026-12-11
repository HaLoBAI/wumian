class_name MarionetteSnare
extends Node3D

# Physically-lit 3D PBR entrapment visuals for Boss Zhang's signature ultimate (悬丝天罗 · 提魂斩):
# - ambientCG CC0 Rope001 volumetric braided hemp & dark dried-cinnabar ritual cables (Color + NormalGL + Roughness)
# - Photographed seamless tattered antique raw-silk & funeral hemp-gauze shroud/curtain veil w/ subsurface torch backlighting
# - Driven angled dark-bronze ritual stakes (镇魂勾桩) & draped perimeter swag ropes casting real shadows on the lotus floor
# - Form-fitting pinched cloth shroud + 9 tight braided rope coils + hanging frayed tails wrapping Puzu when hoisted

const STAKE_COUNT := 8

var _cage_root: Node3D
var _cage_veil_mat: ShaderMaterial
var _cage_inner_mat: ShaderMaterial
var _cage_stakes: Array[Node3D] = []
var _cage_cross_group: Node3D
var _cage_base_r := 4.0

var _grab_root: Node3D
var _grab_veil_mat: ShaderMaterial
var _grab_tails: Array[Node3D] = []

var _lane_root: Node3D
var _lane_cable: MeshInstance3D
var _lane_streamer: MeshInstance3D
var _lane_streamer_mat: ShaderMaterial

var _mat_hemp: StandardMaterial3D
var _mat_cinnabar_rope: StandardMaterial3D
var _mat_bronze: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _shader_veil: Shader

var _clock := 0.0
var _warmup_frames := 2

func _ready() -> void:
	_init_materials()
	_build_cage()
	_build_grab_cocoon()
	_build_lane_rig()
	# Pre-compile PBR cocoon veil & cinnabar/hemp rope pipelines on the first 2 startup frames
	var spot := Vector3(0.0, 0.35, -3.8)
	for r in [_cage_root, _grab_root, _lane_root]:
		r.global_position = spot
		r.scale = Vector3.ONE * 0.001
		r.visible = true
	_warmup_frames = 2

func _process(_dt: float) -> void:
	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames == 0:
			hide_all()
			for r in [_cage_root, _grab_root, _lane_root]:
				r.scale = Vector3.ONE

func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

func _init_materials() -> void:
	var r_col := _load_tex("res://assets/textures/snare/rope_color.jpg")
	var r_nor := _load_tex("res://assets/textures/snare/rope_normal.jpg")
	var r_rgh := _load_tex("res://assets/textures/snare/rope_rough.jpg")

	_mat_hemp = StandardMaterial3D.new()
	_mat_hemp.albedo_texture = r_col
	_mat_hemp.albedo_color = Color(0.68, 0.58, 0.44)
	_mat_hemp.normal_enabled = r_nor != null
	_mat_hemp.normal_texture = r_nor
	_mat_hemp.normal_scale = 1.65
	_mat_hemp.roughness_texture = r_rgh
	_mat_hemp.roughness = 0.90
	_mat_hemp.metallic = 0.02
	_mat_hemp.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# Secondary photographed weathered Chinese temple braided hemp rope laced with faded dark cinnabar ritual silk thread
	var cr_col := _load_tex("res://assets/textures/snare/cinnabar_rope_color.jpg")
	var cr_nor := _load_tex("res://assets/textures/snare/cinnabar_rope_normal.png")
	var cr_rgh := _load_tex("res://assets/textures/snare/cinnabar_rope_rough.png")
	_mat_cinnabar_rope = StandardMaterial3D.new()
	_mat_cinnabar_rope.albedo_texture = cr_col if cr_col else r_col
	_mat_cinnabar_rope.albedo_color = Color(0.92, 0.86, 0.80) if cr_col else Color(0.46, 0.14, 0.10)
	_mat_cinnabar_rope.normal_enabled = (cr_nor != null) or (r_nor != null)
	_mat_cinnabar_rope.normal_texture = cr_nor if cr_nor else r_nor
	_mat_cinnabar_rope.normal_scale = 1.95
	_mat_cinnabar_rope.roughness_texture = cr_rgh if cr_rgh else r_rgh
	_mat_cinnabar_rope.roughness = 0.88
	_mat_cinnabar_rope.metallic = 0.02
	_mat_cinnabar_rope.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.15, 0.13, 0.12)
	_mat_iron.metallic = 0.82
	_mat_iron.roughness = 0.54

	_mat_bronze = StandardMaterial3D.new()
	_mat_bronze.albedo_color = Color(0.56, 0.43, 0.23)
	_mat_bronze.metallic = 0.86
	_mat_bronze.roughness = 0.40

	_shader_veil = load("res://shaders/silk_veil_cage.gdshader") as Shader

func _make_veil_mat(uv_s: Vector2, opacity: float, cut_bias: float, sway: float, is_wrap: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader_veil
	m.set_shader_parameter("cocoon_tex", _load_tex("res://assets/textures/snare/cocoon_albedo_alpha.png"))
	m.set_shader_parameter("cocoon_norm", _load_tex("res://assets/textures/snare/cocoon_normal.png"))
	m.set_shader_parameter("cocoon_rough", _load_tex("res://assets/textures/snare/cocoon_rough.png"))
	m.set_shader_parameter("hessian_norm", _load_tex("res://assets/textures/snare/hessian_normal.jpg"))
	m.set_shader_parameter("uv_scale", uv_s)
	m.set_shader_parameter("detail_scale", 3.2 if is_wrap else 4.2)
	m.set_shader_parameter("tint_col", Color(0.68, 0.65, 0.58) if is_wrap else Color(0.62, 0.60, 0.55))
	m.set_shader_parameter("stain_col", Color(0.18, 0.032, 0.026))
	m.set_shader_parameter("opacity_scale", opacity)
	m.set_shader_parameter("alpha_cut_bias", cut_bias)
	m.set_shader_parameter("sway_amp", sway)
	m.set_shader_parameter("drop_progress", 1.0)
	m.set_shader_parameter("height_fade_start", 4.8)
	m.set_shader_parameter("height_fade_end", 12.2)
	m.set_shader_parameter("stain_height", 0.92)
	m.set_shader_parameter("rim_fade", 0.46)
	m.set_shader_parameter("is_cocoon_wrap", 1.0 if is_wrap else 0.0)
	return m

# Builds a UV-unwrapped cylindrical twisted-rope volumetric tube mesh along an arbitrary 3D polyline
func _build_tube_mesh(pts: PackedVector3Array, r_start: float, r_end: float, sides := 7, uv_tile_per_m := 2.6, closed_loop := false) -> ArrayMesh:
	var n := pts.size()
	if n < 2:
		return ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var norms: Array[PackedVector3Array] = []
	var v_coords: PackedFloat32Array = PackedFloat32Array()
	var dist := 0.0
	var prev_u := Vector3.RIGHT
	for i in n:
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		v_coords.append(dist * uv_tile_per_m)
		var p_prev := pts[n - 2] if (closed_loop and i == 0) else pts[maxi(0, i - 1)]
		var p_next := pts[1] if (closed_loop and i == n - 1) else pts[mini(n - 1, i + 1)]
		var tang := (p_next - p_prev)
		tang = tang.normalized() if tang.length_squared() > 1e-6 else Vector3.UP
		if i == 0:
			var ref := Vector3.UP if absf(tang.y) < 0.92 else Vector3.RIGHT
			prev_u = tang.cross(ref).normalized()
		else:
			var proj := prev_u - tang * prev_u.dot(tang)
			if proj.length_squared() > 1e-6:
				prev_u = proj.normalized()
		var bv := tang.cross(prev_u).normalized()
		var u_frac := float(i) / float(n - 1)
		var rad := lerpf(r_start, r_end, u_frac)
		var ring := PackedVector3Array()
		var nring := PackedVector3Array()
		ring.resize(sides + 1)
		nring.resize(sides + 1)
		for s in range(sides + 1):
			var a := (float(s) / float(sides)) * TAU
			var dir := prev_u * cos(a) + bv * sin(a)
			# Subtle 3-strand rope lump silhouette modulation so thick ropes read braided even on shadow edge
			var braid_bump := 1.0 + 0.11 * sin(a * 3.0 + dist * 24.0)
			ring[s] = pts[i] + dir * (rad * braid_bump)
			nring[s] = dir
		rings.append(ring)
		norms.append(nring)

	for i in range(n - 1):
		var r0 := rings[i]
		var r1 := rings[i + 1]
		var n0 := norms[i]
		var n1 := norms[i + 1]
		var v0 := v_coords[i]
		var v1 := v_coords[i + 1]
		for s in sides:
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			# Clockwise front-face outward winding for Godot 4
			st.set_normal(n0[s]); st.set_uv(Vector2(u0, v0)); st.add_vertex(r0[s])
			st.set_normal(n0[s + 1]); st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[s + 1])
			st.set_normal(n1[s]); st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[s])
			st.set_normal(n0[s + 1]); st.set_uv(Vector2(u1, v0)); st.add_vertex(r0[s + 1])
			st.set_normal(n1[s + 1]); st.set_uv(Vector2(u1, v1)); st.add_vertex(r1[s + 1])
			st.set_normal(n1[s]); st.set_uv(Vector2(u0, v1)); st.add_vertex(r1[s])
	st.generate_tangents()
	return st.commit()

func _add_tube(parent: Node3D, pts: PackedVector3Array, r0: float, r1: float, mat: Material, sides := 7, tile := 2.6, closed := false, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _build_tube_mesh(pts, r0, r1, sides, tile, closed)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_hourglass_veil(base_r: float, top_r: float, height: float, twist_rad: float, flute_depth: float, u_segs := 56, v_segs := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	for iv in range(v_segs + 1):
		var v := float(iv) / float(v_segs)
		var y := v * height
		# Graceful inward hourglass draw pulled upward into the temple rafters
		var env_r := lerpf(base_r, top_r, pow(v, 0.74)) - sin(v * PI) * (base_r * 0.09)
		var row := PackedVector3Array()
		row.resize(u_segs + 1)
		for iu in range(u_segs + 1):
			var u := float(iu) / float(u_segs)
			var ang := u * TAU + v * twist_rad
			# Scalloped tension ribs anchored outward at each of the 8 ritual stakes, billowing inward between them
			var scallop := absf(sin(u * float(STAKE_COUNT) * PI))
			var flute := -scallop * flute_depth * (1.0 - v * 0.55)
			var organic := sin(u * TAU * 3.0 + v * 4.5) * 0.08
			var r := env_r + flute + organic
			row[iu] = Vector3(cos(ang) * r, y, sin(ang) * r)
		grid.append(row)
	for iv in range(v_segs):
		var v0 := float(iv) / float(v_segs)
		var v1 := float(iv + 1) / float(v_segs)
		for iu in range(u_segs):
			var u0 := float(iu) / float(u_segs)
			var u1 := float(iu + 1) / float(u_segs)
			var p00 := grid[iv][iu]
			var p10 := grid[iv][iu + 1]
			var p01 := grid[iv + 1][iu]
			var p11 := grid[iv + 1][iu + 1]
			var n00 := Vector3(p00.x, 0.0, p00.z).normalized()
			var n10 := Vector3(p10.x, 0.0, p10.z).normalized()
			var n01 := Vector3(p01.x, 0.0, p01.z).normalized()
			var n11 := Vector3(p11.x, 0.0, p11.z).normalized()
			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_tangents()
	return st.commit()

func _make_stake_prop() -> Node3D:
	var root := Node3D.new()
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.046
	cm.bottom_radius = 0.016
	cm.height = 0.96
	cm.radial_segments = 6
	shaft.mesh = cm
	shaft.material_override = _mat_iron
	shaft.position.y = 0.36
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(shaft)

	var collar := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.068
	bm.bottom_radius = 0.056
	bm.height = 0.14
	bm.radial_segments = 8
	collar.mesh = bm
	collar.material_override = _mat_bronze
	collar.position.y = 0.72
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(collar)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.055
	tm.outer_radius = 0.088
	tm.rings = 14
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _mat_bronze
	ring.position.y = 0.86
	ring.rotation.x = PI * 0.5
	root.add_child(ring)

	# Heavy lashed braided cinnabar-hemp rope knot wrapped snugly around the stake neck
	for ki in 2:
		var knot := MeshInstance3D.new()
		var km := TorusMesh.new()
		km.inner_radius = 0.036
		km.outer_radius = 0.084
		km.rings = 16
		km.ring_segments = 7
		knot.mesh = km
		knot.material_override = _mat_cinnabar_rope if ki == 0 else _mat_hemp
		knot.position.y = 0.56 + float(ki) * 0.075
		knot.rotation = Vector3(0.22 if ki == 0 else -0.18, float(ki) * 0.9, 0.14)
		knot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(knot)
	return root

func _build_cage() -> void:
	_cage_root = Node3D.new()
	_cage_root.top_level = true
	add_child(_cage_root)

	var r := _cage_base_r
	var height := 12.6

	# 1. Outer tattered antique bone-ivory silk-gauze curtain with large dramatic photographic rips stretched flush to all 8 bronze stakes
	_cage_veil_mat = _make_veil_mat(Vector2(3.0, 1.35), 0.74, 0.29, 0.075, false)
	_cage_veil_mat.set_shader_parameter("rim_fade", 0.52)
	var veil_out := MeshInstance3D.new()
	veil_out.mesh = _build_hourglass_veil(r * 1.03, r * 0.54, height, -0.34, 0.20, 56, 16)
	veil_out.material_override = _cage_veil_mat
	veil_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cage_root.add_child(veil_out)

	# 2. Sparse ghostly counter-twisted inner cobweb parallax wisps
	_cage_inner_mat = _make_veil_mat(Vector2(2.2, 1.05), 0.30, 0.50, 0.105, false)
	_cage_inner_mat.set_shader_parameter("rim_fade", 0.68)
	var veil_in := MeshInstance3D.new()
	veil_in.mesh = _build_hourglass_veil(r * 0.91, r * 0.46, height * 0.96, 0.42, 0.16, 40, 12)
	veil_in.material_override = _cage_inner_mat
	veil_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cage_root.add_child(veil_in)

	# 3. Eight heavy angled dark-bronze stakes + thick volumetric twisted braided PBR anchor ropes rising to the dome
	var knots: Array[Vector3] = []
	for i in STAKE_COUNT:
		var a := (float(i) / float(STAKE_COUNT)) * TAU + sin(float(i) * 2.9) * 0.045
		var rr := r * (1.0 + cos(float(i) * 4.3) * 0.025)
		var base := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		var stake := _make_stake_prop()
		stake.position = base
		stake.rotation = Vector3(0.0, -a + PI * 0.5, 0.0)
		stake.rotate_object_local(Vector3.RIGHT, deg_to_rad(20.0 + fmod(float(i) * 3.7, 8.0)))
		_cage_root.add_child(stake)
		_cage_stakes.append(stake)

		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var knot_p := base + out_dir * 0.20 + Vector3(0.0, 0.62, 0.0)
		knots.append(knot_p)
		var pts := PackedVector3Array()
		pts.resize(13)
		for k in 13:
			var v := float(k) / 12.0
			var ang_k := a - v * 0.34
			var rk := lerpf(rr + 0.18, r * 0.54, pow(v, 0.74)) - sin(v * PI) * 0.22
			pts[k] = Vector3(cos(ang_k) * rk, lerpf(0.62, height + 0.8, v), sin(ang_k) * rk)
		var mat_r := _mat_cinnabar_rope if (i % 2 == 0) else _mat_hemp
		_add_tube(_cage_root, pts, 0.029, 0.011, mat_r, 7, 2.8, false, true)

		# Secondary finer companion vine-rope spiraling loosely around each main stake cable
		var cpts := PackedVector3Array()
		cpts.resize(17)
		for k in 17:
			var v := float(k) / 16.0
			var ang_k := a - v * 0.34 + sin(v * TAU * 2.2 + float(i)) * 0.032
			var rk := lerpf(rr + 0.06, r * 0.52, pow(v, 0.74)) + cos(v * TAU * 2.2 + float(i)) * 0.11 - sin(v * PI) * 0.22
			cpts[k] = Vector3(cos(ang_k) * rk, lerpf(0.08, height, v), sin(ang_k) * rk)
		_add_tube(_cage_root, cpts, 0.014, 0.006, _mat_hemp if (i % 2 == 0) else _mat_cinnabar_rope, 6, 3.6, false, false)

	# 4. Heavy festooned braided swag ropes sagging between adjacent bronze stakes + thick ground-hugging coiled border rope
	for i in STAKE_COUNT:
		var p0 := knots[i]
		var p1 := knots[(i + 1) % STAKE_COUNT]
		var swag := PackedVector3Array()
		swag.resize(11)
		for k in 11:
			var u := float(k) / 10.0
			var mp := p0.lerp(p1, u)
			mp.y -= sin(u * PI) * 0.48
			mp.x *= 1.0 + sin(u * PI) * 0.04
			mp.z *= 1.0 + sin(u * PI) * 0.04
			swag[k] = mp
		_add_tube(_cage_root, swag, 0.023, 0.023, _mat_hemp if (i % 2 == 0) else _mat_cinnabar_rope, 7, 3.0, false, true)

	var ground_pts := PackedVector3Array()
	ground_pts.resize(49)
	for k in 49:
		var a := (float(k) / 48.0) * TAU
		var rr := r * (0.985 + sin(a * 5.0) * 0.026 + cos(a * 9.0) * 0.012)
		var gy := 0.024 + (0.5 + 0.5 * sin(a * 8.0 + 0.6)) * 0.020
		ground_pts[k] = Vector3(cos(a) * rr, gy, sin(a) * rr)
	_add_tube(_cage_root, ground_pts, 0.028, 0.028, _mat_hemp, 7, 2.8, true, true)

	# 5. Thick braided criss-crossing overhead snare cords plunging down inside the upper canopy
	_cage_cross_group = Node3D.new()
	_cage_root.add_child(_cage_cross_group)
	for i in 6:
		var a0 := (float(i) / 6.0) * TAU + 0.15
		var a1 := a0 + PI * randf_range(0.76, 1.18)
		var y0 := 2.45 + fmod(float(i) * 0.58, 1.85)
		var y1 := 2.75 + fmod(float(i + 2) * 0.64, 2.05)
		var cr := r * 0.84
		var p0 := Vector3(cos(a0) * cr, y0, sin(a0) * cr)
		var p1 := Vector3(cos(a1) * cr, y1, sin(a1) * cr)
		var pts := PackedVector3Array()
		pts.resize(7)
		for k in 7:
			var u := float(k) / 6.0
			pts[k] = p0.lerp(p1, u) + Vector3(0.0, -sin(u * PI) * 0.22, 0.0)
		_add_tube(_cage_cross_group, pts, 0.015, 0.015, _mat_cinnabar_rope if (i % 3 == 0) else _mat_hemp, 6, 3.2, false, false)

func _build_cocoon_shroud_mesh() -> ArrayMesh:
	var u_segs := 32
	var v_segs := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	for iv in range(v_segs + 1):
		var v := float(iv) / float(v_segs)
		var y := lerpf(0.38, 1.56, v)
		# Natural monk torso & pinned-arm taper (wider shoulders/hips, cinched waist & knees)
		var torso := 0.21 + 0.125 * sin(pow(v, 0.72) * PI)
		# Realistic inward cloth pinch ridges right where heavy braided ropes bite tightly into the shroud
		var pinch := -0.028 * pow(0.5 + 0.5 * cos(v * TAU * 4.5), 3.0)
		var rx := torso + 0.055 * smoothstep(0.45, 0.82, v) + pinch
		var rz := torso * 0.80 + pinch
		var row := PackedVector3Array()
		row.resize(u_segs + 1)
		for iu in range(u_segs + 1):
			var a := (float(iu) / float(u_segs)) * TAU
			var crease := sin(a * 6.0 + v * 9.0) * 0.012
			row[iu] = Vector3(cos(a) * (rx + crease), y, sin(a) * (rz + crease))
		grid.append(row)
	for iv in range(v_segs):
		var v0 := float(iv) / float(v_segs)
		var v1 := float(iv + 1) / float(v_segs)
		for iu in range(u_segs):
			var u0 := float(iu) / float(u_segs)
			var u1 := float(iu + 1) / float(u_segs)
			var p00 := grid[iv][iu]
			var p10 := grid[iv][iu + 1]
			var p01 := grid[iv + 1][iu]
			var p11 := grid[iv + 1][iu + 1]
			var n00 := Vector3(p00.x, 0.0, p00.z).normalized()
			var n10 := Vector3(p10.x, 0.0, p10.z).normalized()
			var n01 := Vector3(p01.x, 0.0, p01.z).normalized()
			var n11 := Vector3(p11.x, 0.0, p11.z).normalized()
			st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_tangents()
	return st.commit()

func _build_ribbon_drape_mesh(p_bot: Vector3, p_top: Vector3, w_bot: float, w_top: float, right_dir: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var nrm := (p_top - p_bot).cross(right_dir).normalized()
	for i in range(segs):
		var v0 := float(i) / float(segs)
		var v1 := float(i + 1) / float(segs)
		var c0 := p_bot.lerp(p_top, v0)
		var c1 := p_bot.lerp(p_top, v1)
		var hw0 := lerpf(w_bot, w_top, v0) * 0.5
		var hw1 := lerpf(w_bot, w_top, v1) * 0.5
		var r0 := right_dir.rotated(Vector3.UP, v0 * 0.55) * hw0
		var r1 := right_dir.rotated(Vector3.UP, v1 * 0.55) * hw1
		st.set_normal(nrm); st.set_uv(Vector2(0.0, v0)); st.add_vertex(c0 - r0)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, v0)); st.add_vertex(c0 + r0)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, v1)); st.add_vertex(c1 - r1)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, v0)); st.add_vertex(c0 + r0)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, v1)); st.add_vertex(c1 + r1)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, v1)); st.add_vertex(c1 - r1)
	st.generate_tangents()
	return st.commit()

func _build_grab_cocoon() -> void:
	_grab_root = Node3D.new()
	_grab_root.top_level = true
	add_child(_grab_root)

	# 1. Tight form-fitting pinched bone-ivory burial cocoon sleeve revealing monk robe through crisp ragged tears
	_grab_veil_mat = _make_veil_mat(Vector2(2.0, 1.15), 0.92, 0.27, 0.010, true)
	var shroud := MeshInstance3D.new()
	shroud.mesh = _build_cocoon_shroud_mesh()
	shroud.material_override = _grab_veil_mat
	_grab_root.add_child(shroud)

	# 2. Seven snug horizontal/canted volumetric braided PBR rope rings biting right into the pinched shroud waistlines
	var band_specs := [
		[0.50, 0.24, 0.20, 0.05, 0.020, false],
		[0.68, 0.29, 0.24, -0.07, 0.023, true],
		[0.86, 0.31, 0.25, 0.08, 0.025, false],
		[1.04, 0.30, 0.24, -0.09, 0.027, true],
		[1.20, 0.34, 0.27, 0.07, 0.026, false],
		[1.36, 0.36, 0.28, -0.06, 0.025, true],
		[1.49, 0.31, 0.24, 0.09, 0.021, false],
	]
	for spec in band_specs:
		var y: float = float(spec[0])
		var rx: float = float(spec[1])
		var rz: float = float(spec[2])
		var tilt: float = float(spec[3])
		var tr: float = float(spec[4])
		var red: bool = bool(spec[5])
		var pts := PackedVector3Array()
		pts.resize(29)
		for k in 29:
			var a := (float(k) / 28.0) * TAU
			pts[k] = Vector3(cos(a) * rx, y + sin(a) * tilt, sin(a) * rz)
		_add_tube(_grab_root, pts, tr, tr, _mat_cinnabar_rope if red else _mat_hemp, 7, 4.8, true, true)

	# 3. Twin steep diagonal X-harness cross-lashings cinching both pinned shoulders down across the opposite hip
	for sgn in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		pts.resize(29)
		for k in 29:
			var a := (float(k) / 28.0) * TAU
			pts[k] = Vector3(cos(a) * 0.35, 1.12 + cos(a) * (0.34 * sgn) + sin(a) * 0.06, sin(a) * 0.28)
		_add_tube(_grab_root, pts, 0.025, 0.025, _mat_cinnabar_rope if sgn > 0.0 else _mat_hemp, 7, 4.6, true, true)

	# 4. Eight thick volumetric tapered lifting ropes + 4 shredded hanging translucent silk-gauze web sashes pulling straight up to the rafters
	var anchors := [
		[Vector3(-0.34, 1.44, 0.04), Vector3(-1.45, 12.8, 0.35), 0.020, true],
		[Vector3(0.34, 1.44, 0.04), Vector3(1.45, 12.8, -0.25), 0.020, true],
		[Vector3(-0.35, 1.16, 0.18), Vector3(-2.15, 12.5, 1.15), 0.016, false],
		[Vector3(0.35, 1.16, 0.18), Vector3(2.15, 12.5, 1.05), 0.016, false],
		[Vector3(0.0, 1.54, -0.22), Vector3(0.15, 13.0, -1.65), 0.018, false],
		[Vector3(-0.26, 0.84, -0.18), Vector3(-1.85, 12.6, -1.35), 0.014, true],
		[Vector3(0.26, 0.84, -0.18), Vector3(1.75, 12.6, -1.25), 0.014, false],
		[Vector3(0.0, 1.32, 0.27), Vector3(-0.35, 12.9, 1.75), 0.015, true],
	]
	for i in anchors.size():
		var sp: Array = anchors[i]
		var p0: Vector3 = sp[0]
		var p1: Vector3 = sp[1]
		var pts := PackedVector3Array()
		pts.resize(9)
		for k in 9:
			var u := float(k) / 8.0
			var curve := sin(u * PI) * 0.12
			pts[k] = p0.lerp(p1, u) + Vector3(cos(float(i)) * curve, 0.0, sin(float(i)) * curve)
		_add_tube(_grab_root, pts, float(sp[2]), float(sp[2]) * 0.44, _mat_cinnabar_rope if bool(sp[3]) else _mat_hemp, 6, 3.2, false, false)
		if i < 3:
			var dr := MeshInstance3D.new()
			var rdir := Vector3(-p1.z, 0.0, p1.x).normalized()
			dr.mesh = _build_ribbon_drape_mesh(p0, p0.lerp(p1, 0.56), 0.16, 0.30, rdir)
			dr.material_override = _cage_inner_mat
			_grab_root.add_child(dr)

	# 5. Four loose frayed hemp rope tails swaying helplessly beneath hoisted Puzu's bound boots
	for ti in 4:
		var a := (float(ti) / 4.0) * TAU + 0.55
		var piv := Node3D.new()
		piv.position = Vector3(cos(a) * 0.25, 0.58 + fmod(float(ti) * 0.14, 0.24), sin(a) * 0.20)
		var length := 0.56 + fmod(float(ti) * 0.19, 0.34)
		var tpts := PackedVector3Array()
		tpts.resize(6)
		for k in 6:
			var u := float(k) / 5.0
			tpts[k] = Vector3(sin(u * 3.4 + float(ti)) * 0.08 * u, -u * length, cos(u * 2.7 + float(ti)) * 0.06 * u)
		_add_tube(piv, tpts, 0.019, 0.006, _mat_cinnabar_rope if (ti % 2 == 0) else _mat_hemp, 6, 4.2, false, false)
		_grab_root.add_child(piv)
		_grab_tails.append(piv)

func _build_lane_rig() -> void:
	_lane_root = Node3D.new()
	_lane_root.top_level = true
	add_child(_lane_root)

	var pts := PackedVector3Array()
	pts.resize(13)
	for k in 13:
		var u := float(k) / 12.0
		pts[k] = Vector3(0.0, lerpf(1.48, 0.44, u), (u - 0.5))
	_lane_cable = _add_tube(_lane_root, pts, 0.020, 0.015, _mat_cinnabar_rope, 7, 2.2, false, true)

	_lane_streamer_mat = _make_veil_mat(Vector2(1.1, 4.2), 0.56, 0.28, 0.003, false)
	_lane_streamer_mat.set_shader_parameter("rim_fade", 0.0)
	_lane_streamer = MeshInstance3D.new()
	var pq := PlaneMesh.new()
	pq.size = Vector2(1.55, 1.0)
	pq.subdivide_width = 4
	pq.subdivide_depth = 8
	_lane_streamer.mesh = pq
	_lane_streamer.material_override = _lane_streamer_mat
	_lane_streamer.position.y = 0.12
	_lane_streamer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane_root.add_child(_lane_streamer)

func update_cage(active: bool, center: Vector3, radius: float, progress: float, dt: float) -> void:
	_clock += dt
	if not active:
		if _warmup_frames <= 0:
			_cage_root.visible = false
		return
	_warmup_frames = 0
	_cage_root.visible = true
	_cage_root.global_position = Vector3(center.x, 0.0, center.z)
	var sc := radius / _cage_base_r
	_cage_root.scale = Vector3(sc, 1.0, sc)
	_cage_root.rotation.y = progress * 0.24
	var drop := clampf(progress / 0.24, 0.0, 1.0)
	var ease_drop := 1.0 - pow(1.0 - drop, 3.0)
	_cage_veil_mat.set_shader_parameter("drop_progress", ease_drop)
	_cage_veil_mat.set_shader_parameter("opacity_scale", lerpf(0.56, 0.80, progress))
	_cage_inner_mat.set_shader_parameter("drop_progress", clampf((progress - 0.04) / 0.26, 0.0, 1.0))
	_cage_inner_mat.set_shader_parameter("opacity_scale", lerpf(0.20, 0.36, progress))
	if _cage_cross_group:
		_cage_cross_group.position.y = lerpf(1.45, -0.78, progress)
		_cage_cross_group.rotation.y = -progress * 0.42

func update_grab(active: bool, hero_anchor: Vector3, hero_yaw: float, dt: float) -> void:
	_clock += dt
	if not active:
		if _warmup_frames <= 0:
			_grab_root.visible = false
		return
	_warmup_frames = 0
	_grab_root.scale = Vector3.ONE
	_grab_root.visible = true
	_grab_root.global_position = hero_anchor
	_grab_root.rotation = Vector3(-0.22, hero_yaw, sin(_clock * 26.0) * 0.065)
	for i in _grab_tails.size():
		var t := _grab_tails[i]
		t.rotation.x = sin(_clock * 11.5 + float(i) * 1.4) * 0.24
		t.rotation.z = cos(_clock * 9.8 + float(i) * 1.9) * 0.22

func update_lane(mode: int, lane_a: Vector3, lane_b: Vector3, progress: float) -> void:
	if mode <= 0:
		if _warmup_frames <= 0:
			_lane_root.visible = false
		return
	_warmup_frames = 0
	_lane_root.scale = Vector3.ONE
	_lane_root.visible = true
	var mid := (lane_a + lane_b) * 0.5
	var length := maxf(0.5, Vector2(lane_b.x - lane_a.x, lane_b.z - lane_a.z).length())
	var lyaw := atan2(lane_b.x - lane_a.x, lane_b.z - lane_a.z)
	_lane_root.global_position = Vector3(mid.x, 0.0, mid.z)
	_lane_root.rotation = Vector3(0.0, lyaw, 0.0)
	_lane_cable.scale = Vector3(1.25 if mode == 2 else lerpf(0.65, 1.15, progress), 1.0, length)
	_lane_streamer.scale = Vector3(1.15 if mode == 2 else lerpf(0.85, 1.08, progress), 1.0, length * 0.96)
	var fade_in := clampf(progress / 0.28, 0.0, 1.0)
	fade_in = fade_in * fade_in * (3.0 - 2.0 * fade_in)
	_lane_streamer_mat.set_shader_parameter("opacity_scale", 0.64 if mode == 2 else (0.52 * fade_in))

func hide_all() -> void:
	if _cage_root:
		_cage_root.visible = false
	if _grab_root:
		_grab_root.visible = false
	if _lane_root:
		_lane_root.visible = false
