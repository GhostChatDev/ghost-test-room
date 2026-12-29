class_name LookShot
extends RefCounted
## One step of a filmed move: what was drawn and what was asked. All pictures have the same size; the root of the body
## (the place between its feet) lies in each of them on LookMeasure.origin.

var phase: String = ""               # startup, active, recovery, stun, loop; "" = nobody knows
var frozen: bool = false             # everyone stood still in this step
var root: Vector2 = Vector2.ZERO     # world px
var points: Dictionary = {}          # name -> world px: tip, hand, feet, loose_...
var frame: String = ""               # name of the drawn picture, "" = unknown
var body: Image                      # the body alone on nothing
var whole: Image                     # everything, as the player sees it
var foe: Image                       # the foe alone; null = no foe
var smear: Image                     # effects alone on nothing; null = nobody looked
var smear_by: String = ""            # who says what the smear is
var dressed: Image                   # the body with what hangs on it and may be the smear; null = nothing is drawn there now
var sounds: Array[String] = []       # that began in this step
var shake: float = -1.0              # px at 180 lines that the picture is pushed; -1 = nobody can say
var sparks: int = -1                 # pieces in the air; -1 = nobody can say
var weight: int = 0                  # of a hit that landed in this step, 1..4; 0 = none
var heard: bool = true               # false = nobody counts the sounds here
