// Keep the keys stable. Saved feedback refers to a milestone and its idea key.
const milestones = [];
function chapter(id, title, priority, color, pitch, question, trial, sections) {
  const ideas = Object.entries(sections).flatMap(([section, rows]) =>
    rows.map(([key, name, detail]) => ({ id: id + '/' + key, section, name, detail })));
  milestones.push({id, name: title, priority, color, pitch, question, trial, ideas});
}

chapter('m24', 'The Foundations', 'Essential', '#ebbf7f',
  'Keep progress safe and make the first fifteen minutes worth replaying.',
  'When the player has maxed out health and damage, what still makes the opening minutes interesting?',
  'Play the same opening with a fresh save and a late-game defense. Record the first meaningful dodge, first purchase and any stretch where standing still wins. Try M25 before locking in the economy.',
  {
    'What carries over': [
      ['profile', 'One permanent player profile', 'Carry defenses, unlocks and achievements across compatible updates. Back up the old save before migrating it and let people restore it. Never silently reset a collection for a patch or a new forest.'],
      ['seasons', 'Separate progress from competition', 'Start a new leaderboard season only when balance makes old scores incomparable. Keep old records visible and leave the player’s purchases intact.'],
      ['power', 'More ways to play after upgrades', 'Keep the satisfaction of buying power early. Later milestones could unlock different tools instead of yet another increase in health or fire rate. Check whether a fully upgraded player still needs to move.'],
      ['currency', 'Keep energy simple', 'Use energy for defense planning and reward accomplishments with unlocks. Avoid an inventory full of currencies, mandatory chores and repeat farming for basic tools.']
    ],
    'Planning the campaign': [
      ['forests', 'Three independent nights', 'Lifetime energy opens the Ashen Grove and the Silent Wilds. Return to any unlocked forest from the refuge. Each keeps its own layout and best time. See M25.2 for the proposed thresholds.'],
      ['duration', 'A short, complete sitting', 'Each forest’s final boss arrives at 15 minutes. Leave room to breathe between bosses and let the player stop after each sunrise.'],
      ['scope', 'A target worth testing', 'Try for a first campaign clear in 5–8 hours, most unlocks in 12–20, and 25–40 for curious completionists. These are questions for playtests. Cut repetitive hours even if the total comes down.']
    ]
  });

chapter('m25', 'No Two Nights Alike', 'Essential', '#a2d9ae',
  'Pick one of three random forecasts at the refuge before each night.',
  'Choose one of three random forecasts at the refuge, then prepare your defenses. Once the night starts, play uninterrupted.',
  'Try three nights with different forecasts. Does knowing the weather change where you put your towers? Keep the bosses at 5, 10 and 15 minutes.',
  {
    'Agreed direction': [
      ['weather', 'Choose tonight’s forecast', [
        'Show three distinct forecasts drawn at random in the refuge. Each animated forest preview gives a short explanation of how the weather affects play.',
        'Pick one before placing towers. That forecast applies to the upcoming run. Draw a fresh set of three after each run.',
        'The four forecasts are Full Moon, Thunderstorm, Firefly Season and Meteor Shower.'
      ]],
      ['pickups', 'Temporary powerups', [
        'Overcharge doubles turret fire rate. Afterglow keeps a boost active after you leave.',
        'Twin Flame seeks out the largest group of unboosted towers and boosts them for up to 10 seconds. Five Fireflies orbit the lantern for 12 seconds, damaging enemies and bosses. Damage upgrades strengthen each hit.',
        'Thunderstorm strikes random enemies. Wildfire leaves burning embers in your wake.',
        'Guardian blocks the next few hits. Black Hole pulls nearby enemies together.'
      ]],
      ['events', 'Rare forest events', [
        'Firefly swarm — follow it away from your defenses to earn extra energy.',
        'Shooting star — reach the impact site before the glow fades for a temporary powerup.',
        'Lunar eclipse — face more aggressive shadows for 30 seconds and earn double energy.',
        'Wandering spirit — protect it on its way across the clearing for a reward.',
        'Blood Moon turns the forest red and doubles Pursuer pressure for 20 seconds. Each night has a 5% chance to roll one.'
      ]],
      ['codex', 'The refuge Codex', 'Remember 12 collected powerups, two enemies, three bosses, five witnessed events and four played forecasts. Keep hidden entries mysterious. Add forests and towers as they become unlockable.']
    ],
    'Explore later': [
      ['waves', 'Mix up the waves after adding more enemies', [
        'Send more Chargers one night and swarms of weak Pursuers the next.',
        'Try fewer, tougher enemies or alternate a rush with a quiet stretch.',
        'Occasionally concentrate attacks on one side of the clearing.'
      ]],
      ['synergies', 'Turret combinations · for M28', [
        'Pulse slows a target so Watchlight hits it harder.',
        'Ember Pot ignites a shadow and Gale spreads the fire.',
        'Stormglass chains extra damage through enemies in puddles.',
        'Two nearby Prisms form a beam between them.',
        'Bramble holds shadows in the burning ground left by Ember Pot.'
      ]]
    ],
    'Previous feedback': [
      ['rare', 'Retired · A pickup that lasts until dawn', 'The original proposal let a rare pickup grant a ghost lantern for the rest of the run. Pickups stay temporary.'],
      ['choices', 'Retired · Mid-run card selection', 'The original proposal paused play to choose one of three cards. This idea has been dropped.']
    ]
  });

