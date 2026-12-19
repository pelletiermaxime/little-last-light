extends Node2D

enum Phase { PREPARATION, RUNNING, RESULTS }

const PROGRESS_STORE = preload("res://game/progress_store.gd")
const UPGRADES = preload("res://game/upgrade_groups.gd")
const ENCOUNTER_DIRECTOR = preload("res://game/encounter_director.gd")

const BOSS_ENERGY_REWARD: float = 300.0
const BASE_SPEED := preload("res://lantern.gd").BASE_SPEED
const TURRET_SCENE: PackedScene = preload("res://turrets/turret.tscn")
const PULSE_TURRET_SCENE: PackedScene = preload("res://turrets/pulse_turret.tscn")
const WATCHLIGHT := preload("res://turrets/sniper_turret.gd")
const SNIPER_TURRET_SCENE: PackedScene = preload("res://turrets/sniper_turret.tscn")
const EMBER_TURRET_SCENE: PackedScene = preload("res://turrets/ember_turret.tscn")
const MAX_UPGRADE_LEVEL: int = 5
const TIDECALLER_SCENE = preload("res://turrets/tidecaller.tscn")
const STORMGLASS = preload("res://turrets/stormglass.gd")
const STORMGLASS_SCENE = preload("res://turrets/stormglass.tscn")
const ECLIPSE := preload("res://turrets/eclipse.gd")
const ECLIPSE_SCENE := preload("res://turrets/eclipse.tscn")
const CINDERCOIL := preload("res://turrets/cindercoil.gd")
const CINDERCOIL_SCENE := preload("res://turrets/cindercoil.tscn")
const SUNSPIRE_SCENE := preload("res://turrets/sunspire.tscn")
const ELEMENTAL := preload("res://art/elemental.gd")
const FORESTS := preload("res://game/forest_progress.gd")
const BOSS_TOWERS := FORESTS.WOODS_TOWERS + FORESTS.GROVE_TOWERS
const UPGRADE_BASE_COSTS := {"damage": 360, "fire_rate": 300, "health": 100, "slow_rate": 60,
	"slow_strength": 80, "slow_duration": 60, "energy": 100, "proximity": 150, "fleetfoot": 250, "splash": 80,
	"undertow": 80, "high_tide": 100, "rising_waters": 60,
	"conduction": 120, "downpour": 80, "thunderhead": 100,
	"gravity": 80, "event_horizon": 100, "singularity": 120,
	"longcoil": 80, "inferno": 100, "wildfire": 120,
	"convergence": 80, "radiance": 100, "afterglow": 120,
	"reach": 80, "quickfire": 120, "close_guard": 100,
	"long_lens": 80, "reload": 120, "far_sight": 100, "lob": 60, "hot_core": 100}
const PULSE_EFFECTS := {"freeze":"Deep Freeze", "brittle":"Brittle", "frostbite":"Frostbite"}

# A zero FPS limit means unlimited.
@export_range(0, 360, 1, "or_greater") var fps_limit: int = 100:
	set(value):
		fps_limit = maxi(value, 0)
		Engine.max_fps = fps_limit

# Lifetime identity and pre-0.2 saves stay at the original location. Tests and
# standalone playtests can supply an exact save path to isolate the whole profile.
var profile_path := "user://progress-v1.json"
@export var save_path: String = ""
@onready var lantern: Node2D = $Lantern
@onready var clearing := $Clearing

var encounters := ENCOUNTER_DIRECTOR.new()
var forests := FORESTS.new()
var night := preload("res://game/forest_night.gd").new()
var achievements := preload("res://game/achievement_tracker.gd").new()
var statistics := preload("res://game/lifetime_stats.gd").new()
var phase: Phase = Phase.PREPARATION
var pickups: Node2D
var banked_energy: float = 0.0
var damage_level: int = 0
var fire_rate_level: int = 0
var health_level: int = 0
var energy_level: int = 0
var proximity_level: int = 0
var fleetfoot_level := 0
var splash_level := 0
var specialist_levels := {"reach": 0, "quickfire": 0, "close_guard": 0,
	"long_lens": 0, "reload": 0, "far_sight": 0, "lob": 0, "hot_core": 0}
