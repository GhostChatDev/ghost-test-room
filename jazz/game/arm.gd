class_name GameArm
extends Node2D
## What somebody holds. His own pictures are painted with empty hands; the weapon is laid into the fist, where the sheet says that hand and tip are. So one
## weapon more costs no new picture of him. The weapons: game/arms.json, drawn once; art/arms.png is made of it by tools/pictures/arms.py.
##   arm = GameArm.give(hero, "saber")          arm.id = "pistol" changes it at once
## While he swings back it lies behind him, else before him, and his fist, cut out of his own picture, on top of the grip.
## It has weight: between two moves it follows the fist at its own pace, so many degrees a step ("pace" in arms.json), and never leaps. In the blow itself it is
## exactly where the picture says, for there it strikes.

const ART: String = "res://art/arms"
const FIST: Rect2 = Rect2(-3, -3, 6, 6)      # of his picture, round the hand

static var _sheet: Texture2D = null
static var _book: Dictionary = {}
static var _inked: Dictionary = {}    # the same sheet in other colours, once each
static var _pictures: Dictionary = {}  # these sheets as pictures, for stamp: to fetch one back from the graphics card takes long

var id: String = ""
var back: String = ""                 ## a second one, that he carries on his back
var _skin: SprSkin
var _art: Texture2D
var _who: ActBody
var _turn: float = 0.0                # where it points now, looking right
var _left: bool = false
var _behind: bool = false
var _known: bool = false


static func book() -> Dictionary:
	if _book.is_empty():
		_book = JSON.parse_string(FileAccess.get_file_as_string(ART + ".json"))
		_sheet = load(ART + ".png")
	return _book


## Dots of the sheet in one px of the game.
static func grain() -> float:
	return float(book().get("grain", 1))


## The sheet, with the orange of the pencil in these colours.
static func art(ink: Array) -> Texture2D:
	book()
	if ink.size() != 5:
		return _sheet
	var key := ",".join(ink)
	if not _inked.has(key):
		var im := _sheet.get_image()
		im.convert(Image.FORMAT_RGBA8)
		var to := {}
		for i in 5:
			to[Color(_book.ink[i]).to_abgr32()] = Color(ink[i]).to_abgr32()
		for n: Array in _book.arms.pencil.at:
			var cut := im.get_region(Rect2i(n[0], n[1], n[2], n[3]))
			var px := cut.get_data().to_int32_array()
			for i in px.size():
				var c := px[i] & 0xffffffff
				if to.has(c):
					px[i] = to[c]
			im.blit_rect(Image.create_from_data(int(n[2]), int(n[3]), false, Image.FORMAT_RGBA8, px.to_byte_array()), Rect2i(0, 0, n[2], n[3]), Vector2i(n[0], n[1]))
		_inked[key] = ImageTexture.create_from_image(im)
	return _inked[key]


static func give(who: ActBody, weapon: String) -> GameArm:
	var arm := GameArm.new()
	book()
	arm.id = weapon
	arm._art = art(GameData.INK)
	arm._skin = who.skin as SprSkin
	arm._who = who
	arm.show_behind_parent = true
	arm.top = Node2D.new()
	arm.top.draw.connect(arm._draw_top)
	arm._skin.add_child(arm)
	arm._skin.add_child(arm.top)
	return arm


## The part that lies before him.
var top: Node2D


## px from the fist to its tip.
func reach() -> float:
	return book().arms[id].reach if book().arms.has(id) else 0.0


## The end of it, px from the fist, when it points there: the tip of a blade, the mouth of a gun.
func end(way: Vector2) -> Vector2:
	var arm: Dictionary = book().arms.get(id, {})
	return Vector2(arm.mouth[0], arm.mouth[1]).rotated(way.angle()) if arm.has("mouth") else way * reach()


## Once a step, when his new picture stands: it turns towards where that picture wants it.
func follow() -> void:
	var s := _skin.shown
	var p := _skin.sheet.points(s.clip, s.phase, s.t)
	if not p.has("tip") or not p.has("base") or not ActStep.running():
		return
	if _left != (s.facing < 0):                       # he turned round: the weapon stays where it was, and comes after
		_left = not _left
		_turn = PI - _turn
	var lacks := wrapf(laid(p.hand, (p.tip as Vector2) - p.base).angle() - _turn, -PI, PI)
	var strikes: bool = s.phase == "active" and _who.get("st") == "attack"
	_turn = wrapf(_turn + (lacks if strikes or not _known else clampf(lacks, -pace(), pace())), -PI, PI)
	_known = true
	var x := cos(_turn)
	_behind = x < 0.0 if absf(x) > 0.2 else _behind      # straight up or down it stays on its side: no flicker


