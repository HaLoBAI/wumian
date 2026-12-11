class_name VfxManager
extends Node3D

# Physically-grounded zero-allocation Metal 4.0 combat VFX & arterial blood engine:
# - High-speed photographic dark oxblood splashes with flowing fBM fluid-film erosion shader
# - Directional velocity-stretched ballistic arterial blood streams + fine aerosol blood mist
# - Mirror-wet normal-mapped expanding oxblood floor puddles (64-slot ring buffer)
# - GPU-colliding tungsten/amber sparks that bounce & skitter across the carved lotus stone floor
# - Real screen-space radial air-compression refraction shockwaves (zero fake plastic white hoops!)
# - Turbulent swirling ground-impact stone dust & ash rings using photographic monochrome smoke wisps

const MAX_BLOOD_PUDDLES := 64
const MAX_SCORCH_DECALS := 16
const MAX_FLOOR_CRACKS := 28
const MAX_FLOOR_SLABS := 96
const MAX_STONE_DEBRIS := 90
const BLOOD_JET_POOL := 10
const BLOOD_MIST_POOL := 8
const DUST_BURST_POOL := 6
const WOOD_CHIP_POOL := 6
const SPARK_POOL := 10
const FLARE_POOL := 12
const SPLASH_POOL := 20
const REFRACT_POOL := 6
const TELEGRAPH_POOL := 4
const TORNADO_POOL := 6

var _tex_blood_drop: Texture2D
var _tex_blood_whip: Texture2D
var _tex_blood_burst: Texture2D
var _tex_blood_puddles: Array[Texture2D] = []
var _tex_smoke_dust: Texture2D
var _tex_smoke_mist: Texture2D
var _tex_scorch: Texture2D
var _tex_hit_flare: Texture2D
var _tex_ember: Texture2D
var _tex_wood: Texture2D

var _shader_magma: Shader
var _shader_blood_fluid: Shader
var _shader_blood_droplet_3d: Shader
var _shader_blood_puddle: Shader
var _mesh_blood_drop_3d: ArrayMesh
var _mesh_blood_bead_3d: SphereMesh
var _mat_blood_drop_3d: ShaderMaterial
var _shader_shock_refract: Shader
var _shader_telegraph: Shader
var _shader_wispy_smoke: Shader
var _shader_floor_fracture: Shader
var _shader_tornado: Shader
var _tornado_inner_mesh: ArrayMesh
var _tornado_outer_mesh: ArrayMesh
var _tornado_bolt_mat: StandardMaterial3D
var _tornado_pm: ParticleProcessMaterial
var _tornado_trail_quad: QuadMesh
var _tornado_pool: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _last_blood_mist_ms := 0
var _vfx_density := 1.0

var _pm_blood_jet: ParticleProcessMaterial
var _pm_blood_bead: ParticleProcessMaterial
var _pm_blood_mist: ParticleProcessMaterial
var _qm_blood_mist: QuadMesh
var _qm_dust_burst: QuadMesh
var _dust_scale_tex: CurveTexture
var _dust_color_tex: GradientTexture1D
var _pm_wood_chip: ParticleProcessMaterial
var _qm_wood_chip: QuadMesh
var _pm_spark: ParticleProcessMaterial

var _blood_puddles: Array[Dictionary] = []
var _blood_puddle_idx := 0
var _scorch_decals: Array[Dictionary] = []
var _scorch_decal_idx := 0
var _floor_cracks: Array[Dictionary] = []
var _floor_crack_idx := 0
var _floor_slabs: Array[Dictionary] = []
var _floor_slab_idx := 0
var _stone_debris: Array[Dictionary] = []
var _stone_debris_idx := 0
var _warmup_frames := 2

var _blood_jets: Array[GPUParticles3D] = []
var _blood_jet_idx := 0
var _blood_beads: Array[GPUParticles3D] = []
var _blood_bead_idx := 0
var _blood_mists: Array[GPUParticles3D] = []
var _blood_mist_idx := 0
var _dust_bursts: Array[GPUParticles3D] = []
var _dust_burst_idx := 0
var _wood_chips: Array[GPUParticles3D] = []
var _wood_chip_idx := 0
var _sparks: Array[GPUParticles3D] = []
var _spark_idx := 0

var _flares: Array[Dictionary] = []
var _slash_arcs: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _refracts: Array[Dictionary] = []
var _telegraphs: Array[Dictionary] = []
var _burst_lights: Array[Dictionary] = []

var projectiles: Array[Dictionary] = []
var meteors: Array[Dictionary] = []

func _ready() -> void:
	_tex_blood_drop = _load_tex("res://assets/vfx/blood_drop.png")
	_tex_blood_whip = _load_first(["res://assets/vfx/blood_photo_whip.png", "res://assets/vfx/blood_spray.png"])
	_tex_blood_burst = _load_first(["res://assets/vfx/blood_photo_burst.png", "res://assets/vfx/blood_spray.png"])
	for p in [
		"res://assets/vfx/blood_photo_pool_0.png",
		"res://assets/vfx/blood_photo_pool_1.png",
		"res://assets/vfx/blood_decal_0.png",
	]:
		if ResourceLoader.exists(p):
			_tex_blood_puddles.append(load(p) as Texture2D)
	_tex_smoke_dust = _load_first(["res://assets/vfx/smoke_photo_dust.png", "res://assets/vfx/blood_mist.png"])
	_tex_smoke_mist = _load_first(["res://assets/vfx/smoke_photo_mist.png", "res://assets/vfx/blood_mist.png"])
	_tex_scorch = _load_tex("res://assets/vfx/scorch_decal.png")
	_tex_hit_flare = _load_tex("res://assets/vfx/hit_flare.png")
	_tex_ember = _load_tex("res://assets/vfx/ember_glow.png")
	_tex_wood = _load_tex("res://assets/vfx/wood_chip.png")

	_shader_magma = load("res://shaders/magma_orb.gdshader")
	_shader_blood_fluid = load("res://shaders/blood_fluid.gdshader")
	_shader_blood_droplet_3d = load("res://shaders/blood_droplet_3d.gdshader")
	_shader_blood_puddle = load("res://shaders/blood_puddle.gdshader")
	_mesh_blood_drop_3d = _make_blood_droplet_mesh()
	_mesh_blood_bead_3d = SphereMesh.new()
	_mesh_blood_bead_3d.radius = 0.016
	_mesh_blood_bead_3d.height = 0.036
	_mesh_blood_bead_3d.radial_segments = 8
	_mesh_blood_bead_3d.rings = 5
	_mat_blood_drop_3d = ShaderMaterial.new()
	_mat_blood_drop_3d.shader = _shader_blood_droplet_3d
	_mesh_blood_drop_3d.surface_set_material(0, _mat_blood_drop_3d)
	_mesh_blood_bead_3d.material = _mat_blood_drop_3d
	_shader_shock_refract = load("res://shaders/shock_refract.gdshader")
	_shader_telegraph = load("res://shaders/telegraph_crack.gdshader")
	_shader_wispy_smoke = load("res://shaders/wispy_smoke.gdshader")
	_shader_floor_fracture = load("res://shaders/floor_fracture.gdshader")
	_shader_tornado = load("res://shaders/lightning_tornado.gdshader")
	_init_tornado_assets()

	# Real GPU floor collision slab so sparks physically ricochet off the carved stone lotus floor!
	var floor_col := GPUParticlesCollisionBox3D.new()
	floor_col.size = Vector3(38.0, 1.2, 38.0)
	floor_col.position = Vector3(0.0, -0.6, 0.0)
	add_child(floor_col)

	_init_puddles()
	_init_destruction()
	_init_particle_pools()
	_init_quad_pools()
	_init_tornado_pool()
	_init_burst_lights()
	_stage_shader_warmup()

func apply_quality(vfx_density: float, slab_shadows: bool) -> void:
	_vfx_density = clampf(vfx_density, 0.35, 1.0)
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if slab_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sl in _floor_slabs:
		(sl["node"] as MeshInstance3D).cast_shadow = mode

func _stage_shader_warmup() -> void:
	# Render microscopic copies for 4 splash-covered frames so Metal 4.0 compiles ALL combat/VFX PSOs before the player swings
	var spot := Vector3(0.0, 0.55, -2.6)
	for i in mini(2, _floor_cracks.size()):
		var mi: MeshInstance3D = _floor_cracks[i]["node"]
		(_floor_cracks[i]["mat"] as ShaderMaterial).set_shader_parameter("mode", float(i))
		mi.global_position = spot
		mi.scale = Vector3.ONE * 0.004
		mi.visible = true
	for pool in [_floor_slabs, _stone_debris, _blood_puddles, _scorch_decals, _slash_arcs, _flares, _splashes, _refracts, _telegraphs]:
		if not pool.is_empty():
			var ni: MeshInstance3D = pool[0]["node"]
			ni.global_position = spot
			ni.scale = Vector3.ONE * 0.004
			ni.visible = true
	if not _tornado_pool.is_empty():
		var tn: Node3D = _tornado_pool[0]["node"]
		tn.global_position = spot
		tn.scale = Vector3.ONE * 0.003
		tn.visible = true
		var trp: GPUParticles3D = _tornado_pool[0]["trail"]
		trp.emitting = true
	for gpool in [_blood_jets, _blood_beads, _blood_mists, _dust_bursts, _wood_chips, _sparks]:
		if not gpool.is_empty():
			var gp: GPUParticles3D = gpool[0]
			gp.global_position = spot
			gp.amount_ratio = 0.05
			gp.restart()
			gp.emitting = true
	_warmup_frames = 4

func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D

func _load_first(paths: Array[String]) -> Texture2D:
	for p in paths:
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null

func get_ember_texture() -> Texture2D:
	return _tex_ember

func get_smoke_texture() -> Texture2D:
	return _tex_smoke_mist

func _init_burst_lights() -> void:
	# 2 transient impact flash OmniLight3Ds that briefly illuminate spinning blood droplets & wet puddles
	for i in 2:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_range = 8.5
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_burst_lights.append({"node": l, "life": 0.0, "max_life": 0.14, "energy": 0.0, "active": false})

func flash_impact_light(pos: Vector3, col: Color, energy := 8.5, dur := 0.14) -> void:
	var slot := _find_free(_burst_lights)
	var l: OmniLight3D = slot["node"]
	l.global_position = pos
	l.light_color = col
	l.light_energy = energy
	l.visible = true
	slot["life"] = 0.0
	slot["max_life"] = dur
	slot["energy"] = energy
	slot["active"] = true