var unlocked_towers: Array[String] = []
var earned_towers: Array[String] = []
# Keep the original save key so purchased Undertow ranks carry over to Ebb and Flow.
var tide_levels := {"undertow": 0, "high_tide": 0, "rising_waters": 0}
var storm_levels := {"conduction": 0, "downpour": 0, "thunderhead": 0}
var sun_levels := {"convergence": 0, "radiance": 0, "afterglow": 0}
var coil_levels := {"longcoil": 0, "inferno": 0, "wildfire": 0}
var eclipse_levels := {"gravity": 0, "event_horizon": 0, "singularity": 0}
var pulse_effect := "freeze"
var boss_reward_earned: bool = false
var boss_reward_amount: float = 0.0
var boss_reward_notice_until: float = 0.0
var slow_levels: Dictionary = {"slow_rate": 0, "slow_strength": 0, "slow_duration": 0}
var best_time: float = 0.0
var version_clears: Dictionary = {}
var autosave_elapsed: float = 0.0
var summary: String = "Arrange your defense, then start your first run."
var save_message: String = ""
var previous_viewport_size: Vector2
var save_is_readable: bool = true
var last_run: Dictionary = {}
var defense: Array = []
var run_energy_invested: float = 0.0
# Editor runs share the dev leaderboard; exports use the stamped release.
var game_version: String = "dev" if OS.has_feature("editor") else str(ProjectSettings.get_setting("application/config/version", "0.0.1"))
var version_bests: Dictionary = {}
var legacy_best_time: float = 0.0
var leaderboard_profile: Dictionary = {"token": "", "username": "", "pending": {}}
var assists: Dictionary = {"cheap_upgrades": false, "short_night": false, "slow_enemies": false, "reduced_damage": false}
const DAMAGE_FACTORS := [1.0, 0.75, 0.5, 0.0]
var damage_taken_factor := 1.0
# Energy and upgrades carry between runs, so eligibility belongs to the save.
var assisted_progress := false
var run_assisted := false
var elemental: ELEMENTAL
var grove_background: Node2D
var grove_outro := 0.0


func set_assist(kind: String, enabled: bool) -> bool:
	if phase != Phase.PREPARATION or not assists.has(kind):
		return false
	assists[kind] = enabled
	if enabled:
		assisted_progress = true
		leaderboard_profile.pending = {}
	save_progress()
	$BuildController._update_interface()
	return true


func night_scale() -> float:
	return 0.5 if assists.short_night else 1.0


func set_damage_taken(value: float) -> bool:
	if phase != Phase.PREPARATION or value not in DAMAGE_FACTORS:
		return false
	damage_taken_factor = value
	return set_assist("reduced_damage", value != 1.0)


func encounter_time() -> float:
	# Child HUD readiness precedes Main's @onready bindings.
	return $Lantern.elapsed / night_scale()


func night_duration() -> float:
	return encounters.final_boss_time * night_scale()


func enemy_movement_multiplier() -> float:
	return 0.5 if assists.slow_enemies else 1.0


func leaderboard_eligible() -> bool:
	return not assisted_progress and not assists.values().has(true)


func _ready() -> void:
	if save_path.is_empty():
		save_path = PROGRESS_STORE.slot_path(profile_path, game_version == "dev")
	else:
		profile_path = save_path
	encounters.game = self
	add_child(encounters)
	Engine.max_fps = fps_limit
	previous_viewport_size = get_arena_rect().size
	$Turret.position = lantern.position + Vector2(80.0, 0.0)
	lantern.died.connect(_on_lantern_died)
	pickups = preload("res://game/run_pickups.gd").new()
	add_child(pickups)
	add_child(night)
	load_progress()
	_sync_forest()
	configure_lantern()
	for turret in get_tree().get_nodes_in_group("turrets"):
		configure_turret(turret)
	if leaderboard_profile.token.is_empty():
		leaderboard_profile.token = Crypto.new().generate_random_bytes(32).hex_encode()
	add_child(achievements)
	achievements.setup(self)
	var achievement_toasts := preload("res://ui/achievement_toasts.gd").new()
	achievement_toasts.name = "AchievementToasts"
	add_child(achievement_toasts)
	achievement_toasts.setup(self)
	$PreparationUI.setup_achievements()
	_set_turrets_active(false)
	lantern._update_status()
	get_viewport().size_changed.connect(_resize_layout)
	get_tree().auto_accept_quit = false


