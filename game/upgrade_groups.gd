extends RefCounted

const GROUPS := {
	"lantern": ["health", "energy", "proximity", "fleetfoot"],
	"all": ["damage", "fire_rate"],
	"damage": ["reach", "quickfire", "close_guard"],
	"pulse": ["slow_rate", "slow_strength", "slow_duration"],
	"sniper": ["long_lens", "reload", "far_sight"],
	"ember": ["splash", "lob", "hot_core"],
	"tidecaller": ["undertow", "high_tide", "rising_waters"],
	"stormglass": ["conduction", "downpour", "thunderhead"],
	"eclipse": ["gravity", "event_horizon", "singularity"],
	"cindercoil": ["longcoil", "inferno", "wildfire"],
	"sunspire": ["convergence", "radiance", "afterglow"],
}


static func trim_tier(tower: String, levels: Dictionary, extra := 0) -> int:
	var points := extra
	for upgrade in GROUPS[tower]:
		points += int(levels.get(upgrade, 0))
	if points >= 15:
		return 4
	if points >= 10:
		return 3
	if points >= 5:
		return 2
	return 1 if points > 0 else 0
