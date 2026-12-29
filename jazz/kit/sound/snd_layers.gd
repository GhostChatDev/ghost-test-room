class_name SndLayers
extends Node
## The sound of the feel. One line, and every step, jump, blow and landing of an actor sounds, each made of layers:
##   SndLayers.listen(hero)                                      hears the signal moved(what, how) of any node (contract "Events")
##   SndLayers.listen(foe, {"as": "foe"})                         what it is made of: `material` in its data, or in this style
##   SndLayers.play("hit", {"weight": 3, "material": "metal"}, position)                                       by hand
## Style, all of it optional: as, material, ground (wins over the one in `how`), blade ("" = no edge that sings), size (2.0 = a giant,
## deeper), db, and any line of TABLE in your own words: SndLayers.listen(hero, {"land_4": "thud_4 +2 | rubble -6", "step": "foot_wet"}).
## Words for grounds and materials: GROUNDS, MATERIALS and SAME. An unknown word sounds like stone, and is told once. An own ground is
## one line: SndLayers.add("foot_carpet", stream), an own material two: "on_bone_1" for light blows and "on_bone_2" for heavy ones.
##
## A line: layers with | between them. "part", then if you like "-4" dB, "x0.9" pitch, "@3" steps later. Parts: SndParts, own ones
## with add(), or an effect of SndFx. {material}, {ground}, {blade} are filled in, and {floor}: the ground as something that is struck.
## The most exact line wins: "hit_cloth_3" before "hit_3" before "hit"; for feet "land_grass_4" before "land_soft_4" before "land_4".
## A sound is never the same twice: another brother of each part, a little other pitch. A few at a time (MOST), and the strongest blow wins.

const TABLE: Dictionary = {
	"step": "foot_{ground}",
	"start": "scuff -3 | foot_{ground} +1",
	"turn": "scuff | cloth",
	"skid": "scrape | cloth_big -4",
	"skid_soft": "scuff +2 | foot_{ground} +5 | foot_{ground} +3 @6 | cloth_big -4",
	"jump": "push | foot_{ground} +2 | cloth",
	"jump_wall": "push x1.12 | foot_{ground} +4 | scuff",
	"jump_air": "puff | cloth_big -2",
	"apex": "cloth -6",
	"land_1": "foot_{ground} +1 | thud_1 | cloth -2",
	"land_2": "thud_2 | foot_{ground} +3 | cloth_big -4",
	"land_3": "thud_3 | foot_{ground} +5 | scuff +2 @2 | cloth_big",
	"land_4": "thud_4 | crack_2 -5 | on_{floor}_2 -5 @1 | cloth_big +2 | tail_3",
	"land_soft_3": "body_3 -2 | foot_{ground} +6 | scuff +2 @2 | cloth_big",                          # a thud has little stones in it
	"land_soft_4": "body_4 -1 | foot_{ground} +9 | foot_{ground} +5 @4 | cloth_big +2 | tail_3",
	"dash": "rush | foot_{ground} +2 | cloth_big",
	"dash_end": "scuff -1 | cloth -2",
	"wind": "cloth",
	"wind_3": "cloth_big",
	"wind_4": "cloth_big +2 | scuff",
	"swing_1": "air_1 | {blade} -3",
	"swing_2": "air_2 | {blade}",
	"swing_3": "air_3 | {blade} +1 x0.85",
	"swing_4": "air_4 | {blade} +3 x0.7",
	"hit_1": "crack_1 | body_1 | on_{material}_1 | tail_1",
	"hit_2": "crack_2 | body_2 | on_{material}_1 +1 x0.88 | tail_2",
	"hit_3": "crack_3 | body_3 | on_{material}_2 | tail_3",
	"hit_4": "crack_4 | body_4 | on_{material}_2 +3 x0.8 | tail_4",
	"hit_cloth_1": "crack_1 -9 | body_1 +2 | on_cloth_1 | tail_1",                        # soft things do not crack
	"hit_cloth_2": "crack_2 -9 | body_2 +1 | on_cloth_1 +1 x0.88 | tail_2",
	"hit_cloth_3": "crack_3 -9 | body_3 +1 | on_cloth_2 | tail_3",
	"hit_cloth_4": "crack_4 -8 | body_4 +1 | on_cloth_2 +3 x0.8 | tail_4",
	"hit_block": "on_metal_1 +3 | crack_1 +2",
	"hit_parry": "on_metal_2 +2 x1.2 | crack_2 +2 | tail_2",
	"hurt": "hurt | body_2 -3 | cloth_big",
	"die": "fall | body_3 -3",
	"foe_step": "thud_1",
	"foe_warn": "warn | grind",
	"foe_swing": "air_3 | {blade}",
	"foe_swing_charge": "rush | scrape -2 @3",
	"foe_swing_leap": "push x0.8 @2 | cloth_big",
	"foe_swing_aimed": "puff +3 @2 | push +2 x1.3 @2",       # a shot is no blade
	"foe_swing_fan": "puff +3 @2 | push +2 x1.3 @2",
	"foe_swing_ring": "puff +3 @2 | push +2 x1.1 @2",
	"foe_swing_spiral": "puff +3 @2 | push +2 x1.1 @2",
	"foe_swing_lob": "puff +3 x0.8 @2 | push +2 @2",
	"foe_hurt": "",                              # the blow that hurts it is heard already
	"foe_bounce": "thud_2 | on_{material}_1",
	"foe_land_1": "thud_1 | foot_{ground}",
	"foe_land_2": "thud_2 | foot_{ground} +2",
	"foe_land": "thud_3 | on_{material}_1 -4",
	"foe_die": "on_{material}_2 +3 | on_{material}_2 x0.8 @6 | body_4 -4 | tail_3",
	"foe_die_stone": "rubble | body_4 -4 | on_stone_2",
}
const GROUNDS: Array[String] = ["stone", "wood", "metal", "wet", "earth", "grass", "sand", "snow", "water"]       # each has a part "foot_..."
const SOFT: Array[String] = ["earth", "grass", "sand", "snow", "water"]
const MATERIALS: Array[String] = ["stone", "wood", "metal", "cloth", "glass", "magic"]                             # "on_..._1" and "on_..._2"
const SAME: Dictionary = {"iron": "metal", "steel": "metal", "brass": "metal", "bronze": "metal", "rock": "stone", "brick": "stone", "marble": "stone",
	"dirt": "earth", "mud": "earth", "leaves": "grass", "ice": "glass", "crystal": "glass", "straw": "cloth", "leather": "cloth"}