func turret_damage(extra := 0) -> float:
	return 1.0 + 1.5 * (damage_level + extra)


func fire_rate_multiplier(extra := 0) -> float:
	return 1.0 + 0.25 * (fire_rate_level + extra)


func turret_shots_per_second(extra := 0) -> float:
	return fire_rate_multiplier(extra) / 1.5


func watchlight_interval(extra_reload := 0) -> float:
	var interval := 1.0 / turret_shots_per_second()
	return interval * (WATCHLIGHT.RELOAD_MULTIPLIER / (1.0 + specialist_stat("reload", extra_reload)))


func lantern_max_health(extra := 0) -> float:
	return 25.0 + 15.0 * (health_level + extra)


func lantern_speed(extra := 0) -> float:
	return BASE_SPEED * (1.0 + 0.05 * (fleetfoot_level + extra))


func configure_lantern() -> void:
	# Only called in preparation, after loading or purchasing an upgrade.
	lantern.move_speed = lantern_speed()
	lantern.max_health = lantern_max_health()
	lantern.health = lantern.max_health


func configure_turret(turret: Node2D) -> void:
	turret.trim_tier = UPGRADES.trim_tier(turret.turret_type, upgrade_levels())
	if turret.turret_type == "pulse":
		turret.effect = pulse_effect if pulse_unlocked() else ""
		turret.fire_interval = slow_interval()
		turret.slow_factor = 1.0 - slow_strength()
		turret.slow_duration = slow_duration()
		return
	turret.damage = turret_damage()
	turret.fire_interval = 1.0 / turret_shots_per_second()
	if turret.turret_type == "damage":
		turret.attack_range = specialist_stat("reach")
		turret.fire_interval /= 1.0 + specialist_stat("quickfire")
		turret.precision_bonus = specialist_stat("close_guard")
	elif turret.turret_type == "sniper":
		turret.attack_range = specialist_stat("long_lens")
		turret.precision_bonus = specialist_stat("far_sight")
		turret.damage *= WATCHLIGHT.DAMAGE_MULTIPLIER
		turret.fire_interval = watchlight_interval()
	elif turret.turret_type == "ember":
		turret.flight_time = specialist_stat("lob")
		turret.precision_bonus = specialist_stat("hot_core")
		turret.splash_radius = splash_radius()
		turret.fire_interval *= 2.0
	elif turret.turret_type == "tidecaller":
		turret.fire_interval *= 2.4
		turret.return_ratio = tide_stat("undertow") / 100.0
		turret.wave_width = tide_stat("high_tide")
		turret.pool_duration = tide_stat("rising_waters")
	elif turret.turret_type == "stormglass":
		turret.fire_interval *= 3.2
		turret.strike_interval = turret.INTERVAL / fire_rate_multiplier()
		turret.damage *= STORMGLASS.DAMAGE_PER_BOLT
		turret.jumps = int(storm_stat("conduction"))
		turret.radius = storm_stat("downpour")
		turret.duration = storm_stat("thunderhead")
	elif turret.turret_type == "cindercoil":
		turret.longcoil = coil_levels.longcoil
		turret.inferno = coil_levels.inferno
		turret.wildfire = coil_levels.wildfire
		turret.fire_interval = CINDERCOIL.RELOAD / fire_rate_multiplier()
		turret.attack_range = coil_stat("longcoil")
	elif turret.turret_type == "sunspire":
		turret.charge_speed = fire_rate_multiplier() * sun_stat("convergence")
		turret.peak = sun_stat("radiance")
		turret.retention = sun_stat("afterglow")
	elif turret.turret_type == "eclipse":
		turret.damage = 0.0
		turret.fire_interval = ECLIPSE.RELOAD / fire_rate_multiplier()
		turret.strength = eclipse_stat("gravity")
		turret.radius = eclipse_stat("event_horizon")
		turret.duration = eclipse_stat("singularity")
	# Rebuild from base stats above so switching forests or upgrading never stacks the bonus.
	if forests.has_advantage(turret.turret_type):
		var multiplier := 1.0 + forests.elemental_percent / 100.0
		if turret.turret_type == "eclipse":
			turret.strength *= multiplier
		else:
			turret.damage *= multiplier


