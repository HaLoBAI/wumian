extends SceneTree

## Headless verification (input-systems): every semantic action registered by InputRegistry carries keyboard/mouse
## bindings, gamepad coverage (direct or documented LT-chord), layout-independent physical_keycode, device=-1 on pad,
## and zero exact conflicts between distinct gameplay actions.

func _initialize() -> void:
	InputRegistry.ensure_actions()
	var problems := PackedStringArray()
	var actions := InputMap.get_actions().filter(func(a: StringName) -> bool: return not String(a).begins_with("ui_"))
	for i in actions.size():
		var action: StringName = actions[i]
		var events := InputMap.action_get_events(action)
		if not events.any(func(e: InputEvent) -> bool: return e is InputEventKey or e is InputEventMouseButton):
			problems.append("%s: missing keyboard/mouse binding" % action)
		var needs_direct_pad := not (action in InputRegistry.KEYBOARD_ONLY_ACTIONS) and not (action in InputRegistry.CHORD_PAD_ACTIONS)
		if needs_direct_pad and not events.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion):
			problems.append("%s: missing gamepad binding" % action)
		for e in events:
			if e is InputEventKey:
				var ke := e as InputEventKey
				if ke.physical_keycode == KEY_NONE:
					problems.append("%s: key binding missing physical_keycode" % action)
			elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
				if e.device != -1:
					problems.append("%s: gamepad binding locked to device %d (expected -1)" % [action, e.device])
		for other in actions.slice(i + 1):
			for e in events:
				for o in InputMap.action_get_events(other):
					if e.is_match(o, true):
						problems.append("%s and %s share %s" % [action, other, e.as_text()])
	for p in problems:
		printerr("BINDING: ", p)
	print("AUDIT_BINDINGS: checked %d actions, %d problems" % [actions.size(), problems.size()])
	quit(1 if not problems.is_empty() else 0)