chapter('m25.1', 'Balance Simulator', 'Essential', '#8edacf',
  'Let the game play itself between human playtests.',
  'Which purchases help a player survive, and how many nights does a new forest take to reach?',
  'Run matched seeds in the Weeping Woods. Compare damage, income, extra towers and Pulse, first holding position and then moving. Pick the most surprising result for a human playtest.',
  {
    'Measure the current game': [
      ['watch', 'Watch a bot play', [
        'Launch <code>node scripts/balance.mjs --watch</code>. Try AFK, Patroller, Survivor, Booster, Greedy or Experienced. Choose a spending plan and starting budget.',
        'Compare Rings, Fortress, Spread, Clusters and Beginner. Each keeps the free starter and uses legal placements.',
        'Play at 1×, 2×, 4×, 8× or 16×. Pause, end a night early or let the bot advance automatically.',
        'Press U to review purchases by night. Green numbers show new levels and towers. Add <code>--plan all</code> to <code>--compare</code> to start with four spending plans.',
        'Use <code>node scripts/balance.mjs --compare</code> to watch four bots at 16×. Compare players, spending plans or layouts with a common seed, budget and clock. The next night starts 0.65 seconds after the last bot finishes. Turn Auto off to study the stats.'
      ]],
      ['recap', 'Inspect your defenses after a night', 'Open Defense stats on the results screen. Compare hits, slows, damage and damage per minute per tower. Select a dot on the layout to find individual towers that might benefit from moving.'],
      ['engine', 'Run real nights headlessly', 'Use the game’s combat, prices, rewards and boss timing. Give each strategy a separate disposable profile. Replay any seed and keep the chosen forecast and purchases in the report.'],
      ['report', 'Compare survival and progression', 'Show survival, energy earned, boss encounters and defeats, tower damage and slows. Track the first run to reach 10,000 and 40,000 lifetime energy. Show an unreached target honestly.'],
      ['checks', 'Play the outliers yourself', 'Check short and long runs, an apparently dominant purchase and an ignored tower. A scripted route cannot tell us whether a dodge feels fair. Re-run the same batch after a change.']
    ],
    'First results': [
      ['baseline', 'How long to reach 10,000?', [
        'Income took 67 minutes over 30 nights. Damage took 81 minutes over 27 nights. A shorter night can make a loss worthwhile.',
        'Pulse took 90 minutes and extra towers took 110. Try a human run with Pulse before changing its price.',
        'One matching sequence of 48 nights per strategy, patrolling on Medium in the Weeping Woods. Times exclude the refuge. No earnings bonus from later forests.',
        'Reproduce with <code>node scripts/balance.mjs --motion patrol --nights 48 --out export/balance-progression</code> and open <code>export/balance-progression/index.html</code>.'
      ]]
    ]
  });

chapter('m25.2', 'Forest Progression', 'Essential', '#9bc9a0',
  'Every night brings the next forest closer, even after a defeat.',
  'Can someone stuck on the Snuffer explore a tougher forest and bring something useful home?',
  'Try 10,000 and 40,000 lifetime energy. Check the pace for a struggling player as well as a veteran. These are starting values for playtests.',
  {
    'Explore at your own pace': [
      ['map', 'A map in the refuge', 'Show misty previews of locked forests with a progress bar, lifetime total and amount remaining. Reveal a new path when the player returns. Each forest remembers its defense layout and best time.'],
      ['gates', 'Earn your way in', ['Weeping Woods opens immediately at ×1 energy.', 'Ashen Grove opens at 10,000 lifetime energy. Test ×1.5 earnings and a much harder night.', 'Silent Wilds opens at 40,000. Test ×2 earnings and the toughest encounters.']],
      ['bank', 'One bank and one lifetime total', 'All forests share energy, tower unlocks, upgrades, achievements and Codex discoveries. Count earnings once, including defeats. Spending never delays an unlock. Refunds never increase the lifetime total. Prevent duplicate refunds across layouts.'],
      ['victory', 'Make each sunrise matter', 'A clear earns an exclusive reward, a permanent change in the refuge and a mark on the map. Consider a lantern or trophy. Clearing all three forests reveals the true ending. No victory is required to visit another forest.']
    ]
  });

