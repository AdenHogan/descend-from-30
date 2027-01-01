extends Node
# ONE SCREEN AT A TIME (round 87): the pause menu, its save-and-quit choice and the settings are three screens, never two at once.

var _fails := 0

func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main: Control = PauseMenu.get_node("Control/PanelContainer")
	var quit_choice: Control = PauseMenu.save_quit_submenu
	PauseMenu.toggle(true)
	await get_tree().process_frame
	check(main.is_visible_in_tree() and not quit_choice.is_visible_in_tree(), "paused: the pause menu, alone")
	PauseMenu.settings_menu.open()
	await get_tree().process_frame
	check(PauseMenu.settings_menu.visible and not main.is_visible_in_tree(), "the settings are up and the pause menu is not behind them")
	var solid := false
	for c in PauseMenu.settings_menu.get_children():
		solid = solid or (c is ColorRect and c.color.a >= 1.0)
	check(solid, "nothing of the game shows through the settings")
	PauseMenu.settings_menu.close()
	await get_tree().process_frame
	check(main.is_visible_in_tree(), "back from the settings: the pause menu again")
	PauseMenu.get_node("Control/PanelContainer/VBoxContainer/Save and Quit").pressed.emit()
	await get_tree().process_frame
	check(quit_choice.is_visible_in_tree() and not main.is_visible_in_tree(), "save and quit: its choice, alone")
	PauseMenu.get_node("Control/SaveQuitSubmenu/VBoxContainer/Cancel").pressed.emit()
	await get_tree().process_frame
	check(main.is_visible_in_tree() and not quit_choice.is_visible_in_tree(), "cancelled: the pause menu again")
	PauseMenu.toggle(false)
	print("=== ALL PASSED ===" if _fails == 0 else "=== FAILED (%d failures) ===" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