func specialist_stat(kind: String, extra := 0) -> float:
	var level: int = specialist_levels[kind] + extra
	match kind:
		"reach": return 220 + 12 * level
		"long_lens": return 360 + 20 * level
		"quickfire", "reload", "far_sight": return 0.05 * level
		"lob": return 0.45 - 0.04 * level
		_: return 0.10 * level


func tide_stat(kind: String, extra := 0) -> float:
	var level: int = tide_levels[kind] + extra
	match kind:
		"undertow": return 20 * level
		"high_tide": return 84 + 12 * level
		_: return 2.0 + 0.4 * level


func storm_stat(kind: String, extra := 0) -> float:
	var level: int = storm_levels[kind] + extra
	match kind:
		"conduction": return 2 + level
		"downpour": return STORMGLASS.BASE_RADIUS + 6 * level
		_: return STORMGLASS.BASE_LIFE + STORMGLASS.BOLT_INTERVAL * level


func sun_stat(kind: String, extra := 0) -> float:
	var level: int = sun_levels[kind] + extra
	match kind:
		"convergence": return 1.0 + 0.15 * level
		"radiance": return 2.8 + 0.2 * level
		_: return 0.1 * level


func coil_stat(kind: String, extra := 0) -> float:
	var level: int = coil_levels[kind] + extra
	match kind:
		"longcoil": return CINDERCOIL.REACH + 18 * level
		"inferno": return CINDERCOIL.trail_lifetime(level)
		_: return CINDERCOIL.spread_radius(level)


func eclipse_stat(kind: String, extra := 0) -> float:
	var level: int = eclipse_levels[kind] + extra
	match kind:
		"gravity": return 1.0 + 0.15 * level
		"event_horizon": return ECLIPSE.RADIUS + 7 * level
		_: return ECLIPSE.DURATION + 0.2 * level


func turret_scene(kind: String) -> PackedScene:
	match kind:
		"pulse": return PULSE_TURRET_SCENE
		"sniper": return SNIPER_TURRET_SCENE
		"ember": return EMBER_TURRET_SCENE
		"tidecaller": return TIDECALLER_SCENE
		"stormglass": return STORMGLASS_SCENE
		"cindercoil": return CINDERCOIL_SCENE
		"sunspire": return SUNSPIRE_SCENE
		"eclipse": return ECLIPSE_SCENE
		_: return TURRET_SCENE


func slow_interval(extra := 0) -> float:
	return 3.0 - 0.15 * (slow_levels.slow_rate + extra)


func slow_strength(extra := 0) -> float:
	return 0.45 + 0.05 * (slow_levels.slow_strength + extra)


func slow_duration(extra := 0) -> float:
	return 1.3 + 0.15 * (slow_levels.slow_duration + extra)


func splash_radius(extra := 0) -> float:
	return 65.0 + 7.0 * (splash_level + extra)


func pulse_unlocked() -> bool:
	return not slow_levels.values().has(0)


func select_pulse(effect: String) -> bool:
	if phase != Phase.PREPARATION or $BuildController.placing or not PULSE_EFFECTS.has(effect) or not pulse_unlocked():
		return false
	pulse_effect = effect
	for turret in get_tree().get_nodes_in_group("turrets"):
		if turret.turret_type == "pulse":
			configure_turret(turret)
	save_progress()
	$BuildController._update_interface()
	return true


func upgrade_levels() -> Dictionary:
	var levels := {"damage": damage_level, "fire_rate": fire_rate_level, "health": health_level,
		"energy": energy_level, "proximity": proximity_level, "fleetfoot": fleetfoot_level}
	levels.merge(slow_levels)
	levels.merge(specialist_levels)
	levels.splash = splash_level
	if "tidecaller" in unlocked_towers:
		levels.merge(tide_levels)
	if "stormglass" in unlocked_towers:
		levels.merge(storm_levels)
	if "eclipse" in unlocked_towers:
		levels.merge(eclipse_levels)
	if "cindercoil" in unlocked_towers:
		levels.merge(coil_levels)
	if "sunspire" in unlocked_towers:
		levels.merge(sun_levels)
	return levels