chapter('m25.3', 'Upgrade Economy', 'Essential', '#edbc7b',
  'Make a specialist tower as tempting as another global upgrade.',
  'When would you buy a Pulse upgrade before more damage?',
  'Compare the current opening costs of 380 for all three Pulse upgrades and 220 for damage plus fire rate. Re-run M25.1 before and after each change.',
  {
    'Prices to test': [
      ['prices', 'Three kinds of purchase', ['Lantern health, income and proximity start around 100–200 energy.', 'Global damage, firing speed and possibly range start around 300–500.', 'Individual specializations such as slow duration, splash radius or lightning jumps start around 50–100.']],
      ['energy', 'A longer income curve', 'Try about 15 levels with smaller late bonuses. Replace constant price doubling, which would make the fifteenth level cost 1,638,400 energy. Check both forest thresholds again.'],
      ['freeze', 'Give Pulse a reason to shine', ['Deep Freeze freezes nearby shadows every fifth pulse.', 'Brittle lets other towers deal more damage to slowed shadows.', 'Frostbite damages slowed shadows over time. Test these as alternatives.']]
    ]
  });

chapter('m25.4', 'Boss Towers', 'Essential', '#c6a3fa',
  'The lantern absorbs a fallen boss’s power. Build it into your defenses.',
  'Can you recognize the boss the first time its tower fires?',
  'Keep the three Weeping Woods fights intact. On a first kill, unlock the tower and its Codex entry across all forests, even if the player dies later that night. Placement still costs energy.',
  {
    'First victories': [
      ['woods', 'Weeping Woods rewards', [
        'Each tower inherits a physical feature, a signature attack rhythm and a softer variation of its boss’s sound. Keep friendly effects distinct from danger warnings.',
        'Let a glowing fragment travel from the fallen boss to the lantern. Announce the unlock quietly and show the player what it does at the refuge. No pause, card choice or extra currency.',
        'Design each of the next six bosses alongside its tower. Give players reasons to revisit earlier forests and experiment with combinations.'
      ]],
    ],
    'Four playable steps': [
      ['tidecaller', 'M25.4.1 · Tidecaller', [
        'The Drencher’s heart floats over a stone basin. Water swells around it and breaks into a directional wave that pushes shadows back, leaving damaging pools in its wake.',
        'Ebb and Flow sends the wave back for a second hit. High Tide widens the wave. Rising Waters keeps the pools active longer.',
        'Keep existing layouts and progress. Returning players earn the reward on their next kill. Start 1.0 fresh. Check that a first kill followed by defeat still unlocks the tower.'
      ]],
      ['stormglass', 'M25.4.2 · Stormglass', [
        'The Rainkeeper’s crown rises above a storm trapped in glass. Three rain strikes land with the boss’s familiar timing and smaller splashes. Chain lightning leaps from each impact.',
        'Conduction adds jumps. Downpour widens the splash. Thunderhead preserves more damage between jumps. Keep the casting sound distinct from the rain warning.'
      ]],
      ['eclipse', 'M25.4.3 · Eclipse', [
        'The Snuffer’s eye opens above obsidian. Its violet ring forms around a group and collapses inward, pulling shadows into a brief vortex. Echo the enraged pattern with up to three pulses.',
        'Gravity strengthens the pull. Event Horizon widens the ring. Singularity holds the group together longer.'
      ]],
      ['testing', 'M25.4.4 · Build and balance', [
        'Refine tower selection for controller, mouse and touch. Test all seven towers with the simulator, including upgrade costs and performance in crowded waves.',
        'Try pushing shadows back through Pulse range, gathering them with Eclipse and landing Stormglass strikes and Ember Pot blasts on the cluster. Check that control effects cannot permanently stall bosses.'
      ]]
    ],
    'Beyond the woods': [
      ['grove', 'Ashen Grove rewards for M26', ['The Smoldering One unlocks Wildfire, spreading flames when burning enemies die.', 'The Furnace unlocks Sunspire. Its beam grows stronger while focused on one target. Bring it back to fight the Snuffer.', 'The Ashen King unlocks Volcano, causing wide eruptions.']],
      ['wilds', 'Nine bosses, thirteen towers', 'Keep the four original towers. Reserve three more rewards for the Silent Wilds bosses in M31. Check for overlap with M28 before adding more types.']
    ]
  });

