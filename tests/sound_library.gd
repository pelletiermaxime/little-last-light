extends RefCounted

# Reference mixes from CC0 field recordings (high-quality Freesound previews).
# parabolix, electrical arc     https://freesound.org/people/parabolix/sounds/449013/
# Filmscore, thunderstorm       https://freesound.org/people/Filmscore/sounds/827141/
# Eneasz, spoon on glass       https://freesound.org/people/Eneasz/sounds/206066/
# soundofsong, campfire        https://freesound.org/people/soundofsong/sounds/650574/
# dslrguide, tiny splash       https://freesound.org/people/dslrguide/sounds/321490/
# Mystikuum, water drops       https://freesound.org/people/Mystikuum/sounds/377329/
const WOODLAND := {
	"shot": preload("res://tests/woodland/shot.ogg"),
	"pulse": preload("res://tests/woodland/pulse.ogg"),
	"charge": preload("res://tests/woodland/charge.ogg"),
	"watchlight": preload("res://tests/woodland/watchlight.ogg"),
	"coal": preload("res://tests/woodland/coal.ogg"),
	"burst": preload("res://tests/woodland/burst.ogg"),
	"tide": preload("res://tests/woodland/tide.ogg"),
	"bolt": preload("res://tests/woodland/bolt.ogg"),
}
const LIGHTNING := {
	"Chain": preload("res://tests/woodland/chain.ogg"),
	"Arc": preload("res://tests/woodland/arc.ogg"),
	"Rain": preload("res://tests/woodland/rain.ogg"),
	"Glass": preload("res://tests/woodland/glass.ogg"),
}
const PULSES := {
	"Frost": preload("res://audio/night/pulse.ogg"),
	"Deep": preload("res://tests/woodland/pulse_deep.ogg"),
	"Ice": preload("res://tests/woodland/pulse_ice.ogg"),
	"Old chime": preload("res://tests/woodland/pulse_chime.ogg"),
}
const BEAMS := {
	"Flare": preload("res://audio/night/watchlight.ogg"),
	"Silk": preload("res://tests/woodland/beam_silk.ogg"),
	"Dusk": preload("res://tests/woodland/beam_dusk.ogg"),
	"Anvil": preload("res://tests/woodland/beam_anvil.ogg"),
}
const OPTIONS := {"pulse": PULSES, "watchlight": BEAMS}

# The six scene-owned sounds have dynamic levels. Use a representative level
# for each so the raw wick and weather recordings don't drown out the towers.
const SHADOW := preload("res://hazards/shadow_strike.gd")
const EXTRA := {
	"wind": [preload("res://audio/night-wind.ogg"), -24.0],
	"wick": [preload("res://audio/wick.ogg"), -11.0],
	"rainfall": [preload("res://audio/forest/rainfall.ogg"), -13.2],
	"thunder": [preload("res://audio/forest/thunder.ogg"), -5.0],
	"rise": [SHADOW.RISE, -5.5],
	"impact": [SHADOW.IMPACT, -2.9],
}