## Radians that it turns in a step at most.
func pace() -> float:
	return deg_to_rad(float(book().arms.get(id, {}).get("pace", 45)))


## [fist, direction] in the picture that is shown, from the feet, looking right.
func _held() -> Array:
	var s := _skin.shown
	var p := _skin.sheet.points(s.clip, s.phase, s.t)
	return [p.hand, Vector2.from_angle(_turn)] if p.has("hand") and _known else []


## Where it points in the world.
func points() -> Vector2:
	return Vector2.from_angle(_turn) * Vector2(-1.0 if _left else 1.0, 1.0)


## Its end in the world, for the light of the blade and for tests.
func tip() -> Vector2:
	var held := _held()
	if held.is_empty():
		return _who.position
	var to: Vector2 = end(held[1])
	if _who.on_floor and held[0].y + to.y > 0.0 and to.y > 0.0:
		to *= clampf(-held[0].y / to.y, 0.0, 1.0)       # on its way past the ground: to the ground
	return _who.look_points_bare().feet + (held[0] + to) * Vector2(-1.0 if _left else 1.0, 1.0)


## A long one gives way to the ground: who stands on it holds it flatter, so that its tip never goes in. from: the fist, px from the feet.
func laid(from: Vector2, way: Vector2) -> Vector2:
	var at: Array = book().arms[id].at if book().arms.has(id) else []
	if at.is_empty() or not _who.on_floor:
		return way.normalized()
	var many := at.size()
	var k := posmod(roundi(way.angle() / TAU * many), many)
	var turns := 1 if way.x < 0.0 else -1             # the short way up, on the side where it is
	var tries := 0
	while tries < many / 3 and (int(at[k][3]) - int(at[k][5])) / grain() > -from.y + 1.5:      # its picture goes that far below the fist
		k = posmod(k + turns, many)
		tries += 1
	return way.normalized() if tries == 0 else Vector2.from_angle(k * TAU / many)


## For a picture that stands still, as the page of Remi Studio shows it: his picture with the weapon laid in. feet: where they are in it; p: the points of that picture, px.
## dots: how many dots a px of his picture has (SprSheet.grain); what comes back has as many.
static func stamp(his: Image, feet: Vector2i, p: Dictionary, weapon: String, ink: Array = [], dots: int = 1) -> Dictionary:
	if not book().arms.has(weapon) or not p.has("tip") or not p.has("hand"):
		return {"image": his, "feet": feet}
	var more := roundi(grain() / dots)
	if more > 1:                                   # his picture is coarser than the weapons: laid in as fine as they are, and back
		var fine := his.duplicate() as Image
		fine.resize(his.get_width() * more, his.get_height() * more, Image.INTERPOLATE_NEAREST)
		var both := stamp(fine, feet * more, p, weapon, ink, dots * more)
		var at: Vector2i = both.feet
		var left := posmod(-at.x, more)            # so that the dots of his picture fall on themselves again
		var above := posmod(-at.y, more)
		var size := Vector2i(ceili((both.image.get_width() + left) / float(more)), ceili((both.image.get_height() + above) / float(more)))
		var paper := Image.create_empty(size.x * more, size.y * more, false, Image.FORMAT_RGBA8)
		paper.blit_rect(both.image, Rect2i(Vector2i.ZERO, both.image.get_size()), Vector2i(left, above))
		paper.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
		return {"image": paper, "feet": (at + Vector2i(left, above)) / more}
	var sheet := art(ink)
	if not _pictures.has(sheet):
		_pictures[sheet] = sheet.get_image()
		(_pictures[sheet] as Image).convert(Image.FORMAT_RGBA8)
	var arms: Image = _pictures[sheet]
	var way: Vector2 = p.tip - p.base
	var g := grain()
	var laid := []                                 # [picture, where its corner is, from the feet]
	for one: Array in [[weapon, p.hand, way.angle()]] + ([[book().arms[weapon].other, p.hand_l, way.angle() + (0.55 if way.x >= 0.0 else -0.55)]] if book().arms[weapon].has("other") and p.has("hand_l") else []):
		var n: Array = book().arms[one[0]].at[posmod(roundi(one[2] / TAU * float(book().ways)), int(book().ways))]
		laid.append([Rect2i(n[0], n[1], n[2], n[3]), Vector2i(((one[1] as Vector2) * g).round()) - Vector2i(n[4], n[5])])
	var all := Rect2i(-feet, his.get_size())
	for one: Array in laid:
		all = all.merge(Rect2i(one[1], one[0].size))
	var out := Image.create_empty(all.size.x, all.size.y, false, Image.FORMAT_RGBA8)
	for k in range(laid.size() - 1, -1, -1):
		if k > 0 or way.x < 0.0:
			out.blend_rect(arms, laid[k][0], laid[k][1] - all.position)
	out.blend_rect(his, Rect2i(Vector2i.ZERO, his.get_size()), -feet - all.position)
	if way.x >= 0.0:
		out.blend_rect(arms, laid[0][0], laid[0][1] - all.position)
	var fist := Rect2i(Vector2i(((p.hand as Vector2) * g).round()) + Vector2i(FIST.position * g) + feet, Vector2i(FIST.size * g)).intersection(Rect2i(Vector2i.ZERO, his.get_size()))
	out.blend_rect(his, fist, fist.position - feet - all.position)
	return {"image": out, "feet": -all.position}


