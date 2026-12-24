# Little Last Light — Free Edition

You're the lantern. Place your defenses before nightfall, then weave between
them to boost their firepower. A brighter flame earns you more energy and
draws more shadows. Survive 15 minutes and defeat the Snuffer to see the sunrise.

**[Play free on itch.io](https://max94.itch.io/little-last-light)** ·
[Download for Windows or Linux](https://github.com/pelletiermaxime/little-last-light/releases/latest) ·
[Leaderboard](https://littlelastlight.com/leaderboard) ·
[Run from source](#run-the-project)

## Which edition should I choose?

**Free Edition (0.x)** — You're on `main`. This is a complete, playable night
with three bosses, permanent upgrades and online rankings. Play in your
browser or download the desktop game for free. The optional launcher keeps
you on the Free Edition.

**Early Access (1.x)** — A separate desktop edition is in development for
Windows and Linux. Sales haven't opened yet. The planned introductory price
is **$2.99 USD** on itch.io, including updates through 1.0 there. You can
already [explore the 1.x branch](https://github.com/pelletiermaxime/little-last-light/tree/feat/1.x)
and build it for personal use in Godot for free. Alpha saves are separate
from Free Edition saves.

## License

Copyright © 2026 Maxime Pelletier.

The original code and assets on `main` are licensed under the
[GNU General Public License, version 3 only](LICENSE.txt) (`GPL-3.0-only`).
You may study, modify and redistribute the Free Edition, including commercially,
under those terms. When sharing builds, provide the corresponding source
and preserve the required notices. See [third-party notices](THIRD_PARTY_NOTICES.txt)
for components with their own terms.

The [1.x source-available license](https://github.com/pelletiermaxime/little-last-light/blob/feat/1.x/LICENSE.txt)
allows personal builds and private modifications, as well as monetized gameplay
videos and streams. Sharing 1.x builds, hosting a playable copy or selling the
game requires permission. The GPL rights already granted for Free Edition
material remain in place.

## Run the project

Open `project.godot` in Godot and press F6 for the current scene or F5 for the project. Developed with Godot 4.8 using the Mobile renderer on desktop and Compatibility on the web.

- WASD or arrow keys: move the lantern.
- Alt+Enter on desktop: switch between windowed and borderless fullscreen.
- Space: cycle brightness, energy generation, and enemy spawn rate.
- During a run, click the small brightness indicator along the bottom to cycle Low / Medium / High. Its three segments and energy rate show the current setting.
- The turret stays in place and shoots nearby enemies.
- During a run, **Escape / P / controller Options** pauses or resumes. The pause screen's **Resume** button also works with mouse or controller focus. Movement, combat, the timer, and earnings freeze; Escape still cancels turret placement during preparation.

**Controller:** prompts automatically switch to PlayStation, Xbox, or generic position icons when you use a controller, and back to mouse/keyboard prompts when you use the keyboard/mouse. Menus use the left stick or D-pad to select, Cross/A to confirm, and Circle/B to go back. In placement, the left stick moves the cursor and the D-pad selects toolbar buttons; move the stick to return to the arena. Square/X buys a basic turret, L1/LB buys a slow turret, and R3/right-stick click buys a Watchlight. Cross/A selects or places it, Circle/B cancels, Triangle/Y hides or shows the controls, and R1/RB sells the selected purchased turret. Options/Menu starts or pauses a run. During combat, Cross/A cycles brightness. Upgrades and layout refunds are selected from their buttons, avoiding accidental purchases through shoulder shortcuts. Unknown pads use button-position icons. Username entry still uses the keyboard.

Start in **Preparation** with a compact card over the full arena. Choose **Place turrets**, **Buy upgrades**, or **Start run**. In placement mode, click an existing turret to move it for free, or click a turret purchase button. Turret purchases have no keyboard shortcut. All turret types share the same price: **60, 85, 110, 135… energy**, increasing with each purchased turret in the layout. Left-click to confirm a valid position; **Escape** cancels. The arena fills the window. The transparent placement card sits vertically on the left. Click through its background to place turrets, or press Tab to hide the controls and reach spots underneath buttons. Click **Start run** or press **Enter** when ready; the arena keeps the same bounds during combat.

During a run, construction is locked and enemies spawn faster over time. Newly spawned enemies need one additional turret hit every 30 seconds; their health bars show remaining health. Enemies touching the lantern drain health. At zero health, enemies clear and your earnings are banked. A dedicated results screen shows survival time, earned energy, and your best. Its Leaderboard button opens rankings and record publishing on separate tabs; Continue stays visible on every page. Rankings use Previous/Next buttons with three entries per page, so no menu needs scrolling. Continue returns to preparation. Turrets and unspent energy carry into the next run.

M6 basic enemies move at a fixed **85 pixels/second**, versus the lantern's **220**, and turn at **75 degrees/second** instead of instantly changing direction (2.4 seconds for a half-turn). Their eyes face their travel direction. Open space lets you escape; sharp dodges make pursuers curve around. Enemy speed no longer rises over time. Existing spawn and health scaling are temporary tuning, pending a roster of enemies with different movement patterns.

**Water boss:** The Drencher arrives once at 5:00, with 700 HP and a three-second warning. It slowly pursues the lantern and leaves temporary water puddles. Fresh puddles warn for 0.6 seconds, then deal 8 damage/second while touching the lantern; overlapping puddles do not stack damage. Defeat it with your turrets to clear the water and continue the run.

**Ten-minute boss:** The Rainkeeper arrives once at 10:00 with 900 HP. It marks three consecutive rain strikes, each with a 0.85-second warning, leaving large pools for three seconds. Keep moving through the burst and plan your return to the turrets. Earlier enemies remain in play. See [Rainkeeper mechanics](docs/rainkeeper.md).

**Run goal:** survive until the Snuffer arrives at **15:00**, then defeat it to win. Ordinary enemies and surviving earlier bosses remain in the fight.

Progress saves locally after purchases, upgrades, sales, moves, defeat, every five seconds during combat, and on a normal desktop close. Each minor series has its own file, such as `user://progress-v1-0.2.json`. All patches in a series share energy, turret positions, purchase prices, upgrades, assistance history, personal records and pending publication offers. A new series starts fresh and leaves the previous file intact. A compatible legacy `user://progress-v1.json` can seed a missing slot and remains available to old builds. Achievements and identity stay separate from the versioned files.

**End Run** on the pause screen banks and saves all earned energy and opens the results screen. Continue returns to preparation. Desktop preparation also has **Quit Game**, which saves before closing. The desktop game starts maximized.

**Global upgrades** in preparation affect every existing and future turret. Damage gains +1 per level (60, 120, 240, 480 energy); fire rate gains +25% of its original rate per level (50, 100, 200, 400 energy). Each has four levels. Click an upgrade, or use arrow keys to select it and Enter to confirm; with a controller, select an upgrade and confirm. Menu cards fit shorter windows without scrollbars; U opens the upgrades view.

**Sell selected turret** refunds its original purchase price: select a purchased turret as if moving it, then use the button, **X**, or controller **R1 / RB**. The free starter cannot be sold. New-turret prices still depend on how many you currently own.

**Reset layout** refunds the actual recorded cost of all purchased turrets, restores one free starter to its original position, and saves. Use its button or **R**; with a controller, select the refund button and confirm. Global upgrades, records, and other earned energy remain intact. Upgrading, selling, and resetting are available only in preparation, never during a paused run.

## Online leaderboard

The in-game Records view and results screen show the current minor version's published leaderboard: all `0.0.x` patches share a board, while `0.1.x` starts a separate board. Each board shows one best published run per device across its patches, including existing scores. Editor runs use `dev` as a separate leaderboard: you can publish records, view rankings, and retry failed requests just like a release. Choose **All versions** to browse the [online leaderboard](https://littlelastlight.com/leaderboard).

The results screen offers to publish a new survival record with a username. Pending offers remain available through **Records** in preparation. New records include earned energy, defense investment, and a turret-layout diagram with upgrade levels. Publication is optional. Retrying after a patch still submits the original run's exact version. See the [production website setup](https://github.com/pelletiermaxime/little-last-light/blob/feat/1.x/website/README.md) and [Free Edition integration notes](leaderboard/README.md). Unconfigured builds keep records locally.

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
- [Play in your browser](https://pelletiermaxime.github.io/little-last-light-web/) — updated when a release is published.

## Desktop launcher

On Windows, download [Little Last Light Setup](https://github.com/pelletiermaxime/little-last-light/releases/latest/download/little-last-light-setup-windows-x86_64.exe) and choose **Install**. Setup installs the launcher in `%LOCALAPPDATA%\Programs\Little Last Light` for your account. The launcher opens and downloads the game if needed. Choose **Play** when you're ready. Once installed, you can delete the download. Open **Little Last Light** from Start. Manage Start menu and desktop shortcuts in launcher **Settings**. Uninstall from **Settings → Apps → Installed apps** to remove the launcher and its downloaded builds while keeping your game saves.

For a portable launcher, select **Portable launcher** in Setup or extract the entire [Windows launcher ZIP](https://github.com/pelletiermaxime/little-last-light/releases/latest/download/little-last-light-launcher-windows-x86_64.zip) into its own folder. Run `Little Last Light.exe` and keep `keeper.exe` beside it. Portable and installed launchers share game downloads and preferences in your Windows profile. On Linux, extract the [Linux launcher tarball](https://github.com/pelletiermaxime/little-last-light/releases/latest/download/little-last-light-launcher-linux-x86_64.tar.gz), run `'./Little Last Light'` and keep `keeper` in the same folder.

Open **Little Last Light** to check for the latest published game, read the release notes and play. The launcher downloads updates directly from public GitHub Releases without an account or extra software. An installed game works offline. With automatic updates enabled, the installed Windows launcher also verifies and installs new launcher releases and restarts itself. Portable and Linux launchers update the game only.

The launcher verifies each platform archive against GitHub's SHA-256 digest, checks the version inside, then switches to the new folder. **Settings** lets you switch back one version and pauses automatic updates when you do. Re-enable **Automatic updates** to follow new releases again. The builds share the game's usual saves. Switching builds does not restore an older save.

Enable **Quick play** to launch automatically after a three-second countdown. Press Escape to cancel. The Linux menu installation also lets you open your local Godot checkout from Settings.

Build on Linux with Go 1.24 or newer, a C compiler for the Linux helper, Godot 4.8 and matching export templates. The Windows build also needs NSIS 3 (`makensis`). Run `bash launcher/build.sh linux` or `bash launcher/build.sh windows`. The Windows installer and portable ZIP appear in `export/launcher/`. Keep the launcher and its `keeper` helper together in `export/launcher/<platform>/`. For the Linux application menu run `bash launcher/install-linux.sh`. Run updater tests with `(cd launcher/updater && go test ./...)`. The game and Web exports exclude the launcher project.

The updater uses the public GitHub release API and downloads the archive for the selected tag. Linux uses the system copy of `curl` when available. Windows and Linux systems without it use the built-in HTTPS client.

## Export

Linux, Windows, and Web presets are included in `export_presets.cfg`. Install matching Godot 4.8 export templates and create the `export` folder before exporting through Project → Export. Generated builds and Godot caches are excluded from Git.

Game exports exclude the scenes and scripts under `tests/`. The accompanying source archive keeps them. The benchmark runner enables them in its temporary project.

### M16: survive until dawn

The Snuffer arrives at **15:00** while ordinary enemies keep spawning. Dodge its
five-wide aimed volleys and full-circle droplet rings. Below half health, it fires
three overlapping rings; at one-third health, Desperation accelerates its
repositioning 2.5x and shortens recovery. Pulse turrets slow its movement with
reduced boss susceptibility. Stay within 110 pixels of damage turrets to boost
their damage and fire rate by ×1.5 each, upgradeable to ×2.0. A gold ring
marks each boosted turret, even with Reduced Effects on.
Moving within range keeps the boost active. Slow turrets are unaffected. The former stationary
ward has been removed, so standing still no longer absorbs damage.

Defeat the Snuffer to reach dawn, bank earnings once, and record your total clear
time. Clears rank ahead of survival-only scores, fastest clear first. Existing
records and saves remain readable. The isolated one-minute boss launcher is for
local testing only and disables online publishing.

### Automated builds and publishing

`.github/workflows/publish.yml` builds and tests Windows, Linux and Web on pushes to `main` and `feat/**` branches and on pull requests to `main`. Download previews from the run's artifacts. Preview games keep the current version, use a separate desktop data directory and disable online submissions. The launcher always downloads published releases, so run the game archive directly to try a preview.

To publish, open **Actions → Build and publish game → Run workflow**, select `main` and choose **patch**, **minor** or **major**. Optionally enter a release name such as **The Living Light**. The default **build-only** leaves all public downloads, browser sites, versions and tags alone. Other branches always build previews. If `main` advances during a release build, restart the workflow on the updated commit.

After both test jobs pass, a manual release publishes desktop downloads, launcher archives, source and checksums to [GitHub Releases](https://github.com/pelletiermaxime/little-last-light/releases). The launcher discovers the update there. The version writeback, [GitHub Pages](https://pelletiermaxime.github.io/little-last-light-web/) and configured itch.io uploads follow desktop publication. The separate leaderboard site has [its own deployment](leaderboard/README.md).

Godot and the three required release templates are cached by engine version, runner OS, and architecture. A cache hit skips the download and installation steps. The first run, a Godot version change, or an evicted cache requires a fresh download; the game itself is rebuilt every run.

**Deployment setup**

The public `pelletiermaxime/little-last-light-web` repository serves Pages from `main`, at `/`. A write-enabled deploy key on that repository has its private key stored in this source repository's `PAGES_DEPLOY_KEY` Actions secret. This key is restricted to the web repository and used only in the `pages` job on `main`. Keep the `github-pages` environment open to `main` deployments. Publishing preserves the public README and replaces the exported site files. GitHub then builds the public Pages site. Desktop releases use the source repository's built-in `GITHUB_TOKEN`. Pages does not need to be enabled on the source repository.

### itch.io browser uploads

The `itch` job reuses the same `web-build` artifact as Pages and uploads it with [Butler](https://itch.io/docs/butler/) to the `html5` channel, using CI's assigned release version. Until `ITCH_TARGET` is configured, this job is skipped.

One-time setup in this source repository's **Settings → Secrets and variables → Actions**:

1. Install [Butler](https://itch.io/docs/butler/installing.html), run `butler login`, and store its credential as the **secret** `BUTLER_API_KEY`. The [authentication documentation](https://itch.io/docs/butler/login.html) lists the credential file locations and the `wharf` key in itch.io's API-key settings. Enter the key directly in GitHub's secret form.
2. Set the **variable** `ITCH_TARGET` to `username/game-slug`, without a URL scheme or channel suffix. For example, `https://username.itch.io/little-last-light` becomes `username/little-last-light`. The itch.io project must already exist and the key must have access to it.
3. Choose a release increment when running the workflow on `main`.
4. After the first upload, open itch.io's **Edit game** page, set the project kind to **HTML**, and mark the `html5` upload as **playable in the browser**, then save. See [Butler's HTML-game instructions](https://itch.io/docs/butler/pushing.html#html--playable-in-browser-games). Later uploads update the same channel automatically.

An itch.io failure is visible as a failed job and does not block Pages or desktop publication. Retry the failed job to upload that run's existing artifact again. Remove `ITCH_TARGET` to disable future itch.io uploads.

### Automatic versions and changelog

`scripts/prepare-release.py` calculates the selected increment from existing `vMAJOR.MINOR.PATCH` Git tags. From `0.1.5`, patch selects `0.1.6`, minor selects `0.2.0` and major selects `1.0.0`. The script stamps the selected version into the build and each export's `version.txt`. After desktop publication succeeds, CI commits the assigned version back to `project.godot` on `main`.

Releases use [CHANGELOG.md](CHANGELOG.md) for their notes, with a comparison link and download instructions. The script selects a matching `## [X.Y.Z]` section if present, otherwise `## [Unreleased]`. Empty or previously published entries produce a short no-player-facing-changes note. An optional `docs/releases/X.Y.Z.md` adds a milestone recap to that release and the launcher's notes only. Retrying the same published source commit reuses its version and preserves the published assets and notes.

Update Unreleased alongside player-facing changes, using `### Added`, `### Changed`, and `### Fixed` as needed. Development-only previews and test tools belong in PR descriptions, not player release notes. After publication, `--record-published` archives the exact release notes under the assigned version and GitHub's actual UTC publication date. It removes only matching published entries from Unreleased, preserving newer additions and edits. The workflow retries a rejected push against fresh `main`, never force-pushes, and fails visibly if writeback cannot finish. Retry the failed recording job to recover; already recorded releases are left unchanged. The bot uses `GITHUB_TOKEN` and a `[skip ci]` metadata commit, avoiding a release loop. Tags continue to identify the source used to build the release, not the subsequent metadata commit.

The Pages job publishes the public repository commit. Final site deployment runs in the public repository's Pages workflow.

The Web preset has threads disabled, allowing it to run on Pages without custom cross-origin isolation headers. Desktop downloads are unsigned. Extract the Windows zip and run `little-last-light.exe`; extract the Linux tarball and run `./little-last-light.x86_64` (the archive preserves executable permissions).

To reproduce the build locally on Linux, install Godot 4.8, its matching export templates, Go 1.24 or newer, a C compiler, NSIS 3, Python 3, `zip`, `unzip` and `tar`, then run `bash scripts/build-release.sh`. Fetch the repository tags first to calculate the current version. Set `GODOT_BIN` if the executable has another name. The script imports assets before exporting and writes the site to `export/web`, separate game and launcher archives to `export/downloads`, and version/changelog metadata to `export/release`. When upgrading Godot, update `GODOT_VERSION` in the workflow and use matching local templates.

**Lantern health:** start with 25 HP. Preparation offers four permanent +15 HP upgrades (40, 80, 160, 320 energy), up to 85 HP. Buy with the Lantern HP button, H, or controller R3. Every run starts at your upgraded maximum; resetting the turret layout preserves health upgrades.
