extends Node2D
## Lunas grosses Abenteuer
##
## Kleines Rundenspiel im Roguelike-Stil: Luna krabbelt nachts durchs Haus,
## vorbei an Tueren, Windeln, Treppen und Mama und Papa, bis sie auf dem
## Spielteppich zum Kuscheln ankommt.
##
## Ablauf einer Runde: Luna handelt (krabbeln, schieben, strampeln, warten),
## dann wird der Bauch leerer, dann ziehen die Windeln, dann Mama und Papa.

const LevelData := preload("res://scripts/levels.gd")
const Art := preload("res://scripts/art.gd")

const TILE := 48
const COLS := 20
const ROWS := 12
const HUD_H := 64
const VIEW_W := 960
const VIEW_H := 640

const MAX_HUNGER := 50
const START_HEARTS := 3
const MAX_HEARTS := 5
const VIEW_RANGE := 4
const CHASE_RANGE := 6
const STARVE_EVERY := 3
const GATE_RATTLES := 3

const FLOOR_TILES := [".", "~", "_", "d", "T", "X", "Z", "g"]
const OPAQUE_TILES := ["#", "D", "b", "o", "E"]
const PARENT_TILES := [".", "~", "_", "d", "g"]
const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

const WALL_FACE := [Color("e7b9c9"), Color("b5cba8"), Color("cdb892"), Color("efcf96")]
const PUZZLE := [Color("ffb3ba"), Color("ffdfba"), Color("fff3a8"), Color("baffc9"), Color("bae1ff")]

enum State { TITLE, INTRO, PLAY, EVENT, WIN }

var state: State = State.TITLE
var level_index := 0
var level: Dictionary = {}
var grid: Array = []

var luna := Vector2i.ZERO
var luna_draw := Vector2.ZERO
var luna_face_left := false
var luna_crawl := 0.0
var luna_flash := 0.0
var luna_bump := Vector2.ZERO
var hearts := START_HEARTS
var hunger := MAX_HUNGER
var has_rattle := false
var rattle_at_start := false
var starving := 0

var gate_rattles := 0
var gate_shake := 0.0
var enemies: Array = []
var parents: Array = []
var sitters: Array = []
var stools: Array = []
var fallen: Dictionary = {}
var items: Dictionary = {}
var said: Dictionary = {}

var bubbles: Array = []
var particles: Array = []
var messages: Array = []
var stats: Dictionary = {}

var time := 0.0
var input_cooldown := 0.0
var event_timer := 0.0
var event_age := 0.0
var event_text := ""
var event_action := ""
var win_time := 0.0
var heart_spawn := 0.0

var font: Font
var font_bold: Font

# Touch-Bedienung (Tablet, Handy)
var touch_mode := false
var hold_active := false
var hold_timer := 0.0

# Entwicklerhilfe: Screenshot ueber die Kommandozeile (siehe README)
var shot_path := ""
var shot_frames := 0
var shot_wait := 30


func _ready() -> void:
	randomize()
	touch_mode = DisplayServer.is_touchscreen_available()
	font = _make_font(500)
	font_bold = _make_font(800)
	_reset_stats()
	_read_cmdline()


func _make_font(weight: int) -> Font:
	if OS.has_feature("web"):
		# Im Browser gibt es keine Systemschriften: eingebaute Schrift nehmen und fett machen.
		var v := FontVariation.new()
		v.base_font = ThemeDB.fallback_font
		v.variation_embolden = 0.9 if weight >= 700 else 0.15
		return v
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Nunito", "Quicksand", "Comfortaa", "Ubuntu", "Noto Sans", "Segoe UI", "DejaVu Sans", "sans-serif"])
	f.font_weight = weight
	return f


func _reset_stats() -> void:
	stats = {"zuege": 0, "windeln": 0, "flaschen": 0, "erwischt": 0, "eingeschlafen": 0}


# --- Level laden ---------------------------------------------------------------

func start_game(from_level: int = 0) -> void:
	_reset_stats()
	rattle_at_start = false
	load_level(from_level)
	state = State.INTRO


func load_level(i: int) -> void:
	level_index = i
	level = LevelData.LEVELS[i]
	grid = []
	enemies = []
	parents = []
	sitters = []
	stools = []
	fallen = {}
	items = {}
	said = {}
	bubbles = []
	particles = []
	messages = []
	hearts = START_HEARTS
	hunger = MAX_HUNGER
	starving = 0
	gate_rattles = 0
	gate_shake = 0.0
	has_rattle = rattle_at_start
	var rows: Array = level["map"]
	var dirs: Dictionary = level.get("dirs", {})
	var raw: Array = []
	for y in ROWS:
		var line: String = rows[y]
		var row: Array = []
		for x in COLS:
			row.append(line[x])
		raw.append(row)
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			var c := Vector2i(x, y)
			var ch: String = raw[y][x]
			var under := _floor_under(raw, c)
			match ch:
				"L":
					luna = c
					ch = under
				"w", "W", "K":
					enemies.append(_make_enemy(ch, c))
					ch = under
				"M", "P":
					var dir: Vector2i = dirs.get(ch, Vector2i.RIGHT)
					parents.append({"who": "Mama" if ch == "M" else "Papa", "pos": c, "dir": dir, "draw": cell_center(c)})
					ch = under
				"H":
					stools.append({"pos": c, "draw": cell_center(c)})
					ch = under
				"F", "S", "R":
					items[c] = ch
					ch = under
				"1", "2":
					sitters.append({"who": "Mama" if ch == "1" else "Papa", "pos": c})
			row.append(ch)
		grid.append(row)
	luna_draw = cell_center(luna)
	luna_face_left = false
	luna_flash = 0.0
	luna_crawl = 0.0
	luna_bump = Vector2.ZERO
	tell("Los geht's, Luna!")


## Boden unter Figuren und Gegenstaenden: der haeufigste Boden ringsum.
func _floor_under(raw: Array, c: Vector2i) -> String:
	var count := {".": 0, "~": 0, "_": 0}
	for o in DIRS:
		var n: Vector2i = c + o
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		var ch: String = raw[n.y][n.x]
		if count.has(ch):
			count[ch] += 1
	var best := "."
	for k in ["~", "_"]:
		if count[k] > count[best]:
			best = k
	return best


func _make_enemy(ch: String, c: Vector2i) -> Dictionary:
	var kind := "windel"
	var hp := 1
	var slow := false
	if ch == "W":
		kind = "stinke"
		hp = 2
	elif ch == "K":
		kind = "koenig"
		hp = 3
		slow = true
	return {
		"kind": kind, "pos": c, "draw": cell_center(c), "hp": hp, "max_hp": hp,
		"slow": slow, "skip": false, "flash": 0.0, "phase": randf() * TAU, "face_left": true,
	}


# --- Hilfsfunktionen fuer das Raster --------------------------------------------

func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * TILE, HUD_H + c.y * TILE, TILE, TILE)


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * TILE + TILE * 0.5, HUD_H + c.y * TILE + TILE * 0.5)


