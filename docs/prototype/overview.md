# The game

!!! note "This is the earlier prototype"
    The project is now [Powderwing](../design/overview.md). This page describes the pixel-art role-playing prototype released as [v0.1.0](https://github.com/shonejj/Gamedeplayground-/releases/tag/v0.1.0). It is kept for reference.

!!! note "What is decided and what is a placeholder"
    The genre mix, the look and the changing camera are your decisions. The names (Hollow Camp, Beacon Field, Slime King), the elder's lines, the ability order and the single-player assumption are placeholders to react to.

## In one paragraph

You wake at a cold camp. The beacons that kept the dark away have gone out. You explore outward, learn abilities that open old paths, fight careful one-on-one battles, gather what you need to last, and relight beacons by defending them through the night. Every lit beacon makes the world safer and moves the story on.

## How the genres fit together

The danger of mixing this many genres is that they feel like separate games. One loop ties them together:

1. **Explore** (metroidvania, platforming): find scrap, food, secrets and new abilities.
2. **Fight** (light souls-like): win materials and clear the way to a beacon.
3. **Rest** (survival): eat, heal, save and craft at a campfire. Enemies come back.
4. **Defend** (tower defence): spend what you gathered to hold a beacon through waves.
5. **Grow** (RPG, story): a lit beacon unlocks upgrades, a story scene and the next region.

What you gather in 1 and 2 pays for 4, and 4 unlocks more of 1. If an idea does not feed this loop, leave it out.

## Every area picks its own camera

| Kind of area | View | Why |
|---|---|---|
| Hub, exploring | Corner view, 45°, can turn | Shows depth and secrets behind things |
| Platforming | From the side, movement locked to a line | Jumps are easy to judge |
| Tower defence | High, 50° tilt | See the whole path |
| Boss | Closer and lower | See the wind-up, feel the size |
| Story moment | Closest, slow turn | Mood |

Rules that keep this comfortable: change the angle only when entering an area, never in the middle of a jump or fight, and keep "right on the stick" meaning "right on the screen".

## Lighter than a souls-like

| Kept | Softened |
|---|---|
| Enemies show their attack before it comes | Long, clear warnings (0.5 to 0.8 s) |
| Stamina limits attacks and dodges | It refills fast, and any amount left allows one more action |
| Resting brings enemies back | Bosses stay beaten |
| Dying drops what you carry | Only scrap, never abilities or story progress |
| | Falling costs one health, not your life |

## Questions for you

These change the plan, so they are worth settling early:

- **Name** of the game, and of the hero.
- **Tone:** cosy and strange, or dark and serious?
- **Length:** a 2 to 3 hour game is realistic for a very small team. 10+ hours usually takes years.
- **Single-player only?** Adding online play later means rebuilding most systems, so it is a decision for now.
