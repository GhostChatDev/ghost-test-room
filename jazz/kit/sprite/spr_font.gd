class_name SprFont
extends RefCounted
## Two pixel fonts as data: 5 x 7 with capitals, small letters, digits, signs and the accents of European languages,
## and 3 x 5 for tight places (capitals and digits).
##   SprFont.draw(self, "Round 1", Vector2(10, 10), Color.WHITE)                       from _draw
##   SprFont.draw(self, "99", Vector2(160, 4), Color.GOLD, {"scale": 2, "align": 0.5, "shadow": Color.BLACK})
## The place is the top left corner of the capital letters. Sizes in px.

const HEIGHT: int = 7
const LINE: int = 12               # from one line of text to the next; leaves room for accents and tails
const SMALL_LINE: int = 7
const SPACE: int = 3

## One row = two hex signs, bit 4 is the left pixel. 7 rows, or 9 with a tail below the line.
const BIG: Dictionary = {
	"A": "0E11111F111111", "B": "1E11111E11111E", "C": "0E11101010110E", "D": "1E11111111111E", "E": "1F10101E10101F", "F": "1F10101E101010",
	"G": "0E11101711110E", "H": "1111111F111111", "I": "0E04040404040E", "J": "0702020202120C", "K": "11121418141211", "L": "1010101010101F",
	"M": "111B1515111111", "N": "11111915131111", "O": "0E11111111110E", "P": "1E11111E101010", "Q": "0E11111115120D", "R": "1E11111E141211",
	"S": "0F10100E01011E", "T": "1F040404040404", "U": "1111111111110E", "V": "11111111110A04", "W": "1111111515150A", "X": "11110A040A1111",
	"Y": "11110A04040404", "Z": "1F01020408101F",
	"a": "00000E010F110F", "b": "1010161911111E", "c": "00000E1010110E", "d": "01010D1311110F", "e": "00000E111F100E", "f": "0609081C080808",
	"g": "00000F1111110F010E", "h": "10101619111111", "i": "04000C0404040E", "j": "0200060202020202120C", "k": "10101214181412", "l": "0C04040404040E",
	"m": "00001A15151111", "n": "00001619111111", "o": "00000E1111110E", "p": "00001E1111111E1010", "q": "00000F1111110F0101", "r": "00001619101010",
	"s": "00000E100E011E", "t": "08081C08080906", "u": "0000111111130D", "v": "00001111110A04", "w": "0000111115150A", "x": "0000110A040A11",
	"y": "000011111111110F010E", "z": "00001F0204081F",
	"0": "0E11131519110E", "1": "040C040404040E", "2": "0E11010204081F", "3": "1F02040201110E", "4": "02060A121F0202", "5": "1F101E0101110E",
	"6": "0608101E11110E", "7": "1F010204080808", "8": "0E11110E11110E", "9": "0E11110F01020C",
	".": "00000000000C0C", ",": "000000000C0C0408", "!": "04040404040004", "?": "0E110102040004", "'": "04040400000000", "\"": "0A0A0A00000000",
	":": "000C0C000C0C00", ";": "000C0C000C0C0408", "-": "0000001F000000", "+": "0004041F040400", "=": "00001F001F0000", "*": "000A041F040A00",
	"/": "01010204081010", "\\": "10100804020101", "(": "02040808080402", ")": "08040202020408", "[": "0E08080808080E", "]": "0E02020202020E",
	"<": "02040810080402", ">": "08040201020408", "%": "18190204081303", "&": "0C12140815120D", "#": "0A0A1F0A1F0A0A", "_": "0000000000001F",
	"$": "040F140E051E04", "@": "0E11171517100E", "^": "040A1100000000", "|": "04040404040404", "~": "00000815020000", "°": "0C12120C000000",
	"€": "0609081C080906", "…": "00000000000015", "¿": "0400040810110E", "¡": "04000404040404", "«": "0005" + "0A140A0500", "»": "0014" + "0A050A1400",
	"’": "04040800000000", "‘": "02040400000000", "“": "0A141400000000", "”": "0A0A1400000000", "–": "0000000F000000", "—": "0000001F000000",
	"·": "00000004000000", "×": "00110A040A1100", "♥": "000A1F1F0E0400", "★": "0404" + "1F0E0E1B11", "→": "0004021F020400", "←": "0004081F080400",
	"↑": "00040E15040404", "↓": "0404" + "04150E0400", "●": "000E1F1F1F0E00", "■": "001F1F1F1F1F00",
	"ı": "00000C0404040E", "ß": "0C12121412" + "1116", "Æ": "0F14141F141417", "æ": "00001A050F140F", "Œ": "0F14141714140F", "œ": "00000A1517140B",
	"Ø": "0D121515150916", "ø": "00000D1215090" + "E", "Ł": "08080A0C18080F", "ł": "0C04060C04040E", "Đ": "0E09091D09090E", "Ð": "0E09091D09090E",
	"đ": "02070E12120E00", "Þ": "101E11111E1010", "þ": "10101E1111111E1010",
}
## Marks: two rows that stand above the letter (or below it for cedilla and hook).
const MARKS: Dictionary = {"´": "0204", "`": "0804", "ˆ": "040A", "¨": "0A00", "˜": "0D16", "˚": "0C0C", "ˇ": "0A04", "˘": "110E", "˙": "0400", "¯": "0E00", "˝": "0912",
	"¸": "0408", "˛": "0403"}