func tile(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
		return "#"
	return grid[c.y][c.x]


func set_tile(c: Vector2i, ch: String) -> void:
	grid[c.y][c.x] = ch


func is_floor(ch: String) -> bool:
	return FLOOR_TILES.has(ch)


func is_opaque(ch: String) -> bool:
	return OPAQUE_TILES.has(ch)


func enemy_at(c: Vector2i) -> int:
	for i in enemies.size():
		if enemies[i].pos == c:
			return i
	return -1


func parent_at(c: Vector2i) -> int:
	for i in parents.size():
		if parents[i].pos == c:
			return i
	return -1


func stool_at(c: Vector2i) -> int:
	for i in stools.size():
		if stools[i].pos == c:
			return i
	return -1


func _random_dir() -> Vector2i:
	return DIRS[randi() % DIRS.size()]


# --- Eingabe ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if shot_path != "":
		return
	if event is InputEventScreenTouch:
		# Beruehrungen kommen zusaetzlich als Mausklick an, hier nur die Anzeige umstellen.
		touch_mode = true
		return
	if event is InputEventKey and event.pressed:
		_on_key(event as InputEventKey)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var local := make_input_local(event) as InputEventMouseButton
			_on_click(local.position)
		else:
			hold_active = false


func _on_key(k: InputEventKey) -> void:
	var code := k.keycode
	var confirm := code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE
	match state:
		State.TITLE:
			if k.echo:
				return
			if confirm:
				start_game(0)
			elif code >= KEY_1 and code <= KEY_4:
				start_game(code - KEY_1)
		State.INTRO:
			if confirm and not k.echo:
				state = State.PLAY
			elif code == KEY_ESCAPE:
				state = State.TITLE
		State.EVENT:
			if confirm and not k.echo and event_age > 0.7:
				_finish_event()
		State.WIN:
			if confirm and not k.echo and win_time > 2.5:
				state = State.TITLE
		State.PLAY:
			if k.echo and input_cooldown > 0.0:
				return
			var dir := _dir_for_key(code)
			if dir != Vector2i.ZERO:
				input_cooldown = 0.12
				luna_act(dir)
			elif code == KEY_SPACE or code == KEY_PERIOD or code == KEY_KP_5:
				input_cooldown = 0.12
				luna_wait()
			elif code == KEY_R and not k.echo:
				load_level(level_index)
				tell("Level neu gestartet.")
			elif code == KEY_ESCAPE:
				state = State.TITLE


func _dir_for_key(code: Key) -> Vector2i:
	match code:
		KEY_UP, KEY_W, KEY_KP_8:
			return Vector2i.UP
		KEY_DOWN, KEY_S, KEY_KP_2:
			return Vector2i.DOWN
		KEY_LEFT, KEY_A, KEY_KP_4:
			return Vector2i.LEFT
		KEY_RIGHT, KEY_D, KEY_KP_6:
			return Vector2i.RIGHT
	return Vector2i.ZERO


## Maus oder Finger: Klick neben Luna krabbelt in diese Richtung, Klick auf Luna wartet.
## Bleibt der Finger liegen, krabbelt Luna weiter, bis sie unter dem Finger ist.
func _on_click(p: Vector2) -> void:
	match state:
		State.TITLE:
			start_game(0)
		State.INTRO:
			state = State.PLAY
		State.EVENT:
			if event_age > 0.7:
				_finish_event()
		State.WIN:
			if win_time > 2.5:
				state = State.TITLE
		State.PLAY:
			if touch_mode and _btn_restart().has_point(p):
				load_level(level_index)
				tell("Level neu gestartet.")
				return
			if touch_mode and _btn_menu().has_point(p):
				state = State.TITLE
				return
			if p.y < HUD_H:
				return
			var dir := _dir_toward(p)
			if dir == Vector2i.ZERO:
				luna_wait()
				return
			luna_act(dir)
			hold_active = true
			hold_timer = 0.35


func _dir_toward(p: Vector2) -> Vector2i:
	var v := p - cell_center(luna)
	if v.length() < TILE * 0.5:
		return Vector2i.ZERO
	if absf(v.x) > absf(v.y):
		return Vector2i.RIGHT if v.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if v.y > 0 else Vector2i.UP


func _btn_restart() -> Rect2:
	return Rect2(440, 14, 70, 36)


func _btn_menu() -> Rect2:
	return Rect2(518, 14, 70, 36)


## Texte fuer Tablet und Handy umschreiben, wenn mit dem Finger gespielt wird.
func _t(s: String) -> String:
	if not touch_mode:
		return s
	return s.replace("Pfeiltasten oder WASD: krabbeln", "Neben Luna tippen oder den Finger liegen lassen: krabbeln") \
		.replace("Leertaste: still warten.", "Auf Luna tippen: still warten.") \
		.replace("(Mit R fängt das Level neu an.)", "(Mit „Neu“ oben fängt das Level neu an.)")


# --- Lunas Zug -------------------------------------------------------------------

func luna_act(dir: Vector2i) -> void:
	if state != State.PLAY:
		return
	if dir.x != 0:
		luna_face_left = dir.x < 0
	var target := luna + dir
	var ei := enemy_at(target)
	if ei >= 0:
		_attack_enemy(ei, dir)
		end_turn()
		return
	var pidx := parent_at(target)
	if pidx >= 0:
		_caught(parents[pidx])
		return
	var si := stool_at(target)
	if si >= 0:
		_push_stool(si, dir)
		return
	var t := tile(target)
	if t == "D":
		_bump(dir)
		say_once("door", "Die Türklinke ist viel zu hoch ... Vielleicht hilft ein Hocker?")
		return
	if t == "G":
		_rattle_gate(target, dir)
		end_turn()
		return
	if t == "1" or t == "2":
		_bump(dir)
		say_once("sit", "Fast geschafft! Krabbel zum Herz zwischen Mama und Papa.")
		return
	if not is_floor(t):
		_bump(dir)
		return
	if _move_luna(target):
		return
	end_turn()


func luna_wait() -> void:
	if state != State.PLAY:
		return
	say_once("wait", "Luna hält ganz still ...")
	end_turn()


## Bewegt Luna. Gibt true zurueck, wenn das Level damit zu Ende ist.
func _move_luna(target: Vector2i) -> bool:
	luna = target
	luna_crawl = 1.0
	var t := tile(target)
	if t == "T":
		hunger -= 1
		say_once("stairs", "Luna krabbelt rückwärts die Stufe runter. Puh, anstrengend!")
	_pick_up(target)
	if t == "X":
		_level_done()
		return true
	if t == "Z":
		_reach_goal()
		return true
	return false


func _bump(dir: Vector2i) -> void:
	luna_bump = Vector2(dir) * 8.0


func _pick_up(c: Vector2i) -> void:
	if not items.has(c):
		return
	var it: String = items[c]
	items.erase(c)
	var p := cell_center(c)
	match it:
		"F":
			hunger = MAX_HUNGER
			stats["flaschen"] += 1
			_bubble(p, "Mmmh!", Color("c0548a"))
			tell("Luna trinkt das Fläschchen leer. Der Bauch ist wieder voll!")
		"S":
			hearts = mini(hearts + 1, MAX_HEARTS)
			_bubble(p, "Nuckel!", Color("2f8f83"))
			tell("Ein Schnuller! Luna fühlt sich gleich besser. (+1 Herz)")
		"R":
			has_rattle = true
			_bubble(p, "Rassel!", Color("d0601f"))
			tell("Luna findet ihre Rassel! Jetzt strampelt sie doppelt so stark.")
	_sparkle(p, Color("fff2b0"), 12)


func _attack_enemy(i: int, dir: Vector2i) -> void:
	var e: Dictionary = enemies[i]
	var dmg := 2 if has_rattle else 1
	e.hp -= dmg
	e.flash = 1.0
	luna_bump = Vector2(dir) * 12.0
	var p := cell_center(e.pos)
	if e.hp <= 0:
		enemies.remove_at(i)
		stats["windeln"] += 1
		_poof(p)
		match e.kind:
			"koenig":
				_bubble(p, "Plopp!", Color("7a3fa0"))
				tell("Luna strampelt den Windelkönig weg! Der Weg ist frei!")
			"stinke":
				_bubble(p, "Puh!", Color("5f7f1f"))
				tell("Weg mit der Stinkewindel!")
			_:
				_bubble(p, "Plopp!", Color("3f6fa0"))
				tell("Luna strampelt die Windel weg!")
	else:
		_bubble(p, "Hui!", Color("3f6fa0"))
		var ename := "Der Windelkönig" if e.kind == "koenig" else "Die Stinkewindel"
		tell("Luna strampelt! %s wackelt. (noch %d)" % [ename, e.hp])


func _push_stool(si: int, dir: Vector2i) -> void:
	var s: Dictionary = stools[si]
	var sp: Vector2i = s.pos
	var beyond := sp + dir
	var bt := tile(beyond)
	if bt == "D":
		set_tile(beyond, "d")
		stools.remove_at(si)
		fallen[sp] = dir
		_bump(dir)
		var p := cell_center(beyond)
		_bubble(p, "Klack!", Color("8a4f1f"))
		_sparkle(p, Color("ffe08a"), 14)
		tell("Luna klettert auf den Hocker und drückt die Klinke runter. Die Tür geht auf!")
		end_turn()
		return
	var free := is_floor(bt) and not (bt in ["T", "X", "Z"]) \
			and enemy_at(beyond) < 0 and parent_at(beyond) < 0 \
			and stool_at(beyond) < 0 and not items.has(beyond)
	if not free:
		_bump(dir)
		say_once("stuck", "Der Hocker steckt fest. (Mit R fängt das Level neu an.)")
		return
	s.pos = beyond
	say_once("push", "Luna schiebt den Hocker. Hau ruck!")
	if _move_luna(sp):
		return
	end_turn()


func _rattle_gate(c: Vector2i, dir: Vector2i) -> void:
	gate_rattles += 1
	gate_shake = 0.5
	_bump(dir)
	var p := cell_center(c)
	if gate_rattles >= GATE_RATTLES:
		var stack: Array = [c]
		while not stack.is_empty():
			var g: Vector2i = stack.pop_back()
			if tile(g) != "G":
				continue
			set_tile(g, "g")
			for o in DIRS:
				stack.append(g + o)
		_sparkle(p, Color.WHITE, 16)
		_bubble(p, "Klick!", Color("2f6f9f"))
		tell("Klick! Das Treppengitter springt auf!")
	else:
		_bubble(p, "Rüttel!", Color("2f6f9f"))
		tell("Luna rüttelt am Treppengitter! (%d/%d)" % [gate_rattles, GATE_RATTLES])
	# Mama und Papa hoeren das Ruetteln und drehen sich in Lunas Richtung.
	for par in parents:
		var pp: Vector2i = par.pos
		var pdir: Vector2i = par.dir
		if pdir.y == 0 and luna.x != pp.x:
			par.dir = Vector2i(signi(luna.x - pp.x), 0)
		elif pdir.x == 0 and luna.y != pp.y:
			par.dir = Vector2i(0, signi(luna.y - pp.y))
		_bubble(par.draw + Vector2(0, -34), "Hm? Was war das?", Color("3d4a66"))


# --- Runde beenden: Hunger, Windeln, Mama und Papa ----------------------------------

func end_turn() -> void:
	if state != State.PLAY:
		return
	stats["zuege"] += 1
	hunger -= 1
	if hunger <= 0:
		hunger = 0
		starving += 1
		if starving % STARVE_EVERY == 1:
			_bubble(cell_center(luna), "Wääh!", Color("c03a3a"))
			_hurt("Luna hat Hunger und weint! Schnell ein Fläschchen finden!")
			if state != State.PLAY:
				return
	else:
		starving = 0
		if hunger == 12:
			tell("Lunas Bauch grummelt ... Zeit für ein Fläschchen!")
	if _check_seen():
		return
	_enemies_act()
	if state != State.PLAY:
		return
	_parents_act()
	if state != State.PLAY:
		return
	_check_seen()


func _hurt(msg: String) -> void:
	hearts -= 1
	luna_flash = 1.0
	tell(msg)
	if hearts <= 0:
		hearts = 0
		stats["eingeschlafen"] += 1
		_start_event("Luna ist ganz erschöpft und schläft auf dem Boden ein ...\nZum Glück nur kurz. Nochmal!", "restart", 3.0)


func _enemies_act() -> void:
	for e in enemies:
		if e.slow:
			e.skip = not e.skip
			if e.skip:
				continue
		var ep: Vector2i = e.pos
		var d := luna - ep
		var dist := absi(d.x) + absi(d.y)
		if d.x != 0:
			e.face_left = d.x < 0
		if dist == 1:
			_enemy_attack(e)
			if state != State.PLAY:
				return
			continue
		var options: Array = []
		if dist <= CHASE_RANGE:
			var hx := Vector2i(signi(d.x), 0)
			var vy := Vector2i(0, signi(d.y))
			options = [vy, hx] if absi(d.y) > absi(d.x) else [hx, vy]
			options = options.filter(func(v: Vector2i) -> bool: return v != Vector2i.ZERO)
			if randf() < 0.25:
				options.append(_random_dir())
		elif randf() < 0.5:
			options = [_random_dir()]
		for o in options:
			var n: Vector2i = ep + o
			if _enemy_can_enter(n):
				e.pos = n
				break


func _enemy_can_enter(n: Vector2i) -> bool:
	var t := tile(n)
	if not is_floor(t) or t == "Z" or t == "X":
		return false
	return n != luna and enemy_at(n) < 0 and parent_at(n) < 0 and stool_at(n) < 0


func _enemy_attack(e: Dictionary) -> void:
	e.flash = 0.35
	_bubble(cell_center(luna), "Bäh!", Color("6a8f2a"))
	match e.kind:
		"koenig":
			_hurt("Der Windelkönig plumpst auf Luna. Bäh!")
		"stinke":
			_hurt("Die Stinkewindel stinkt Luna an. Puh!")
		_:
			_hurt("Eine Windel klatscht gegen Luna. Bäh!")


func _parents_act() -> void:
	for p in parents:
		var pp: Vector2i = p.pos
		var dir: Vector2i = p.dir
		var n := pp + dir
		if n == luna:
			_caught(p)
			return
		if _parent_can_enter(n):
			p.pos = n
		else:
			p.dir = -dir


func _parent_can_enter(n: Vector2i) -> bool:
	return PARENT_TILES.has(tile(n)) and enemy_at(n) < 0 and parent_at(n) < 0 and stool_at(n) < 0


## Sichtkegel: geradeaus bis VIEW_RANGE Felder, nach hinten breiter werdend.
## Waende, Tueren, Betten und Moebel verdecken die Sicht.
func cone_of(p: Dictionary) -> Array:
	var res: Array = []
	var pos: Vector2i = p.pos
	var fwd: Vector2i = p.dir
	var side := Vector2i(-fwd.y, fwd.x)
	for d in range(1, VIEW_RANGE + 1):
		var w := d >> 1
		for l in range(-w, w + 1):
			var c := pos + fwd * d + side * l
			if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
				continue
			if is_opaque(tile(c)):
				continue
			if _has_los(pos, c):
				res.append(c)
	return res


func _has_los(a: Vector2i, b: Vector2i) -> bool:
	var x0 := a.x
	var y0 := a.y
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	while true:
		if x0 == b.x and y0 == b.y:
			return true
		if not (x0 == a.x and y0 == a.y) and is_opaque(tile(Vector2i(x0, y0))):
			return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true


func _check_seen() -> bool:
	for p in parents:
		var pp: Vector2i = p.pos
		var d := luna - pp
		if absi(d.x) + absi(d.y) == 1 or cone_of(p).has(luna):
			_caught(p)
			return true
	return false


func _caught(p: Dictionary) -> void:
	stats["erwischt"] += 1
	_bubble(p.draw + Vector2(0, -30), "Hab dich!", Color("7a3fa0"))
	_start_event("%s hat Luna entdeckt!\n„Ab ins Bett, kleine Maus!“" % p.who, "restart", 2.8)


# --- Level-Ende, Ereignisse ---------------------------------------------------------

func _level_done() -> void:
	_sparkle(cell_center(luna), Color("fff2b0"), 20)
	if level_index + 1 >= LevelData.LEVELS.size():
		_reach_goal()
		return
	_start_event("Geschafft! Luna krabbelt weiter ...", "next", 1.8)


func _reach_goal() -> void:
	_sparkle(cell_center(luna), Color("ff9fb8"), 24)
	_start_event("Mama! Papa! Luna ist da!", "win", 1.8)


func _start_event(txt: String, action: String, duration: float) -> void:
	state = State.EVENT
	event_text = txt
	event_action = action
	event_timer = duration
	event_age = 0.0


func _finish_event() -> void:
	match event_action:
		"restart":
			load_level(level_index)
			state = State.PLAY
			tell("Neuer Versuch. Du schaffst das, Luna!")
		"next":
			rattle_at_start = has_rattle
			load_level(level_index + 1)
			state = State.INTRO
		"win":
			state = State.WIN
			win_time = 0.0
			heart_spawn = 0.0
			particles = []


# --- Meldungen und Effekte -------------------------------------------------------------

func tell(msg: String) -> void:
	messages.append({"text": msg, "t": time})
	if messages.size() > 5:
		messages.pop_front()


func say_once(key: String, msg: String) -> void:
	if said.has(key):
		return
	said[key] = true
	tell(msg)


func _bubble(p: Vector2, txt: String, color: Color) -> void:
	bubbles.append({"pos": p, "text": txt, "color": color, "t": 0.0, "dur": 1.6})


func _sparkle(p: Vector2, color: Color, n: int) -> void:
	for i in n:
		particles.append({
			"pos": p, "vel": Vector2.from_angle(randf() * TAU) * randf_range(40.0, 150.0),
			"life": randf_range(0.4, 0.9), "max": 0.9, "color": color, "kind": "spark",
			"size": randf_range(2.0, 4.0), "grav": 140.0,
		})


func _poof(p: Vector2) -> void:
	for i in 14:
		particles.append({
			"pos": p + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
			"vel": Vector2.from_angle(randf() * TAU) * randf_range(20.0, 70.0),
			"life": randf_range(0.5, 1.0), "max": 1.0, "color": Color(1, 1, 0.95, 0.9),
			"kind": "spark", "size": randf_range(4.0, 8.0), "grav": -30.0,
		})


# --- Bildaufbau -----------------------------------------------------------------------

func _process(delta: float) -> void:
	time += delta
	input_cooldown = maxf(0.0, input_cooldown - delta)
	if hold_active:
		if state != State.PLAY or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			hold_active = false
		else:
			hold_timer -= delta
			if hold_timer <= 0.0:
				var dir := _dir_toward(get_local_mouse_position())
				if dir == Vector2i.ZERO:
					hold_active = false
				else:
					luna_act(dir)
					hold_timer = 0.17
	_animate(delta)
	if state == State.EVENT:
		event_age += delta
		event_timer -= delta
		if event_timer <= 0.0:
			_finish_event()
	elif state == State.WIN:
		win_time += delta
		heart_spawn -= delta
		if heart_spawn <= 0.0:
			heart_spawn = 0.16
			particles.append({
				"pos": Vector2(randf_range(120.0, 840.0), 660.0),
				"vel": Vector2(randf_range(-25.0, 25.0), randf_range(-70.0, -130.0)),
				"life": 6.0, "max": 6.0, "kind": "heart", "size": randf_range(7.0, 14.0), "grav": 0.0,
				"color": [Color("ff6b8a"), Color("ff9fb8"), Color("ffc2d4"), Color("ff8fa3")][randi() % 4],
			})
	queue_redraw()
	if shot_path != "":
		shot_frames += 1
		if shot_frames == shot_wait:
			get_viewport().get_texture().get_image().save_png(shot_path)
			print("Screenshot gespeichert: ", shot_path)
			get_tree().quit()


func _animate(delta: float) -> void:
	var k := minf(1.0, delta * 16.0)
	luna_draw = luna_draw.lerp(cell_center(luna), k)
	luna_crawl = maxf(0.0, luna_crawl - delta * 4.0)
	luna_flash = maxf(0.0, luna_flash - delta * 1.5)
	luna_bump = luna_bump.lerp(Vector2.ZERO, k)
	for e in enemies:
		e.draw = e.draw.lerp(cell_center(e.pos), minf(1.0, delta * 10.0))
		e.flash = maxf(0.0, e.flash - delta * 2.5)
	for p in parents:
		p.draw = p.draw.lerp(cell_center(p.pos), minf(1.0, delta * 8.0))
	for s in stools:
		s.draw = s.draw.lerp(cell_center(s.pos), k)
	gate_shake = maxf(0.0, gate_shake - delta)
	for i in range(particles.size() - 1, -1, -1):
		var pa: Dictionary = particles[i]
		pa.life -= delta
		if pa.life <= 0.0:
			particles.remove_at(i)
			continue
		pa.pos += pa.vel * delta
		pa.vel.y += pa.grav * delta
	for i in range(bubbles.size() - 1, -1, -1):
		bubbles[i].t += delta
		if bubbles[i].t > bubbles[i].dur:
			bubbles.remove_at(i)


func _draw() -> void:
	match state:
		State.TITLE:
			_draw_title()
		State.WIN:
			_draw_win()
		_:
			_draw_level()
			_draw_hud()
			if state == State.INTRO:
				_draw_intro()
			elif state == State.EVENT:
				_draw_event()


func text(pos: Vector2, s: String, size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width: float = -1.0, bold: bool = false, outline: int = 0, outline_color: Color = Color("2a1d38")) -> void:
	var f := font_bold if bold else font
	if outline > 0:
		draw_string_outline(f, pos, s, align, width, size, outline, outline_color)
	draw_string(f, pos, s, align, width, size, color)


# --- Karte ------------------------------------------------------------------------------

func _draw_level() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color("1f1830"))
	for y in ROWS:
		for x in COLS:
			_draw_tile(Vector2i(x, y))
	for c in fallen:
		Art.stool(self, cell_center(c) + Vector2(0, 6), 0.9, true, fallen[c])
	for c in items:
		var p := cell_center(c) + Vector2(0, sin(time * 3.0 + c.x) * 2.0)
		draw_circle(p, 17.0, Color(1, 0.95, 0.7, 0.18 + 0.08 * sin(time * 4.0)))
		match items[c]:
			"F":
				Art.bottle(self, p, 1.0, time)
			"S":
				Art.pacifier(self, p, 1.0, time)
			"R":
				Art.rattle(self, p, 1.0, time)
	_draw_cribs()
	var glow := 0.30 + 0.06 * sin(time * 3.0)
	for p in parents:
		for c in cone_of(p):
			var r := cell_rect(c).grow(-2.0)
			Art.rrect(self, r, 7.0, Color(1.0, 0.85, 0.3, glow))
			draw_rect(r, Color(1.0, 0.75, 0.2, glow + 0.15), false, 1.5)
	_draw_entities()
	for pa in particles:
		var a: float = clampf(pa.life / pa.max, 0.0, 1.0)
		var col: Color = pa.color
		col.a *= a
		draw_circle(pa.pos, pa.size * (0.5 + 0.5 * a), col)
	_draw_bubbles()


