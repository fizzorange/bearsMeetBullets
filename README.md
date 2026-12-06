# Bears Meet Bullets (Godot 4 remake)

A port of my original GameMaker Studio 2 game. No source project was available, so everything was recovered from the compiled `data.win`: the sprites (decoded from the texture page), the fonts, the room layout, and the logic of every object event (disassembled from bytecode). Open this folder in Godot 4.7 and press F5.

## Main menu
- **Start** creates a new world: type a seed (any number or text; the same seed always makes the same world) or leave it empty for a random one. The seed is shown in the top right in-game. The world is hosted for others to join: With Steam running it opens a Steam lobby (no port forwarding needed); otherwise it hosts by IP on port 7777 and shows your address in the top right.
- **Join** lists Steam games you can join (with Refresh), or connects to an IP host by address and port (their LAN IP, or their public IP if they've port-forwarded UDP 7777).
- **Settings** has Master, Music and Sound Effects volume sliders (saved between sessions).

### Steam
Steam networking uses [GodotSteam](https://godotsteam.com) 4.24 (GDExtension, in `addons/godotsteam`, 64-bit Windows/Linux/macOS) and Valve's free test app **Spacewar (app id 480)** until the game has its own app id. Steam must be running and logged in. Everyone testing on Spacewar shares one lobby pool, so our lobbies are tagged `game=bears_meet_bullets` and the Join list only shows those. Friends can also use "Join Game" on you in the Steam friends list while their copy of the game is running. Each player needs their own Steam account (you can't join your own lobby from a second copy on the same account). `scripts/core/steam_net.gd` wraps it; without Steam the game falls back to IP multiplayer. Force IP with `-- --no-steam`.

### Multiplayer
Like a Minecraft server: the host's game runs the world and everyone else joins it. Joining players are sent the world's layout by the host. Dedicated servers take `--seed=`. You can also run a dedicated server with no player of its own:

    godot --headless --path . -- --server --port=7777

Each player has their own health, hunger, tools and resources. Bears chase the nearest player. Smelted metal goes to whoever put the rock in the furnace. With other players around, R respawns just you at the crash site and your body stays where you died; when you're playing alone it restarts the whole world as before.

Skins go by join order: the host (or first player) uses `spr_player`, the second `spr_player2`, the third `spr_player3`, and everyone after that `spr_player3` in a shade of grey.

Movement is smoothed for internet play: your own player moves instantly on your screen (client-side prediction, corrected against the server), other players are drawn ~130 ms in the past, blended between server snapshots, and bears are extrapolated along their last known path. Tested through a simulated connection with 120 ms delay, ±40 ms jitter and 3% packet loss.

For testing you can skip the menu with `-- --host` or `-- --join=ADDRESS:PORT`.

## How to play
You crash-landed. Stay fed, gather resources, build defenses. The world is generated from the seed (`scripts/core/world_gen.gd`): 19200x10800, 4x as wide and tall as the original map, made of biomes modelled on it: meadows with a bit of everything, thick forests full of trees and mushrooms (poison ones too) but no rocks, rocky areas with lots of boulders and few trees, and berry patches. The crash site is in a clearing in the middle. Bears spawn off screen to the east of a player, right away at 0.03 bears per second (BPS). 1 in 100 is a big bear (`spr_bear2`) with 5x the health that runs as fast as you. Bears push against each other to get to you, forming a jostling crowd; big bears shove through the slower ones. The spawn schedule currently runs 3x fast for testing (`SPAWN_TIME_SCALE`). The rate creeps up over time, every kill adds 0.002 BPS, and after 5 minutes it doubles every 2 minutes (capped at 5000 bears on the map). The top left shows your kills, how many bears are on the map, and the current BPS. The numbers are at the top of `scripts/core/swarm.gd`.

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

Progression: saplings give wood → wooden pickaxe → boulders give rock → furnace → metal → pickaxe, axe (trees give more wood) and turrets. The pickaxe and axe cost 5 wood and 5 metal.
Berries and mushrooms restore hunger. Avoid the poison ones: poison mushrooms scramble your controls. Campfires burn bears, and you too.

## Code layout
- `scripts/core/game.gd` is the `Game` autoload: references to the player, game control and build cursor, plus `spawn()`, `nearest()` and `point_direction()`.
- `scripts/core/game_object.gd` (`GameObject`) is the base for every in-world object. Each physics tick runs the original GameMaker event order: alarms → step → motion → collisions → animation. Objects only fill in hooks (`_create`, `_step`, `_alarm`, `_collide`, `touched_by_player`); objects with no behaviour opt out of ticking with `_is_static()`, and trees, boulders and bushes `_sleeps()` until an alarm runs (so a world of 10,000 objects costs nothing while idle).
- `scripts/core/game_sprite.gd` (`GameSprite`) plays sprite strips at their original fps; `sprite_data.gd` holds each sprite's frames, origin and collision mask.
- `scripts/core/game_control.gd`: reads this machine's keyboard into player input/actions (sent to the server on clients), applies actions, keeps the kill count.
- `scripts/core/net.gd` (`Net` autoload): hosting, joining, leaving, and switching between menu and game.
- `scripts/core/swarm.gd` (`Swarm`): every bear and bullet, kept in plain arrays with a spatial grid instead of one node each, and drawn in two batches. Handles thousands of bears (about 2 ms per tick for 5000 bears and 100 turrets). It also networks them: spawns, deaths and turret shots reliably, positions of nearby bears 15 times a second and far ones about twice a second.
- `scripts/core/world_sync.gd` (`WorldSync`): server-authoritative replication. The server runs all game logic and sends clients spawns/removals/sprite changes (reliable), player positions (unreliable), and each client's own stats. Clients send held keys every tick and actions (build, wake, restart...) as they happen.
- `scripts/core/settings.gd` (`Settings` autoload): volume settings and the last server joined, saved to `user://settings.cfg`.
- `scripts/ui/main_menu.gd` + `scenes/main_menu.tscn`: the main menu (the game's main scene).
- `scripts/objects/*.gd`: one script per object (player, build cursor, turret, spawner, ...).
- `assets/audio/music/menu_theme_temp.ogg`: temporary main menu theme; `death_theme.ogg` loops on the death screen (both on the Music bus, default 20%). Audio buses are in `default_bus_layout.tres`.
- `scripts/ui/hud.gd`: the HUD, using the original GUI coordinates and the original Arial/Papyrus bitmap fonts.
- `objects/*.tscn` are reusable scenes. `scenes/main.tscn` places all 323 original instances on the original layers (z-index matches GameMaker depth). Processing order follows the scene tree, so don't reorder those layers.

## Quirks kept on purpose
These are part of how the original plays and are preserved:
- Diagonal movement is faster: each held key moves you the full speed on its own axis.
- Bears deal contact damage every tick; campfires hurt you too.
- God mode (G) is a one-shot boost, not a toggle, and its 8 px/tick speed stays.
- Turrets fire one bullet per bear in range, but every bullet aims at the bear nearest the turret. (They now fly as one bullet carrying the whole volley's damage, which plays the same, and vanish just past their target. Turrets face left when shooting left.)

The `legacy` branch and the `base-version` tag hold the code before the rewrite.
