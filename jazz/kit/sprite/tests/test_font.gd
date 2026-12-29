extends TestKit
## Letters, big letters, the health bar's meter, and ground tiles from one drawing.

const NEEDED: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.,!?'\":;-+=*/\\()[]<>%&#_$@°€…¿¡«»’“”–×♥★→←↑↓ÁÀÂÄÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕØÚÙÛÜÝÆŒßáàâäãåçéèêëíìîïñóòôöõøúùûüýÿæœĞğİıŞşĄąĆćĘęŁłŃńŚśŹźŻżČčĎĚěŇňŘřŠšŤŮůŽžŐőŰűĂăŢţ"


func run() -> void:
	var missing := ""
	var looks := {}
	var twins := ""
	for c in NEEDED:
		if not SprFont.has(c):
			missing += c
			continue
		var r := "\n".join(SprFont.rows(c))
		check(r.contains("#"), "'%s' is drawn" % c) if not r.contains("#") else null
		if looks.has(r):
			twins += c + looks[r] + " "
		looks[r] = c
	check(missing == "", "all %d letters are there, missing: '%s'" % [NEEDED.length(), missing])
	check(twins == "", "no two letters look the same: '%s'" % twins)
	var none := ""
	for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?:-+/'%()":
		none += "" if SprFont.has(c, true) else c
	check(none == "", "the small font has capitals, digits and signs, missing: '%s'" % none)
	check(SprFont.rows("L").slice(2, 9) == PackedStringArray(["#....", "#....", "#....", "#....", "#....", "#....", "#####"]), "L is an L")
	check(SprFont.rows("É")[0].contains("#") and SprFont.rows("E")[0].count("#") == 0, "the accent stands above the capital")
	check(SprFont.rows("ç")[9].contains("#") and SprFont.rows("i")[2].contains("#") and not SprFont.rows("ı")[2].contains("#"), "tail below c, dot on i, none on the i without")
	near(SprFont.measure("00").x, 11.0, 0.0, "two digits are 5 + 1 + 5 wide")
	check(SprFont.measure("11").x == SprFont.measure("88").x, "digits are all as wide, so a counter does not shake")
	check(SprFont.measure("il").x < SprFont.measure("mw").x, "i is narrower than m")
	near(SprFont.measure("A\nB", 2.0).y, 38.0, 0.0, "two lines at scale 2")
	var wrapped := SprFont.wrap("the quick brown fox jumps over the lazy dog", 80)
	check(wrapped.count("\n") >= 2 and Array(wrapped.split("\n")).all(func(l: String) -> bool: return SprFont.measure(l).x <= 80.0)
		and wrapped.replace("\n", " ") == "the quick brown fox jumps over the lazy dog", "wrap keeps every word and the width")
	_big()
	_tiles()


func _big() -> void:
	var image := SprBig.picture("K8", 4, "fire").get_image()
	var allowed := {}
	for c: String in SprBig.STYLES.fire:
		allowed[Color(c).to_rgba32()] = 0
	var strange := 0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0:
				if allowed.has(c.to_rgba32()):
					allowed[c.to_rgba32()] += 1
				else:
					strange += 1
	check(strange == 0 and allowed.values().min() > 10, "big letters use the five colours of their style: %s" % [allowed.values()])
	check(SprBig.picture("K8", 4, "fire") == SprBig.picture("K8", 4, "fire"), "a big text is made once")
	var m := SprBig.Meter.new()
	m.step(1.0)
	m.step(0.6)
	check(m.part == 0.6 and m.lost == 1.0, "after a blow the loss stays to be seen")
	for i in SprBig.Meter.WAIT - 2:
		m.step(0.6)
	check(m.lost == 1.0, "it waits %d steps" % SprBig.Meter.WAIT)
	for i in 40:
		m.step(0.6)
	near(m.lost, 0.6, 0.001, "then it runs down")
	m.step(0.9)
	check(m.lost == 0.9, "healing shows no loss")


## A drawing whose quarters all have their own colour tells which quarter a tile took.
func _tiles() -> void:
	var key := {"e": "#ff0000", "m": "#00ff00", "r": Color.BLUE}
	var small := SprPaint.image(["e.", "rm"], key)
	check(small.get_pixel(0, 0) == Color.RED and small.get_pixel(1, 0).a == 0.0 and small.get_pixel(1, 1) == Color.GREEN, "text becomes pixels")
	check(SprPaint.outlined(small, Color.BLACK).get_size() == Vector2i(4, 4) and SprPaint.outlined(small, Color.BLACK).get_pixel(1, 0) == Color.BLACK, "a line round a picture")
	var drawing := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)      # an edge 3 px wide all round
	drawing.fill(Color.GREEN)
	for i in 32:
		for k in 3:
			for at: Vector2i in [Vector2i(i, k), Vector2i(i, 31 - k), Vector2i(k, i), Vector2i(31 - k, i)]:
				drawing.set_pixelv(at, Color.RED)
	var sheet := SprPaint.tiles16(drawing)
	var wrong := 0
	for m in 16:
		var at := SprPaint.coords(m) * 16
		var edges := {SprPaint.UP: Vector2i(8, 0), SprPaint.RIGHT: Vector2i(15, 8), SprPaint.DOWN: Vector2i(8, 15), SprPaint.LEFT: Vector2i(0, 8)}
		for side: int in edges:
			var edge: bool = sheet.get_pixelv(at + edges[side]) == Color.RED
			if edge != (m & side == 0):
				wrong += 1
	check(sheet.get_size() == Vector2i(64, 64) and wrong == 0, "all 16 tiles have an edge exactly where there is no neighbour (%d wrong)" % wrong)
	var ground := ["....", ".##.", ".##.", "...."]
	var solid := func(x: int, y: int) -> bool: return ground[y][x] == "#"
	check(SprPaint.mask(solid, 1, 1) == SprPaint.RIGHT | SprPaint.DOWN and SprPaint.mask(solid, 2, 2) == SprPaint.LEFT | SprPaint.UP, "the mask counts the neighbours")
	# Four tiles put together are the drawing again.
	var whole := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 2:
		for x in 2:
			whole.blit_rect(SprPaint.tile(drawing, SprPaint.mask(solid, x + 1, y + 1)), Rect2i(0, 0, 16, 16), Vector2i(x, y) * 16)
	check(whole.get_data() == drawing.get_data(), "two by two tiles make the drawing again")
