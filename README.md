# Little Last Light

Keep a moving lantern lit until dawn. Place defenses before nightfall, then
dodge the swarm and stay near your turrets to boost them.

## Choose an edition

- **Free Edition (0.x)** — [Play in the browser](https://pelletiermaxime.github.io/little-last-light-web/),
  [download a desktop release](https://github.com/pelletiermaxime/little-last-light/releases/latest)
  or visit [the GPL-3.0-only source on main](https://github.com/pelletiermaxime/little-last-light/tree/main).
  The existing launcher follows these releases.
- **1.x development** — This branch (`feat/1.x`) is source-available. You can
  study, play, modify and export it privately for free. You can also monetize
  gameplay videos and streams. Please don't redistribute the project, publish
  builds, host a playable copy or sell the game. See [the license](LICENSE.txt)
  for the full terms and exceptions, including GitHub forks and contributions.

The [Free Edition at the branch point](https://github.com/pelletiermaxime/little-last-light/tree/2fed27394375206c00dc73b79426b866b1e7c7eb)
and material already released under [GPLv3](LICENSES/GPL-3.0-only.txt) retain
those permissions. [Third-party licenses](THIRD_PARTY_NOTICES.txt) still apply.
See [contribution terms](CONTRIBUTING.md) before opening a pull request.

## Run the project

Open `project.godot` in Godot and press F6 for the current scene or F5 for the project. Developed with Godot 4.8 using the Mobile renderer on desktop and Compatibility on the web.

- WASD or arrow keys: move the lantern.
- Alt+Enter on desktop: switch between windowed and borderless fullscreen.
- Space: cycle brightness, energy generation, and enemy spawn rate.
- During a run, click the small brightness indicator along the bottom to cycle Low / Medium / High. Its three segments and energy rate show the current setting.
- Your starting Firstlight stays in place and shoots nearby enemies.
- During a run, **Escape / P / controller Options** pauses or resumes. The pause screen's **Resume** button also works with mouse or controller focus. Movement, combat, the timer, and earnings freeze; Escape still cancels turret placement during preparation.

**Controller:** prompts automatically switch to PlayStation, Xbox, or generic position icons when you use a controller, and back to mouse/keyboard prompts when you use the keyboard/mouse. Menus use the left stick or D-pad to select, Cross/A to confirm, and Circle/B to go back. In placement, the left stick moves the cursor and the D-pad selects toolbar buttons; move the stick to return to the arena. Square/X buys a Firstlight, L1/LB buys a Frostbell, and R3/right-stick click buys a Watchlight. Cross/A selects or places it, Circle/B cancels, Triangle/Y hides or shows the controls, and R1/RB sells the selected purchased turret. Options/Menu starts or pauses a run. During combat, Cross/A cycles brightness. Upgrades and layout refunds are selected from their buttons, avoiding accidental purchases through shoulder shortcuts. Unknown pads use button-position icons. Username entry still uses the keyboard.

Start in **Preparation** with a compact card over the full arena. Choose **Place turrets**, **Buy upgrades**, or **Start run**. In placement mode, click an existing turret to move it for free, or click a turret purchase button. Turret purchases have no keyboard shortcut. All turret types share the same price: **60, 85, 110, 135… energy**, increasing with each purchased turret in the layout. Left-click to confirm a valid position; **Escape** cancels. The arena fills the window. The transparent placement card sits vertically on the left. Click through its background to place turrets, or press Tab to hide the controls and reach spots underneath buttons. Click **Start run** or press **Enter** when ready; the arena keeps the same bounds during combat.

During a run, construction is locked and enemies spawn faster over time. Newly spawned enemies need one additional turret hit every 30 seconds; their health bars show remaining health. Enemies touching the lantern drain health. At zero health, enemies clear and your earnings are banked. A dedicated results screen shows survival time, earned energy, and your best. Its Leaderboard button opens rankings and record publishing on separate tabs; Continue stays visible on every page. Rankings use Previous/Next buttons with three entries per page, so no menu needs scrolling. Continue returns to preparation. Turrets and unspent energy carry into the next run.

M6 basic enemies move at a fixed **85 pixels/second**, versus the lantern's **220**, and turn at **75 degrees/second** instead of instantly changing direction (2.4 seconds for a half-turn). Their eyes face their travel direction. Open space lets you escape; sharp dodges make pursuers curve around. Enemy speed no longer rises over time. Existing spawn and health scaling are temporary tuning, pending a roster of enemies with different movement patterns.

**Water boss:** The Drencher arrives once at 5:00, with 700 HP and a three-second warning. It slowly pursues the lantern and leaves temporary water puddles. Fresh puddles warn for 0.6 seconds, then deal 8 damage/second while touching the lantern; overlapping puddles do not stack damage. Defeat it with your turrets to clear the water and continue the run.

**Ten-minute boss:** The Rainkeeper arrives once at 10:00 with 1,100 HP. It marks four consecutive rain strikes, increasing to five at half health. Each strike gives 0.85 seconds of warning and leaves a pool for four seconds. Loop around the pools on your way back to the turrets. Earlier enemies remain in play. See [Rainkeeper mechanics](docs/rainkeeper.md).

**Run goal:** survive until the Snuffer arrives at **15:00**, then defeat it to win. Ordinary enemies and surviving earlier bosses remain in the fight.

Progress saves locally after purchases, upgrades, sales, moves, defeat, every five seconds during combat, and on a normal desktop close. Each minor series has its own file, such as `user://progress-v1-0.2.json`. All patches in a series share energy, turret positions, purchase prices, upgrades, assistance history, personal records and pending publication offers. A new series starts fresh and leaves the previous file intact. A compatible legacy `user://progress-v1.json` can seed a missing slot and remains available to old builds. Achievements and identity stay separate from the versioned files.

**End Run** on the pause screen banks and saves all earned energy and opens the results screen. Continue returns to preparation. Desktop preparation also has **Quit Game**, which saves before closing. The desktop game starts maximized.

**Global upgrades** in preparation affect every existing and future turret. Damage gains +1 per level (60, 120, 240, 480 energy); fire rate gains +25% of its original rate per level (50, 100, 200, 400 energy). Each has four levels. Click an upgrade, or use arrow keys to select it and Enter to confirm; with a controller, select an upgrade and confirm. Menu cards fit shorter windows without scrollbars; U opens the upgrades view.

### Forest tower credits

**Sell selected turret** returns its original purchase price as tower credits for the current forest. Select a purchased turret as if moving it, then use the button, **X**, or controller **R1 / RB**. The free Firstlight cannot be sold. Your next tower uses credits first and charges any remainder to your energy balance. Only energy can buy upgrades.

**Reset layout** returns the full cost of every purchased tower as local credits and restores the free Firstlight to its starting position. Use the button or **R**. On a controller, select the button and confirm. Each forest saves its own layout, credits and records. Energy, upgrades and tower unlocks carry across forests. Upgrading, selling and resetting are available only in preparation.

## Saves and scores in development

The editor uses a separate development profile and the dev leaderboard.
Numbered 1.0 desktop alphas share their own local progress. Previews, the Free
Edition and a future stable 1.0 have separate profiles. Packaged previews and
alphas keep records on the device and disable online submissions.

The [leaderboard service](leaderboard/README.md) is deployed separately.

## Learn and explore

- [M17–M23 roadmap · The Living Light through Presentation](docs/roadmap-m17-m23.md)

- [Code structure and browser performance review](docs/refactor-performance.md)

- [Reset layout and refund arithmetic](docs/reset-layout.md)

- [Pause screen and scene-tree processing](docs/pause-screen.md)

- [First milestone walkthrough](docs/milestone-1.md)
- [Health, defeat, and restart walkthrough](docs/milestone-2.md)
- [Turret placement walkthrough](docs/milestone-3.md)
- [Run progression and saving walkthrough](docs/milestone-4.md)
- [Clarity, brightness feedback, and run recap walkthrough](docs/milestone-5.md)
- [Slower enemies and committed pursuit walkthrough](docs/milestone-6.md)
- [Versioned online leaderboard walkthrough](docs/milestone-7.md)
- [Charging enemy walkthrough](docs/milestone-8.md)
- [Upgrades, selling, and run results (M9)](docs/milestone-9.md)
- [Swarm performance and leaderboard run details (M10)](docs/milestone-10.md)
- [The Drencher water boss (M11)](docs/milestone-11.md)
- [Full arena and preparation cards (M12)](docs/milestone-12.md)
- [Sound effects and settings (M13)](docs/milestone-13.md)
- [Slow support turret (M14)](docs/milestone-14.md)
- [Stationary ward and encounter pacing (M15)](docs/milestone-15.md)
- [M14–M16 shared roadmap](docs/roadmap-m14-m16.md)
- [Audio and display settings](docs/settings.md)
- [Editing menu scenes and the shared Theme](docs/menu-scenes.md)
- [Design concept](docs/concept.html) — open this HTML file in a browser.

### M16: survive until dawn

The Snuffer arrives at **15:00** while ordinary enemies keep spawning. Dodge its
five-wide aimed volleys and full-circle droplet rings. Below half health, it fires
three overlapping rings; at one-third health, Desperation accelerates its
repositioning 2.5x and shortens recovery. Frostbells slow its movement with
reduced boss susceptibility. Stay within 110 pixels of Firstlights to boost
their damage and fire rate by ×1.5 each, upgradeable to ×2.0. A gold ring
marks each boosted turret, even with Reduced Effects on.
Moving within range keeps the boost active. Frostbells are unaffected. The former stationary
ward has been removed, so standing still no longer absorbs damage.

Defeat the Snuffer to reach dawn, bank earnings once, and record your total clear
time. Clears rank ahead of survival-only scores, fastest clear first. Existing
records and saves remain readable. The isolated one-minute boss launcher is for
local testing only and disables online publishing.

## Build a 1.x preview or alpha

Start from `feat/1.x` and target that branch with 1.x pull requests. Keep
`main` for the GPL game. Before porting a Free Edition fix, check the rights
to the change. Never merge the 1.x branch into the Free Edition.

On Linux, install Godot 4.8 with matching Windows x86_64, Linux x86_64 and
non-threaded Web export templates, Git, Bash, GNU tar and GNU sed. Use a clean
checkout for a release candidate. The script reads working copies of tracked
game files, so add new assets to Git before building.

```sh
bash scripts/build-release.sh              # local preview
bash scripts/build-release.sh --alpha 1    # example numbered alpha
```

Each run tests the game, verifies all three exports, discards the Web build
and prints a fresh directory under `export/1.x/`. Inside it, run
`windows/little-last-light.exe` or `linux/little-last-light.x86_64`. Keep the
license, notices and version file beside the executable. No launcher is needed.
The script leaves your checkout, tags and Free Edition exports alone.

The [1.x workflow](.github/workflows/publish.yml) only checks the project.
It does not upload artifacts, create releases, or deploy to Pages or itch.io.
The Free Edition publishing instructions and launcher live on
[main](https://github.com/pelletiermaxime/little-last-light/tree/main#desktop-launcher).

### Private Windows alpha launcher

Authorized testers can download the **alpha setup EXE** from the
[private releases](https://github.com/pelletiermaxime/little-last-light-alpha/releases/latest).
Sign in to GitHub with the invited account. Setup includes the game and opens
Little Last Light Alpha at Play. It has its own shortcuts, installs and saves.
For updates, install GitHub CLI on Windows and run `gh auth login --hostname github.com --web`
once with the same account. Reopen the launcher with Automatic updates enabled.
It checks on startup, verifies the download and keeps the previous game build.
Switching back pauses automatic updates. Saves stay in the shared alpha profile.

Maintainers can package a numbered Windows export with Go, zip, unzip and
NSIS 3. Pass the Windows folder printed by the game build. For example, to
package alpha 2 and then publish it **only when authorized**:

```sh
bash scripts/build-release.sh --alpha 2
bash launcher/build.sh windows --alpha 2 export/1.x/1.0.0-alpha.2.XXXXXXXX/windows
bash launcher/publish-alpha.sh 2 "Release notes for testers"
```

Use a new number each time. The private repo's latest release supplies the
installer and game ZIP. The public project and its CI never receive those files.

### Maintainer checklist for a paid itch.io alpha

1. Review the license, asset permissions and contributor grants before launch.
   Use a **separate paid downloadable project** for the alpha and final 1.0.
   Keep the existing free browser page and its HTML5 channel intact.
2. Start with [restricted access](https://itch.io/docs/creators/access-control).
   Set a [project minimum price](https://itch.io/docs/creators/pricing) and
   leave individual file prices unset. Explain current content, unfinished
   features, save compatibility and which future downloads buyers will get.
3. Build from the reviewed commit using a fresh alpha number. Test both
   desktop builds, updates and save isolation. Record the commit and the
   version from `version.txt` with the release notes.
4. Only when authorized to publish, use [Butler](https://itch.io/docs/butler/pushing.html)
   to push each platform directory to the paid project's matching
   `windows` or `linux` channel, with `--userversion-file` pointing at that
   directory's `version.txt`. Verify the target before each upload. Updates
   can become available immediately. Keep the channels for future versions.
5. Test access with a download key and verify pricing and visibility before
   opening sales. Keep 1.x builds off public GitHub Releases and Pages.

### Automatic versions and changelog

The build labels are `1.0.0-dev` or `1.0.0-alpha.N`. Windows file metadata
uses a numeric fourth component. These are temporary export settings.
Keep the [changelog](CHANGELOG.md) current under Unreleased. Free Edition
version increments and release writeback run only on `main`.

**Lantern health:** start with 25 HP. Preparation offers four permanent +15 HP upgrades (40, 80, 160, 320 energy), up to 85 HP. Buy with the Lantern HP button, H, or controller R3. Every run starts at your upgraded maximum; resetting the turret layout preserves health upgrades.
