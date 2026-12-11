class_name ItemData
extends Resource

## Pure-data quick-belt consumable definition. Per-duel charges and cooldowns live inside InventoryComponent.

enum UseAnim { DRINK_GOURD, CRUSH_PILL, COAT_BLADE, RAISE_TALISMAN }

@export var id: StringName = &""
@export var display_name: String = ""
@export var short_glyph: String = "药"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var accent_color: Color = Color(0.55, 0.88, 0.76, 1.0)
@export var max_charges: int = 2
@export var refill_on_reset: bool = true
@export var cooldown: float = 1.2
@export var use_anim: UseAnim = UseAnim.CRUSH_PILL
@export var anim_dur: float = 0.52
@export var apply_time: float = 0.24
@export var cancel_frac: float = 0.58
@export var move_speed: float = 1.85
@export var heal_ratio: float = 0.0
@export var heal_flat: float = 0.0
@export var stamina_restore: float = 0.0
@export var focus_gain: float = 0.0
@export var status_to_apply: StatusSpec
@export var sfx_key: StringName = &"gourd"
@export var spark_color: Color = Color(1.4, 2.35, 1.65, 1.0)