chapter('m26', 'The Ashen Grove', 'Essential', '#f3986d',
  'Walk through a burned forest where the light itself can start a fire.',
  'Can heat change your route without turning brightness into a chore?',
  'Test a harder forest at 10,000 lifetime energy with ×1.5 earnings. Compare moving on High with holding ground on Low. Start with heat and one enemy. See M25.4 for the three boss rewards.',
  {
    'A forest without rain': [
      ['mood', 'A sky full of embers', 'Blackened trees frame a dark red sky. Hear hollow wind, cracking wood and deep rumbles. A distant trunk collapses in sparks. Keep the silhouette of the lantern clear in HDR and SDR.'],
      ['heat', 'Heat follows the lantern', 'On High, cracks brighten under your feet before the earth erupts. Move to cool ground or lower the flame and hold your position. The ground itself gives the warning.'],
      ['ending', 'The first drop', 'When the king falls, the embers stop. One drop of rain. Then another. Steam rises, the sky warms to gold and small green shoots break through the ash. Leave time to watch.']
    ],
    'New shadows': [
      ['cinders', 'Cinders', 'Fast sparks split into two weaker fragments on death. A cluster of them rewards good area coverage.'],
      ['burrowers', 'Burrowers', 'A streak of glowing earth marks an underground approach. Dodge the emergence and lure it into range.'],
      ['giants', 'Charred Giants', 'Sustained hits crack the thick shell of a slow giant. Focus fire on one lane while smaller enemies threaten the others.']
    ],
    'Three encounters': [
      ['smolder', 'The Smoldering One', 'A mass of charcoal and molten timber draws widening trails of fire. Leave a route back to your best turret before the trail closes.'],
      ['furnace', 'The Furnace', 'A stationary heart sends fire across the clearing in waves with moving openings. Read a pulse, find the gap, then return to boost.'],
      ['king', 'The Ashen King', 'An antlered silhouette ignites sections of the arena. Each phase changes the shape of the safe ground. Keep a readable escape route even during the final rush.']
    ]
  });

chapter('m27', 'The Lantern Keepers', 'Essential', '#a5c5ff',
  'Pick a flame before dusk. Each lantern changes how you move and defend.',
  'Would you go back to a forest you have already cleared to try another lantern?',
  'Prototype the Keeper and the Wisp on the same layout. If the two players take different paths through the same wave, the choice is doing real work.',
  {
    'At the lantern rack': [
      ['rack', 'Choose a companion', 'Hang lanterns from a beam at the refuge. Give each its own glass, flame, movement, sound and trade-off. Show the ability and its cost before a run.'],
      ['keeper', 'The Keeper', 'The current brass lantern. Balanced health, movement and income, with the familiar proximity boost. Keep it viable all the way to the final night.'],
      ['frost', 'The Frostlight', 'A silver frame with blue frost. Slow enemies nearby, strengthen Pulse and send a frost wave when changing brightness after a cooldown. Pay for that control with slower movement.'],
      ['fire', 'The Wildfire', 'A cracked iron casing trails burning embers. High amplifies offense and pairs well with Ember Pots. Lower health makes a close pass dangerous.'],
      ['wisp', 'The Wisp', 'A fast, fragile violet flame. Leave boosts behind and slip briefly through a shadow with a well-timed brightness change. Pair it with Watchlights and a wide patrol route.'],
      ['roots', 'The Overgrown Lantern', 'Roots sprout protective vines and towers grow stronger while you stay close. Energy pickups can heal you, but your overall income is lower.'],
      ['hollow', 'The Hollow Lantern', 'A fragment of the Snuffer survives the sunrise and appears back at the refuge. Collect fragments from defeated shadows, release a dark pulse and gain power as health falls. No ordinary healing.']
    ]
  });

chapter('m28', 'The Arsenal', 'Essential', '#e7b786',
  'Build defenses around combinations, with room to experiment and undo.',
  'Can a small, clever layout compete with the joy of filling the entire clearing with turrets?',
  'Try one new support turret and one damage turret. Play with and without a budget before changing anyone’s existing layout. Keep the temporary Sentinel distinct from permanent purchases.',
  {
    'Tower candidates · coordinate with M25.4 boss rewards': [
      ['storm', 'Stormglass', 'Lightning leaps between nearby enemies. Group shadows with a slow or a pull before they enter range.'],
      ['bramble', 'Bramble', 'Roots briefly hold a group in place. Set up a volley from nearby damage towers.'],
      ['sun', 'Sunspire', 'A steady beam gains strength while it stays on one target. Powerful against bosses if you can keep them in range.'],
      ['moon', 'Moonwell', 'A support tower slowly charges a shield for the lantern. Visit it between dangerous passes.'],
      ['gale', 'Gale', 'Periodic gusts push enemies away. Place it to protect a gap or steer shadows back into the fire.'],
      ['prism', 'Prism', 'Friendly shots passing through the prism split into weaker projectiles. The angle between two towers becomes part of your layout.'],
      ['grave', 'Gravestone', 'Occasionally return a fallen shadow as a temporary ally. Keep allies visibly distinct from enemies.'],
      ['bell', 'Bell Tower', 'Rhythmic pulses empower nearby turrets. Time your patrol to reinforce a cluster at the right moment.']
    ],
    'What to build': [
      ['budget', 'Test a defense budget', 'Try a 20-point layout with basic towers costing one, Pulse and Ember Pot two, and specialists three. Compare it with unrestricted construction. Drop the cap if it spoils the fun of huge defenses.'],
      ['paths', 'Reversible specializations', 'Let an invested tower branch into two roles. Offer a clear way to undo the choice in preparation without losing earlier purchases.'],
      ['ember', 'Ember Pot branches', 'Volcano fires slowly with an enormous explosion. Wildfire makes smaller blasts that leave burning ground. Pick a boss killer or a swarm trap.'],
      ['watch', 'Watchlight branches', 'Choose a piercing sniper or rapid shots that prioritize Chargers. Give each silhouette a readable difference.'],
      ['layouts', 'Named layouts', 'Save several arrangements for each forest and preview the energy cost before switching. Keep a personal favorite alongside experiments.'],
      ['share', 'Share a layout', 'Let people inspect a leaderboard defense and try a copy within their own unlocked tower set and budget. Preview changes before replacing anything.']
    ]
  });