func _init_puddles() -> void:
	var pq := QuadMesh.new()
	pq.size = Vector2(1.0, 1.0)
	pq.orientation = PlaneMesh.FACE_Y
	for i in MAX_BLOOD_PUDDLES:
		var mi := MeshInstance3D.new()
		mi.mesh = pq
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _shader_blood_puddle
		mat.set_shader_parameter("decal_tex", _tex_blood_puddles[i % _tex_blood_puddles.size()])
		mat.set_shader_parameter("grow", 0.0)
		mat.set_shader_parameter("seed", float(i) * 3.71)
		mat.render_priority = 1
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_blood_puddles.append({"node": mi, "mat": mat, "age": 0.0, "slot": i, "active": false})

	for i in MAX_SCORCH_DECALS:
		var si := MeshInstance3D.new()
		si.mesh = pq
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = _tex_scorch
		smat.albedo_color = Color(0.05, 0.025, 0.02, 0.78)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.roughness = 0.96
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		smat.render_priority = 0
		si.material_override = smat
		si.visible = false
		add_child(si)
		_scorch_decals.append({"node": si, "mat": smat, "age": 0.0, "slot": i, "active": false})

func _init_destruction() -> void:
	var cq := QuadMesh.new()
	cq.size = Vector2(1.0, 1.0)
	cq.orientation = PlaneMesh.FACE_Y
	for i in MAX_FLOOR_CRACKS:
		var mi := MeshInstance3D.new()
		mi.mesh = cq
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _shader_floor_fracture
		mat.set_shader_parameter("seed", float(i) * 4.17 + 0.8)
		mat.set_shader_parameter("grow", 1.0)
		mat.set_shader_parameter("mode", 0.0)
		mat.set_shader_parameter("strength", 1.0)
		mat.render_priority = 0
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_floor_cracks.append({"node": mi, "mat": mat, "age": 0.0, "slot": i, "active": false})

	var floor_tex := _load_tex("res://assets/textures/floor-mandala.jpg")
	var slab_mat := StandardMaterial3D.new()
	slab_mat.albedo_texture = floor_tex
	slab_mat.albedo_color = Color(0.62, 0.56, 0.49)
	slab_mat.roughness = 0.96
	slab_mat.metallic = 0.0
	slab_mat.uv1_scale = Vector3(0.46, 0.46, 0.46)
	var debris_mat := StandardMaterial3D.new()
	debris_mat.albedo_color = Color(0.50, 0.45, 0.39)
	debris_mat.roughness = 0.96
	debris_mat.metallic = 0.0

	var slab_meshes: Array[ArrayMesh] = [
		_make_jagged_stone_mesh(6, 0.19, 0.046, 11),
		_make_jagged_stone_mesh(5, 0.16, 0.042, 29),
		_make_jagged_stone_mesh(7, 0.21, 0.050, 47),
	]
	for i in MAX_FLOOR_SLABS:
		var si := MeshInstance3D.new()
		si.mesh = slab_meshes[i % slab_meshes.size()]
		si.material_override = slab_mat
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		si.visible = false
		add_child(si)
		_floor_slabs.append({
			"node": si,
			"age": 0.0,
			"base_y": -0.02,
			"peak_y": 0.04,
			"base_rot": Vector3.ZERO,
			"active": false,
		})

	var shard_meshes: Array[ArrayMesh] = [
		_make_jagged_stone_mesh(5, 0.068, 0.052, 71),
		_make_jagged_stone_mesh(4, 0.058, 0.048, 97),
	]
	for i in MAX_STONE_DEBRIS:
		var di := MeshInstance3D.new()
		di.mesh = shard_meshes[i % shard_meshes.size()]
		di.material_override = debris_mat
		# Tiny 4-7cm flying chips skip dynamic shadow maps to eliminate multi-light impact frame spikes
		di.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		di.visible = false
		add_child(di)
		_stone_debris.append({
			"node": di,
			"vel": Vector3.ZERO,
			"ang": Vector3.ZERO,
			"rest_y": 0.025,
			"settled": true,
			"active": false,
		})

