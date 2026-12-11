class_name InputRegistry
extends RefCounted

## Registers semantic gameplay InputMap actions using layout-independent physical_keycode and device=-1 gamepad events.
## On standard Xbox-style controllers, holding LT shifts X / Y / A / RB into skill_1 / skill_2 / skill_3 / skill_ult.

const CHORD_PAD_ACTIONS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_ult"]
const KEYBOARD_ONLY_ACTIONS: Array[StringName] = [&"restart_duel", &"toggle_mute", &"menu_loadout"]

static func ensure_actions() -> void:
	_bind(&"move_left", [_key(KEY_A)], [_axis(JOY_AXIS_LEFT_X, -1.0)], 0.2)
	_bind(&"move_right", [_key(KEY_D)], [_axis(JOY_AXIS_LEFT_X, 1.0)], 0.2)
	_bind(&"move_up", [_key(KEY_W)], [_axis(JOY_AXIS_LEFT_Y, -1.0)], 0.2)
	_bind(&"move_down", [_key(KEY_S)], [_axis(JOY_AXIS_LEFT_Y, 1.0)], 0.2)
	_bind(&"attack_light", [_key(KEY_J), _mouse(MOUSE_BUTTON_LEFT)], [_pad(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind(&"attack_heavy", [_key(KEY_E), _mouse(MOUSE_BUTTON_XBUTTON1)], [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.45)
	_bind(&"block", [_key(KEY_K), _mouse(MOUSE_BUTTON_RIGHT)], [_pad(JOY_BUTTON_LEFT_SHOULDER)])
	_bind(&"dodge", [_key(KEY_SPACE)], [_pad(JOY_BUTTON_B)])
	_bind(&"vault", [_key(KEY_F), _key(KEY_ALT)], [_pad(JOY_BUTTON_A)])
	_bind(&"lock_toggle", [_key(KEY_TAB)], [_pad(JOY_BUTTON_RIGHT_STICK)])
	_bind(&"sprint", [_key(KEY_SHIFT)], [_pad(JOY_BUTTON_LEFT_STICK)])
	_bind(&"weapon_slot_1", [_key(KEY_1)], [_pad(JOY_BUTTON_DPAD_LEFT)])
	_bind(&"weapon_slot_2", [_key(KEY_2)], [_pad(JOY_BUTTON_DPAD_RIGHT)])
	_bind(&"weapon_cycle", [_key(KEY_QUOTELEFT)], [_pad(JOY_BUTTON_Y)])
	_bind(&"item_use", [_key(KEY_Q)], [_pad(JOY_BUTTON_X), _pad(JOY_BUTTON_DPAD_UP)])
	_bind(&"item_cycle", [_key(KEY_3), _key(KEY_G)], [_pad(JOY_BUTTON_DPAD_DOWN)])
	_bind(&"skill_modifier", [_key(KEY_CTRL)], [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.45)
	_bind(&"skill_1", [_key(KEY_Z)], [])
	_bind(&"skill_2", [_key(KEY_X)], [])
	_bind(&"skill_3", [_key(KEY_C)], [])
	_bind(&"skill_ult", [_key(KEY_V), _mouse(MOUSE_BUTTON_XBUTTON2)], [])
	_bind(&"menu_loadout", [_key(KEY_I), _key(KEY_B)], [])
	_bind(&"toggle_pause", [_key(KEY_ESCAPE)], [_pad(JOY_BUTTON_START)])
	_bind(&"toggle_hud", [_key(KEY_H)], [_pad(JOY_BUTTON_BACK)])
	_bind(&"restart_duel", [_key(KEY_R)], [])
	_bind(&"toggle_mute", [_key(KEY_M)], [])

static func get_prompt_label(action: StringName, is_gamepad: bool) -> String:
	if is_gamepad:
		match action:
			&"weapon_slot_1": return "←"
			&"weapon_slot_2": return "→"
			&"weapon_cycle": return "Y"
			&"item_use": return "X"
			&"item_cycle": return "↓"
			&"skill_1": return "LT+X"
			&"skill_2": return "LT+Y"
			&"skill_3": return "LT+A"
			&"skill_ult": return "LT+RB"
			&"menu_loadout": return "菜单"
			_: return ""
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var ke := ev as InputEventKey
				var use_phys := ke.physical_keycode != KEY_NONE
				var kc: Key = ke.physical_keycode if use_phys else ke.keycode
				if use_phys and DisplayServer.get_name() != "headless":
					kc = DisplayServer.keyboard_get_label_from_physical(ke.physical_keycode)
				return OS.get_keycode_string(kc)
	return ""

static func _bind(action: StringName, kb_events: Array[InputEvent], pad_events: Array[InputEvent], deadzone: float = 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	else:
		InputMap.action_set_deadzone(action, deadzone)
		if not InputMap.action_get_events(action).is_empty():
			return
	for e in kb_events:
		InputMap.action_add_event(action, e)
	for e in pad_events:
		InputMap.action_add_event(action, e)

static func _key(phys: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = KEY_NONE
	k.physical_keycode = phys
	return k

static func _mouse(btn: MouseButton) -> InputEventMouseButton:
	var m := InputEventMouseButton.new()
	m.button_index = btn
	return m

static func _pad(btn: JoyButton) -> InputEventJoypadButton:
	var b := InputEventJoypadButton.new()
	b.button_index = btn
	b.device = -1
	return b

static func _axis(ax: JoyAxis, dir: float) -> InputEventJoypadMotion:
	var m := InputEventJoypadMotion.new()
	m.axis = ax
	m.axis_value = signf(dir)
	m.device = -1
	return m
