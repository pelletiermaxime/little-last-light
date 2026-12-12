# Sound effects

The 22 original cues in `night/` cover turret fire, hits, pickups, enemy
warnings, boss calls, collapse and endings. Regenerate them from the project
root with `node scripts/render-night.mjs` and FFmpeg with libvorbis installed.
The game plays the rendered clips directly.

Eight cues use unmodified Kenney files. Original CC0 licenses are preserved
beside each pack's clips.

| Cue | Original pack / filename | Gain |
| --- | --- | --- |
| Menu focus / hover | Interface Sounds / click_003.ogg | -16 dB |
| Confirm | Interface Sounds / confirmation_001.ogg | -10 dB |
| Back / cancel | Interface Sounds / back_001.ogg | -12 dB |
| Place / move turret | Impact Sounds / impactWood_medium_000.ogg | -10 dB |
| Rainkeeper strike | Sci-Fi Sounds / slime_000.ogg | -14 dB |
| Lantern damage | Impact Sounds / impactPunch_heavy_000.ogg | -12 dB |
| Successful upgrade | Interface Sounds / glass_001.ogg | -12 dB |
| Brightness change | Interface Sounds / toggle_001.ogg | -14 dB |

Sources (original clips downloaded 2026-09-06; slime clips added 2026-09-12):

- https://kenney.nl/assets/interface-sounds
- https://kenney.nl/assets/impact-sounds
- https://kenney.nl/assets/sci-fi-sounds

`game_audio.gd` limits playback to twelve one-shots plus the two run loops.
Each cue has one voice. Local sounds pan across the arena and vary in pitch.
Warnings can replace a lower-priority voice and lower local combat sounds by
6 dB. Native playback adds a -1 dB master limiter. Web sample playback relies
on the voice cap, cue gains and warning priority alone.

Master volume defaults to 50%. Effects, music, ambience and interface levels
start at 100% of master. The levels and mute preference live separately from
progress in `user://audio-settings.cfg`.

## Run ambience

The wind plays continuously during a run. The wick uses a separate texture
loop. Only brief crackles get through at Low brightness. Medium and High
add a faint flame underneath and shorten the gaps. Starting to move and
sharp turns create a brief flutter. At 25% health or less the wick sputters
as the flame catches again.
Both loops follow pause, volume and mute controls and stop at results.
Run `node scripts/render-ambience.mjs` with FFmpeg installed to render both
loops. Use `--wind-only` or `--wick-only` to regenerate just one.

Seven short, non-looping forest effects share one slot within the twelve-voice
limit. Rebuild them with `node scripts/render-forest.mjs`. The forest leaves
gaps between calls, waits out Pressure and gives way to warnings. Wildlife
gradually falls silent between 2:30 and the Rainkeeper's arrival on a normal
night. Short nights use the same encounter clock.

Run `godot --path . res://tests/forest_playtest.tscn` for an offline listening
walk. Start a run to hear each effect once during a 40-second clearing before
enemies and normal randomized ambience take over.