const FEET: Array[String] = ["step", "start", "turn", "skid", "jump", "apex", "land", "dash", "dash_end"]     # events that ask the ground, all others the material
const MOST: Dictionary = {"hit": 3, "step": 2, "warn": 2, "swing": 2}      # this many of one event at the same time; all others 1
const BEFORE: int = 2            # steps before the touch the blade is loudest: the ear hears it come, then the blow has the air for itself
const QUICK: float = 8.0         # steps of wind-up at which a blade sounds as its part was made
const STRONG: int = 12           # steps in which a weaker blow may not take the place of a stronger one
const UNDER: float = -6.0        # dB of a blow beside a stronger one, or beside others in the same moment
const MIDDLE: float = 6.0        # dB: the engine plays a sound in the middle of the picture at half its strength on each side
const PITCH: float = 0.045
const LOUD: float = 0.9          # dB up or down each time

static var history: Array[Dictionary] = []  # the last `keep` sounds, for tests and tools: {event, line, step, touch, db, heard, parts: [{part, brother, db, pitch, start}]}
static var keep: int = 40
static var _bank: SndBank
static var _own: Dictionary = {}             # name -> [streams, dB]
static var _me: SndLayers
static var _words: Dictionary = {}           # "foot_%s grass" -> the word that has a part
static var _last: Dictionary = {}            # part -> brother it sounded with

var _voices: Dictionary = {}                 # event -> [{player, weight, step, end}]
var _waiting: Array[Dictionary] = []         # layers still to come: {start (step, with a fraction), blade (whose, or 0), voice, ...}
var _wound: Dictionary = {}                  # actor id -> {move, step, laid} of the blow it winds up for
var _ahead: Dictionary = {}                  # move -> steps from its beginning to its first step that hits, as seen
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()    # for the ear only, never for rules


