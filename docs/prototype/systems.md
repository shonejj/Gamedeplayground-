# Systems

!!! note "This is the earlier prototype"
    The project is now [Powderwing](../design/overview.md). This page describes the pixel-art role-playing prototype released as [v0.1.0](https://github.com/shonejj/Gamedeplayground-/releases/tag/v0.1.0). It is kept for reference.

What works today, what comes next, and which free add-on could help. "Later" items are ideas in a sensible order, not promises.

## Movement and platforming

**Works now:** run, jump with variable height, a short grace time after leaving a ledge (0.1 s), early jump presses remembered (0.12 s), double jump as an unlock, dodge, landing on a flat plane in side-on areas, return to safe ground after a fall.

**Later:** ledge grab, wall jump, moving platforms, one-way platforms.

**Jump limits for level building** (heights are tested, gaps are calculated):

| | Height | Gap on level ground |
|---|---|---|
| Single jump | 1.7 m | about 3.5 m |
| Double jump | 3.2 m | about 6 m |

Keep single-jump steps at 1.5 m or lower, and make "needs double jump" walls at least 2.5 m, so there is never doubt.

## Abilities and gates (metroidvania)

**Works now:** `Game.unlock("double_jump")`, saved with the game. The high wall in the ramparts is the first gate.

| Order | Ability | Opens | Also useful for |
|---|---|---|---|
| 1 | Double jump | High walls | Dodging ground attacks |
| 2 | Air dash | Wide gaps, thin barriers | Closing in on archers |
| 3 | Ember throw | Dark areas, wooden barriers | Lighting enemies and towers |
| 4 | Grapple | Hooks across chasms | Pulling light enemies |

Each ability must help in exploring **and** fighting. Show every kind of gate at least once before the player can open it, so they remember it.

**Map:** needed from Stage 2. [MetSys](../free-library.md#add-ons-for-godot) is the best-known free map add-on, but it is built for 2D rooms on a grid. Our rooms are 3D, so the plan is our own simple map: one drawn rectangle per camera zone, revealed on entry.

## Fighting

**Works now:** stamina, three-part enemy attacks (warn, lunge, recover), dodge that cannot be hit, hits that interrupt a warning, short freeze and shake on impact, knockback, a boss that stays beaten.

**Later:** a three-hit combo, a block with a perfect-timing parry, lock-on for bosses, two more weapons with different speed and reach, enemies that shoot, a boss with two phases.

**Enemy brains:** plain code while there are only a few types. If they grow complicated, use Beehave (written in Godot's own language, so it also works on the web).

## Survival

**Works now:** hunger over 8 minutes. An empty stomach slows stamina, but never kills. Bushes give berries, campfires let you eat and heal.

**Later:** warmth at night, day and night, cooking for bonuses, repairing camp.

Keep it light. Each need must create a choice ("push on or go back?"), not a chore. If testers only notice hunger when it annoys them, cut it.

## Tower defence

**Works now:** waves that follow a path, four building spots, towers with three levels, beacon health, win and lose, rewards.

**Later:** towers that slow, burn or block; flying enemies; repairing in the middle of a wave; a choice of path. The hero fights too, which makes it different from normal tower defence.

**Balance today:** a full defence is 19 enemies in 3 waves. Four fully upgraded towers hold it alone. No towers and no fighting loses. Both cases are tested on every change.

## Progress (RPG)

**Later:** spend scrap at camp on health, stamina, damage and tower upgrades. Charms that change how you play ("dodge leaves fire") are more fun than plus 5%, and cheaper to make than new weapons.

## Story

**Works now:** characters with a first and a later conversation, and story flags that are saved.

**Later:** branching talks, quests, short camera scenes. When this starts, add **Dialogue Manager** (MIT). It keeps text in simple script files that are easy to write and translate.

## Saving

**Works now:** saves at campfires to one small file, written safely so a crash cannot destroy it. It has a version number for future changes. Damaged files are refused without crashing.

**Later:** three save slots, and copying a save between devices.

!!! warning "Browser saves can disappear"
    Web saves live in the browser's own storage. Private windows and "clear site data" delete them.