chapter('m29', 'A Living Refuge', 'High', '#92cfbf',
  'Watch the refuge come back to life as the collection grows.',
  'What should a player notice when they come home after a first victory?',
  'Mock up a new profile and a veteran profile side by side. See whether the room tells the story without making Start Run harder to reach.',
  {
    'A home between nights': [
      ['restore', 'Restore the refuge', 'Begin with a cold fireplace and empty shelves. New blueprints, a warmer fire, challenge decorations and a plant after the Ashen King tell the story of your progress.'],
      ['map', 'The map', 'Reveal new forests on the wall. Choose a forest, darkness level or hand-crafted challenge and see your best clear.'],
      ['bench', 'The workbench', 'Bring placement, purchases and saved arrangements together. Keep a one-button route back into the next night.'],
      ['lanterns', 'The lantern rack', 'The newest lantern appears on a hook when you return. Preview its flame and abilities, including how to unlock missing lanterns.'],
      ['shelf', 'The trophy shelf', 'Put a recognizable object from each fallen boss on the shelf. Inspect achievements and special accomplishments here.'],
      ['window', 'The window', 'Look through the glass to preview tonight’s weather or open the daily challenge.'],
      ['navigation', 'Keep the quick menu', 'Let players select destinations with the current buttons and controller navigation. No walking across a room to retry.']
    ],
    'The journal': [
      ['book', 'Illustrated field notes', 'First sight reveals a name. Defeat reveals behavior. A challenge adds concept art or a short fragment of lore. Include discovered bosses, creatures and blessings.'],
      ['portrait', 'Living portraits', 'The Snuffer’s eye slowly follows the cursor. A single sentence under it reads “Once, it carried a light of its own.” Keep the rest mysterious.']
    ]
  });

chapter('m30', 'Into Darkness', 'High', '#b4a3eb',
  'Revisit cleared forests under stranger rules and tougher boss patterns.',
  'Which challenge sounds exciting before anyone mentions a reward?',
  'Start with one elite, a remixed boss and three challenges. Check whether experienced players change their loadouts or simply buy more health.',
  {
    'Five levels in each forest': [
      ['ladder', 'Darkness I and the ladder', 'Leave the familiar night at level I. A clear unlocks the next level in that forest. Let players return to an easier night whenever they like.'],
      ['two', 'II · Elite shadows', 'Occasional variants join the normal waves. Introduce one trait at a time with a distinctive shape and warning.'],
      ['three', 'III · New boss patterns', 'Give familiar bosses a second trick. Preserve the old visual language so knowledge from earlier fights pays off.'],
      ['four', 'IV · A harsher forest', 'More active environmental hazards and scarcer resources make routes and purchases matter. Avoid long battles against inflated health bars.'],
      ['five', 'V · Nightmare', 'A special form of the final boss closes each forest, with a unique trophy for the refuge.']
    ],
    'Elite traits': [
      ['armor', 'Armored', 'Break a visible shell before full damage reaches the shadow.'],
      ['haste', 'Hasted', 'A distinct trail warns of faster pursuit. Keep the head and turn direction readable.'],
      ['volatile', 'Volatile', 'After death, a short warning marks the coming explosion. Move before it detonates.'],
      ['vampire', 'Vampiric', 'A shadow regains health when it touches the lantern. A clear pulse shows why it survived.'],
      ['shield', 'Shieldbearer', 'A visible link protects nearby shadows. Pull the group apart or take down its protector first.']
    ],
    'Challenge nights · candidates for a collection of 20–30': [
      ['single', 'One Last Light', 'One exceptionally powerful turret. Build your whole route around its reach.'],
      ['glass', 'Glass Lantern', 'Start on 1 HP and survive a perfect night.'],
      ['black', 'Blackout', 'Play the entire night on Low with limited energy.'],
      ['hot', 'Too Hot to Handle', 'High brightness is locked in. The extra income comes with relentless pressure.'],
      ['safe', 'No Safe Place', 'Shadow Strikes start almost immediately. Keep moving while the first wave forms.'],
      ['swarm', 'The Gathering', 'Huge swarms of fragile enemies test crowd control.'],
      ['long', 'The Longest Night', 'Survive a 30-minute night with an extra stretch after the usual finale.'],
      ['friends', 'Old Friends', 'Face two bosses at once. Check that overlapping warnings always leave an escape.'],
      ['wander', 'The Wanderer', 'Stop moving and the proximity boost disappears.'],
      ['poor', 'Poor Keeper', 'Clear the forest with a tiny, fixed defense budget.'],
      ['original', 'The Original', 'Just the brass lantern and basic turrets. No blessings.']
    ]
  });