func _make_jagged_stone_mesh(sides: int, rad: float, height: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var top_ring: Array[Vector3] = []
	var bot_ring: Array[Vector3] = []
	var top_c := Vector3(rng.randf_range(-0.02, 0.02), height * 0.56, rng.randf_range(-0.02, 0.02))
	var bot_c := Vector3(0.0, -height * 0.58, 0.0)
	for i in sides:
		var a := (float(i) / float(sides)) * TAU + rng.randf_range(-0.22, 0.22)
		var rt := rad * rng.randf_range(0.68, 1.18)
		var rb := rt * rng.randf_range(0.88, 1.24)
		var ty := height * rng.randf_range(0.32, 0.62)
		var by := -height * rng.randf_range(0.42, 0.66)
		top_ring.append(Vector3(cos(a) * rt, ty, sin(a) * rt))
		bot_ring.append(Vector3(cos(a) * rb, by, sin(a) * rb))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (c - a).cross(b - a).normalized()
		for p in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2(p.x / maxf(0.05, rad), p.z / maxf(0.05, rad)) * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(p)
	for i in sides:
		var j := (i + 1) % sides
		# Godot front-faces are clockwise; (c - a) x (b - a) points strictly outward
		add_tri.call(top_c, top_ring[i], top_ring[j])
		add_tri.call(bot_c, bot_ring[j], bot_ring[i])
		add_tri.call(top_ring[i], bot_ring[i], top_ring[j])
		add_tri.call(top_ring[j], bot_ring[i], bot_ring[j])
	return st.commit()

func _spawn_crack_quad(floor_pos: Vector3, sx: float, sz: float, yaw: float, mode_val: float, strength: float, hold_sec := 11.5) -> void:
	var slot := _floor_cracks[_floor_crack_idx]
	_floor_crack_idx = (_floor_crack_idx + 1) % MAX_FLOOR_CRACKS
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mi.global_position = Vector3(floor_pos.x, 0.005 + float(slot["slot"]) * 0.00022, floor_pos.z)
	mi.rotation = Vector3(0.0, yaw, 0.0)
	mi.scale = Vector3(sx, 1.0, sz)
	mat.set_shader_parameter("seed", randf_range(0.5, 99.0))
	mat.set_shader_parameter("mode", mode_val)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("grow", 0.22)
	mat.set_shader_parameter("fade", 1.0)
	mi.visible = true
	slot["age"] = 0.0
	slot["hold"] = hold_sec
	slot["fade_dur"] = 6.5
	slot["active"] = true

func _spawn_stone_chunks(origin: Vector3, count: int, speed_scale: float, size_scale: float, dir_bias := Vector3.ZERO) -> void:
	for _k in count:
		var slot := _stone_debris[_stone_debris_idx]
		_stone_debris_idx = (_stone_debris_idx + 1) % MAX_STONE_DEBRIS
		var di: MeshInstance3D = slot["node"]
		var a := randf_range(0.0, TAU)
		var r := randf_range(0.08, 0.55 * size_scale)
		var sc := randf_range(0.65, 1.55) * size_scale
		di.scale = Vector3(sc * randf_range(0.8, 1.35), sc * randf_range(0.55, 1.15), sc * randf_range(0.8, 1.35))
		di.global_position = Vector3(origin.x + cos(a) * r, randf_range(0.06, 0.22), origin.z + sin(a) * r)
		di.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		var out := Vector3(cos(a), 0.0, sin(a)) * randf_range(2.2, 6.8) * speed_scale + dir_bias * randf_range(1.5, 4.2)
		slot["vel"] = Vector3(out.x, randf_range(4.4, 10.6) * speed_scale, out.z)
		slot["ang"] = Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		slot["rest_y"] = 0.022 * sc
		slot["air_age"] = 0.0
		slot["rest_age"] = 0.0
		slot["settled"] = false
		slot["active"] = true
		di.visible = true

func spawn_floor_fracture(floor_pos: Vector3, radius: float, intensity := 1.0, yaw := 0.0, with_gouge := false) -> void:
	var p := Vector3(floor_pos.x, 0.0, floor_pos.z)
	if Vector2(p.x, p.z).length() > 14.3:
		var c2 := Vector2(p.x, p.z).normalized() * 14.3
		p.x = c2.x
		p.z = c2.y
	var d := radius * 2.15
	_spawn_crack_quad(p, d, d, randf_range(0.0, TAU), 0.0, clampf(intensity, 0.65, 1.45))
	if with_gouge:
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		_spawn_crack_quad(p + fwd * (radius * 0.26), radius * 0.92, radius * 2.25, yaw, 1.0, clampf(intensity * 1.1, 0.75, 1.45))

	# Two-tier ring of tilted broken flagstone slabs (broad outer rim plates + sharper inner fractured wedges)
	var slab_count := clampi(int(roundf(6.0 + intensity * 3.5)), 6, 10)
	var base_ang := randf_range(0.0, TAU)
	for k in slab_count:
		var slot := _floor_slabs[_floor_slab_idx]
		_floor_slab_idx = (_floor_slab_idx + 1) % MAX_FLOOR_SLABS
		var si: MeshInstance3D = slot["node"]
		var inner_wedge := (k % 3) == 0
		var a := base_ang + (float(k) / float(slab_count)) * TAU + randf_range(-0.24, 0.24)
		var ring_r := radius * (randf_range(0.16, 0.36) if inner_wedge else randf_range(0.38, 0.72))
		var sx := (randf_range(0.38, 0.72) if inner_wedge else randf_range(0.66, 1.24)) * lerpf(0.76, 1.22, clampf(intensity / 1.4, 0.0, 1.0))
		var sz := sx * randf_range(0.58, 1.18)
		var sy := randf_range(0.42, 0.76) if inner_wedge else randf_range(0.54, 0.94)
		si.scale = Vector3(sx, sy, sz)
		var sp := Vector3(p.x + cos(a) * ring_r, -0.03, p.z + sin(a) * ring_r)
		if Vector2(sp.x, sp.z).length() > 14.7:
			continue
		si.global_position = sp
		var radial_yaw := atan2(cos(a), sin(a)) + randf_range(-0.28, 0.28)
		var tilt := deg_to_rad(randf_range(24.0, 44.0) if inner_wedge else randf_range(14.0, 34.0)) * clampf(intensity, 0.65, 1.25)
		var rot := Vector3(-tilt, radial_yaw, randf_range(-0.18, 0.18))
		si.rotation = rot
		slot["base_y"] = 0.010 + sy * (0.011 if inner_wedge else 0.014)
		slot["peak_y"] = float(slot["base_y"]) + randf_range(0.06, 0.15) * intensity
		slot["base_rot"] = rot
		slot["hold"] = 9.5 + randf_range(0.0, 2.2)
		slot["age"] = 0.0
		slot["active"] = true
		si.visible = true

	var chunk_n := clampi(int(roundf(6.0 + intensity * 4.5)), 5, 12)
	_spawn_stone_chunks(p, chunk_n, clampf(0.82 + intensity * 0.26, 0.75, 1.32), clampf(0.80 + intensity * 0.22, 0.72, 1.25))

func spawn_floor_gouge(floor_pos: Vector3, length: float, yaw: float, intensity := 0.8) -> void:
	var p := Vector3(floor_pos.x, 0.0, floor_pos.z)
	if Vector2(p.x, p.z).length() > 14.4:
		var c2 := Vector2(p.x, p.z).normalized() * 14.4
		p.x = c2.x
		p.z = c2.y
	_spawn_crack_quad(p, length * 0.50, length * 1.45, yaw, 1.0, clampf(intensity, 0.65, 1.35))
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(fwd.z, 0.0, -fwd.x)
	for k in 3:
		var slot := _floor_slabs[_floor_slab_idx]
		_floor_slab_idx = (_floor_slab_idx + 1) % MAX_FLOOR_SLABS
		var si: MeshInstance3D = slot["node"]
		var sgn := -1.0 if (k % 2 == 0) else 1.0
		var sp := p + fwd * randf_range(-length * 0.35, length * 0.38) + side * (sgn * randf_range(0.22, 0.44))
		si.scale = Vector3(randf_range(0.65, 1.15), randf_range(0.55, 0.95), randf_range(0.70, 1.20))
		si.global_position = Vector3(sp.x, 0.0, sp.z)
		var rot := Vector3(randf_range(-0.18, 0.18), yaw + randf_range(-0.35, 0.35), sgn * deg_to_rad(randf_range(16.0, 32.0)))
		si.rotation = rot
		slot["base_y"] = 0.010
		slot["peak_y"] = 0.075 * intensity
		slot["base_rot"] = rot
		slot["hold"] = 9.5 + randf_range(0.0, 2.0)
		slot["age"] = 0.0
		slot["active"] = true
		si.visible = true
	_spawn_stone_chunks(p, clampi(int(roundf(5.0 + intensity * 5.0)), 5, 11), 0.88, 0.78, fwd)

func spawn_drag_skid_step(center: Vector3, slide_dir: Vector3, seg_len: float, half_stance := 0.46, intensity := 1.2, emit_dust := true) -> void:
	## Twin parallel scraped flagstone skid furrows carved under a sliding kneeling Boss (strictly reuses pre-warmed pools).
	var dir2 := Vector2(slide_dir.x, slide_dir.z)
	if dir2.length_squared() < 0.0001:
		return
	dir2 = dir2.normalized()
	var fwd := Vector3(dir2.x, 0.0, dir2.y)
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var yaw := atan2(fwd.x, fwd.z)
	var track_len := clampf(seg_len * 2.35, 0.78, 1.85)
	var track_w := lerpf(0.46, 0.66, clampf(intensity / 1.4, 0.0, 1.0))
	var strength := clampf(intensity * 1.12, 0.92, 1.48)
	for sgn: float in [-1.0, 1.0]:
		var fp := Vector3(center.x + side.x * half_stance * sgn, 0.0, center.z + side.z * half_stance * sgn)
		var r2 := Vector2(fp.x, fp.z)
		if r2.length() > 14.35:
			r2 = r2.normalized() * 14.35
			fp.x = r2.x
			fp.z = r2.y
		_spawn_crack_quad(fp, track_w, track_len, yaw + randf_range(-0.04, 0.04), 1.0, strength, 14.5)
		# Small kicked-up outer granite burr hugging each carved knee/greave groove
		var slot := _floor_slabs[_floor_slab_idx]
		_floor_slab_idx = (_floor_slab_idx + 1) % MAX_FLOOR_SLABS
		var si: MeshInstance3D = slot["node"]
		var sp := fp + side * (sgn * randf_range(0.18, 0.34)) - fwd * randf_range(0.0, seg_len * 0.35)
		si.scale = Vector3(randf_range(0.34, 0.62), randf_range(0.30, 0.52), randf_range(0.42, 0.74))
		si.global_position = Vector3(sp.x, 0.0, sp.z)
		var rot := Vector3(randf_range(-0.14, 0.14), yaw + randf_range(-0.22, 0.22), sgn * deg_to_rad(randf_range(18.0, 34.0)))
		si.rotation = rot
		slot["base_y"] = 0.008
		slot["peak_y"] = 0.052 * intensity
		slot["base_rot"] = rot
		slot["hold"] = 12.0 + randf_range(0.0, 2.0)
		slot["age"] = 0.0
		slot["active"] = true
		si.visible = true
	_spawn_stone_chunks(Vector3(center.x, 0.04, center.z), 4, 0.62, 0.56, -fwd)
	spawn_sparks(Vector3(center.x, 0.10, center.z) + side * randf_range(-half_stance, half_stance), (-fwd * 0.85 + Vector3.UP * 0.42).normalized(), Color(2.9, 2.05, 1.05, 1.0), 0.32 * clampf(intensity, 0.6, 1.25))
	if emit_dust:
		spawn_dust_ring(center, clampf(0.48 * intensity, 0.32, 0.78))

func _make_blood_droplet_mesh() -> ArrayMesh:
	# Smooth revolved 3D hydrodynamic arterial teardrop (plump leading bulb at +Y, pinched trailing tail at -Y)
	var profile: Array[Vector2] = [
		Vector2(0.0008, -0.145),
		Vector2(0.0045, -0.105),
		Vector2(0.0105, -0.058),
		Vector2(0.0195, -0.014),
		Vector2(0.0285, 0.024),
		Vector2(0.0305, 0.050),
		Vector2(0.0245, 0.072),
		Vector2(0.0130, 0.085),
		Vector2(0.0010, 0.091),
	]
	var segs := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in profile.size() - 1:
		var r0 := profile[ri].x
		var y0 := profile[ri].y
		var r1 := profile[ri + 1].x
		var y1 := profile[ri + 1].y
		for si in segs:
			var a0 := (float(si) / float(segs)) * TAU
			var a1 := (float(si + 1) / float(segs)) * TAU
			var v00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var v10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var v11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var v01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			st.add_vertex(v00); st.add_vertex(v01); st.add_vertex(v11)
			st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v10)
	st.generate_normals()
	return st.commit()

func _make_blood_jet_emitter() -> GPUParticles3D:
	# True 3D glossy sculpted arterial liquid teardrop streams arcing physically under gravity
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.88
	gp.randomness = 0.48
	gp.amount = 54
	gp.lifetime = 0.56
	gp.visibility_aabb = AABB(Vector3(-9, -4, -9), Vector3(18, 11, 18))

	if _pm_blood_jet == null:
		var pm := ParticleProcessMaterial.new()
		pm.particle_flag_align_y = true
		pm.direction = Vector3(0.0, 0.30, 1.0)
		pm.spread = 22.0
		pm.initial_velocity_min = 3.0
		pm.initial_velocity_max = 9.8
		pm.gravity = Vector3(0.0, -21.8, 0.0)
		pm.damping_min = 0.8
		pm.damping_max = 3.0
		pm.scale_min = 0.24
		pm.scale_max = 0.64
		var sc_curve := Curve.new()
		sc_curve.add_point(Vector2(0.0, 0.72))
		sc_curve.add_point(Vector2(0.22, 1.08))
		sc_curve.add_point(Vector2(0.82, 0.76))
		sc_curve.add_point(Vector2(1.0, 0.08))
		var sc_tex := CurveTexture.new()
		sc_tex.curve = sc_curve
		pm.scale_curve = sc_tex
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		grad.colors = PackedColorArray([
			Color(1.08, 0.92, 0.90, 1.0),
			Color(0.88, 0.76, 0.76, 1.0),
			Color(0.55, 0.48, 0.48, 1.0),
		])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		_pm_blood_jet = pm
	gp.process_material = _pm_blood_jet
	gp.draw_pass_1 = _mesh_blood_drop_3d
	add_child(gp)
	return gp

func _make_blood_bead_emitter() -> GPUParticles3D:
	# Fine glittering 3D satellite blood micro-beads bursting softly around primary teardrop streams
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.randomness = 0.52
	gp.amount = 38
	gp.lifetime = 0.48
	gp.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 10, 16))
	if _pm_blood_bead == null:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 0.38, 1.0)
		pm.spread = 36.0
		pm.initial_velocity_min = 1.8
		pm.initial_velocity_max = 6.6
		pm.gravity = Vector3(0.0, -18.5, 0.0)
		pm.damping_min = 1.8
		pm.damping_max = 4.6
		pm.scale_min = 0.24
		pm.scale_max = 0.68
		var sc_curve := Curve.new()
		sc_curve.add_point(Vector2(0.0, 0.85))
		sc_curve.add_point(Vector2(0.75, 0.68))
		sc_curve.add_point(Vector2(1.0, 0.04))
		var sc_tex := CurveTexture.new()
		sc_tex.curve = sc_curve
		pm.scale_curve = sc_tex
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
		_pm_blood_bead = pm
	gp.process_material = _pm_blood_bead
	gp.draw_pass_1 = _mesh_blood_bead_3d
	add_child(gp)
	return gp

