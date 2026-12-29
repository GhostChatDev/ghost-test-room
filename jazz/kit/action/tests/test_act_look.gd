extends TestKit
## Who asks an actor for his picture gets an answer: from his skin if it knows, else the nearest thing.


class Knows extends Node2D:
	func look_points() -> Dictionary:
		return {"feet": Vector2(1, 2), "hand": Vector2(3, 4)}


class Bare extends Node2D:
	pass


func run() -> void:
	var hero := ActHero.new()
	root.add_child(hero)
	hero.place(Vector2(40, 50))
	check(hero.look_body() == hero and hero.look_over() == null and hero.look_smear() == null and hero.look_points() == {"feet": Vector2(40, 50)}, "without a skin he is his own picture and knows his feet")
	var bare := Bare.new()
	hero.set_skin(bare)
	check(hero.look_body() == bare and hero.look_points() == {"feet": Vector2(40, 50)}, "a skin that says nothing is the body")
	hero.set_skin(Knows.new())
	check(hero.look_points().hand == Vector2(3, 4), "a skin that knows is asked")
	hero.free()
