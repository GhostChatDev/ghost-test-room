class_name FxWet
extends ColorRect
## Wet ground: a strip that shows upside down what stands over its upper edge, hero, blade light and lamps, in rows that waver with the wind.
##   room.add_child(FxWet.make(Rect2(x, floor_y, width, 20)))          last in the room, so that it sees everybody
## Costs one read of the finished picture for all strips together. FxFeel.off("wet") hides it.

const STEP: int = 5                    # it wavers every so many steps


static func make(where: Rect2, tone: Color = Color(0.45, 0.62, 0.85), shine: float = 0.5) -> FxWet:
	var w := FxWet.new()
	w.position = where.position
	w.size = where.size
	w.z_index = 35                     # after the actors, before the sparks
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("fx_wet.gdshader")
	m.set_shader_parameter("tone", tone)
	m.set_shader_parameter("shine", shine)
	m.set_shader_parameter("deep", where.size.y)
	w.material = m
	return w


func _physics_process(_delta: float) -> void:
	visible = not FxFeel.is_off("wet")
	var t := Engine.get_physics_frames()
	if visible and t % STEP == 0 and not ActJuice.calm:
		(material as ShaderMaterial).set_shader_parameter("clock", t * 0.06)
		(material as ShaderMaterial).set_shader_parameter("waver", 1.0 + absf(FxWind.at(position.x + size.x * 0.5)))
