class_name FxStage
extends Node
## A plain room for tests and films of the feel kit: the stand-in hero, dressed with one line, and up to three foes in his reach.
##   kit/look/film.sh slash_1 dash stage=res://kit/feel/tests/fx_stage.gd      (bare: the same without the kit, for a "before")

static var bare: bool = false

var view := ActPixelView.new(Vector2i(480, 270))
var hero: FxDummy
var feel: FxFeel
var foes: Array[ActFoe] = []
var camera := ActCamera.new()
var many: int = 1                      # foes
var ahead: int = 58                    # px to the first one
var style := FxStyle.new()


static func room() -> Array[String]:
	var out: Array[String] = []
	for y in 17:
		out.append("#" + "%s" % ("#" if y in [0, 15, 16] else ".").repeat(58) + "#")
	out[14] = "#" + ".".repeat(16) + "P" + ".".repeat(41) + "#"
	return out


func look_for(move: String) -> void:
	ahead = 400 if move in ["idle", "run", "turn", "stop", "jump", "dash"] else (96 if move == "great" else 58)


func _ready() -> void:
	add_child(view)
	ActStep.reset()
	var map := ActMap.make(room())
	view.world.add_child(map)
	hero = hero if hero != null else FxDummy.make()
	hero.add_to_group("look")
	for i in many:
		var foe := ActFoe.make("walker", {"hp": 40, "speed": 0.0, "rest": 9999, "touch": false}).scaled(2.4)
		FxEvents.give(foe)
		foes.append(foe)
		view.world.add_child(foe)
		foe.place(map.spawn("P") + Vector2(ahead + i * 14, 0))
		foe.rest_left = 9999
	if not bare:
		FxEvents.give(hero)
		feel = FxFeel.wear(hero, style)
	view.world.add_child(hero)
	hero.place(map.spawn("P"))
	view.world.add_child(ActJuice.new())
	view.world.add_child(camera)
	camera.follow(hero)
