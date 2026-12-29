# TEAM: several agents make this game together

Only for a big job: at least two parts that never touch the same file. A small job is done faster by one.

Three rules, everything else follows from them:

1. **Everyone has their own files.**
2. **There is one list.**
3. **Only one joins it all together.**

## Who does what

| Role | Makes | Own files (nobody else writes there) | Tools |
|---|---|---|---|
| Builder | movement, foes, rooms, the boss as a gray box | `game/`, `tests/` | the Godot tools (`tools/godot`) |
| Maker | sprites, 3D things, sounds, music | `art/` | `tools/pictures`, Comet Kit if it is connected |
| Judge | plays, films, measures, joins | `BOARD.md`, `CONTRACT.md`, the main branch | `test`, `look` |
| The person | says yes or "feels wrong" | nothing | hands and eyes |

The judge builds nothing. Who builds never judges their own work.

## The one list: BOARD.md

Lies in the game's folder. Only the judge writes in it; the others report to the judge.

```
# Board: Jazz boss
Now: phase 1 as gray boxes

| # | Task | Who | Done when | State |
|---|------|-----|-----------|-------|
| 1 | Boss walks, warns, strikes 3 ways | Builder | test player sees every warning, 20 rounds without an error | working |
| 2 | Song, 120 beats a minute, 3 strengths | Maker | beat list matches the sound to 10 ms, loops without a gap | done, joined |
| 3 | Parry on the beat | Builder | window 120 ms, hit score names no weak point | waits for 1 and 2 |

Weakest thing right now: the parry has no punch
Waits for the person: play the gray boxes
```

States: open, working, done, joined, sent back (with one reason). At most one task "working" for each role.

## Agreed first: CONTRACT.md

Numbers both sides need, written down before anyone starts. Then builder and maker work at the same time, and it fits.

```
hero: 64 px high, stands at the bottom middle, looks right
boss: 160 px high
strike: warning 0.40 s, hit at 0.55 s, back at 0.90 s
song: 120 bpm, 4 beats a bar, starts at 0.000 s
files: art/boss/idle.png, art/boss/strike.png, art/song_1.wav
missing yet? A gray box of the same size and a click on the beat stand in.
```

A number changes only through the judge, and both sides are told.

## One round

1. The judge writes the next two or three tasks. No two of them need the same file.
2. Builder and maker work at the same time, each on a branch of their own.
3. Each says "done" with a proof: a green test, a film, a sound. No proof, not done.
4. The judge joins one after the other, runs all tests, lets the test player play, watches the film.
5. The judge names **the one weakest thing**. That is the next task.
6. At the marks below everything stops until the person has played.

## Where the person decides

- The idea in three sentences.
- The gray boxes: is it fun? **No art before this yes.**
- One finished picture and ten seconds of music: is this the look and the sound?
- The whole fight, before it is published.

## So that it doesn't go wrong

- A file name always with its folder: `site/index.html` and `index.html` are two files.
- Before joining: did a file shrink a lot, or change without a reason? Then ask, don't join.
- Stuck twice on the same thing: someone else takes over, with a note of what was tried.
- A test is never made softer so that it turns green.
- Budget for each task. Used up: stop, save, say what is left.
- Three agents first. A fourth only when a list shows that one of them is always the one waited for.
