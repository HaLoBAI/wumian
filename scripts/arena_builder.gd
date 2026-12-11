class_name ArenaBuilder
extends Node3D

const ARENA_RADIUS := 14.8

var env: Environment
var _key_light: DirectionalLight3D
var _mist_particles: GPUParticles3D
var _guardian_tree_meshes: Array[MeshInstance3D] = []
var _brazier_lights: Array[Dictionary] = []
var _lanterns: Array[Dictionary] = []
var _door_mats: Array[Dictionary] = []
var _pagoda_mats: Array[ShaderMaterial] = []
var _fog_base := Color(0.054, 0.064, 0.086)
var _fog_dawn := Color(0.088, 0.118, 0.132)
var _ember_particles: GPUParticles3D
var _sky_mat: PanoramaSkyMaterial

# Shared Minnan PBR material library
var _mat_roof: StandardMaterial3D
var _mat_ridge_dark: StandardMaterial3D
var _mat_ridge_lime: StandardMaterial3D
var _mat_chuzhuan: StandardMaterial3D
var _mat_granite: StandardMaterial3D
var _mat_lacquer: StandardMaterial3D
var _mat_timber: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_bronze: StandardMaterial3D
var _mat_plaque: StandardMaterial3D
var _mat_granite_carved: StandardMaterial3D
var _mat_bamboo_win: StandardMaterial3D
var _shader_pagoda_matte: Shader
var _shader_wispy_smoke: Shader
var _shader_incense: Shader

# Reused architectural meshes
var _mesh_plinth: ArrayMesh
var _mesh_lantern_body: SphereMesh
var _mesh_lantern_cap: CylinderMesh
var _mesh_lantern_ring: TorusMesh
var _mesh_tassel: CylinderMesh
var _lantern_shader: Shader

func build(ember_tex: Texture2D, smoke_tex: Texture2D = null) -> void:
	_brazier_lights.clear()
	_lanterns.clear()
	_door_mats.clear()
	_pagoda_mats.clear()
	_setup_environment()
	_setup_lighting()
	_init_materials_and_meshes()
	_build_courtyard_floor()
	_build_kaiyuan_twin_pagodas()
	_build_north_main_hall()
	_build_cloister_ring()
	_build_stone_lanterns()
	_build_courtyard_pines()
	_build_incense_cauldron(smoke_tex)
	_build_braziers()
	_build_ambient_embers(ember_tex, smoke_tex)
	_optimize_static_arena()
	_build_guardian_tree()

func apply_quality(shadow_tier: int, ssao_tier: int, glow_on: bool, mist_ratio: float, ember_ratio: float) -> void:
	if _key_light:
		match shadow_tier:
			0:
				_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				_key_light.directional_shadow_max_distance = 26.0
				_key_light.shadow_blur = 0.65
			1:
				_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_key_light.directional_shadow_max_distance = 32.0
				_key_light.shadow_blur = 0.75
			2:
				_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_key_light.directional_shadow_max_distance = 35.0
				_key_light.shadow_blur = 0.85
			_:
				_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_key_light.directional_shadow_max_distance = 48.0
				_key_light.shadow_blur = 0.85
	if env:
		env.ssao_enabled = ssao_tier > 0
		env.glow_enabled = glow_on
	if _mist_particles:
		_mist_particles.visible = mist_ratio > 0.02
		_mist_particles.amount_ratio = clampf(mist_ratio, 0.0, 1.0)
	if _ember_particles:
		_ember_particles.amount_ratio = clampf(ember_ratio, 0.15, 1.0)
	var tree_sh := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow_tier >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for tmi in _guardian_tree_meshes:
		if is_instance_valid(tmi):
			tmi.cast_shadow = tree_sh

func _collect_static_meshes(node: Node, dyn_ids: Dictionary, in_dyn: bool, out: Array[MeshInstance3D]) -> void:
	var now_dyn := in_dyn or dyn_ids.has(node.get_instance_id())
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if now_dyn:
			# Swaying paper oil lanterns emit light and never need expensive 4-cascade shadow casting
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.visible and mi.mesh != null:
			out.append(mi)
	for c in node.get_children():
		_collect_static_meshes(c, dyn_ids, now_dyn, out)

func _optimize_static_arena() -> void:
	# Batch ~2,100 static courtyard/hall/cloister MeshInstance3Ds by (material, shadow_mode, vertex_format)
	# with identical transforms/materials so draw calls drop >20x without losing geometry or detail.
	var dyn_ids: Dictionary = {}
	for le in _lanterns:
		var piv: Node = le["node"]
		if piv:
			dyn_ids[piv.get_instance_id()] = true
	var candidates: Array[MeshInstance3D] = []
	_collect_static_meshes(self, dyn_ids, false, candidates)
	var root_inv := global_transform.affine_inverse()
	var groups: Dictionary = {}
	var to_remove: Array[MeshInstance3D] = []
	for mi in candidates:
		var xf := root_inv * mi.global_transform
		var wb := xf * mi.mesh.get_aabb()
		var c_xz := Vector2(wb.get_center().x, wb.get_center().z).length()
		var max_ext := maxf(wb.size.x, maxf(wb.size.y, wb.size.z))
		# Skip shadow passes on far background props, flat floor planes, high outer eaves, and tiny finials
		if c_xz > 23.0 or wb.position.y > 10.2 or max_ext < 0.24 or wb.size.y < 0.04:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh.get_surface_count() != 1 or mi.material_overlay != null:
			continue
		if xf.basis.determinant() <= 0.00001:
			continue
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if not (mat is StandardMaterial3D):
			continue
		var smat := mat as StandardMaterial3D
		if smat.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		var fmt: int = 0
		if mi.mesh is ArrayMesh:
			fmt = int((mi.mesh as ArrayMesh).surface_get_format(0)) & (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_COLOR)
		else:
			fmt = Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | (1 << 28)
		var key := "%d|%d|%d" % [mat.get_instance_id(), int(mi.cast_shadow), fmt]
		if not groups.has(key):
			groups[key] = {"mat": mat, "shadow": mi.cast_shadow, "items": []}
		(groups[key]["items"] as Array).append({"mi": mi, "xf": xf})
	var batch_root := Node3D.new()
	batch_root.name = "StaticArenaBatches"
	add_child(batch_root)
	var merged_src := 0
	var batch_cnt := 0
	for k in groups:
		var g: Dictionary = groups[k]
		var items: Array = g["items"]
		if items.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in items:
			var mi_s: MeshInstance3D = it["mi"]
			st.append_from(mi_s.mesh, 0, it["xf"] as Transform3D)
			to_remove.append(mi_s)
		var combined := st.commit()
		var bmi := MeshInstance3D.new()
		bmi.mesh = combined
		bmi.material_override = g["mat"] as Material
		bmi.cast_shadow = g["shadow"] as GeometryInstance3D.ShadowCastingSetting
		batch_root.add_child(bmi)
		merged_src += items.size()
		batch_cnt += 1
	for mi_r in to_remove:
		mi_r.get_parent().remove_child(mi_r)
		mi_r.free()
	print("ARENA_BATCH merged=%d->%d" % [merged_src, batch_cnt])

func _build_guardian_tree() -> void:
	_guardian_tree_meshes.clear()
	const TREE_PATH := "res://assets/models/ancient-guardian-tree.glb"
	if not ResourceLoader.exists(TREE_PATH):
		return
	var pk := load(TREE_PATH) as PackedScene
	if pk == null:
		return
	# Anchor the sculpted 「故枝朝南」 sacred tree in the open NW plaza corner rotated +106 deg so its overarching
	# branches sweep gracefully SOUTH-SOUTHEAST into 100% open sky — zero clipping with North hall or West wing roofs
	var spot := Vector3(-11.6, 0.0, -11.6) # radial distance = 16.40 m
	var holder := Node3D.new()
	holder.name = "AncientGuardianTree"
	holder.position = spot
	holder.rotation.y = deg_to_rad(106.0)
	add_child(holder)

	var inst := pk.instantiate() as Node3D
	if inst == null:
		return
	holder.add_child(inst)
	_register_tree_meshes(inst)
	var box := WeaponFactory._local_mesh_aabb(inst, Transform3D.IDENTITY)
	var target_h := 8.3
	var sc := target_h / maxf(0.01, box.size.y)

	# Compute horizontal root + 「故枝朝南」 stele footprint strictly from lowest 6% of vertices
	# so the planter centers on the actual trunk base instead of the overhanging leaning canopy.
	var y_cut := box.position.y + box.size.y * 0.06
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for tmi in _guardian_tree_meshes:
		if tmi.mesh == null or tmi.mesh.get_surface_count() == 0:
			continue
		var arr := tmi.mesh.surface_get_arrays(0)
		if arr.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var rel := _local_xf_to(tmi, holder)
		for v in verts:
			var p := rel * v
			if p.y <= y_cut:
				if p.x < min_x: min_x = p.x
				if p.x > max_x: max_x = p.x
				if p.z < min_z: min_z = p.z
				if p.z > max_z: max_z = p.z
	var c := box.get_center()
	var rx := (min_x + max_x) * 0.5 if min_x < max_x else c.x
	var rz := (min_z + max_z) * 0.5 if min_z < max_z else c.z
	var base_r := maxf(max_x - min_x, max_z - min_z) * 0.5 * sc if min_x < max_x else 2.2
	var inner_r := clampf(base_r * 0.99, 2.15, 2.56)

	# Seat inst.y below soil top (0.15 m) to hide the flat source ground disc while exposing gnarled roots and the full stele base
	inst.scale = Vector3.ONE * sc
	inst.position = Vector3(-rx * sc, 0.04 - box.position.y * sc, -rz * sc)

	# Low carved Fujian granite planter curb ("古树石池") + dappled dark moss-earth root bed
	var curb_mesh := CylinderMesh.new()
	curb_mesh.top_radius = inner_r + 0.14
	curb_mesh.bottom_radius = inner_r + 0.28
	curb_mesh.height = 0.22
	curb_mesh.radial_segments = 16
	var curb := MeshInstance3D.new()
	curb.mesh = curb_mesh
	curb.material_override = _mat_granite_carved if _mat_granite_carved else _mat_granite
	curb.position.y = 0.11
	curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(curb)

	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = inner_r - 0.06
	rim_mesh.outer_radius = inner_r + 0.22
	rim_mesh.rings = 20
	rim_mesh.ring_segments = 8
	var rim := MeshInstance3D.new()
	rim.mesh = rim_mesh
	rim.material_override = _mat_granite
	rim.position.y = 0.21
	rim.scale = Vector3(1.0, 0.44, 1.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rim)

	var soil_noise := FastNoiseLite.new()
	soil_noise.seed = 417
	soil_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	soil_noise.frequency = 0.045
	soil_noise.fractal_octaves = 4
	var soil_grad := Gradient.new()
	soil_grad.offsets = PackedFloat32Array([0.0, 0.52, 0.80, 1.0])
	soil_grad.colors = PackedColorArray([
		Color(0.045, 0.038, 0.030),
		Color(0.088, 0.072, 0.052),
		Color(0.078, 0.088, 0.056),
		Color(0.118, 0.102, 0.074),
	])
	var soil_tex := NoiseTexture2D.new()
	soil_tex.width = 256
	soil_tex.height = 256
	soil_tex.seamless = true
	soil_tex.noise = soil_noise
	soil_tex.color_ramp = soil_grad
	var soil_bump := NoiseTexture2D.new()
	soil_bump.width = 256
	soil_bump.height = 256
	soil_bump.seamless = true
	soil_bump.as_normal_map = true
	soil_bump.bump_strength = 6.5
	soil_bump.noise = soil_noise
	var soil_mesh := CylinderMesh.new()
	soil_mesh.top_radius = inner_r + 0.01
	soil_mesh.bottom_radius = inner_r + 0.10
	soil_mesh.height = 0.15
	soil_mesh.radial_segments = 16
	var soil_mat := StandardMaterial3D.new()
	soil_mat.albedo_texture = soil_tex
	soil_mat.normal_enabled = true
	soil_mat.normal_texture = soil_bump
	soil_mat.normal_scale = 0.9
	soil_mat.roughness = 0.97
	soil_mat.uv1_scale = Vector3(2.8, 2.8, 1.0)
	var soil := MeshInstance3D.new()
	soil.mesh = soil_mesh
	soil.material_override = soil_mat
	soil.position.y = 0.075
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(soil)

func _local_xf_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _register_tree_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.extra_cull_margin = 2.0
		_guardian_tree_meshes.append(mi)
	for c in node.get_children():
		_register_tree_meshes(c)

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	_sky_mat = PanoramaSkyMaterial.new()
	_sky_mat.panorama = load("res://assets/textures/minnan/sky_penglai.jpg")
	_sky_mat.energy_multiplier = 1.08
	sky.sky_material = _sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	# Lift the veiled silver full moon clearly above the Jianci twin-dragon ridge pearl
	env.sky_rotation = Vector3(-0.205, PI * 0.50, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.27, 0.34)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.03
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.01
	env.adjustment_contrast = 1.09
	env.adjustment_saturation = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.62
	env.glow_bloom = 0.025
	env.glow_hdr_threshold = 1.62
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 1.05
	env.ssao_intensity = 1.48
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = _fog_base
	env.fog_density = 0.0062
	env.fog_sky_affect = 0.18
	we.environment = env
	add_child(we)

func _setup_lighting() -> void:
	# Warm dramatic key evoking high hanging courtyard oil lanterns casting crisp shadows across duelists
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.85, 0.70)
	key.light_energy = 1.72
	key.shadow_enabled = true
	key.shadow_blur = 0.85
	key.shadow_bias = 0.022
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	key.directional_shadow_max_distance = 48.0
	key.rotation_degrees = Vector3(-48.0, 26.0, 0.0)
	add_child(key)
	_key_light = key

	# Cool slate-indigo Fujian mountain moonlight rim etching swallowtail ridges, columns & wooden puppet silhouettes
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.58, 0.72, 0.92)
	rim.light_energy = 0.74
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-22.0, -154.0, 0.0)
	add_child(rim)

	# Restrained warm terracotta bounce from the northern ancestral hall candlelit doorway across wet red bricks
	var hall_bounce := OmniLight3D.new()
	hall_bounce.light_color = Color(1.0, 0.56, 0.24)
	hall_bounce.light_energy = 4.6
	hall_bounce.omni_range = 19.0
	hall_bounce.omni_attenuation = 1.35
	hall_bounce.shadow_enabled = false
	hall_bounce.position = Vector3(0.0, 4.1, -13.2)
	add_child(hall_bounce)
	_brazier_lights.append({"node": hall_bounce, "phase": 0.4, "base": 4.6, "amp": 0.22})

