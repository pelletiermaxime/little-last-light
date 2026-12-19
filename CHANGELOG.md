# Changelog

Player-facing changes are recorded here and used by the release script. New changes
go under **Unreleased**. Version numbers are assigned automatically when publishing;
see the release workflow in [README.md](README.md#automatic-versions-and-changelog).

This history starts with v0.0.14. Earlier releases retain their original notes on GitHub.

## [Unreleased]

### Added

- Bring boss towers to another forest for 20% more damage or 20% stronger pull for Eclipse. The shop and Codex show the bonus. Watch for steam where fire meets water and Sunspire’s reflection in puddles.
- Open Statistics in the refuge to see playtime, deaths and personal bests for each forest or all forests combined. Compare tower damage and boost time, see which enemies cost you the most HP and count how many you defeated.
- Upgrade Fleetfoot in the Lantern tab to move 5% faster per rank, up to 25% faster in both forests.
- Install the private Windows alpha alongside the Free Edition. Setup includes the game for offline play. Sign in with GitHub CLI for automatic alpha updates and switch back to the previous build in launcher settings.
- Defeat the Snuffer to unlock Eclipse. Its eye opens a black hole that gathers shadows for nearby towers. Charred Giants drift and spin at 30% speed and hold their ground while raising their hammer. Bosses are immune. Upgrade the pull and radius, or keep the black hole active longer without delaying the next cast.
- Defeat the Rainkeeper to unlock Stormglass. It launches three crystals that turn into translucent rain clouds, striking shadows with chain lightning. Upgrade the number of jumps, storm radius and duration. Wider storms can overlap without pushing other clouds farther apart. Lantern boosts and fire rate upgrades speed up launches and reloads.
- Browse upgrades by tower in the refuge and watch each tower fire and reload as you compare levels. Gold dots mark affordable upgrades. One to four glowing fireflies show each tower’s upgrade tier in the workshop, Codex and clearing.
- Specialize Firstlights for close defense, Watchlights for distant targets and Ember Pots for faster impacts and stronger blast centers. At 240 pixels or farther, Far sight gives Watchlights boss priority from rank one and 5% extra damage per rank.
- Compare tower abilities and pairing tips in the Codex. All four starting towers are visible right away. Encounter bosses to reveal hints for locked towers.
- Defeat the Drencher to unlock Tidecaller. Its waves push shadows back through damaging pools. Upgrade wave width and pool duration, or buy Ebb and Flow to send each wave back for a second hit, dealing 20% to 100% of the original damage. Overlapping pools from different Tidecallers deal less damage per tower.
- Buy one level of each slow upgrade to unlock three Pulse effects. Switch freely between Deep Freeze, Brittle and Frostbite in the refuge.
- Increase the Ember Pot’s blast radius from 65 to 100 across five upgrades.
- Earn 10,000 lifetime energy to travel to Ashen Grove. Start with a free Firstlight and build a separate layout while keeping your upgrades. Earn 50% more energy, dodge Burrowers and Charred Giants, and watch for splitting Cinders and fissures under your lantern on High. The Smoldering One arrives at five minutes with 1,500 HP. Defeat it to keep going toward the Furnace at ten minutes.
- Defeat the Furnace to unlock Sunspire in both forests. Its Solar Lance grows stronger as it stays on one target. Upgrade how fast it focuses, its peak damage and how much focus it keeps between targets.
- Defeat the Smoldering One to unlock Cindercoil in both forests. It wakes with a sleepy rumble, sweeps through packs and sets shadows on fire. Upgrade its reach with Longcoil, widen and extend its trail with Inferno, or use Wildfire to spread flames from dying enemies to as many as three nearby foes for one second.
- Inspect forests on the refuge map, preview the Silent Wilds and defeat the Snuffer to earn the Moonrise seal. Spending energy never delays a reveal.
- Open Run stats to compare tower performance with the damage your lantern took. See the percentage of time each tower type was boosted, or select a tower on the map to check its own boost time. Inspect enemy attacks, the final blow, HP healed and damage blocked by Guardian.
- Choose one of three nightly offers from six forecasts at the refuge. Full Moon trades tougher shadows for more energy, Thunderstorm strikes enemies, Firefly Season brings more pickups, and Meteor Shower sends falling stars into the clearing. Escort spirits for healing in Spirit Mist or brave recurring eclipses for double passive energy under a Veiled Moon.
- Follow fireflies for an extra 4 energy per second, shown in your energy rate while inside the swarm. Catch shooting stars and survive eclipses and blood moons without pausing the night.
- Escort a wandering spirit across the clearing to earn 60 energy in Weeping Woods. It follows your lantern for a minute and restores 3% of your maximum HP every 5 seconds.
- New temporary pickups let you speed up turrets, extend their boosts, call lightning, leave burning trails or shield the lantern. For 10 seconds, Twin Flame seeks out the largest group of unboosted towers and boosts them with pink beams.
- Black Hole forms over one second, then pulls for 10 seconds and damages enemies at its core. Fragments feel double the pull, Chargers and Burrowers half, and Charred Giants 30%. Giants plant their feet while winding up a hammer strike. Bosses are immune. Trapped enemies deal no contact damage inside the ring or for half a second after it closes.
- Collect Fireflies to summon five lights that orbit your lantern for 12 seconds. Steer them through enemies and bosses to deal 3 damage per hit, plus 1.5 per Damage upgrade.
- The refuge Codex records the powerups you collect, enemies and bosses you encounter, forest events you witness and forecasts you play. Look up effects, durations and tips for your next run.

### Changed

- The lantern and its glow stay hidden while you arrange your defenses.
- Selling towers or resetting a layout returns the full purchase price as tower credits for that forest. New towers use those credits before spending energy. Each forest starts with one free Firstlight and remembers its own layout.
- The Rainkeeper has 1,100 HP and strikes four times in a row. At half health its crown flares, the warning pitch rises and it strikes five times with shorter breaks. Wider pools linger for four seconds and deal 12 damage per second. Stay outside the marked circles to dodge them.
- Flare instantly clears nearby shadows in a wider circle. Bosses still take 16 damage.
- The starting turret is now called Firstlight and the slowing turret is Frostbell.
- The Thunderstorm pickup lasts 10 seconds, up from 8. Lightning from the pickup and forecast now cracks and rumbles at the point of impact.
- Ambience is 15% quieter at every setting, with a further 30% reduction for rainfall in Weeping Woods. Chargers signal their dash with softer wingbeats and stay silent when their aim locks.
- Ember Pots aim for the largest group they can hit, favoring the closer target when groups are the same size.
- Watchlight beams have a crisp laser sound. Before upgrades and lantern boosts, Watchlights now fire every 3.75 seconds instead of 4.5.
- Frostbell releases a soft rush of cold air with each pulse.
- Frost traces the edges of slowed enemies. A shell of ice forms around frozen enemies. Both effects keep each enemy’s original colors visible.
- Watch Firstlight’s barrel extend, Frostbell’s crystal rise and the Ember Pot’s flame grow as they reload.
- Damage and fire rate upgrades now start at 360 and 300 energy. The first three slow upgrades together cost 200 energy. Lantern health starts at 100.
- Energy gain has 10 levels. The first five add 25% of base income each and the next five add 10% each. At maximum, passive income and boss rewards reach 2.75× their base values. Alpha saves get energy back for retired levels.
- The 1.0 desktop alpha saves progress locally across alpha updates and keeps Free Edition saves separate. Online score submissions are disabled during the alpha.

### Fixed

- The refuge menu stays in place as you preview different forecasts.
- Towers and Sentinel fire more consistently across frame rates, even under Overcharge. Wildfire and Black Hole now affect nearby enemies ten times per second.
- Rain, thunder and forest sounds stay steady when enemies give attack warnings or the lantern takes damage.

## [0.3.2] - 2026-12-14

### Added

- Press Alt+Enter on desktop to switch between windowed and fullscreen play. The game remembers your choice.

### Fixed

- The game and launcher now use a square lantern icon for Linux desktops running Wayland.

## [0.3.1] - 2026-12-13

### Added

- Windows Setup installs Little Last Light for your account. The launcher keeps itself and the game up to date, lets you manage Start menu and desktop shortcuts, and waits for you to choose Play. Uninstalling keeps your saves. The portable ZIP remains available.

### Changed

- The launcher's fireflies now stay animated. The animation toggle has been removed from Settings.

### Fixed

- The Windows launcher and game now show the lantern icon in File Explorer and on the taskbar.

## [0.3.0] - 2026-12-13

### Changed

- Defenses, energy and rankings start fresh in this release. You keep your achievements, and your 0.2.x save stays separate.
- The refuge opens on the launcher's illustrated forest. New icons show your energy, turrets and health, and a gold outline marks the selected command.
- Pause shows your health, time and earnings together. Victory leaves the sunrise in view, defeat returns to a dark lantern, and each recap separates the energy you earned from your available balance.
- Settings, Records, Achievements and Upgrades share the moonlit pause menu design. Boss portraits mark achievement progress. The leaderboard distinguishes clears from survival times and keeps the controls in place on shorter pages.

## [0.2.2] - 2026-12-13

### Added

- After the Rainkeeper falls, Shadow Strikes can start at 13:00. Dodge the violet marks as single strikes build to pairs and triples, then catch your breath before the Snuffer arrives.

### Changed

- Pursuers have wispy violet mantles that grow horns as tougher enemies arrive. Chargers spread their ember-bright wings to aim, then fold them back as they dash.
- The Drencher now surges through the forest as a dark wave with glowing eyes. Water spills from its shoulders into swirling pools, and its heart breaks apart in a final splash.
- The Rainkeeper’s eyes lock onto each marked spot and its cloak rises before the rain crashes down. Its silver crown sinks into the water as the storm clears.
- The Snuffer’s eye narrows before aimed volleys and its shell opens before ring attacks. Its halo burns orange at one-third health, and the shell splits apart as dawn breaks.
- Victory now gives you seven seconds to enjoy the sunrise before the results fade in. Tap, click, or press a button to see the summary early.

## [0.2.1] - 2026-12-13

### Changed

- Every boss now has a color-coded health bar overhead and an HP counter with a fading damage trail at the top of the screen. The Snuffer’s bars turn orange at one-third health, and its attack patterns no longer have text instructions.
- Defeating the Drencher brings a brief spell of moonlight, golden fireflies and dripping leaves. Defeating the Rainkeeper ends the storm, leaving cold moonlight on still puddles.
- Each pickup has a distinct icon, a matching color for its name and countdown, and a one-sentence hint the first time it appears in a run.
- Deeper shadows and lighter mist make the lantern stand out in the first minutes of the night.
- In HDR, the lantern starts bright on High and settles into a softer amber glow after a few seconds.

## [0.2.0] - 2026-12-13

### Added

- Each boss changes the forest. Turquoise light follows the Drencher, the Rainkeeper sends down torrents that splash into foaming pools, and the forest falls still before the Snuffer draws in the lantern’s glow.
- Drizzle builds to a windblown storm around the Rainkeeper. Lightning lights the trees before thunder rolls in, and rippling puddles reflect the lantern, turret lights, explosions and dawn.
- HDR brings out the lantern flame, fireflies and sunrise while keeping the misty forest dark. It turns on by default on supported displays and can be switched off in Settings.
- The forest changes as the night deepens. Fireflies fade into mist and wet ground catches the light. At victory, golden sunbeams break through the canopy and birds call to each other as your results fade in.
- Listen for owls answering across the clearing, crickets, rustling leaves, creaking branches, snapping twigs and passing gusts. Wildlife grows quieter as the night deepens.
- Each turret has its own sound. Hear where shots land, shadows pop and pickups activate, with distinct cues for Kindling, Flare and Stillness.
- Listen for a Charger's aim locking and the Rainkeeper marking a strike. Nearby combat sounds soften briefly so warnings stand out.
- Each boss has its own arrival theme. A chime rings when a boss falls, the wind takes over when the lantern goes out, and a melody welcomes the dawn.
- In Settings → Sound mix, adjust effects, music, ambience and interface sounds separately, even while paused.

### Changed

- A steadier breeze through the trees replaces the wind’s repeating swells.
- The lantern crackles about 20% less often at full brightness.
- The Rainkeeper’s fight now shows just the boss name and health bar.
- Patch updates now keep your energy, turrets, upgrades, personal bests and pending scores. Switching back to an earlier patch in the same series uses that progress too.
- Each new minor version starts with a free turret and a fresh leaderboard. Your previous defense stays in its own save, and achievements carry over.

### Fixed

- The leaderboard website now opens on the newest release with scores and hides editor playtests from the version list.

## [0.1.5] - 2026-12-12

### Added

- The optional desktop launcher downloads updates without a sign-in, shows release notes and keeps the previous version available for rollback. You can play offline after installation.

### Changed

- The lantern’s wick crackles occasionally at Low brightness and more often as you turn it up. It flutters when you start moving or turn sharply and sputters at 25% health or less.

## [0.1.4] - 2026-12-12

### Changed

- Hits briefly light up enemies, and defeated shadows dissolve into wisps of smoke. Look for golden sparks from the brass lamp, mint ripples from Pulse, a blue afterimage from Watchlight, scattering embers from Ember Pot, and violet trails from the Sentinel. Reduced Effects turns off these flourishes.
- Turret range circles brighten when you boost, place or move a turret. Other circles dim during combat. Pursuers and chargers show health bars only after taking damage.
- Pulse leaves mint trails on slowed enemies. Stillness sends a frost wave across the arena and encases frozen enemies in blue ice. The lantern, attack warnings and incoming droplets stay visible above effects.
- The HUD shows how many turrets you’re boosting while the boost is active. Pickup timers sit in the upper right, and the Sentinel keeps its countdown ring.
- Flare sends a wave of fire to the edge of its reach. Defeated bosses break apart in a flash of light. On High, the forest shudders briefly while the lantern and incoming attacks stay steady.
- A golden ripple spreads from the lantern at dawn. If the flame goes out, darkness closes in. Reduced Effects skips the animated endings and boss bursts and keeps Flare’s range visible with a simple ring.

## [0.1.3] - 2026-12-12

### Changed

- Each turret has a new look and firing animation. The brass lamp kicks back, the Pulse crystal floats inside spinning rings, Watchlight opens its shutters as it charges, Ember Pot flares as it launches a coal, and the winged Sentinel fades as its time runs out. Permanent turrets gain gold trim as you upgrade them.
- A gold ring marks each boosted turret, even with Reduced Effects on. A brighter link carries sparks from your lantern to each boosted turret.
- The Sentinel’s countdown appears once in the HUD. The ring around it still shows how much time remains.

## [0.1.2] - 2026-12-12

### Added

- Carry a flickering brass lantern through a moonlit forest, with drifting mist, trailing embers, wind and crackling fire. The glass and rim show where you can be hit. Taking damage lights up the glass and screen edges, and the flame sputters at low health before going dark on defeat.
- Choose Low, Medium or High graphics quality in Visual accessibility. Reduce visual effects keeps the lantern steady and removes mist and sparks.

### Changed

- The browser game has moved to [little-last-light-web](https://pelletiermaxime.github.io/little-last-light-web/). Update your bookmark to keep playing there.

## [0.1.1] - 2026-09-13

### Added

- Automatic browser-build updates on itch.io once publishing is configured.

## [0.1.0] - 2026-09-12

### Added

- An Achievements menu shows your first tower purchase and each boss defeated in unassisted play, with a popup when you unlock one and community completion counts on the website. Unlocks stay on your device across gameplay resets and retry syncing when you reconnect.
- Touchscreen controls: steer with a floating thumb joystick, change brightness while moving, pause with an on-screen button, and swipe through readable preparation menus.
- The Rainkeeper's rain strikes now play one short wet impact sound as each pool appears.

### Changed

- Flare now deals twice the damage in a wider area, with a simpler pickup description.
- Leaderboards now combine patch releases into one board per minor version, such as v0.0.x, showing each device's best published run across those patches. v0.1.x starts a separate board.
- The browser game's bottom-right label now shows the build version instead of a source-download link.
- The Rainkeeper now rests for four seconds between trios of rain strikes, giving you more time to return to your turrets.

### Fixed

- Settings now has an always-visible Back button and readable, swipeable touchscreen pages, so phone players can return to preparation or the paused game.

## [0.0.29] - 2026-09-11

- No player-facing changes recorded for this release.

## [0.0.28] - 2026-09-10

### Added

- Released the original game code and assets under GPLv3, with matching game source and third-party notices included with builds.

## [0.0.27] - 2026-09-10

### Added

- Included game license terms and third-party credits with releases, explicitly allowing gameplay videos and streams, including monetized content.

## [0.0.26] - 2026-09-09

### Changed

- Powerups now keep spawning throughout the run instead of stopping after three minutes.
- Kindling now lasts 12 seconds, Sentinel 15 seconds, and Stillness 5 seconds.

### Fixed

- Controller menus now start with a useful selection, return to the button that opened a submenu, and recover selection when a control disappears or becomes unavailable.
- Fixed a game freeze and runaway memory use when enemies die and new ones arrive during Stillness.

## [0.0.25] - 2026-09-08

### Fixed

- Runs using Ember Pot can now be published to the leaderboard, with Ember Pots shown in shared turret layouts.

## [0.0.24] - 2026-09-08

### Changed

- Reduced rendering overhead in crowded fights, including basic enemies and animated turret range indicators.

## [0.0.23] - 2026-09-08

### Added

- Added an Assistance submenu with half-price upgrades, a shorter night (bosses at 2:30, 5:00, and 7:30), and half-speed enemies and projectiles. Assisted progress cannot publish leaderboard records, even after assists are turned off; reset progress to return to eligible play.
- Added damage-taken options (75%, 50%, or invincible) for assisted play.
- Added visual accessibility options for stronger danger cues, reduced decorative effects and flashes, and hiding turret range circles while retaining placement guides. Visual preferences keep leaderboard eligibility.

### Changed

- Removed the Done button from Settings; use Escape or controller Back to return.

## [0.0.22] - 2026-09-08

### Added

- Added Ember Pot, an area-damage turret whose lobbed coals explode to damage nearby enemies. It benefits from Damage and Fire Rate upgrades and lantern proximity bonuses. Build it from the placement toolbar or with L3 / left-stick click. Runs using Ember Pot are saved locally and cannot be published to the leaderboard.

### Fixed

- Upgrade comparisons use "to" instead of an arrow symbol that can be missing in web fonts.

## [0.0.21] - 2026-09-08

### Added

- The placement screen now shows each turret's base damage, range and firing interval, plus targeting or slowing effects, below its purchase button. Whole-number stats omit unnecessary decimals.
- Added the Watchlight sniper: long-range shots at the furthest enemy, a directional shuttered housing, and heavy damage with a slow recharge. Build it with right-stick click on a controller or the placement toolbar; damage upgrades and lantern proximity boosts apply.

### Changed

- Basic, Slow, and Watchlight turrets now share the same purchase price: 60 energy initially, increasing by 25 for each purchased turret in the layout.
- Upgrade purchases use mouse clicks or menu navigation and confirmation. Removed the G, F, and H shortcuts and their button hints.
- Watchlights now acquire their next target immediately after shooting and turn toward it during reload, updating their aim as enemies move or die.
- Turret purchases use the mouse toolbar or controller shortcuts. Removed the B, V, and N keyboard purchase shortcuts; right-stick click now selects the Watchlight on controllers.

## [0.0.20] - 2026-09-07

- No player-facing changes recorded for this release.

## [0.0.19] - 2026-09-07

### Added

- Early-run Kindling and Flare pickups reward movement with eight seconds of doubled passive energy or a nearby burst of damage. Walk into their marked circles before the countdown expires.
- Pickup markers are compact, with a detailed explanation only on the first offer of each type per run. Flare bursts reach 180 pixels and deal 8 damage.
- Sentinel pickups create a powerful turret for 12 seconds at the collection spot. Stillness pickups freeze enemy movement and attacks for 3 seconds while you and your turrets stay active.

## [0.0.18] - 2026-09-07

- Republished the same game content as v0.0.17, including the new ten-minute Rainkeeper boss. No additional gameplay changes.

## [0.0.17] - 2026-09-07

### Added

- The Rainkeeper arrives at ten minutes, marking three consecutive rain strikes that leave lingering pools and force you to plan your return to the defense.

## [0.0.16] - 2026-09-07

### Changed

- Release notes now use this maintained changelog instead of commit titles.
- Energy Gain now also boosts the five-minute boss reward: 300 energy without upgrades, increasing by 75 per level to 675 at maximum level.

## [0.0.15] - 2026-09-07

### Added

- Standing near damage turrets boosts their damage and firing speed by 50%. The new Proximity Power upgrade raises both bonuses to 100% at maximum level.
- Added an Energy Gain upgrade, granting 25% more passive energy per level.
- Defeating the five-minute boss awards a one-time 300-energy bonus, shown in the HUD and run results.

### Changed

- Replaced the ward mechanic with the proximity boost, including visible links to boosted turrets.
- Rebalanced progression with more expensive towers and upgrades, and five levels for every upgrade.
- Damage upgrades add 1.5 damage per level, reaching 8.5 damage at maximum level before proximity bonuses.
- Increased passive energy income by 20% over the previous balance iteration.
- Increased minimum turret spacing to discourage tightly packed clusters.
- Chargers appear more frequently, and enemy pressure continues to increase during longer runs.
- Strengthened slow turrets with 175 range and a slow lasting 1.3 seconds, increasing to 2.05 seconds with upgrades. Maximum slow strength is 70%.
- Progress now resets when the game version changes during development. Existing saves are not migrated.

## [0.0.14] - 2026-09-07

### Added

- Added the bullet-hell finale, desperation phase, and victory records.

### Fixed

- Leaderboard run layouts now distinguish damage turrets from slow turrets, with separate colors, shapes, and a legend.