func energy_bonus(level: int) -> int:
	# Keep the first five levels, then taper the marginal return.
	return 25 * mini(level, 5) + 10 * clampi(level - 5, 0, 5)


func energy_multiplier() -> float:
	return (1.0 + energy_bonus(energy_level) / 100.0) * forests.rate()


func proximity_multiplier(extra := 0) -> float:
	return 1.5 + 0.1 * (proximity_level + extra)


func upgrade_cap(kind: String) -> int:
	return 10 if kind == "energy" else MAX_UPGRADE_LEVEL


func _price(kind: String, level: int) -> float:
	if kind == "energy":
		return UPGRADE_BASE_COSTS.energy + 100 * level + 25 * level * (level - 1)
	return UPGRADE_BASE_COSTS[kind] * (1 << level)


func upgrade_cost(kind: String) -> float:
	var level: int = upgrade_levels().get(kind, -1)
	if level < 0:
		return INF
	return _price(kind, level) * (0.5 if assists.cheap_upgrades else 1.0)


func defense_investment() -> float:
	var invested: float = $BuildController.layout_refund()
	var levels := upgrade_levels()
	for kind in levels:
		for level in levels[kind]:
			invested += _price(kind, level)
	return invested


func buy_upgrade(kind: String) -> bool:
	if phase != Phase.PREPARATION or $BuildController.placing:
		return false
	var level: int = upgrade_levels().get(kind, -1)
	if level < 0:
		return false
	var cost := upgrade_cost(kind)
	if level >= upgrade_cap(kind) or banked_energy < cost:
		return false
	banked_energy -= cost
	if kind == "damage":
		damage_level += 1
	elif kind == "fire_rate":
		fire_rate_level += 1
	elif kind == "health":
		health_level += 1
		configure_lantern()
	elif kind == "energy":
		energy_level += 1
	elif kind == "proximity":
		proximity_level += 1
	elif kind == "fleetfoot":
		fleetfoot_level += 1
		configure_lantern()
	elif kind == "splash":
		splash_level += 1
	elif kind in tide_levels:
		tide_levels[kind] += 1
	elif kind in storm_levels:
		storm_levels[kind] += 1
	elif kind in coil_levels:
		coil_levels[kind] += 1
	elif kind in sun_levels:
		sun_levels[kind] += 1
	elif kind in eclipse_levels:
		eclipse_levels[kind] += 1
	elif kind in specialist_levels:
		specialist_levels[kind] += 1
	else:
		slow_levels[kind] += 1
	for turret in get_tree().get_nodes_in_group("turrets"):
		configure_turret(turret)
	save_progress()
	$BuildController._update_interface()
	lantern._update_status()
	get_node("/root/GameAudio").play(&"upgrade")
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func quit_game() -> void:
	# Share the normal window-close save behavior with the preparation button.
	get_node("/root/DisplaySettings").remember_window_size()
	if save_progress() or not save_is_readable:
		get_tree().quit()


func start_tonight() -> void:
	start_run($PreparationUI.forecast.selected)


func _sync_forest() -> void:
	var in_grove := forests.current == forests.GROVE
	clearing.visible = not in_grove
	clearing.process_mode = Node.PROCESS_MODE_DISABLED if in_grove else Node.PROCESS_MODE_INHERIT
	if in_grove:
		grove_background = preload("res://ashen/grove.gd").new()
		add_child(grove_background)
	elif is_instance_valid(grove_background):
		grove_background.free()


func select_forest(id: String) -> bool:
	if phase != Phase.PREPARATION or $BuildController.placing or not forests.available(id):
		return false
	if id != forests.current:
		PROGRESS_STORE.switch_layout(self, id)
		_sync_forest()
		_set_turrets_active(false)
		save_progress()
		$BuildController._update_interface()
		lantern._update_status()
	return true


