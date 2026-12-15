# One Shot

A fast top-down action game built in **Godot 4.8**. You carry a single bullet. Fire it, then walk over to where it landed and pick it up before you can shoot again. A campaign of four chapters and fourteen rooms, one-hit deaths, instant restarts, and **The Stack**: a roguelite climb through a building that rebuilds itself every run.

## Story

You are **Kestrel**, a cleaner for the Vane syndicate. Your handler, **Mother**, issues you one round per job and expects the brass back. One night on Pier Nine you find a ledger with your own name in it, written in her hand.

| Chapter | Place | Rooms |
|---|---|---|
| One · Salt | The docks: sodium light, rain, crates and barrels | Pier Nine, Loading Dock, The Yard, Foreman |
| Two · Velvet | The Lacquer Room, a club: dark wood, magenta, booths | Velvet Rope, Back Rooms, Crossfire, The Lacquer Room |
| Three · Glass | Vane Tower's office floors: carpet, desks, cold light, alarms | Lobby, Open Plan, Trading Floor |
| Four · The Last Round | The penthouse: marble, couches, gold | Gallery, Witnesses, Mother |

Each room opens on a card. A new chapter gets a title card, and radio traffic between Kestrel, Mother and the people in her way plays at the bottom while you look over the room: click or A for the next line, Esc or Start to skip. It plays once per run, not on retries. Finishing the last room plays the epilogue before your grade.

## Look

Grounded neo-noir: real materials under real light, with one bold accent colour per place. The camera looks top-down, tilted slightly forward so walls show their front face and characters stand upright. The game itself still runs in flat 2D on a 32 px grid (physics, pathfinding, line of sight). Only the drawing goes through the camera transform (`ISO_X`, `ISO_Y`, `ISO_ORIGIN` in `game.gd`; change those to change the angle).

- **Themes** (`scripts/themes.gd`): each level picks a place (or uses `"theme"` in its level data). Docks are sodium-lit concrete and brick with red safety paint and rain; the club is dark wood and magenta; the tower is carpet, plaster and cold office light; the penthouse is marble and gold. A theme sets the floor material, wall finish, accent, lamp colours, ambient darkness and what the `X` / `O` furniture tiles become (crates and barrels, booths and tables, desks and plants, couches).
- **Lighting**: a `CanvasModulate` darkens the scene to the theme's ambient colour and `PointLight2D` lamps light it back up. Every wall and large prop carries a `LightOccluder2D`, so lamps cast soft shadows across the floor. Place lamps with `L` in a level map as key lights; the game adds softer ceiling fill lights wherever the open floor is far from one, so no corner goes black. Leave them out and it hangs a lattice of lamps instead. A few flicker. Only every other lattice lamp casts shadows, because shadowed lights are the most expensive thing on the GPU. Muzzle flashes and impacts pop a short flash light. HUD-like world drawing (sight lines, markers, particles) stays unlit.
- **Characters** are painted figures with adult proportions, posed as a small 3D skeleton every frame (two-bone IK for arms and legs) and drawn as tapered, shaded, ink-outlined limbs with clothes on top: leather jackets and jeans, navy gunner suits with plate carriers, grey riot armour, a butcher's apron and gas mask, a hi-vis vest, a white suit for the boss.
- **Locomotion:** the legs follow where you're going while the torso turns to the aim (run backwards and you backpedal). The stride phase advances by distance over stride length, so planted feet don't skate. Runs drive the knees, kick the heels up, pump the free arm and carry the gun one-handed. The body leans into acceleration, rocks back when braking, bobs on each footfall and shifts its weight when idle. The coat swings out and the scarf streams behind.
- **Blade moves** are keyed in three beats: a coil (the blade drawn back and the chest wound up), a fast strike that steps the lead foot in and drops the hips, and a follow-through that settles after the hit window has closed. The off hand flies back for balance. The slash and backhand cut flat, the spin crouches and turns a full circle, and the heavy is an overhead chop driven into the floor. The edge leaves a fading smear, and a tapered crescent shows the cut through the air.
- **Deaths are performed:** a shot body is lifted off its feet, arms flung, before it lands and slides. A beheaded guard stays up a beat as the knees go, with the neck pumping from the right height, then pitches over. Legs cut from the torso stumble a step and fold. The victim flashes white on the impact frame.
- **Kill beats:** finishers and chained kills get a two-frame impact flash (the screen drops to ink, bone and blood), speed lines bursting from the kill, and a kill-cam that leans and zooms toward it with letterbox bars. The combo counter slams in, tilted, knocking the old count away, and the tier name sweeps in with an underline. Blood dries into ragged, dark, wet-looking blots rather than discs.
- **Feel:** every shot throws a muzzle flash that lights the room for a frame and kicks out a brass casing that tinks and stays on the floor. Rounds spark and flash where they hit. The camera leans a little toward where you aim and run. Bodies tumble as they go down and settle in a puff of dust. Dashes, door kicks and brute charges kick up dust in the room's colour. The player has poses for the dash (low and forward), the door kick (a front kick), the throw (the arm whips through), and each blade move.
- **Performance:** characters, walls and the floor are collected by `Tris` (`scripts/tris.gd`), a batcher that takes the usual `draw_*` calls and hands them to the renderer as one triangle mesh. A frame went from about 2,000 draw calls to about 250, and a character from about 85 draw calls to one. The floor is split into 4×4-tile chunks so each lamp is only shaded where it reaches. The outside backdrop takes no lighting. Blood on the floor is one mesh that only ever grows (a new splat is appended, never a full redraw), flying gore and corpses are batched the same way, droplets in the air are capped, and at most four muzzle/impact flash lights live at once, so a long combo chain doesn't pile up draw calls or lights.
- **Screen pass** (`shaders/post.gdshader`): bloom on highlights, warm highlights and cool shadows, a soft tone curve, vignette and film grain. Chromatic aberration only kicks in on hits, shots and announcements.