func _process(_delta: float) -> void:
	queue_redraw()
	top.queue_redraw()


func _draw() -> void:
	_lay(self, false)


func _draw_top() -> void:
	_lay(top, true)


func _lay(on: Node2D, before: bool) -> void:
	var held := _held()
	if held.is_empty() or not book().arms.has(id):
		return
	on.draw_set_transform(_skin.body.position, 0.0, Vector2(-1.0 if _skin.shown.facing < 0 else 1.0, 1.0))
	if back != "" and not before:
		var p := _skin.sheet.points(_skin.shown.clip, _skin.shown.phase, _skin.shown.t)
		var up: Vector2 = p.neck - p.hip
		_one(on, back, p.neck + up.normalized() * 6.0 + up.orthogonal().normalized() * 11.0, (-up).rotated(-0.28))      # across his back, the grip behind his shoulder
	var second: String = book().arms[id].get("other", "")
	if second != "" and not before:                    # the twin, in his far hand, a little behind the first
		var far: Dictionary = _skin.sheet.points(_skin.shown.clip, _skin.shown.phase, _skin.shown.t)
		if far.has("hand_l"):
			_one(on, second, far.hand_l, Vector2.from_angle(clampf(_turn + 0.55, -PI, PI) if not _behind else _turn - 0.55))
	if _behind != before:
		_one(on, id, held[0], held[1])
	if before:
		_fist(on, held[0])


func _one(on: Node2D, which: String, fist: Vector2, way: Vector2) -> void:
	var arm: Dictionary = book().arms[which]
	var n: Array = arm.at[posmod(roundi(way.angle() / TAU * float(book().ways)), int(book().ways))]
	var g := grain()
	var at := (fist * g).round() / g - Vector2(n[4], n[5]) / g
	var high: float = minf(n[3], (1.0 - at.y) * g) if _who.on_floor and which == id else float(n[3])      # what turns past the ground ends there
	if high > 0.0:
		on.draw_texture_rect_region(_art, Rect2(at, Vector2(n[2], high) / g), Rect2(n[0], n[1], n[2], high))


func _fist(on: Node2D, at: Vector2) -> void:
	var sheet := _skin.sheet
	var s := _skin.shown
	var frames: Array = sheet._of(sheet.clips, s.clip, s.phase)
	var n: Array = frames[sheet.which(s.clip, s.phase, s.t, frames.size())]
	var g := float(sheet.grain)
	var from := Rect2(Vector2(n[4], n[5]) + ((at + FIST.position) * g).round(), FIST.size * g).intersection(Rect2(0, 0, n[2], n[3]))
	if from.has_area():
		on.draw_texture_rect_region(sheet.texture, Rect2((from.position - Vector2(n[4], n[5])) / g, from.size / g), Rect2(from.position + Vector2(n[0], n[1]), from.size))
