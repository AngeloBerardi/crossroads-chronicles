extends Node
## Flow between screens, the running campaign and the battle hand-off.

const SAVE := "user://campaign.json"
var main: Node
var screen: Node
var campaign: Campaign
var pending_battle := {}
var battle_from := ""          # "quick" | "campaign" | "menu"
var last_report := ""
var tourney_round := 0
var tourney_town := -1

const SCREENS := {
	"menu": "res://scripts/ui/main_menu.gd",
	"settings": "res://scripts/ui/settings_screen.gd",
	"quick": "res://scripts/ui/quick_battle.gd",
	"battle": "res://scripts/battle/battle_screen.gd",
	"world": "res://scripts/world/world_screen.gd",
	"newgame": "res://scripts/ui/new_campaign.gd",
	"duel": "res://scripts/battle/duel_screen.gd",
}

## the few facts of the saved campaign shown on the title screen ({} if there is none)
func save_summary() -> Dictionary:
	if not has_save():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not (d is Dictionary):
		return {}
	var men := 0
	var parties: Array = d.get("parties", [])
	if not parties.is_empty():
		for r in parties[0].get("regs", []):
			men += int(r.get("men", 0))
	var hero: Dictionary = d.get("hero", {})
	return {"name": str(hero.get("name", "")), "lvl": int(hero.get("lvl", 1)), "men": men, "gold": int(d.get("gold", 0)), "day": int(float(d.get("hours", 0.0)) / 24.0) + 1,
		"look": Aspetto.fix(hero.get("look", {}))}

func goto(name: String) -> void:
	if not name in ["battle", "duel"] and Settings.in_battle:
		Settings.mark_battle(false)
	var page: Loading = null
	if name in Loading.PHRASES and Loading.wanted():
		page = Loading.over(main, name)
		# let the waiting page be drawn before the long work begins
		await get_tree().process_frame
		await get_tree().process_frame
	if screen:
		screen.queue_free()
		screen = null
	var c := Control.new()
	c.set_script(load(SCREENS[name]))
	screen = c
	main.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if page:
		page.opened = true

func start_battle(cfg: Dictionary, from: String) -> void:
	# in the campaign the battle is fought under the light of the hour it begins
	if from != "quick" and campaign and not cfg.has("hour"):
		cfg["hour"] = fmod(campaign.hours, 24.0)
	pending_battle = cfg
	battle_from = from
	Settings.mark_battle(true)
	goto("duel" if cfg.get("duel", false) else "battle")

## the three bouts of a tournament: each champion better than the last, a master in the final
func tourney_cfg() -> Dictionary:
	var cfg := Cronache.duel_cfg(campaign, tourney_round, randi() % 99999, "maestro" if tourney_round >= 3 else "")
	cfg["title"] = L.t("Torneo di %s · turno %d di 3") % [campaign.towns[tourney_town]["name"], tourney_round]
	return cfg

func battle_finished(res: Dictionary) -> void:
	Settings.mark_battle(false)
	if battle_from == "lesson":
		lesson_done = true
		goto("menu")
		return
	if campaign and battle_from in ["tourney", "duel", "practice"]:
		# fighting in person teaches the weapon in hand
		var lo := Armeria.loadout(campaign)
		var sk: String = Armeria.SKILL_OF.get((lo["melee"] as Dictionary).get("k", "spada"), "una_mano")
		Eroe.practice(campaign, sk, 18.0 if res["winner"] == 0 else 8.0)
		Eroe.practice(campaign, "atletica", 4.0)
	if battle_from == "practice" and campaign:
		if res["winner"] == 0:
			campaign.gain_xp(20)
			campaign._note("Il capitano batte il campione dell'arena in allenamento.")
		else:
			campaign._note("Il campione dell'arena ha la meglio, ma il capitano impara.")
		save_campaign()
		goto("world")
		return
	if battle_from == "tourney" and campaign:
		var c := campaign
		if res["winner"] == 0 and tourney_round < 3:
			tourney_round += 1
			c.gain_xp(25)
			start_battle(tourney_cfg(), "tourney")
			return
		if res["winner"] == 0:
			var prize := 350 + 50 * c.diff
			c.gold += prize
			c.renown += 15
			c.gain_xp(80)
			# the prize of a tournament is a fine piece from the armourers of the town
			var fine := Armeria.ITEMS.keys().filter(func(id): return int(Armeria.ITEMS[id]["t"]) >= 4)
			var item: String = fine[(tourney_town * 7 + c.day()) % fine.size()]
			Armeria.add(c, item)
			c.last_loot = [item]
			for n in Borghi.notables_at(c, "t%d" % tourney_town):
				n["rel"] = int(n["rel"]) + 3
			c._note("Campioni del torneo di %s! Premio: %d fiorini e %s.", [c.towns[tourney_town]["name"], prize, Armeria.ITEMS[item]["n"]])
			Ambizioni.count(c, "tourneys")
		else:
			c._note("Sconfitti al torneo di %s, al turno %d.", [c.towns[tourney_town]["name"], tourney_round])
		c.towns[tourney_town]["tourney"] = 0
		save_campaign()
		goto("world")
		return
	if battle_from == "duel" and campaign:
		var c := campaign
		if res["winner"] == 0:
			c.gold += 120
			c.renown += 4
			c.gain_xp(50)
			c._note("Il capitano vince il duello: il cavaliere paga il suo pegno.")
		else:
			c.gold = maxi(0, c.gold - 60)
			c._note("Il capitano perde il duello e una borsa di fiorini.")
		save_campaign()
		goto("world")
		return
	if battle_from == "campaign" and campaign:
		for k in ["defence", "own_regs", "sortie"]:
			if pending_battle.has(k):
				res[k] = pending_battle[k]
		last_report = campaign.apply_battle(int(pending_battle.get("enemy_id", -1)), res)
		save_campaign()
		goto("world")
	elif battle_from == "quick":
		goto("quick")
	else:
		goto("menu")

func new_campaign(opts := {}) -> void:
	campaign = Campaign.new()
	campaign.new_game(randi() % 1000000, opts)
	fresh = true
	dress_company()
	save_campaign()
	goto("world")

var old_save := false
var fresh := false           # a campaign just begun: the map may offer the guided first steps
var lesson_done := false     # back from a lesson: the title screen shows the lessons again

func has_save() -> bool:
	if not FileAccess.file_exists(SAVE):
		return false
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	# campaigns of the old, smaller world cannot be continued
	old_save = typeof(d) == TYPE_DICTIONARY and int(d.get("v", 1)) < Campaign.VERSION
	return typeof(d) == TYPE_DICTIONARY and not old_save

func load_campaign() -> bool:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	if int(d.get("v", 1)) < Campaign.VERSION:
		# a campaign of the old, smaller world: its towns would stand in the sea
		old_save = true
		return false
	campaign = Campaign.new()
	campaign.from_dict(d)
	dress_company()
	return true

## the whole company wears the captain's colours
func dress_company() -> void:
	DB.player_color = Aspetto.colour(campaign.hero["look"])

func save_campaign() -> void:
	if campaign == null:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(campaign.to_dict()))

## A note from the chronicle in the player's language
func note_text(n: Dictionary) -> String:
	var args: Array = []
	for a in n.get("a", []):
		args.append(L.t(a) if a is String else a)
	if str(n.get("t", "")).count("%") != args.size():
		return L.t(str(n.get("t", "")))
	var t := L.t(str(n.get("t", "")))
	return t % args if not args.is_empty() else t
