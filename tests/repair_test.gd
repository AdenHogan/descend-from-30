extends Node

# Headless test for broken-item persistence + toolbox repair (item 12).
# Run:  godot --headless res://tests/repair_test.tscn

var failures: int = 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)


func _ready() -> void:
	print("=== broken-item / repair test ===")
	_test_broken_flags()
	_test_repair_full()
	_test_damaged_gun_repairable()
	_test_toolbox_priority()
	print("=== %s (%d failures) ===" % ["FAILED" if failures > 0 else "ALL PASSED", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _make(id: String) -> ItemInstance:
	var inst = ItemInstance.new()
	inst.setup(id)
	return inst


func _test_broken_flags() -> void:
	print("[broken flags]")
	var bat = _make("014")  # Baseball Bat, 14 uses
	check(not bat.is_repairable(), "fresh weapon is not repairable")
	for i in range(14):
		bat.use()
	check(bat.is_depleted, "weapon depletes after its uses")
	check(bat.is_repairable(), "a broken durability weapon is repairable")


func _test_repair_full() -> void:
	print("[repair]")
	var bat = _make("014")
	for i in range(14):
		bat.use()
	bat.repair_full()
	check(not bat.is_depleted, "repair un-breaks the weapon")
	check(bat.current_durability == 14, "repair refills durability to max")
	check(not bat.is_repairable(), "repaired weapon no longer needs repair")


func _test_damaged_gun_repairable() -> void:
	print("[damaged gun]")
	var gun = _make("004")
	gun.is_damaged = true
	check(gun.is_repairable(), "damaged gun is repairable")
	check(gun.get_mag_cap() == 10, "damaged gun mag cap is 10")
	gun.repair_full()
	check(not gun.is_damaged, "repair clears damage")
	check(gun.get_mag_cap() == 18, "repaired gun mag cap back to 18")


func _test_toolbox_priority() -> void:
	print("[a Toolbox in the hand mends nothing: it is for the workbench (round 87)]")
	WorldState.new_game()
	var bat = _make("014")
	while not bat.is_depleted:
		bat.use()
	WorldState.inventory = [bat, _make("019")]
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.use_item(1)
	check(bat.is_depleted and WorldState.toolbox_uses() == 2, "used from the pack it mends nothing and loses nothing")
	check(HUD.feedback_label.text.contains("workbench"), "...and says where to take it (%s)" % HUD.feedback_label.text)
	p.queue_free()
	WorldState.inventory.clear()