- `floor_layer` holds the floor, blood, bodies, vision cones and sound ripples. It's a node with the camera `Transform2D`, so it draws in world coordinates.
- `vis` is a y-sorted layer of wall blocks (`WallTile`) and character views (`EntityView`), so you walk in front of and behind walls correctly.
- `Overlay` draws laser sights, bullets, alert markers and an x-ray outline of the player behind walls.

A dropped bullet shows a ring on the floor: walk anywhere inside it to reload.

Movement and stick aim use screen directions (W is up on screen). The mouse aims at the point on the floor at gun height under the cursor.

## Play

- **Windows / Linux:** every push runs `.github/workflows/build.yml`, which tests the game and uploads `one-shot-windows` and `one-shot-linux` builds. Open the run under the *Actions* tab and download them from *Artifacts*. The game is packed into the single executable.
- **Web:** the same run uploads a `one-shot-web` build. Serve that folder from any static web server.
- **From source:** open the folder in Godot 4.8 and press F5.

## Controls

| | Keyboard and mouse | Xbox-style controller | PlayStation controller |
|---|---|---|---|
| Move | WASD / arrows | Left stick / D-pad | Left stick / D-pad |
| Aim | Mouse | Right stick (or move direction) | Right stick (or move direction) |
| Fire | Left click | RT | R2 |
| Melee (hold for a heavy) | F / E / right click | RB / X | R1 / Square |
| Throw held item | G / middle click (or click with no bullet) | LB (or RT with no bullet) | L1 (or R2 with no bullet) |
| Dash (knocks enemies down) | Space / Shift | A / LT | Cross / L2 |
| Pause | Esc / P | Start | Options |
| Restart room | R | Y | Triangle |
| Quit to title (from pause) | Q | B | Circle |
| Confirm in menus | Click / Enter | A / Start | Cross / Options |
| Aim assist on/off | Tab | Back | Share |
| Music on/off | M | | |
| Fullscreen on/off (desktop) | F11 | | |

### Controllers

Controllers work everywhere, menus included, with no keyboard needed. The game switches between keyboard and controller automatically, whichever you last touched, and its on-screen prompts follow: Xbox labels, or PlayStation labels when the controller's name says it's a Sony pad.

