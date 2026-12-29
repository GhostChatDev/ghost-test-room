# Godot tools for any AI coding app

One folder, two doors to the same tools:

- **MCP** (apps with tools): `node tools/godot/server.mjs`
- **Shell** (agents that only have a command line): `node tools/godot/cli.mjs <tool> <op> key=value ...`

They need Node 18 or newer and Godot 4.7 on the PATH (or its whole path in `GODOT`). No packages, no build step, no plugin in the game (the one for the editor is off until somebody wants it). Only `library` uses the internet, and `studio op=shelf_add` for the add-ons that the shelf fetches from their makers. Everything works without the Godot editor and without a screen; for pictures on a Linux machine without a screen, `xvfb-run` must be installed. The tool `blender` also needs Blender, see below; all others do without.

`tools/studio.gd -- new` copies this folder and the settings below into every new game. `.gdignore` keeps Godot from importing or exporting it.

## For every folder on this computer: one line
Without this repository, for any game in any folder. It needs Node 18, nothing else: the studio (40 MB) goes to `~/.remi-studio`, Godot 4.7 is fetched if none is here, and the app's own settings get one entry `remi`. The old settings stay beside them as `*.before-remi`. It says all of that first and goes on when you press Enter (or with the word `yes` at the end).

```
curl -fsSL https://remi.ghostchat.tech/connect.js | node - claude-code        Mac, Linux
irm https://remi.ghostchat.tech/connect.js | node - claude-code               Windows, PowerShell
node tools/connect.js claude-code                                              from a clone
```

Instead of `claude-code`: `claude-desktop`, `cursor`, `codex`, `gemini`, `vscode`, `windsurf`, or several at once. `look` changes nothing and says whether there is a newer studio, `update` brings it, `off <app>` takes the entry out, `show <app>` prints it. `tools/connect.test.mjs` does all of it in an empty home. Not `npx` from GitHub: npm 12 fetches nothing from git unless it is told to.

## Switch it on in one folder
Open the repo (or the game) as the project folder. These files are already here; the app may ask once whether you trust them.

| App | File | What it says |
|---|---|---|
| Claude Code | `.mcp.json` | `{"mcpServers": {"godot": {"command": "node", "args": ["tools/godot/server.mjs"]}}}` |
| Cursor | `.cursor/mcp.json` | the same with `"${workspaceFolder}/tools/godot/server.mjs"` |
| VS Code | `.vscode/mcp.json` | `{"servers": {"godot": {"type": "stdio", "command": "node", "args": [...]}}}` |
| Codex | `.codex/config.toml` | `[mcp_servers.godot]`; read only in a trusted project |
| Gemini CLI | `.gemini/settings.json` | `mcpServers` as above |
| OpenCode | `opencode.json` | `{"mcp": {"godot": {"type": "local", "command": ["node", "tools/godot/server.mjs"]}}}` |

These read no file of the project, or not surely. Put the whole path of the folder in their own settings:

| App | Where | What |
|---|---|---|
| Windsurf | `~/.codeium/windsurf/mcp_config.json` | `{"mcpServers": {"godot": {"command": "node", "args": ["/path/to/tools/godot/server.mjs"], "env": {"GODOT_PROJECT": "/path/to/game"}}}}` |
| Claude Desktop | Settings > Developer > Edit Config | the same |
| Zed | `settings.json` | `{"context_servers": {"godot": {"command": "node", "args": ["/path/to/tools/godot/server.mjs"], "env": {"GODOT_PROJECT": "/path/to/game"}}}}` |

**Only a shell** (Ghost Code and others): nothing to switch on.

```
node tools/godot/cli.mjs list                              every tool and op
node tools/godot/cli.mjs help project set                  the keys of one op, with an example
node tools/godot/cli.mjs project input_set jump space,pad_a
node tools/godot/cli.mjs handbook read "36 §2"
node tools/godot/cli.mjs project set --json '{"name": "display/window/size/viewport_width", "value": 640}'
```

On Windows, long JSON is easier from a file: `--json @args.json`. Exit code: 0 good, 1 something is red or was refused, 2 the command was not understood.

## The tools
Ask `help` for the keys: the lists that the apps get are short on purpose. `help story` shows them working together: every call that makes a small room to play (tiles, a hero, a door that a plate opens) from an empty project. `tests/story.test.mjs` makes that room and walks through it.

