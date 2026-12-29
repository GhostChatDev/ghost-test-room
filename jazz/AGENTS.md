# Jazz

A Godot 4.7 boss fight on the beat: a jazz musician in three parts. It is in gray boxes: play it, and make it feel right, before any art.

## First: play it
Three parts, three warnings: horn up or leaning back, guard just before it lands; foot up, jump. Say how the parry feels before any art.

## Commands (in this folder; on Windows Godot's `_console.exe`)
| | |
|---|---|
| Play | `godot` |
| Test all | `godot --headless -s tools/studio.gd -- check` (`check rules`: the beat and the delay) |
| How hard it is | `node tools/godot/cli.mjs test playtest times=100 skill=all` |
| Tune | `godot --headless -s kit/sound/tools/make_sounds.gd -- res://game/tune.txt`, import |

"Could not find base class": import once. Any SCRIPT ERROR is red, also with exit code 0.

## What to change where
| Wish | Place |
|---|---|
| When it attacks and with what, how long it warns (in beats) | `game/chart.json` |
| Damage, reach, how long it stands open, how much gets through; its boxes | `game/boss.gd` |
| The music: 120 beats a minute, three strengths by heat | `game/tune.txt`; every beat in ms: `game/beats.json` |
| Tapping how late the sound is heard | `game/delay.gd` |
| Where it stands, when it wakes, what the corner says | `game/arena.gd` |

## Next jobs: read only these sections
In the studio, `../../../tmp/refs/GhostChatDev/remi-2d-and-3d-studio`: `grep "^36" CONTENTS.md` gives the lines of 36.
| Job | Sections |
|---|---|
| The boss, its attacks | 36 §4-5, 34 §4-5 |
| Hits, freeze, shake | 04 §3, 36 §2-3 |
| Music and sound | 05 §1-4, 40 §8-9 |
| Art, animation | 24 §1-5, 40 §1-4 |
| Shipping | 08 §9, 09 §1-5 |

## Rules
- Every attack lands on a beat or half beat and has a warning shape of its own.
- A usual test player wins 30 to 70 of 100, never by standing still or mashing.
- Never change `kit/`. Tests first, never weaken one. Own names, looks, music. Say what you did not check.
- Big job: `TEAM.md`.
