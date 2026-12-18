"""Tests for tools/view_sheet.py. Run from the top of the repository:

   python3 -m pytest tests/test_view_sheet.py -q

Each test draws its own sheet in code, runs the tool on it and checks the four pictures it writes.
Needs Python 3 and Pillow."""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import view_sheet  # noqa: E402

KEY = (0, 255, 0)
BODY = (40, 30, 30)
W, H = 1200, 500
HEAD, FEET = 80, 455
NAMES = ["front", "three_quarter", "side", "back"]


def figure(d, cx, gap):
    """A dark standing figure with two legs. `gap` is the colour of the space between the legs."""
    d.rectangle((cx - 30, HEAD, cx + 30, 330), fill=BODY)
    d.rectangle((cx - 30, 330, cx - 12, FEET), fill=BODY)
    d.rectangle((cx + 12, 330, cx + 30, FEET), fill=BODY)
    d.rectangle((cx - 12, 330, cx + 12, FEET), fill=gap)


def sheet_flat(path):
    im = Image.new("RGB", (W, H), KEY)
    d = ImageDraw.Draw(im)
    for n in range(4):
        figure(d, 150 + n * 300, KEY)
    im.save(path)


def sheet_gradient(path):
    """Grey gradient. Under each figure: a wide soft shadow, pale floor between the legs, and a dark label."""
    im = Image.new("RGB", (W, H))
    px = im.load()
    for y in range(H):
        for x in range(W):
            g = 215 - int(90 * (((x - W / 2) / (W / 2)) ** 2 + ((y - H / 2) / (H / 2)) ** 2) / 2)
            px[x, y] = (g, g, g + 2)
    d = ImageDraw.Draw(im)
    for n in range(4):
        cx = 150 + n * 300
        d.ellipse((cx - 90, FEET - 8, cx + 90, FEET + 16), fill=(150, 150, 152))
        figure(d, cx, im.getpixel((cx, 250)))
        d.rectangle((cx - 12, 400, cx + 12, FEET), fill=(178, 178, 180))
        d.rectangle((cx - 25, 480, cx + 25, 490), fill=(70, 70, 72))
    im.save(path)


def opaque_rows(im):
    alpha = im.getchannel("A")
    return [y for y in range(im.height) if any(alpha.getpixel((x, y)) for x in range(im.width))]


def check_four_views(out, key, tolerance):
    report = json.loads((out / "views.json").read_text("utf-8"))
    assert sorted(report["views"]) == sorted(NAMES)
    sizes, tops, bottoms = set(), [], []
    for name in NAMES:
        im = Image.open(out / f"{name}.png")
        assert im.mode == "RGBA"
        sizes.add(im.size)
        rows = opaque_rows(im)
        tops.append(rows[0])
        bottoms.append(rows[-1])
        data = im.tobytes()
        for at in range(0, len(data), 4):
            r, g, b, a = data[at:at + 4]
            if a and all(abs(c - k) <= tolerance for c, k in zip((r, g, b), key)):
                raise AssertionError(f"{name}.png still has the key colour at {(r, g, b)}")
    assert len(sizes) == 1, f"the four views differ in size: {sizes}"
    assert max(tops) - min(tops) <= 2, f"the four views differ in height: heads at {tops}"
    assert max(bottoms) - min(bottoms) <= 2, f"the feet are not on one line: {bottoms}"
    return report


def test_flat_sheet_gives_four_equal_views_without_key_colour(tmp_path):
    sheet = tmp_path / "sheet.png"
    sheet_flat(sheet)
    out = tmp_path / "views"
    report = view_sheet.run(str(sheet), str(out))
    assert report["background"].startswith("flat key")
    check_four_views(out, KEY, 24)
    assert sorted(p.name for p in out.iterdir()) == sorted([f"{n}.png" for n in NAMES] + ["views.json"])


def test_gradient_sheet_loses_floor_shadow_and_labels(tmp_path):
    sheet = tmp_path / "sheet.png"
    sheet_gradient(sheet)
    out = tmp_path / "views"
    report = view_sheet.run(str(sheet), str(out))
    assert report["background"] == "smooth gradient"
    check_four_views(out, (215, 215, 217), 0)
    feet = report["feet_y"]
    for name in NAMES:
        im = Image.open(out / f"{name}.png")
        assert max(opaque_rows(im)) <= feet + 1, f"{name}.png keeps something under the feet (label or shadow)"
        dark_at_feet = sum(1 for x in range(im.width) if im.getpixel((x, feet))[3] and max(im.getpixel((x, feet))[:3]) < 100)
        assert dark_at_feet >= 30, f"{name}.png lost its feet: only {dark_at_feet} dark pixels on the feet line"
        mid = im.getchannel("A").getpixel((im.width // 2, feet - 30))
        assert mid == 0, f"{name}.png keeps the floor between the legs"


def test_wrong_key_colour_says_so(tmp_path):
    sheet = tmp_path / "sheet.png"
    sheet_flat(sheet)
    try:
        view_sheet.run(str(sheet), str(tmp_path / "views"), key=(255, 0, 255))
    except ValueError as e:
        assert "could not find four separate views" in str(e)
    else:
        raise AssertionError("a wrong key colour should stop the tool")
