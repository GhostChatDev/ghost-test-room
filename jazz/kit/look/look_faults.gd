class_name LookFaults
extends RefCounted
## The complaints that follow from the numbers: [{id, step, says, grave}]. Each one names a step to look at in film.png.
## `faults` has the three gravest, `hints` the rest: when everything is blamed nobody reads on.

const GRAVE: Dictionary = {"wrong_tip": 10.0, "torn": 5.0, "feet_slide": 4.0, "strike_early": 4.0, "no_windup": 4.0, "smear_off": 3.0, "hidden": 3.0, "contact_short": 3.0, "few_pictures": 2.0, "jump": 2.0,
	"stiff": 1.0, "smear_short": 1.0, "kink": 1.0, "thin_sound": 1.0}      # times how far it is over its limit; an opinion
const HINT: float = 1.5                # less grave than this is never more than a hint
const MOST: int = 3


static func of(f: Dictionary, m: LookMeasure) -> Array[Dictionary]:
	var l := LookMeasure.LIMITS
	var out: Array[Dictionary] = []
	var add := func(id: String, step: int, over: float, says: String) -> void:      # over: 1 = just over the limit
		out.append({"id": id, "step": step, "says": says, "grave": snappedf(minf(GRAVE[id], HINT * 0.9) if GRAVE[id] < HINT else GRAVE[id] * clampf(over, 1.0, 4.0), 0.1)})
	if not f.torn.is_empty():
		var t: Dictionary = f.torn[0]
		add.call("torn", t.step, t.gap_px / m.high / l.torn, "a piece of %d px hangs %.0f px away from the body, in %d steps" % [t.px, t.gap_px, f.torn.size()])
	if m.strike >= 0:
		var w: Dictionary = f.windup
		if w.steps == 0:
			add.call("no_windup", 1, 2.0, "the strike comes without any step of wind-up")
		elif not w.held:
			var like := "looks like the pose before it: only %d %% of the outline changes" % (w.from_rest * 100) if w.from_rest < w.to_strike else "already looks like the strike: only %d %% of the outline changes" % (w.to_strike * 100)
			add.call("no_windup", w.step, 2.0 - float(w.seen_steps) / w.steps, "a wind-up is seen in %d of the %d steps before the strike; most of the time the body %s" % [w.seen_steps, w.steps, like])
		if f.pictures.strike_early > 0:
			add.call("strike_early", m.n(m.strike) - f.pictures.strike_early, f.pictures.strike_early / 2.0, "the picture of the strike already stands %d steps before it: the blow has no first picture of its own" % f.pictures.strike_early)
		if m.hit and not f.contact.held:
			add.call("contact_short", f.contact.step, float(l.held) / f.contact.held_steps, "the pose of the hit stands only %d steps" % f.contact.held_steps)
		if f.pictures.part < l.pictures:
			add.call("few_pictures", f.pictures.longest_from, l.pictures / maxf(f.pictures.part, 0.1), "%d pictures in %d steps, one stands for %d steps" % [f.pictures.different, f.pictures.steps, f.pictures.longest])
		if f.smear.get("steps", 0) > 0 and (f.smear.on_way < l.smear_way or f.smear.beside_px > m.high * l.smear_beside):
			add.call("smear_off", f.smear.gap_step, maxf(2.0 - f.smear.on_way / l.smear_way, f.smear.beside_px / m.high / l.smear_beside), "the smear does not follow the blade: %d %% of it lies where the blade passed, it reaches %.0f px out of the way" % [f.smear.on_way * 100, f.smear.beside_px])
		elif f.smear.get("steps", 0) > 0 and f.smear.gap_px > m.high * l.smear_gap:
			add.call("smear_short", f.smear.gap_step, 1.0, "the smear lies on the way of the blade but ends %.0f px short of its tip" % f.smear.gap_px)
		if not f.tip.is_empty() and f.tip.beside_px > maxf(m.high * l.tip, 3.0):
			add.call("wrong_tip", m.n(m.strike), f.tip.beside_px / m.high / l.tip, "look_points() names a tip %.0f px away from anything the body draws: mend that first, all about blade and smear follows from it" % f.tip.beside_px)
		if not f.tip.is_empty() and not f.tip.kinks.is_empty():
			add.call("kink", f.tip.kinks[0], 1.0, "the blade turns back inside one swing%s" % ("" if f.tip.kinks.size() == 1 else ", %d times" % f.tip.kinks.size()))
	if not f.hidden.is_empty() and (f.hidden.hero > l.hidden or (f.hidden.blade != null and f.hidden.blade > l.blade)):
		add.call("hidden", f.hidden.step, f.hidden.hero / l.hidden, "at the hit %d %% of the hero is covered (effects %d %%, foe %d %%), of the blade %s" % [f.hidden.hero * 100, f.hidden.by_effects * 100, f.hidden.by_foe * 100,
			"nobody knows" if f.hidden.blade == null else "%d %%" % (f.hidden.blade * 100)])
		if f.hidden.hero <= l.hidden:
			out[-1].grave = 1.0                  # only the blade: sparks lie there in most games
	if f.feet.slide_px > maxf(m.high * l.slide, 2.0):
		add.call("feet_slide", f.feet.from, f.feet.slide_px / maxf(m.high * l.slide, 2.0) * (0.6 if m.strike >= 0 else 1.0), _feet(f.feet, m.strike >= 0))      # a lunge may glide a little
	if f.pictures.biggest_jump > l.jump:
		add.call("jump", f.pictures.jump_step, f.pictures.biggest_jump / l.jump, "%d %% of the outline changes in one step, without a picture in between" % (f.pictures.biggest_jump * 100))
	if f.loose.held_steps >= 3 and f.loose.part < l.loose:
		add.call("stiff", maxi(f.pictures.longest_from, 1), 1.0, "the body holds its picture for %d steps, and in only %d of them something else moves" % [f.loose.held_steps, f.loose.moved_steps])
	if m.hit and f.sounds.at_hit != null and f.sounds.at_hit < 2:
		add.call("thin_sound", f.contact.step, 1.0, "only one sound at the hit" if f.sounds.at_hit == 1 else "no sound at the hit")
	return out


