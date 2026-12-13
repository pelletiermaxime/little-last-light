extends RefCounted

const FINAL_ENCOUNTER_TIME := 900.0
const QUIET_START := FINAL_ENCOUNTER_TIME - 10.0
const CYCLE_SECONDS := 60.0


static func ordinary_spawns_enabled(seconds: float) -> bool:
	return seconds < QUIET_START or seconds >= FINAL_ENCOUNTER_TIME


static func period(seconds: float) -> String:
	var cycle := fposmod(seconds, CYCLE_SECONDS)
	if cycle < 20.0:
		return "Gathering"
	if cycle < 40.0:
		return "Pressure"
	return "Recovery"


static func pursuer_rate_multiplier(seconds: float) -> float:
	if seconds < FINAL_ENCOUNTER_TIME and seconds >= QUIET_START - 5.0:
		return 0.5 * (1.0 - smoothstep(QUIET_START - 5.0, QUIET_START, seconds))
	match period(seconds):
		"Gathering": return 0.65
		"Pressure": return 1.0
		"Recovery": return lerpf(0.25, 0.5, clampf((seconds - 120.0) / 480.0, 0.0, 1.0))
	return 0.0


static func chargers_enabled(seconds: float) -> bool:
	if not ordinary_spawns_enabled(seconds):
		return false
	return period(seconds) == "Pressure" or (seconds >= 60.0 and period(seconds) == "Gathering") or (seconds >= 300.0 and period(seconds) == "Recovery")
