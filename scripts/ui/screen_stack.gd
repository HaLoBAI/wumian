class_name ScreenStack
extends RefCounted

## Stack-managed UI overlay controller with Godot 4.7 recursive modal focus/mouse trapping and focus restoration.

var _entries: Array[Dictionary] = [] # {control: Control, prev_focus: Control}

func is_empty() -> bool:
	return _entries.is_empty()

func size() -> int:
	return _entries.size()

func top() -> Control:
	return (_entries[_entries.size() - 1]["control"] as Control) if not _entries.is_empty() else null

func push(screen: Control, initial_focus: Control = null) -> void:
	if screen == null:
		return
	var vp := screen.get_viewport()
	var prev_focus: Control = vp.gui_get_focus_owner() if vp != null else null
	if not _entries.is_empty():
		var under := _entries[_entries.size() - 1]["control"] as Control
		if is_instance_valid(under):
			_set_interactive(under, false)
			under.visible = false
	_entries.append({"control": screen, "prev_focus": prev_focus})
	_set_interactive(screen, true)
	screen.visible = true
	if initial_focus != null and is_instance_valid(initial_focus) and initial_focus.focus_mode != Control.FOCUS_NONE:
		initial_focus.grab_focus()
		if not initial_focus.has_focus():
			initial_focus.grab_focus.call_deferred()

func pop(fallback_focus: Control = null) -> Control:
	if _entries.is_empty():
		return null
	var entry: Dictionary = _entries.pop_back()
	var popped := entry["control"] as Control
	if is_instance_valid(popped):
		_set_interactive(popped, false)
		popped.visible = false
	var restored: Control = entry["prev_focus"] as Control
	if not _entries.is_empty():
		var under := _entries[_entries.size() - 1]["control"] as Control
		if is_instance_valid(under):
			_set_interactive(under, true)
			under.visible = true
	if restored != null and is_instance_valid(restored) and restored.is_visible_in_tree() and restored.focus_mode != Control.FOCUS_NONE:
		restored.grab_focus()
	elif fallback_focus != null and is_instance_valid(fallback_focus) and fallback_focus.is_visible_in_tree():
		fallback_focus.grab_focus()
	return popped

func clear() -> void:
	while not _entries.is_empty():
		var entry: Dictionary = _entries.pop_back()
		var c := entry["control"] as Control
		if is_instance_valid(c):
			_set_interactive(c, false)
			c.visible = false

static func _set_interactive(ctrl: Control, enabled: bool) -> void:
	ctrl.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
	ctrl.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED
