class_name SprSkin
extends Node2D
## Dresses a hero or a foe in a sheet, in one line:
##   SprSkin.wear(hero, DrwBake.open("res://game/hero_body.gd", {"live": true}))
##   SprSkin.wear(foe, SprSheet.open("res://art/porter"))
## In every step it shows the picture of his state(), and before it the near arm and the weapon again if the sheet has them ("over"), so that
## live cloth can hang between the two. It tells him what the sheet knows: which clips there are, how long a stride is, how slowly he breathes.
## So whoever asks the actor - feel, sound, the motion viewer - gets true answers from ActBody.look_points(), look_body(), look_over().
## For everybody with set_skin(node) and state(): ActHero, ActFoe, ActBoss. His clips have the names of the action kit (ActClips, chapter 36);
## one the sheet lacks is named in a warning. That a hit flashes white is the work of FxFeel.

var sheet: SprSheet
var body := Sprite2D.new()             # all of him
var over := Sprite2D.new()             # near arm and weapon once more, hidden if the sheet has none
var strides: Dictionary = {}           # clip -> px in one round, clip -> {phase: steps}: what an ActBody asks its skin
var steps: Dictionary = {}
var shown: Dictionary = {}             # the state() of the last picture
var _who: Node2D


static func wear(who: Node2D, art: SprSheet) -> SprSkin:
	var skin := SprSkin.new()
	skin.name = "skin"
	skin.sheet = art
	skin.strides = art.strides
	skin.steps = art.steps
	skin._who = who
	who.call("set_skin", skin)
	skin.show_state(who.call("state"))
	return skin


func _init() -> void:
	add_child(body)
	add_child(over)


func has_clip(clip: String) -> bool:
	return sheet.has(clip)


## Called by the actor at the end of every step.
func show_state(state: Dictionary) -> void:
	shown = state
	sheet.show_on(body, state.clip, state.phase, state.t, state.facing < 0)
	sheet.show_over(over, state.clip, state.phase, state.t, state.facing < 0)


## Where hand, tip, neck, foot_l ... are in the picture that is shown, in world px, and "feet", where he stands. An old sheet knows only the feet.
func look_points() -> Dictionary:
	return points_of(shown)


## The same for a state() that is not drawn yet: in the step in which a blow lands the rules ask before the picture is there.
func points_of(state: Dictionary) -> Dictionary:
	var feet: Vector2 = _who.call("drawn_at") if _who.has_method("drawn_at") else _who.global_position
	var out := {"feet": feet}
	var there := sheet.points(state.clip, state.phase, state.t)
	for id: String in there:
		out[id] = feet + there[id] * Vector2(state.facing, 1)
	return out


func look_body() -> CanvasItem:
	return body


func look_over() -> CanvasItem:
	return over if not sheet.over.is_empty() else null


## The light of the blade, if something that hangs on him draws one (FxFeel).
func look_smear() -> CanvasItem:
	for part in _who.get_children():
		if part.get("trail") is CanvasItem:
			return part.get("trail")
	return null