func _make_blood_mist_emitter() -> GPUParticles3D:
	# Photographic fine translucent scarlet-oxblood aerosol spray hanging softly in warm firelight
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.90
	gp.amount = 5
	gp.lifetime = 0.34
	gp.visibility_aabb = AABB(Vector3(-7, -3, -7), Vector3(14, 8, 14))

	if _pm_blood_mist == null:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 0.18, 1.0)
		pm.spread = 30.0
		pm.initial_velocity_min = 1.6
		pm.initial_velocity_max = 4.8
		pm.gravity = Vector3(0.0, -3.6, 0.0)
		pm.damping_min = 5.0
		pm.damping_max = 7.6
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -35.0
		pm.angular_velocity_max = 35.0
		pm.scale_min = 0.40
		pm.scale_max = 0.96
		var sc_curve := Curve.new()
		sc_curve.add_point(Vector2(0.0, 0.30))
		sc_curve.add_point(Vector2(0.32, 0.88))
		sc_curve.add_point(Vector2(1.0, 1.32))
		var sc_tex := CurveTexture.new()
		sc_tex.curve = sc_curve
		pm.scale_curve = sc_tex
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
		grad.colors = PackedColorArray([
			Color(0.26, 0.008, 0.007, 0.19),
			Color(0.13, 0.004, 0.003, 0.09),
			Color(0.04, 0.002, 0.002, 0.0),
		])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		_pm_blood_mist = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(1.55, 1.55)
		var mat := ShaderMaterial.new()
		mat.shader = _shader_wispy_smoke
		mat.set_shader_parameter("smoke_tex", _tex_smoke_mist)
		mat.set_shader_parameter("shadow_color", Color(0.04, 0.002, 0.002))
		mat.set_shader_parameter("lit_color", Color(0.18, 0.008, 0.007))
		mat.set_shader_parameter("rim_color", Color(0.14, 0.008, 0.009))
		mat.set_shader_parameter("density", 0.34)
		mat.set_shader_parameter("soft_dist", 0.95)
		mat.set_shader_parameter("warp_amp", 0.24)
		mat.set_shader_parameter("flow_speed", 0.42)
		mat.set_shader_parameter("noise_scale", 3.2)
		mat.set_shader_parameter("edge_softness", 0.48)
		mat.render_priority = 3
		qm.material = mat
		_qm_blood_mist = qm
	gp.process_material = _pm_blood_mist
	gp.draw_pass_1 = _qm_blood_mist
	add_child(gp)
	return gp

func _make_dust_burst_emitter() -> GPUParticles3D:
	# Billowing grounded radial stone-dust & temple ash plume replacing fake flat white shockwave rings!
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.randomness = 0.35
	gp.amount = 30
	gp.lifetime = 1.38
	gp.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 7, 20))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 1.15
	pm.emission_ring_inner_radius = 0.28
	pm.emission_ring_height = 0.42
	pm.direction = Vector3(0.0, 0.28, 0.0)
	pm.spread = 82.0
	pm.radial_velocity_min = 2.0
	pm.radial_velocity_max = 5.2
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.25
	pm.gravity = Vector3(0.0, 0.38, 0.0)
	pm.damping_min = 2.8
	pm.damping_max = 4.8
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -70.0
	pm.angular_velocity_max = 70.0
	pm.scale_min = 1.15
	pm.scale_max = 2.65
	if _qm_dust_burst == null:
		var sc_curve := Curve.new()
		sc_curve.add_point(Vector2(0.0, 0.32))
		sc_curve.add_point(Vector2(0.28, 0.95))
		sc_curve.add_point(Vector2(1.0, 1.65))
		_dust_scale_tex = CurveTexture.new()
		_dust_scale_tex.curve = sc_curve
		var grad := Gradient.new()
		grad.set_color(0, Color(0.36, 0.30, 0.26, 0.0))
		grad.add_point(0.12, Color(0.42, 0.34, 0.29, 0.62))
		grad.add_point(0.52, Color(0.25, 0.22, 0.21, 0.34))
		grad.set_color(1, Color(0.11, 0.11, 0.13, 0.0))
		_dust_color_tex = GradientTexture1D.new()
		_dust_color_tex.gradient = grad
		var qm := QuadMesh.new()
		qm.size = Vector2(2.05, 1.75)
		var mat := ShaderMaterial.new()
		mat.shader = _shader_wispy_smoke
		mat.set_shader_parameter("smoke_tex", _tex_smoke_dust)
		mat.set_shader_parameter("shadow_color", Color(0.11, 0.11, 0.14))
		mat.set_shader_parameter("lit_color", Color(0.58, 0.49, 0.42))
		mat.set_shader_parameter("rim_color", Color(0.46, 0.54, 0.66))
		mat.set_shader_parameter("density", 0.92)
		mat.set_shader_parameter("soft_dist", 0.58)
		mat.set_shader_parameter("warp_amp", 0.29)
		mat.set_shader_parameter("flow_speed", 0.52)
		mat.set_shader_parameter("noise_scale", 3.1)
		mat.set_shader_parameter("edge_softness", 0.44)
		mat.render_priority = 2
		qm.material = mat
		_qm_dust_burst = qm
	pm.scale_curve = _dust_scale_tex
	pm.color_ramp = _dust_color_tex
	gp.process_material = pm
	gp.draw_pass_1 = _qm_dust_burst
	add_child(gp)
	return gp

func _make_wood_chip_emitter() -> GPUParticles3D:
	# Splintered charred lacquer wood shards tumbling & bouncing across the stone floor
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.96
	gp.amount = 24
	gp.lifetime = 0.92
	gp.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 9, 16))

	if _pm_wood_chip == null:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 0.52, 1.0)
		pm.spread = 54.0
		pm.initial_velocity_min = 3.8
		pm.initial_velocity_max = 11.2
		pm.gravity = Vector3(0.0, -23.5, 0.0)
		pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
		pm.collision_bounce = 0.38
		pm.collision_friction = 0.55
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -520.0
		pm.angular_velocity_max = 520.0
		pm.scale_min = 0.24
		pm.scale_max = 0.78
		_pm_wood_chip = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(0.13, 0.21)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _tex_wood
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.roughness = 0.72
		qm.material = mat
		_qm_wood_chip = qm
	gp.process_material = _pm_wood_chip
	gp.draw_pass_1 = _qm_wood_chip
	add_child(gp)
	return gp

func _make_spark_emitter() -> GPUParticles3D:
	# Razor-thin high-velocity HDR forged-steel sparks that physically bounce & skitter across the lotus floor!
	var gp := GPUParticles3D.new()
	gp.emitting = false
	gp.one_shot = true
	gp.explosiveness = 0.98
	gp.randomness = 0.45
	gp.amount = 76
	gp.lifetime = 0.68
	gp.visibility_aabb = AABB(Vector3(-10, -4, -10), Vector3(20, 10, 20))

	if _pm_spark == null:
		var pm := ParticleProcessMaterial.new()
		pm.particle_flag_align_y = true
		pm.direction = Vector3(0.0, 0.34, 1.0)
		pm.spread = 68.0
		pm.initial_velocity_min = 7.5
		pm.initial_velocity_max = 22.0
		pm.gravity = Vector3(0.0, -24.0, 0.0)
		pm.damping_min = 1.2
		pm.damping_max = 3.2
		pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
		pm.collision_bounce = 0.56
		pm.collision_friction = 0.22
		pm.scale_min = 0.35
		pm.scale_max = 1.15
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 0.98, 0.90, 1.0))
		grad.add_point(0.24, Color(1.0, 0.66, 0.20, 1.0))
		grad.add_point(0.68, Color(0.88, 0.20, 0.03, 0.85))
		grad.set_color(1, Color(0.32, 0.04, 0.01, 0.0))
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex
		_pm_spark = pm
	gp.process_material = _pm_spark

	var qm := QuadMesh.new()
	qm.size = Vector2(0.024, 0.38)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex_ember
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(4.6, 3.1, 1.45, 1.0)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 6
	qm.material = mat
	gp.draw_pass_1 = qm
	add_child(gp)
	return gp

func _init_particle_pools() -> void:
	for i in BLOOD_JET_POOL:
		_blood_jets.append(_make_blood_jet_emitter())
		_blood_beads.append(_make_blood_bead_emitter())
	for i in BLOOD_MIST_POOL:
		_blood_mists.append(_make_blood_mist_emitter())
	for i in DUST_BURST_POOL:
		_dust_bursts.append(_make_dust_burst_emitter())
	for i in WOOD_CHIP_POOL:
		_wood_chips.append(_make_wood_chip_emitter())
	for i in SPARK_POOL:
		_sparks.append(_make_spark_emitter())

func _init_quad_pools() -> void:
	var q_unit := QuadMesh.new()
	q_unit.size = Vector2(1.0, 1.0)

	# Tight localized split-second metallic contact glare (never a giant cross covering both fighters!)
	for i in FLARE_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = q_unit
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _tex_hit_flare
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.render_priority = 7
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_flares.append({"node": mi, "mat": mat, "life": 0.0, "max_life": 0.09, "len": 1.6, "thick": 0.1, "color": Color.WHITE, "active": false})

	# Restrained moon-silver tapered crescent air-slice arcs for Hero swordsmanship
	var arc_shader := load("res://shaders/hero_slash_arc.gdshader") as Shader
	if arc_shader:
		var arc_mesh := _make_slash_arc_mesh(1.00, 2.16, 152.0, 32)
		for i in 8:
			var ami := MeshInstance3D.new()
			ami.mesh = arc_mesh
			ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var amat := ShaderMaterial.new()
			amat.shader = arc_shader
			amat.render_priority = 9
			ami.material_override = amat
			ami.extra_cull_margin = 3.0
			ami.visible = false
			add_child(ami)
			_slash_arcs.append({"node": ami, "mat": amat, "life": 0.0, "max_life": 0.19, "sc": 1.0, "active": false})

	# Real photographic high-speed fluid blood splashes eroded frame-by-frame into tearing filaments
	for i in SPLASH_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = q_unit
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _shader_blood_fluid
		mat.set_shader_parameter("splash_tex", _tex_blood_whip if i % 2 == 0 else _tex_blood_burst)
		mat.set_shader_parameter("erode", 0.0)
		mat.set_shader_parameter("darkness", 1.0)
		mat.render_priority = 5
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_splashes.append({"node": mi, "mat": mat, "vel": Vector3.ZERO, "life": 0.0, "max_life": 0.34, "sx": 2.0, "sy": 1.4, "active": false})

	# Screen-space radial heat/air-pressure refraction lens waves (replaces rigid white wireframe rings!)
	for i in REFRACT_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = q_unit
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _shader_shock_refract
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("strength", 0.036)
		mat.render_priority = 8
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_refracts.append({"node": mi, "mat": mat, "life": 0.0, "max_life": 0.24, "max_sz": 5.5, "active": false})

	# Glowing fractured ground fissure telegraph exclusively for Boss leap & Phase 2 meteors
	var q_floor := QuadMesh.new()
	q_floor.size = Vector2(1.0, 1.0)
	q_floor.orientation = PlaneMesh.FACE_Y
	for i in TELEGRAPH_POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = q_floor
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _shader_telegraph
		mat.set_shader_parameter("progress", 0.0)
		mat.render_priority = 2
		mi.material_override = mat
		mi.visible = false
		add_child(mi)
		_telegraphs.append({"node": mi, "mat": mat, "life": 0.0, "max_life": 0.8, "active": false})