<!-- tools: made by table.mjs -->
| Tool | For what | Ops; (r) runs code of the game |
|---|---|---|
| `help` | The full text for a tool or one op, with keys and an example. Ask it before you guess. | tool, op |
| `handbook` | How to make a good game. Ask routes for your job; read only those. | find, read, routes |
| `studio` | Makes a new game that plays, checks it, adds kits and foes. | kinds, new (r), check (r), add (r), kits, kit_add, shelf, shelf_add (r) |
| `project` | Settings, keys, autoloads, files, text search, import, export. | info, get, set, inputs, input_set, input_remove, autoload_set, autoload_remove, files, search, import (r), broken (r), exports, export (r) |
| `script` | GDScript and shaders. check after every change: all errors and warnings in seconds, also a method that no class has. outline before you read a file. | check (r), outline, uses, rename (r) |
| `docs` | The manual of the installed Godot. Look here when you are not sure of a name. | class, member, search |
| `scene` | Scenes: look, build, change, check. Steps are like {"do":"add","type":"Sprite2D","name":"Body","in":"Hero","set":{"position":[0,-8]}}. | tree, get, new (r), edit (r), check (r) |
| `resource` | Resources (.tres): materials, themes, curves, your classes. One for a single scene is made there: {"new":"CircleShape2D","radius":6}. | kinds (r), get, new (r), set (r), frames (r), theme (r), gradient (r), curve (r), noise (r), material (r), shader_material (r) |
| `animation` | Animations of an AnimationPlayer or of a library (.tres). A track: {"node":"Hero/Body","prop":"position","keys":[[0,[0,0]],[0.2,[0,-4],"out"]]}. | list, get, make (r), set (r), remove (r), check (r) |
| `tiles` | Rooms as rows of signs: ["#....#", "######"], "." is empty. set_make makes a TileSet from a sheet. | set_make (r), paint (r), read (r), autotile (r) |
| `asset` | Pictures, sounds, models: measured facts, import settings, colours, the cells of a sheet. | info, slice, palette, import_get (r), import_set (r) |
| `library` | Free photographed surfaces, skies, models (CC0), ready to use in the game. | find, get (r) |
| `blender` | 3D models: from a recipe, facts, picture, to .glb, lighter, shade, sheet. | info, look, make, convert, lighten, bake, sheet, run (r) |
| `game` | Plays the game as a player does. It waits between two calls: press, look, measure. | start (r), stop, state, step (r), input (r), until (r), tree (r), get (r), set (r), call (r), eval (r), shot (r), strip (r), ui (r), click (r), scene (r), perf (r), record, replay (r), errors |
| `look` | Pictures of one scene, one move with measured faults, before and after, a movie. After every visible change. | scene (r), move (r), moves (r), compare, movie (r) |
| `test` | Runs the tests: what is red and why. After every change. playtest: is it too hard, and where? | list, run (r), playtest (r) |
| `editor` | The Godot editor a person has open, only when they ask: see, change with undo. | on, off, state, selection, open_scene (r), reload (r), edit (r), undo (r), save (r), shot |
<!-- end of tools -->

## Models, surfaces, skies
```
node tools/godot/cli.mjs library find "red brick" kind=surface
node tools/godot/cli.mjs library get red_brick_03 wrap=true           a material that lies on any shape in its true size
node tools/godot/cli.mjs blender look art/barrel.glb                  facts, what is wrong for a game, a picture from three sides
node tools/godot/cli.mjs blender lighten art/barrel.glb 3000          art/barrel_light.glb, and _light_far.glb for far away
node tools/godot/cli.mjs blender bake art/barrel_light.glb what=both fine=art/barrel.glb
node tools/godot/cli.mjs blender sheet art/hero.glb to=art/hero.png size=48,64 move=walk view=four
```

