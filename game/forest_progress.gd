extends RefCounted

const WOODS := "woods"
const GROVE := "grove"
const WOODS_TOWERS := ["tidecaller", "stormglass", "eclipse"]
const GROVE_TOWERS := ["cindercoil", "sunspire"]
const REGIONS := {
	"woods": {"title":"Weeping Woods", "gate":0, "rate":1.0, "trophy":"Moonrise", "playable":true},
	"grove": {"title":"Ashen Grove", "gate":10000, "rate":1.5, "trophy":"Emberfall", "playable":true},
	"wilds": {"title":"Silent Wilds", "gate":40000, "rate":2.0, "trophy":"Aurora", "playable":false},
}

# Simulators can vary this per campaign without changing player saves.
var elemental_percent := 20
var current := WOODS
var lifetime := 0.0
var cleared := {}
# Inactive forests keep their unspent credit alongside their saved layout.
var stored := {}
var tower_credit := 0.0
var reveal := ""


static func saved_price(layout: Dictionary, index: int) -> float:
	if layout.has("turret_costs"):
		return layout.turret_costs[index]
	# Before selling existed, saved order was starter, then purchases at 20, 30…
	return 0.0 if index == 0 else 20.0 + 10.0 * (index - 1)


func has_advantage(kind: String, forest := current) -> bool:
	return elemental_percent > 0 and ((kind in WOODS_TOWERS and forest != WOODS)
		or (kind in GROVE_TOWERS and forest != GROVE))


func advantage_text(kind: String) -> String:
	return "+%d%% %s" % [elemental_percent, "pull" if kind == "eclipse" else "damage"]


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
