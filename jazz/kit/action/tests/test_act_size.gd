extends TestKit
## The size of the picture is a setting of the game: 320 x 180, 480 x 270, or HD, where camera and actors move smoothly.

const LINE: int = 150                # tiles of the floor
const SPEED: float = 2.3             # px a step

var view: ActPixelView
var cam: ActCamera
var body: ActBody


func run() -> void:
	root.size = Vector2i(1366, 768)
	await frames(2)
	await _test_sizes()
	await _test_same_rules()
	await _test_smooth()
	await _test_rooms()
	await _test_fills()


func _open(size: Vector2i) -> void:
	view = ActPixelView.new() if size == Vector2i.ZERO else ActPixelView.new(size)
	root.add_child(view)
	var line := ".".repeat(LINE)
	var lines: Array = []
	for i in 20:
		lines.append(line)
	for i in 12:
		lines.append("#".repeat(LINE))
	view.world.add_child(ActMap.make(lines, 64))
	body = ActBody.new()
	view.world.add_child(body)
	body.place(Vector2(3000, 1280))
	cam = ActCamera.new()
	view.world.add_child(cam)
	cam.follow(body)
	await frames(2)


func _close() -> void:
	view.free()
	await frames(1)


func _walk(n: int) -> void:
	for i in n:
		body.vel.x = SPEED
		body.move(Vector2(SPEED, 0.0))
		body.show_picture()
		await physics_frame


func _test_sizes() -> void:
	for size: Vector2i in [Vector2i.ZERO, Vector2i(480, 270), Vector2i(1920, 1080), Vector2i.ZERO]:
		await _open(size)
		var want := ActPixelView.SIZE if size == Vector2i.ZERO else size
		check(view.small.size == want and cam.size == want and cam.view().size == want and ActWorld.view().size == want, "%s: picture, camera and world agree" % want)
		check(cam.smooth == (want.y == 1080) and view.small.snap_2d_transforms_to_pixel == not cam.smooth, "%s: %s" % [want, "smooth" if cam.smooth else "whole pixels"])
		await _walk(90)
		near((body.drawn_at().y - cam.position.y) / want.y, 0.644, 0.01, "%s: the feet stand at the same height of the picture" % want)
		near((body.drawn_at().x - cam.position.x) / want.x, 0.5 - 28.0 / 320.0, 0.01, "%s: it looks ahead by the same part" % want)
		await _close()
	var full := Vector2i(1920, 1080)
	check(ActPixelView.scale_for(full, Vector2i(480, 270)) == 4 and ActPixelView.scale_for(Vector2i(1280, 720), Vector2i(480, 270)) == 2 and ActPixelView.scale_for(full) == 6, "480 x 270 is shown 4 times on a full HD screen, 2 times in 1280 x 720")
	await _open(full)
	near(view._picture.size.x * view.get_viewport().get_screen_transform().get_scale().x, minf(view.get_window().size.x, view.get_window().size.y * 16.0 / 9.0), 1.0, "a smooth picture fills the window")
	await _close()


## The size is a matter of the picture: whoever walks and jumps gets to the same pixel.
func _test_same_rules() -> void:
	var ends: Array[Vector2] = []
	for size: Vector2i in [Vector2i.ZERO, Vector2i(1920, 1080)]:
		await _open(size)
		await _walk(77)
		ends.append(body.position)
		check(body.position == body.position.round(), "%s: the rules stay on whole pixels" % cam.size)
		await _close()
	check(ends[0] == ends[1], "the same way in both: %s" % [ends])


## What the eye sees at 2.3 px a step: a post in the world must pass by evenly. On whole pixels it goes 2, 2, 3, 2 ...
func _test_smooth() -> void:
	for size: Vector2i in [Vector2i(480, 270), Vector2i(1920, 1080)]:
		await _open(size)
		await _walk(120)
		var ways: Array[float] = []
		var stands := 0.0
		var last := cam.position.x
		var hero := body.drawn_at().x - cam.position.x
		for i in 60:
			await _walk(1)
			ways.append(cam.position.x - last)
			last = cam.position.x
			stands = maxf(stands, absf(body.drawn_at().x - cam.position.x - hero))
		var uneven: float = ways.max() - ways.min()
		check(uneven < 0.01 if cam.smooth else ways.all(func(w: float) -> bool: return w == roundf(w)), "%s: the world passes by %s (%.2f to %.2f px a step)" % [size, "evenly" if cam.smooth else "in whole pixels", ways.min(), ways.max()])
		check(stands < 0.01, "%s: and the hero stands still on the picture" % size)
		await _close()


func _test_rooms() -> void:
	await _open(Vector2i(1920, 1080))
	cam.rooms = [Rect2i(0, 0, 3200, 2048), Rect2i(3200, 0, 3200, 2048)]
	body.place(Vector2(3180, 1280))
	cam.follow(body)
	check(cam.view().end.x == 3200, "a room holds an HD camera: it ends at %s" % cam.view().end)
	await _walk(20)
	await frames(ActCamera.ROOM_STEPS + 4)
	check(cam.view().position.x == 3200 and cam.room == 1, "and it slides into the next one: from %s" % cam.view().position)
	await _close()
	ActStep.reset()


## 480 x 270 has no whole number of pixels in 1280 x 720: 44 % of the window is dark there without this.
func _test_fills() -> void:
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1024, 768), Vector2i(1920, 1080)]:
		root.size = window
		await _open(Vector2i(480, 270))
		var one := _part()
		view.fills = true
		await frames(1)
		var all := _part()
		check(all > 0.99 and all >= one, "%s: the picture goes from side to side: %d %%, by whole pixels %d %%" % [window, all * 100, one * 100])
		view.fills = false
		check(is_equal_approx(_part(), one) and view._picture.material == null, "%s: and back" % window)
		await _close()
	root.size = Vector2i(1366, 768)


## How much of the window the picture covers, of its width or height, whichever is more.
func _part() -> float:
	var px := view._picture.size * view.get_viewport().get_screen_transform().get_scale() / Vector2(view.get_window().size)
	return maxf(px.x, px.y)
