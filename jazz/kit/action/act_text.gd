class_name ActText
extends RefCounted
## Sharp letters of 3 x 5 px for a 320 x 180 picture; the engine's font is blurred at this size.
##   ActText.write(self, Vector2(8, 8), "HP 12", Color.WHITE)

const W: int = 4                 # px from one letter to the next
const H: int = 7                 # px from one line to the next
## Each letter: five rows of three pixels, one digit (0..7) for each row.
const GLYPHS: Dictionary = {
	"A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644", "G": "34553", "H": "55755", "I": "72227",
	"J": "11152", "K": "55655", "L": "44447", "M": "57755", "N": "65555", "O": "25552", "P": "65644", "Q": "25573", "R": "65655",
	"S": "34216", "T": "72222", "U": "55557", "V": "55552", "W": "55775", "X": "55255", "Y": "55222", "Z": "71247",
	"0": "75557", "1": "26227", "2": "71747", "3": "71717", "4": "55711", "5": "74717", "6": "74757", "7": "71122", "8": "75757", "9": "75717",
	".": "00002", ",": "00024", ":": "02020", "!": "22202", "?": "61202", "-": "00700", "+": "02720", "/": "11244", "%": "51245", "(": "12221",
	")": "42224", "'": "22000", "=": "07070", "<": "12421", ">": "42124", "*": "52725", "_": "00007", "[": "32223", "]": "62226", "#": "57575",
}


static func width(text: String) -> int:
	return text.length() * W - 1


static func write(canvas: CanvasItem, at: Vector2, text: String, colour: Color = Color.WHITE, centred: bool = false, shadow: bool = true) -> void:
	if colour.a <= 0.0:
		return
	var line := 0
	for part in text.to_upper().split("\n"):
		var x := at.x - (width(part) / 2 if centred else 0)
		var y := at.y + line * H
		if shadow:
			_line(canvas, Vector2(x + 1, y + 1), part, Color(0, 0, 0, colour.a * 0.7))
		_line(canvas, Vector2(x, y), part, colour)
		line += 1


static func _line(canvas: CanvasItem, at: Vector2, text: String, colour: Color) -> void:
	for i in text.length():
		var rows: String = GLYPHS.get(text[i], "")
		for y in rows.length():
			var bits := rows[y].to_int()
			var x := 0
			while x < 3:
				var run := 0
				while x + run < 3 and bits & (4 >> (x + run)):
					run += 1
				if run > 0:
					canvas.draw_rect(Rect2(at + Vector2(i * W + x, y), Vector2(run, 1)), colour)
				x += maxi(run, 1)