# Short label, trigger, optional portrait from the Codex.
const PAGES := {
	"Towers": {
		"shot": ["Firstlight shot", "Firstlight fires. The impact is a separate sound.", "damage"],
		"hit": ["Enemy hit", "A shadow takes damage and survives. Stormglass and Tidecaller skip this thump.", "pursuer"],
		"pop": ["Enemy death", "A regular shadow dies. This replaces the hit sound.", "pursuer"],
		"pulse": ["Frostbell pulse", "The slowing ring expands. Frostbite damage can trigger Enemy hit.", "pulse"],
		"charge": ["Watchlight charge", "The lens charges just before firing. Also used for eclipses and blood moons.", "sniper"],
		"watchlight": ["Watchlight beam", "The Watchlight fires at a distant shadow.", "sniper"],
		"coal": ["Ember launch", "An Ember Pot launches a coal toward its target.", "ember"],
		"burst": ["Ember blast", "The coal lands. Shadows caught in the blast can add hits and deaths.", "ember"],
		"tide": ["Tidecaller", "A small wave rolls out. Its pools deal damage quietly.", "tidecaller"],
		"coil_rumble": ["Cindercoil wakes", "A sleepy rumble when the last segment lights up.", "cindercoil"],
		"solar_lance": ["Solar Lance", "The sustained fire beneath Sunspire’s beam. Focus raises its pitch and volume.", "sunspire"],
		"solar_vent": ["Sunspire cools", "A brief hiss when a hot beam loses its target.", "sunspire"],
		"coil_sweep": ["Cindercoil leaps", "A gust of embers as the coil unwinds.", "cindercoil"],
		"eclipse_cast": ["Eclipse opens", "The Snuffer’s eye opens above the tower.", "eclipse"],
		"eclipse_pull": ["Eclipse pull", "A low pulse from the center of the vortex.", "eclipse"],
		"bolt": ["Sentinel", "The temporary Sentinel fires at a shadow."],
	},
	"Danger": {
		"track": ["Charger tracking", "A Charger starts lining up its dash.", "charger"],
		"rise": ["Shadow rising", "A Shadow Strike builds under the lantern."],
		"impact": ["Shadow burst", "The marked ground erupts."],
		"damage": ["Lantern hurt", "Your lantern loses health."],
		"rain_warning": ["Rain warning", "The Rainkeeper marks the next splash.", "rainkeeper"],
		"rain": ["Rain impact", "A Rainkeeper strike lands. The steady rain is under Forest.", "rainkeeper"],
		"drencher": ["The Drencher", "First boss arrival.", "drencher"],
		"rainkeeper": ["The Rainkeeper", "Second boss arrival.", "rainkeeper"],
		"snuffer": ["The Snuffer", "Final boss arrival.", "snuffer"],
		"collapse": ["Boss collapse", "A boss falls."],
	},
	"Forest": {
		"wind": ["Night wind", "The continuous wind between gusts."],
		"wick": ["Lantern wick", "The fire recording. In a run its volume pulses with brightness and movement."],
		"rainfall": ["Steady rain", "The rain layer at full intensity."],
		"thunder": ["Thunder", "The delayed rumble after a flash."],
		"drip": ["Water drops", "Drips from the wet forest. Also heard on a tower unlock."],
		"gust": ["Passing gust", "A gust that normally travels across the clearing."],
		"leaves": ["Leaves", "Rustling in the canopy."],
		"branch": ["Branch", "A branch moves overhead."],
		"twig": ["Twig", "A small snap in the woods."],
		"crickets": ["Crickets", "Insects early in the night."],
		"owl": ["Owl call", "An owl calls from one side of the clearing."],
		"reply": ["Owl reply", "A second call answers from across the forest."],
	},
	"Lantern": {
		"brightness": ["Brightness", "Switching lantern brightness."],
		"pickup": ["Powerup", "Collecting a powerup."],
		"lightning": ["Thunderstorm", "Lightning hits a group during the 10-second pickup or the Thunderstorm forecast."],
		"kindling": ["Kindling", "Extra energy starts. Also used for friendly forest events."],
		"flare": ["Flare", "A burst of light damages nearby shadows."],
		"stillness": ["Stillness", "The clearing freezes."],
		"extinguish": ["Light out", "The lantern goes dark."],
		"dawn": ["Dawn", "Victory at sunrise. Morning birds are a separate layer."],
		"morning": ["Morning birds", "The birds that play alongside Dawn."],
		"moonlight": ["Moonlight", "The moonlit clearing."],
	},
	"Clouds": {
		"stormglass": ["Storm thunder", "Thunder when the first cloud forms. Under Woodland, compare the earlier lightning mixes.", "stormglass"],
		"storm_cast": ["Storm crystal", "The tower releases a bright crystal.", "stormglass"],
		"storm_arc": ["Storm strike", "Lightning reaches the first shadow below a cloud.", "stormglass"],
		"storm_jump": ["Storm jump", "Lightning jumps to another nearby shadow.", "stormglass"],
	},
	"Menus": {
		"navigate": ["Navigate", "Moving focus or hovering over a button."],
		"confirm": ["Confirm", "Selecting a menu action."],
		"back": ["Back", "Returning or cancelling placement."],
		"place": ["Place tower", "Setting down a tower in the clearing."],
		"upgrade": ["Upgrade", "Buying an upgrade or collecting a forest reward."],
	},
}