static func listen(actor: Node, style: Dictionary = {}) -> void:
	if not actor.has_signal("moved"):
		push_error("SndLayers: %s has no signal moved(what, how)" % actor)
		return
	_get_me()
	actor.set_meta("snd_style", style)       # who hits it asks here what it is made of
	actor.connect("moved", func(what: String, how: Dictionary) -> void: _get_me()._hear(actor, what, how, style))


static func play(event: String, how: Dictionary = {}, at: Variant = null, style: Dictionary = {}) -> void:
	_get_me()._lay(event, how, at, Engine.get_physics_frames(), null, style)


## An own part for the lines: one stream or some brothers.
static func add(id: String, stream: Variant, db: float = 0.0) -> void:
	_own[id] = [stream if stream is Array else [stream], db]
	_words.clear()


## The line for an event with its blanks filled in: your style before TABLE, the exact before the general, "" if there is none.
static func line(event: String, how: Dictionary, style: Dictionary = {}) -> String:
	var feet := event in FEET
	var said := [str(style.get("ground", how.get("ground", "stone"))), str(how.get("material", style.get("material", "stone")))]
	var ground := _word("foot_%s", said[0])
	var material := _word("on_%s_1", said[1])
	var weight := str(how.get("weight", 2))
	var words: Array = [said[0], ground] + (["soft"] if ground in SOFT else []) if feet else [said[1], material]
	var kinds: Array = words.map(func(w: String) -> String: return w + "_" + weight) + [how.get("result", "?"), how.get("kind", "?"), how.get("type", "?")] + words + [weight, ""]
	for book: Dictionary in [style, TABLE]:
		for who: String in (["foe_", ""] if style.get("as", "") == "foe" else [""]):
			for kind: String in kinds:
				var key := who + event + ("_" + kind if kind != "" else "")
				if book.has(key):
					return (book[key] as String).format({"ground": ground, "material": material, "floor": ground if ground in MATERIALS else "stone", "blade": style.get("blade", "edge")})
	return ""


## The word that has a part of its own: this one, the one it means, or stone.
static func _word(part: String, word: String) -> String:
	if not _words.has(part + word):
		var known := [word, SAME.get(word, word)].filter(func(w: String) -> bool: return not _streams(part % w).is_empty())
		_words[part + word] = "stone" if known.is_empty() else known[0]
		if known.is_empty():
			push_warning("SndLayers: '%s' has no sound of its own, it sounds like stone. There is %s, or SndLayers.add(\"%s\", stream)" % [word, ", ".join(GROUNDS if part.begins_with("foot") else MATERIALS), part % word])
	return _words[part + word]


## What somebody is made of: the word in its style, its `material_name`, or `material` in its data.
static func made_of(who: Node) -> String:
	var own: Variant = who.get_meta("snd_style", {}).get("material", who.get("material_name"))
	var data: Variant = who.get("data")
	return own if own is String else str(data.get("material", "stone")) if data is Dictionary else "stone"


