# Little Last Light · M17–M23

Protect one vulnerable flame through a hostile night. Keep the field legible at
a glance, even on a phone. Let warmth mean safety, cold light suggest danger
and the passing night tell the story. Keep the existing movement, hitboxes,
economy, enemy schedules, records and saves throughout this presentation work.

Each milestone is a playable checkpoint for feedback. The ideas below are
design targets, not a list of released features. Play the build before settling
its art, mix and defaults. Record player-facing changes in the changelog as
they land. No release number is implied by a milestone.

## M17 · The Living Light

Make a walk across an empty clearing feel alive. Frame a quiet, dark floor with
painted forest silhouettes, roots, moss and worn stones. Let mist and illuminated
dust drift through it. The whole arena stays walkable, including the corners.
Use a small brass frame, glass, a moving flame, soft light on the ground and
sparks that trail behind movement. Keep the precise boost boundary and the
one, two and three brightness marks distinct from decorative light.

| Setting | Flame and light | Sound |
| --- | --- | --- |
| Low | Small amber heart, short glow, rare sparks | Quiet crackle |
| Medium | Golden flame, gentle flicker, drifting embers | Fuller fire |
| High | White-hot core, broad light, frequent sparks | Sustained, urgent fire |

At critical health the flame sputters. On death the light collapses and goes
out. Keep endings immediate for gameplay and saving. Include wind, fire,
graphics presets, reduced motion and a repeatable performance comparison.
Test moving, stopping, changing brightness, taking hits, pausing, dying and
restarting. Try the same route in a crowd, on a narrow display and on Web.

### Playtest the first build

Start a run and press Space twice while moving. Cross the starter turret and
check that the lantern stays on top. Stop, watch the sparks rise and listen
for changes in the fire over steady wind. Drop below 25% HP and let the
flame die, then immediately restart. Try pausing and switching **Settings →
Visual accessibility → Graphics quality** during the run. Desktop defaults
to High and Web to Medium. Low keeps the scenery, a steady glow and the
brightness marks. Reduce visual effects also skips the defeat animation.

Run the [Living Light checks](../tests/check_living_light.gd) and append
a bright swarm and a lantern damage test to the original three workloads.

```sh
godot --headless --script tests/check_living_light.gd
godot --fixed-fps 60 res://tests/benchmark_rendering.tscn -- --living-light
```

The benchmark uses the current graphics preferences. For a comparison, keep
the same window size, quality and VSync setting on each run. The fixed step
controls simulation time. The measurements use elapsed wall time.

## M17.1 · Comparing builds

Use the [benchmark runner](../scripts/benchmark.py) to compare any two
builds. It stages a disposable project, overlays the current benchmark on
each revision and starts offline with separate preferences and progress.
The default runs a 1280 × 720 desktop release with VSync off and audio on.
Use Python 3.12+, Godot 4.8 and matching export templates. Run from the
repository root. Set `GODOT_BIN` if the editor isn't on your PATH.

```sh
python3 -B scripts/benchmark.py run export/benchmarks/m17.json --ref v0.1.2 --repeat 3
python3 -B scripts/benchmark.py run export/benchmarks/current.json --repeat 3
python3 -B scripts/benchmark.py compare export/benchmarks/m17.json export/benchmarks/current.json --html export/benchmarks/comparison.html
```

Open `export/benchmarks/comparison.html` directly in a browser to switch
between quality levels and measurements. Omit `--html` for just the table.
When testing an engine upgrade, run each version with its matching templates
and add `--compare-engines` to the comparison command. Both engine versions
appear in the report. The other environment and workload checks still apply.
Omit `--ref` to include local edits. Choose different output names to keep
older results. The default sweeps Low, Medium and High. Use `--quality high`
for one preset or `--quality reduced` for High with reduced effects. Older
builds without quality settings run once per pass as `legacy`. Use
`--muted` on both builds for silent runs. Keep the window visible and
avoid resizing. Each pass starts a fresh game process.

- Each workload resets seed 472, follows the same path at 60 simulation
  steps per second, warms up for 120 frames and measures 360. Random pickup
  offers are disabled. Crowds use the starter plus 24 mixed turrets. The
  1,000-pursuer case adds the Drencher and Rainkeeper. The bright swarm uses
  500 pursuers. The final test keeps just the starter and hits the bright
  lantern once per simulated second.
