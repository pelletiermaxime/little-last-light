extends RefCounted

const WOODS := "woods"
const REGIONS := {
	"woods": {"title":"Weeping Woods", "gate":0, "rate":1.0, "trophy":"Moonrise", "playable":true},
	"grove": {"title":"Ashen Grove", "gate":10000, "rate":1.5, "trophy":"Emberfall", "playable":false},
	"wilds": {"title":"Silent Wilds", "gate":40000, "rate":2.0, "trophy":"Aurora", "playable":false},
}

var current := WOODS
var lifetime := 0.0
var cleared := {}
# Only inactive layouts live here. The active turrets own their paid prices.
var stored := {}
var reveal := ""


func unlocked(id: String) -> bool:
	return REGIONS.has(id) and lifetime >= REGIONS[id].gate


func available(id: String) -> bool:
	return unlocked(id) and REGIONS[id].playable


func rate() -> float:
	return REGIONS[current].rate


func finish(earned: float, victory: bool) -> void:
	var previous := lifetime
	lifetime += earned
	reveal = ""
	for id in REGIONS:
		if previous < REGIONS[id].gate and unlocked(id):
			reveal = "Path revealed  ·  " + REGIONS[id].title
	if victory and not cleared.has(current):
		cleared[current] = true
		reveal = "Dawn seal earned  ·  " + REGIONS[current].trophy
		if cleared.size() == REGIONS.size():
			reveal = "Dawn across all three forests"