## "crack_2 -3 x0.9 @2 | body_2" -> [{part, db, pitch, late}, ...]
static func layers(words: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for piece in words.split("|"):
		var w := piece.strip_edges().split(" ", false)
		if w.is_empty() or w[0][0] in "+-":           # a blank that was filled with nothing
			continue
		var layer := {"part": w[0], "db": 0.0, "pitch": 1.0, "late": 0.0}
		for more in w.slice(1):
			match more[0]:
				"x": layer.pitch = float(more.substr(1))
				"@": layer.late = float(more.substr(1))
				_: layer.db = float(more)
		out.append(layer)
	return out


## What is wrong with a style, in plain words; [] = every line can sound.
static func problems(style: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	var book := TABLE.merged(style, true)
	for key: String in book:
		if key in ["as", "material", "ground", "blade", "size", "db"]:
			continue
		for i in GROUNDS.size():
			var on := MATERIALS[i % MATERIALS.size()]
			for l in layers((book[key] as String).format({"ground": GROUNDS[i], "material": on, "floor": on, "blade": style.get("blade", "edge")})):
				if _streams(l.part).is_empty() and not out.has("%s: there is no part '%s'" % [key, l.part]):
					out.append("%s: there is no part '%s'" % [key, l.part])
	for ask: Array in [["ground", "foot_%s"], ["material", "on_%s_1"]]:
		if _word(ask[1], style.get(ask[0], "stone")) == "stone" and SAME.get(style.get(ask[0], "stone"), style.get(ask[0], "stone")) != "stone":
			out.append("%s: nobody knows '%s', it sounds like stone" % [ask[0], style[ask[0]]])
	return out


static func _get_me() -> SndLayers:
	if not is_instance_valid(_me):
		_me = SndLayers.new()
		_me.name = "SndLayers"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_me)
	return _me


static func _streams(part: String) -> Array:
	if _bank == null:
		_bank = load(SndParts.FILE)
	if _own.has(part):
		return _own[part][0]
	if _bank.sounds.has(part):
		return _bank.sounds[part]
	return [SndBox._stream(part)] if SndBox.has(part) else []


static func _level(part: String, brother: int) -> float:
	return _own[part][1] if _own.has(part) else _bank.levels[part][brother] if _bank.levels.has(part) else SndBox._levels.get(part, 0.0)


func _hear(actor: Node, what: String, how: Dictionary, style: Dictionary) -> void:
	var now := Engine.get_physics_frames()
	var id := actor.get_instance_id()
	var move: String = str(how.get("move", how.get("type", "")))
	var at: Variant = how.get("at", actor.global_position if actor is Node2D or actor.is_class("Node3D") else null)
	how = how.merged({"material": made_of(how.other if what == "hit" and is_instance_valid(how.get("other")) else actor)})
	if what in ["wind", "warn", "hurt", "die"]:
		_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.blade != id)       # the blow before is over
		_wound.erase(id)
	if what == "swing":
		var w: Dictionary = _wound.get(id, {})
		if not w.is_empty():
			_ahead[w.key] = mini(now - w.step, _ahead.get(w.key, 999))        # the shortest: a freeze in between does not count
		if not w.get("laid", false):
			_lay(what, how, at, now, actor, style)                    # nobody knew it would come: only its end is heard
		_wound.erase(id)
		return
	_lay(what, how, at, now, actor, style)
	if what == "wind" or what == "warn":
		var w := {"key": "%s %s" % [actor.get_script(), move], "step": now, "laid": false}
		var plan: Variant = actor.get("attack")
		var need: int = how.get("startup", plan.startup if what == "wind" and plan is Resource and "startup" in plan else _ahead.get(w.key, -1))
		_wound[id] = w
		if need >= 0:
			w.laid = true
			_lay("swing", how, at, now + need, actor, style)


## Lays the layers of one sound. `touch` is the step it is about: now, or for a blade the step in which it can hit.
func _lay(event: String, how: Dictionary, at: Variant, touch: int, actor: Node, style: Dictionary = {}) -> void:
	SndBox.counts[event] = SndBox.counts.get(event, 0) + 1
	var words := line(event, how, style)
	if words == "":
		return
	var now := Engine.get_physics_frames()
	var weight: int = how.get("weight", 2)
	var voice := _voice(("foe_" if style.get("as", "") == "foe" else "") + event, weight, touch)
	var note := {"event": event, "line": words, "step": now, "touch": touch, "db": style.get("db", 0.0) + voice.get("db", 0.0), "heard": not voice.is_empty(), "parts": []}
	history.append(note)
	if history.size() > keep:
		history.pop_front()
	if voice.is_empty():
		return
	voice.at = SndBox.heard_at(at, actor.get_viewport() if actor != null else null)
	if event == "hit":
		_make_room(voice, weight)
	var up: float = (1.03 if how.get("foot", 0) == 1 else 1.0) / sqrt(style.get("size", 1.0))
	if event == "swing" and touch > now:
		up *= clampf(pow(QUICK / (touch - now), 0.15), 0.85, 1.2)        # of two blades of one weight the quicker one sounds higher
	for l in layers(words):
		var streams := _streams(l.part)
		if streams.is_empty():
			push_error("SndLayers: there is no part '%s' in the line '%s'" % [l.part, words])
			continue
		var brother: int = 0 if streams.size() == 1 else (_last.get(l.part, 0) + _rng.randi_range(1, streams.size() - 1)) % streams.size()
		_last[l.part] = brother
		var pitch: float = l.pitch * up * _rng.randf_range(1.0 - PITCH, 1.0 + PITCH)
		var start: float = touch + l.late
		if event == "swing":
			start -= BEFORE + SndParts.ALL.get(l.part, {}).get("peak", 0.0) * 60.0 / pitch
		var one := {"part": l.part, "brother": brother, "start": start, "pitch": pitch, "db": l.db + note.db + _level(l.part, brother) + _rng.randf_range(-LOUD, LOUD)}
		note.parts.append(one)
		one.merge({"stream": streams[brother], "voice": voice, "blade": actor.get_instance_id() if actor != null and event == "swing" else 0})
		voice.end = maxf(voice.end, start + streams[brother].get_length() / one.pitch * 60.0)
		_waiting.append(one)
	_physics_process(0.0)


