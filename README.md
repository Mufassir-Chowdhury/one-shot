# One Shot

A fast top-down action game built in **Godot 4.8**. You carry a single bullet. Fire it, then walk over to where it landed and pick it up before you can shoot again. Eight rooms, one-hit deaths, instant restarts, about five minutes for a full run.

## Play

- **Browser:** pushed to `main`, the game is exported to the web and deployed to GitHub Pages by the workflow in `.github/workflows/build.yml`. Turn it on once under *Settings → Pages → Build and deployment → Source: GitHub Actions*.
- **Desktop:** each workflow run uploads Windows and Linux builds as artifacts.
- **From source:** open the folder in Godot 4.8 and press F5.

## Controls

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick |
| Aim | Mouse | Right stick |
| Fire | Left click | RT / RB |
| Dash (knocks enemies down) | Space, Shift, right click | A / LB |
| Restart room | R | Y |
| Aim assist on/off | Tab | Back |
| Music on/off | M | |

## How the guards think

Guards don't share a hive mind. Each one moves between these states:

- **Idle:** standing watch or walking a short patrol. A vision cone (about 100°, around ten tiles) fills an awareness meter, faster the closer you are. Anything right next to them is noticed whatever way they face.
- **Investigate:** a sound, a half-glimpse of you or a body on the floor makes them walk over, look around, then go back to their post.
- **Chase:** they've seen you. They hunt you down, and gunners stop to aim, which shows as a red line. A guard who spots you calls out to guards who can see him nearby. No one else is told.
- **Search:** they lost you, so they sweep the area where they last saw you, then give up.

Sound travels along walkable paths, so walls muffle it:

| Sound | Carries |
|---|---|
| Your gunshot | 7 tiles |
| Bullet hitting a wall | 5 tiles (use it as a distraction) |
| A body dropping, or a dash knockdown | 3 tiles |

Guards close enough to see your muzzle flash know exactly where you are. Dogs hear 1.5× further.

## Aim assist

On by default. If an enemy you can see is within a few degrees of your aim, the crosshair turns cyan, a bracket locks onto them, and the shot is pulled onto them. The cone is about 6° with a mouse and 15° on a gamepad, plus the target's own size.

## Project layout

```
scenes/main.tscn       entry scene
scripts/game.gd        run state, level loading, sound propagation, aim assist, scoring
scripts/enemy.gd       guard AI (perception, states, A* pathing via AStarGrid2D)
scripts/player.gd      movement, dash, firing
scripts/bullet.gd      the one round: piercing, shield blocks, pickup
scripts/levels.gd      the eight room layouts as ASCII maps
scripts/sfx.gd         synthesised sound effects and music (no audio files)
scripts/hud.gd, overlay.gd, art.gd, level_art.gd, decals.gd, body.gd, enemy_bullet.gd
tests/smoke_test.tscn  headless test: godot --headless res://tests/smoke_test.tscn
```

Rooms are plain text in `scripts/levels.gd`: `#` wall, `P` player, `E` exit, `g` grunt, `d` dog, `s` gunner, `h` riot shield, `B` boss, `S` boss reinforcement spawn.

Fonts: Bungee and Chakra Petch, SIL Open Font License (see `fonts/`).
