class_name GameHud
extends Node2D
## Words, health and menus. Only reads the game (main.gd).

const LINE: int = 20                   # px from one line of a menu to the next

var game: GameMain
var _band: float = -1.0                # where the words at the end came to stand


func _draw() -> void:
	var col := GameData.COLOURS
	var picture := get_viewport_rect().size
	var middle := (picture * 0.5).floor()
	match game.mode:
		GameMain.Mode.TITLE:
			if picture.y < 240.0:                        # a small picture: all of it above his head
				draw_rect(Rect2(0, 0, picture.x, 60), Color(col.line, 0.7))
				_big(Vector2(middle.x, 6), ProjectSettings.get_setting("application/config/name"), 4.0, col.ink)
				_big(Vector2(middle.x, 33), game.word("begin"), 1.0, col.goal if game.clock / 30 % 2 == 0 else col.ink)
				ActText.write(self, Vector2(middle.x, 47), game.word("keys"), col.ink, true)
				return
			draw_rect(Rect2(0, 36, picture.x, 88), Color(col.line, 0.7))
			_big(Vector2(middle.x, 46), ProjectSettings.get_setting("application/config/name"), 5.0, col.ink)
			_big(Vector2(middle.x, 86), game.word("begin"), 2.0, col.goal if game.clock / 30 % 2 == 0 else col.ink)
			ActText.write(self, Vector2(middle.x, 108), game.word("keys"), col.soft, true)
			if not GameCast.of("heroes").is_empty():
				ActText.write(self, Vector2(middle.x, 118), "UP AND DOWN: WHO PLAYS  < %s >" % (GameCast.playing if GameCast.playing != "" else "FIRST").to_upper(), col.ink, true)
			return
		GameMain.Mode.WON: _words(game.room.says_end(true), "%d.%d S    %s" % [game.clock / 60, game.clock % 60 / 6, game.word("again")], col.goal)
		GameMain.Mode.LOST:
			_dark(minf(game._rested / 40.0, 1.0))
			_words(game.room.says_end(false), (game.room.tells() + "    " + game.word("again")).strip_edges(), col.health)
		GameMain.Mode.PAUSE:
			draw_rect(menu_box(), Color(col.line, 0.92))
			for i in game.menu.size():
				var word := game.menu_word(i)
				_big(Vector2(middle.x, menu_box().position.y + 14 + i * LINE), "> %s <" % word if i == game.menu_at else word, 2.0, col.goal if i == game.menu_at else col.ink)
	if game.room.shows_health(self):
		return
	var hero := game.room.hero
	for i in ceili(hero.feel.max_hp / 2.0):              # one pip is two points
		draw_rect(Rect2(10 + i * 14, 10, 12, 9), col.line)
		draw_rect(Rect2(11 + i * 14, 11, 5 * clampi(hero.hp - i * 2, 0, 2), 7), col.health if hero.hp > 3 or game.clock / 8 % 2 == 0 else Color.WHITE)
	_big(Vector2(middle.x, 10), game.room.tells(), 2.0, col.ink)
	if game.room.coins.all > 0:
		GameCoins.coin(self, Vector2(picture.x - 18, 16), 6.0)
		var many := game.room.coins.tells()
		_big(Vector2(picture.x - 32 - ActText.width(many), 11), many, 2.0, col.ink)
	if game.combo_left > 0 and game.combo > 1 and game.mode != GameMain.Mode.WON:
		_big(Vector2(picture.x - 44, 44), str(game.combo), 5.0 if game.combo_left > 54 else 4.0, col.goal)
		_big(Vector2(picture.x - 44, 78), "HITS", 2.0, col.goal)


func menu_box() -> Rect2:
	var size := Vector2(240, 24 + LINE * game.menu.size())
	return Rect2(((get_viewport_rect().size - size) * 0.5).floor(), size)


## Down: it gets dark, last of all round him.
func _dark(part: float) -> void:
	var picture := get_viewport_rect().size
	var at := (game.room.hero.middle() - Vector2(game.room.camera.corner)).round()
	for ring: Array in [[2.6, 0.30], [1.7, 0.30], [1.1, 0.25]]:
		var r := roundf(game.room.hero.size.y * ring[0])
		var tone := Color(GameData.COLOURS.line, ring[1] * part)
		for y in range(0, int(picture.y), 4):
			var half := roundf(sqrt(maxf(r * r - (y + 2.0 - at.y) * (y + 2.0 - at.y), 0.0)) / 4.0) * 4.0
			draw_rect(Rect2(0, y, maxf(at.x - half, 0.0), 4), tone)
			draw_rect(Rect2(at.x + half, y, maxf(picture.x - at.x - half, 0.0), 4), tone)


## Where he is not, with his blade up in the light too: nobody wants letters over that. On a victory they wait until one has seen it.
func _words(big: String, small: String, colour: Color) -> void:
	var since := game._rested - (62 if game.mode == GameMain.Mode.WON else 92)        # first one sees what happened to him
	if since < 0:
		_band = -1.0
		return
	var picture := get_viewport_rect().size
	var small_one := picture.y < 240.0                   # a small picture: smaller letters, or they lie over everybody
	var high := 46.0 if small_one else 76.0
	var above := game.room.hero.position.y - game.room.camera.corner.y - game.room.hero.size.y * (1.75 if game.mode == GameMain.Mode.WON else 1.1)      # so much is free over him
	if _band < 0.0:                                      # one place, however he and the picture move after that
		_band = 36.0 if above >= 36.0 + high else picture.y - high
	var part := minf((since + 1) / 9.0, 1.0)
	var y := roundf(lerpf(-high if _band < picture.y * 0.5 else picture.y, _band, 1.0 - pow(1.0 - part, 3.0)))
	draw_rect(Rect2(0, y, picture.x, high), Color(GameData.COLOURS.line, 0.75))
	_big(Vector2(picture.x * 0.5, y + (6 if small_one else 10)), big, 3.0 if small_one else 5.0, colour)
	_big(Vector2(picture.x * 0.5, y + (30 if small_one else 52)), small, 1.0 if small_one else 2.0, GameData.COLOURS.ink)


func _big(at: Vector2, text: String, k: float, colour: Color) -> void:
	k = minf(k, maxf(floorf((get_viewport_rect().size.x - 20.0) / maxf(ActText.width(text), 1.0)), 1.0))
	draw_set_transform(at, 0.0, Vector2(k, k))
	ActText.write(self, Vector2.ZERO, text, colour, true)
	draw_set_transform(Vector2.ZERO)
