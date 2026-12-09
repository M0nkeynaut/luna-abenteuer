extends RefCounted
## Zeichenfunktionen. Alles wird per Code gezeichnet, es gibt keine Bilddateien.
## Jede Figur wird um ihren Mittelpunkt in einem Feld von etwa 48 x 48 Pixeln gezeichnet.

const INK := Color("3a2a3a")
const SKIN := Color("ffd9b8")


# --- Grundformen -----------------------------------------------------------

static func ellipse_points(center: Vector2, rx: float, ry: float, n: int = 22) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	ci.draw_colored_polygon(ellipse_points(center, rx, ry), color)


static func rrect_points(r: Rect2, rad: float, seg: int = 4) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var centers := [
		Vector2(r.end.x - rad, r.position.y + rad),
		Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.position.y + rad),
	]
	for i in 4:
		var start := -PI * 0.5 + PI * 0.5 * i
		for j in seg + 1:
			var a := start + PI * 0.5 * j / seg
			pts.append(centers[i] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func rrect(ci: CanvasItem, r: Rect2, rad: float, color: Color) -> void:
	ci.draw_colored_polygon(rrect_points(r, rad), color)


static func heart_points(center: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(center + Vector2(x, y + 2.0) * (size / 16.0))
	return pts


static func heart(ci: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	ci.draw_colored_polygon(heart_points(center, size), color)


static func reset(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Luna --------------------------------------------------------------------

## Luna krabbelt (Seitenansicht, schaut nach rechts, ausser face_left).
## crawl 0..1 steuert das Wackeln, hurt 0..1 faerbt rot, happy zeigt geschlossene Lachaugen.
static func luna(ci: CanvasItem, c: Vector2, s: float, face_left: bool, t: float,
		crawl: float, hurt: float, happy: bool = false) -> void:
	var bob := sin(t * 14.0) * 1.6 * crawl
	ellipse(ci, c + Vector2(0, 17) * s, 17.0 * s, 4.0 * s, Color(0, 0, 0, 0.18))
	ci.draw_set_transform(c + Vector2(0, bob * s), 0.0, Vector2(-s if face_left else s, s))
	var skin := SKIN.lerp(Color("ff7b7b"), hurt * 0.7)
	var pj := Color("f6a6c1").lerp(Color("ff6b6b"), hurt * 0.5)
	var pj_dark := pj.darkened(0.16)
	var step := sin(t * 14.0) * 2.5 * crawl
	# hinteres Bein und hinterer Arm
	ci.draw_circle(Vector2(-12 + step, 12), 5.2, pj_dark)
	ci.draw_circle(Vector2(6 - step, 13), 4.0, skin.darkened(0.1))
	# Koerper im Schlafanzug mit Sternchen
	ellipse(ci, Vector2(-3, 4), 14.5, 9.5, pj)
	ci.draw_circle(Vector2(-4, 1), 1.4, Color(1, 1, 1, 0.7))
	ci.draw_circle(Vector2(3, 6), 1.2, Color(1, 1, 1, 0.7))
	ci.draw_circle(Vector2(-9, 8), 1.1, Color(1, 1, 1, 0.7))
	# Windelpo
	ellipse(ci, Vector2(-14.5, 1.5), 8.0, 8.0, Color("fbfbf7"))
	ci.draw_arc(Vector2(-14.5, 1.5), 8.0, -PI * 0.5, PI * 0.5, 8, Color("bcd3ea"), 1.6, true)
	# vorderes Bein und vorderer Arm
	ci.draw_circle(Vector2(-8 - step, 13), 5.2, pj)
	ci.draw_circle(Vector2(9 + step, 13), 4.4, skin)
	# Kopf
	ci.draw_circle(Vector2(11, -5), 11.5, skin)
	ci.draw_circle(Vector2(4.5, -4), 3.0, skin.darkened(0.12))
	# Haarlocke
	ci.draw_arc(Vector2(10, -15.5), 4.2, PI * 0.85, PI * 2.25, 10, Color("9a6a45"), 2.6, true)
	ci.draw_arc(Vector2(4, -12), 3.0, PI * 1.0, PI * 1.9, 8, Color("9a6a45"), 2.2, true)
	# Gesicht
	if happy:
		ci.draw_arc(Vector2(15.5, -5.0), 2.3, PI * 1.1, PI * 1.9, 6, INK, 1.7, true)
	elif hurt > 0.3:
		ci.draw_line(Vector2(13.5, -7.5), Vector2(17.5, -5.0), INK, 1.6, true)
		ci.draw_line(Vector2(13.5, -4.0), Vector2(17.5, -5.5), INK, 1.6, true)
	else:
		ci.draw_circle(Vector2(15.5, -6), 2.0, INK)
		ci.draw_circle(Vector2(16.2, -6.8), 0.75, Color.WHITE)
	ci.draw_circle(Vector2(17.2, -1), 2.9, Color(0.96, 0.55, 0.6, 0.55))
	if hurt > 0.3:
		ci.draw_arc(Vector2(18, 2.5), 2.0, PI + 0.3, TAU - 0.3, 6, INK, 1.3, true)
	else:
		ci.draw_arc(Vector2(18, 0.5), 2.0, 0.25, PI - 0.25, 6, INK, 1.3, true)
	reset(ci)


# --- Windeln -----------------------------------------------------------------

## kind: "windel", "stinke" oder "koenig"
static func windel(ci: CanvasItem, c: Vector2, s: float, kind: String, t: float, phase: float,
		flash: float, face_left: bool) -> void:
	var fl := sin(t * 3.0 + phase) * 3.0
	ellipse(ci, c + Vector2(0, 19) * s, (12.0 - fl * 0.6) * s, 3.2 * s, Color(0, 0, 0, 0.15))
	ci.draw_set_transform(c + Vector2(0, fl - 3.0) * s, sin(t * 2.2 + phase) * 0.08, Vector2(s, s))
	var base := Color("fbfbf7")
	if kind == "stinke":
		base = Color("e4e0a2")
	elif kind == "koenig":
		base = Color("f3efff")
	base = base.lerp(Color("ff8a8a"), clampf(flash, 0.0, 1.0))
	var body := PackedVector2Array([
		Vector2(-17, -11), Vector2(17, -11), Vector2(14, 1), Vector2(7, 12),
		Vector2(-7, 12), Vector2(-14, 1),
	])
	ci.draw_colored_polygon(body, base)
	var outline := body.duplicate()
	outline.append(body[0])
	ci.draw_polyline(outline, Color("b4c0d4"), 1.5, true)
	# Bund und Klebelaschen
	ci.draw_line(Vector2(-16, -8), Vector2(16, -8), Color("9fd3f0"), 3.0)
	rrect(ci, Rect2(-20, -13, 6, 7), 2, Color("ffcf5c"))
	rrect(ci, Rect2(14, -13, 6, 7), 2, Color("ffcf5c"))
	# Beinausschnitte
	ci.draw_arc(Vector2(-14, 9), 6.0, -PI * 0.5, 0.2, 6, Color("b4c0d4"), 1.5, true)
	ci.draw_arc(Vector2(14, 9), 6.0, PI - 0.2, PI * 1.5, 6, Color("b4c0d4"), 1.5, true)
	# Gesicht
	var look := -1.3 if face_left else 1.3
	for ex in [-6.0, 6.0]:
		ci.draw_circle(Vector2(ex, -1), 4.2, Color.WHITE)
		ci.draw_circle(Vector2(ex + look, 0), 2.1, INK)
	ci.draw_line(Vector2(-10.5, -6.5), Vector2(-3, -4.5), INK, 1.8, true)
	ci.draw_line(Vector2(3, -4.5), Vector2(10.5, -6.5), INK, 1.8, true)
	var grin := PackedVector2Array([Vector2(-4, 6), Vector2(-2, 7.6), Vector2(0, 6), Vector2(2, 7.6), Vector2(4, 6)])
	ci.draw_polyline(grin, INK, 1.4, true)
	if kind == "stinke":
		for i in 3:
			var pts := PackedVector2Array()
			var x0 := -9.0 + i * 9.0
			for j in 7:
				var yy := -14.0 - j * 2.6
				pts.append(Vector2(x0 + sin(t * 4.0 + j * 0.9 + i) * 2.4, yy))
			ci.draw_polyline(pts, Color(0.45, 0.68, 0.2, 0.75), 1.8, true)
	if kind == "koenig":
		var crown := PackedVector2Array([
			Vector2(-11, -11), Vector2(-13, -23), Vector2(-6, -16), Vector2(0, -26),
			Vector2(6, -16), Vector2(13, -23), Vector2(11, -11),
		])
		ci.draw_colored_polygon(crown, Color("ffcf4a"))
		ci.draw_circle(Vector2(0, -15), 2.2, Color("e0457b"))
		ci.draw_circle(Vector2(-8, -14), 1.6, Color("4ab0e0"))
		ci.draw_circle(Vector2(8, -14), 1.6, Color("4ab0e0"))
	reset(ci)


# --- Mama und Papa -----------------------------------------------------------

## who: "Mama" oder "Papa". look: Blickrichtung. walk 0..1 bewegt die Beine.
static func parent(ci: CanvasItem, c: Vector2, s: float, who: String, look: Vector2, t: float,
		sitting: bool, walk: float) -> void:
	var mama := who == "Mama"
	var shirt := Color("5fb3a6") if mama else Color("5b7bd0")
	var pants := Color("4b4668") if mama else Color("3b4a68")
	var hair := Color("6b4430") if mama else Color("4a3426")
	var skin := Color("f2c9a5")
	ellipse(ci, c + Vector2(0, 20) * s, 16.0 * s, 4.5 * s, Color(0, 0, 0, 0.2))
	ci.draw_set_transform(c, 0.0, Vector2(s, s))
	var head := Vector2(0, -20)
	if sitting:
		head = Vector2(0, -15)
		ellipse(ci, Vector2(0, 14), 17, 6.5, pants)
		ci.draw_circle(Vector2(-13, 15), 4.0, Color("2d2a3a"))
		ci.draw_circle(Vector2(13, 15), 4.0, Color("2d2a3a"))
		ellipse(ci, Vector2(0, 2), 11.5, 12.5, shirt)
		ci.draw_circle(Vector2(-11, 8), 4.2, skin)
		ci.draw_circle(Vector2(11, 8), 4.2, skin)
	else:
		var sw := sin(t * 9.0) * 3.0 * walk
		ci.draw_rect(Rect2(-7, 6 + sw * 0.3, 6, 13), pants)
		ci.draw_rect(Rect2(1, 6 - sw * 0.3, 6, 13), pants)
		ellipse(ci, Vector2(-4, 19 + sw * 0.3), 4.2, 2.4, Color("2d2a3a"))
		ellipse(ci, Vector2(4, 19 - sw * 0.3), 4.2, 2.4, Color("2d2a3a"))
		ellipse(ci, Vector2(0, -2), 11.0, 12.5, shirt)
		ci.draw_line(Vector2(-10, -7), Vector2(-13, 6 + sw), shirt.darkened(0.1), 5.0, true)
		ci.draw_line(Vector2(10, -7), Vector2(13, 6 - sw), shirt.darkened(0.1), 5.0, true)
		ci.draw_circle(Vector2(-13, 7 + sw), 3.2, skin)
		ci.draw_circle(Vector2(13, 7 - sw), 3.2, skin)
	# Haare hinten (Mama: lang, faellt seitlich auf die Schultern)
	if mama:
		ci.draw_circle(head + Vector2(0, -1), 11.0, hair)
		rrect(ci, Rect2(head + Vector2(-11.5, -2), Vector2(6, 15)), 3.0, hair)
		rrect(ci, Rect2(head + Vector2(5.5, -2), Vector2(6, 15)), 3.0, hair)
	ci.draw_circle(head, 9.5, skin)
	if mama:
		ci.draw_arc(head + Vector2(0, -1), 9.6, PI * 1.05, PI * 1.95, 10, hair, 4.5, true)
	else:
		var cap := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			cap.append(head + Vector2(cos(a) * 10.2, sin(a) * 9.0 - 1.5))
		ci.draw_colored_polygon(cap, hair)
	# Gesicht
	var lk := look.normalized() * 1.6 if look != Vector2.ZERO else Vector2.ZERO
	ci.draw_circle(head + Vector2(-3.4, 0.5) + lk, 1.5, INK)
	ci.draw_circle(head + Vector2(3.4, 0.5) + lk, 1.5, INK)
	ci.draw_arc(head + Vector2(0, 3.5) + lk * 0.5, 2.6, 0.3, PI - 0.3, 6, INK, 1.2, true)
	ci.draw_circle(head + Vector2(-5.5, 3.5), 1.8, Color(0.95, 0.55, 0.55, 0.4))
	ci.draw_circle(head + Vector2(5.5, 3.5), 1.8, Color(0.95, 0.55, 0.55, 0.4))
	reset(ci)


# --- Gegenstaende ------------------------------------------------------------

static func bottle(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	ci.draw_set_transform(c, sin(t * 2.0) * 0.08, Vector2(s, s))
	rrect(ci, Rect2(-7, -8, 14, 21), 4, Color(1, 1, 1, 0.9))
	rrect(ci, Rect2(-6, -1, 12, 13), 3, Color("fff3d6"))
	for i in 3:
		ci.draw_line(Vector2(3, 1 + i * 4), Vector2(6, 1 + i * 4), Color("b8c8e0"), 1.0)
	rrect(ci, Rect2(-8, -12, 16, 5), 2, Color("7fc8f8"))
	ellipse(ci, Vector2(0, -15), 3.6, 4.4, Color("f2b880"))
	reset(ci)


static func pacifier(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	ci.draw_set_transform(c, sin(t * 2.0) * 0.12, Vector2(s, s))
	ellipse(ci, Vector2(0, -9), 3.6, 5.0, Color("f2c58a"))
	ellipse(ci, Vector2(0, -1), 13, 7.5, Color("8fd3c7"))
	ci.draw_circle(Vector2(0, -1), 3.8, Color.WHITE)
	ci.draw_arc(Vector2(0, 9), 5.5, 0, TAU, 16, Color("ff9fb2"), 2.8, true)
	reset(ci)


static func rattle(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	ci.draw_set_transform(c, sin(t * 5.0) * 0.15, Vector2(s, s))
	ci.draw_line(Vector2(-9, 11), Vector2(2, 0), Color("ffcf4a"), 4.5, true)
	ci.draw_circle(Vector2(-10, 12), 3.5, Color("ffcf4a"))
	ci.draw_circle(Vector2(6, -5), 9.0, Color("ff7aa8"))
	ci.draw_circle(Vector2(3, -8), 1.8, Color(1, 1, 1, 0.85))
	ci.draw_circle(Vector2(9, -3), 1.5, Color(1, 1, 1, 0.85))
	ci.draw_circle(Vector2(5, -1), 1.3, Color(1, 1, 1, 0.85))
	reset(ci)


## Hocker. fallen = umgekippt (liegt flach, Richtung dir).
static func stool(ci: CanvasItem, c: Vector2, s: float, fallen: bool, dir: Vector2i) -> void:
	var rot := 0.0
	if fallen:
		rot = PI * 0.5 if dir.x >= 0 else -PI * 0.5
		if dir.y != 0:
			rot = PI * 0.42
		ellipse(ci, c + Vector2(0, 12) * s, 15.0 * s, 3.5 * s, Color(0, 0, 0, 0.12))
	else:
		ellipse(ci, c + Vector2(0, 17) * s, 16.0 * s, 4.0 * s, Color(0, 0, 0, 0.18))
	ci.draw_set_transform(c, rot, Vector2(s, s) * (0.8 if fallen else 1.0))
	var leg := Color("9a5a2a")
	ci.draw_line(Vector2(-10, -3), Vector2(-13, 16), leg, 4.0, true)
	ci.draw_line(Vector2(10, -3), Vector2(13, 16), leg, 4.0, true)
	ci.draw_line(Vector2(-11, 8), Vector2(11, 8), leg, 3.0, true)
	rrect(ci, Rect2(-16, -10, 32, 9), 3, Color("c97f3f"))
	ci.draw_line(Vector2(-13, -8), Vector2(13, -8), Color("e3a466"), 2.0)
	reset(ci)
