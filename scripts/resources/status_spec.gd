class_name StatusSpec
extends Resource

## Immutable template describing a timed combat buff/status applied by items or skills.
## Never mutate a loaded .tres template in place; StatusEffectComponent stores live timers separately.

@export var id: StringName = &""
@export var display_name: String = ""
@export var glyph: String = "气"
@export var duration: float = 10.0
@export var dmg_mult: float = 1.0
@export var posture_mult: float = 1.0
@export var stamina_regen_mult: float = 1.0
@export var guard_stamina_mult: float = 1.0
@export var damage_taken_mult: float = 1.0
@export var poise_hyperarmor: bool = false
@export var accent_color: Color = Color(0.88, 0.72, 0.38, 1.0)
@export var weapon_tint_core: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var weapon_tint_edge: Color = Color(0.0, 0.0, 0.0, 0.0)