- Controllers can be plugged in or unplugged at any time. If the controller you're using disconnects mid-room, the game pauses.
- Rumble on shots, kills, knockdowns, boss hits and deaths.
- With aim assist on, stick aim bends a few degrees toward the enemy it has locked onto, and the lock-on cone is wider than with a mouse.

## Melee

The blade has a moveset (`scripts/player.gd`, `SWINGS`). With aim assist on, every blow turns toward the nearest enemy in front of you.

- **String:** tap melee for a slash, tap again for a backhand, a third time for a spin that cuts all the way round. Presses during a blow are buffered, so you can mash or time it.
- **Heavy:** hold melee. After the opening blow a ring closes around you; let go when it's full and you lunge forward with a heavy strike. The lunge blows doors open on the way.
- **Parry:** any live swing bats enemy rounds back at whoever fired them. The game slows for a beat, and a returned round kills the shooter: **Return to sender**, 400.
- **Guard break:** the spin and the heavy knock a riot shield aside from the front. He's stunned and open to an execute. A heavy kills a brute outright and staggers the boss.
- **Hit reactions:** blows that don't kill still land: guards rock back, sparks fly, the game pauses on the impact and the pad rumbles.

| Strike | Result | Points |
|---|---|---|
| Guard who hasn't seen you | **Silent** takedown. The body makes almost no noise. | 250 |
| Guard knocked down by a dash | **Execute** | 200 |
| Guard who is hunting you | **Slash** | 150 |
| Guard with a wall right behind him | **Wall smash**: he goes into the wall, which keeps the stain | +150 |
| Heavy kill | **Heavy** (a brute is **Crushed**) | +100 |
| Spin kill | **Spin** | +50 |
| Riot shield, from the front | Slash and backhand are blocked. Spin or heavy breaks the guard. | |
| Boss | Blocked, unless knocked down (dash) or staggered (heavy). Then it takes a hit. | |

Dash then melee is the main close-range combo.

Every melee kill plays a finisher, with a hit pause and a short camera punch:

| Finisher | When | What happens |
|---|---|---|
| Behead | Silent takedowns, and half of slashes | The head flies off and the neck sprays |
| Bisect | The other half of slashes | The top half is flung away, and the legs drop |
| Stomp | Executions | The head is crushed into the floor |
| Wall smash | A guard with a wall right behind him | Slammed into the wall: blood on the wall face and a long splash down it |
| Shred | Any melee kill at chain x4 or more | Head, arms and torso scatter across the room |

Severed parts arc through the air, bounce, and stay on the floor for the rest of the room (`scripts/gore.gd`).

## Brutes

Big, slow, masked, and in rooms 4 and 7.

- **Two hits:** the first hit (bullet, blade or knife) only staggers him, and a bullet drops at his feet. While he's staggering, any melee hit executes him.
- **Too heavy to dash down:** you bounce off. Thrown bats and bottles stun him only briefly.
- **The charge:** when he sees you he roars and a red runway lights up. Then he charges in a straight line and can't turn. It kills you, tramples any guard in the way (which counts as your kill), and bursts through doors. If he hits a wall he stuns himself for over two seconds: sidestep, then execute him.

## Alarm runners

The guards in yellow hi-vis vests and hard hats (rooms 5, 6 and 7) don't fight. When one spots you, he sprints for the nearest alarm panel (the consoles on the walls). A dashed line shows where he's going.

- If he reaches the panel and holds the button for about a second (a red ring fills over his head), the siren goes off. Every guard in the room hunts you, and keeps being told where you are for as long as it rings. You also lose the Unseen bonus.
- Kill him before he gets there for an **ALARM STOPPED** bonus (+150).

## Doors

Some doorways have heavy doors (the striped slabs). Doors block sight and bullets.

- **Kick it:** melee facing a door, or dash into it, blasts it off its hinges. The door flies through the doorway and flattens anyone behind it. They stay down long enough to execute. A kick is loud (3 tiles).
- **Shoot it:** your bullet blows a door open and keeps flying.
- **Guards** open doors by hand when they walk through: quietly, and the door just swings aside.

