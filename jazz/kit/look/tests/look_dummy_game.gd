extends Node2D
## A game for test_look_play.gd: a block that goes right as long as its bot holds the button; "far" is the word when it is past the middle.

var x: float = 0.0
var held: int = 0


static func play(game: Node, kind: String) -> void:
	game.set("held", 4 if kind == "good" else 0)


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED      # px of the window, whatever the project says


func _physics_process(_delta: float) -> void:
	x += held
	queue_redraw()


func look_mark() -> String:
	return "far" if x >= 160.0 else "near"


func look_over() -> bool:
	return x > 400.0


func _draw() -> void:
	draw_rect(Rect2(0, 0, 400, 200), Color.DARK_BLUE)
	draw_rect(Rect2(x, 80, 20, 20), Color.ORANGE)
