class_name LookTrace
extends RefCounted
## path.png: the body as an onion skin where it was in the world, the way of blade tip, hand and feet with one dot for each step,
## the smear under them, and the feet as a strip: one row for each step. A foot that stands draws an upright line there.

const ROW: float = 3.0                 # px, of the strip of the feet
const HAND := Color("#ffe27a")
const FEET := Color("#9af0a0")


static func path(tree: SceneTree, r: LookReel) -> Image:
	var box := Rect2(r.place(0, "root") - r.at / r.zoom, Vector2(r.cell) / r.zoom)
	for i in r.steps.size():
		box = box.merge(Rect2(r.place(i, "root") - r.at / r.zoom, Vector2(r.cell) / r.zoom))
	var s := minf(LookPaper.WIDE / box.size.x, 640.0 / box.size.y)
	s = minf(floorf(s) if s >= 1.0 else s, 6.0)
	var strip := r.steps.size() * ROW + 24.0
	var size := Vector2i(maxi(int(box.size.x * s), 700), int(box.size.y * s + strip) + LookPaper.HEAD)
	return await LookPaper._on(tree, size, Color("#2b3240"), func(p: LookPaper) -> void:
		var to := func(w: Vector2) -> Vector2: return (w - box.position) * s + Vector2(0, LookPaper.HEAD)
		_onion(p, r, to, s)
		_way(p, r, "feet", to, FEET, 2.0)
		_way(p, r, "hand", to, HAND, 2.5)
		_way(p, r, "tip", to, Color.WHITE, 4.0)
		_soles(p, r, to, s, box.size.y * s + LookPaper.HEAD + 14.0)
		p.draw_rect(Rect2(0, 0, size.x, LookPaper.HEAD), LookPaper.INK)
		p._say(Vector2(6, 21), r.title + "   way of the tip (colour of the phase), hand (yellow), feet (green): one dot a step", LookPaper.PALE, 14))


## The rest pose, the wind-up and the way back in the colour of their phase, the blow itself in its own colours on top.
static func _onion(p: LookPaper, r: LookReel, to: Callable, s: float) -> void:
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if r.zoom >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	var body := func(i: int, tone: Color, sheet: String = "body") -> void:
		if i >= 0 and i < r.steps.size():
			p.draw_texture_rect_region(r.sheets[sheet], Rect2(to.call(r.place(i, "root") - r.at / r.zoom), Vector2(r.cell) / r.zoom * s), r.region(i), tone)
	body.call(r.first - 1, Color(0.8, 0.85, 1.0, 0.30))
	body.call(r.first + int(r.facts.all_steps) * 2 / 3, Color(0.4, 0.7, 1.6, 0.35))
	if r.facts.windup.get("step", -1) > 0:
		body.call(r.first + int(r.facts.windup.step) - 1, Color(1.6, 1.0, 0.4, 0.5))
	for i in r.steps.size():
		if r.steps[i].phase == "active" and not r.steps[i].frozen:
			body.call(i, Color(1.0, 0.5, 0.9, 0.3), "smear")
	body.call(r.anchor(), Color(1, 1, 1, 0.9))


static func _way(p: LookPaper, r: LookReel, id: String, to: Callable, colour: Color, thick: float) -> void:
	for i in r.steps.size():
		if not r.has(i, id):
			continue
		var here: Vector2 = to.call(r.place(i, id))
		var tone: Color = LookPaper.PHASE.get(r.steps[i].phase, colour) if id == "tip" else colour
		if i > 0 and r.has(i - 1, id):
			p.draw_line(to.call(r.place(i - 1, id)), here, tone, thick * 0.6, true)
		p.draw_circle(here, thick, LookPaper.INK)
		p.draw_circle(here, thick - 1.0, tone)
		if id == "tip" and i >= r.first and (i - r.first) % 2 == 0 and not r.steps[i].frozen:
			p._say(here + Vector2(5, -4), str(i - r.first + 1), tone, 11)


## The floor under the feet, one row a step, from the top down.
static func _soles(p: LookPaper, r: LookReel, to: Callable, s: float, top: float) -> void:
	p._say(Vector2(6, top - 2), "feet on the floor, one row a step: upright = stands, slanted = slides", LookPaper.DIM, 12)
	for i in r.steps.size():
		for sole: Array in r.steps[i].soles:
			var x: float = to.call(Vector2(sole[0], 0)).x
			p.draw_rect(Rect2(x, top + 4 + i * ROW, maxf((sole[1] - sole[0]) * s, 2.0), ROW - 1.0), LookPaper.PHASE.get(r.steps[i].phase, FEET))
