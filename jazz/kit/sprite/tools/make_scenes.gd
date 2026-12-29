extends SceneTree
## Paints the backgrounds and tiles of all places into kit/sprite/scenes. No screen needed. From proof/arcade:
##   godot --headless -s kit/sprite/tools/make_scenes.gd -- [places]       then: godot --headless --import


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(SprTiles.FOLDER)
	for place in SprScene.names():
		if wanted.is_empty() or wanted.has(place):
			for view in SprScene.SIZES:
				var start := Time.get_ticks_msec()
				SprScene.paint(place, view).save_png(SprScene.file(place, view))
				print("%s %s: %d ms" % [place, view, Time.get_ticks_msec() - start])
			SprTiles.paint(place).save_png("%s%s_tiles.png" % [SprTiles.FOLDER, place])
	quit()