func _init_materials_and_meshes() -> void:
	var base := "res://assets/textures/minnan"

	# Aged Minnan smoked terracotta barrel roof tiles (Poly Haven CC0 clay_roof_tiles_03)
	_mat_roof = StandardMaterial3D.new()
	_mat_roof.albedo_texture = load(base + "/cc0/roof_color.jpg")
	_mat_roof.normal_enabled = true
	_mat_roof.normal_texture = load(base + "/cc0/roof_normal.jpg")
	_mat_roof.normal_scale = 0.92
	_mat_roof.roughness_texture = load(base + "/cc0/roof_rough.jpg")
	_mat_roof.roughness = 0.80 # Weathered damp clay sheen without noisy sub-pixel moonlight sparkle
	_mat_roof.ao_enabled = true
	_mat_roof.ao_texture = load(base + "/cc0/roof_ao.jpg")
	_mat_roof.ao_light_affect = 0.62
	_mat_roof.albedo_color = Color(0.54, 0.28, 0.22)
	_mat_roof.metallic_specular = 0.34
	_mat_roof.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Dark smoked ceramic spine core for saddle-curved main ridge ("西施脊")
	_mat_ridge_dark = StandardMaterial3D.new()
	_mat_ridge_dark.albedo_color = Color(0.24, 0.14, 0.11)
	_mat_ridge_dark.roughness = 0.48
	_mat_ridge_dark.metallic = 0.08
	_mat_ridge_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Iconic Quanzhou weathered oyster-shell lime white-ivory trim along swallowtail horns ("蚵壳灰白脊 / 燕尾")
	_mat_ridge_lime = StandardMaterial3D.new()
	_mat_ridge_lime.albedo_color = Color(0.66, 0.61, 0.54)
	_mat_ridge_lime.roughness = 0.64
	_mat_ridge_lime.metallic_specular = 0.52
	_mat_ridge_lime.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Signature interlocking crimson flat brick & pale Fujian granite masonry ("出砖入石")
	_mat_chuzhuan = StandardMaterial3D.new()
	_mat_chuzhuan.albedo_texture = load(base + "/chuzhuan_wall_color.jpg")
	_mat_chuzhuan.normal_enabled = true
	_mat_chuzhuan.normal_texture = load(base + "/chuzhuan_wall_normal.png")
	_mat_chuzhuan.normal_scale = 1.45
	_mat_chuzhuan.roughness_texture = load(base + "/chuzhuan_wall_rough.jpg")
	_mat_chuzhuan.roughness = 0.86
	_mat_chuzhuan.ao_enabled = true
	_mat_chuzhuan.ao_texture = load(base + "/chuzhuan_wall_ao.jpg")
	_mat_chuzhuan.ao_light_affect = 0.55
	_mat_chuzhuan.albedo_color = Color(0.95, 0.86, 0.80)

	# Weathered cool-grey Fujian granite ("泉州白石 / 青斗石", Poly Haven CC0 mossy_cobblestone tinted muted ash-granite)
	_mat_granite = StandardMaterial3D.new()
	_mat_granite.albedo_texture = load(base + "/cc0/granite_color.jpg")
	_mat_granite.normal_enabled = true
	_mat_granite.normal_texture = load(base + "/cc0/granite_normal.jpg")
	_mat_granite.normal_scale = 1.0
	_mat_granite.roughness_texture = load(base + "/cc0/granite_rough.jpg")
	_mat_granite.roughness = 0.74
	_mat_granite.ao_enabled = true
	_mat_granite.ao_texture = load(base + "/cc0/granite_ao.jpg")
	_mat_granite.albedo_color = Color(0.56, 0.58, 0.59)
	_mat_granite.uv1_triplanar = true
	_mat_granite.uv1_world_triplanar = true
	_mat_granite.uv1_scale = Vector3(0.32, 0.32, 0.32)

	# Aged peeling antique oxblood-cinnabar temple columns (Poly Haven CC0 dark_wooden_planks grain)
	_mat_lacquer = StandardMaterial3D.new()
	_mat_lacquer.albedo_texture = load(base + "/cc0/wood_color.jpg")
	_mat_lacquer.normal_enabled = true
	_mat_lacquer.normal_texture = load(base + "/cc0/wood_normal.jpg")
	_mat_lacquer.normal_scale = 0.9
	_mat_lacquer.roughness_texture = load(base + "/cc0/wood_rough.jpg")
	_mat_lacquer.roughness = 0.54
	_mat_lacquer.albedo_color = Color(0.74, 0.19, 0.14)
	_mat_lacquer.metallic = 0.06
	_mat_lacquer.uv1_scale = Vector3(1.8, 3.2, 1.0)

	# Smoked dark camphor timber for lintels, rafters & dougong brackets
	_mat_timber = StandardMaterial3D.new()
	_mat_timber.albedo_texture = load(base + "/cc0/wood_color.jpg")
	_mat_timber.normal_enabled = true
	_mat_timber.normal_texture = load(base + "/cc0/wood_normal.jpg")
	_mat_timber.normal_scale = 1.0
	_mat_timber.roughness = 0.78
	_mat_timber.albedo_color = Color(0.28, 0.19, 0.15)
	_mat_timber.uv1_triplanar = true
	_mat_timber.uv1_scale = Vector3(0.38, 0.38, 0.38)

	# Tarnished antique temple gold leaf trim
	_mat_gold = StandardMaterial3D.new()
	_mat_gold.albedo_color = Color(0.58, 0.43, 0.20)
	_mat_gold.roughness = 0.38
	_mat_gold.metallic = 0.84

	# Patinated Song bronze for incense cauldron & column collar bands
	_mat_bronze = StandardMaterial3D.new()
	_mat_bronze.albedo_color = Color(0.22, 0.21, 0.17)
	_mat_bronze.roughness = 0.44
	_mat_bronze.metallic = 0.82

	# Deep ink-lacquer temple plaque core
	_mat_plaque = StandardMaterial3D.new()
	_mat_plaque.albedo_color = Color(0.055, 0.042, 0.036)
	_mat_plaque.roughness = 0.34
	_mat_plaque.metallic = 0.12

	# Sculpted Huian blue-green granite ("惠安青斗石") for twin coiled-dragon entrance columns & guardian lions
	_mat_granite_carved = StandardMaterial3D.new()
	_mat_granite_carved.albedo_texture = load(base + "/cc0/granite_color.jpg")
	_mat_granite_carved.normal_enabled = true
	_mat_granite_carved.normal_texture = load(base + "/cc0/granite_normal.jpg")
	_mat_granite_carved.normal_scale = 1.25
	_mat_granite_carved.roughness_texture = load(base + "/cc0/granite_rough.jpg")
	_mat_granite_carved.roughness = 0.62
	_mat_granite_carved.ao_enabled = true
	_mat_granite_carved.ao_texture = load(base + "/cc0/granite_ao.jpg")
	_mat_granite_carved.albedo_color = Color(0.64, 0.70, 0.69)
	_mat_granite_carved.metallic_specular = 0.56
	_mat_granite_carved.uv1_triplanar = true
	_mat_granite_carved.uv1_scale = Vector3(0.55, 0.55, 0.55)

	_shader_pagoda_matte = load("res://shaders/pagoda_matte.gdshader")
	_shader_wispy_smoke = load("res://shaders/wispy_smoke.gdshader")
	_shader_incense = load("res://shaders/incense_plume.gdshader")

	# Signature Quanzhou emerald-glazed ceramic bamboo-mullion window ("泉州绿釉琉璃竹节窗")
	_mat_bamboo_win = StandardMaterial3D.new()
	_mat_bamboo_win.albedo_texture = load(base + "/bamboo_win_color.jpg")
	_mat_bamboo_win.normal_enabled = true
	_mat_bamboo_win.normal_texture = load(base + "/bamboo_win_normal.png")
	_mat_bamboo_win.normal_scale = 1.45
	_mat_bamboo_win.roughness_texture = load(base + "/bamboo_win_rough.jpg")
	_mat_bamboo_win.roughness = 0.85
	_mat_bamboo_win.ao_enabled = true
	_mat_bamboo_win.ao_texture = load(base + "/bamboo_win_ao.jpg")
	_mat_bamboo_win.albedo_color = Color(0.96, 0.94, 0.90)
	_mat_bamboo_win.emission_enabled = true
	_mat_bamboo_win.emission_texture = load(base + "/bamboo_win_emit.jpg")
	_mat_bamboo_win.emission_energy_multiplier = 1.15
	_door_mats.append({"mat": _mat_bamboo_win, "base": 1.15, "phase": 0.9})

	_mesh_plinth = _make_drum_plinth_mesh(0.58, 0.72)

	_lantern_shader = load("res://shaders/minnan_lantern.gdshader")
	_mesh_lantern_body = SphereMesh.new()
	_mesh_lantern_body.radius = 0.42
	_mesh_lantern_body.height = 0.68
	_mesh_lantern_body.radial_segments = 18
	_mesh_lantern_body.rings = 10
	_mesh_lantern_cap = CylinderMesh.new()
	_mesh_lantern_cap.top_radius = 0.21
	_mesh_lantern_cap.bottom_radius = 0.21
	_mesh_lantern_cap.height = 0.08
	_mesh_lantern_cap.radial_segments = 14
	_mesh_lantern_ring = TorusMesh.new()
	_mesh_lantern_ring.inner_radius = 0.18
	_mesh_lantern_ring.outer_radius = 0.24
	_mesh_lantern_ring.rings = 14
	_mesh_lantern_ring.ring_segments = 6
	_mesh_tassel = CylinderMesh.new()
	_mesh_tassel.top_radius = 0.024
	_mesh_tassel.bottom_radius = 0.055
	_mesh_tassel.height = 0.42
	_mesh_tassel.radial_segments = 8

func _make_lattice_door_mat(emit_base: float, phase: float) -> StandardMaterial3D:
	var base := "res://assets/textures/minnan"
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "/lattice_door_color.jpg")
	m.normal_enabled = true
	m.normal_texture = load(base + "/lattice_door_normal.png")
	m.normal_scale = 1.25
	m.roughness_texture = load(base + "/lattice_door_rough.jpg")
	m.roughness = 0.78
	m.ao_enabled = true
	m.ao_texture = load(base + "/lattice_door_ao.jpg")
	m.albedo_color = Color(0.86, 0.78, 0.74)
	m.emission_enabled = true
	m.emission_texture = load(base + "/lattice_door_emit.jpg")
	m.emission_energy_multiplier = emit_base
	_door_mats.append({"mat": m, "base": emit_base, "phase": phase})
	return m

func _build_courtyard_floor() -> void:
	var base := "res://assets/textures/minnan"
	var floor_shader: Shader = load("res://shaders/floor_mandala.gdshader")
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = floor_shader
	floor_mat.set_shader_parameter("brick_albedo", load(base + "/floor_brick_color.jpg"))
	floor_mat.set_shader_parameter("brick_normal", load(base + "/floor_brick_normal.png"))
	floor_mat.set_shader_parameter("brick_rough", load(base + "/floor_brick_rough.jpg"))
	floor_mat.set_shader_parameter("brick_ao", load(base + "/floor_brick_ao.jpg"))
	floor_mat.set_shader_parameter("med_albedo", load(base + "/floor_medallion_color.jpg"))
	floor_mat.set_shader_parameter("med_normal", load(base + "/floor_medallion_normal.png"))
	floor_mat.set_shader_parameter("med_rough", load(base + "/floor_medallion_rough.jpg"))
	floor_mat.set_shader_parameter("med_ao", load(base + "/floor_medallion_ao.jpg"))
	floor_mat.set_shader_parameter("arena_radius", ARENA_RADIUS + 0.8)
	floor_mat.set_shader_parameter("tile_meters", 3.85)
	floor_mat.set_shader_parameter("medallion_radius", 6.25)
	floor_mat.set_shader_parameter("wetness", 0.46)

	# Square traditional Minnan mountain temple front terrace ("方形庙前大埕", 34.4 m × 34.4 m) — no circular circus arena ring
	var plaza_half := 17.2
	var plane := PlaneMesh.new()
	plane.size = Vector2(plaza_half * 2.0, plaza_half * 2.0)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = plane
	floor_mi.material_override = floor_mat
	floor_mi.position.y = 0.0
	floor_mi.layers = 1
	add_child(floor_mi)

	# Solid granite cliff retaining skirt beneath the floating mountain terrace slab
	_add_box(self, Vector3(plaza_half * 2.0 + 0.9, 5.2, plaza_half * 2.0 + 0.9), Vector3(0.0, -2.62, 0.0), _mat_granite)

	# Low open carved Fujian granite terrace balustrades ("青斗石望柱矮栏") overlooking the misty valley instead of full walled enclosure
	_add_stone_balustrade(Vector3(-plaza_half + 0.35, 0.0, -1.4), Vector3(-plaza_half + 0.35, 0.0, plaza_half - 0.35), 9)
	_add_stone_balustrade(Vector3(plaza_half - 0.35, 0.0, -1.4), Vector3(plaza_half - 0.35, 0.0, plaza_half - 0.35), 9)
	# Southern cliffside open edge framing a wide central temple mountain-stair entry gap
	_add_stone_balustrade(Vector3(-plaza_half + 0.35, 0.0, plaza_half - 0.35), Vector3(-4.2, 0.0, plaza_half - 0.35), 6)
	_add_stone_balustrade(Vector3(4.2, 0.0, plaza_half - 0.35), Vector3(plaza_half - 0.35, 0.0, plaza_half - 0.35), 6)
	# Open NW & NE northern terrace low cliff rails beside the main hall revealing the misty Kaiyuan Twin Pagodas cleanly
	_add_stone_balustrade(Vector3(-plaza_half + 0.35, 0.0, -plaza_half + 0.35), Vector3(-11.2, 0.0, -plaza_half + 0.35), 3)
	_add_stone_balustrade(Vector3(11.2, 0.0, -plaza_half + 0.35), Vector3(plaza_half - 0.35, 0.0, -plaza_half + 0.35), 3)
	# Wide descending southern granite temple steps vanishing softly downward into valley fog
	for si in 5:
		var sw := 8.8 + float(si) * 0.45
		_add_box(self, Vector3(sw, 0.34, 0.95), Vector3(0.0, -0.17 - float(si) * 0.30, plaza_half + 0.45 + float(si) * 0.78), _mat_granite)