# Timed listening examples, not recordings of a run. Times in seconds.
# Keep the shot and hit simultaneous so muting one is a direct comparison.
const SCENES := {
	"Beam": [3.75, "Watchlight at its starting speed. Solo the beam to skip the charge.", {
		"charge": [0.1], "watchlight": [0.42],
	}],
	"Pulse": [3.0, "Frostbell at its starting speed. One pulse every three seconds.", {
		"pulse": [0.12],
	}],
	"Coil": [2.6, "Cindercoil stirs, then sweeps through the pack.", {
		"coil_rumble": [0.1], "coil_sweep": [0.1 + preload("res://turrets/cindercoil.gd").WINDUP],
	}],
	"Eclipse": [3.5, "The eye opens, then the black hole pulls shadows into orbit.", {
		"eclipse_cast": [0.2], "eclipse_pull": [0.2 + preload("res://turrets/eclipse.gd").FLIGHT],
	}],
	"Chain": [3.8, "One crystal forms a cloud. Five bolts hit a pack of three.", {
		"storm_cast": [0.1], "stormglass": [0.58],
		"storm_arc": [0.74, 1.24, 1.74, 2.24, 2.74],
		"storm_jump": [0.825, 0.91, 1.325, 1.41, 1.825, 1.91, 2.325, 2.41, 2.825, 2.91],
	}],
	"One shot": [2.4, "A Firstlight hits a shadow that survives.", {
		"shot": [0.2, 1.4], "hit": [0.2, 1.4],
	}],
	"Volley": [6.0, "Watchlight, Ember Pot, then three Stormglass strikes.", {
		"charge": [0.1], "watchlight": [0.42], "coal": [1.1], "burst": [1.55],
		"storm_cast": [1.96], "stormglass": [2.44], "storm_arc": [2.6, 3.1, 3.6], "storm_jump": [2.685, 2.77, 3.185], "hit": [0.42, 1.55], "pop": [4.6],
	}],
	"Swarm": [6.0, "A busy defense with a Charger closing in.", {
		"shot": [0.1, 0.47, 0.82, 1.4, 1.85, 2.1, 2.7, 3.4, 3.9, 4.7, 4.95, 5.5],
		"charge": [0.25, 1.95, 3.68, 5.2], "watchlight": [0.57, 2.27, 4.0, 5.52],
		"coal": [0.6, 1.45, 2.8, 4.2, 5.35], "burst": [1.05, 1.9, 3.25, 4.65, 5.8],
		"pulse": [0.3, 1.85, 3.35, 4.9],
		"hit": [0.1, 0.47, 0.82, 1.05, 1.4, 1.9, 2.27, 2.7, 3.25, 3.4, 3.9, 4.65, 4.95, 5.5, 5.8],
		"pop": [0.57, 1.05, 1.85, 2.1, 3.25, 4.0, 4.7, 5.52, 5.8],
		"stormglass": [0.64],
		"track": [2.45], "wind": [0], "rainfall": [0],
	}],
	"Storm": [10.0, "Four Rainkeeper splashes over a rainstorm.", {
		"rainfall": [0], "wind": [0], "thunder": [1.8],
		"rain_warning": [0.3, 1.5, 2.7, 3.9], "rain": [1.15, 2.35, 3.55, 4.75],
		"tide": [0.6, 4.2, 7.8], "stormglass": [1.48, 8.68], "storm_cast": [1, 2.2, 3.4, 8.2, 9.4], "storm_arc": [1.64, 2.14, 2.84, 3.34, 4.04, 8.84, 9.34],
		"drip": [6.4],
	}],
	"Woods": [18.0, "Wind and a steady wick with isolated forest calls.", {
		"wind": [0], "wick": [0], "leaves": [0.5], "owl": [3], "reply": [5.7],
		"gust": [8], "twig": [12], "crickets": [13.5],
	}],
}
