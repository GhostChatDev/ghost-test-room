extends TestKit
## ActPixelView.fills on a real screen: small pixels stay sharp in a window that has no whole number of them, and nothing is mixed where there is one.
## It starts itself again in a program that draws (needs xvfb-run); a machine without it checks nothing here and says so.


func run() -> void:
	if DisplayServer.get_name() != "headless":
		await _seen()
		return
	if OS.execute("sh", ["-c", "command -v xvfb-run"]) != 0:
		print("NOT CHECKED: no xvfb-run here, so the filled picture was not looked at")
		check(OS.get_environment("GITHUB_ACTIONS") == "" or OS.get_name() == "macOS", "the build machine must have xvfb-run, or nobody looks at it")
		return
	for window: String in ["1280x720", "1920x1080"]:
		var said := []
		OS.execute("xvfb-run", ["-a", "-s", "-screen 0 1920x1080x24", OS.get_executable_path(), "--path", ProjectSettings.globalize_path("res://"), "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--resolution", window, "-s", get_script().resource_path], said, true)
		print(said[0])
		check("RESULT: PASS" in said[0] and not "ERROR" in said[0] and not "FAIL:" in said[0], "%s: well" % window)


## White and black columns of one pixel, the hardest picture there is.
func _seen() -> void:
	var view := ActPixelView.new(Vector2i(480, 270))
	view.fills = true
	root.add_child(view)
	var im := Image.create_empty(480, 270, false, Image.FORMAT_RGB8)
	for x in range(0, 480, 2):
		im.fill_rect(Rect2i(x, 0, 1, 270), Color.WHITE)
	var stripes := Sprite2D.new()
	stripes.centered = false
	stripes.texture = ImageTexture.create_from_image(im)
	view.world.add_child(stripes)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var shown := root.get_texture().get_image()
	var n := shown.get_width() / 480.0
	var mixed := 0
	var wrong := 0
	for x in shown.get_width():
		var light := shown.get_pixel(x, shown.get_height() / 2).r
		if light > 0.02 and light < 0.98:
			mixed += 1
		elif (light > 0.5) != (int((x + 0.5) / n) % 2 == 0):
			wrong += 1
	check(shown.get_pixel(0, shown.get_height() - 1).r > 0.5 and wrong == 0, "from edge to edge, each column in its place: %d wrong of %d" % [wrong, shown.get_width()])
	check(mixed == 0 if n == roundf(n) else mixed <= 480, "%d columns of the window are a mix of two" % mixed)
