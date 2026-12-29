extends RefCounted
## The camera of SprBake: it alone in this kit needs 3D. Call SprBake.shoot, not this.


## Every frame twice, once in its plain colours and once as shape and distance.
static func shoot(tree: SceneTree, body: Node3D, pose: Callable, j: Dictionary) -> Array[SprInk.Raw]:
	var scale: int = j.small_pixels
	var px_m: float = j.height_px / float(j.body_m)
	var half := ceili(j.reach * j.height_px)
	var below := ceili(j.height_px * 0.45)
	var above := ceili(j.height_px * 1.75)
	var size := Vector2i(half * 2, below + above)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = size * scale
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	view.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size.y / px_m
	var away := 6.0
	camera.near = 0.1
	camera.far = away * 2.0
	view.add_child(camera)
	view.add_child(body)
	tree.root.add_child(view)
	camera.make_current()
	var shape := ShaderMaterial.new()
	shape.shader = load("res://kit/sprite/spr_shape.gdshader")
	shape.set_shader_parameter("near_m", away - 4.0)
	shape.set_shader_parameter("span_m", 8.0)
	var out: Array[SprInk.Raw] = []
	for name: String in j.views:
		# From the right side of the body its -Z is the right side of the picture.
		camera.basis = SprBake.looks_from(j.views[name])
		# The feet are drawn exactly on a corner between four big pixels, `below` pixels above the lower edge.
		camera.position = camera.basis.z * away + camera.basis.y * (size.y * 0.5 - below) / px_m
		for clip: String in j.clips:
			for phase: String in j.clips[clip]:
				var spec: Variant = j.clips[clip][phase]
				for t in SprBake.places_in(body, clip, phase, spec):
					pose.call(clip, phase, t)
					for i in 2:
						await tree.process_frame     # the skin of a posed body follows one step later
					var paint := await _picture(tree, view)
					var kept := _dress(body, shape)
					var form := await _picture(tree, view)
					for m: GeometryInstance3D in kept:
						m.material_override = kept[m]
					var raw := _cut(paint, form, scale, Vector2i(half, above))
					raw.clip = clip if name == "" else clip + "_" + name
					raw.phase = phase
					raw.t = t
					out.append(raw)
	view.queue_free()
	return out


static func _picture(tree: SceneTree, view: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


static func _dress(body: Node, material: Material) -> Dictionary:
	var kept := {}
	for m: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
		kept[m] = m.material_override
		m.material_override = material
	return kept


static func _cut(paint: Image, form: Image, scale: int, feet: Vector2i) -> SprInk.Raw:
	var used := paint.get_used_rect()
	var from := Vector2i(used.position.x / scale, used.position.y / scale)
	var to := Vector2i(ceili(float(used.end.x) / scale), ceili(float(used.end.y) / scale))
	var raw := SprInk.Raw.new()
	raw.scale = scale
	raw.size = (to - from).max(Vector2i.ONE)
	raw.pivot = feet - from
	var region := Rect2i(from * scale, raw.size * scale)
	raw.paint = paint.get_region(region).get_data()
	raw.shape = form.get_region(region).get_data()
	return raw
