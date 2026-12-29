class_name LookPaper
extends Node2D
## Draws the pictures of a film: film.png, shape.png, path.png, pair.png. Needs a screen, for the letters.
##   var image: Image = await LookPaper.film(tree, reel)

const INK := Color("#14161c")
const PALE := Color("#e8eaf0")
const DIM := Color("#8b91a0")
const ICE := Color("#7fe3ff")
const PHASE: Dictionary = {"startup": Color("#f0a030"), "active": Color("#f04848"), "recovery": Color("#4a90e0"), "stun": Color("#b070e0"), "loop": Color("#7a8290"), "": Color("#7a8290")}
const WIDE: int = 1560                 # px, of a picture at most
const CELL: float = 220.0              # px, of one step, about
const HEAD: int = 34                   # px of the title line
const BAR: int = 15                    # px of the coloured line over a cell
const GAP: int = 4

var _what: Callable


func _draw() -> void:
	_what.call(self)


## Runs `what` (func(paper)) on an empty sheet of this size and gives the picture.
static func _on(tree: SceneTree, size: Vector2i, back: Color, what: Callable) -> Image:
	var v := SubViewport.new()
	v.size = size
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var ground := ColorRect.new()
	ground.color = back
	ground.size = size
	v.add_child(ground)
	var p := LookPaper.new()
	p._what = what
	v.add_child(p)
	tree.root.add_child(v)
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := v.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	v.queue_free()
	return image


func _say(at_: Vector2, text: String, colour: Color, height: int = 12) -> void:
	draw_string(ThemeDB.fallback_font, at_, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, colour)


## Whole squares for small pixels; a step is about CELL px wide.
static func _scale(r: LookReel) -> float:
	return minf(roundf(maxf(CELL / r.cell.x, 1.0)), 1.5 * CELL / r.cell.x)


static func _heading(r: LookReel) -> String:
	var parts: PackedStringArray = [r.title]
	for phase: String in ["startup", "active", "recovery", "stun", "frozen"]:
		if r.facts.steps_of.has(phase):
			parts.append("%s %d" % [phase, r.facts.steps_of[phase]])
	if r.facts.contact.get("hit", false):
		parts.append("hits in step %d, pose stands %d" % [r.facts.contact.step, r.facts.contact.held_steps])
	return "   ".join(parts)


## One step: coloured line with its number, picture, frame of ice while everyone stands still.
func _step(r: LookReel, i: int, at_: Vector2, s: float, kind: String) -> void:
	var step: Dictionary = r.steps[i]
	var box := Rect2(at_ + Vector2(0, BAR), Vector2(r.cell) * s)
	draw_rect(Rect2(at_, Vector2(box.size.x, BAR)), PHASE.get(step.phase, DIM))
	var n := i - r.first + 1
	_say(at_ + Vector2(3, 12), ("rest" if n < 1 else "%d %s" % [n, step.phase if step.phase != "loop" else ""]) + (" HIT" if i == r.anchor() and r.facts.contact.get("hit", false) else ""), INK, 12)
	if kind == "body":
		draw_rect(box, Color.WHITE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if r.zoom >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	draw_texture_rect_region(r.sheets[kind], box, r.region(i), Color.BLACK if kind == "body" else Color.WHITE)
	if step.frozen:
		draw_rect(box.grow(-1), ICE, false, 3.0)
		draw_rect(Rect2(at_ + Vector2(box.size.x - 46, 0), Vector2(46, BAR)), ICE)
		_say(at_ + Vector2(box.size.x - 43, 12), "FREEZE", INK, 11)


## Every step in rows.
static func film(tree: SceneTree, r: LookReel) -> Image:
	return await _rows(tree, r, "whole", 0)


## The same in black on white, and under each picture how much of the outline changed since the step before.
static func shape(tree: SceneTree, r: LookReel) -> Image:
	return await _rows(tree, r, "body", 16)


static func _rows(tree: SceneTree, r: LookReel, kind: String, below: int) -> Image:
	var s := _scale(r)
	var one := Vector2(r.cell) * s + Vector2(GAP, GAP + BAR + below)
	var cols := clampi(int(WIDE / one.x), 1, r.steps.size())
	var size := Vector2i(int(cols * one.x) + GAP, int(ceilf(float(r.steps.size()) / cols) * one.y) + HEAD)
	return await _on(tree, size, INK, func(p: LookPaper) -> void:
		p._say(Vector2(6, 21), _heading(r) + ("" if below == 0 else "   bar: part of the outline that changed"), PALE, 15)
		for i in r.steps.size():
			var at_ := Vector2(GAP + i % cols * one.x, HEAD + i / cols * one.y)
			p._step(r, i, at_, s, kind)
			if below > 0:
				var y := at_.y + BAR + r.cell.y * s
				var part: float = r.steps[i].change
				p.draw_rect(Rect2(at_.x, y + 2, one.x - GAP, below - 3), Color("#2a2e38"))
				p.draw_rect(Rect2(at_.x, y + 2, (one.x - GAP) * part, below - 3), Color("#f04848") if part > LookMeasure.LIMITS.jump else ICE if part > 0.0 else DIM)
				p._say(Vector2(at_.x + one.x - GAP - 32, y + below - 3), "%d%%" % roundi(part * 100), PALE, 11))


## Two films one above the other, laid together by the step that hits.
static func pair(tree: SceneTree, a: LookReel, b: LookReel) -> Image:
	var s := minf(_scale(a), _scale(b)) if is_equal_approx(a.zoom, b.zoom) else _scale(a)
	var cell := Vector2(a.cell).max(Vector2(b.cell))
	var one := cell * s + Vector2(GAP, GAP + BAR)
	var before := maxi(a.anchor(), b.anchor())
	var steps := before + maxi(a.steps.size() - a.anchor(), b.steps.size() - b.anchor())
	var cols := clampi(int(WIDE / one.x), 1, steps)
	var block := one.y * 2.0 + 14.0
	return await _on(tree, Vector2i(int(cols * one.x) + GAP, int(ceilf(float(steps) / cols) * block) + HEAD + 20), INK, func(p: LookPaper) -> void:
		p._say(Vector2(6, 21), "above: " + _heading(a), PALE, 14)
		p._say(Vector2(6, 41), "below: " + _heading(b), PALE, 14)
		for k in steps:
			for who in 2:
				var r: LookReel = [a, b][who]
				var i := k - before + r.anchor()
				if i >= 0 and i < r.steps.size():
					p._step(r, i, Vector2(GAP + k % cols * one.x, HEAD + 20 + k / cols * block + who * one.y), s, "whole"))