func _add_stone_balustrade(p_from: Vector3, p_to: Vector3, bays: int) -> void:
	var diff := p_to - p_from
	var total_len := diff.length()
	if total_len < 0.2 or bays <= 0:
		return
	var dir := diff / total_len
	var rot_y := atan2(dir.x, dir.z) - PI * 0.5
	var g := Node3D.new()
	g.position = p_from
	g.rotation.y = rot_y
	add_child(g)
	# Stepped granite curb plinth, molded carved relief panel rails & double-beveled handrail top
	_add_box(g, Vector3(total_len + 0.36, 0.14, 0.58), Vector3(total_len * 0.5, 0.07, 0.0), _mat_granite)
	_add_box(g, Vector3(total_len + 0.28, 0.16, 0.46), Vector3(total_len * 0.5, 0.22, 0.0), _mat_granite)
	_add_box(g, Vector3(total_len, 0.34, 0.12), Vector3(total_len * 0.5, 0.46, 0.0), _mat_granite_carved)
	_add_box(g, Vector3(total_len, 0.06, 0.22), Vector3(total_len * 0.5, 0.32, 0.0), _mat_granite)
	_add_box(g, Vector3(total_len, 0.06, 0.24), Vector3(total_len * 0.5, 0.61, 0.0), _mat_granite)
	_add_box(g, Vector3(total_len + 0.24, 0.12, 0.34), Vector3(total_len * 0.5, 0.70, 0.0), _mat_granite)
	var bay_span := total_len / float(bays)
	var post_box := BoxMesh.new()
	post_box.size = Vector3(0.28, 0.94, 0.28)
	var post_cap := BoxMesh.new()
	post_cap.size = Vector3(0.35, 0.07, 0.35)
	var neck_cyl := CylinderMesh.new()
	neck_cyl.top_radius = 0.08
	neck_cyl.bottom_radius = 0.11
	neck_cyl.height = 0.08
	neck_cyl.radial_segments = 8
	var lotus_bud := SphereMesh.new()
	lotus_bud.radius = 0.135
	lotus_bud.height = 0.25
	lotus_bud.radial_segments = 10
	var tip_cone := CylinderMesh.new()
	tip_cone.top_radius = 0.015
	tip_cone.bottom_radius = 0.075
	tip_cone.height = 0.10
	tip_cone.radial_segments = 8
	var rel_box := BoxMesh.new()
	rel_box.size = Vector3(maxf(0.25, bay_span - 0.56), 0.17, 0.17)
	var med_box := BoxMesh.new()
	med_box.size = Vector3(0.14, 0.14, 0.20)
	for i in bays + 1:
		var x := (float(i) / float(bays)) * total_len
		var pm := MeshInstance3D.new()
		pm.mesh = post_box
		pm.material_override = _mat_granite
		pm.position = Vector3(x, 0.47, 0.0)
		g.add_child(pm)
		var pc := MeshInstance3D.new()
		pc.mesh = post_cap
		pc.material_override = _mat_granite_carved
		pc.position = Vector3(x, 0.96, 0.0)
		g.add_child(pc)
		var nk := MeshInstance3D.new()
		nk.mesh = neck_cyl
		nk.material_override = _mat_granite
		nk.position = Vector3(x, 1.03, 0.0)
		g.add_child(nk)
		var fm := MeshInstance3D.new()
		fm.mesh = lotus_bud
		fm.material_override = _mat_granite_carved
		fm.position = Vector3(x, 1.15, 0.0)
		g.add_child(fm)
		var tp := MeshInstance3D.new()
		tp.mesh = tip_cone
		tp.material_override = _mat_granite_carved
		tp.position = Vector3(x, 1.29, 0.0)
		g.add_child(tp)
		if i < bays:
			var mx := x + bay_span * 0.5
			var rm := MeshInstance3D.new()
			rm.mesh = rel_box
			rm.material_override = _mat_granite
			rm.position = Vector3(mx, 0.465, 0.0)
			g.add_child(rm)
			var mm := MeshInstance3D.new()
			mm.mesh = med_box
			mm.material_override = _mat_granite_carved
			mm.position = Vector3(mx, 0.465, 0.0)
			mm.rotation.z = PI * 0.25
			g.add_child(mm)

func _build_north_main_hall() -> void:
	# Grand 5-bay Northern Song Minnan ancestral temple hall ("清水古岩正殿") anchoring North (-Z) behind Boss
	var hall := Node3D.new()
	hall.position = Vector3(0.0, 0.0, -17.9)
	add_child(hall)

	var hall_w := 21.2
	var bay_w := 3.95
	var terrace_h := 0.86

	# 3-step wide Fujian granite terrace platform ("三阶青石丹墀")
	_add_box(hall, Vector3(hall_w + 3.2, 0.30, 7.6), Vector3(0.0, 0.15, 0.55), _mat_granite)
	_add_box(hall, Vector3(hall_w + 2.1, 0.30, 6.7), Vector3(0.0, 0.44, 0.10), _mat_granite)
	_add_box(hall, Vector3(hall_w + 1.0, 0.30, 5.9), Vector3(0.0, 0.72, -0.32), _mat_granite)

	# Flared granite cheek-walls topped with iconic Quanzhou carved drum stones & crouching Huian granite lions ("抱鼓石 / 镇门石狮")
	for sgn: float in [-1.0, 1.0]:
		_add_box(hall, Vector3(0.62, 0.72, 2.42), Vector3(sgn * 3.22, 0.42, 2.24), _mat_granite)
		_add_box(hall, Vector3(0.70, 0.10, 2.52), Vector3(sgn * 3.22, 0.79, 2.24), _mat_granite_carved)
		_add_stone_guardian_drum(hall, Vector3(sgn * 3.22, 0.84, 2.72), sgn)
	# Outer corner terrace dwarf step posts framing the 3-step granite dais cleanly
	for sgn: float in [-1.0, 1.0]:
		_add_box(hall, Vector3(0.42, 0.88, 0.42), Vector3(sgn * (hall_w * 0.5 + 1.15), 0.44, 4.02), _mat_granite)
		_add_box(hall, Vector3(0.50, 0.09, 0.50), Vector3(sgn * (hall_w * 0.5 + 1.15), 0.91, 4.02), _mat_granite_carved)
		var orb := SphereMesh.new()
		orb.radius = 0.16
		orb.height = 0.28
		orb.radial_segments = 10
		var omi := MeshInstance3D.new()
		omi.mesh = orb
		omi.material_override = _mat_granite_carved
		omi.position = Vector3(sgn * (hall_w * 0.5 + 1.15), 1.08, 4.02)
		hall.add_child(omi)

	# Central inclined carved granite imperial spirit ramp ("丹墀御路 / 龙陛") embedded in the three dais steps
	var ramp := Node3D.new()
	ramp.position = Vector3(0.0, 0.46, 3.28)
	ramp.rotation.x = 0.34
	_add_box(ramp, Vector3(2.48, 0.14, 2.45), Vector3.ZERO, _mat_granite_carved)
	for sgn: float in [-1.0, 1.0]:
		_add_box(ramp, Vector3(0.20, 0.22, 2.50), Vector3(sgn * 1.16, 0.04, 0.0), _mat_granite)
	for ri in 4:
		var rz := lerpf(-0.78, 0.78, float(ri) / 3.0)
		_add_box(ramp, Vector3(1.66 - absf(rz) * 0.25, 0.07, 0.22), Vector3(0.0, 0.09, rz), _mat_granite)
	var r_med := TorusMesh.new()
	r_med.inner_radius = 0.28
	r_med.outer_radius = 0.44
	r_med.rings = 16
	var rmi := MeshInstance3D.new()
	rmi.mesh = r_med
	rmi.material_override = _mat_granite
	rmi.position = Vector3(0.0, 0.10, 0.0)
	ramp.add_child(rmi)
	hall.add_child(ramp)

	# 6 front oxblood-cinnabar timber columns on carved granite drum plinths ("鼓形柱础") + bronze collar bands
	var col_h := 4.95
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.28
	col_mesh.bottom_radius = 0.33
	col_mesh.height = col_h
	col_mesh.radial_segments = 16
	var col_ring := TorusMesh.new()
	col_ring.inner_radius = 0.30
	col_ring.outer_radius = 0.38
	col_ring.rings = 16
	col_ring.ring_segments = 6

	var xs: Array[float] = [-9.875, -5.925, -1.975, 1.975, 5.925, 9.875]
	for i in xs.size():
		var cx: float = xs[i]
		var z_col := 1.48
		if i == 2 or i == 3:
			# Iconic Quanzhou sculpted Huian blue-green granite coiled-dragon entrance columns ("惠安青斗石盘龙柱")
			_add_dragon_pillar(hall, Vector3(cx, terrace_h, z_col), col_h + 0.52, i == 3)
		else:
			var pl := MeshInstance3D.new()
			pl.mesh = _mesh_plinth
			pl.material_override = _mat_granite
			pl.position = Vector3(cx, terrace_h, z_col)
			pl.scale = Vector3(0.86, 0.76, 0.86)
			hall.add_child(pl)

			var ring := MeshInstance3D.new()
			ring.mesh = col_ring
			ring.material_override = _mat_gold
			ring.position = Vector3(cx, terrace_h + 0.55, z_col)
			hall.add_child(ring)

			var col := MeshInstance3D.new()
			col.mesh = col_mesh
			col.material_override = _mat_lacquer
			col.position = Vector3(cx, terrace_h + 0.52 + col_h * 0.5, z_col)
			hall.add_child(col)

			var top_ring := MeshInstance3D.new()
			top_ring.mesh = col_ring
			top_ring.material_override = _mat_gold
			top_ring.position = Vector3(cx, terrace_h + col_h - 0.04, z_col)
			top_ring.scale = Vector3(0.88, 0.88, 0.88)
			hall.add_child(top_ring)

		# Square dressed granite sub-plinth grounding each drum column base onto the terrace
		_add_box(hall, Vector3(1.18, 0.11, 1.18), Vector3(cx, terrace_h + 0.055, z_col), _mat_granite_carved)

		# Carved openwork Queti filigree brackets ("雀替") flaring left & right under the main lintel beam
		if i > 0:
			_add_queti_bracket(hall, Vector3(cx - 0.30, terrace_h + col_h - 0.04, z_col), -1.0, 1.0)
		if i < xs.size() - 1:
			_add_queti_bracket(hall, Vector3(cx + 0.30, terrace_h + col_h - 0.04, z_col), 1.0, 1.0)

		# Subtle lacquered couplet wood plaques ("抱柱联板") hugging the inner flanking cinnabar columns
		if i == 1 or i == 4:
			var cpl := Node3D.new()
			cpl.position = Vector3(cx, terrace_h + 3.05, z_col + 0.33)
			_add_box(cpl, Vector3(0.32, 3.02, 0.05), Vector3.ZERO, _mat_gold)
			_add_box(cpl, Vector3(0.24, 2.86, 0.07), Vector3.ZERO, _mat_plaque)
			for ci in 7:
				var cy := lerpf(1.06, -1.06, float(ci) / 6.0)
				_add_box(cpl, Vector3(0.11, 0.13, 0.085), Vector3(0.0, cy, 0.0), _mat_gold)
			hall.add_child(cpl)

		# Carved stepped Song/Minnan dougong eaves bracket cluster ("斗拱") + hanging lotus pendant ("垂花吊筒")
		_add_dougong_cluster(hall, Vector3(cx, terrace_h + col_h + 0.48, z_col), 1.04)
		if i < xs.size() - 1:
			var mid_x := (cx + xs[i + 1]) * 0.5
			_add_dougong_cluster(hall, Vector3(mid_x, terrace_h + col_h + 0.52, z_col), 0.80)
			_add_hanging_lotus_drop(hall, Vector3(mid_x, terrace_h + col_h + 0.14, z_col + 0.36), 0.92 if i == 2 else 0.74)

	# Layered dark camphor architrave beams ("大额枋 / 平板枋 / 挑檐桁") with gilt frieze moldings & bronze bosses
	_add_box(hall, Vector3(hall_w + 1.4, 0.40, 0.48), Vector3(0.0, terrace_h + col_h + 0.22, 1.48), _mat_timber)
	_add_box(hall, Vector3(hall_w + 1.25, 0.08, 0.55), Vector3(0.0, terrace_h + col_h + 0.02, 1.48), _mat_gold)
	_add_box(hall, Vector3(hall_w + 1.55, 0.14, 0.62), Vector3(0.0, terrace_h + col_h + 0.44, 1.52), _mat_timber)
	_add_box(hall, Vector3(hall_w + 1.35, 0.06, 0.64), Vector3(0.0, terrace_h + col_h + 0.36, 1.54), _mat_gold)
	_add_box(hall, Vector3(hall_w + 2.2, 0.18, 0.22), Vector3(0.0, terrace_h + col_h + 0.66, 2.38), _mat_timber)
	for si in 17:
		var sx := lerpf(-hall_w * 0.47, hall_w * 0.47, float(si) / 16.0)
		_add_box(hall, Vector3(0.09, 0.09, 0.06), Vector3(sx, terrace_h + col_h + 0.22, 1.74), _mat_gold)

	# Centered ornate Ming/Song antique gold-framed horizontal plaque ("清水岩" carved Songti gold leaf + chains)
	var plaque_y := terrace_h + col_h - 0.30
	var plaque_z := 1.82
	var plaque_grp := Node3D.new()
	plaque_grp.position = Vector3(0.0, plaque_y, plaque_z)
	plaque_grp.rotation.x = 0.17
	_add_box(plaque_grp, Vector3(3.48, 1.20, 0.10), Vector3(0.0, 0.0, -0.02), _mat_timber)
	_add_box(plaque_grp, Vector3(3.30, 1.06, 0.14), Vector3.ZERO, _mat_gold)
	_add_box(plaque_grp, Vector3(3.04, 0.88, 0.17), Vector3.ZERO, _mat_timber)
	var pq := QuadMesh.new()
	pq.size = Vector2(2.94, 0.84)
	var pmat := StandardMaterial3D.new()
	var ptex := load("res://assets/textures/minnan/plaque_qingshui.png") as Texture2D
	if ptex != null:
		pmat.albedo_texture = ptex
		pmat.albedo_color = Color(0.96, 0.90, 0.80)
		pmat.roughness = 0.38
		pmat.metallic = 0.32
	else:
		pmat.albedo_color = Color(0.06, 0.04, 0.03)
	var pface := MeshInstance3D.new()
	pface.mesh = pq
	pface.material_override = pmat
	pface.position.z = 0.092
	plaque_grp.add_child(pface)
	for sgn: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_add_box(plaque_grp, Vector3(0.20, 0.20, 0.18), Vector3(sgn * 1.58, sy * 0.46, 0.01), _mat_gold)
		# Brass hanging rod hooking plaque cleanly up to the eave architrave
		var rod := CylinderMesh.new()
		rod.top_radius = 0.018
		rod.bottom_radius = 0.018
		rod.height = 0.62
		rod.radial_segments = 6
		var rod_mi := MeshInstance3D.new()
		rod_mi.mesh = rod
		rod_mi.material_override = _mat_bronze
		rod_mi.position = Vector3(sgn * 1.18, 0.72, -0.14)
		rod_mi.rotation.x = -0.34
		plaque_grp.add_child(rod_mi)
	hall.add_child(plaque_grp)

	# Recessed back hall facade (z = -0.78): center 3 bays candlelit lattice doors, outer 2 bays Chuzhuan Rushi masonry
	var wall_z := -0.78
	var wall_h := 5.15
	var center_door_mat := _make_lattice_door_mat(1.08, 0.0)
	var side_door_mat := _make_lattice_door_mat(0.76, 1.9)
	for b in 5:
		var bx := (float(b) - 2.0) * bay_w
		if b >= 1 and b <= 3:
			var q := QuadMesh.new()
			q.size = Vector2(bay_w - 0.22, wall_h - 0.18)
			var dm := MeshInstance3D.new()
			dm.mesh = q
			dm.material_override = center_door_mat if b == 2 else side_door_mat
			dm.position = Vector3(bx, terrace_h + wall_h * 0.5, wall_z)
			hall.add_child(dm)
			# Solid backing blocker + deep carved timber door jambs, transom header & raised granite sill ("门槛 / 抱框")
			_add_box(hall, Vector3(bay_w, wall_h, 0.22), Vector3(bx, terrace_h + wall_h * 0.5, wall_z - 0.16), _mat_timber)
			_add_box(hall, Vector3(bay_w - 0.04, 0.26, 0.36), Vector3(bx, terrace_h + 0.13, wall_z + 0.08), _mat_granite_carved)
			_add_box(hall, Vector3(bay_w - 0.04, 0.24, 0.30), Vector3(bx, terrace_h + wall_h - 0.08, wall_z + 0.08), _mat_timber)
			for ds: float in [-1.0, 1.0]:
				_add_box(hall, Vector3(0.22, wall_h, 0.28), Vector3(bx + ds * (bay_w * 0.5 - 0.10), terrace_h + wall_h * 0.5, wall_z + 0.07), _mat_timber)
			# Decorative timber door lintel studs ("门簪") crowning the central bay
			if b == 2:
				for zi in 4:
					var zx := lerpf(-1.25, 1.25, float(zi) / 3.0)
					_add_box(hall, Vector3(0.16, 0.16, 0.28), Vector3(bx + zx, terrace_h + wall_h - 0.10, wall_z + 0.26), _mat_gold)
		else:
			_add_chuzhuan_panel(hall, Vector3(bx, terrace_h + 0.85, wall_z), bay_w, wall_h - 0.85, 0.45, 0.0)
			# Dressed Fujian granite dado wainscot sill ("柜台脚 / 墙裙") + molded stone trim framing the glazed bamboo window
			_add_box(hall, Vector3(bay_w + 0.08, 0.96, 0.58), Vector3(bx, terrace_h + 0.48, wall_z + 0.04), _mat_granite)
			_add_box(hall, Vector3(bay_w + 0.14, 0.10, 0.66), Vector3(bx, terrace_h + 0.98, wall_z + 0.06), _mat_granite_carved)
			var bwq := QuadMesh.new()
			bwq.size = Vector2(2.35, 2.35)
			var bwm := MeshInstance3D.new()
			bwm.mesh = bwq
			bwm.material_override = _mat_bamboo_win
			bwm.position = Vector3(bx, terrace_h + 2.92, wall_z + 0.24)
			hall.add_child(bwm)
			_add_box(hall, Vector3(2.68, 0.18, 0.24), Vector3(bx, terrace_h + 4.14, wall_z + 0.27), _mat_granite_carved)
			_add_box(hall, Vector3(2.74, 0.20, 0.28), Vector3(bx, terrace_h + 1.69, wall_z + 0.28), _mat_granite_carved)
			for ws: float in [-1.0, 1.0]:
				_add_box(hall, Vector3(0.18, 2.46, 0.22), Vector3(bx + ws * 1.24, terrace_h + 2.92, wall_z + 0.26), _mat_granite)
			# Alternating Quanzhou white-granite quoin corner teeth ("白石马齿压角") framing the outer facade edges
			var edge_x := bx + (-bay_w * 0.46 if b == 0 else bay_w * 0.46)
			for qi in 6:
				var qw := 0.58 if qi % 2 == 0 else 0.36
				_add_box(hall, Vector3(qw, 0.58, 0.56), Vector3(edge_x, terrace_h + 1.24 + float(qi) * 0.64, wall_z + 0.05), _mat_granite)

	# Gable side return walls closing left & right flanks of the northern hall
	for sgn: float in [-1.0, 1.0]:
		_add_chuzhuan_panel(hall, Vector3(sgn * (hall_w * 0.5 + 0.15), terrace_h, -0.45), 5.6, wall_h + 0.8, 0.5, sgn * PI * 0.5)

	# Solid recessed veranda dark timber ceiling soffit hiding roof gaps from low-angle Boss close-ups
	_add_box(hall, Vector3(hall_w + 1.2, 0.24, 3.8), Vector3(0.0, terrace_h + col_h + 0.56, 0.52), _mat_timber)

	# LOWER TIER sweeping terracotta eaves roof with split curved Minnan swallowtail ridge horns ("重檐下檐燕尾脊")
	var low_roof := _build_swallowtail_roof(23.8, 4.9, 2.35, 1.52, 2.25, 1.48)
	low_roof.position = Vector3(0.0, terrace_h + col_h + 0.50, -0.35)
	hall.add_child(low_roof)

	# UPPER CLERESTORY STORY supporting the grand soaring upper palace roof
	var up_base_y := terrace_h + col_h + 2.30
	var up_w := 14.8
	var up_h := 2.05
	_add_box(hall, Vector3(up_w, up_h, 4.1), Vector3(0.0, up_base_y + up_h * 0.5, -0.95), _mat_timber)
	var clerestory_mat := _make_lattice_door_mat(0.46, 3.4)
	for b in 3:
		var q := QuadMesh.new()
		q.size = Vector2(3.65, 1.42)
		var cm := MeshInstance3D.new()
		cm.mesh = q
		cm.material_override = clerestory_mat
		cm.position = Vector3((float(b) - 1.0) * 4.1, up_base_y + up_h * 0.52, 1.13)
		hall.add_child(cm)
	# Upper clerestory cinnabar pilasters, gilded fascia trim & delicate Song waist railing ("平座护栏")
	for px: float in [-7.25, -6.12, -2.05, 2.05, 6.12, 7.25]:
		_add_box(hall, Vector3(0.24, up_h + 0.06, 0.28), Vector3(px, up_base_y + up_h * 0.5, 1.14), _mat_lacquer)
	_add_box(hall, Vector3(up_w + 0.8, 0.14, 0.34), Vector3(0.0, up_base_y + up_h - 0.14, 1.16), _mat_timber)
	_add_box(hall, Vector3(up_w + 0.6, 0.06, 0.38), Vector3(0.0, up_base_y + up_h - 0.24, 1.18), _mat_gold)
	_add_box(hall, Vector3(up_w + 1.2, 0.09, 0.14), Vector3(0.0, up_base_y + 0.46, 1.42), _mat_lacquer)
	_add_box(hall, Vector3(up_w + 1.2, 0.05, 0.16), Vector3(0.0, up_base_y + 0.52, 1.42), _mat_gold)
	for ri in 13:
		var rx := lerpf(-up_w * 0.49, up_w * 0.49, float(ri) / 12.0)
		_add_box(hall, Vector3(0.09, 0.52, 0.10), Vector3(rx, up_base_y + 0.24, 1.42), _mat_timber)
	for i in 7:
		var dx := lerpf(-6.75, 6.75, float(i) / 6.0)
		_add_dougong_cluster(hall, Vector3(dx, up_base_y + up_h - 0.02, 1.20), 0.72)

	# UPPER TIER soaring iconic twin-forked swallowtail roof + Quanzhou Jianci cut-porcelain twin dragons & pearl ("剪瓷雕 · 双龙抢珠")
	var up_roof := _build_swallowtail_roof(17.8, 4.3, 2.75, 1.72, 2.85, 1.95)
	up_roof.position = Vector3(0.0, up_base_y + up_h - 0.05, -0.95)
	_add_jianci_double_dragons(up_roof, 2.75 + 0.56)
	hall.add_child(up_roof)

	# Hanging swaying Quanzhou oiled-paper red lanterns along all 5 veranda bays (larger pair flanking center entrance)
	var lan_y := terrace_h + col_h + 0.16
	var lan_specs := [
		[-8.25, 0.90, 0.96, 0.3],
		[-4.65, 0.98, 1.06, 1.5],
		[-2.12, 1.18, 1.18, 2.4],
		[2.12, 1.18, 1.18, 3.8],
		[4.65, 0.98, 1.06, 4.9],
		[8.25, 0.90, 0.96, 5.7],
	]
	for ls in lan_specs:
		_add_hanging_lantern(hall, Vector3(float(ls[0]), lan_y, 2.08), 0.78, float(ls[1]), float(ls[2]), float(ls[3]))