func _draw_entities() -> void:
	var list: Array = []
	for s in stools:
		list.append({"y": s.draw.y, "k": "stool", "r": s})
	for e in enemies:
		list.append({"y": e.draw.y, "k": "enemy", "r": e})
	for p in parents:
		list.append({"y": p.draw.y + 1.0, "k": "parent", "r": p})
	for s in sitters:
		list.append({"y": cell_center(s.pos).y, "k": "sitter", "r": s})
	list.append({"y": luna_draw.y + 0.5, "k": "luna", "r": null})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.y < b.y)
	for it in list:
		match it.k:
			"stool":
				Art.stool(self, it.r.draw, 1.0, false, Vector2i.ZERO)
			"enemy":
				_draw_enemy(it.r)
			"parent":
				_draw_parent(it.r)
			"sitter":
				_draw_sitter(it.r)
			"luna":
				Art.luna(self, luna_draw + luna_bump, 1.1, luna_face_left, time, luna_crawl, luna_flash)


func _draw_enemy(e: Dictionary) -> void:
	var s := 1.3 if e.kind == "koenig" else 1.0
	Art.windel(self, e.draw, s, e.kind, time, e.phase, e.flash, e.face_left)
	var max_hp: int = e.max_hp
	var hp: int = e.hp
	if max_hp > 1:
		for i in max_hp:
			var off: float = (i - (max_hp - 1) * 0.5) * 9.0
			var col := Color("ff5d7a") if i < hp else Color(1, 1, 1, 0.25)
			draw_circle(e.draw + Vector2(off, -30.0 * s - 4.0), 3.3, col)