## Throwables

Walk over a bottle, knife or bat to pick it up. You carry one at a time,
beside your bullet, and it shows next to the ammo box. Throw it with G,
middle click or LB, or just pull the trigger when your bullet is on the floor.

| Item | Where | On a guard | On a wall |
|---|---|---|---|
| Knife | Placed in most rooms | Silent kill | Drops, pick it up again |
| Bat | Every grunt drops one | Knocks them down; execute them | Drops |
| Bottle | Placed in every room | Stuns briefly, shatters | Shatters loudly: guards within 5 tiles come to look |

Riot shields block throws from the front, and the boss only takes knives.

## Play styles and scoring

Pick a style on the title screen (A / D, the left stick or the d-pad, or click
a card). Best scores are kept separately for each style.

| Style | Guards | Points |
|---|---|---|
| ASSAULT (default) | Normal sight and hearing | Full |
| GHOST | Notice you about 45% more slowly and hear 30% less | Half (the Unseen bonus stays full) |

Speed pays the most in both styles. Each room has a par time, shown as a
draining bar under the top bar.

| Bonus | How to earn it |
|---|---|
| Time | 40 points for every second under par |
| Blitz | +400 for clearing a room in under 60% of par (the tick on the bar) |
| Unseen | +250 if no guard ever went to full alert in the room |
| Chain carry | Reach the exit with a combo alive and it carries into the next room |

When you leave a room, the next room's intro shows a breakdown of the room you
just cleared.

## The Stack (roguelite mode)

Pick **THE STACK** on the title screen. Every run is a new building: three
generated floors (the docks, the club, the tower), then the penthouse.

- **Floors are maps, not corridors.** Each floor is a grid of 13 to 16
  rooms. Some are ordinary fights, and the rest are: a stairwell to start in,
  the Fence, a chrome clinic, a relic vault, stash rooms, the crew boss who
  carries the keycard, and the lift lobby. Walk out through a gap in the
  wall and you're in the next room, coming in from the opposite side.
  Pause shows the whole map: `$` Fence, `+` clinic, `R` relic, `C` stash,
  `K` keycard, `L` lift, `!` guards still standing, `?` your Echo.
- **Rooms seal.** Red barriers drop over every way out while guards are
  alive, and lift when the room is clear. Cleared rooms stay cleared for the
  rest of the floor. You can't leave without your round.
- **Going up.** The lift lobby is behind a keycard door. Kill the crew boss,
  take the card, clear the elite at the lift and step on.
- **Brass and chrome.** Kills pay brass. Spend it at the Fence on chrome:
  run mods that last until you die. A clinic gives you one free piece out of
  three. Stand on a pedestal for a moment to take what's on it.

| Chrome | Effect |
|---|---|
| Hollowpoint | After a wall hit, your round seeks another target |
| Lodestone | Once it lands, your round flies back to you |
| Adrenal Pump | Faster on your feet, and the dash recovers quicker |
| Wide Palms | Pick up the round from much further away |
| Long Fuse | Chains take 60% longer to lapse |
| Leech | Melee kills reset your dash and refill the chain |
| Volatile | Executions blow up and flatten nearby guards |
| Ghost Soles | Guards take 40% longer to see or hear you |
| Tesla Spine | Every third kill in a chain sets off an EMP |
| Gilded | Kills pay out 50% more brass |
| Kevlar Weave | One armour plate now, and a new one every floor |

- **Relics open the building up.** These are found once and kept for good,
  and each one opens a kind of gate you'll have walked past on an earlier
  run:

| Relic | Found on | Opens |
|---|---|---|
| Phase Dash | Floor one's relic vault | Violet laser grids: dash straight through them |
| Breacher | Floor two, behind a laser grid | Steel shutters with hazard stripes: a fully charged heavy tears them open |
| Dead Man's Hand | Floor three, behind a steel shutter | Once per floor, a killing blow doesn't take |

  Every floor also has stash rooms full of brass behind gates you probably
  can't open yet.
- **Your Echo.** When you die, the brass you were carrying stays behind with
  your Echo: a ghost of you, armed, in a room on the floor where you fell.
  Find it on your next run and put it down to take the brass back. Die again
  before you do and the old Echo is gone for good.
