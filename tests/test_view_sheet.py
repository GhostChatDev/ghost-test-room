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
W, H = 1200, 500
FEET = 440
HEAD = 80
NAMES = ["front", "three_quarter", "side", "back"]


def draw_figure(d, cx, body):
    """A tall dark body with two legs and a floor patch between the legs, drawn in `body`."""
    d.rectangle((cx - 30, HEAD, cx + 30, 330), fill=body)
    d.polygon([(cx - 12, 300), (cx + 12, 300), (cx + 4, 400), (cx - 4, 400)], fill=KEY)
    d.rectangle((cx - 30, 330, cx - 12, FEET), fill=body)
    d.rectangle((cx + 12, 330, cx + 30, FEET), fill=body)


def sheet_flat(path):
    im = Image.new("RGB", (W, H), KEY)
    d = ImageDraw.Draw(im)
    for n in range(4):
        draw_figure(d, 150 + n * 300, (40, 30, 30))
    im.save(path)
    return im


def sheet_gradient(path):
    """Grey gradient, each figure with a pale floor patch between the legs, a wide soft shadow under the feet and a dark label under that."""
    im = Image.new("RGB", (W, H))
    px = im.load()
    for y in range(H):
        for x in range(W):
            g = 215 - int(60 * (((x - W / 2) / (W / 2)) ** 2 + ((y - H / 2) / (H / 2)) ** 2) / 2)
            px[x, y] = (g, g, g + 2)
    d = ImageDraw.Draw(im)
    for n in range(4):
        cx = 150 + n * 300
        d.ellipse((cx - 90, FEET - 8, cx + 90, FEET + 16), fill=(150, 150, 152))
        draw_figure(d, cx, (40, 30, 30))
        d.rectangle((cx - 12, 320, cx + 12, 395), fill=(178, 178, 180))
        d.rectangle((cx - 30, FEET, cx + 30, FEET + 3), fill=(60, 60, 62))
        d.rectangle((cx - 25, FEET + 28, cx + 25, FEET + 42), fill=(70, 70, 72))
    im.save(path)
    return im


def opaque_rows(im):
    alpha = im.getchannel("A")
    return [y for y in range(im.height) if alpha.getbbox() and any(alpha.getpixel((x, y)) for x in range(im.width))]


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
        for r, g, b, a in im.getdata():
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
    assert not any((out / f"{n}_extra.png").exists() for n in NAMES)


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
        assert dark_at_feet >= 40, f"{name}.png lost its feet: only {dark_at_feet} dark pixels on the feet line"
        alpha = im.getchannel("A")
        assert alpha.getpixel((im.width // 2, feet - 60)) == 0, f"{name}.png keeps the floor between the legs"


def test_wrong_key_colour_says_so(tmp_path):
    sheet = tmp_path / "sheet.png"
    sheet_flat(sheet)
    try:
        view_sheet.run(str(sheet), str(tmp_path / "views"), key=(255, 0, 255))
    except ValueError as e:
        assert "nothing was found" in str(e)
    else:
        raise AssertionError("a wrong key colour should stop the tool")