func _draw_parent(p: Dictionary) -> void:
	var pd: Vector2 = p.draw
	var moving: bool = (pd - cell_center(p.pos)).length() > 1.5
	Art.parent(self, p.draw, 1.0, p.who, Vector2(p.dir), time, false, 1.0 if moving else 0.0)
	text(p.draw + Vector2(-40, -36), p.who, 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, true, 4)


func _draw_sitter(s: Dictionary) -> void:
	var c := cell_center(s.pos) + Vector2(0, -2)
	var look := Vector2.RIGHT if s.who == "Mama" else Vector2.LEFT
	Art.parent(self, c, 1.0, s.who, look, time, true, 0.0)
	text(c + Vector2(-40, -30), s.who, 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, true, 4)


func _draw_tile(c: Vector2i) -> void:
	var ch := tile(c)
	var r := cell_rect(c)
	match ch:
		"#":
			_draw_wall(c, r)
		"~":
			_draw_bath(r)
		"_", "1", "2", "Z":
			_draw_rug(c, r)
			if ch == "Z":
				var pulse := 1.0 + 0.12 * sin(time * 4.0)
				draw_circle(r.get_center(), 20.0, Color(1, 0.6, 0.7, 0.25 + 0.1 * sin(time * 4.0)))
				Art.heart(self, r.get_center(), 13.0 * pulse, Color("ff5d7a"))
		"T":
			_draw_stairs(r)
		"D", "E":
			_draw_wall(c, r)
			_draw_door(c, r, ch == "D")
		"d":
			_draw_wood(c, r)
			_draw_open_door(c, r)
		_:
			_draw_wood(c, r)
			match ch:
				"o":
					_draw_furniture(c, r)
				"t":
					_draw_toys(c, r)
				"G":
					_draw_gate(r, false)
				"g":
					_draw_gate(r, true)
				"X":
					_draw_exit(r)