const BELOW: String = "¸˛"
## Mark -> letters that carry it, each written as base and result.
const ACCENTS: Dictionary = {
	"´": "AÁEÉIÍOÓUÚYÝaáeéıíoóuúyýCĆcćNŃnńSŚsśZŹzźLĹRŔrŕ", "`": "AÀEÈIÌOÒUÙaàeèıìoòuù", "ˆ": "AÂEÊIÎOÔUÛaâeêıîoôuû",
	"¨": "AÄEËIÏOÖUÜYŸaäeëıïoöuüyÿ", "˜": "AÃNÑOÕaãnñoõ", "˚": "AÅaåUŮuů", "ˇ": "CČcčDĎEĚeěNŇnňRŘrřSŠsšTŤZŽzž", "˘": "AĂaăGĞgğUŬuŭ",
	"˙": "IİEĖeėGĠgġZŻzż", "¯": "AĀaāEĒeēIĪıīOŌoōUŪuū", "˝": "OŐoőUŰuű", "¸": "CÇcçSŞsşTŢtţ", "˛": "AĄaąEĘeęIĮıįUŲuų"}

## 3 x 5: five rows of one digit, 4 is the left pixel.
const SMALL: Dictionary = {
	"A": "25755", "B": "65656", "C": "34443", "D": "65556", "E": "74647", "F": "74644", "G": "34553", "H": "55755", "I": "72227", "J": "11152", "K": "55655",
	"L": "44447", "M": "57755", "N": "65555", "O": "25552", "P": "65644", "Q": "25563", "R": "65655", "S": "34216", "T": "72222", "U": "55557", "V": "55552",
	"W": "55775", "X": "55255", "Y": "55222", "Z": "71247", "0": "75557", "1": "26227", "2": "71747", "3": "71317", "4": "55711", "5": "74717", "6": "74757",
	"7": "71111", "8": "75757", "9": "75717", ".": "00002", ",": "00024", "!": "22202", "?": "71202", ":": "02020", ";": "02024", "-": "00700", "+": "02720",
	"/": "11244", "'": "22000", "\"": "55000", "%": "51245", "(": "12221", ")": "42224", "=": "07070", "*": "52500", "#": "57575", "×": "05250", "_": "00007",
	"<": "12421", ">": "42124", "&": "25256", "♥": "57720", "→": "02720", "[": "64446", "]": "31113",
}
const ROOM: int = 2                # rows above the capitals in the atlas, for accents
const CELL: Vector2i = Vector2i(6, 12)
const PER_ROW: int = 32

static var _tables: Array[Dictionary] = [{}, {}]      # big, small: letter -> [region, width, shift down]
static var _atlas: ImageTexture


## Draws text and gives its width. options: scale 1, align 0 (0 left, 0.5 middle, 1 right), shadow (a colour, one
## pixel down and right), outline (a colour all round), small false (true = 3 x 5), shown -1 (letters to show, for talk).
static func draw(on: CanvasItem, text: String, at: Vector2, color: Color = Color.WHITE, options: Dictionary = {}) -> float:
	_prepare()
	var scale: float = options.get("scale", 1)
	var small: bool = options.get("small", false)
	if options.has("outline"):
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]:
			_line_by_line(on, text, at + d * scale, options.outline, options)
	elif options.has("shadow"):
		_line_by_line(on, text, at + Vector2(scale, scale), options.shadow, options)
	_line_by_line(on, text, at, color, options)
	return measure(text, scale, small).x


static func measure(text: String, scale: float = 1.0, small: bool = false) -> Vector2:
	_prepare()
	var wide := 0
	var lines := text.split("\n")
	for line in lines:
		var w := 0
		for c in line:
			w += _advance(c, small)
		wide = maxi(wide, w - 1)
	return Vector2(maxi(wide, 0), (lines.size() - 1) * (SMALL_LINE if small else LINE) + (5 if small else HEIGHT)) * scale


