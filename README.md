# Bears Meet Bullets (Godot 4 remake)

A port of the GameMaker Studio 2 game in `../../survive_good_one/`. No source project was available, so everything was recovered from the compiled `data.win`: the sprites (decoded from the texture page), the fonts, the room layout, and the logic of every object event (disassembled from bytecode). Open this folder in Godot 4.7 and press F5.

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

## How it maps to the original
- `scripts/gm_object.gd` copies a GameMaker object: alarms, speed/direction motion, and a collision mask that follows the current sprite. Each tick runs alarms → step → motion → collisions.
- Each `scripts/objects/*.gd` is one original object, with its event code ported. Every number (costs, damage, timers) matches the original.
- `objects/*.tscn` are reusable scenes. `scenes/main.tscn` places all 323 original instances on the original layers (z-index matches GameMaker depth).
- The HUD (`scripts/hud.gd`) uses the original GUI coordinates and the original Arial/Papyrus bitmap fonts.
