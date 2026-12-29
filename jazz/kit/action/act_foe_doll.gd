class_name ActFoeDoll
extends RefCounted
## Placeholder pictures of the foes: each kind has its own outline, so it is known before it moves.


static func draw(f: ActFoe) -> void:
	var s := f.state()
	var w := f.size.x / f.tall               # drawn as a small one and shown as tall as it is
	var h := f.size.y / f.tall
	var big := Transform2D().scaled(Vector2.ONE * f.tall)
	f.draw_set_transform_matrix(big)
	var dir := float(f.facing)
	var body: Color = f.data.colour
	if s.flash or (f.st == "warn" and f.t / 3 % 2 == 0):
		body = Color.WHITE if s.flash else body.lightened(0.45)
	if f.st == "dead" and f.t / 2 % 2 == 0:
		return
	var dark := body.darkened(0.45)
	var squash := 1.0
	match f.st:
		"warn": squash = 1.0 - 0.18 * s.t
		"attack": squash = 1.12
		"fly", "stun": squash = 0.9
	var high := h * squash
	var wide := w / squash
	var lean := 0.0
	if f.st in ["fly", "dead"]:
		f.draw_set_transform_matrix(big * Transform2D(f.t * 0.25 * -dir, Vector2(0, -h * 0.5)) * Transform2D(0.0, Vector2(0, h * 0.5)))
	elif f.st == "down":
		high = h * 0.45
		wide = w * 1.25
	elif f.st == "attack":
		lean = dir * 2.0
	var step := sin(f.steps * 0.3) * 2.0 if absf(f.vel.x) > 0.1 and f.on_floor else 0.0
	match f.kind:
		"flyer":
			var flap := sin(f.steps * 0.45) * 7.0
			for side: float in [-1.0, 1.0]:
				f.draw_colored_polygon([Vector2(side * 3, -h * 0.6), Vector2(side * (w * 0.5 + 6), -h * 0.6 - flap), Vector2(side * (w * 0.5), -h * 0.3 - flap * 0.3), Vector2(side * 3, -h * 0.25)], dark)
			f.draw_circle(Vector2(lean, -h * 0.5), high * 0.5, body)
			_eyes(f, Vector2(lean + dir * 2, -h * 0.55), dir)
		"charger":
			_feet(f, w, step, dark)
			f.draw_colored_polygon([Vector2(-wide * 0.5 * dir, -3), Vector2(-wide * 0.45 * dir, -high * 0.8), Vector2(wide * 0.2 * dir + lean, -high), Vector2(wide * 0.5 * dir + lean, -high * 0.55), Vector2(wide * 0.45 * dir, -3)], body)
			f.draw_colored_polygon([Vector2(wide * 0.4 * dir + lean, -high * 0.75), Vector2(wide * 0.5 * dir + dir * 9 + lean, -high * 0.8), Vector2(wide * 0.45 * dir + lean, -high * 0.5)], Color("#efe6cf"))
			_eyes(f, Vector2(wide * 0.25 * dir + lean, -high * 0.7), dir)
		"jumper":
			f.draw_colored_polygon([Vector2(-wide * 0.6, 0), Vector2(-wide * 0.45, -high * 0.7), Vector2(0, -high), Vector2(wide * 0.45, -high * 0.7), Vector2(wide * 0.6, 0)], body)
			f.draw_rect(Rect2(-wide * 0.6, -3, wide * 1.2, 3), dark)
			_eyes(f, Vector2(dir * 2, -high * 0.6), dir)
		_:
			_feet(f, w, step, dark)
			f.draw_rect(Rect2(-wide * 0.5 + lean, -high, wide, high - 3), body)
			f.draw_rect(Rect2(-wide * 0.5 + lean, -high * 0.35, wide, 3), dark)
			_eyes(f, Vector2(dir * wide * 0.2 + lean, -high * 0.75), dir)
			match f.kind:
				"shooter":
					f.draw_rect(Rect2(dir * wide * 0.5 - (0.0 if dir > 0 else 8.0) + lean, -h * 0.6 - 2, 8, 4), Color("#c9cfda"))
				"shield":
					var out := 0.0 if f.st in ["move", "warn", "sleep"] else -6.0
					f.draw_rect(Rect2(dir * (wide * 0.5 + out) - (0.0 if dir > 0 else 5.0), -h - 1, 5, h), Color("#dfe9f7"))
					f.draw_rect(Rect2(dir * (wide * 0.5 + out) - (-1.0 if dir > 0 else 4.0), -h * 0.65, 3, h * 0.3), dark)
				"walker":
					f.draw_colored_polygon([Vector2(-4 + lean, -high), Vector2(lean, -high - 5), Vector2(4 + lean, -high)], dark)
					if f.st == "attack":
						f.draw_colored_polygon([Vector2(dir * w * 0.5, -h * 0.8), Vector2(dir * (w * 0.5 + 14), -h * 0.45), Vector2(dir * w * 0.5, -h * 0.15)], Color("#ffe9d0"))
	f.draw_set_transform_matrix(big)
	if f.st == "dizzy":
		for i in 3:
			var a := f.steps * 0.12 + TAU * i / 3.0
			f.draw_rect(Rect2(Vector2(cos(a) * w * 0.6, -h - 5 + sin(a) * 2.0).round(), Vector2(2, 2)), Color("#ffe27a"))


static func _feet(f: ActFoe, w: float, step: float, colour: Color) -> void:
	f.draw_rect(Rect2(-w * 0.4 + step, -3, 5, 3), colour)
	f.draw_rect(Rect2(w * 0.4 - 5 - step, -3, 5, 3), colour)


static func _eyes(f: ActFoe, at: Vector2, dir: float) -> void:
	at = at.round()
	for side: float in [-2.0, 2.0]:
		if f.st in ["dizzy", "dead", "stun"]:
			f.draw_rect(Rect2(at + Vector2(side - 1, 0), Vector2(2, 1)), Color("#1a1020"))
		else:
			f.draw_rect(Rect2(at + Vector2(side - 1, -1), Vector2(2, 3)), Color.WHITE)
			f.draw_rect(Rect2(at + Vector2(side - (0.0 if dir > 0 else 1.0), 0), Vector2(1, 2)), Color("#1a1020"))
