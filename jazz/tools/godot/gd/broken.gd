extends "inside.gd"
## Loads files that others need, and says which ones do not load:  {paths} -> [[path, why]]. For lib/broken.mjs.


func work(data: Dictionary) -> Variant:
	var out := []
	for path: String in data.paths:
		ears.take()
		var got := ResourceLoader.load(path) if ResourceLoader.exists(path) else null
		var all: Array = Array(ears.take())
		if got != null and not (got is Script and got.get_instance_base_type() == &""):
			continue
		all = all if all or got == null else Array(ears.against(path))
		var own := all.filter(func(e: String) -> bool: return path in e or not "res://" in e)
		var why: String = own[0] if own else "a file it needs is broken%s" % (": " + all[0] if all else "")       # and that one has a line of its own
		out.append([path, why if ResourceLoader.exists(path) else "Godot does not know it; was it imported?"])
	return out