## Breaks text into lines no wider than `width` px (before scaling), between words.
static func wrap(text: String, width: int, small: bool = false) -> String:
	var out: PackedStringArray = []
	for part in text.split("\n"):
		var line := ""
		for word in part.split(" "):
			var longer := word if line == "" else line + " " + word
			if line != "" and measure(longer, 1.0, small).x > width:
				out.append(line)
				line = word
			else:
				line = longer
		out.append(line)
	return "\n".join(out)


static func has(letter: String, small: bool = false) -> bool:
	_prepare()
	return letter == " " or _tables[int(small)].has(letter)


## The rows of a letter as text, for tests and for SprBig: "#" and ".", CELL.y rows with ROOM rows above the capitals.
static func rows(letter: String) -> PackedStringArray:
	_prepare()
	var glyph: Array = _tables[0].get(letter, _tables[0]["■"])
	var image := _atlas.get_image()
	var out: PackedStringArray = []
	for y in CELL.y:
		var line := ""
		for x in int(glyph[1]):
			line += "#" if image.get_pixel(glyph[0].position.x + x, glyph[0].position.y + y).a > 0.5 else "."
		out.append(line)
	return out


static func _line_by_line(on: CanvasItem, text: String, at: Vector2, color: Color, options: Dictionary) -> void:
	var scale: float = options.get("scale", 1)
	var small: bool = options.get("small", false)
	var left: int = options.get("shown", -1)
	var y := at.y
	for line in text.split("\n"):
		var x := at.x - floorf(measure(line, 1.0, small).x * options.get("align", 0.0)) * scale
		for c in line:
			if left == 0:
				return
			left -= 1
			if c != " ":
				var glyph := _glyph(c, small)
				var r: Rect2 = glyph[0]
				on.draw_texture_rect_region(_atlas, Rect2(Vector2(x, y - ROOM * scale), r.size * scale), r, color)
			x += _advance(c, small) * scale
		y += (SMALL_LINE if small else LINE) * scale


static func _glyph(c: String, small: bool) -> Array:
	if _tables[int(small)].has(c):
		return _tables[int(small)][c]
	if small and _tables[1].has(c.to_upper()):
		return _tables[1][c.to_upper()]
	return _tables[0]["■"]


static func _advance(c: String, small: bool) -> int:
	return SPACE + 1 if c == " " else int(_glyph(c, small)[1]) + 1


## Paints all letters into one white picture, once.
static func _prepare() -> void:
	if _atlas != null:
		return
	var all := {}                # letter -> 11 rows of bits
	for c: String in BIG:
		var r: PackedInt32Array = []
		r.resize(CELL.y)
		for i in range(0, BIG[c].length(), 2):
			r[ROOM + i / 2] = (BIG[c] as String).substr(i, 2).hex_to_int()
		all[c] = r
	for mark: String in ACCENTS:
		var pairs: String = ACCENTS[mark]
		var bits: String = MARKS[mark]
		for i in range(0, pairs.length(), 2):
			var r: PackedInt32Array = all[pairs[i]].duplicate()
			var top := ROOM + HEIGHT if BELOW.contains(mark) else 0 if pairs[i] != pairs[i].to_lower() else ROOM - 1
			for k in 2:
				r[top + k] |= bits.substr(k * 2, 2).hex_to_int()
			all[pairs[i + 1]] = r
	var many := all.size() + SMALL.size()
	var image := Image.create_empty(PER_ROW * CELL.x, ceili(float(many) / PER_ROW) * CELL.y, false, Image.FORMAT_LA8)
	image.fill(Color(1, 1, 1, 0))
	var n := 0
	for c: String in all:
		_tables[0][c] = _paint(image, n, all[c], 5, "0123456789".contains(c))
		n += 1
	for c: String in SMALL:
		var r: PackedInt32Array = [0, 0]
		for d: String in SMALL[c]:
			r.append(int(d))
		_tables[1][c] = _paint(image, n, r, 3, "0123456789".contains(c))
		n += 1
	_atlas = ImageTexture.create_from_image(image)


static func _paint(image: Image, n: int, r: PackedInt32Array, bits: int, full: bool) -> Array:
	var at := Vector2i(n % PER_ROW * CELL.x, n / PER_ROW * CELL.y)
	var any := 0
	for row in r:
		any |= row
	var left := 0
	var right := bits - 1
	while not full and left < right and any >> (bits - 1 - left) & 1 == 0:
		left += 1
	while not full and right > left and any >> (bits - 1 - right) & 1 == 0:
		right -= 1
	for y in r.size():
		for x in range(left, right + 1):
			if r[y] >> (bits - 1 - x) & 1 == 1:
				image.set_pixel(at.x + x - left, at.y + y, Color.WHITE)
	return [Rect2(at, Vector2(right - left + 1, CELL.y)), right - left + 1]