chapter('m31', 'The Silent Wilds', 'High', '#9cdaee',
  'Carry a flame across frozen lakes into the last night of the campaign.',
  'Can the final forest make players value warmth after learning to fear heat?',
  'Try a frozen lake and a charge from the White Stag. Test a 40,000 lifetime energy gate and ×2 earnings. Choose three boss towers. Reserve the full three-forest ending for players who clear all three.',
  {
    'Cold and silence': [
      ['scene', 'A sky of moving light', 'Snow blows between silver trees. A frozen lake reflects the aurora. In the near silence, something huge crosses behind the tree line.'],
      ['cold', 'A flame going cold', 'Stay on Low too long and frost creeps over the glass, slowing movement and weakening nearby towers. High thaws the lantern while attracting more shadows.'],
      ['ending', 'Dawn across three forests', 'The aurora fills the sky. Snow melts. Light returns to the woods, the grove and the wilds in turn. Let the player linger without a dialogue scene.']
    ],
    'New shadows': [
      ['wisps', 'Wisps', 'Pale creatures vanish into the snowfall. A clear sign marks where they are about to return.'],
      ['bound', 'The Bound', 'Two shadows move together with a dangerous tether. Slip around the pair or cut a path by defeating one.'],
      ['walkers', 'Frostwalkers', 'Heavy steps temporarily freeze nearby turrets. Lead them away from your main cluster.']
    ],
    'The last encounters': [
      ['stag', 'The White Stag', 'A spectral stag charges across the lake and leaves frozen tracks. Plan a return path before its next turn.'],
      ['bell', 'The Bellringer', 'Distant bells announce shockwaves and blizzards. Match each sound with a visible pulse for anyone playing without audio.'],
      ['shadow', 'The First Shadow', 'The source of the darkness returns echoes of rain, fire, frost and Shadow Strikes. Recognize earlier lessons in successive phases. Give each attack its own breathing room.']
    ]
  });

chapter('m32', 'The Endless Night', 'High', '#e5ae72',
  'Stay for an eclipse after victory or take on the same night as everyone else.',
  'What would bring someone back tomorrow after they have already seen every ending?',
  'Test the choice after one clear. Verify that starting Endless never loses a clean victory. Replay a daily seed with a second profile to check equal starting conditions.',
  {
    'After victory': [
      ['eclipse', 'Welcome the Dawn or Keep the Flame Alive', 'Keep the normal sunrise available. If the player opts in, the first rays disappear behind an eclipse. Bank the clear and keep the clock running.'],
      ['endless', 'Escalating combinations', 'Let blessings accumulate. Bring back bosses in unusual pairs and increase swarm pressure. Stress-test late nights with hundreds of chained effects.'],
      ['board', 'A separate Endless board', 'Rank survival beyond dawn independently from forest clears. Include the lantern, forest, time and defensive layout.']
    ],
    'Daily challenge': [
      ['seed', 'The same night for everyone', 'Share a forest, lantern, starting budget, modifiers and seeded blessing offers. Personal upgrades stay home.'],
      ['ranked', 'One ranked attempt', 'Offer one ranked try per day and unlimited unranked practice. Make the difference clear before starting and decide how to handle interrupted runs.'],
      ['cold', 'A Cold Welcome', 'Try the Ashen Grove with Frostlight on Darkness III. Enemies move 20% faster, Ember Pots are unavailable and everyone begins with Afterglow.']
    ]
  });

