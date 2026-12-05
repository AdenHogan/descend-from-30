extends Node

# Headless test for the rebind/settings system (four slots per action; docs/CONTROLS.md).
# Run:  godot --headless res://tests/settings_test.tscn

const Scheme := preload("res://scripts/input_scheme.gd")

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== settings / rebind test ===")
	SettingsManager.reset_defaults()
	_test_attack_action()
	_test_rebind_key()
	_test_rebind_mouse()
	_test_reset()
	_test_labels()
	_test_pause_settings_lifecycle()
	await _test_reduce_flashing()
	SettingsManager.reduce_flashing = false
	SettingsManager.reset_defaults()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _test_attack_action() -> void:
	print("[attack action]")
	check(InputMap.has_action("attack"), "attack action exists")
	var evs = InputMap.action_get_events("attack")
	var has_mouse := false
	var has_key := false
	var has_pad := false
	for e in evs:
		has_mouse = has_mouse or e is InputEventMouseButton
		has_key = has_key or e is InputEventKey
		has_pad = has_pad or e is InputEventJoypadButton or e is InputEventJoypadMotion
	check(has_mouse and has_key and has_pad, "attack defaults to the mouse button, Space AND the pad (X / RT)")


func _test_rebind_key() -> void:
	print("[rebind key]")
	var ev = InputEventKey.new()
	ev.physical_keycode = KEY_Z
	SettingsManager.rebind("push", ev)
	var keys := 0
	for e in InputMap.action_get_events("push"):
		if e is InputEventKey:
			keys += 1
	check(keys == 1, "push now has exactly one keyboard binding")
	check(SettingsManager.binding_label("push") == "Z", "label reads Z (%s)" % SettingsManager.binding_label("push"))
	check(SettingsManager.slot_spec("push", 2) == "j:1", "…and its pad button (B) is untouched")


func _test_rebind_mouse() -> void:
	print("[rebind mouse]")
	var ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_XBUTTON2
	SettingsManager.rebind("attack", ev)
	check(SettingsManager.binding_label("attack") == "Mouse 5", "attack bound to mouse side button (%s)" % SettingsManager.binding_label("attack"))
	# Persistence round-trip.
	SettingsManager._save()
	SettingsManager.reset_defaults_in_memory_for_test()
	check(SettingsManager.binding_label("attack") == "Left-click", "…memory reset to the default")
	SettingsManager._load()
	SettingsManager.apply()
	check(SettingsManager.binding_label("attack") == "Mouse 5", "saved mouse bind restored on load")
	check(SettingsManager.slot_spec("push", 0) == "k:Z", "…and the earlier key rebind too")


func _test_reset() -> void:
	print("[reset]")
	SettingsManager.reset_defaults()
	check(SettingsManager.binding_label("push") != "Z", "reset restores default push bind")
	check(InputMap.has_action("attack"), "attack survives reset")
	check(not FileAccess.file_exists(SettingsManager._save_path()), "reset removes the saved file")


func _test_labels() -> void:
	print("[labels]")
	check(SettingsManager.REMAPPABLE.size() >= 20, "a full set of actions is remappable (%d)" % SettingsManager.REMAPPABLE.size())
	var keyev = InputEventKey.new()
	keyev.physical_keycode = KEY_R
	check(SettingsManager.event_label(keyev) == "R", "key label works")


## Round 50u: the "reduce flashing lights" option (read by the Seam and its slash): off by default, saved, restored on load, a garbage value loads as off, and putting the BINDINGS back never turns it off.
func _test_reduce_flashing() -> void:
	print("[reduce flashing]")
	SettingsManager.reduce_flashing = false
	SettingsManager.reset_defaults()
	check(SettingsManager.reduce_flashing == false, "it is off by default")
	SettingsManager.set_reduce_flashing(true)
	var cfg := ConfigFile.new()
	check(cfg.load(SettingsManager._save_path()) == OK and cfg.get_value("options", "reduce_flashing", false) == true, "turning it on writes it to the settings file")
	SettingsManager.reduce_flashing = false
	SettingsManager._load()
	check(SettingsManager.reduce_flashing == true, "…and a reload restores it")
	SettingsManager.reset_defaults()
	check(SettingsManager.reduce_flashing == true and FileAccess.file_exists(SettingsManager._save_path()), "putting the bindings back keeps it, in memory and on disk")
	SettingsManager.reduce_flashing = false
	SettingsManager._load()
	check(SettingsManager.reduce_flashing == true, "…so it is still on after a restart")
	var junk := ConfigFile.new()
	junk.set_value("meta", "version", 2)
	junk.set_value("options", "reduce_flashing", "maybe")
	junk.save(SettingsManager._save_path())
	SettingsManager.reduce_flashing = true
	SettingsManager._load()
	check(SettingsManager.reduce_flashing == false, "a garbage value in the file loads as off")
	# the menu's own check box shows and sets it
	var menu = load("res://scripts/settings_menu.gd").new()
	add_child(menu)
	check(menu.flash_check != null and menu.flash_check.button_pressed == false, "the menu has the check box, off")
	menu.flash_check.toggled.emit(true)
	check(SettingsManager.reduce_flashing == true, "ticking it in the menu turns the option on")
	SettingsManager.reduce_flashing = false
	menu._refresh_labels()
	check(menu.flash_check.button_pressed == false, "…and the menu follows the option when it changes elsewhere")
	menu.queue_free()
	await get_tree().process_frame
	SettingsManager.reduce_flashing = false
	SettingsManager.reset_defaults()
	check(not FileAccess.file_exists(SettingsManager._save_path()), "switched off, a reset leaves no file behind")


func _test_pause_settings_lifecycle() -> void:
	print("[pause/settings lifecycle]")
	var pm = get_node_or_null("/root/PauseMenu")
	check(pm != null and pm.settings_menu != null, "pause menu owns the settings menu")
	if pm == null:
		return
	# Open pause, then settings; Esc from settings must return to the pause
	# menu (settings hidden) WITHOUT resuming — not leave settings floating.
	pm.toggle(true)
	pm.settings_menu.open()
	check(pm.settings_menu.visible, "settings menu opens")
	pm.handle_cancel()
	check(not pm.settings_menu.visible, "Esc from settings closes it")
	check(pm.visible, "...and stays on the pause menu (not resumed)")
	# Esc again resumes and force-closes settings for good measure.
	pm.handle_cancel()
	check(not pm.visible, "Esc from pause menu resumes")
	pm.toggle(true)
	pm.settings_menu.open()
	pm.toggle(false)
	check(not pm.settings_menu.visible, "resume also hides a stray settings menu")
	get_tree().paused = false