func _hash(c: Vector2i, salt: int) -> int:
	return absi((c.x * 73856093) ^ (c.y * 19349663) ^ (salt * 83492791))


func _draw_wood(c: Vector2i, r: Rect2) -> void:
	draw_rect(r, Color("d6ad80"))
	for i in 4:
		var y := r.position.y + i * 12.0
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color("c49870"), 1.0)
		var jx := r.position.x + float(_hash(c, i) % 40) + 4.0
		draw_line(Vector2(jx, y), Vector2(jx, y + 12.0), Color("c49870"), 1.0)


func _draw_bath(r: Rect2) -> void:
	draw_rect(r, Color("dcecf3"))
	for i in 4:
		var o := i * 16.0
		draw_line(Vector2(r.position.x + o, r.position.y), Vector2(r.position.x + o, r.end.y), Color("bcd6e2"), 1.0)
		draw_line(Vector2(r.position.x, r.position.y + o), Vector2(r.end.x, r.position.y + o), Color("bcd6e2"), 1.0)


func _draw_rug(c: Vector2i, r: Rect2) -> void:
	var style: String = level.get("rug", "rosa")
	if style == "puzzle":
		draw_rect(r, PUZZLE[(c.x + c.y * 2) % PUZZLE.size()])
		var n := Color(1, 1, 1, 0.45)
		draw_rect(r, Color(0, 0, 0, 0.07), false, 1.0)
		draw_circle(Vector2(r.get_center().x, r.position.y + 2), 5.0, n)
		draw_circle(Vector2(r.position.x + 2, r.get_center().y), 5.0, n)
	else:
		var base := Color("f2b8c6") if style == "rosa" else Color("a9c9e8")
		draw_rect(r, base)
		for i in 3:
			for j in 3:
				draw_circle(r.position + Vector2(8 + i * 16, 8 + j * 16), 2.0, base.lightened(0.35))
	# Rand des Teppichs
	var edge := Color(1, 1, 1, 0.6)
	for o: Vector2i in DIRS:
		var nb := tile(c + o)
		if nb == "_" or nb == "1" or nb == "2" or nb == "Z":
			continue
		if o == Vector2i.LEFT:
			draw_line(r.position, Vector2(r.position.x, r.end.y), edge, 3.0)
		elif o == Vector2i.RIGHT:
			draw_line(Vector2(r.end.x, r.position.y), r.end, edge, 3.0)
		elif o == Vector2i.UP:
			draw_line(r.position, Vector2(r.end.x, r.position.y), edge, 3.0)
		else:
			draw_line(Vector2(r.position.x, r.end.y), r.end, edge, 3.0)


func _draw_wall(c: Vector2i, r: Rect2) -> void:
	draw_rect(r, Color("3b2e4e"))
	var below := tile(c + Vector2i.DOWN)
	if c.y < ROWS - 1 and not (below in ["#", "D", "E", "d", "X"]):
		# Wandflaeche mit Tapete, wenn darunter Boden ist
		var face := Rect2(r.position + Vector2(0, 14), Vector2(r.size.x, r.size.y - 14))
		var col: Color = WALL_FACE[level_index % WALL_FACE.size()]
		draw_rect(face, col)
		for i in 3:
			draw_circle(face.position + Vector2(8 + i * 16, 11), 2.0, col.darkened(0.12))
		draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x, 6), Color("f4ead8"))
		draw_line(Vector2(r.position.x, face.position.y), Vector2(r.end.x, face.position.y), Color("2a2038"), 2.0)
	else:
		draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("44365a"))


func _draw_door(c: Vector2i, r: Rect2, has_handle: bool) -> void:
	var door := r.grow(-4.0)
	Art.rrect(self, door, 4.0, Color("a8713f") if has_handle else Color("7d5634"))
	draw_rect(Rect2(door.position + Vector2(6, 6), Vector2(door.size.x - 12, 12)), Color(0, 0, 0, 0.12))
	draw_rect(Rect2(door.position + Vector2(6, 22), Vector2(door.size.x - 12, 12)), Color(0, 0, 0, 0.12))
	if has_handle:
		# Klinke ganz oben: fuer Luna viel zu hoch
		var h := Vector2(door.end.x - 8, door.position.y + 6)
		draw_circle(h, 3.5, Color("f2c94c"))
		draw_line(h, h + Vector2(-9, 0), Color("f2c94c"), 3.0)