func _build_cloister_ring() -> void:
	# Authentic orthogonal Minnan "三合院 · 东西护厝" flanking wings (strict 90° layout, NOT a closed circular wall!)
	# Leaves NW/NE sky open around the Kaiyuan Twin Pagodas and opens the entire southern half toward misty mountain night clouds
	var specs := [
		[Vector3(18.1, 0.0, -8.8), -PI * 0.5], # East wing facing West (-X)
		[Vector3(-18.1, 0.0, -8.8), PI * 0.5], # West wing facing East (+X)
	]
	var wing_w := 14.8
	var plinth_h := 0.58
	var col_h := 4.15

	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.24
	col_mesh.bottom_radius = 0.28
	col_mesh.height = col_h
	col_mesh.radial_segments = 12

	for idx in specs.size():
		var wing := Node3D.new()
		wing.position = specs[idx][0] as Vector3
		wing.rotation.y = float(specs[idx][1])
		add_child(wing)

		# Two-tier straight granite veranda terrace slab ("台明 / 阶石")
		_add_box(wing, Vector3(wing_w + 1.8, 0.28, 5.25), Vector3(0.0, 0.14, 0.42), _mat_granite)
		_add_box(wing, Vector3(wing_w + 1.1, plinth_h, 4.55), Vector3(0.0, plinth_h * 0.5, 0.12), _mat_granite)

		var wall_z := -0.95
		var wall_h := 4.45
		_add_box(wing, Vector3(wing_w + 1.0, 0.88, 0.56), Vector3(0.0, plinth_h + 0.44, wall_z + 0.03), _mat_granite)
		_add_chuzhuan_panel(wing, Vector3(-4.8, plinth_h + 0.84, wall_z), 5.4, wall_h - 0.84, 0.48, 0.0)
		_add_chuzhuan_panel(wing, Vector3(4.8, plinth_h + 0.84, wall_z), 5.4, wall_h - 0.84, 0.48, 0.0)

		# Center recessed candlelit lattice doorway flanked by iconic Quanzhou emerald-glazed bamboo windows
		var q := QuadMesh.new()
		q.size = Vector2(4.0, wall_h - 0.25)
		var dm := MeshInstance3D.new()
		dm.mesh = q
		dm.material_override = _make_lattice_door_mat(0.62, float(idx) * 1.9)
		dm.position = Vector3(0.0, plinth_h + wall_h * 0.5, wall_z + 0.04)
		wing.add_child(dm)
		_add_box(wing, Vector3(4.2, wall_h, 0.24), Vector3(0.0, plinth_h + wall_h * 0.5, wall_z - 0.15), _mat_timber)
		_add_box(wing, Vector3(4.2, 0.22, 0.32), Vector3(0.0, plinth_h + 0.11, wall_z + 0.08), _mat_granite_carved)
		for ds: float in [-1.0, 1.0]:
			_add_box(wing, Vector3(0.20, wall_h, 0.26), Vector3(ds * 2.02, plinth_h + wall_h * 0.5, wall_z + 0.07), _mat_timber)

		for sx: float in [-4.8, 4.8]:
			var wq := QuadMesh.new()
			wq.size = Vector2(2.30, 2.30)
			var wm := MeshInstance3D.new()
			wm.mesh = wq
			wm.material_override = _mat_bamboo_win
			wm.position = Vector3(sx, plinth_h + 2.74, wall_z + 0.255)
			wing.add_child(wm)
			_add_box(wing, Vector3(2.56, 0.16, 0.20), Vector3(sx, plinth_h + 3.90, wall_z + 0.27), _mat_granite)
			_add_box(wing, Vector3(2.62, 0.18, 0.24), Vector3(sx, plinth_h + 1.58, wall_z + 0.27), _mat_granite)

		# Clean closed Chuzhuan Rushi gable end walls with white-granite corner quoin teeth ("马齿压角")
		for end_s: float in [-1.0, 1.0]:
			_add_chuzhuan_panel(wing, Vector3(end_s * (wing_w * 0.5 + 0.15), plinth_h, 0.05), 3.6, wall_h + 0.4, 0.46, end_s * PI * 0.5)
			for qi in 5:
				var qw := 0.50 if qi % 2 == 0 else 0.30
				_add_box(wing, Vector3(qw, 0.56, 0.56), Vector3(end_s * (wing_w * 0.5), plinth_h + 1.18 + float(qi) * 0.64, wall_z + 0.05), _mat_granite)

		# 4 weathered cinnabar veranda pillars with granite drum plinths, gilt collars, Queti brackets & dougong
		var wing_xs: Array[float] = [-6.8, -2.15, 2.15, 6.8]
		var w_ring := TorusMesh.new()
		w_ring.inner_radius = 0.24
		w_ring.outer_radius = 0.31
		w_ring.rings = 12
		for wi in wing_xs.size():
			var cx: float = wing_xs[wi]
			_add_box(wing, Vector3(0.98, 0.09, 0.98), Vector3(cx, plinth_h + 0.045, 1.32), _mat_granite_carved)
			var pl := MeshInstance3D.new()
			pl.mesh = _mesh_plinth
			pl.material_override = _mat_granite
			pl.position = Vector3(cx, plinth_h, 1.32)
			pl.scale = Vector3(0.72, 0.64, 0.72)
			wing.add_child(pl)

			for ry: float in [plinth_h + 0.44, plinth_h + col_h - 0.06]:
				var wr := MeshInstance3D.new()
				wr.mesh = w_ring
				wr.material_override = _mat_gold
				wr.position = Vector3(cx, ry, 1.32)
				wing.add_child(wr)

			var col := MeshInstance3D.new()
			col.mesh = col_mesh
			col.material_override = _mat_lacquer
			col.position = Vector3(cx, plinth_h + 0.42 + col_h * 0.5, 1.32)
			wing.add_child(col)
			_add_dougong_cluster(wing, Vector3(cx, plinth_h + col_h + 0.38, 1.32), 0.78)
			if wi > 0:
				_add_queti_bracket(wing, Vector3(cx - 0.25, plinth_h + col_h - 0.05, 1.32), -1.0, 0.76)
			if wi < wing_xs.size() - 1:
				_add_queti_bracket(wing, Vector3(cx + 0.25, plinth_h + col_h - 0.05, 1.32), 1.0, 0.76)
				var wmid := (cx + wing_xs[wi + 1]) * 0.5
				_add_dougong_cluster(wing, Vector3(wmid, plinth_h + col_h + 0.41, 1.32), 0.62)
				_add_hanging_lotus_drop(wing, Vector3(wmid, plinth_h + col_h + 0.10, 1.62), 0.62)

		_add_box(wing, Vector3(wing_w + 1.6, 0.34, 0.42), Vector3(0.0, plinth_h + col_h + 0.18, 1.32), _mat_timber)
		_add_box(wing, Vector3(wing_w + 1.45, 0.07, 0.48), Vector3(0.0, plinth_h + col_h + 0.02, 1.32), _mat_gold)
		_add_box(wing, Vector3(wing_w + 1.4, 0.22, 3.2), Vector3(0.0, plinth_h + col_h + 0.46, 0.28), _mat_timber)

		var roof := _build_swallowtail_roof(wing_w + 2.4, 3.85, 2.05, 1.05, 1.85, 1.25)
		roof.position = Vector3(0.0, plinth_h + col_h + 0.36, -0.25)
		wing.add_child(roof)

		var ly := plinth_h + col_h + 0.10
		for lx: float in [-4.5, -1.65, 1.65, 4.5]:
			_add_hanging_lantern(wing, Vector3(lx, ly, 1.88), 0.68, 0.86, 0.92, float(idx) * 2.1 + lx * 0.4)

	# Low traditional Minnan tile-capped garden link screens ("矮垣漏窗") softly uniting the main hall & wings while leaving Twin Pagodas wide open
	for sgn: float in [-1.0, 1.0]:
		var scr := Node3D.new()
		scr.position = Vector3(sgn * 14.0, 0.0, -16.85)
		add_child(scr)
		var sw := 6.2
		_add_box(scr, Vector3(sw + 0.3, 0.68, 0.60), Vector3(0.0, 0.34, 0.0), _mat_granite)
		_add_box(scr, Vector3(sw + 0.36, 0.09, 0.68), Vector3(0.0, 0.72, 0.0), _mat_granite_carved)
		_add_chuzhuan_panel(scr, Vector3(0.0, 0.74, 0.0), sw, 1.56, 0.44, 0.0)
		# Centered glazed bamboo lattice window framed in carved octagonal granite molding
		var mq := QuadMesh.new()
		mq.size = Vector2(1.24, 1.24)
		var mmi := MeshInstance3D.new()
		mmi.mesh = mq
		mmi.material_override = _mat_bamboo_win
		mmi.position = Vector3(0.0, 1.52, 0.235)
		scr.add_child(mmi)
		var mframe := TorusMesh.new()
		mframe.inner_radius = 0.62
		mframe.outer_radius = 0.74
		mframe.rings = 8
		mframe.ring_segments = 6
		var mf_mi := MeshInstance3D.new()
		mf_mi.mesh = mframe
		mf_mi.material_override = _mat_granite_carved
		mf_mi.rotation = Vector3(PI * 0.5, 0.0, PI / 8.0)
		mf_mi.position = Vector3(0.0, 1.52, 0.25)
		scr.add_child(mf_mi)
		# Small pitched terracotta barrel-tile coping cap + oyster-shell lime spine & end curls
		var cap_l := _add_box(scr, Vector3(sw + 0.75, 0.14, 0.68), Vector3(0.0, 2.48, 0.26), _mat_roof)
		cap_l.rotation.x = 0.44
		var cap_r := _add_box(scr, Vector3(sw + 0.75, 0.14, 0.68), Vector3(0.0, 2.48, -0.26), _mat_roof)
		cap_r.rotation.x = -0.44
		_add_box(scr, Vector3(sw + 0.84, 0.18, 0.20), Vector3(0.0, 2.66, 0.0), _mat_ridge_dark)
		_add_box(scr, Vector3(sw + 0.90, 0.08, 0.24), Vector3(0.0, 2.77, 0.0), _mat_ridge_lime)