- Lower frame times are better. Look at p95 and p99 for slow frames and
  `>18` for how many exceeded 18 ms. Deltas are current minus baseline.
  The table shows the median of each metric across passes. JSON keeps
  individual passes, end-of-sample spark and mist counts, range redraws
  and available memory counters. Static memory is Godot's tracked
  allocation counter, GPU memory is an estimate. A dash means unavailable.
- Add `--combat` on both builds to measure Stillness on 1,000 pursuers and
  Flare on 500. Stillness refreshes during a full run. Flare clears a fresh
  stationary crowd every 90 frames with targeting disabled. **Pickup frame**
  compares the Stillness refresh and the median frame time for Flare activations.
  **Slowest frame** includes spawning a new crowd. The JSON records
  collection frames in `activation_ms`, total kills in `flare_kills` and
  the slowest frame in `max_ms`.
  Select **Stillness and Flare** for the same tests on Web.
- `--quick` checks wiring with 12 warmup and 30 measured frames. `--cpu`
  uses the headless editor with no GPU or sound output. Compare full runs
  of the same type on the same machine. The comparison rejects mismatched
  settings, different instrumentation and incomplete reports.

For Web, [build and serve the Web benchmark](refactor-performance.md#web-benchmark-setup).
Choose the quality, click
**Start benchmark** and keep the tab visible. Use **Save JSON** on each
build, then compare the two downloaded files with the same `compare` command.

## M18 · Combat feel

Give each turret a distinct silhouette and rhythm. Let upgrades affect housing
and moving parts. Show a surge when a lantern connects to a turret.

| Turret | Form and action |
| --- | --- |
| Basic | Brass rotary lamp, golden streak, recoil and impact sparks |
| Pulse | Floating crystal, rotating rings and an expanding mint distortion |
| Watchlight | Mechanical telescope, shutters, charging lens and brief beam afterimage |
| Ember Pot | Cracked brazier, arcing coal and scattering embers on impact |
| Sentinel | Spectral guardian, flickering bolts and a gradual dissolve at expiry |

Add hit flashes, directional sparks, smoke on death, splashes, restrained shake
for large impacts, a brief boss defeat accent and a golden victory ripple.
Keep any slowdown cosmetic so run timing stays fair. Cap bursts during mass
Flare kills. Reduce Effects suppresses optional motion and flashes.

Show full placement guides. Try quieter ranges in combat, health bars only
after damage, and boosts and pickup timers when relevant. Prioritize player,
enemy attacks and projectiles above decoration. Replace Stillness's per-enemy
redrawn circles with a cached frost treatment and a single activation wave.
Keep slowed and frozen states distinguishable. Test arrivals, kills, thaw,
pause and overlapping hazards. Compare identical crowded frames and draw calls.

## M19 · Sounds of the Night

Give Basic a warm snap, Pulse a resonant crystal note, Watchlight a mechanical
charge and crack, and Ember Pot a ceramic clunk, whoosh and explosion. Vary
samples or pitch slightly. Add soft hits and shadow pops, a pickup chime,
Kindling's rush of fire, Flare's ignition and a glassy, muffled Stillness.

Pan nearby events. Signal charger tracking and the final 0.4-second lock, and
lead the Rainkeeper's existing splash with its 0.85-second warning. Give each
boss an arrival motif, a collapse and reward cue. Let death end in wind and
victory resolve musically. Keep equivalent visual cues for muted play.

Separate master, music, effects, ambience and interface levels. Bound total
voices, prioritize warnings and evaluate limiting on desktop and Web. Check
mute, persistence, pause, fast repeated shots and warning audibility in a swarm.

## M20 · A Changing Night

Build the night around environmental sounds and quiet. Keep M19's short boss
and victory cues. Leave a continuous score out of this milestone.

- **20.1 · Living soundscape.** Space out owl calls, insects, leaves, creaks,
  twigs and passing gusts. Give combat warnings room and let wildlife retreat
  as the night deepens. Follow encounter time on short nights.
- **20.2 · Evolving forest.** Gradually change the light, mist and forest colors.
- **20.3 · Weather.** Let rain catch the lantern light, ripple in puddles and
  move with the wind. Follow distant lightning with delayed thunder.
- **20.4 · Boss atmosphere.** Give each boss a distinct environment. Let the
  forest go quiet before the Snuffer arrives.
- **20.5 · Dawn.** Bring back light and birdsong. Check transitions, reduced
  effects and performance on desktop and Web.

| Normal time | Environment and sound |
| --- | --- |
| Start | Deep blue evening, leaves, wind and distant owls |
| 2:30 | Denser mist and hints of movement |
| 5:00 | Drencher, wet reflections, drips and ripples |
| 10:00 | Distant thunder, Rainkeeper, gathering clouds and rain |
| 15:00 | Snuffer, violet darkness and mounting tension |
| Victory | Sunlight breaks through the canopy, birds return |

Preview the lighting offline with `godot --path . res://tests/night_playtest.tscn`.
The preview runs from dusk to dawn in 35 seconds. Press 1–6 to hold a stage,
D to replay the sunrise with its musical cue, T to pause or resume the timeline,
H to hide the controls and Escape to pause or resume the entire preview.
Close the window to exit.
Append `-- --weather` to start in the Rainkeeper storm. Move the mouse to
guide the lantern across puddles and press L to trigger lightning and delayed
thunder. The `storm_500` benchmark repeats the 500-enemy layout in this weather.
Append `-- --bosses` instead to try real boss arrivals and attacks in isolation.
Use 3–5 to switch bosses, T to replay an arrival, and F after the Snuffer
arrives to advance through its two later phases. Preview damage is disabled.

Test transitions, pause and replay with surviving earlier bosses. Never obscure
telegraphs or hide a hazard in darkness.

## M21 · Creatures of Darkness

Keep the little pursuers' eyes and readable heading. Give them irregular shadow
bodies, wisps, hit reactions, evaporating deaths, frost and more pronounced
silhouettes as toughness rises. Preserve the charger's distinct pointed outline.
Keep common enemies batchable through the shared atlas.

Make the Drencher a lumbering spirit leaking and reforming, the Rainkeeper a
floating storm with orbiting drops, and the Snuffer a broken lantern with a
cold flame mirroring the player. Animate arrivals and phase changes. Check
each silhouette, warning, vulnerable phase and hitbox against the old timings.

## M22 · Massive Swarms

Measure before replacing systems. Profile target scans, then try a spatial grid
if needed. Preserve nearest and furthest selection, tree-order ties, range
boundaries, dead-target rejection and polling latency. Compare a direct
projectile count, pooling and a shared droplet atlas during Snuffer rings.
Cache stable puddle drawings, expire pools in place, redraw Watchlight only
when needed, separate pickup text from animation, and skip swept contact tests
only when the enemy cannot reach the player in that step.

Extend the [benchmark](../tests/benchmark_rendering.gd) from M17 onward.
Use matched seeds, viewport, simulation step and warmup. Record median, p95,
p99, frames over 18 ms, draw calls and memory. Separate CPU-only checks from
real rendering. Track spawning and five-second saves in long sessions.

- Exercise 100/10, 500/25, 1,000/50 and 2,000/100 enemy/turret layouts.
- Freeze 1,000 enemies, then stress mass Flare kills and new arrivals.
- Stack all three bosses and isolate Snuffer's overlapping Desperation rings.
- Run a full night, then restart. Compare memory, native 4K, browser and phone.
- Expand optional diagnostics to include frame times, enemies, particles,
  projectiles, draw calls and memory. Keep diagnostics out of normal play.

## M23 · Presentation

Carry the lantern's brass, warm highlights and moonlit palette through the main
menu, HUD, upgrade cards and results. Use short transitions, clear prices,
visible focus and distinct defeat and dawn recaps. Keep the player and warnings
readable beneath HUD elements. Verify touch scrolling, controller focus, small
windows, reduced motion and returning from records or settings.

## Shared rendering direction

Keep Godot Compatibility for Linux, Windows and Web. Favor shared atlases,
radial light textures, small canvas shaders, bounded particles with fallbacks,
cached procedural indicators and short tweens. Use inexpensive simulated light
spill instead of a light per enemy. Test quality levels with the same hazards.

| Feature | Low | Medium | High |
| --- | --- | --- | --- |
| Light | Simple steady glow | Smooth animated glow | Stronger flicker and spill |
| Particles | Minimal | Moderate | Full, capped |
| Weather and mist | Static | Single layer, light rain | Layered fog and weather |
| Combat | Essential cues | Standard effects | Enhanced effects |
| Shadows | Off | Simulated | Enhanced |

Reduce Effects takes precedence over quality. Danger cues, brightness, range
accuracy, and eligibility must remain independent of visual quality.