func _draw_open_door(c: Vector2i, r: Rect2) -> void:
	var vertical_wall := tile(c + Vector2i.UP) == "#" and tile(c + Vector2i.DOWN) == "#"
	if vertical_wall:
		draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color("3b2e4e"))
		draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x, 4), Color("3b2e4e"))
		draw_rect(Rect2(r.position.x + 2, r.position.y + 4, 6, r.size.y * 0.9), Color("a8713f"))
	else:
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color("3b2e4e"))
		draw_rect(Rect2(r.end.x - 4, r.position.y, 4, r.size.y), Color("3b2e4e"))
		draw_rect(Rect2(r.position.x + 4, r.position.y + 2, r.size.x * 0.85, 6), Color("a8713f"))


## Gitterbetten: zusammenhaengende "b"-Felder werden als ein Bett gezeichnet.
func _draw_cribs() -> void:
	for y in ROWS:
		for x in COLS:
			var c := Vector2i(x, y)
			if tile(c) != "b" or tile(c + Vector2i.LEFT) == "b" or tile(c + Vector2i.UP) == "b":
				continue
			var w := 1
			while tile(c + Vector2i(w, 0)) == "b":
				w += 1
			var h := 1
			while tile(c + Vector2i(0, h)) == "b":
				h += 1
			_draw_crib(Rect2(cell_rect(c).position, Vector2(w, h) * TILE))


func _draw_crib(r: Rect2) -> void:
	var frame := Color("f6e7cf")
	var bar := Color("dcc29a")
	Art.rrect(self, Rect2(r.position + Vector2(2, 5), r.size - Vector2(4, 4)), 8.0, Color(0, 0, 0, 0.18))
	Art.rrect(self, r.grow(-2.0), 8.0, frame)
	var inner := r.grow(-9.0)
	draw_rect(inner, Color("eef5fd"))
	Art.ellipse(self, Vector2(inner.get_center().x, inner.position.y + 14), inner.size.x * 0.32, 9.0, Color.WHITE)
	var blanket := Rect2(inner.position + Vector2(0, inner.size.y * 0.4), Vector2(inner.size.x, inner.size.y * 0.6))
	draw_rect(blanket, Color("b9d4f0"))
	draw_line(blanket.position, Vector2(blanket.end.x, blanket.position.y), Color("dbe9f8"), 4.0)
	for i in 3:
		Art.heart(self, blanket.position + Vector2(blanket.size.x * (0.22 + i * 0.28), blanket.size.y * 0.55), 5.5, Color("ff9fb8"))
	# Gitterstaebe rundherum
	var x := r.position.x + 12.0
	while x < r.end.x - 8.0:
		draw_line(Vector2(x, r.position.y + 2), Vector2(x, r.position.y + 9), bar, 2.0)
		draw_line(Vector2(x, r.end.y - 9), Vector2(x, r.end.y - 2), bar, 2.0)
		x += 8.0
	var yy := r.position.y + 12.0
	while yy < r.end.y - 8.0:
		draw_line(Vector2(r.position.x + 2, yy), Vector2(r.position.x + 9, yy), bar, 2.0)
		draw_line(Vector2(r.end.x - 9, yy), Vector2(r.end.x - 2, yy), bar, 2.0)
		yy += 8.0
	for corner in [r.position + Vector2(5, 5), Vector2(r.end.x - 5, r.position.y + 5),
			Vector2(r.position.x + 5, r.end.y - 5), r.end - Vector2(5, 5)]:
		draw_circle(corner, 5.0, Color("e3c595"))


func _draw_furniture(c: Vector2i, r: Rect2) -> void:
	var box := r
	var inset := 4.0
	if tile(c + Vector2i.LEFT) != "o":
		box.position.x += inset
		box.size.x -= inset
	if tile(c + Vector2i.RIGHT) != "o":
		box.size.x -= inset
	box.position.y += 6
	box.size.y -= 10
	if level_index == 3:
		# Sofa im Wohnzimmer
		draw_rect(box, Color("7d5ba6"))
		Art.rrect(self, Rect2(box.position + Vector2(3, 3), Vector2(box.size.x - 6, box.size.y * 0.55)), 6, Color("9b7bc6"))
	else:
		draw_rect(box, Color("9b6a43"))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 6)), Color("b88358"))
		for i in 2:
			var y := box.position.y + 12 + i * 12
			draw_line(Vector2(box.position.x + 3, y), Vector2(box.end.x - 3, y), Color("7d5232"), 1.5)
			draw_circle(Vector2(box.get_center().x, y - 5), 2.0, Color("f2c94c"))


func _draw_toys(c: Vector2i, r: Rect2) -> void:
	var cols := [Color("ff6b6b"), Color("4dabf7"), Color("ffd43b"), Color("69db7c"), Color("b197fc")]
	var letters := ["L", "U", "N", "A"]
	var h := _hash(c, 7)
	for i in 3:
		var off := Vector2(4 + (i % 2) * 20 + float((h >> (i * 3)) % 6), 6 + (i / 2) * 20 + float((h >> (i * 5)) % 5))
		var b := Rect2(r.position + off, Vector2(18, 18))
		draw_rect(b, cols[(h + i) % cols.size()])
		draw_rect(b, Color(0, 0, 0, 0.18), false, 1.5)
		text(b.position + Vector2(0, 14), letters[(h + i) % letters.size()], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 18, true)
	draw_circle(r.position + Vector2(36, 36), 6.0, cols[(h + 3) % cols.size()])
	draw_arc(r.position + Vector2(36, 36), 6.0, 0, PI, 8, Color(1, 1, 1, 0.6), 1.5)


func _draw_stairs(r: Rect2) -> void:
	for i in 4:
		var col := Color("c99d70").darkened(i * 0.07)
		var band := Rect2(r.position.x, r.position.y + i * 12.0, r.size.x, 12.0)
		draw_rect(band, col)
		draw_line(band.position, Vector2(band.end.x, band.position.y), Color("e8c79d"), 2.0)
		draw_line(Vector2(band.position.x, band.end.y - 1), Vector2(band.end.x, band.end.y - 1), Color(0, 0, 0, 0.18), 2.0)


func _draw_gate(r: Rect2, open: bool) -> void:
	var col := Color("fbfbfb")
	if open:
		draw_rect(Rect2(r.position.x + 2, r.position.y + 6, 5, r.size.y - 12), col)
		draw_rect(Rect2(r.end.x - 7, r.position.y + 6, 5, r.size.y - 12), col)
		return
	var shake := sin(time * 70.0) * gate_shake * 5.0
	var g := Rect2(r.position + Vector2(shake, 6), Vector2(r.size.x, r.size.y - 12))
	draw_rect(Rect2(g.position, Vector2(g.size.x, 4)), col)
	draw_rect(Rect2(g.position.x, g.end.y - 4, g.size.x, 4), col)
	for i in 6:
		var x := g.position.x + 4 + i * 8.0
		draw_line(Vector2(x, g.position.y), Vector2(x, g.end.y), col, 3.0)
	if gate_rattles > 0:
		for i in gate_rattles:
			draw_circle(r.position + Vector2(10 + i * 14, r.size.y - 2), 3.0, Color("ffcf4a"))


