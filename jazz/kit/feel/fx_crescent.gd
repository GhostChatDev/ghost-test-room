class_name FxCrescent
extends Node2D
## The great round of a signature blow, for the one moment of a fight that everybody shall remember: a crescent of light as large as the hero,
## with a thin line and notches round it, like a dial. It hangs behind the actors, stands while the hit holds the time, then goes out from its
## tail. FxTrail is the light of every blow; this one is for one blow in a whole fight.
##   FxCrescent.hang(hero.get_parent(), hero.position - Vector2(0, 36), {"dir": hero.facing, "reach": 74, "notches": 12})
## Words, all optional: dir 1 or -1; reach: px from its middle to its edge; wide: px of light at its thickest; notches: of a whole turn, 0 = none;
## from, to: where tail and tip are, in turns (0 ahead, -0.25 above, -0.5 behind); lasts: steps after the freeze; ramp: five colours (FxStyle).

const LIGHT: Shader = preload("res://kit/feel/fx_crescent.gdshader")
const USUAL: Dictionary = {"reach": 74.0, "wide": 30.0, "notches": 12.0, "from": -0.62, "to": 0.05}

var gone: float = 0.0                  # how much of it is out, 0..1
var _lasts: int = 16
var _reach: float = 0.0


static func hang(on: Node, middle: Vector2, words: Dictionary = {}) -> FxCrescent:
	var c := FxCrescent.new()
	c.position = middle.round()
	c.scale.x = words.get("dir", 1)
	c.z_index = -1
	c._lasts = words.get("lasts", 16)
	c._reach = float(words.get("reach", USUAL.reach)) + 12.0
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.set_shader_parameter("size", c._reach)
	for w: String in USUAL:
		m.set_shader_parameter(w, float(words.get(w, USUAL[w])))
	m.set_shader_parameter("ramp", words.get("ramp", FxStyle.ramp(["0f3a52", "23808a", "6fd3be", "c8fbe2", "ffffff"])))
	c.material = m
	on.add_child(c)
	return c


func _physics_process(_delta: float) -> void:
	if not ActStep.running():
		return
	gone += 1.0 / _lasts
	material.set_shader_parameter("gone", gone)
	if gone >= 1.0:
		queue_free()


func _draw() -> void:
	draw_texture_rect(_white(), Rect2(-_reach, -_reach, _reach * 2.0, _reach * 2.0), false)


static var _px: ImageTexture           # a rect without a picture has no UV
static func _white() -> ImageTexture:
	if _px == null:
		var i := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		i.fill(Color.WHITE)
		_px = ImageTexture.create_from_image(i)
	return _px