# Scripted encounters can still request a neutral, repeatable baseline.
func start_run(sky := -1) -> void:
	if phase != Phase.PREPARATION or $BuildController.placing:
		return
	get_node("/root/GameAudio").play(&"confirm")
	_clear_enemies()
	$MajorEffects.reset()
	pickups.reset()
	# Snapshot the defense budget before the run. Unspent savings do not help survival.
	run_energy_invested = defense_investment()
	lantern.reset_damage_stats()
	defense = []
	for turret in get_tree().get_nodes_in_group("turrets"):
		turret.track_run(defense, get_arena_rect().size)
	run_assisted = not leaderboard_eligible()
	achievements.enroll()
	assisted_progress = assisted_progress or run_assisted
	lantern.health = lantern.max_health
	lantern.energy = 0.0
	lantern.elapsed = 0.0
	lantern.brightness = 0
	lantern.projectile_grace_remaining = 0.0
	lantern._center_in_viewport()
	encounters.reset()
	if is_instance_valid(grove_background):
		var fissure := preload("res://ashen/fissure.gd").new()
		add_child(fissure)
		fissure.add_to_group("hazards")
	boss_reward_earned = false
	earned_towers.clear()
	boss_reward_amount = 0.0
	boss_reward_notice_until = 0.0
	autosave_elapsed = 0.0
	phase = Phase.RUNNING
	statistics.begin()
	child_entered_tree.connect(statistics.observe)
	night.begin(sky)
	lantern.running = true
	# Retire the placement cursor and controls once when leaving preparation.
	$BuildController.queue_redraw()
	$BuildController._update_interface()
	_set_turrets_active(true)
	lantern._update_status()


func _on_lantern_died() -> void:
	end_run()


func end_run(voluntary: bool = false, victory: bool = false) -> void:
	if phase != Phase.RUNNING:
		return
	var grove_complete := grove_outro > 0
	if grove_complete:
		grove_outro = 0.0
		voluntary = true
		lantern.set_process(true)
		lantern.set_physics_process(true)
		pickups.set_process(true)
	phase = Phase.RESULTS
	child_entered_tree.disconnect(statistics.observe)
	$TouchLayer/TouchControls.reset()
	get_tree().paused = false
	lantern.running = false
	night.reset()
	pickups.reset()
	# Capture the result before banking clears this run's energy.
	var survival := minf(lantern.elapsed, night_duration())
	var previous_clear := float(version_clears.get(game_version, 0.0))
	var eligible := leaderboard_eligible() and not run_assisted
	var new_clear: bool = eligible and victory and (previous_clear == 0.0 or lantern.elapsed < previous_clear)
	last_run = {"duration": lantern.elapsed, "survival": survival, "victory": victory, "energy": lantern.energy, "new_best": new_clear if victory else survival > best_time, "voluntary": voluntary}
	last_run.grove_complete = grove_complete
	last_run.boss_bonus = boss_reward_amount
	last_run.defense = defense
	last_run.damage_taken = lantern.damage_taken
	last_run.forest = forests.current
	last_run.assisted = not eligible
	last_run.new_best = eligible and last_run.new_best
	if eligible:
		best_time = maxf(best_time, survival)
	if new_clear:
		version_clears[game_version] = lantern.elapsed
	version_bests[game_version] = best_time
	if eligible and forests.current == forests.WOODS and (new_clear or (last_run.new_best and previous_clear == 0.0)):
		leaderboard_profile.pending = {
			"version": game_version,
			"durationMs": maxi(1, int(survival * 1000.0)),
			"energyEarned": lantern.energy,
			"energyInvested": run_energy_invested,
			"turretLayout": _run_turret_layout(),
		}
		if victory:
			leaderboard_profile.pending.clearTimeMs = int(lantern.elapsed * 1000.0)
	var result := "Run ended" if voluntary else "The light went out"
	summary = "%s · %ds survived · +%d energy\nImprove your layout and try again. Best: %ds" % [result, int(lantern.elapsed), int(lantern.energy), int(best_time)]
	if victory:
		summary = "Dawn has come · cleared in %ds · +%d energy" % [int(lantern.elapsed), int(lantern.energy)]
	if grove_complete:
		summary = "The Furnace defeated · +%d energy" % int(lantern.energy)
	forests.finish(lantern.energy, victory)
	banked_energy += lantern.energy
	lantern.energy = 0.0
	_clear_enemies()
	$MajorEffects.finish(victory, voluntary, lantern.global_position)
	clearing.weather.finish()
	var audio := get_node("/root/GameAudio")
	audio.stop_combat()
	if victory:
		clearing.show_dawn()
		audio.play(&"collapse")
		audio.play_dawn()
	elif not voluntary:
		audio.play(&"extinguish")
	_set_turrets_active(false)
	lantern._update_status()
	save_progress()
	$ResultsScreen.show_results()