func _orient_along(node: Node3D, dir: Vector3) -> void:
	var d := dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		d = Vector3.BACK
	node.rotation = Vector3(0.0, atan2(d.x, d.z), 0.0)

func spawn_blood_burst(origin: Vector3, spray_dir: Vector3, tier: int, cam_basis: Basis, with_wood := true) -> void:
	var dir := spray_dir
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	dir = dir.normalized()

	# 1. Restrained crisp directional dark-oxblood blade flick
	var jet := _blood_jets[_blood_jet_idx]
	_blood_jet_idx = (_blood_jet_idx + 1) % BLOOD_JET_POOL
	jet.global_position = origin
	_orient_along(jet, dir)
	jet.amount_ratio = clampf((0.48 if tier == 0 else (0.72 if tier == 1 else 0.92)) * _vfx_density, 0.15, 1.0)
	jet.restart()
	jet.emitting = true

	if tier >= 1:
		var jet2 := _blood_jets[_blood_jet_idx]
		_blood_jet_idx = (_blood_jet_idx + 1) % BLOOD_JET_POOL
		jet2.global_position = origin + dir * 0.12
		_orient_along(jet2, dir.rotated(Vector3.UP, randf_range(-0.40, 0.40)))
		jet2.amount_ratio = clampf((0.36 if tier == 1 else 0.56) * _vfx_density, 0.15, 1.0)
		jet2.restart()
		jet2.emitting = true

	# 2. Subtle brief dark crimson aerosol puff (rate-limited on routine light taps to cut overlapping depth-softened overdraw)
	var now_ms := Time.get_ticks_msec()
	if tier >= 1 or now_ms - _last_blood_mist_ms >= 220:
		_last_blood_mist_ms = now_ms
		var mist := _blood_mists[_blood_mist_idx]
		_blood_mist_idx = (_blood_mist_idx + 1) % BLOOD_MIST_POOL
		mist.global_position = origin + dir * 0.18
		_orient_along(mist, dir)
		mist.amount_ratio = clampf((0.28 if tier == 0 else (0.48 if tier == 1 else 0.70)) * _vfx_density, 0.15, 1.0)
		mist.restart()
		mist.emitting = true

	# 3. Physically bouncing charred puppet wood splinters
	if with_wood:
		var wood := _wood_chips[_wood_chip_idx]
		_wood_chip_idx = (_wood_chip_idx + 1) % WOOD_CHIP_POOL
		wood.global_position = origin
		_orient_along(wood, dir)
		wood.amount_ratio = clampf((0.34 if tier == 0 else (0.64 if tier == 1 else 0.88)) * _vfx_density, 0.15, 1.0)
		wood.restart()
		wood.emitting = true

	# 4. Sparse fine glossy 3D satellite droplets
	var _unused_cb := cam_basis
	var beads := _blood_beads[_blood_bead_idx]
	_blood_bead_idx = (_blood_bead_idx + 1) % BLOOD_JET_POOL
	beads.global_position = origin
	_orient_along(beads, dir)
	beads.amount_ratio = clampf((0.30 if tier == 0 else (0.50 if tier == 1 else 0.70)) * _vfx_density, 0.15, 1.0)
	beads.restart()
	beads.emitting = true

	# 5. Restrained persistent dark oxblood stains on flagstones (no flooding from routine taps)
	var decals_n := (1 if randf() < 0.60 else 0) if tier == 0 else (1 if tier == 1 else 2)
	for k in decals_n:
		var dist_fwd := randf_range(0.45, 1.65 + tier * 0.55)
		var lateral := dir.cross(Vector3.UP) * randf_range(-0.82, 0.82)
		var flat_d := Vector3(dir.x, 0.0, dir.z)
		flat_d = flat_d.normalized() if flat_d.length_squared() > 0.001 else Vector3.FORWARD
		var fp := Vector3(origin.x, 0.0, origin.z) + flat_d * dist_fwd + lateral
		if Vector2(fp.x, fp.z).length() <= 14.0:
			spawn_blood_decal(fp, atan2(flat_d.x, flat_d.z), (0.68 if tier == 0 else (1.02 if tier == 1 else 1.28)) * randf_range(0.78, 1.18))

func spawn_blood_fountain(origin: Vector3, up_dir: Vector3, cam_basis: Basis, strength := 1.0) -> void:
	# Focused, restrained vertical arterial stream for the decapitation finisher (crisp silhouette without filling the frame)
	var up := up_dir.normalized() if up_dir.length_squared() > 0.001 else Vector3.UP
	var local_emit := Vector3(0.0, 0.30, 1.0).normalized()
	var align_q := Quaternion(local_emit, up)
	var jet := _blood_jets[_blood_jet_idx]
	_blood_jet_idx = (_blood_jet_idx + 1) % BLOOD_JET_POOL
	jet.global_position = origin
	var jitter_q := Quaternion.from_euler(Vector3(randf_range(-0.08, 0.08), randf_range(-0.14, 0.14), randf_range(-0.08, 0.08)))
	jet.global_basis = Basis(jitter_q * align_q)
	jet.amount_ratio = clampf(0.95 * strength, 0.30, 1.0)
	jet.restart()
	jet.emitting = true

	if strength >= 0.45:
		var jet2 := _blood_jets[_blood_jet_idx]
		_blood_jet_idx = (_blood_jet_idx + 1) % BLOOD_JET_POOL
		jet2.global_position = origin + up * 0.06
		jet2.global_basis = Basis(Quaternion.from_euler(Vector3(randf_range(-0.14, 0.14), randf_range(0.0, TAU), randf_range(-0.14, 0.14))) * align_q)
		jet2.amount_ratio = clampf(0.58 * strength, 0.22, 0.68)
		jet2.restart()
		jet2.emitting = true

	var mist := _blood_mists[_blood_mist_idx]
	_blood_mist_idx = (_blood_mist_idx + 1) % BLOOD_MIST_POOL
	mist.global_position = origin + up * 0.22
	mist.global_basis = Basis(align_q)
	mist.amount_ratio = clampf(0.62 * strength, 0.22, 0.74)
	mist.restart()
	mist.emitting = true

	var _unused_fcb := cam_basis
	var fbeads := _blood_beads[_blood_bead_idx]
	_blood_bead_idx = (_blood_bead_idx + 1) % BLOOD_JET_POOL
	fbeads.global_position = origin + up * 0.08
	fbeads.global_basis = Basis(Quaternion(Vector3(0.0, 0.38, 1.0).normalized(), up))
	fbeads.amount_ratio = clampf(0.68 * strength, 0.26, 0.80)
	fbeads.restart()
	fbeads.emitting = true

	var ang := randf_range(0.0, TAU)
	var fp := Vector3(origin.x, 0.0, origin.z) + Vector3(cos(ang), 0.0, sin(ang)) * randf_range(0.10, 0.96)
	if Vector2(fp.x, fp.z).length() <= 14.0:
		spawn_blood_decal(fp, ang, randf_range(0.95, 1.42) * strength)

func spawn_blood_decal(floor_pos: Vector3, yaw: float, radius: float) -> void:
	var slot := _blood_puddles[_blood_puddle_idx]
	_blood_puddle_idx = (_blood_puddle_idx + 1) % MAX_BLOOD_PUDDLES
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mat.set_shader_parameter("decal_tex", _tex_blood_puddles[randi() % _tex_blood_puddles.size()])
	mat.set_shader_parameter("grow", 0.28)
	mat.set_shader_parameter("seed", randf() * 50.0)
	mi.global_position = Vector3(floor_pos.x, 0.012 + float(slot["slot"]) * 0.00035, floor_pos.z)
	mi.rotation = Vector3(0.0, yaw + randf_range(-0.45, 0.45), 0.0)
	mi.scale = Vector3(radius * randf_range(0.84, 1.15), 1.0, radius * randf_range(1.16, 1.58))
	mi.visible = true
	slot["age"] = 0.0
	slot["active"] = true

func spawn_scorch_decal(floor_pos: Vector3, radius: float) -> void:
	var slot := _scorch_decals[_scorch_decal_idx]
	_scorch_decal_idx = (_scorch_decal_idx + 1) % MAX_SCORCH_DECALS
	var mi: MeshInstance3D = slot["node"]
	mi.global_position = Vector3(floor_pos.x, 0.007 + float(slot["slot"]) * 0.00028, floor_pos.z)
	mi.rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)
	mi.scale = Vector3(radius * 2.15, 1.0, radius * 2.15)
	mi.visible = true
	slot["age"] = 0.0
	slot["active"] = true

func spawn_dust_ring(origin: Vector3, intensity := 1.0) -> void:
	var db := _dust_bursts[_dust_burst_idx]
	_dust_burst_idx = (_dust_burst_idx + 1) % DUST_BURST_POOL
	db.global_position = Vector3(origin.x, 0.56, origin.z)
	db.amount_ratio = clampf(intensity * _vfx_density, 0.20, 1.0)
	var pm := db.process_material as ParticleProcessMaterial
	if pm:
		pm.radial_velocity_max = 3.8 + intensity * 2.8
	db.restart()
	db.emitting = true

func spawn_refract_wave(origin: Vector3, max_size: float, strength := 0.032, max_life := 0.22, tint := Color(1.0, 0.72, 0.42), cam_basis := Basis.IDENTITY) -> void:
	var slot := _find_free(_refracts)
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mi.global_position = origin
	if cam_basis != Basis.IDENTITY:
		mi.global_basis = cam_basis
	mi.scale = Vector3.ONE * max_size
	mat.set_shader_parameter("progress", 0.02)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("rim_tint", tint)
	mi.visible = true
	slot["life"] = 0.0
	slot["max_life"] = max_life
	slot["max_sz"] = max_size
	slot["active"] = true