func _build_swallowtail_roof(width: float, half_depth: float, height: float, corner_lift: float, tail_out: float, tail_rise: float) -> Node3D:
	var root := Node3D.new()
	var hw := width * 0.5
	var seg_u := 18
	var seg_v := 8
	var ridge_sag := height * 0.22

	# Front (+Z) and back (-Z) concave swept terracotta slopes
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		for iu in seg_u:
			var u0 := lerpf(-1.0, 1.0, float(iu) / float(seg_u))
			var u1 := lerpf(-1.0, 1.0, float(iu + 1) / float(seg_u))
			for iv in seg_v:
				var v0 := float(iv) / float(seg_v)
				var v1 := float(iv + 1) / float(seg_v)
				var p00 := _roof_point(u0, v0, hw, half_depth, height, ridge_sag, corner_lift, side)
				var p10 := _roof_point(u1, v0, hw, half_depth, height, ridge_sag, corner_lift, side)
				var p11 := _roof_point(u1, v1, hw, half_depth, height, ridge_sag, corner_lift, side)
				var p01 := _roof_point(u0, v1, hw, half_depth, height, ridge_sag, corner_lift, side)
				var tu0 := (u0 * 0.5 + 0.5) * (width / 2.2)
				var tu1 := (u1 * 0.5 + 0.5) * (width / 2.2)
				var tv0 := v0 * (half_depth / 1.95)
				var tv1 := v1 * (half_depth / 1.95)
				if side > 0.0:
					_emit_quad_cw(st, p01, p11, p10, p00, Vector2(tu0, tv1), Vector2(tu1, tv1), Vector2(tu1, tv0), Vector2(tu0, tv0))
				else:
					_emit_quad_cw(st, p11, p01, p00, p10, Vector2(tu1, tv1), Vector2(tu0, tv1), Vector2(tu0, tv0), Vector2(tu1, tv0))
	st.generate_normals()
	st.generate_tangents()
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = st.commit()
	roof_mi.material_override = _mat_roof
	root.add_child(roof_mi)

	# Eave edge white-lime antique drip trim strip highlighting the sweeping silhouette against night mist
	var drip_pts: Array[Vector3] = []
	for iu in seg_u + 1:
		var u := lerpf(-1.0, 1.0, float(iu) / float(seg_u))
		drip_pts.append(_roof_point(u, 1.0, hw, half_depth, height, ridge_sag, corner_lift, 1.0))
	root.add_child(_make_ribbon_beam(drip_pts, 0.14, 0.11, _mat_ridge_lime))

	# Sweeping saddle-curve main ceramic ridge ("西施脊") crowned with pale oyster-shell lime trim line
	var ridge_pts: Array[Vector3] = []
	var lime_top_pts: Array[Vector3] = []
	for iu in seg_u + 1:
		var u := lerpf(-1.0, 1.0, float(iu) / float(seg_u))
		var rp := _roof_point(u, 0.0, hw, half_depth, height, ridge_sag, corner_lift, 1.0)
		ridge_pts.append(rp + Vector3(0.0, 0.24, 0.0))
		lime_top_pts.append(rp + Vector3(0.0, 0.49, 0.0))
	root.add_child(_make_ribbon_beam(ridge_pts, 0.50, 0.34, _mat_ridge_dark))
	root.add_child(_make_ribbon_beam(lime_top_pts, 0.16, 0.40, _mat_ridge_lime))

	# Iconic forked twin curved Minnan swallowtail ridge horns ("燕尾脊剪刀双翘角") on both left & right gable peaks
	for end_s: float in [-1.0, 1.0]:
		var anchor := _roof_point(end_s, 0.0, hw, half_depth, height, ridge_sag, corner_lift, 1.0) + Vector3(0.0, 0.30, 0.0)
		for fork_idx in 2:
			var is_upper := (fork_idx == 0)
			var fork_z := 0.22 if is_upper else -0.22
			var f_rise := tail_rise * (1.06 if is_upper else 0.72)
			var f_out := tail_out * (0.94 if is_upper else 1.12)
			var pts: Array[Vector3] = []
			var r_h := 0.30
			var r_w := 0.18
			var steps := 9
			for k in steps + 1:
				var t := float(k) / float(steps)
				var p0 := anchor
				var p1 := anchor + Vector3(end_s * f_out * 0.62, f_rise * 0.22, fork_z * 0.45)
				var p2 := anchor + Vector3(end_s * f_out, f_rise, fork_z)
				var q0 := p0.lerp(p1, t)
				var q1 := p1.lerp(p2, t)
				pts.append(q0.lerp(q1, t))
			root.add_child(_make_tapered_horn(pts, r_h, r_w, _mat_ridge_lime))

		# Hip diagonal corner ridges ("垂脊") sweeping gracefully down to the upturned front eaves tips
		var hip_pts: Array[Vector3] = []
		for iv in 7:
			var t := float(iv) / 6.0
			hip_pts.append(_roof_point(end_s, t, hw, half_depth, height, ridge_sag, corner_lift, 1.0) + Vector3(0.0, 0.14, 0.0))
		root.add_child(_make_ribbon_beam(hip_pts, 0.24, 0.20, _mat_ridge_lime))

	# Rhythmic dark timber under-eave rafter tails ("椽子") visible on heroic upward camera tilts
	var rafter_count := int(clampf(width / 0.88, 10.0, 26.0))
	var raf_mesh := BoxMesh.new()
	raf_mesh.size = Vector3(0.11, 0.12, half_depth * 0.96)
	for i in rafter_count:
		var u := lerpf(-0.96, 0.96, float(i) / float(rafter_count - 1))
		var p_top := _roof_point(u, 0.08, hw, half_depth, height, ridge_sag, corner_lift, 1.0)
		var p_bot := _roof_point(u, 0.98, hw, half_depth, height, ridge_sag, corner_lift, 1.0)
		var mid := (p_top + p_bot) * 0.5 + Vector3(0.0, -0.14, 0.0)
		var rm := MeshInstance3D.new()
		rm.mesh = raf_mesh
		rm.material_override = _mat_timber
		rm.position = mid
		rm.rotation.x = atan2(p_top.y - p_bot.y, p_bot.z - p_top.z)
		root.add_child(rm)

	# Row of circular embossed eaves barrel-tile end-caps ("瓦当 / 滴水") tracing the sweeping front eaves curve
	var cap_n := int(clampf(width / 0.46, 20.0, 52.0))
	var tile_cap := CylinderMesh.new()
	tile_cap.top_radius = 0.082
	tile_cap.bottom_radius = 0.082
	tile_cap.height = 0.14
	tile_cap.radial_segments = 10
	var tile_boss := CylinderMesh.new()
	tile_boss.top_radius = 0.044
	tile_boss.bottom_radius = 0.044
	tile_boss.height = 0.03
	tile_boss.radial_segments = 8
	for ci in cap_n:
		var u := lerpf(-0.985, 0.985, float(ci) / float(cap_n - 1))
		var pe := _roof_point(u, 1.0, hw, half_depth, height, ridge_sag, corner_lift, 1.0)
		var tc := MeshInstance3D.new()
		tc.mesh = tile_cap
		tc.material_override = _mat_ridge_dark
		tc.rotation.x = PI * 0.5
		tc.position = pe + Vector3(0.0, 0.03, 0.04)
		root.add_child(tc)
		var tb := MeshInstance3D.new()
		tb.mesh = tile_boss
		tb.material_override = _mat_ridge_lime
		tb.rotation.x = PI * 0.5
		tb.position = pe + Vector3(0.0, 0.03, 0.115)
		root.add_child(tb)

	# Sculpted curling guardian finials ("翘角鳌鱼吻兽") perched at both upturned front eaves tips
	for end_s: float in [-1.0, 1.0]:
		var tip := _roof_point(end_s, 0.92, hw, half_depth, height, ridge_sag, corner_lift, 1.0)
		var curl_pts: Array[Vector3] = [
			tip + Vector3(0.0, 0.16, 0.0),
			tip + Vector3(end_s * 0.24, 0.54, 0.22),
			tip + Vector3(end_s * 0.08, 0.88, 0.10),
		]
		root.add_child(_make_tapered_horn(curl_pts, 0.24, 0.14, _mat_ridge_lime))
		var orb := SphereMesh.new()
		orb.radius = 0.068
		orb.height = 0.136
		orb.radial_segments = 8
		var omi := MeshInstance3D.new()
		omi.mesh = orb
		omi.material_override = _mat_gold
		omi.position = tip + Vector3(end_s * 0.09, 0.90, 0.11)
		root.add_child(omi)

	return root

func _roof_point(u: float, v: float, hw: float, half_depth: float, height: float, ridge_sag: float, corner_lift: float, side: float) -> Vector3:
	var u2 := u * u
	var u4 := u2 * u2
	var x := u * hw * (1.0 + 0.055 * v * u2)
	var ridge_y := height + ridge_sag * u2 * 1.15
	# Concave classical Song/Minnan catenary pitch ("举折")
	var drop := height * pow(v, 0.72)
	var eave_flare := corner_lift * u4 * pow(v, 1.45)
	var y := ridge_y - drop + eave_flare
	var z := side * v * half_depth * (1.0 + 0.08 * u2)
	return Vector3(x, y, z)

