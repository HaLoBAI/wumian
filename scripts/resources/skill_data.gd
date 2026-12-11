class_name SkillData
extends Resource

## Pure-data combat skill / martial seal definition executed by HeroController + SkillComponent.
## All visuals route strictly into pre-warmed VfxManager pools.

enum SkillSlotType { ACTIVE_SEAL, WEAPON_SIGNATURE }
enum SkillArchetype { MELEE_CHAIN, GHOSTSTEP_FLANK, PARRY_WARD }

@export_group("Identity")
@export var id: StringName = &""
@export var display_name: String = ""
@export var seal_glyph: String = "斩"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var slot_type: SkillSlotType = SkillSlotType.ACTIVE_SEAL
@export var archetype: SkillArchetype = SkillArchetype.MELEE_CHAIN
@export var accent_color: Color = Color(0.92, 0.78, 0.44, 1.0)

@export_group("Cost & Cooldown")
@export var focus_pip_cost: int = 1
@export var consume_all_pips: bool = false
@export var extra_pip_dmg_mult: float = 0.24
@export var stamina_cost: float = 0.0
@export var cooldown: float = 8.0

@export_group("Execution")
@export var clip_key: StringName = &"flourish"
@export var fallback_clip_key: StringName = &"slam"
@export var clip_blend: float = 0.14
@export var clip_speed: float = 1.12
@export var duration: float = 0.62
@export var invuln_dur: float = 0.0
@export var track_target_until_u: float = 0.40
@export var lunge_until_u: float = 0.38
@export var lunge_speed: float = 8.6
@export var brake_drag: float = 8.5
@export var cancel_block_u: float = 0.80
@export var cancel_dodge_u: float = 0.82
@export var trail_start_u: float = 0.14
@export var trail_end_u: float = 0.84
@export var start_sfx_key: StringName = &"swing_heavy"
@export var start_sfx_db: float = 1.0
@export var start_sfx_pitch: float = 1.04
@export var start_dust_scale: float = 0.62
@export var ward_window: float = 0.55
@export var ward_focus_refund: float = 1.0
@export var ward_cd_refund_ratio: float = 0.50
@export var hit_events: Array[SkillHitEvent] = []
@export var status_to_apply: StatusSpec
@export var edge_color: Color = Color(1.68, 1.56, 1.12, 1.0)
@export var body_color: Color = Color(0.38, 0.34, 0.22, 1.0)
@export var spark_color: Color = Color(3.2, 2.35, 1.15, 1.0)