func spawn_telegraph(floor_pos: Vector3, radius: float, duration: float, col := Color(1.9, 0.36, 0.08)) -> void:
	var slot := _find_free(_telegraphs)
	var mi: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	mi.global_position = Vector3(floor_pos.x, 0.028, floor_pos.z)
	mi.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("glow_col", col)
	mi.visible = true
	slot["life"] = 0.0
	slot["max_life"] = maxf(0.1, duration)
	slot["active"] = true

func spawn_sparks(origin: Vector3, dir: Vector3, hdr_color: Color, ratio := 0.85) -> void:
	var sp := _sparks[_spark_idx]
	_spark_idx = (_spark_idx + 1) % SPARK_POOL
	sp.global_position = origin
	_orient_along(sp, dir)
	sp.amount_ratio = clampf(ratio * _vfx_density, 0.18, 1.0)
	var qm := sp.draw_pass_1 as QuadMesh
	if qm and qm.material is StandardMaterial3D:
		(qm.material as StandardMaterial3D).albedo_color = hdr_color
	sp.restart()
	sp.emitting = true

func spawn_hit_flare(origin: Vector3, hdr_color: Color, length: float, cross: bool, cam_basis: Basis) -> void:
	# Compact razor-thin incandescent spark starburst flashed strictly at metal contact point
	var base_ang := randf_range(-0.65, 0.65) + 0.42
	var angles := [base_ang]
	if cross:
		angles.append(base_ang + PI * 0.48 + randf_range(-0.2, 0.2))
	for i in angles.size():
		var slot := _find_free(_flares)
		var mi: MeshInstance3D = slot["node"]
		var mat: StandardMaterial3D = slot["mat"]
		mi.global_position = origin
		mi.global_basis = cam_basis.rotated(cam_basis.z, angles[i])
		var l := length * (0.30 if i == 0 else 0.22)
		var col := Color(1.42, 1.26, 0.98, 0.60) if i == 0 else Color(hdr_color.r * 0.38, hdr_color.g * 0.32, hdr_color.b * 0.24, 0.48)
		mat.albedo_color = col
		mi.scale = Vector3(l * 0.35, l * 0.042, 1.0)
		mi.visible = true
		slot["life"] = 0.0
		slot["max_life"] = 0.062 if cross else 0.048
		slot["len"] = l
		slot["thick"] = l * 0.032
		slot["color"] = col
		slot["active"] = true

func spawn_shock_impact(origin: Vector3, radius: float, tint: Color, cam_basis: Basis, dust_strength := 0.85, refract_strength := 0.032) -> void:
	if dust_strength > 0.05:
		spawn_dust_ring(origin, dust_strength)
	if refract_strength > 0.002:
		spawn_refract_wave(origin + Vector3(0.0, 0.9, 0.0), radius * 1.45, refract_strength, 0.24, tint, cam_basis)