- **Blender** is taken where it is: the program that `BLENDER` names, the module of `node tools/setup.mjs blender` (in the studio; 430 MB, 1 GB on the disk, needs Python 3.13), a Python that has `bpy` (`python3`, or `blender-python` as on Ghost Code's machines), or a Blender on the PATH. It runs without a window and draws on the processor, so it needs no screen and no graphics card. Blender is GPL: it stays a tool on the machine, nothing of it goes into a game. What you make with it is yours.
- **The library** is Poly Haven, all CC0. It asks `api.polyhaven.com` and `dl.polyhaven.org`, and sends the name of the thing and the word `godot-studio-tools`, nothing about you or the game. Every file is checked by its sum and kept in the cache folder of the user (`library`), so the second time needs no network. Each thing gets a line in the game's `CREDITS.md`.
- Shade baked into the points of a model (`bake`, `what=corners`) is only seen when the material asks for it. `tools/shade_import.gd`, which `bake` puts into the game, does that at each import.

## The running game
`game start`, then press and look: nothing moves between two calls, and the same moves give the same game to the last digit. `help game` tells how a new game was played to its goal, every line as it was typed.

```
node tools/godot/cli.mjs game start
node tools/godot/cli.mjs game until 'hero.position.x > 300' do='hold right,tap jump at 40' show=hero.position,hero.hp
node tools/godot/cli.mjs game strip around=hero do='tap attack'
```

How it works: `lib/live.mjs` starts the game and speaks with `gd/bridge.gd`, which is Godot's main loop for that time; `lib/moves.mjs` and `gd/bridge_hand.gd` make real input of "tap jump at 20", in that step. The project gets no plugin, no autoload and no file, and its saves are not touched: `user://` is a folder of our own, another one for each app that plays at the same time.

If the server is killed hard, the game ends by itself within seconds. The line of an endless loop is told on Linux about nine times in ten; on Windows not at all, on macOS nobody tried.

## Which project
`project=<folder>` (shell: `--project`), else `GODOT_PROJECT`, else the folder upwards, else the game that this folder lies in. Paths are seen from the project; `res://` works too. In a game, `handbook`, `kits`, `new` and the shelf look for the studio in `STUDIO`, then behind the path in the game's AGENTS.md.

| Variable | For |
|---|---|
| `GODOT` | whole path of the Godot program |
| `GODOT_PROJECT`, `STUDIO` | see above |
| `JOBS` | how many Godots run at once (2) |
| `BLENDER` | whole path of a Blender program, or of a Python that has `bpy` |
| `STUDIO_CACHE` | our own notes: which import was done, which game runs, pictures of the last day |
| `FFMPEG` | whole path of ffmpeg, for movies |

## What runs code, and what does not
- **The ops with (r) run the code of the game with your rights**, like pressing Play: tests, a new game, a running game, and also the import, `script check` and `script rename` (autoloads and `@tool` scripts start with them). We do not pretend to look through that code. Use them only in projects you trust.
- All other ops read and write files. Settings are read as data, in an empty project, so a broken game can be read too.
- `blender run` runs a Python script with your rights. All other ops of `blender` never run code that lies in a `.blend`, and a model that wants files from outside of the project is refused.
- Writing stays inside the project, also through links, and never touches `.git` or `.godot`. The one exception makes a project: `studio new` fills an empty folder that you name. Reading goes to the project and the studio.
- Files are written beside the old one and then renamed; a setting that Godot could not read again is never written.
- A program has a time limit and ends as a whole tree, also when the app closes or a call is cancelled.
- A running game listens to nobody but us: 127.0.0.1, a port of the system, a new secret word for each start. In the shell a small process (`keeper.mjs`) holds it between two commands; it goes when the game ends or after 10 minutes without a command.
- An open editor is only reachable after `editor on`, which puts the small plugin `editor-link/` into `project.godot`. It listens on 127.0.0.1 too, with a new word for each start in a file that only this user can read. Every edit is one step of the editor's own undo list and is not saved by itself. In an import or an export it does nothing.
- An engine error is red, also when Godot ends with exit code 0.

## Add a tool
Write `tools/<name>.mjs` as the head of `lib/registry.mjs` shows. Nothing else has to change: list, help, shell and MCP have it. Then `node tools/godot/table.mjs`, and `node --test tools/godot/tests/*.test.mjs`: every description must be whole, and the list for the apps must stay under 14,000 characters.

| File | What |
|---|---|
| `lib/context.mjs` | everything an op gets as `ctx` |
| `lib/words.mjs`, `lib/args.mjs` | refusals, the nearest right name, cutting; types of keys |
| `lib/godot.mjs`, `gd/job.gd` | run Godot, give a job to a `.gd` file and get a value back |
| `gd/start.gd`, `gd/inside.gd` | start a job also where the game calls untyped code an error; a job that needs the classes and pictures of the game, without its autoloads |
| `gd/doc.gd`, `gd/nodes.gd`, `gd/place.gd` | a `.tscn` or `.tres` as text: read it, know its nodes, change only the lines that are meant |
| `gd/fit.gd`, `gd/things.gd` | a value from JSON gets the type that the property has, or a sentence says what would fit |
| `lib/scenes.mjs` | one change of a scene or resource: tried first, then written, all or nothing |
| `lib/sound.mjs`, `lib/model.mjs`, `lib/imports.mjs` | loudness (BS.1770-4) and clipping; what is in a `.glb`; the `.import` file |
| `lib/run.mjs`, `lib/log.mjs` | programs with a limit; errors as file, line, text |
| `lib/paths.mjs`, `lib/files.mjs` | the fence; files, one at a time |
| `lib/kept.mjs`, `keeper.mjs` | what lives on between two calls |
| `lib/gdscript.mjs`, `lib/gdtypes.mjs` | our reader of GDScript; whose a name is |
| `lib/editor.mjs`, `editor-link/` | the way to an open editor; the plugin in it |
| `lib/blender.mjs`, `blender/*.py` | where Blender is, and a job for it; what the jobs do in there |
| `lib/haven.mjs`, `lib/sky.mjs` | the list and the files of the library; where the sun stands in a photographed sky |
| `lib/manual.mjs` | the manual of the installed Godot, copied once into the cache folder of the user |

## Scenes and resources are changed as text
The tools `scene`, `resource`, `animation` and `tiles` never let Godot save a file anew: one new value is one changed line, and comments, uids and values of instances stay. A change is first loaded by Godot beside the project; if it does not load, the old file stays. They change what is saved, so a game that runs now, or a scene that is open in the editor, does not see it before it is loaded again.

## Not proven
The tests speak the protocol like an app does, but nobody has clicked through each app above. Windows and macOS were not tried. If the server itself is killed hard (not closed), a Godot that is just at work is not ended with it. Blender was tried as the module 5.3.1 on Linux; a whole Blender program, other versions, macOS and Windows were not. The link to an editor was tried with one editor on a hidden screen; `script` reads no code inside of scenes and no C#.