func continue_to_preparation() -> void:
	if phase != Phase.RESULTS:
		return
	statistics.data = statistics.snapshot(self)
	get_node("/root/GameAudio").stop_combat()
	get_node("/root/GameAudio").play(&"confirm")
	phase = Phase.PREPARATION
	$MajorEffects.reset()
	clearing.reset()
	lantern.get_node("Light").reset()
	$ResultsScreen.hide_results()
	$PreparationUI.forecast.roll()
	$PreparationUI.open_view($PreparationUI.View.MAP if not forests.reveal.is_empty() else $PreparationUI.View.HOME)
	$BuildController._update_interface()
	lantern._update_status()


func _run_turret_layout() -> Dictionary:
	var size := get_arena_rect().size
	var turrets: Array = []
	for turret in get_tree().get_nodes_in_group("turrets"):
		var point: Vector2 = turret.position / size
		turrets.append({"x": point.x, "y": point.y, "type": turret.turret_type})
	return {
		"width": size.x, "height": size.y, "turrets": turrets,
		"upgrades": {"damage": damage_level, "fireRate": fire_rate_level, "health": health_level},
	}


func _clear_enemies(survivors: Array = []) -> void:
	$CombatEffects.reset()
	for hazard in get_tree().get_nodes_in_group("hazards"):
		if hazard in survivors:
			continue
		hazard.process_mode = Node.PROCESS_MODE_DISABLED
		hazard.remove_from_group("hazards")
		hazard.remove_from_group("enemy_projectiles")
		hazard.queue_free()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.remove_from_group("bosses")
		enemy.remove_from_group("final_bosses")
		enemy.remove_from_group("rainkeepers")
		enemy.remove_from_group("chargers")
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.remove_from_group("enemies")
		enemy.queue_free()


func _set_turrets_active(active: bool) -> void:
	if elemental:
		elemental.free()
		elemental = null
	for turret in get_tree().get_nodes_in_group("turrets"):
		if active and DisplayServer.get_name() != "headless" and forests.has_advantage(turret.turret_type) and turret.turret_type != "eclipse":
			if not elemental:
				elemental = ELEMENTAL.new()
				add_child(elemental)
			elemental.towers.append(turret)
		turret.pickups = pickups if active else null
		turret.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		turret.reset_attack()


func _process(delta: float) -> void:
	if phase != Phase.RUNNING:
		return
	if grove_outro > 0:
		if grove_outro <= delta:
			end_run(true)
		else:
			grove_outro -= delta
		return
	autosave_elapsed += delta
	if autosave_elapsed >= 5.0:
		autosave_elapsed = 0.0
		save_progress()
	if forests.current == forests.WOODS:
		clearing.set_night(encounter_time(), night_scale())
	encounters.update(delta)


func _on_final_boss_defeated() -> void:
	# First terminal event wins. A dead lantern can never claim a clear.
	if phase == Phase.RUNNING and lantern.health > 0.0 and encounters.final_boss_spawned:
		statistics.defeat("snuffer")
		achievements.unlock("defeat_snuffer")
		_unlock_tower("eclipse", null)
		end_run(false, true)
		# Towers credit the lethal hit after the synchronous defeat signal returns.
		save_progress.call_deferred()


func _unlock_tower(kind: String, boss: Node2D) -> void:
	if kind in unlocked_towers:
		return
	unlocked_towers.append(kind)
	earned_towers.append(kind)
	# Preserve the sunrise. The victory screen announces the final reward.
	if kind == "eclipse":
		return
	var reward := preload("res://ui/tower_unlock.gd").new()
	add_child(reward)
	reward.begin(self, kind, boss.global_position if boss else lantern.position + Vector2(0, -100))