func _make_tornado_funnel_mesh(height: float, r_bot: float, r_mid: float, r_top: float, seg_u: int, seg_v: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iv in seg_v:
		var v0 := float(iv) / float(seg_v)
		var v1 := float(iv + 1) / float(seg_v)
		var y0 := v0 * height
		var y1 := v1 * height
		var r0 := lerpf(r_bot, r_mid, pow(v0, 0.62)) + (r_top - r_mid) * pow(v0, 2.25)
		var r1 := lerpf(r_bot, r_mid, pow(v1, 0.62)) + (r_top - r_mid) * pow(v1, 2.25)
		for iu in seg_u:
			var u0 := float(iu) / float(seg_u)
			var u1 := float(iu + 1) / float(seg_u)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var c0 := cos(a0); var s0 := sin(a0)
			var c1 := cos(a1); var s1 := sin(a1)
			var p00 := Vector3(c0 * r0, y0, s0 * r0)
			var p10 := Vector3(c1 * r0, y0, s1 * r0)
			var p01 := Vector3(c0 * r1, y1, s0 * r1)
			var p11 := Vector3(c1 * r1, y1, s1 * r1)
			var n0 := Vector3(c0, 0.24, s0).normalized()
			var n1 := Vector3(c1, 0.24, s1).normalized()
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	return st.commit()

func _init_tornado_assets() -> void:
	# Towering dramatic storm pillars (~9m tall) with sleek tapered waists at fighter height so dodge corridors read cleanly
	_tornado_inner_mesh = _make_tornado_funnel_mesh(8.6, 0.34, 0.90, 2.28, 32, 22)
	_tornado_outer_mesh = _make_tornado_funnel_mesh(9.3, 0.54, 1.32, 3.05, 32, 20)
	_tornado_bolt_mat = StandardMaterial3D.new()
	_tornado_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tornado_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tornado_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tornado_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tornado_bolt_mat.vertex_color_use_as_albedo = true
	_tornado_bolt_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_tornado_bolt_mat.render_priority = 6

func spawn_fireball(origin: Vector3, vel: Vector3, damage: float) -> void:
	spawn_tornado(origin, vel, damage)

func _init_tornado_pool() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 1.15
	pm.emission_ring_inner_radius = 0.30
	pm.emission_ring_height = 0.48
	pm.direction = Vector3.UP
	pm.spread = 36.0
	pm.initial_velocity_min = 5.4
	pm.initial_velocity_max = 10.8
	pm.radial_velocity_min = 1.1
	pm.radial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, 3.4, 0.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -280.0
	pm.angular_velocity_max = 280.0
	pm.scale_min = 0.78
	pm.scale_max = 1.72
	var grad := Gradient.new()
	grad.set_color(0, Color(0.48, 0.40, 0.34, 0.0))
	grad.add_point(0.18, Color(0.44, 0.40, 0.44, 0.62))
	grad.add_point(0.68, Color(0.24, 0.29, 0.40, 0.36))
	grad.set_color(1, Color(0.12, 0.16, 0.26, 0.0))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	_tornado_pm = pm
	var tmat := ShaderMaterial.new()
	tmat.shader = _shader_wispy_smoke
	tmat.set_shader_parameter("smoke_tex", _tex_smoke_dust)
	tmat.set_shader_parameter("shadow_color", Color(0.065, 0.075, 0.115))
	tmat.set_shader_parameter("lit_color", Color(0.38, 0.36, 0.40))
	tmat.set_shader_parameter("rim_color", Color(0.48, 0.75, 1.0))
	tmat.set_shader_parameter("density", 0.74)
	tmat.set_shader_parameter("soft_dist", 0.85)
	tmat.set_shader_parameter("warp_amp", 0.34)
	tmat.set_shader_parameter("flow_speed", 1.05)
	tmat.set_shader_parameter("noise_scale", 3.1)
	tmat.set_shader_parameter("edge_softness", 0.46)
	tmat.render_priority = 3
	_tornado_trail_quad = QuadMesh.new()
	_tornado_trail_quad.size = Vector2(2.15, 2.15)
	_tornado_trail_quad.material = tmat
	for _i in TORNADO_POOL:
		var root := Node3D.new()
		root.visible = false
		var smat := ShaderMaterial.new()
		smat.shader = _shader_tornado
		smat.set_shader_parameter("shell_layer", 0.0)
		smat.render_priority = 4
		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = _tornado_inner_mesh
		inner_mi.material_override = smat
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inner_mi.extra_cull_margin = 4.0
		root.add_child(inner_mi)
		var omat := ShaderMaterial.new()
		omat.shader = _shader_tornado
		omat.set_shader_parameter("shell_layer", 1.0)
		omat.render_priority = 5
		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = _tornado_outer_mesh
		outer_mi.material_override = omat
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outer_mi.extra_cull_margin = 4.5
		root.add_child(outer_mi)
		var bolt_mesh := ImmediateMesh.new()
		var bolt_mi := MeshInstance3D.new()
		bolt_mi.mesh = bolt_mesh
		bolt_mi.material_override = _tornado_bolt_mat
		bolt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt_mi.extra_cull_margin = 5.0
		root.add_child(bolt_mi)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_texture = _tex_ember
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		hmat.albedo_color = Color(0.30, 0.56, 1.05, 0.08)
		hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		hmat.render_priority = 3
		var halo := Sprite3D.new()
		halo.texture = _tex_ember
		halo.pixel_size = 0.022
		halo.position = Vector3(0.0, 2.85, 0.0)
		halo.material_override = hmat
		root.add_child(halo)
		var storm_light := OmniLight3D.new()
		storm_light.light_color = Color(0.54, 0.78, 1.0)
		storm_light.light_energy = 2.2
		storm_light.omni_range = 8.8
		storm_light.omni_attenuation = 1.55
		storm_light.shadow_enabled = false
		storm_light.position = Vector3(0.0, 3.10, 0.0)
		root.add_child(storm_light)
		var trail := GPUParticles3D.new()
		trail.amount = 36
		trail.lifetime = 0.66
		trail.emitting = false
		trail.visibility_aabb = AABB(Vector3(-6.0, -0.5, -6.0), Vector3(12.0, 11.0, 12.0))
		trail.process_material = _tornado_pm
		trail.draw_pass_1 = _tornado_trail_quad
		root.add_child(trail)
		add_child(root)
		_tornado_pool.append({
			"node": root, "smat": smat, "omat": omat, "hmat": hmat,
			"bolt_mesh": bolt_mesh, "light": storm_light, "trail": trail,
			"pooled": true, "in_use": false, "is_tornado": true,
		})

func release_projectile(p: Dictionary) -> void:
	if bool(p.get("pooled", false)):
		p["in_use"] = false
		var root := p["node"] as Node3D
		if root:
			root.visible = false
		var tr := p.get("trail") as GPUParticles3D
		if tr:
			tr.emitting = false
		var bm := p.get("bolt_mesh") as ImmediateMesh
		if bm:
			bm.clear_surfaces()
	else:
		var node := p.get("node") as Node3D
		if node:
			node.queue_free()

func spawn_tornado(origin: Vector3, vel: Vector3, damage: float) -> void:
	var flat_vel := Vector3(vel.x, 0.0, vel.z)
	if flat_vel.length_squared() < 0.01:
		flat_vel = Vector3.BACK * 13.0
	var slot: Dictionary = {}
	for cand in _tornado_pool:
		if not bool(cand["in_use"]):
			slot = cand
			break
	if slot.is_empty():
		slot = _tornado_pool[0]
		projectiles.erase(slot)
	var seed_val := randf_range(0.0, 48.0)
	var root := slot["node"] as Node3D
	root.position = Vector3(origin.x, 0.0, origin.z)
	root.scale = Vector3(0.46, 0.22, 0.46)
	root.visible = true
	var smat := slot["smat"] as ShaderMaterial
	smat.set_shader_parameter("reflected", 0.0)
	smat.set_shader_parameter("seed_val", seed_val)
	smat.set_shader_parameter("intensity", 1.18)
	var omat := slot["omat"] as ShaderMaterial
	omat.set_shader_parameter("reflected", 0.0)
	omat.set_shader_parameter("seed_val", seed_val + 9.4)
	omat.set_shader_parameter("intensity", 1.02)
	(slot["hmat"] as StandardMaterial3D).albedo_color = Color(0.30, 0.56, 1.05, 0.08)
	var trail := slot["trail"] as GPUParticles3D
	trail.amount_ratio = clampf(_vfx_density, 0.35, 1.0)
	trail.restart()
	trail.emitting = true
	slot["in_use"] = true
	slot["seed"] = seed_val
	slot["arc_timer"] = 0.0
	slot["arc_seed"] = int(randi())
	slot["vel"] = flat_vel
	slot["damage"] = damage
	slot["from_hero"] = false
	slot["life"] = 0.0
	slot["dodged"] = false
	projectiles.append(slot)

static func _emit_lightning_strip(mesh: ImmediateMesh, pts: PackedVector3Array, half_w: float, col: Color, cam_local: Vector3) -> void:
	var n := pts.size()
	if n < 2:
		return
	for k in range(n - 1):
		var p0 := pts[k]
		var p1 := pts[k + 1]
		var seg := p1 - p0
		var v := cam_local - p0.lerp(p1, 0.5)
		var side := seg.cross(v)
		if side.length_squared() < 1e-6:
			side = Vector3.RIGHT
		var u0 := float(k) / float(n - 1)
		var u1 := float(k + 1) / float(n - 1)
		var w0 := half_w * (0.42 + 0.58 * sin(u0 * PI))
		var w1 := half_w * (0.42 + 0.58 * sin(u1 * PI))
		var s0 := side.normalized() * w0
		var s1 := side.normalized() * w1
		var c0 := col
		var c1 := col
		c0.a *= clampf(sin(u0 * PI) * 1.45, 0.15, 1.0)
		c1.a *= clampf(sin(u1 * PI) * 1.45, 0.15, 1.0)
		mesh.surface_set_color(c0)
		mesh.surface_add_vertex(p0 - s0)
		mesh.surface_add_vertex(p0 + s0)
		mesh.surface_set_color(c1)
		mesh.surface_add_vertex(p1 + s1)
		mesh.surface_set_color(c0)
		mesh.surface_add_vertex(p0 - s0)
		mesh.surface_set_color(c1)
		mesh.surface_add_vertex(p1 + s1)
		mesh.surface_add_vertex(p1 - s1)

func update_tornado_visual(p: Dictionary, dt: float, cam_pos: Vector3) -> void:
	var root := p["node"] as Node3D
	if root == null or not root.is_inside_tree():
		return
	var life := float(p["life"])
	var grow_u := clampf(life / 0.19, 0.0, 1.0)
	var grow_e := 1.0 - pow(1.0 - grow_u, 2.6)
	var fade_out := clampf((4.2 - life) / 0.42, 0.0, 1.0)
	var sxz := lerpf(0.42, 1.0, grow_e) * lerpf(0.55, 1.0, fade_out)
	var sy := lerpf(0.22, 1.0, grow_e) * lerpf(0.70, 1.0, fade_out)
	root.scale = Vector3(sxz, sy, sxz)

	var vel: Vector3 = p["vel"]
	var flat_v := Vector3(vel.x, 0.0, vel.z)
	if flat_v.length_squared() > 0.25:
		var fwd := flat_v.normalized()
		var yaw_v := atan2(fwd.x, fwd.z)
		root.rotation = Vector3(0.0, yaw_v, 0.0)
		root.rotate_object_local(Vector3.RIGHT, 0.13)

	var reflected := bool(p["from_hero"])
	var seed_val := float(p["seed"])
	(p["smat"] as ShaderMaterial).set_shader_parameter("intensity", 1.18 * fade_out)
	(p["omat"] as ShaderMaterial).set_shader_parameter("intensity", 1.02 * fade_out)

	p["arc_timer"] = float(p["arc_timer"]) - dt
	if float(p["arc_timer"]) <= 0.0:
		p["arc_timer"] = randf_range(0.042, 0.080)
		p["arc_seed"] = int(randi())

	var rng := _rng
	rng.seed = int(p["arc_seed"])
	var bolt_mesh := p["bolt_mesh"] as ImmediateMesh
	var cam_local := root.global_transform.affine_inverse() * cam_pos
	var outer_col := Color(0.22, 1.65, 1.48, 0.62 * fade_out) if reflected else Color(0.32, 0.76, 2.25, 0.62 * fade_out)
	var core_col := Color(1.30, 2.68, 2.40, 0.94 * fade_out) if reflected else Color(1.65, 2.18, 3.40, 0.94 * fade_out)
	var now := float(Time.get_ticks_msec()) * 0.001

	bolt_mesh.clear_surfaces()
	bolt_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in 4:
		var h_start := rng.randf_range(0.02, 0.22)
		var h_end := rng.randf_range(0.66, 0.98)
		var base_ang := (float(bi) / 4.0) * TAU + now * 6.2 + seed_val + rng.randf_range(-0.42, 0.42)
		var sweep := rng.randf_range(2.2, 4.1) * (1.0 if bi % 2 == 0 else 0.78)
		var segs := 14
		var pts := PackedVector3Array()
		pts.resize(segs + 1)
		var r_bias := rng.randf_range(0.96, 1.24)
		for k in range(segs + 1):
			var u := float(k) / float(segs)
			var h := lerpf(h_start, h_end, u)
			var y := h * 8.65
			var funnel_r := (lerpf(0.40, 1.16, pow(h, 0.62)) + 1.38 * pow(h, 2.25)) * r_bias
			var ang := base_ang + u * sweep
			var env := sin(u * PI)
			var jitter_r := rng.randf_range(-0.38, 0.44) * env
			var jitter_a := rng.randf_range(-0.24, 0.24) * env
			var sway_env := smoothstep(0.0, 0.85, h)
			var sx := sin(h * 3.8 - now * 6.8 + seed_val) * 0.44 * sway_env
			var sz := cos(h * 3.5 - now * 6.3 + seed_val * 1.3) * 0.44 * sway_env
			var r_cur := maxf(0.32, funnel_r + jitter_r)
			pts[k] = Vector3(cos(ang + jitter_a) * r_cur + sx, y, sin(ang + jitter_a) * r_cur + sz)
		_emit_lightning_strip(bolt_mesh, pts, 0.036, outer_col, cam_local)
		_emit_lightning_strip(bolt_mesh, pts, 0.013, core_col, cam_local)

		# Razor-sharp branching lightning fork snapping outward from the dark storm pillar
		if bi < 3:
			var fi := rng.randi_range(3, segs - 3)
			var fp := pts[fi]
			var out_dir := Vector3(fp.x, rng.randf_range(-0.48, 0.48), fp.z).normalized()
			var bpts := PackedVector3Array()
			bpts.resize(5)
			bpts[0] = fp
			var cur := fp
			for bk in range(1, 5):
				cur += (out_dir + Vector3(rng.randf_range(-0.68, 0.68), rng.randf_range(-0.52, 0.52), rng.randf_range(-0.68, 0.68))).normalized() * rng.randf_range(0.34, 0.62)
				cur.y = maxf(0.05, cur.y)
				bpts[bk] = cur
			_emit_lightning_strip(bolt_mesh, bpts, 0.019, outer_col, cam_local)
			_emit_lightning_strip(bolt_mesh, bpts, 0.008, core_col, cam_local)

	# Ground-strike discharge arcs snapping across the red temple bricks around the vortex foot
	for gi in 2:
		var ga := rng.randf_range(0.0, TAU)
		var gpts := PackedVector3Array()
		gpts.resize(6)
		var gp := Vector3(cos(ga) * 0.72, rng.randf_range(0.55, 1.35), sin(ga) * 0.72)
		gpts[0] = gp
		var gdir := Vector3(cos(ga + rng.randf_range(-0.4, 0.4)), -0.78, sin(ga + rng.randf_range(-0.4, 0.4))).normalized()
		for gk in range(1, 6):
			gp += (gdir + Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.35, 0.15), rng.randf_range(-0.55, 0.55))).normalized() * rng.randf_range(0.28, 0.52)
			gp.y = maxf(0.04, gp.y)
			gpts[gk] = gp
		_emit_lightning_strip(bolt_mesh, gpts, 0.025, outer_col, cam_local)
		_emit_lightning_strip(bolt_mesh, gpts, 0.010, core_col, cam_local)
	bolt_mesh.surface_end()

	var light := p["light"] as OmniLight3D
	if light:
		light.light_color = Color(0.42, 0.94, 0.86) if reflected else Color(0.54, 0.78, 1.0)
		light.light_energy = rng.randf_range(1.4, 3.2) * fade_out

func spawn_meteor(target_xz: Vector3) -> void:
	var pos := Vector3(target_xz.x, 0.0, target_xz.z)
	var radius := 2.75
	var q_floor := QuadMesh.new()
	q_floor.size = Vector2(radius * 2.0, radius * 2.0)
	q_floor.orientation = PlaneMesh.FACE_Y
	var crack := MeshInstance3D.new()
	crack.mesh = q_floor
	crack.global_position = pos + Vector3(0.0, 0.03, 0.0)
	var cmat := ShaderMaterial.new()
	cmat.shader = _shader_telegraph
	cmat.set_shader_parameter("progress", 0.0)
	crack.material_override = cmat

	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.72
	sm.height = 1.44
	sm.radial_segments = 16
	sm.rings = 12
	rock.mesh = sm
	var rmat := ShaderMaterial.new()
	rmat.shader = _shader_magma
	rock.material_override = rmat
	rock.global_position = pos + Vector3(0.0, 17.5, 0.0)

	add_child(crack)
	add_child(rock)
	meteors.append({
		"target": pos,
		"radius": radius,
		"crack": crack,
		"cmat": cmat,
		"rock": rock,
		"elapsed": 0.0,
		"duration": 1.24,
	})