func _make_ribbon_beam(pts: Array[Vector3], h: float, w: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := h * 0.5
	var hw := w * 0.5
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var tang := (b - a).normalized()
		var side := tang.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		else:
			side = side.normalized()
		var up := side.cross(tang).normalized()
		var a0 := a - side * hw - up * hh
		var a1 := a + side * hw - up * hh
		var a2 := a + side * hw + up * hh
		var a3 := a - side * hw + up * hh
		var b0 := b - side * hw - up * hh
		var b1 := b + side * hw - up * hh
		var b2 := b + side * hw + up * hh
		var b3 := b - side * hw + up * hh
		_emit_quad_cw(st, a3, a2, b2, b3, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a0, a3, b3, b0, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a2, a1, b1, b2, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a1, a0, b0, b1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _make_tapered_horn(pts: Array[Vector3], base_h: float, base_w: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n - 1:
		var t0 := float(i) / float(n - 1)
		var t1 := float(i + 1) / float(n - 1)
		var s0 := maxf(0.08, pow(1.0 - t0, 1.25))
		var s1 := maxf(0.04, pow(1.0 - t1, 1.25))
		var a := pts[i]
		var b := pts[i + 1]
		var tang := (b - a).normalized()
		var side := Vector3(0.0, 0.0, 1.0)
		var up := side.cross(tang).normalized()
		var ha := base_h * 0.5 * s0
		var wa := base_w * 0.5 * s0
		var hb := base_h * 0.5 * s1
		var wb := base_w * 0.5 * s1
		var a0 := a - side * wa - up * ha
		var a1 := a + side * wa - up * ha
		var a2 := a + side * wa + up * ha
		var a3 := a - side * wa + up * ha
		var b0 := b - side * wb - up * hb
		var b1 := b + side * wb - up * hb
		var b2 := b + side * wb + up * hb
		var b3 := b - side * wb + up * hb
		_emit_quad_cw(st, a3, a2, b2, b3, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a0, a3, b3, b0, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a2, a1, b1, b2, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
		_emit_quad_cw(st, a1, a0, b0, b1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _make_drum_plinth_mesh(radius: float, height: float) -> ArrayMesh:
	# Revolved traditional Quanzhou granite drum column base ("鼓形柱础 / 柱珠")
	var profile := [
		Vector2(radius * 1.12, 0.00),
		Vector2(radius * 1.12, 0.22),
		Vector2(radius * 0.86, 0.28),
		Vector2(radius * 1.04, 0.50),
		Vector2(radius * 1.02, 0.68),
		Vector2(radius * 0.78, 0.88),
		Vector2(radius * 0.66, 1.00),
	]
	var segs := 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in profile.size() - 1:
		var p_lo: Vector2 = profile[r]
		var p_hi: Vector2 = profile[r + 1]
		for i in segs:
			var a0 := (float(i) / float(segs)) * TAU
			var a1 := (float(i + 1) / float(segs)) * TAU
			var v00 := Vector3(cos(a0) * p_lo.x, p_lo.y * height, sin(a0) * p_lo.x)
			var v10 := Vector3(cos(a1) * p_lo.x, p_lo.y * height, sin(a1) * p_lo.x)
			var v11 := Vector3(cos(a1) * p_hi.x, p_hi.y * height, sin(a1) * p_hi.x)
			var v01 := Vector3(cos(a0) * p_hi.x, p_hi.y * height, sin(a0) * p_hi.x)
			_emit_quad_cw(st, v00, v10, v11, v01, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	st.generate_normals()
	return st.commit()

func _add_dougong_cluster(parent: Node3D, pos: Vector3, sc: float) -> void:
	# Multi-tiered Northern Song / Minnan dougong bracket set (栌斗 / 华拱 / 瓜子拱 / 慢拱 / 散斗 / 鎏金下昂)
	var g := Node3D.new()
	g.position = pos
	g.scale = Vector3.ONE * sc
	_add_box(g, Vector3(0.58, 0.16, 0.58), Vector3(0.0, -0.02, 0.0), _mat_timber)
	_add_box(g, Vector3(0.64, 0.05, 0.64), Vector3(0.0, 0.07, 0.0), _mat_gold)
	_add_box(g, Vector3(1.16, 0.13, 0.30), Vector3(0.0, 0.14, 0.14), _mat_timber)
	_add_box(g, Vector3(0.32, 0.13, 1.08), Vector3(0.0, 0.15, 0.16), _mat_timber)
	_add_box(g, Vector3(1.56, 0.13, 0.34), Vector3(0.0, 0.28, 0.26), _mat_timber)
	_add_box(g, Vector3(0.36, 0.13, 1.38), Vector3(0.0, 0.29, 0.26), _mat_timber)
	for sx: float in [-0.58, 0.58]:
		_add_box(g, Vector3(0.20, 0.10, 0.22), Vector3(sx, 0.23, 0.16), _mat_timber)
		_add_box(g, Vector3(0.22, 0.10, 0.24), Vector3(sx * 1.24, 0.37, 0.28), _mat_timber)
	# Twin projecting canted Ang lever beaks tipped in antique gold leaf catching lantern uplight
	for ax: float in [-0.14, 0.14]:
		var ang := _add_box(g, Vector3(0.09, 0.10, 0.88), Vector3(ax, 0.14, 0.58), _mat_timber)
		ang.rotation.x = 0.26
		var tip := _add_box(g, Vector3(0.10, 0.08, 0.14), Vector3(ax, 0.04, 0.98), _mat_gold)
		tip.rotation.x = 0.26
	_add_box(g, Vector3(1.22, 0.06, 0.10), Vector3(0.0, 0.28, 0.45), _mat_gold)
	parent.add_child(g)

func _add_queti_bracket(parent: Node3D, pos: Vector3, side_sign: float, sc: float) -> void:
	# Carved stepped corner filigree bracket ("闽南雀替") bridging pillar head smoothly into the lintel architrave
	var g := Node3D.new()
	g.position = pos
	g.scale = Vector3(side_sign * sc, sc, sc)
	_add_box(g, Vector3(0.76, 0.15, 0.18), Vector3(0.38, -0.02, 0.0), _mat_timber)
	_add_box(g, Vector3(0.54, 0.18, 0.15), Vector3(0.27, -0.17, 0.0), _mat_timber)
	_add_box(g, Vector3(0.30, 0.22, 0.14), Vector3(0.15, -0.35, 0.0), _mat_timber)
	_add_box(g, Vector3(0.68, 0.06, 0.21), Vector3(0.34, -0.10, 0.0), _mat_gold)
	_add_box(g, Vector3(0.42, 0.06, 0.19), Vector3(0.21, -0.26, 0.0), _mat_gold)
	var scroll := TorusMesh.new()
	scroll.inner_radius = 0.06
	scroll.outer_radius = 0.11
	scroll.rings = 10
	var smi := MeshInstance3D.new()
	smi.mesh = scroll
	smi.material_override = _mat_gold
	smi.rotation.x = PI * 0.5
	smi.position = Vector3(0.56, -0.16, 0.0)
	g.add_child(smi)
	parent.add_child(g)

func _add_hanging_lotus_drop(parent: Node3D, pos: Vector3, sc: float) -> void:
	# Characteristic Quanzhou carved suspended gilded-lotus eave drop column ("垂花吊筒")
	var g := Node3D.new()
	g.position = pos
	g.scale = Vector3.ONE * sc
	var stem := CylinderMesh.new()
	stem.top_radius = 0.055
	stem.bottom_radius = 0.042
	stem.height = 0.42
	stem.radial_segments = 8
	var sm := MeshInstance3D.new()
	sm.mesh = stem
	sm.material_override = _mat_lacquer
	sm.position.y = -0.21
	g.add_child(sm)
	var collar := TorusMesh.new()
	collar.inner_radius = 0.045
	collar.outer_radius = 0.088
	collar.rings = 10
	var cm := MeshInstance3D.new()
	cm.mesh = collar
	cm.material_override = _mat_gold
	cm.position.y = -0.36
	g.add_child(cm)
	var bud := SphereMesh.new()
	bud.radius = 0.105
	bud.height = 0.24
	bud.radial_segments = 10
	var bm := MeshInstance3D.new()
	bm.mesh = bud
	bm.material_override = _mat_gold
	bm.position.y = -0.49
	g.add_child(bm)
	parent.add_child(g)

func _add_chuzhuan_panel(parent: Node3D, base_pos: Vector3, w: float, h: float, depth: float, rot_y: float) -> void:
	var m := _mat_chuzhuan.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(maxf(1.0, w / 3.15), maxf(1.0, h / 3.15), 1.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, depth)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = base_pos + Vector3(0.0, h * 0.5, 0.0)
	mi.rotation.y = rot_y
	parent.add_child(mi)

func _add_hanging_lantern(parent: Node3D, anchor: Vector3, cord_len: float, sc: float, bright: float, phase: float) -> void:
	var piv := Node3D.new()
	piv.position = anchor
	parent.add_child(piv)

	var cord := CylinderMesh.new()
	cord.top_radius = 0.014
	cord.bottom_radius = 0.014
	cord.height = cord_len
	cord.radial_segments = 6
	var cm := MeshInstance3D.new()
	cm.mesh = cord
	cm.material_override = _mat_bronze
	cm.position.y = -cord_len * 0.5
	piv.add_child(cm)

	var body_y := -cord_len - 0.34 * sc
	var sm := ShaderMaterial.new()
	sm.shader = _lantern_shader
	sm.set_shader_parameter("phase", phase)
	sm.set_shader_parameter("brightness", bright)

	var body := MeshInstance3D.new()
	body.mesh = _mesh_lantern_body
	body.material_override = sm
	body.scale = Vector3.ONE * sc
	body.position.y = body_y
	piv.add_child(body)

	for sy: float in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		cap.mesh = _mesh_lantern_cap
		cap.material_override = _mat_timber
		cap.scale = Vector3.ONE * sc
		cap.position.y = body_y + sy * 0.32 * sc
		piv.add_child(cap)

		var ring := MeshInstance3D.new()
		ring.mesh = _mesh_lantern_ring
		ring.material_override = _mat_gold
		ring.scale = Vector3.ONE * sc
		ring.position.y = body_y + sy * 0.31 * sc
		piv.add_child(ring)

	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.56, 0.08, 0.04)
	tmat.roughness = 0.85
	var tas := MeshInstance3D.new()
	tas.mesh = _mesh_tassel
	tas.material_override = tmat
	tas.scale = Vector3.ONE * sc
	tas.position.y = body_y - 0.54 * sc
	piv.add_child(tas)

	_lanterns.append({"node": piv, "phase": phase})

func _build_kaiyuan_twin_pagodas() -> void:
	# High-resolution photographic Song-dynasty Twin Stone Pagodas of Quanzhou Kaiyuan Temple (镇国东塔 & 仁寿西塔)
	# Mounted as distant depth-tested atmospheric parallax plates beyond the courtyard walls for carved dougong/spire realism at minimal GPU cost
	var specs := [
		["res://assets/textures/minnan/pagoda_east.png", Vector3(18.6, 11.4, -36.5), Vector2(23.0, 34.6), -0.34, 0.28, 0.92, 0.4],
		["res://assets/textures/minnan/pagoda_west.png", Vector3(-18.6, 10.6, -36.5), Vector2(21.4, 32.1), 0.34, 0.31, 0.88, 2.3],
	]
	for sp in specs:
		var mat := ShaderMaterial.new()
		mat.shader = _shader_pagoda_matte
		mat.set_shader_parameter("albedo_tex", load(String(sp[0])))
		mat.set_shader_parameter("fog_color", _fog_base)
		mat.set_shader_parameter("tint_color", Color(0.76, 0.83, 0.94))
		mat.set_shader_parameter("aerial_fog", float(sp[4]))
		mat.set_shader_parameter("base_mist_height", 0.36)
		mat.set_shader_parameter("base_alpha_fade", 0.15)
		mat.set_shader_parameter("exposure", float(sp[5]))
		mat.set_shader_parameter("lamp_boost", 0.55)
		mat.set_shader_parameter("phase", float(sp[6]))
		mat.render_priority = -4
		var q := QuadMesh.new()
		q.size = sp[2] as Vector2
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.position = sp[1] as Vector3
		mi.rotation.y = float(sp[3])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_pagoda_mats.append(mat)

func _add_dragon_pillar(parent: Node3D, base_pos: Vector3, total_h: float, is_right: bool) -> void:
	# Authentic Quanzhou Huian carved blue-green granite coiled-dragon temple pillar ("泉州惠安青斗石盘龙柱")
	var g := Node3D.new()
	g.position = base_pos
	parent.add_child(g)

	var pl := MeshInstance3D.new()
	pl.mesh = _mesh_plinth
	pl.material_override = _mat_granite_carved
	pl.scale = Vector3(0.96, 0.84, 0.96)
	g.add_child(pl)

	# Carved lotus collar & wave plinth band
	var wave := TorusMesh.new()
	wave.inner_radius = 0.28
	wave.outer_radius = 0.44
	wave.rings = 14
	var wmi := MeshInstance3D.new()
	wmi.mesh = wave
	wmi.material_override = _mat_granite_carved
	wmi.position.y = 0.62
	g.add_child(wmi)

	var shaft_h := total_h - 0.58
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.27
	shaft.bottom_radius = 0.32
	shaft.height = shaft_h
	shaft.radial_segments = 16
	var smi := MeshInstance3D.new()
	smi.mesh = shaft
	smi.material_override = _mat_granite_carved
	smi.position.y = 0.58 + shaft_h * 0.5
	g.add_child(smi)

	# High-relief 3D helical stone dragon spiraling 2.35 turns symmetrically inward toward the main doorway
	var dir_s := -1.0 if is_right else 1.0
	var steps := 38
	var body_pts: Array[Vector3] = []
	var crest_pts: Array[Vector3] = []
	for k in steps + 1:
		var t := float(k) / float(steps)
		var ang := dir_s * (t * TAU * 2.35) + (PI * 0.18 if is_right else -PI * 0.18)
		var yy := lerpf(0.76, total_h - 0.36, t) + sin(t * TAU * 4.5) * 0.055
		var rr := lerpf(0.39, 0.33, t) + sin(t * TAU * 5.0) * 0.025
		var pt := Vector3(sin(ang) * rr, yy, cos(ang) * rr)
		body_pts.append(pt)
		crest_pts.append(pt + Vector3(sin(ang), 0.18, cos(ang)).normalized() * 0.105)
	g.add_child(_make_coiled_tube(body_pts, 0.125, 0.048, 8, _mat_granite_carved))
	g.add_child(_make_ribbon_beam(crest_pts, 0.085, 0.036, _mat_granite_carved))

	# Sculpted rearing dragon head projecting forward-inward at heroic mid-height clutching a gilded bronze pearl
	var head_ang := -0.42 if is_right else 0.42
	var head := Node3D.new()
	head.position = Vector3(sin(head_ang) * 0.46, 2.55, cos(head_ang) * 0.46)
	head.rotation.y = head_ang
	head.rotation.x = -0.18
	_add_box(head, Vector3(0.30, 0.24, 0.44), Vector3(0.0, 0.04, 0.14), _mat_granite_carved)
	_add_box(head, Vector3(0.24, 0.12, 0.36), Vector3(0.0, -0.12, 0.12), _mat_granite_carved)
	for hs: float in [-1.0, 1.0]:
		_add_box(head, Vector3(0.08, 0.09, 0.10), Vector3(hs * 0.11, 0.17, 0.10), _mat_granite_carved)
		var horn := _make_tapered_horn([Vector3(hs * 0.09, 0.16, -0.02), Vector3(hs * 0.22, 0.38, -0.22), Vector3(hs * 0.28, 0.56, -0.34)], 0.09, 0.06, _mat_granite_carved)
		head.add_child(horn)
	# Gilded bronze flaming dragon pearl held just beneath the sculpted maw
	var pearl := SphereMesh.new()
	pearl.radius = 0.095
	pearl.height = 0.19
	pearl.radial_segments = 12
	var pmi := MeshInstance3D.new()
	pmi.mesh = pearl
	pmi.material_override = _mat_gold
	pmi.position = Vector3(0.0, -0.03, 0.40)
	head.add_child(pmi)
	g.add_child(head)

	# Carved auspicious cloud bosses protruding around the stone shaft for rich oblique lantern relief
	var cloud := SphereMesh.new()
	cloud.radius = 0.14
	cloud.height = 0.13
	cloud.radial_segments = 10
	for ci in 6:
		var ca := float(ci) * 1.18 + (0.6 if is_right else 0.0)
		var cy := 1.15 + float(ci) * 0.62
		var cmi := MeshInstance3D.new()
		cmi.mesh = cloud
		cmi.material_override = _mat_granite_carved
		cmi.scale = Vector3(1.25, 0.72, 0.85)
		cmi.position = Vector3(sin(ca) * 0.35, cy, cos(ca) * 0.35)
		cmi.rotation.y = ca
		g.add_child(cmi)

func _add_jianci_double_dragons(roof_root: Node3D, ridge_y: float) -> void:
	# Photographic Quanzhou intangible-heritage Jianci cut-porcelain twin dragons & flaming pearl ("剪瓷雕 · 双龙抢珠") seated flush along the upper saddle ridge
	var mat := ShaderMaterial.new()
	mat.shader = _shader_pagoda_matte
	mat.set_shader_parameter("albedo_tex", load("res://assets/textures/minnan/jianci_dragons.png"))
	mat.set_shader_parameter("fog_color", _fog_base)
	mat.set_shader_parameter("tint_color", Color(0.78, 0.80, 0.84))
	mat.set_shader_parameter("aerial_fog", 0.16)
	mat.set_shader_parameter("base_mist_height", 0.0)
	mat.set_shader_parameter("exposure", 0.78)
	mat.set_shader_parameter("lamp_boost", 0.14)
	mat.set_shader_parameter("phase", 1.2)
	mat.render_priority = -1
	var q := QuadMesh.new()
	q.size = Vector2(13.2, 5.40)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	# Seat the concave carved granite mounting strip flush onto the upper saddle Xishi ridge beam (zero gap)
	mi.position = Vector3(0.0, ridge_y + 0.22, 0.08)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_root.add_child(mi)
	_pagoda_mats.append(mat)

func _add_stone_guardian_drum(parent: Node3D, base_pos: Vector3, sgn: float) -> void:
	# Carved Quanzhou layered drum stone ("抱鼓石") topped with articulated Huian granite guardian lion ("镇门石狮")
	var g := Node3D.new()
	g.position = base_pos
	parent.add_child(g)
	_add_box(g, Vector3(0.50, 0.12, 0.92), Vector3(0.0, 0.06, 0.06), _mat_granite)
	var drum := CylinderMesh.new()
	drum.top_radius = 0.44
	drum.bottom_radius = 0.44
	drum.height = 0.28
	drum.radial_segments = 20
	var dmi := MeshInstance3D.new()
	dmi.mesh = drum
	dmi.material_override = _mat_granite_carved
	dmi.rotation.z = PI * 0.5
	dmi.position = Vector3(0.0, 0.44, 0.24)
	g.add_child(dmi)
	for fs: float in [-1.0, 1.0]:
		var rim_t := TorusMesh.new()
		rim_t.inner_radius = 0.27
		rim_t.outer_radius = 0.34
		rim_t.rings = 16
		var rmi := MeshInstance3D.new()
		rmi.mesh = rim_t
		rmi.material_override = _mat_granite
		rmi.rotation.z = PI * 0.5
		rmi.position = Vector3(fs * 0.135, 0.44, 0.24)
		g.add_child(rmi)
	var boss := SphereMesh.new()
	boss.radius = 0.15
	boss.height = 0.37
	boss.radial_segments = 12
	var bmi := MeshInstance3D.new()
	bmi.mesh = boss
	bmi.material_override = _mat_granite_carved
	bmi.rotation.z = PI * 0.5
	bmi.position = Vector3(0.0, 0.44, 0.24)
	g.add_child(bmi)
	# Articulated seated temple lion with planted forelegs, curled mane halo, brow ridge & arched tail
	var lion := Node3D.new()
	lion.position = Vector3(0.0, 0.52, -0.18)
	lion.rotation.y = -sgn * 0.26
	_add_box(lion, Vector3(0.42, 0.12, 0.58), Vector3(0.0, 0.06, 0.02), _mat_granite)
	_add_box(lion, Vector3(0.36, 0.07, 0.50), Vector3(0.0, 0.14, 0.02), _mat_granite_carved)
	var chest := SphereMesh.new()
	chest.radius = 0.22
	chest.height = 0.48
	chest.radial_segments = 12
	var tmi := MeshInstance3D.new()
	tmi.mesh = chest
	tmi.material_override = _mat_granite_carved
	tmi.position = Vector3(0.0, 0.42, 0.08)
	tmi.rotation.x = 0.22
	lion.add_child(tmi)
	var haunch := SphereMesh.new()
	haunch.radius = 0.20
	haunch.height = 0.34
	haunch.radial_segments = 10
	var hami := MeshInstance3D.new()
	hami.mesh = haunch
	hami.material_override = _mat_granite_carved
	hami.position = Vector3(0.0, 0.28, -0.10)
	lion.add_child(hami)
	var leg := CylinderMesh.new()
	leg.top_radius = 0.068
	leg.bottom_radius = 0.058
	leg.height = 0.34
	leg.radial_segments = 8
	for ls: float in [-1.0, 1.0]:
		var lmi := MeshInstance3D.new()
		lmi.mesh = leg
		lmi.material_override = _mat_granite_carved
		lmi.position = Vector3(ls * 0.12, 0.31, 0.19)
		lion.add_child(lmi)
	var lhead := SphereMesh.new()
	lhead.radius = 0.20
	lhead.height = 0.36
	lhead.radial_segments = 12
	var hmi := MeshInstance3D.new()
	hmi.mesh = lhead
	hmi.material_override = _mat_granite_carved
	hmi.position = Vector3(0.0, 0.70, 0.15)
	lion.add_child(hmi)
	_add_box(lion, Vector3(0.20, 0.12, 0.16), Vector3(0.0, 0.65, 0.28), _mat_granite_carved)
	_add_box(lion, Vector3(0.24, 0.06, 0.10), Vector3(0.0, 0.76, 0.26), _mat_granite)
	var curl := SphereMesh.new()
	curl.radius = 0.068
	curl.height = 0.13
	curl.radial_segments = 8
	for ci in 8:
		var ca := lerpf(-2.15, 2.15, float(ci) / 7.0)
		var cmi := MeshInstance3D.new()
		cmi.mesh = curl
		cmi.material_override = _mat_granite
		cmi.position = Vector3(sin(ca) * 0.19, 0.67 + cos(ca) * 0.14, 0.05)
		lion.add_child(cmi)
	var tail := _make_tapered_horn([Vector3(0.0, 0.28, -0.24), Vector3(0.0, 0.52, -0.34), Vector3(0.0, 0.68, -0.18)], 0.11, 0.08, _mat_granite_carved)
	lion.add_child(tail)
	g.add_child(lion)

func _build_stone_lanterns() -> void:
	# Authentic Quanzhou hexagonal carved granite pagoda lanterns ("闽南六角青石石灯笼") strictly outside ARENA_RADIUS
	var nw_lantern := Vector3(-13.85, 0.0, -7.20) if ResourceLoader.exists("res://assets/models/ancient-guardian-tree.glb") else Vector3(-10.95, 0.0, -14.15)
	var positions: Array[Vector3] = [
		nw_lantern,
		Vector3(10.95, 0.0, -14.15),
		Vector3(-4.55, 0.0, 16.55),
		Vector3(4.55, 0.0, 16.55),
	]
	var base_lo := CylinderMesh.new()
	base_lo.top_radius = 0.52; base_lo.bottom_radius = 0.62; base_lo.height = 0.24; base_lo.radial_segments = 6
	var base_hi := CylinderMesh.new()
	base_hi.top_radius = 0.34; base_hi.bottom_radius = 0.48; base_hi.height = 0.22; base_hi.radial_segments = 6
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.16; shaft.bottom_radius = 0.20; shaft.height = 1.08; shaft.radial_segments = 6
	var ledge := CylinderMesh.new()
	ledge.top_radius = 0.46; ledge.bottom_radius = 0.24; ledge.height = 0.22; ledge.radial_segments = 6
	var fcore := CylinderMesh.new()
	fcore.top_radius = 0.22; fcore.bottom_radius = 0.22; fcore.height = 0.44; fcore.radial_segments = 6
	var roof := CylinderMesh.new()
	roof.top_radius = 0.10; roof.bottom_radius = 0.64; roof.height = 0.42; roof.radial_segments = 6
	var strut := BoxMesh.new()
	strut.size = Vector3(0.055, 0.46, 0.055)
	var pearl := SphereMesh.new()
	pearl.radius = 0.10; pearl.height = 0.20; pearl.radial_segments = 8
	for i in positions.size():
		var g := Node3D.new()
		g.position = positions[i]
		for spec in [[base_lo, 0.12, _mat_granite], [base_hi, 0.34, _mat_granite_carved], [shaft, 0.98, _mat_granite], [ledge, 1.62, _mat_granite_carved], [roof, 2.34, _mat_granite_carved], [pearl, 2.62, _mat_granite_carved]]:
			var mi := MeshInstance3D.new()
			mi.mesh = spec[0] as Mesh
			mi.position.y = float(spec[1])
			mi.material_override = spec[2] as Material
			g.add_child(mi)
		var lmat := ShaderMaterial.new()
		lmat.shader = _lantern_shader
		lmat.set_shader_parameter("phase", float(i) * 1.65 + 0.7)
		lmat.set_shader_parameter("brightness", 0.72)
		var cm := MeshInstance3D.new()
		cm.mesh = fcore
		cm.material_override = lmat
		cm.position.y = 1.94
		g.add_child(cm)
		for si in 6:
			var a := (float(si) / 6.0) * TAU
			var sm := MeshInstance3D.new()
			sm.mesh = strut
			sm.material_override = _mat_granite
			sm.position = Vector3(cos(a) * 0.28, 1.94, sin(a) * 0.28)
			sm.rotation.y = -a
			g.add_child(sm)
		add_child(g)

func _build_courtyard_pines() -> void:
	# Gnarled cliffside Fujian ancient temple pines framing the far outer NW & NE sanctuary terrace corners
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.14, 0.11, 0.09)
	bark.roughness = 0.94
	var needles := StandardMaterial3D.new()
	needles.albedo_color = Color(0.085, 0.13, 0.115)
	needles.roughness = 0.90
	var pad_mesh := SphereMesh.new()
	pad_mesh.radius = 1.0
	pad_mesh.height = 0.62
	pad_mesh.radial_segments = 12
	pad_mesh.rings = 6
	var has_guardian := ResourceLoader.exists("res://assets/models/ancient-guardian-tree.glb")
	for sgn: float in [-1.0, 1.0]:
		if has_guardian and sgn < 0.0:
			continue
		var tree := Node3D.new()
		tree.position = Vector3(sgn * 20.6, -1.1, -19.8)
		add_child(tree)
		var trunk: Array[Vector3] = [
			Vector3(0.0, 0.0, 0.0),
			Vector3(-sgn * 0.75, 2.2, 0.35),
			Vector3(-sgn * 1.45, 4.5, 0.85),
			Vector3(-sgn * 0.95, 6.9, 0.50),
			Vector3(-sgn * 1.70, 9.0, 0.95),
		]
		tree.add_child(_make_coiled_tube(trunk, 0.56, 0.16, 8, bark))
		var boughs := [
			[[Vector3(-sgn * 1.30, 4.1, 0.72), Vector3(-sgn * 3.1, 4.7, 1.75), Vector3(-sgn * 4.4, 4.5, 2.35)], Vector3(2.35, 0.92, 1.85)],
			[[Vector3(-sgn * 1.15, 5.8, 0.62), Vector3(sgn * 0.9, 6.6, -0.35), Vector3(sgn * 2.1, 6.4, -0.85)], Vector3(2.15, 0.88, 1.75)],
			[[Vector3(-sgn * 1.10, 6.9, 0.55), Vector3(-sgn * 2.9, 7.6, 1.45), Vector3(-sgn * 4.1, 7.5, 1.95)], Vector3(2.05, 0.85, 1.65)],
			[[Vector3(-sgn * 1.70, 8.9, 0.95), Vector3(-sgn * 2.3, 9.5, 1.15)], Vector3(2.45, 0.96, 1.95)],
		]
		for bspec in boughs:
			var pts: Array[Vector3] = []
			for pt in (bspec[0] as Array):
				pts.append(pt as Vector3)
			if pts.size() >= 2:
				tree.add_child(_make_coiled_tube(pts, 0.22, 0.06, 6, bark))
			var tip: Vector3 = pts[pts.size() - 1]
			var sc: Vector3 = bspec[1] as Vector3
			for sub_off in [Vector3.ZERO, Vector3(-sgn * 0.75, -0.18, 0.42), Vector3(sgn * 0.68, -0.14, -0.32)]:
				var pm := MeshInstance3D.new()
				pm.mesh = pad_mesh
				pm.material_override = needles
				pm.position = tip + (sub_off as Vector3)
				pm.scale = sc * (1.0 if sub_off == Vector3.ZERO else 0.72)
				tree.add_child(pm)

func _make_coiled_tube(pts: Array[Vector3], r_start: float, r_end: float, sides: int, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	var n := pts.size()
	for i in n:
		var t := float(i) / float(max(1, n - 1))
		var r := lerpf(r_start, r_end, t * t * 0.75 + t * 0.25)
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tang = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var ref := Vector3.UP if absf(tang.y) < 0.9 else Vector3.RIGHT
		var u_ax := tang.cross(ref).normalized()
		var v_ax := tang.cross(u_ax).normalized()
		var ring_pts: Array[Vector3] = []
		for s in sides:
			var a := (float(s) / float(sides)) * TAU
			ring_pts.append(pts[i] + (u_ax * cos(a) + v_ax * sin(a)) * r)
		rings.append(ring_pts)
	for i in n - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in sides:
			var sn := (s + 1) % sides
			_emit_quad_cw(st, r0[s] as Vector3, r0[sn] as Vector3, r1[sn] as Vector3, r1[s] as Vector3, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _build_incense_cauldron(smoke_tex: Texture2D) -> void:
	# Ceremonial patinated bronze three-legged temple ding censer ("青铜三足大香炉") strictly outside ARENA_RADIUS
	var g := Node3D.new()
	g.position = Vector3(0.0, 0.0, -15.45)
	add_child(g)

	var ped := CylinderMesh.new()
	ped.top_radius = 0.86
	ped.bottom_radius = 1.02
	ped.height = 0.34
	ped.radial_segments = 8
	var ped_mi := MeshInstance3D.new()
	ped_mi.mesh = ped
	ped_mi.material_override = _mat_granite
	ped_mi.position.y = 0.17
	g.add_child(ped_mi)

	var leg := CylinderMesh.new()
	leg.top_radius = 0.11
	leg.bottom_radius = 0.08
	leg.height = 0.58
	leg.radial_segments = 8
	for i in 3:
		var a := (float(i) / 3.0) * TAU + PI / 6.0
		var lm := MeshInstance3D.new()
		lm.mesh = leg
		lm.material_override = _mat_bronze
		lm.position = Vector3(cos(a) * 0.50, 0.56, sin(a) * 0.50)
		g.add_child(lm)

	var belly := SphereMesh.new()
	belly.radius = 0.72
	belly.height = 0.84
	belly.radial_segments = 18
	var bm := MeshInstance3D.new()
	bm.mesh = belly
	bm.material_override = _mat_bronze
	bm.position.y = 1.14
	g.add_child(bm)

	var lip := TorusMesh.new()
	lip.inner_radius = 0.58
	lip.outer_radius = 0.74
	lip.rings = 18
	var lip_mi := MeshInstance3D.new()
	lip_mi.mesh = lip
	lip_mi.material_override = _mat_gold
	lip_mi.position.y = 1.48
	g.add_child(lip_mi)

	for sgn: float in [-1.0, 1.0]:
		var ear := TorusMesh.new()
		ear.inner_radius = 0.14
		ear.outer_radius = 0.21
		ear.rings = 14
		var em := MeshInstance3D.new()
		em.mesh = ear
		em.material_override = _mat_bronze
		em.position = Vector3(sgn * 0.72, 1.62, 0.0)
		g.add_child(em)

	var ash := CylinderMesh.new()
	ash.top_radius = 0.56
	ash.bottom_radius = 0.50
	ash.height = 0.08
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_color = Color(0.24, 0.16, 0.13)
	ash_mat.emission_enabled = true
	ash_mat.emission = Color(0.95, 0.30, 0.06)
	ash_mat.emission_energy_multiplier = 1.35
	var am := MeshInstance3D.new()
	am.mesh = ash
	am.material_override = ash_mat
	am.position.y = 1.46
	g.add_child(am)

	# Delicate continuous curling sandalwood incense ribbons replacing puffy circular billboard dots
	var _unused_smoke := smoke_tex
	var plume_q := QuadMesh.new()
	plume_q.size = Vector2(1.55, 4.95)
	for ri in 3:
		var imat := ShaderMaterial.new()
		imat.shader = _shader_incense
		imat.set_shader_parameter("base_color", Color(0.72, 0.62, 0.54))
		imat.set_shader_parameter("cool_color", Color(0.46, 0.54, 0.66))
		imat.set_shader_parameter("opacity", 0.36 if ri == 0 else 0.24)
		imat.set_shader_parameter("speed", 0.28 + float(ri) * 0.07)
		imat.set_shader_parameter("phase", float(ri) * 2.15)
		var pmi := MeshInstance3D.new()
		pmi.mesh = plume_q
		pmi.material_override = imat
		pmi.position = Vector3(0.0, 3.92, 0.0)
		pmi.rotation.y = (float(ri) / 3.0) * PI
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(pmi)

func _build_braziers() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.14, 0.12, 0.11)
	iron.roughness = 0.54
	iron.metallic = 0.78

	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(0.18, 0.05, 0.02)
	coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.34, 0.06)
	coal_mat.emission_energy_multiplier = 2.4

	# Hexagonal weathered Fujian granite stone base matching the courtyard architecture
	var stone_base := CylinderMesh.new()
	stone_base.top_radius = 0.54
	stone_base.bottom_radius = 0.68
	stone_base.height = 0.42
	stone_base.radial_segments = 6
	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 0.25
	ped_mesh.bottom_radius = 0.40
	ped_mesh.height = 0.66
	ped_mesh.radial_segments = 6
	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.80
	bowl_mesh.bottom_radius = 0.30
	bowl_mesh.height = 0.48
	bowl_mesh.radial_segments = 16
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.72
	rim_mesh.outer_radius = 0.85
	rim_mesh.rings = 18
	var coal_mesh := CylinderMesh.new()
	coal_mesh.top_radius = 0.68
	coal_mesh.bottom_radius = 0.58
	coal_mesh.height = 0.11
	coal_mesh.radial_segments = 14
	var flame_quad := QuadMesh.new()
	flame_quad.size = Vector2(1.42, 2.50)
	var flame_shader: Shader = load("res://shaders/temple_flame.gdshader")

	# Formal symmetrical temple plaza axial rows (6 hexagonal granite braziers flanking the open rectangular courtyard)
	var b_positions: Array[Vector3] = [
		Vector3(-6.2, 0.0, -13.2),
		Vector3(6.2, 0.0, -13.2),
		Vector3(-14.6, 0.0, -3.2),
		Vector3(14.6, 0.0, -3.2),
		Vector3(-5.4, 0.0, 15.2),
		Vector3(5.4, 0.0, 15.2),
	]
	for i in b_positions.size():
		var pos: Vector3 = b_positions[i]
		var g := Node3D.new()
		g.position = pos

		var sb := MeshInstance3D.new()
		sb.mesh = stone_base
		sb.material_override = _mat_granite
		sb.position.y = 0.21
		var ped := MeshInstance3D.new()
		ped.mesh = ped_mesh
		ped.material_override = _mat_granite
		ped.position.y = 0.72
		var bowl := MeshInstance3D.new()
		bowl.mesh = bowl_mesh
		bowl.material_override = iron
		bowl.position.y = 1.18
		var rim := MeshInstance3D.new()
		rim.mesh = rim_mesh
		rim.material_override = _mat_gold
		rim.position.y = 1.42
		var coal := MeshInstance3D.new()
		coal.mesh = coal_mesh
		coal.material_override = coal_mat
		coal.position.y = 1.40

		var fm := ShaderMaterial.new()
		fm.shader = flame_shader
		fm.set_shader_parameter("phase", float(i) * 2.17)
		fm.set_shader_parameter("intensity", 2.35)
		var flame := MeshInstance3D.new()
		flame.mesh = flame_quad
		flame.material_override = fm
		flame.position.y = 2.58
		g.add_child(sb)
		g.add_child(ped)
		g.add_child(bowl)
		g.add_child(rim)
		g.add_child(coal)
		g.add_child(flame)
		# Molded granite base apron, iron waist collar & 4 bronze beast-ring handles ("兽首衔环")
		var apron := CylinderMesh.new()
		apron.top_radius = 0.72; apron.bottom_radius = 0.80; apron.height = 0.12; apron.radial_segments = 6
		var am := MeshInstance3D.new()
		am.mesh = apron; am.material_override = _mat_granite_carved; am.position.y = 0.06
		g.add_child(am)
		var collar := TorusMesh.new()
		collar.inner_radius = 0.26; collar.outer_radius = 0.36; collar.rings = 12
		var clm := MeshInstance3D.new()
		clm.mesh = collar; clm.material_override = _mat_bronze; clm.position.y = 0.96
		g.add_child(clm)
		var belly_band := TorusMesh.new()
		belly_band.inner_radius = 0.54; belly_band.outer_radius = 0.61; belly_band.rings = 16
		var bbm := MeshInstance3D.new()
		bbm.mesh = belly_band; bbm.material_override = _mat_bronze; bbm.position.y = 1.22
		g.add_child(bbm)
		var handle_ring := TorusMesh.new()
		handle_ring.inner_radius = 0.085; handle_ring.outer_radius = 0.12; handle_ring.rings = 10
		for hi in 4:
			var ha := (float(hi) / 4.0) * TAU + PI * 0.25
			var hmi := MeshInstance3D.new()
			hmi.mesh = handle_ring; hmi.material_override = _mat_gold
			hmi.position = Vector3(cos(ha) * 0.74, 1.24, sin(ha) * 0.74)
			hmi.rotation = Vector3(PI * 0.5, -ha + PI * 0.5, 0.0)
			g.add_child(hmi)
			var rib := _add_box(g, Vector3(0.065, 0.44, 0.10), Vector3(cos(ha) * 0.58, 1.18, sin(ha) * 0.58), _mat_bronze)
			rib.rotation = Vector3(0.0, -ha + PI * 0.5, 0.0)
		add_child(g)

		if i < 4:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.50, 0.20)
			light.light_energy = 6.2
			light.omni_range = 18.5
			light.omni_attenuation = 1.32
			light.shadow_enabled = false
			light.position = pos + Vector3(0.0, 2.95, 0.0)
			add_child(light)
			_brazier_lights.append({"node": light, "phase": float(i) * 1.7, "base": 6.2, "amp": 0.28})

func _build_ambient_embers(ember_tex: Texture2D, smoke_tex: Texture2D) -> void:
	var gp := GPUParticles3D.new()
	gp.amount = 100
	gp.lifetime = 4.9
	gp.preprocess = 3.0
	gp.visibility_aabb = AABB(Vector3(-19, -1, -19), Vector3(38, 15, 38))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = ARENA_RADIUS
	pm.emission_ring_inner_radius = 1.8
	pm.emission_ring_height = 2.2
	pm.direction = Vector3(0.18, 1.0, 0.08)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.60
	pm.initial_velocity_max = 1.80
	pm.gravity = Vector3(0.0, 0.20, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.80
	pm.turbulence_noise_scale = 2.4
	pm.scale_min = 0.34
	pm.scale_max = 1.08
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ember_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(2.6, 0.98, 0.26, 0.82)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = mat
	gp.draw_pass_1 = qm
	gp.position.y = 0.9
	add_child(gp)
	_ember_particles = gp

	# Slow cool-ivory Fujian rain-night mountain mist hugging the damp red-brick & granite courtyard
	if smoke_tex:
		var mist := GPUParticles3D.new()
		mist.amount = 20
		mist.lifetime = 9.8
		mist.preprocess = 6.0
		mist.visibility_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 6, 40))
		var mpm := ParticleProcessMaterial.new()
		mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		mpm.emission_ring_radius = ARENA_RADIUS * 0.95
		mpm.emission_ring_inner_radius = 1.2
		mpm.emission_ring_height = 0.45
		mpm.direction = Vector3(1.0, 0.04, 0.22)
		mpm.spread = 34.0
		mpm.initial_velocity_min = 0.32
		mpm.initial_velocity_max = 0.88
		mpm.gravity = Vector3.ZERO
		mpm.angle_min = -180.0
		mpm.angle_max = 180.0
		mpm.angular_velocity_min = -7.0
		mpm.angular_velocity_max = 7.0
		mpm.scale_min = 5.6
		mpm.scale_max = 9.8
		var grad := Gradient.new()
		grad.set_color(0, Color(0.42, 0.45, 0.52, 0.0))
		grad.add_point(0.30, Color(0.46, 0.48, 0.55, 0.34))
		grad.add_point(0.72, Color(0.38, 0.41, 0.48, 0.26))
		grad.set_color(1, Color(0.22, 0.25, 0.30, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		mpm.color_ramp = gt
		mist.process_material = mpm
		var mq := QuadMesh.new()
		mq.size = Vector2(1.0, 1.0)
		var mmat := ShaderMaterial.new()
		mmat.shader = _shader_wispy_smoke
		mmat.set_shader_parameter("smoke_tex", smoke_tex)
		mmat.set_shader_parameter("shadow_color", Color(0.075, 0.090, 0.122))
		mmat.set_shader_parameter("lit_color", Color(0.28, 0.29, 0.34))
		mmat.set_shader_parameter("rim_color", Color(0.34, 0.40, 0.50))
		mmat.set_shader_parameter("density", 0.38)
		mmat.set_shader_parameter("soft_dist", 0.85)
		mmat.set_shader_parameter("warp_amp", 0.28)
		mmat.set_shader_parameter("flow_speed", 0.14)
		mmat.set_shader_parameter("noise_scale", 2.25)
		mmat.set_shader_parameter("edge_softness", 0.58)
		mq.material = mmat
		mist.draw_pass_1 = mq
		mist.position.y = 0.72
		add_child(mist)
		_mist_particles = mist

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _emit_quad_cw(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)

func tick(clock: float, dawn: float) -> void:
	for entry in _brazier_lights:
		var l: OmniLight3D = entry["node"]
		var ph: float = entry["phase"]
		var base_e: float = entry["base"]
		var amp: float = entry["amp"]
		l.light_energy = (base_e + sin(clock * 2.1 + ph) * amp) * lerpf(1.0, 0.72, dawn)
	for le in _lanterns:
		var piv: Node3D = le["node"]
		var ph: float = le["phase"]
		piv.rotation.z = sin(clock * 1.18 + ph) * 0.052 + sin(clock * 2.05 + ph * 1.3) * 0.016
		piv.rotation.x = cos(clock * 0.92 + ph * 0.8) * 0.028
	for de in _door_mats:
		var m: StandardMaterial3D = de["mat"]
		var base_em: float = de["base"]
		var ph: float = de["phase"]
		m.emission_energy_multiplier = base_em * (0.94 + 0.06 * sin(clock * 2.4 + ph))
	if env:
		var fc := _fog_base.lerp(_fog_dawn, dawn)
		env.fog_light_color = fc
		for pm in _pagoda_mats:
			pm.set_shader_parameter("fog_color", fc)
	if _sky_mat:
		_sky_mat.energy_multiplier = lerpf(1.08, 1.48, dawn)
