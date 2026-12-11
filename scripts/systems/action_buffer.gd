class_name ActionBuffer
extends RefCounted

## Game-time discrete press buffer with deterministic priority resolution.
## Driven strictly by simulation dt so buffered presses freeze during pause and hit-stop.

const DEFAULT_WINDOW := 0.16
const PRIORITY: Array[StringName] = [
	&"block",
	&"dodge",
	&"execute",
	&"skill_ult",
	&"skill_3",
	&"skill_1",
	&"skill_2",
	&"item_use",
	&"attack_heavy",
	&"attack_light",
]

var window: float = DEFAULT_WINDOW
var _pressed_at: Dictionary = {}

func _init(p_window: float = DEFAULT_WINDOW) -> void:
	window = maxf(0.02, p_window)

func press(action: StringName, now: float) -> void:
	_pressed_at[action] = now

func has_pending(action: StringName, now: float) -> bool:
	if not _pressed_at.has(action):
		return false
	if now - float(_pressed_at[action]) > window:
		_pressed_at.erase(action)
		return false
	return true

func consume(action: StringName, now: float) -> bool:
	if not has_pending(action, now):
		return false
	_pressed_at.erase(action)
	return true

func consume_highest(allowed: Array[StringName], now: float) -> StringName:
	for act in PRIORITY:
		if act in allowed and consume(act, now):
			return act
	return &""

func clear() -> void:
	_pressed_at.clear()
