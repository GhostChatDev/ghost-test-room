class_name FxSquash
extends RefCounted
## Squash and stretch by whole rows of pixels: a landing takes a few rows from the body for some steps, a jump gives it a few. What it loses in
## height it gets in width, and the feet stay where they are. Rows, not percent: so a drawn body stays a drawn body and does not turn to mush.
##   squash.play("land", 3)      squash.step([body, arm], feet, high, 1.0)  in every step      Only the picture: box and rules do not know it.
## All pictures of the hero are changed as one. They are nodes of their own below him (SprActor, a Sprite2D, set_skin), none below another one.
## A hero who draws himself in draw_shape() has to do it there.

## Rows for each step, of a body of 60 px.
const PLAYS: Dictionary = {
	"jump": [[3, 4, 3, 2, 1, 1]],
	"dash": [[-3, -3, -2, -1]],
	"dash_end": [[1, 1]],
	"hurt": [[-3, -2, -1]],
	"land": [[-1, -1], [-3, -3, -2, -1], [-5, -5, -4, -2, -1, 1], [-7, -7, -6, -5, -3, -1, 1, 1]],
}

var rows: int = 0                      # now; below 0: pressed together
var tall: float = 1.0
var _left: Array[int] = []
var changed: Dictionary = {}           # picture -> how it is drawn now, in the px of who it hangs on


func play(what: String, weight: int = 1) -> void:
	var all: Array = PLAYS[what]
	_left = []
	for r: int in all[clampi(weight, 1, all.size()) - 1]:
		_left.append(roundi(r * tall))


## The change of the picture: `high` px of the body, in the px of who the body hangs on.
static func shape(by: int, high: float, feet: Vector2) -> Transform2D:
	var k := (high + by) / high
	return Transform2D(Vector2(1.0 / k, 0), Vector2(0, k), feet - Vector2(feet.x / k, feet.y * k))


func step(pictures: Array, feet: Vector2, high: float, much: float) -> void:
	if ActStep.running():
		rows = roundi((_left.pop_front() if not _left.is_empty() else 0) * much)
	for item: Variant in changed:
		if is_instance_valid(item) and (rows == 0 or not item in pictures):
			RenderingServer.canvas_item_set_transform(item.get_canvas_item(), item.get_transform())
	changed = {}
	for item: CanvasItem in pictures if rows != 0 else []:
		var on := item.get_parent() as CanvasItem
		changed[item] = shape(rows, high, on.get_global_transform().affine_inverse() * feet if on != null else feet) * item.get_transform()
		RenderingServer.canvas_item_set_transform(item.get_canvas_item(), changed[item])