## Layers whose time has come. One that should have begun a little earlier begins inside, so its loudest moment stays in its place.
## The first sound of a game waits here until this node is in the tree, at the end of the same step: outside of it nothing can play.
func _physics_process(_delta: float) -> void:
	if not is_inside_tree():
		return
	var now := Engine.get_physics_frames()
	for w in _waiting.filter(func(w: Dictionary) -> bool: return ceilf(w.start) <= now):
		_waiting.erase(w)
		w.skip = (now - w.start) / 60.0
		if w.blade != 0 and not is_instance_id_valid(w.blade):
			continue                             # who is gone does not strike any more
		if not SndBox.silent() and w.skip < w.stream.get_length():
			if w.voice.player == null:
				w.voice.player = _player(w.voice.at)
			w.sound = w.voice.player.get_stream_playback().play_stream(w.stream, w.skip, w.db + (MIDDLE if w.voice.at is Vector2 else 0.0), w.pitch)
	for event: String in _voices:
		for v: Dictionary in _voices[event].filter(func(v: Dictionary) -> bool: return v.end < now):
			_voices[event].erase(v)
			if v.player != null:
				v.player.stop()


## A place for a new sound: a free one, or the one of the weakest and oldest. {} = a stronger one keeps it. Foes have places of their own,
## and a blade that is still to come only competes with those of its own moment.
func _voice(event: String, weight: int, touch: int) -> Dictionary:
	var list: Array = _voices.get_or_add(event, [])
	var now := Engine.get_physics_frames()
	var near := list.filter(func(v: Dictionary) -> bool: return absi(v.step - touch) < 30 or maxi(v.step, touch) <= now)
	var under: bool = near.any(func(v: Dictionary) -> bool: return absi(touch - v.step) < 2 or (v.weight > weight and absi(touch - v.step) < STRONG))
	var voice := {"weight": weight, "step": touch, "end": float(touch + 1), "db": UNDER if under else 0.0, "player": null}
	if near.size() >= MOST.get(event.trim_prefix("foe_"), 1):
		var out: Dictionary = {}
		for v: Dictionary in near:
			if (v.weight <= weight or touch - v.step >= STRONG) and (out.is_empty() or v.weight < out.weight):
				out = v
		if out.is_empty():
			return {}
		list.erase(out)
		_waiting = _waiting.filter(func(w: Dictionary) -> bool: return not is_same(w.voice, out))
		if out.player != null:
			out.player.stop()
	list.append(voice)
	return voice


## A blow has the air for itself: the blade that brought it grows quiet, and the last blow of a combo also quietens the ones before.
func _make_room(voice: Dictionary, weight: int) -> void:
	for v: Dictionary in _voices.get("swing", []) + _voices.get("foe_swing", []) + (_voices.get("hit", []) if weight == 4 else []):
		if not is_same(v, voice) and v.player != null:
			v.player.volume_db = -10.0


func _player(at: Variant) -> Node:
	var kind := "2d" if at is Vector2 else "3d" if at is Vector3 else "flat"
	var i := get_children().find_custom(func(p: Node) -> bool: return p.get_meta("kind") == kind and not p.playing)
	var player: Node = get_child(i) if i >= 0 else SndBox.make_player(kind)
	if i < 0:
		player.stream = AudioStreamPolyphonic.new()
		player.stream.polyphony = 8
		player.set_meta("kind", kind)
		add_child(player)
	SndBox.put(player, at)
	player.volume_db = 0.0
	SndBox.begin(player)
	return player


func _enter_tree() -> void:
	SndBox._make_buses()
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())       # three blows and the music at once must not crackle


func _ready() -> void:
	_physics_process(0.0)