## Puts the gravest first, tells each kind once with the other blows it is in, and leaves only MOST of them as faults.
static func sort(f: Dictionary) -> Dictionary:
	var all: Array = f.faults
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.grave > b.grave if a.grave != b.grave else a.step < b.step)
	var once: Array[Dictionary] = []
	for fault: Dictionary in all:
		var same := once.filter(func(o: Dictionary) -> bool: return o.id == fault.id)
		if same.is_empty():
			once.append(fault)
		else:
			same[0].get_or_add("also", []).append({"blow": fault.blow, "step": fault.step})
	f.erase("faults")
	f.faults = once.filter(func(o: Dictionary) -> bool: return o.grave >= HINT).slice(0, MOST)
	f.hints = once.filter(func(o: Dictionary) -> bool: return not o in f.faults)
	return f


## What is wrong with the feet, and which way to mend it.
static func _feet(f: Dictionary, blow: bool) -> String:
	var where := "%.0f px from step %d to %d" % [f.slide_px, f.from, f.to]
	if f.glides:
		return "the body glides: the feet go along with it on one picture, " + where
	if blow or absf(f.with_body) < 0.05:
		return "a standing foot slides " + where
	if f.with_body < 0.0:
		return "a standing foot slips back %s: the step is too long for this speed, or the legs too fast" % where
	if f.with_body > 0.85:
		return "the feet never stand, they go %s, faster than the body: the legs run the wrong way" % where if f.with_body > 1.05 else "the feet never stand, they go along with the body " + where
	return "a standing foot goes along with the body for %d %% of the way, %s: the step is too short for this speed, or the legs too slow" % [f.with_body * 100, where]