chapter('m32.1', 'The Observatory', 'Optional', '#a8c9ff',
  'Clear all three forests to light up the Observatory in the refuge. Build a defense with unlimited energy and put it to the test.',
  'You’ve survived the night. What would you build if you could spend as much energy as you wanted?',
  'Summon the Rainkeeper. Compare a wall of Pulse towers with a few well-placed Watchlights under the same storm. Change one tower and try again. Return to the refuge and check that the campaign is untouched.',
  {
    'After the third sunrise': [
      ['unlock', 'Light the Observatory', 'Defeat the final boss in each of the Weeping Woods, Ashen Grove and Silent Wilds, in any order. After the ending, the Observatory windows glow on your return to the refuge.'],
      ['sandbox', 'Build a custom night', 'Choose a forest, forecast and difficulty. Arrange any towers you’ve unlocked, set their upgrades and summon a particular boss or play a full night.'],
      ['watch', 'Take the lantern or watch a bot', 'Play yourself or watch at 1× to 16×. Compare up to four builds on the same seeded night, then inspect damage, hits and slows for each tower.'],
      ['limits', 'Keep experiments separate', 'Leave campaign layouts, energy, unlocks, achievements, records and leaderboards untouched. Design for a controller and test on handheld hardware. Keep headless batches and automated analysis in the M25.1 developer tools.']
    ]
  });

chapter('m33', 'The Little Things', 'Optional', '#df9ebb',
  'Find a secret, practice a boss or learn why a favorite defense worked.',
  'Which small surprise would you tell a friend about the next day?',
  'Try a practice fight and one encounter on a familiar route. Remove anything that interrupts a boss warning or makes the usual night feel like a checklist.',
  {
    'Unexpected encounters': [
      ['rescue', 'A wounded firefly', 'Protect it for a short stretch. A rescued companion might move into the refuge.'],
      ['lantern', 'A distant lantern', 'An unfamiliar light appears at the edge of the forest. Do you leave your defenses to investigate?'],
      ['star', 'A shooting star', 'A brief streak marks a landing spot. Reach it before the glow fades.'],
      ['merchant', 'A passing merchant', 'Trade some health for a blessing. Display the cost and let the player walk away.'],
      ['shrine', 'A hidden shrine', 'Stand nearby long enough to wake it. A dangerous pause could be worth the risk.'],
      ['trail', 'A trail of fireflies', 'Follow a golden swarm through a risky part of the arena to a reward.'],
      ['forecast', 'A forecast before dusk', 'Preview fog, high wind, rain, a blood moon, calm skies or shooting stars before placement. Let the forecast alter a decision without hiding hazards.']
    ],
    'After a run': [
      ['practice', 'Boss practice', 'After a first encounter, reopen that fight in the journal. Practice earns no energy, victories or leaderboard scores. Try the Snuffer again without replaying fifteen minutes.'],
      ['stats', 'An optional breakdown', 'Show damage by tower type, best individual tower, kills, sources of damage, boost time, brightness use, blessings and boss times. Keep the simple recap first.'],
      ['heatmap', 'Trace your route', 'Overlay a movement heatmap on your last layout to see which turrets you visited and where you got trapped.'],
      ['secrets', 'Something hidden', 'Plant clues to an unusual brightness sequence, a rare creature or a hidden lantern. Save a secret boss or alternate ending for when the main campaign is solid.']
    ]
  });

chapter('m34', 'Steam', 'Essential', '#9ebfe2',
  'Make every night easy to start, put down and pick up again.',
  'Can someone install the game, play entirely with a controller, quit mid-night and finish on another device?',
  'Test on a fresh Windows install, Linux and a real handheld. Include offline play, conflicting saves, an interrupted update and a large Endless build.',
  {
    'Playing on Steam': [
      ['launch', 'Direct launch', 'Open the game directly from Steam and let Steam handle updates. Keep the dedicated launcher for standalone installations.'],
      ['cloud', 'Cloud saves', 'Sync profiles and collections. Show enough information to choose between conflicting saves and retain a backup.'],
      ['suspend', 'Suspend a night', 'Resume a single interrupted night with the same health, waves, blessings and rewards. Decide how restores affect competitive runs.'],
      ['achieve', 'Steam achievements', 'Map the existing local catalog to Steam and honor past unlocks where possible. Let offline discoveries sync later.'],
      ['scores', 'One community or Steam rankings', 'Weigh the existing shared website against native Steam boards. Decide which scores should be comparable before splitting the player base.'],
      ['presence', 'Rich Presence', 'Optionally show the current forest, lantern and survival time to friends.']
    ],
    'Comfort and performance': [
      ['pad', 'Controller and Steam Deck', 'Test every menu, layout action, name entry and retry without a physical keyboard. Check focus and text at handheld size.'],
      ['controls', 'Rebind controls', 'Let people remap actions and see the correct prompts. Include a simple route back to defaults.'],
      ['access', 'Readable combat', 'Pair colors with shapes, allow larger text, give camera shake its own control and preserve assistance and reduced effects. Test ultrawide and small windows.'],
      ['language', 'English and French', 'Begin with both languages. Check longer button labels, controller prompts and the short hints that appear in combat.'],
      ['load', 'The biggest swarm', 'Use the existing benchmark with fixed seeds. Measure frame times and memory during mass kills, overlapping boss attacks and a restart after a long night. Keep low settings readable.']
    ]
  });