func _draw_exit(r: Rect2) -> void:
	var a := 0.35 + 0.15 * sin(time * 3.0)
	Art.rrect(self, r.grow(-3.0), 8.0, Color(1.0, 0.92, 0.6, a))
	var c := r.get_center()
	var arrow := PackedVector2Array([c + Vector2(-10, -6), c + Vector2(2, -6), c + Vector2(2, -13),
		c + Vector2(14, 0), c + Vector2(2, 13), c + Vector2(2, 6), c + Vector2(-10, 6)])
	draw_colored_polygon(arrow, Color("fff6d8"))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color("d0943a"), 1.5, true)


# --- HUD, Meldungen, Sprechblasen ------------------------------------------------------------

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, HUD_H), Color("241c33"))
	draw_line(Vector2(0, HUD_H - 1), Vector2(VIEW_W, HUD_H - 1), Color(1.0, 0.7, 0.42, 0.5), 2.0)
	var slots := maxi(START_HEARTS, hearts)
	for i in slots:
		var col := Color("ff5d7a") if i < hearts else Color(1, 1, 1, 0.14)
		var pulse := 1.0 + (0.12 * sin(time * 8.0) if i < hearts and hearts == 1 else 0.0)
		Art.heart(self, Vector2(30 + i * 34, 32), 13.0 * pulse, col)
	var bx := 30.0 + slots * 34.0 + 14.0
	Art.bottle(self, Vector2(bx, 33), 0.9, time)
	var bar := Rect2(bx + 16, 24, 150, 18)
	Art.rrect(self, bar, 9.0, Color(1, 1, 1, 0.12))
	var frac := float(hunger) / MAX_HUNGER
	if frac > 0.0:
		var low := hunger <= 12
		var col := Color("fff3d6")
		if low:
			col = Color("ff7a7a").lerp(Color("ffd0d0"), 0.5 + 0.5 * sin(time * 8.0))
		Art.rrect(self, Rect2(bar.position, Vector2(maxf(bar.size.x * frac, 18.0), bar.size.y)), 9.0, col)
	text(bar.position + Vector2(0, 14), "Bauch", 12, Color("6b4f3a"), HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, true)
	if has_rattle:
		Art.rattle(self, Vector2(bar.end.x + 30, 32), 0.9, time)
	var lvl := "Level %d/%d · %s" % [level_index + 1, LevelData.LEVELS.size(), level.get("name", "")]
	text(Vector2(VIEW_W - 470, 28), lvl, 20, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_RIGHT, 450, true)
	if touch_mode:
		text(Vector2(VIEW_W - 470, 50), "Tippen: krabbeln · Auf Luna: warten", 13, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 450)
		for b in [[_btn_restart(), "Neu"], [_btn_menu(), "Menü"]]:
			var br: Rect2 = b[0]
			Art.rrect(self, br, 10.0, Color(1, 1, 1, 0.14))
			text(Vector2(br.position.x, br.position.y + 24), b[1], 16, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_CENTER, br.size.x, true)
	else:
		text(Vector2(VIEW_W - 470, 50), "Leertaste: warten · R: Level neu · Esc: Menü", 13, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 450)
	# Meldungsleiste ueber der untersten Wandreihe
	var my := HUD_H + (ROWS - 1) * TILE
	draw_rect(Rect2(0, my, VIEW_W, TILE), Color(0.09, 0.07, 0.14, 0.9))
	if messages.size() >= 2:
		var prev: Dictionary = messages[messages.size() - 2]
		text(Vector2(20, my + 17), _t(prev.text), 13, Color(1, 1, 1, 0.42))
	if messages.size() >= 1:
		var last: Dictionary = messages[messages.size() - 1]
		var fresh := clampf(1.0 - (time - last.t) * 2.0, 0.0, 1.0)
		text(Vector2(20, my + 39), _t(last.text), 18, Color("fff2d6").lerp(Color("ffcf6a"), fresh), HORIZONTAL_ALIGNMENT_LEFT, -1, true)


func _draw_bubbles() -> void:
	for b in bubbles:
		var a := 1.0 - clampf((b.t - b.dur + 0.4) / 0.4, 0.0, 1.0)
		var pos: Vector2 = b.pos + Vector2(0, -26 - b.t * 12.0)
		var size := font_bold.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var rect := Rect2(pos - Vector2(size.x * 0.5 + 8, size.y + 2), Vector2(size.x + 16, size.y + 6))
		rect.position.x = clampf(rect.position.x, 4.0, VIEW_W - rect.size.x - 4.0)
		var tail := PackedVector2Array([pos + Vector2(-5, 3), pos + Vector2(5, 3), pos + Vector2(0, 10)])
		draw_colored_polygon(tail, Color(1, 1, 1, 0.95 * a))
		Art.rrect(self, rect, 8.0, Color(1, 1, 1, 0.95 * a))
		var col: Color = b.color
		col.a = a
		text(Vector2(rect.position.x, rect.position.y + font_bold.get_ascent(15) + 3), b.text, 15, col, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, true)


func _draw_card(rect: Rect2) -> void:
	Art.rrect(self, Rect2(rect.position + Vector2(0, 6), rect.size), 20.0, Color(0, 0, 0, 0.35))
	Art.rrect(self, rect, 20.0, Color("fff7ec"))
	Art.rrect(self, rect.grow(-6.0), 16.0, Color("fff2e2"))


func _draw_intro() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.06, 0.04, 0.12, 0.72))
	var card := Rect2(140, 90, 680, 470)
	_draw_card(card)
	var x := card.position.x + 40
	var w := card.size.x - 80
	text(Vector2(x, card.position.y + 50), "Level %d von %d" % [level_index + 1, LevelData.LEVELS.size()], 16, Color("b07a96"), HORIZONTAL_ALIGNMENT_CENTER, w, true)
	text(Vector2(x, card.position.y + 92), level["name"], 36, Color("4a2f5c"), HORIZONTAL_ALIGNMENT_CENTER, w, true)
	var intro: String = level["intro"]
	var y := card.position.y + 132
	draw_multiline_string(font, Vector2(x, y), intro, HORIZONTAL_ALIGNMENT_LEFT, w, 19, -1, Color("4a3a50"))
	y += font.get_multiline_string_size(intro, HORIZONTAL_ALIGNMENT_LEFT, w, 19).y + 18
	for raw_tip in level["tips"]:
		var tip := _t(raw_tip)
		Art.heart(self, Vector2(x + 8, y + 2), 6.0, Color("ff7a9a"))
		draw_multiline_string(font, Vector2(x + 24, y + 8), tip, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 17, -1, Color("5a4a62"))
		y += font.get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 17).y + 8
	var a := 0.6 + 0.4 * sin(time * 4.0)
	var go := "Tippen: Los geht's!" if touch_mode else "Enter oder Leertaste: Los geht's!"
	text(Vector2(x, card.end.y - 28), go, 20, Color(0.75, 0.33, 0.54, a), HORIZONTAL_ALIGNMENT_CENTER, w, true)


func _draw_event() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.06, 0.04, 0.12, 0.45))
	var card := Rect2(200, 230, 560, 170)
	_draw_card(card)
	var size := font_bold.get_multiline_string_size(event_text, HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 60, 22)
	var y := card.get_center().y - size.y * 0.5 + font_bold.get_ascent(22)
	draw_multiline_string(font_bold, Vector2(card.position.x + 30, y), event_text, HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 60, 22, -1, Color("4a2f5c"))


# --- Titel- und Schlussbild ---------------------------------------------------------------

