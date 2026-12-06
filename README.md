# Bears Meet Bullets (Godot 4 remake)

A port of my original GameMaker Studio 2 game. No source project was available, so everything was recovered from the compiled `data.win`: the sprites (decoded from the texture page), the fonts, the room layout, and the logic of every object event (disassembled from bytecode). Open this folder in Godot 4.7 and press F5.

## How to play
You crash-landed. Stay fed, gather resources, build defenses. Bears start arriving from the east after about 80 seconds and keep coming faster.

| Key | Action |
|---|---|
| W A S D | Move |
| 1–7 | Pick a blueprint (campfire, shelter, furnace, wooden pickaxe, pickaxe, axe, turret) |
| Mouse | Place the blueprint |
| E | Build it. In a furnace, hold E to smelt 3 rock into 1 metal. |
| Tab / Esc | Cancel the blueprint |
| Space | Wake up from sleeping |
| R | Restart after dying |
| T / G | Debug keys from the original: instant death / one-shot god mode |

Progression: saplings give wood → wooden pickaxe → boulders give rock → axe, so trees give more wood → furnace → metal → turrets.
Berries and mushrooms restore hunger. Avoid the poison ones: poison mushrooms scramble your controls. Campfires burn bears, and you too.

## Code layout
- `scripts/core/game.gd` is the `Game` autoload: references to the player, game control and build cursor, plus `spawn()`, `nearest()` and `point_direction()`.
- `scripts/core/game_object.gd` (`GameObject`) is the base for every in-world object. Each physics tick runs the original GameMaker event order: alarms → step → motion → collisions → animation. Objects only fill in hooks (`_create`, `_step`, `_alarm`, `_collide`, `touched_by_player`); objects with no behaviour opt out of ticking with `_is_static()`.
- `scripts/core/game_sprite.gd` (`GameSprite`) plays sprite strips at their original fps; `sprite_data.gd` holds each sprite's frames, origin and collision mask.
- `scripts/core/game_control.gd`: kill counter, restart, and the debug keys.
- `scripts/objects/*.gd`: one script per object (player, build cursor, bear, turret, ...). Every number (costs, damage, timers) matches the original.
- `scripts/ui/hud.gd`: the HUD, using the original GUI coordinates and the original Arial/Papyrus bitmap fonts.
- `objects/*.tscn` are reusable scenes. `scenes/main.tscn` places all 323 original instances on the original layers (z-index matches GameMaker depth). Processing order follows the scene tree, so don't reorder those layers.

## Quirks kept on purpose
These are part of how the original plays and are preserved:
- Diagonal movement is faster: each held key moves you the full speed on its own axis.
- Bears deal contact damage every tick; campfires hurt you too.
- God mode (G) is a one-shot boost, not a toggle, and its 8 px/tick speed stays.
- Turrets fire one bullet per bear in range, but every bullet aims at the bear nearest the turret.

The `legacy` branch and the `base-version` tag hold the code before the rewrite.