func _make_slash_arc_mesh(r_in: float, r_out: float, sweep_deg: float, segs: int) -> ArrayMesh:
	var half := deg_to_rad(sweep_deg * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-half, half, u0)
		var a1 := lerpf(-half, half, u1)
		var d0 := Vector3(sin(a0), 0.0, cos(a0))
		var d1 := Vector3(sin(a1), 0.0, cos(a1))
		var p00 := d0 * r_in
		var p01 := d0 * r_out
		var p10 := d1 * r_in
		var p11 := d1 * r_out
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
	st.generate_normals()
	return st.commit()

func spawn_hero_slash_arc(
	origin: Vector3,
	yaw: float,
	pitch_deg: float,
	roll_deg: float,
	dir_sign := 1.0,
	radius_scale := 1.0,
	dur := 0.19,
	edge_col := Color(1.50, 1.68, 2.02),
	body_col := Color(0.28, 0.38, 0.54),
	intensity := 0.68
) -> void:
	if _slash_arcs.is_empty():
		return
	var s := _find_free(_slash_arcs)
	var mi: MeshInstance3D = s["node"]
	var mat: ShaderMaterial = s["mat"]
	mi.global_position = origin
	mi.global_basis = Basis.from_euler(Vector3(deg_to_rad(pitch_deg), yaw, deg_to_rad(roll_deg)), EULER_ORDER_YXZ)
	mi.scale = Vector3.ONE * radius_scale
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("dir_sign", dir_sign)
	mat.set_shader_parameter("edge_color", edge_col)
	mat.set_shader_parameter("body_color", body_col)
	mat.set_shader_parameter("intensity", intensity)
	mi.visible = true
	s["life"] = 0.0
	s["max_life"] = maxf(0.08, dur)
	s["sc"] = radius_scale
	s["active"] = true

func clear_transient(clear_decals := false) -> void:
	for p in projectiles:
		release_projectile(p)
	projectiles.clear()
	for m in meteors:
		(m["crack"] as Node3D).queue_free()
		(m["rock"] as Node3D).queue_free()
	meteors.clear()
	for pool in [_flares, _slash_arcs, _splashes, _refracts, _telegraphs, _burst_lights]:
		for s in pool:
			s["active"] = false
			(s["node"] as Node3D).visible = false
	if clear_decals:
		for d in _blood_puddles:
			d["active"] = false
			(d["node"] as Node3D).visible = false
		for d in _scorch_decals:
			d["active"] = false
			(d["node"] as Node3D).visible = false
		for d in _floor_cracks:
			d["active"] = false
			(d["node"] as Node3D).visible = false
		for d in _floor_slabs:
			d["active"] = false
			(d["node"] as Node3D).visible = false
		for d in _stone_debris:
			d["active"] = false
			d["settled"] = true
			(d["node"] as Node3D).visible = false

func update_flares(dt: float, cam_basis := Basis.IDENTITY) -> void:
	for s in _flares:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		var u: float = float(s["life"]) / float(s["max_life"])
		var eo := 1.0 - pow(1.0 - u, 3.0)
		var mi: MeshInstance3D = s["node"]
		mi.scale = Vector3(float(s["len"]) * (0.45 + eo * 1.15), float(s["thick"]) * (1.25 * (1.0 - u * 0.88)), 1.0)
		var col: Color = s["color"]
		col.a = pow(1.0 - u, 1.6)
		(s["mat"] as StandardMaterial3D).albedo_color = col

	for s in _slash_arcs:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		var u: float = float(s["life"]) / float(s["max_life"])
		var mi: MeshInstance3D = s["node"]
		mi.scale = Vector3.ONE * (float(s["sc"]) * (0.94 + u * 0.14))
		(s["mat"] as ShaderMaterial).set_shader_parameter("progress", u)

	for s in _refracts:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		var mi: MeshInstance3D = s["node"]
		if cam_basis != Basis.IDENTITY:
			mi.global_basis = cam_basis
		mi.scale = Vector3.ONE * float(s["max_sz"])
		(s["mat"] as ShaderMaterial).set_shader_parameter("progress", float(s["life"]) / float(s["max_life"]))

func tick(dt: float, cam_basis := Basis.IDENTITY) -> void:
	update_flares(dt, cam_basis)
	for s in _splashes:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		var u: float = float(s["life"]) / float(s["max_life"])
		var eo := 1.0 - pow(1.0 - u, 2.5)
		var mi: MeshInstance3D = s["node"]
		var vel: Vector3 = s["vel"]
		vel.y -= 13.5 * dt
		s["vel"] = vel
		mi.global_position += vel * dt
		mi.scale = Vector3(float(s["sx"]) * (0.34 + eo * 0.96), float(s["sy"]) * (0.34 + eo * 0.92), 1.0)
		(s["mat"] as ShaderMaterial).set_shader_parameter("erode", pow(u, 0.85))

	for s in _telegraphs:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		(s["mat"] as ShaderMaterial).set_shader_parameter("progress", float(s["life"]) / float(s["max_life"]))

	for s in _burst_lights:
		if not s["active"]:
			continue
		s["life"] = float(s["life"]) + dt
		if float(s["life"]) >= float(s["max_life"]):
			s["active"] = false
			(s["node"] as Node3D).visible = false
			continue
		var u: float = float(s["life"]) / float(s["max_life"])
		(s["node"] as OmniLight3D).light_energy = float(s["energy"]) * pow(1.0 - u, 2.2)

	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames == 0:
			for pool in [_floor_cracks, _floor_slabs, _stone_debris, _blood_puddles, _scorch_decals, _slash_arcs, _flares, _splashes, _refracts, _telegraphs]:
				for item in pool:
					if not bool(item["active"]):
						(item["node"] as Node3D).visible = false
			for tslot in _tornado_pool:
				if not bool(tslot["in_use"]):
					(tslot["node"] as Node3D).visible = false
					(tslot["trail"] as GPUParticles3D).emitting = false

	for d in _blood_puddles:
		if not d["active"]:
			continue
		if float(d["age"]) < 0.22:
			d["age"] = float(d["age"]) + dt
			var g := lerpf(0.28, 1.0, 1.0 - pow(1.0 - minf(1.0, float(d["age"]) / 0.22), 2.4))
			(d["mat"] as ShaderMaterial).set_shader_parameter("grow", g)

	for c in _floor_cracks:
		if not c["active"]:
			continue
		var age_c := float(c["age"]) + dt
		c["age"] = age_c
		var cmat := c["mat"] as ShaderMaterial
		if age_c <= 0.14:
			var g := lerpf(0.22, 1.0, 1.0 - pow(1.0 - minf(1.0, age_c / 0.11), 2.8))
			cmat.set_shader_parameter("grow", g)
		var hold_c := float(c.get("hold", 11.5))
		var fade_d := float(c.get("fade_dur", 6.5))
		if age_c > hold_c:
			var fu := clampf((age_c - hold_c) / fade_d, 0.0, 1.0)
			if fu >= 1.0:
				c["active"] = false
				(c["node"] as MeshInstance3D).visible = false
				cmat.set_shader_parameter("fade", 0.0)
			else:
				var f_val := 1.0 - fu * fu * (3.0 - 2.0 * fu)
				cmat.set_shader_parameter("fade", f_val)

	for sl in _floor_slabs:
		if not sl["active"]:
			continue
		var age_s := float(sl["age"]) + dt
		sl["age"] = age_s
		var mi: MeshInstance3D = sl["node"]
		var hold_s := float(sl.get("hold", 9.5))
		if age_s < 0.18:
			var u := age_s / 0.18
			var pop := sin(u * PI) * (1.0 - u * 0.35)
			mi.global_position.y = lerpf(float(sl["base_y"]), float(sl["peak_y"]), pop)
		elif age_s > hold_s:
			# Silently flatten tilted slabs flush beneath the granite surface with zero pop and disable draw call
			var su := clampf((age_s - hold_s) / 4.8, 0.0, 1.0)
			if su >= 1.0:
				sl["active"] = false
				mi.visible = false
			else:
				var se := su * su * (3.0 - 2.0 * su)
				var brot: Vector3 = sl["base_rot"]
				mi.rotation = Vector3(lerpf(brot.x, 0.0, se), brot.y, lerpf(brot.z, 0.0, se))
				var sink_depth := maxf(0.06, mi.scale.y * 0.12)
				mi.global_position.y = lerpf(float(sl["base_y"]), -sink_depth, se)

	for db in _stone_debris:
		if not db["active"]:
			continue
		var mi: MeshInstance3D = db["node"]
		if bool(db["settled"]):
			var rage := float(db.get("rest_age", 0.0)) + dt
			db["rest_age"] = rage
			if rage > 6.0:
				var du := clampf((rage - 6.0) / 3.5, 0.0, 1.0)
				if du >= 1.0:
					db["active"] = false
					mi.visible = false
				else:
					var de := du * du * (3.0 - 2.0 * du)
					var ry_s := float(db["rest_y"])
					mi.global_position.y = lerpf(ry_s, -maxf(0.05, ry_s * 2.6), de)
			continue
		var v: Vector3 = db["vel"]
		var ang: Vector3 = db["ang"]
		v.y -= 24.5 * dt
		var p := mi.global_position + v * dt
		var ry: float = float(db["rest_y"])
		if p.y <= ry:
			p.y = ry
			if absf(v.y) > 1.35:
				v.y = -v.y * 0.36
				v.x *= 0.62
				v.z *= 0.62
				ang *= 0.58
			else:
				v = Vector3.ZERO
				ang = Vector3.ZERO
				db["settled"] = true
		var air_age := float(db.get("air_age", 0.0)) + dt
		db["air_age"] = air_age
		if air_age > 4.0 and p.y <= ry + 0.18:
			p.y = ry
			v = Vector3.ZERO
			ang = Vector3.ZERO
			db["settled"] = true
		var r2 := Vector2(p.x, p.z)
		if r2.length() > 14.9:
			r2 = r2.normalized() * 14.9
			p.x = r2.x
			p.z = r2.y
			v.x *= -0.35
			v.z *= -0.35
		mi.global_position = p
		mi.rotation += ang * dt
		db["vel"] = v
		db["ang"] = ang

func _find_free(pool: Array[Dictionary]) -> Dictionary:
	var oldest := pool[0]
	for item in pool:
		if not item["active"]:
			return item
		if float(item["life"]) > float(oldest["life"]):
			oldest = item
	return oldest