func _draw_sky(top: Color, bottom: Color) -> void:
	for i in 16:
		draw_rect(Rect2(0, i * 40, VIEW_W, 41), top.lerp(bottom, i / 15.0))
	for i in 70:
		var p := Vector2(fposmod(i * 137.5 + 31.0, VIEW_W), fposmod(i * 71.3 + 11.0, 330.0))
		var a := 0.35 + 0.35 * sin(time * 2.0 + i * 1.7)
		draw_circle(p, 1.0 + (i % 3) * 0.5, Color(1, 1, 0.9, a))


func _draw_title() -> void:
	var top := Color("17122b")
	_draw_sky(top, Color("4b2c5c"))
	var moon := Vector2(820, 100)
	draw_circle(moon, 44.0, Color("ffe9a8"))
	draw_circle(moon + Vector2(20, -12), 40.0, top.lerp(Color("4b2c5c"), 1.0 / 15.0))
	# Boden mit Teppich
	Art.rrect(self, Rect2(80, 420, 800, 260), 40.0, Color("3a2a48"))
	Art.rrect(self, Rect2(220, 440, 520, 120), 30.0, Color("f2b8c6"))
	for i in 8:
		draw_circle(Vector2(260 + i * 62, 500), 5.0, Color(1, 1, 1, 0.4))
	text(Vector2(0, 168), "Lunas grosses Abenteuer", 58, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 10, Color("3a2050"))
	text(Vector2(0, 218), "Der Weg zum Spielteppich", 26, Color("ffcf9a"), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 6, Color("3a2050"))
	var lx := 480.0 + sin(time * 0.7) * 150.0
	Art.luna(self, Vector2(lx, 470), 2.6, cos(time * 0.7) < 0.0, time, 1.0, 0.0)
	Art.windel(self, Vector2(170, 330), 1.7, "windel", time, 0.0, 0.0, false)
	Art.windel(self, Vector2(800, 360), 1.6, "stinke", time, 1.5, 0.0, true)
	Art.bottle(self, Vector2(300, 320), 1.7, time)
	Art.pacifier(self, Vector2(660, 300), 1.6, time)
	var a := 0.55 + 0.45 * sin(time * 3.5)
	if touch_mode:
		text(Vector2(0, 590), "Tippen zum Starten", 26, Color(1.0, 0.9, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 6, Color("3a2050"))
		text(Vector2(0, 622), "Neben Luna tippen oder Finger liegen lassen: krabbeln · Auf Luna tippen: warten", 15, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W)
	else:
		text(Vector2(0, 590), "Enter drücken zum Starten", 26, Color(1.0, 0.9, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 6, Color("3a2050"))
		text(Vector2(0, 622), "Pfeiltasten/WASD: krabbeln · Leertaste: warten · R: Level neu · Esc: Menü", 15, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W)


func _draw_win() -> void:
	var top := Color("2a1c3c")
	_draw_sky(top, Color("6a3d52"))
	draw_circle(Vector2(480, 420), 260.0, Color(1.0, 0.8, 0.55, 0.08))
	draw_circle(Vector2(480, 420), 180.0, Color(1.0, 0.8, 0.55, 0.08))
	# Spielteppich (Puzzlematte)
	var mat := Rect2(200, 340, 560, 220)
	for y in 4:
		for x in 10:
			var r := Rect2(mat.position + Vector2(x * 56, y * 55), Vector2(56, 55))
			draw_rect(r, PUZZLE[(x + y * 2) % PUZZLE.size()])
			draw_rect(r, Color(0, 0, 0, 0.06), false, 1.0)
	var bob := sin(time * 1.6) * 2.0
	Art.parent(self, Vector2(385, 420 + bob), 3.0, "Mama", Vector2.RIGHT, time, true, 0.0)
	Art.parent(self, Vector2(575, 420 - bob), 3.0, "Papa", Vector2.LEFT, time, true, 0.0)
	Art.luna(self, Vector2(480, 455), 2.6, false, time, 0.0, 0.0, true)
	# Mamas Hand auf Lunas Ruecken, Papas Hand auf Lunas Kopf
	var skin := Color("f2c9a5")
	var pat := sin(time * 3.0) * 2.0
	draw_line(Vector2(412, 428 + bob), Vector2(452, 446), skin, 12.0, true)
	draw_circle(Vector2(452, 446), 7.5, skin)
	draw_line(Vector2(550, 428 - bob), Vector2(522 + pat, 404), skin, 12.0, true)
	draw_circle(Vector2(522 + pat, 404), 7.5, skin)
	for pa in particles:
		var a: float = clampf(pa.life / pa.max, 0.0, 1.0)
		var col: Color = pa.color
		col.a *= minf(1.0, a * 2.0)
		Art.heart(self, pa.pos, pa.size, col)
	if win_time > 4.0:
		for i in 3:
			var t := fmod(time * 0.6 + i * 0.33, 1.0)
			var zc := Color(1, 1, 1, 0.8 * (1.0 - t))
			text(Vector2(500 + i * 14 + t * 30, 380 - t * 70), "z", 20 + i * 6, zc, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	text(Vector2(0, 96), "Geschafft!", 60, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 10, Color("3a2050"))
	var story := "Luna kuschelt sich zwischen Mama und Papa auf den Spielteppich. Ganz warm, ganz weich ... und auf einmal ist sie doch ein bisschen müde. Gute Nacht, Luna!"
	draw_multiline_string_outline(font_bold, Vector2(150, 150), story, HORIZONTAL_ALIGNMENT_CENTER, 660, 20, -1, 6, Color("3a2050"))
	draw_multiline_string(font_bold, Vector2(150, 150), story, HORIZONTAL_ALIGNMENT_CENTER, 660, 20, -1, Color("fff2e2"))
	var st := "Züge: %d · Windeln weggestrampelt: %d · Fläschchen: %d · Erwischt: %d" % [
		stats["zuege"], stats["windeln"], stats["flaschen"], stats["erwischt"]]
	text(Vector2(0, 594), st, 16, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 4, Color("3a2050"))
	if win_time > 2.5:
		var a := 0.55 + 0.45 * sin(time * 3.5)
		text(Vector2(0, 624), "Tippen: nochmal spielen" if touch_mode else "Enter: nochmal spielen", 18, Color(1.0, 0.9, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, true, 4, Color("3a2050"))


# --- Entwicklerhilfe -------------------------------------------------------------------------

## Aufruf: godot --path . -- --state=play --level=2 --keys=RRDD --shot=bild.png
## state: title, intro, play, win. keys: U D L R zum Krabbeln, . zum Warten.
func _read_cmdline() -> void:
	var st := ""
	var lvl := 1
	var keys := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--level="):
			lvl = a.substr(8).to_int()
		elif a.begins_with("--state="):
			st = a.substr(8)
		elif a.begins_with("--keys="):
			keys = a.substr(7)
		elif a.begins_with("--wait="):
			shot_wait = a.substr(7).to_int()
		elif a == "--touch":
			touch_mode = true
	if st == "":
		return
	start_game(clampi(lvl - 1, 0, LevelData.LEVELS.size() - 1))
	match st:
		"title":
			state = State.TITLE
		"intro":
			state = State.INTRO
		"play":
			state = State.PLAY
		"win":
			state = State.WIN
			win_time = 5.0
	for ch in keys:
		match ch:
			"U":
				luna_act(Vector2i.UP)
			"D":
				luna_act(Vector2i.DOWN)
			"L":
				luna_act(Vector2i.LEFT)
			"R":
				luna_act(Vector2i.RIGHT)
			".":
				luna_wait()
	print("Level %d, Zustand %s, Luna %s, Herzen %d, Bauch %d" % [level_index + 1, State.keys()[state], luna, hearts, hunger])
