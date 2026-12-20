# Bubble Shooter 3D

A neon, space-themed 3D bubble shooter built with **Godot 4.3** (Forward+).
Aim, bounce shots off the walls, match three or more of a color, and clear all 30 stages before the ceiling pushes the bubbles past the danger line.

[![Build](https://github.com/abdulraheem81/BubbleShooter3D/actions/workflows/build.yml/badge.svg)](https://github.com/abdulraheem81/BubbleShooter3D/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/abdulraheem81/BubbleShooter3D?label=download)](https://github.com/abdulraheem81/BubbleShooter3D/releases/latest)

<p align="center">
  <img src="docs/screenshots/gameplay.jpg" width="240" alt="Gameplay with aim preview">
  <img src="docs/screenshots/combo-pop.jpg" width="240" alt="Cluster pop with sparks and shards">
  <img src="docs/screenshots/stage-clear.jpg" width="240" alt="Stage clear screen with stars">
</p>

## Download

Ready-to-play builds for **Windows**, **macOS**, **Linux** and **Android** are published automatically on the
[Releases page](https://github.com/abdulraheem81/BubbleShooter3D/releases/latest) every time `main` is updated.

| Platform | File |
|---|---|
| Windows (x86_64) | `BubbleShooter3D.exe` |
| macOS (Intel + Apple Silicon) | `BubbleShooter3D.dmg` |
| Linux (x86_64) | `BubbleShooter3D-Linux-x86_64.tar.gz` |
| Android (arm64) | `BubbleShooter3D.apk` |

- **macOS:** open the DMG and drag **Bubble Shooter 3D** into **Applications**. The app is ad-hoc signed but not notarized, so the first time right-click it and choose **Open**. If macOS still says it is damaged, run `xattr -cr "/Applications/Bubble Shooter 3D.app"`.
- **Linux:** extract it and run it: `tar -xzf BubbleShooter3D-Linux-x86_64.tar.gz && ./BubbleShooter3D.x86_64`. It needs a Vulkan-capable GPU driver.
- **Android:** the APK is a debug build, so allow installs from unknown sources to sideload it.

## How to play

| Action | Mouse / keyboard | Touch |
|---|---|---|
| Aim | Move the mouse | Drag |
| Shoot | Left click | Tap |
| Swap with the next bubble | Right click or <kbd>Space</kbd> | — |

- Connect **3 or more** bubbles of the same color to pop them.
- Bubbles that are no longer attached to the ceiling **fall** for bonus points.
- Every few shots the **ceiling drops a row**. The pips in the top bar count down the shots left.
- If any bubble crosses the red **danger laser**, the game is over.
- Clear the board to finish the stage and earn up to **3 stars**.

### Scoring

| Event | Points |
|---|---|
| Popped bubble | 10 × combo multiplier |
| Dropped (floating) bubble | 20 each |
| Combo | Consecutive successful shots raise the multiplier (×2, ×3, …) |

### Stages

There are 30 stages, from **First Pop** to **Grand Finale**, unlocked one at a time. Difficulty increases as you go:

- **Colors:** 3, then 4 (stage 4), 5 (stage 10) and 6 (stage 20).
- **Rows:** the starting wall grows from 4 to 10 rows.
- **Ceiling speed:** the ceiling drops more often in later stages.
- **Layouts:** cycle through solid, checker, diamond, arch, stripes, pyramid, fortress and chaos patterns.

Progress, best scores and the mute setting are saved automatically.

## Visuals

Everything is drawn with custom shaders and real-time lighting, with no texture assets:

- **Glass bubbles** with a ray-marched swirling core, a thin-film iridescent rim, clearcoat and studio-style reflections.
- **Animated nebula** background with twinkling stars and drifting bokeh.
- **Hex-grid playfield**, chrome walls with flowing neon tubes that flare on impact, and a pulsing danger laser.
- **Dynamic lights**: the cannon glows in the loaded color, shots light up the board, and every pop flashes light. Soft shadows, bloom and SSAO.
- **Effects**: cascading pops with sparks, glitter and tumbling glass shards, refractive shockwaves, a comet ribbon trail, and confetti on stage clear.
- **Aim preview** that shows wall bounces and a ghost of where the bubble will land.
- **Camera feel**: shake, aim sway and zoom punch on combos.
- **Post-processing**: chromatic aberration, vignette, film grain and a red danger pulse.

<p align="center">
  <img src="docs/screenshots/widescreen.jpg" width="720" alt="Widescreen view with nebula background">
</p>

The camera adapts to any aspect ratio: tall phones fit the full board width and wide monitors show more of the nebula.

## Running from source

1. Install [Godot 4.3](https://godotengine.org/download/archive/4.3-stable/) (standard build, not .NET).
2. Clone the repository:
   ```bash
   git clone https://github.com/abdulraheem81/BubbleShooter3D.git
   ```
3. Open Godot, choose **Import**, select `project.godot`, then press <kbd>F5</kbd> to play.

### Exporting

Export presets for Windows, macOS, Linux and Android are included in `export_presets.cfg`. Install the Godot 4.3 export templates, then use **Project → Export**, or the command line:

```bash
godot --headless --export-release "Windows Desktop" builds/windows/BubbleShooter3D.exe
godot --headless --export-release "macOS" builds/macos/BubbleShooter3D.zip   # use .dmg when exporting on a Mac
godot --headless --export-release "Linux" builds/linux/BubbleShooter3D.x86_64
godot --headless --export-debug   "Android" builds/android/BubbleShooter3D.apk
```

## Project structure

```
project.godot            Project settings (autoloads, 720×1080 portrait base, Forward+)
scenes/
  Main.tscn              Root scene: camera, key light, environment, board, UI layer
scripts/
  main.gd                Game loop, grid logic, lighting/environment setup, aim preview, UI
  bubble_3d.gd           Bubble node: shader parameters, wobble, pop/fall animations
  pop_effect.gd          Static VFX library: bursts, sparks, shards, shockwaves, confetti
  trail_ribbon.gd        Smooth tapered light trail for flying bubbles
  stage_data.gd          Procedural generation of the 30 stage layouts
  game_state.gd          Autoload: progress, high scores, save/load
  audio_manager.gd       Autoload: procedurally synthesized sound effects and music
shaders/
  bubble.gdshader        Glass marble with volumetric core and iridescence
  nebula_bg.gdshader     Domain-warped nebula and star field
  backplate.gdshader     Glossy playfield with animated hex grid
  neon.gdshader          HDR neon tubes with flow and impact flare
  studio_sky.gdshader    Soft-box environment used only for reflections
  fx_sprite.gdshader     Additive billboard / velocity-stretched particle sprite
  fx_shard.gdshader      Glossy emissive debris and confetti
  shockwave.gdshader     Screen-space refractive ring
  ribbon.gdshader        Trail ribbon
  ghost_bubble.gdshader  Landing-position preview
  danger_line.gdshader   Danger laser
  postfx.gdshader        Full-screen finishing pass
.github/workflows/
  build.yml              CI: exports all platforms, builds the macOS DMG, publishes a GitHub Release
```

## Performance tips

The game targets desktop and modern Vulkan-capable phones. If it runs slowly on older hardware, open `scripts/main.gd` and in `_setup_environment()`:

- set `env.ssao_enabled = false` (biggest win), and/or
- lower the glow levels or set `env.glow_enabled = false`.

## Continuous integration

Every push to `main` runs the **Build Bubble Shooter 3D** workflow:

1. **Export** (Ubuntu, `barichello/godot-ci:4.3`): builds Windows, macOS, Linux and Android.
2. **Package macOS DMG** (macOS runner): ad-hoc signs the app and wraps it in a DMG with an Applications shortcut.
3. **Publish GitHub Release**: attaches the `.exe`, `.dmg`, Linux `.tar.gz` and `.apk` to a release tagged `v1.0.<run number>`.

## Ads (Android) and signing

- Unity Ads: a rewarded "watch ad to continue" on game over and an interstitial every 3rd stage clear. Set `GAME_ID_ANDROID` and `TEST_MODE` in `scripts/ads_manager.gd`; create placements `BP_Rewarded_Android` and `BP_Interstitial_Android` in the Unity Dashboard. Ads are disabled on desktop.
- The plugin in `android_plugin/` is built by CI and bundled into the APK.
- Release-signed APK: add the secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`; otherwise CI produces a debug-signed APK.

## More screenshots

<p align="center">
  <img src="docs/screenshots/stage-select.jpg" width="240" alt="Stage select">
  <img src="docs/screenshots/game-over.jpg" width="240" alt="Game over">
  <img src="docs/screenshots/mascot-in-game.jpg" width="200" alt="Pip the mascot in game">
</p>

<p align="center">
  <img src="docs/screenshots/mascot-expressions.jpg" width="640" alt="Pip's expressions">
</p>

<p align="center">
  <img src="docs/screenshots/moving-background.jpg" width="640" alt="Moving nebula background">
</p>
