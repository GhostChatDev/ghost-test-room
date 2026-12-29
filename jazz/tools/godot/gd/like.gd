extends RefCounted
## Names like the one that somebody meant:  GtLike.of("Hreo", ["Hero", "Room"])  ->  ". Like it: Hero"  or "" when nothing is close.


static func near(word: String, names: Array, most: int = 5) -> Array:
	var far := {}
	var w := word.to_lower()
	for name: String in names:
		var n := name.get_file().to_lower() if "/" in name and not "/" in word else name.to_lower()
		var d := float(_steps(w, n)) if absi(w.length() - n.length()) <= 4 else 99.0
		if w.length() > 2 and n.length() > 2 and (w in n or n in w):
			d = minf(d, 1.5 + absi(w.length() - n.length()) * 0.05)
		if d <= maxf(1, w.length() / 3.0) + 0.9:
			far[name] = d
	var out := far.keys()
	out.sort_custom(func(a: String, b: String) -> bool: return far[a] < far[b])
	return out.slice(0, most)


static func of(word: String, names: Array, most: int = 5) -> String:
	var out := near(word, names, most)
	return ". Like it: %s" % ", ".join(out) if out else ""


## How many letters to add, drop, swap or turn round to get from a to b.
static func _steps(a: String, b: String) -> int:
	var last: Array = range(b.length() + 1)
	var older: Array = last
	for i in a.length():
		var row: Array = [i + 1]
		for j in b.length():
			var d: int = mini(mini(last[j + 1], row[j]) + 1, last[j] + int(a[i] != b[j]))
			if i > 0 and j > 0 and a[i] == b[j - 1] and a[i - 1] == b[j]:
				d = mini(d, older[j - 1] + 1)
			row.append(d)
		older = last
		last = row
	return last[-1]
