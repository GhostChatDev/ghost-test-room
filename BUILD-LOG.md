# Build log — side-view action test room

## Session rule
One numbered step per session and draft pull request, following 07-BUILD-PLAN.
Merge/review each step before starting the next in a new session.
Keep implementation PRs under about 400 code lines; split into lettered parts
before coding when needed. Docs and tests do not count toward that code limit.
Step 0 recorded the brief. The continued implementation in this draft PR now
contains the small graybox prototype and its verification; it was not split into
the separate implementation PRs originally proposed below.

## Log
| Step | Date | What | Next |
|---|---|---|---|
| 0 | 2026-12-16 | Recorded the requested room, hero, combo, enemy, one tuning source, controls, graybox boundaries and acceptance checks; no game code or media. | Step 1: project skeleton, mapped inputs, room and smoke/export setup. |
| Prototype | 2026-12-16 | Added the room, mapped inputs, movement, combo, enemy and room flow; 45 behavior checks passed, SMOKE passed for 300 frames, Web/Linux exports succeeded, and scripted play ran 600 frames with 0 errors and 0 warnings. | Owner reviews feel and tests real controller/browser/phone input before any final art or audio. |

## Ordered prototype plan
1. **Skeleton/input:** Godot 4 Compatibility project, main scene, 60 Hz physics,
   floor/two platforms/walls, moving box, start/pause and mapped keyboard/pad/touch.
   Get godot-smoke kit; add its smoke/export setup and action coverage tests.
   Validate import, 300-frame smoke and Web/Linux export. No combat yet.
2. **Movement:** create FEEL.json first, load/validate it once, then implement
   acceleration, variable jump, grace, buffering and dash against those values.
   Add measured jump/grace/buffer tests and scripted movement play.
   Owner plays and approves feel before the next step.
3. **Sword action:** three phase-driven strikes and a temporary dummy, combo
   buffering/reset, single-hit tracking, freeze, knockback and visible feedback.
   Test phase windows, damage, freeze duration and combo boundaries; scripted play.
4. **Enemy:** replace the temporary dummy with one patrol/chase/telegraph/attack/
   recover/hurt/dead enemy; player damage, invulnerability, defeat/clear and retry.
   No extra hazard. Test transitions and damage/death rules, then scripted combat.
5. **Room flow/verification:** finish start/pause/retry input on all mappings,
   verify the complete room loop, rerun rule tests, smoke and Web/Linux exports,
   exercise the Web build in a browser and record any remaining limits.

Step 5 corresponds to room flow in the handbook; no new rooms are added.
Every implementation step updates this log and reports actual checks.
Later handbook stages (final art, story, audio, shipping) are outside this request.

## Starting feel references
From 02-GENRES precision-platformer guidance and 04-FEEL-AND-MOTION:
run 8 tiles/s, acceleration/braking 0.10 s, jump 3 tiles with 0.35 s apex,
fall gravity multiplier 1.7, jump-release rise-speed multiplier 0.5,
coyote/grace 0.10 s, buffer 0.10 s, hit freeze 3 frames at 60 Hz.
Project-specific proposed dash: 18 tiles/s, 0.12 s duration, 0.45 s cooldown.
Proposed sword startup/active/recovery frames: 4/3/8, 5/3/10, 7/4/14.
Enemy warning at least 0.30 s. These are targets, not measured results.
During implementation FEEL.json alone supplies all authored feel values;
references here are planning/history, not fallback values read by scripts.

## Risks and scope decisions
- Four gameplay verbs are required: run, jump, dash, sword. Keep all four because
  the user explicitly requested them; introduce movement before combat on screen.
- Central tuning overrides the handbook's duplicated script constants/enemy stats:
  use named typed values loaded from FEEL.json, not a second numeric source.
- Fixed frames and hit freeze must not discard queued inputs or repeat damage.
- A patrol enemy is not a platform pathfinder; keep its floor route navigable.
- Controller mappings can be checked automatically; actual hardware cannot be
  called tested without a real device run. Apply the same rule to touch phones.
- Web export success alone does not establish that browser input works.
- The full requested prototype spans later steps, not this documentation PR.
- No paid media generation or API integration is authorized or necessary.

## Step 0 verification
Repository inspection found only LICENSE before these documents were added.
There is no Godot project, runnable game or existing check suite at this stage.
Nothing was verified here by running the game, tests, smoke, exports or playtest.
No controller, phone, browser gameplay, visuals or audio was checked at step 0.
The step-0 deliverables were documents only.

## Prototype verification (2026-12-16)
- Godot 4.7.2: import succeeded; FEEL: PASS (45 checks, 0 failures).
- Actual jump measured 96.075 px with 0.350 s apex; grace accepted around 0.09 s;
  buffered jump fired on landing. Dash checked at 576 px/s.
- Each sword strike checked for startup, one damage event, knockback and three
  freeze frames. Enemy patrol/chase/warning/attack/recovery/death were exercised.
- SMOKE: PASS (300 frames, 0 errors, res://main.tscn).
- Web and Linux release exports succeeded. Web uses Compatibility rendering.
- Tool playtest: 10 seconds / 600 frames, 0 errors, 0 warnings, 33 nodes throughout.
  Scripted input landed all three combo strikes across the run and reduced enemy
  HP from 9 to 2. An earlier run exercised hero death. Behavior tests prove enemy death.
- Browser pictures from the tool showed the floor, platforms, walls, fighters and
  readable HUD; this is not proof of hardware-controller or touch input.
- Limits: original geometric graybox shapes only; no finished art, audio, real
  phone/controller testing, or manual browser-input test. No paid media made.
- Final export binaries were generated locally; they are not stored in Git.
- Review regressions: REVIEW: PASS (21 checks, 0 failures). Menu confirmation
  is consumed until released; zero optional effects/buffers remain valid; collision
  and sword overlap dimensions come from FEEL.json.
- Latest repeat: FEEL passed 45 checks; SMOKE passed 300 frames with 0 errors.
  Web/Linux exports succeeded. The 10-second tool run completed 600 frames with
  0 errors/warnings and reached hero defeat; it did not land sword hits.
- Latest Web picture: hero on lower platform, enemy on floor, readable HUD;
  geometric graybox only. Real controller/phone input and audio remain unchecked.
- Next: owner play/review and device checks; no extra content in this task.
