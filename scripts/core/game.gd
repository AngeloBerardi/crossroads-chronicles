extends Node
## Flow between screens, the running campaign and the battle hand-off.

const SAVE := "user://campaign.json"
var main: Node
var screen: Node
var campaign: Campaign
var pending_battle := {}
var battle_from := ""          # "quick" | "campaign" | "menu"
var last_report := ""

const SCREENS := {
	"menu": "res://scripts/ui/main_menu.gd",
	"settings": "res://scripts/ui/settings_screen.gd",
	"quick": "res://scripts/ui/quick_battle.gd",
	"battle": "res://scripts/battle/battle_screen.gd",
	"world": "res://scripts/world/world_screen.gd",
}

func goto(name: String) -> void:
	if screen:
		screen.queue_free()
		screen = null
	var c := Control.new()
	c.set_script(load(SCREENS[name]))
	screen = c
	main.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func start_battle(cfg: Dictionary, from: String) -> void:
	pending_battle = cfg
	battle_from = from
	goto("battle")

func battle_finished(res: Dictionary) -> void:
	if battle_from == "campaign" and campaign:
		last_report = campaign.apply_battle(int(pending_battle.get("enemy_id", -1)), res)
		save_campaign()
		goto("world")
	elif battle_from == "quick":
		goto("quick")
	else:
		goto("menu")

func new_campaign() -> void:
	campaign = Campaign.new()
	campaign.new_game(randi() % 1000000)
	save_campaign()
	goto("world")

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)

func load_campaign() -> bool:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	campaign = Campaign.new()
	campaign.from_dict(d)
	return true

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
	var t := L.t(str(n.get("t", "")))
	return t % args if not args.is_empty() else t
