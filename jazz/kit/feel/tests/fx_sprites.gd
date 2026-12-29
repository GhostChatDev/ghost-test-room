class_name FxSprites
extends FxDummy
## Stand-in for tests: a hero made of two pictures, the body and his front arm with the weapon, that he makes late, in _ready.
##   stage.hero = FxDummy.make(Vector2.ZERO, FxSprites.new())      new(true): the arm hangs on the body

var pictures: Array[Sprite2D] = [Sprite2D.new(), Sprite2D.new()]
var nested: bool


func _init(arm_on_body: bool = false) -> void:
	super()
	nested = arm_on_body


func _ready() -> void:
	add_child(pictures[0])
	(pictures[0] as Node if nested else self as Node).add_child(pictures[1])


func look_body() -> CanvasItem:
	return pictures[0]


func look_over() -> CanvasItem:
	return pictures[1]
