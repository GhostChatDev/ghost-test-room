# Side-view action test room — game brief

## Status and scope
Step 0: approved request recorded; implementation has not started.
Working label: Side-view action test room (descriptive, not a release title).
Engine: Godot 4, typed GDScript, Compatibility renderer.
Genre: small side-view action-platformer prototype, not a full game.
Presentation: original graybox shapes; no story or generated media.

## Pitch and loop
Run, jump and dash around one room, land a three-hit sword combo on a patrolling enemy, then retry.
The first 30 seconds introduce movement before the enemy can reach the hero.
No campaign, unlocks, inventory, hazards, extra rooms or online features.
Target session: a few minutes of repeated movement and combat tests.

## Room
- One bounded side-view room with one floor, exactly two raised platforms and walls.
- Hero and enemy start apart; the hero can learn movement safely.
- Floor-level patrol space stays navigable by the enemy without jumping.
- Platforms provide ledges for jump-grace testing and combat spacing.
- Readable HUD: player health, enemy health, combo step and controls.
- Start, pause/resume, defeat/room-clear and immediate retry states.

## Hero
- Accelerated horizontal run with responsive stopping.
- Variable-height jump, buffered input and short grace after leaving a ledge.
- Horizontal dash in the facing direction, with duration and cooldown.
- Three-hit sword combo: startup, active and recovery phases per strike.
- Buffer a follow-up attack during its allowed window; reset after expiry.
- Each strike damages a given enemy only once, during its visible active phase.
- Successful hits cause a tiny world freeze, visible feedback and knockback.
- Health, brief post-hit invulnerability and an unambiguous defeat state.
- No dash invulnerability or attack cancellation promised in this version.

## Enemy
One original geometric sparring enemy, without a fictional name or backstory.
States: patrol, chase, telegraph, attack, recover, hurt and dead.
Warn with a visible pose/shape before dealing damage; do not rely on color alone.
Lock attack direction during the warning so dodging is fair.
Dead enemies stop attacking and taking hits; show room clear and offer retry.
No additional hazard: the enemy is the only damage source.

## Controls (planned, not device-tested)
| Action | Keyboard | Xbox / PlayStation | Touch |
|---|---|---|---|
| Move | A/D or left/right arrows | Left stick or d-pad | Left/right edge buttons |
| Jump | Space | A / Cross | Jump button |
| Dash | Shift | B / Circle | Dash button |
| Sword | J | X / Square | Attack button |
| Pause/resume | Escape | Menu / Options | Pause/resume button |
| Start/retry | Enter or visible button | A / Cross | Visible button |

All gameplay actions use Godot's Input Map, including touch-generated actions.
Touch controls: landscape, at least 48 px, outside the action area.
Keyboard and controller are required; touch is the studio baseline.
No mouse aiming or one-handed phone play is required.

## One tuning source
FEEL.json will be the sole authored source of movement and combat feel values.
Load and validate it once; scripts use named, typed values, not duplicate numeric defaults.
Every entry states its unit: pixels, tiles, seconds, frames or tiles/second.
Physics runs at 60 steps/second. Frame windows use that fixed step.
Include run acceleration/braking, jump height/apex/gravity/cut/grace/buffer,
dash duration/speed/cooldown, each combo phase/window, freeze, knockback,
hurt invulnerability, enemy speeds/ranges/warnings/recovery, damage and health.
Room geometry and UI layout are not movement/combat tuning values.
Do not create a second tuning source in enemy resources or player constants.

## Starting targets (not measured yet)
These are proposed values to be authored in FEEL.json during movement/combat work.
- Run: 8 tiles/second; reach full speed and stop in about 0.10 seconds.
- Jump: 3 tiles high, 0.35 seconds to apex; falling gravity 1.7 times rising gravity.
- Jump release: halve upward speed; ledge grace 0.10 seconds; buffer 0.10 seconds.
- Dash: initial target 18 tiles/second for 0.12 seconds; cooldown 0.45 seconds.
- Sword startup/active/recovery at 60 Hz: 4/3/8, 5/3/10, 7/4/14 frames.
- Successful-hit freeze: 3 frames. Enemy warning: at least 0.30 seconds.
Remaining combat values must be named in FEEL.json before their code is added.
Tune one value at a time, measure it, and record changes in BUILD-LOG.md.

## Acceptance checks for the finished prototype
1. Floor, two platforms and walls contain a playable hero in one room.
2. Run, variable jump, ledge grace, buffered jump and dash work through mapped input.
3. Three combo strikes have tested phase windows, one hit per target per strike,
   tested buffering/reset, hit freeze and knockback.
4. Enemy patrol/chase/telegraph/attack/recovery/hurt/death transitions are tested;
   player damage, invulnerability, defeat, pause and retry work.
5. All movement/combat tuning comes from validated FEEL.json.
6. Web export builds and browser input is exercised; Linux export builds.
7. Headless rule tests, a 300-frame smoke run and scripted play report real results.
8. Jump tests measure height/apex within 5% of targets; a jump 0.09 seconds after
   leaving a ledge succeeds and 0.12 seconds after fails; landing buffer is exercised.

## Verification limits
A successful export is not proof of browser play or controller hardware support.
Use godot-smoke kit commands and the playtest tool when available.
Report actual errors, measurements and export outcomes, never planned passes.
A scripted run cannot judge subjective feel, appearance or audio quality.
Real controllers, real phones, browser families and operating systems stay
explicitly not checked unless actually exercised. Owner play feedback gates feel approval.
Step 0 has no project to import, test, export or play.

## Originality, money and exclusions
No copied characters, names, story, levels, logos, music or art.
No named fictional characters are introduced, so no brand-name clearance is claimed.
Only original geometric graybox presentation; final art is outside this prototype.
No paid generation, sound assets, API calls, monetization or accounts are required.
No release/store work, multiplayer, mobile packaging or extra enemies in this scope.