- **Safehouse.** Every run pays marks (floors climbed, kills, and a big bonus
  for a win). Between runs you spend them on what you start with:

| Upgrade | Effect |
|---|---|
| Stash (3 levels) | Start with 15 more brass per level |
| Old Vest | Start with one armour plate |
| Contacts (2 levels) | The Fence charges 20% less per level |
| Blueprints | Every floor is mapped when you arrive |
| Old Habits | Start with a random piece of chrome |

Relics, marks, upgrades and the Echo are saved alongside your best scores.

## Combos

Every kill within about three seconds of the last one adds to the chain, and
each kill is worth its base points times the chain length. The window gets a
little shorter as the chain grows. Longer chains unlock perks that last until
the chain breaks:

| Chain | Tier | What you get |
|---|---|---|
| x2 | DOUBLE | Wider pickup radius for your bullet |
| x3 | TRIPLE | Kill-cam: every kill slows time for a moment |
| x4 | OVERDRIVE | Faster movement, quicker dash, afterimage trail |
| x5 | RICOCHET | A bullet that hits a wall bounces once toward the nearest guard in sight |
| x6 | MAGNET | A dropped bullet flies back to you |
| x8 | GODLIKE | Every kill sets off an EMP that stuns and knocks back nearby guards |

The screen, colour and music react too: aberration and hue shift grow with
the tier, and a second music layer fades in from OVERDRIVE up.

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

On by default. If an enemy you can see is within a few degrees of your aim, the crosshair turns pale, a bracket locks onto them, and the shot is pulled onto them. The cone is about 6° with a mouse and 15° on a gamepad, plus the target's own size.

## Performance readout

Press **F3** in game for the frame rate, frame time, memory, video memory, draw calls and the GPU the game is running on. The game also writes `perf.log` to its user folder (see the release notes for where that is): which GPU and graphics API it started on, the frame cap, and a line every 10 seconds. If the game runs badly, that file says why.

The frame rate is capped at your monitor's refresh rate (60 to 165 fps, or 60 if it can't be read), even if the graphics driver ignores vsync.

## Project layout

```
scenes/main.tscn       entry scene
scripts/game.gd        run state, level loading, sound propagation, aim assist, scoring
scripts/enemy.gd       guard AI (perception, states, A* pathing via AStarGrid2D)
scripts/player.gd      movement, dash, firing
scripts/bullet.gd      the one round: piercing, shield blocks, pickup
scripts/levels.gd      the campaign: rooms as ASCII maps, themes, chapter cards, radio lines, ending
scripts/stack.gd       the roguelite: floor graphs, room generator, chrome, relics, safehouse upgrades
scripts/themes.gd      per-place materials, light and props
scripts/sfx.gd         synthesised sound effects and music (no audio files)
scripts/rig.gd         painted characters: posed 3D skeleton, IK, cloth, falls
scripts/tris.gd        draw-call batcher: draw_* calls in, one triangle mesh out
scripts/hud.gd, overlay.gd, art.gd, level_art.gd, decals.gd, body.gd, enemy_bullet.gd
tests/smoke_test.tscn  headless test: godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
```

Rooms are plain text in `scripts/levels.gd`: `#` wall, `D` door, `P` player, `E` exit, `X` / `O` furniture (the theme picks what), `L` lamp, `A` alarm panel, `g` grunt, `d` dog, `s` gunner, `h` riot shield, `b` brute, `a` alarm runner, `B` boss, `S` boss reinforcement spawn. Each room also has a `theme`, a tip, and optional `radio` lines and `chapter` card.

The Stack writes its rooms in the same ASCII, with `=` laser grid, `%` steel shutter and `K` keycard door on the openings in the outer wall. Rooms are generated from layouts (pillars, split walls, an inner room, shelving), then flood-filled to check that every way in, every pedestal and the lift can be reached; a layout that fails is thrown away and another one is tried.

Fonts: Audiowide and Chakra Petch, SIL Open Font License (see `fonts/`).
