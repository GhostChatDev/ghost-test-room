extends Node3D
## A body with nothing to hold a thing with, to see that the bake says so.


static func build(_look: Dictionary) -> Node3D:
	return (load("res://kit/sprite/tests/spr_fist.gd") as GDScript).new()
