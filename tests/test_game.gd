extends SceneTree
## Logiktests ohne Fenster:
##   godot --headless --path . -s tests/test_game.gd

const PLAY := 2
const EVENT := 3
const WIN := 4

var main: Node
var failures := 0


func _initialize() -> void:
	seed(1234)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_test_maps()
	_test_level1_door_and_exit()
	_test_gate_and_stairs()
	_test_caught_by_mama()
	_test_hunger()
	_test_windelkoenig()
	_test_goal()
	print("FERTIG: %d Fehler" % failures)
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok    ", what)
	else:
		failures += 1
		print("  FEHLER ", what)


func start(level: int) -> void:
	main.start_game(level)
	main.state = PLAY
	main.enemies.clear()


func press(keys: String) -> void:
	for ch in keys:
		match ch:
			"U":
				main.luna_act(Vector2i.UP)
			"D":
				main.luna_act(Vector2i.DOWN)
			"L":
				main.luna_act(Vector2i.LEFT)
			"R":
				main.luna_act(Vector2i.RIGHT)
			".":
				main.luna_wait()


func _test_maps() -> void:
	print("Karten")
	for i in 4:
		main.load_level(i)
		var ok: bool = main.grid.size() == 12
		for row in main.grid:
			ok = ok and row.size() == 20
		check(ok, "Level %d hat 20 x 12 Felder" % (i + 1))
		var goals := 0
		for row in main.grid:
			for ch in row:
				if ch == "X" or ch == "Z":
					goals += 1
		check(goals >= 1, "Level %d hat einen Ausgang" % (i + 1))


func _test_level1_door_and_exit() -> void:
	print("Level 1: Hocker, Tuer, Ausgang")
	start(0)
	press("DDD")
	check(main.luna == Vector2i(3, 5), "Luna steht links vom Hocker")
	check(main.stats["flaschen"] == 1, "Fläschchen unterwegs getrunken")
	press("RRR")
	check(main.stools[0].pos == Vector2i(7, 5), "Hocker bis vor die Tür geschoben")
	press("R")
	check(main.tile(Vector2i(8, 5)) == "d", "Tür ist offen")
	check(main.stools.is_empty() and main.fallen.has(Vector2i(7, 5)), "Hocker ist umgekippt")
	press("RR")
	check(main.luna == Vector2i(8, 5), "Luna krabbelt durch die Tür")
	press("RRRRRRRRRRDDR")
	check(main.state == EVENT and main.event_action == "next", "Ausgang erreicht, nächstes Level folgt")
	main._finish_event()
	check(main.level_index == 1, "Level 2 geladen")


func _test_gate_and_stairs() -> void:
	print("Level 3: Treppengitter und Treppe")
	start(2)
	main.luna = Vector2i(10, 4)
	press("DD")
	check(main.tile(Vector2i(10, 5)) == "G", "Gitter nach zwei Mal Rütteln noch zu")
	press("D")
	check(main.tile(Vector2i(10, 5)) == "g" and main.tile(Vector2i(9, 5)) == "g", "Gitter nach drei Mal offen (beide Felder)")
	press("D")
	var before: int = main.hunger
	press("D")
	check(main.luna == Vector2i(10, 6), "Luna ist auf der ersten Stufe")
	check(before - main.hunger == 2, "Stufe kostet doppelt Hunger")


func _test_caught_by_mama() -> void:
	print("Level 2: Mama sieht Luna")
	start(1)
	var cone: Array = main.cone_of(main.parents[0])
	check(cone.has(Vector2i(17, 7)), "Mama sieht geradeaus 4 Felder weit")
	check(not cone.has(Vector2i(12, 7)), "Mama sieht nicht nach hinten")
	main.luna = Vector2i(17, 7)
	press(".")
	check(main.state == EVENT and main.event_action == "restart", "Luna wird erwischt")
	check(main.stats["erwischt"] == 1, "Erwischt wird gezählt")
	main._finish_event()
	check(main.state == PLAY and main.luna == Vector2i(1, 8), "Level startet neu")
	start(1)
	main.luna = Vector2i(1, 8)
	press(".")
	check(main.state == PLAY, "Weit weg sieht Mama Luna nicht")


func _test_hunger() -> void:
	print("Hunger")
	start(0)
	main.hunger = 1
	press(".")
	check(main.hearts == 2, "Leerer Bauch kostet ein Herz")
	press("..")
	check(main.hearts == 2, "Danach zwei Runden Pause")
	press(".")
	check(main.hearts == 1, "Dann wieder ein Herz weg")
	press("...")
	check(main.state == EVENT and main.event_action == "restart", "Ohne Herzen schläft Luna ein")


func _test_windelkoenig() -> void:
	print("Level 4: Windelkönig")
	start(3)
	main.load_level(3)
	var koenig: Dictionary = {}
	for e in main.enemies:
		if e.kind == "koenig":
			koenig = e
	main.enemies = [koenig]
	main.luna = Vector2i(13, 7)
	main.hearts = 5
	press("RRR")
	check(main.enemies.is_empty(), "Windelkönig nach drei Treffern weg")
	check(main.stats["windeln"] == 1, "Weggestrampelte Windel gezählt")
	start(3)
	main.load_level(3)
	for e in main.enemies:
		if e.kind == "koenig":
			koenig = e
	main.enemies = [koenig]
	main.has_rattle = true
	main.luna = Vector2i(13, 7)
	press("RR")
	check(main.enemies.is_empty(), "Mit Rassel reichen zwei Treffer")


func _test_goal() -> void:
	print("Ziel")
	start(3)
	main.luna = Vector2i(13, 3)
	press("D")
	check(main.state == EVENT and main.event_action == "win", "Kuschelplatz erreicht")
	main._finish_event()
	check(main.state == WIN, "Schlussbild")
