class_name WeaponData
extends Resource

## Pure-data weapon definition for 《乌面》.
## Blender-authored weapons following (X thickness, Y shaft/blade, Z edge) must export with export_yup=False.
## Cross-references use StringName IDs so the resource graph stays strictly acyclic.

enum WeaponClass { BLADE, STAFF, HEAVY_BLADE, LONG_SABER }
enum PassiveId { NONE, PARRY_FOCUS_BONUS, HEAVY_POSTURE_BREAK, EXEC_DAMAGE_UP, FINISHER_SPARK_WAVE }

@export_group("Identity")
@export var id: StringName = &""
@export var display_name: String = ""
@export var short_glyph: String = "刀"
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export var weapon_class: WeaponClass = WeaponClass.BLADE
@export var icon: Texture2D
@export var unlocked_by_default: bool = true
@export var unlock_hint: String = ""
@export var signature_skill_id: StringName = &"sword_judgment"
@export var accent_color: Color = Color(0.76, 0.88, 0.98, 1.0)

@export_group("Visual & Socket")
@export var model_scene: PackedScene
@export var use_normalized_loader: bool = false
@export var norm_length: float = 1.68
@export var norm_grip_ratio: float = 0.22
@export var model_scale_vec: Vector3 = Vector3.ONE
@export var grip_offset: Vector3 = Vector3.ZERO
@export var grip_euler_deg: Vector3 = Vector3.ZERO
@export var uses_blade_idle_aim: bool = true
@export var trail_base_local: Vector3 = Vector3(0.0, 0.24, 0.018)
@export var trail_tip_local: Vector3 = Vector3(0.0, 1.44, -0.035)
@export var trail_core_color: Color = Color(1.36, 1.52, 1.82, 1.0)
@export var trail_edge_color: Color = Color(0.18, 0.24, 0.34, 1.0)
@export var swing_sfx_key: StringName = &"swing_blade"

@export_group("Combat Stats")
# Raw strike values prior to BossController.HERO_DMG_MULT (1/3) vitality scaling.
@export var reach: float = 3.65
@export var light_base_dmg: float = 22.0
@export var heavy_base_dmg: float = 68.0
@export var counter_base_dmg: float = 70.8
@export var light_base_posture: float = 19.0
@export var heavy_base_posture: float = 44.0
@export var counter_base_posture: float = 48.0
@export var finisher_dmg_mult: float = 1.45
@export var execute_dmg_mult: float = 1.0
@export var stamina_light: float = 5.5
@export var stamina_heavy: float = 14.0
@export var guard_chip_ratio: float = 0.25
@export var sig_guard_chip_ratio: float = 0.48
@export var swap_stamina_gain: float = 30.0

@export_group("Combo Timing")
# Aligned to baked hero_mocap_lib.res clip durations (combo_1: 0.467s, combo_2: 0.467s, combo_3: 0.600s).
@export var combo_durs: PackedFloat32Array = PackedFloat32Array([0.37, 0.37, 0.49])
@export var combo_speeds: PackedFloat32Array = PackedFloat32Array([1.24, 1.24, 1.20])
@export var combo_chain_fracs: PackedFloat32Array = PackedFloat32Array([0.78, 0.78, 0.80])
@export var combo_lunge_base: float = 5.2
@export var heavy_dur: float = 0.55
@export var heavy_speed: float = 1.22
@export var heavy_lunge_base: float = 12.4
@export var counter_dur: float = 0.34
@export var counter_speed: float = 1.18

@export_group("Passive")
@export var passive_id: PassiveId = PassiveId.NONE
@export var passive_value: float = 0.0
@export var passive_label: String = ""

func get_combo_dur(step: int) -> float:
	var idx := clampi(step - 1, 0, combo_durs.size() - 1)
	return combo_durs[idx] if not combo_durs.is_empty() else 0.37

func get_combo_speed(step: int) -> float:
	var idx := clampi(step - 1, 0, combo_speeds.size() - 1)
	return combo_speeds[idx] if not combo_speeds.is_empty() else 1.24

func get_combo_chain_frac(step: int) -> float:
	var idx := clampi(step - 1, 0, combo_chain_fracs.size() - 1)
	return combo_chain_fracs[idx] if not combo_chain_fracs.is_empty() else 0.78

func is_staff_like() -> bool:
	return weapon_class == WeaponClass.STAFF
