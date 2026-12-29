# People in the arcade look

Grown people of clay, dressed piece by piece, lit by Blender, painted as pixels: hard dark line, few tones, folds, a face set by hand. One figure makes the picture on a design sheet and every move of a game.

| File | What it is |
|---|---|
| `draw.py` | the light (Blender, no graphics card) and the painter: tones, dark line, folds, the fine light edge |
| `wardrobe.py` | a body that stands in any pose, and everything it can wear or hold: coats, capes, mail, fur, hats, hair, weapons |
| `cast.py` | who they are: stance, clothes, colours, face. A new person is one function of ten lines |
| `move.py` | which bones carry which piece, and how cloth and hair follow |
| `bake.py`, `sheet.py` | all moves of a game, painted and packed for `SprSheet`, two dots in each px (`"grain": 2`) |
| `join.py` | moves that one sheet has and another one of the same person lacks: carried over, not painted twice |

Needs Python 3.13 with Blender as a module: `node tools/setup.mjs blender`.

1. Look at a person: `python3.13 cast.py mira shots`. LOOK at it, change, again.
2. Write down the moves, in the folder of the game: `godot --headless -s kit/draw/tools/bones.gd -- body=res://game/hero_body.gd shown=1 out=bones.json`
3. Try some: `python3.13 bake.py mira bones.json work at=idle:loop:0,run:loop:4`
4. All of them, four at a time, about eight minutes for 600 pictures: `python3.13 bake.py mira bones.json work part=0/4` (and 1/4, 2/4, 3/4). A foe that keeps its weapon in its picture: `armed=1`.
5. `python3 sheet.py work bones.json art/hero`, then `godot --headless --import`.

The numbers of a blow do not change: hand and weapon stay in px of the game. After a new move paint only that (`clips=palm,elbow`) into the same folder and pack again.
Our own people only. A picture that somebody shows is a feeling for style, never a person to copy.
