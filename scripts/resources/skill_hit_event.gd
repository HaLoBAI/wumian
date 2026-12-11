class_name SkillHitEvent
extends Resource

## Embedded sub-resource specifying one strike pulse fired at normalized progress trigger_u of a SkillData clip.

@export_range(0.0, 1.0) var trigger_u: float = 0.35
@export var strike_kind: StringName = &"heavy" # light | heavy | counter
@export var combo_step_tag: int = 3
@export var forward_offset: float = 2.2
@export var radius: float = 4.2
@export var base_dmg: float = 42.0
@export var base_posture: float = 34.0
@export var breaks_ground_armor: bool = false
@export var arc_height: float = 1.32
@export var arc_forward: float = 0.36
@export var arc_pitch_deg: float = 8.0
@export var arc_roll_deg: float = -28.0
@export var arc_dir_sign: float = -1.0
@export var arc_scale: float = 1.15
@export var arc_duration: float = 0.21
@export var arc_intensity: float = 0.78
@export var spawn_fracture: bool = false
@export var fracture_length: float = 2.85
@export var fracture_width: float = 1.28
@export var spawn_gouge: bool = false
@export var gouge_length: float = 2.45
@export var spawn_dust_ring: float = 0.0
@export var spawn_refract: bool = false
@export var refract_radius: float = 5.0
@export var sfx_key: StringName = &"swing_blade"
@export var sfx_volume_db: float = 1.2
@export var sfx_pitch: float = 1.04
@export var extra_slam_sfx: bool = false