chapter('m35', 'Dawn', 'Essential', '#ffcf86',
  'Put a complete free night in players’ hands and test the case for $4.99.',
  'After the free sunrise, what makes someone curious enough to buy the rest?',
  'Watch new players try the opening without coaching. Ask what they expected brightness to do, where they lost interest and what made them start a second run. Let those answers set the launch scope.',
  {
    'What players get': [
      ['free', 'Keep a generous free version', 'Keep the Weeping Woods playable in the browser, including its original bosses, lantern and sunrise. Offer a taste of blessings. Preserve the content current players already have.'],
      ['paid', 'A $4.99 full game', 'Offer the extra forests, playable lanterns, advanced towers, deeper blessing pool, higher darkness levels, challenges and Endless. Check whether the first two forests justify the price before promising the third.'],
      ['itch', 'A standalone edition', 'Consider selling the full DRM-free version on itch.io with the installer and launcher while keeping the free browser game easy to find.'],
      ['promise', 'Protect the lonely feeling', 'One warm light in a huge dark forest. Favor environmental storytelling and the existing atmospheric soundscape. Leave multiplayer, mandatory daily tasks, endless stat trees and a continuous generated soundtrack outside 1.0.']
    ],
    'The first public night': [
      ['intro', 'Teach through play', 'Use a short interactive opening for movement, brightness, boosting and placement. Let returning players skip it.'],
      ['test', 'External playtests', 'Watch newcomers and experienced players separately. Track the first death, first useful purchase, first clear and voluntary retries. Shorten repetitive stretches before adding more content.'],
      ['shop', 'Trailer and store page', 'Open with the lantern in danger. Show a brightness decision, a build taking shape and a glimpse of contrasting forests. Decide how much of the sunrise to reveal.'],
      ['launch', 'A release rehearsal', 'Install the candidate from scratch, upgrade an old profile, test the demo handoff and complete a full campaign. Verify controller, saves, offline launch and updates on the actual shipping builds.']
    ]
  });

chapter('m36', 'Companion Mode', 'Optional', '#90d9fa',
  'Bring a little blue lantern into the forest. Choose what it does while you lead the swarm away.',
  'When you have to leave your towers, what would you trust a companion to do for you?',
  'Replay the same Weeping Woods night alone and with the Keeper. Kite a pack away, collect Stillness and return together. Check whether you can spot your own lantern in the rain and tell which towers your buddy is boosting.',
  {
    'A second light after 1.0': [
      ['unlock', 'Meet a spirit at dawn', 'Try unlocking Companion Mode after the first forest clear. A pale blue lantern with a trail of sparks waits in the refuge. Choose a companion there or head out alone.'],
      ['controls', 'Give the spirit its own movement', 'Let Veteran steer a second lantern while you keep full control of yours. Start with one shared defense and cap each tower at one proximity boost. Test a simple recall command on the controller.'],
      ['records', 'Protect solo records', 'Give companion runs their own records and leaderboard. Compare earnings and boss clears against solo runs before deciding how much progress carries over.']
    ],
    'Choose a personality': [
      ['keeper', 'The Keeper', 'Stay near the towers while you kite. Move between groups to refresh Afterglow and cover the side you left behind.'],
      ['wanderer', 'The Wanderer', 'Chase distant pickups and falling stars. Leave nearby rewards for you and show who receives each effect.'],
      ['guardian', 'The Guardian', 'Stay close and help you escape when the pack closes in. Try a brief shield with a visible cooldown.'],
      ['trickster', 'The Trickster', 'Draw a few Pursuers away from you and lead them through Ember Pot blasts, burning trails and vortices.']
    ]
  });

chapter('m37', 'Online Co-op', 'Optional', '#acb5ff',
  'Invite a friend to take the second lantern. Learn Godot multiplayer one playable encounter at a time.',
  'Can two friends trade the jobs of kiting and boosting without losing track of each other?',
  'Start with two controllers in one clearing. Then connect two computers and survive one wave together. Swap roles, race for the same pickup and disconnect a player during the Drencher fight.',
  {
    'From companion to teammate': [
      ['local', 'Hand over the second lantern', 'Let a second controller take the companion’s place. Build one defense together, then try one player drawing shadows away while the other boosts. Test what happens when one light goes out.'],
      ['network', 'Learn by hosting one night', 'Use Godot multiplayer for a private two-player session. Let the host resolve spawns, hits, rewards and tower purchases. Start with movement, then sync one tower, one pickup and one boss.'],
      ['latency', 'Try it over a real connection', 'Compare both screens under delay and packet loss. Check that a pickup pays once, boss warnings arrive in time and both players see the same sunrise.'],
      ['handoff', 'Keep the night alive', 'Try letting a CPU companion take over if the guest disconnects. Test rejoining, agreeing on a retry and keeping co-op records separate from solo scores.']
    ]
  });
