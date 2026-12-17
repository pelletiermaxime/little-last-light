# The Rainkeeper

The selected ten-minute boss from issue #2. It arrives once at **10:00** in normal
runs, alongside ordinary enemy pressure and any surviving five-minute Drencher.
The Snuffer still arrives at 15:00 and must be defeated to win.

The Rainkeeper has 1,100 HP and three seconds of protected arrival. It marks four
positions in a row, then recovers for three seconds. At **550 HP** the crown
grows, the warning pitch rises and the circles turn violet. Bursts now have five
strikes and two seconds of recovery. The boss moves toward the lantern during
recovery. Pulse slows affect only that movement. Contact deals no damage.

Every mark locks onto the lantern's current position for **0.85 seconds**.
The next warning begins 0.35 seconds after impact during a burst. Each pool has
a **115 px radius** and lasts **four seconds**. The lantern loses 12 HP per
second while its center is inside one or more pools. At full speed, moving
straight out from a mark takes about 0.52 seconds. Leave room to loop around
the last pools when the next burst starts.

Defeating it clears its water and continues the run. It awards no additional boss
bonus. The HUD prioritizes Snuffer, then Rainkeeper, then Drencher when multiple
bosses survive. The discarded Tidekeeper and Wickwatcher experiments remain in Git
history, rather than in the game.

Automated checks cover scheduling, fixed warnings, both attack phases, dodging at
30, 60 and 120 Hz, pool damage and expiry, overlap, slow movement, pause,
targeting, restart and coexistence with both bosses.