func _on_smolder_defeated(boss: Node2D) -> void:
	if phase != Phase.RUNNING or lantern.health <= 0 or boss_reward_earned:
		return
	statistics.defeat("smolder")
	boss_reward_earned = true
	boss_reward_amount = BOSS_ENERGY_REWARD * energy_multiplier()
	lantern.energy += boss_reward_amount
	boss_reward_notice_until = lantern.elapsed + 6.5
	_unlock_tower("cindercoil", boss)
	save_progress()
	$GameHUD.refresh()
	get_node("/root/GameAudio").play(&"collapse")


func _on_furnace_defeated(boss: Node2D) -> void:
	if phase != Phase.RUNNING or lantern.health <= 0 or grove_outro > 0:
		return
	statistics.defeat("furnace")
	# Reserve dawn and its seal for the full forest.
	grove_outro = 2.4 if "sunspire" in unlocked_towers else 6.5
	_unlock_tower("sunspire", boss)
	lantern.set_process(false)
	lantern.set_physics_process(false)
	pickups.set_process(false)
	# A pickup or turret can deliver the final hit during its own update.
	_finish_grove_combat.call_deferred()
	_clear_enemies([boss])
	night.reset()
	save_progress()
	$GameHUD.refresh()
	get_node("/root/GameAudio").play(&"collapse")


func _finish_grove_combat() -> void:
	if grove_outro > 0:
		pickups.reset()
		_set_turrets_active(false)


func _on_drencher_defeated(boss: Node2D = null) -> void:
	if phase != Phase.RUNNING or lantern.health <= 0.0 or boss_reward_earned:
		return
	statistics.defeat("drencher")
	boss_reward_earned = true
	if not encounters.rainkeeper_spawned and not encounters.final_boss_spawned:
		clearing.drencher_defeated(encounter_time())
	achievements.unlock("defeat_drencher")
	_unlock_tower("tidecaller", boss)
	boss_reward_amount = BOSS_ENERGY_REWARD * energy_multiplier()
	boss_reward_notice_until = lantern.elapsed + 5.0
	lantern.energy += boss_reward_amount
	save_progress()
	$GameHUD.refresh()
	get_node("/root/GameAudio").play(&"collapse")


func _on_rainkeeper_defeated(boss: Node2D = null) -> void:
	if phase == Phase.RUNNING and lantern.health > 0.0:
		statistics.defeat("rainkeeper")
		if not encounters.final_boss_spawned:
			clearing.rainkeeper_defeated(encounter_time())
		achievements.unlock("defeat_rainkeeper")
		_unlock_tower("stormglass", boss)
		save_progress()
		get_node("/root/GameAudio").play(&"collapse")


func get_arena_rect() -> Rect2:
	var size := get_viewport_rect().size
	return Rect2(Vector2.ZERO, size)


func _resize_layout() -> void:
	var size := get_arena_rect().size
	if previous_viewport_size.x > 0.0 and previous_viewport_size.y > 0.0:
		for turret in get_tree().get_nodes_in_group("turrets"):
			turret.position = (turret.position / previous_viewport_size * size).clamp(Vector2(20, 20), (size - Vector2(20, 20)).max(Vector2(20, 20)))
	previous_viewport_size = size
	queue_redraw()


func save_progress() -> bool:
	return PROGRESS_STORE.save_progress(self)


func reset_progress() -> bool:
	return PROGRESS_STORE.reset_progress(self)


func _restart_after_reset() -> void:
	# Recreate all run state, including future milestone additions, while keeping
	# the selected save path and audio/display autoload preferences.
	var fresh := (load(scene_file_path) as PackedScene).instantiate()
	fresh.profile_path = profile_path
	if save_path == profile_path:
		fresh.save_path = save_path
	var tree := get_tree()
	var parent := get_parent()
	parent.remove_child(self)
	parent.add_child(fresh)
	tree.current_scene = fresh
	queue_free()


func load_progress() -> void:
	PROGRESS_STORE.load_progress(self)


func _valid_save(data: Variant) -> bool:
	return PROGRESS_STORE.is_valid(data, self)
