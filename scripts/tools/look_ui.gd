extends Node
## Quick screenshots of the menus only.
## xvfb-run godot --path . --rendering-driver opengl3 -- --ui=/tmp/ui [--only=menu,town,albero,truppe,clan,talenti,...]

var out := "/tmp/ui"
var only: Array = []

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang=") and L.NAMES.has(a.substr(7)):
			Settings.lang = a.substr(7)
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	if Settings.lang != "it" and Game.screen:
		Game.goto("menu")
	run()

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _snap(n: String, wait := 2.0) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)

func run() -> void:
	var tree := get_tree()
	if _want("menu"):
		await _snap("menu", 2.5)
	var opts := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			opts = {"look": Aspetto.random(int(a.substr(7))), "name": "Lucrezia da Montefosco"}
	Game.new_campaign(opts)
	await tree.create_timer(1.0).timeout
	var ws = Game.screen
	var cc: Campaign = Game.campaign
	ws.paused = true
	cc.gold = 1270
	cc.hero["lvl"] = 6
	cc.hero["name"] = "Angelo"
	Capitano.take(cc, "compagnia")
	for id in ["alba", "paga", "massa", "racconti", "polso", "stoccata", "scudo_braccio"]:
		Capitano.take(cc, id)
	Truppe.add(cc, "militia", 6)
	Truppe.add(cc, "spears", 5)
	Truppe.add(cc, "xbows", 4)
	for r in cc.me()["regs"]:
		r["px"] = 200
	cc.prisoners = {"bandits": 4, "swords": 2}
	# a house with something to show on the clan page
	cc.renown = 230
	cc.influence = 145
	cc.companions = ["bice", "tommaso", "gualtiero", "orso"]
	cc.hero["roles"] = {"cerusico": "tommaso", "esploratore": "gualtiero"}
	cc.towns[3]["f"] = "player"
	for h in cc.heroes:
		if h["female"] and int(h["id"]) > 0:
			h["clan"] = 0
			cc.spouse = str(h["name"])
			break
	Regno.send_band(cc, "orso")
	if _want("town"):
		ws._open_town(0)
		await _snap("town", 2.0)
		ws.town_side = 1
		ws._open_town(0)
		await _snap("town_affari", 1.0)
		ws.town_side = 0
		ws._close()
	if _want("assedio") or _want("assedio_macchine") or _want("difesa"):
		var foe := 5
		cc.rep[cc.towns[foe]["f"]] = -80
		cc.gold += 4000
		cc.cargo["legno"] = 26
		cc.cargo["ferro"] = 5
		cc.me()["x"] = float(cc.towns[foe]["x"])
		cc.me()["y"] = float(cc.towns[foe]["y"]) + 3.0
		cc.me()["tx"] = cc.me()["x"]
		cc.me()["ty"] = cc.me()["y"]
		Assedi.open(cc, foe)
		for k in ["ladders", "trebuchet", "catapult", "ram"]:
			Assedi.order(cc, foe, k)
		cc.siege_camp["eng"] = {"catapult": 1, "ladders": 1}
		cc.siege_camp["queue"] = [{"k": "trebuchet", "work": 90}, {"k": "ram", "work": 50}]
		cc.siege_camp["wall"] = {"7": 0.45, "6": 1.0, "5": 0.6}
		cc.siege_camp["days"] = 6
		cc.siege_camp["aim"] = "sinistra"
		ws.siege_report = [["Un tratto di mura crolla: c'è una breccia!", []], ["Gli ingegneri finiscono: %s.", ["Catapulta"]]]
		ws.siege_report_tid = foe
		ws._open_town(foe)
		await _snap("assedio", 2.5)
		if _want("assedio_macchine"):
			var pg: Pager = ws.modal.find_children("*", "Pager", true, false)[0]
			pg.turn(1)
			await _snap("assedio_macchine", 1.0)
		Assedi.lift(cc)
		ws._close()
		if _want("difesa"):
			var lord: Dictionary = cc.parties.filter(func(p): return p["kind"] == "lord")[0]
			cc.towns[3]["siege"] = {"by": int(lord["id"]), "day": 2, "need": 7}
			ws._open_town(3)
			await _snap("difesa", 2.5)
			ws._close()
			cc.towns[3].erase("siege")
	if _want("village"):
		for st in cc.sites:
			if st["kind"] == "villaggio":
				ws._open_site(int(st["id"]))
				break
		await _snap("village", 2.0)
		ws._close()
	if _want("fortuna"):
		Ambizioni.count(cc, "bandit_wins")
		Ambizioni.count(cc, "trade", 90)
		cc.wound = 5
		cc._spawn_band("disertori")
		cc._spawn_band("ventura")
		cc._spawn_band("predoni")
		var k := 0
		for p in cc.parties:
			if p.has("band"):
				p["x"] = float(cc.towns[0]["x"]) + 60.0 - 45.0 * k
				p["y"] = float(cc.towns[0]["y"]) + 30.0 * k
				k += 1
		await _snap("hud_goal", 2.0)
		ws._open_town(0)
		await _snap("town_board", 2.0)
		ws._open_town(0, "incarichi")
		await _snap("bacheca", 2.0)
		ws._close()
		ws.open_book("missioni", "ambizioni", -1)
		await _snap("ambizioni", 1.5)
		ws.close_book()
		ws.open_book("missioni", "incarichi", -1)
		await _snap("diario", 1.5)
		ws.close_book()
		Sorte.capture(cc, {"name": "Compagnia del Corvo", "f": "bandits", "kind": "bandit"})
		ws._fate()
		await _snap("prigionia", 1.5)
		cc.captive = {}
		cc.victory = "corona"
		ws._fate()
		await _snap("trionfo", 1.5)
		cc.victory = ""
		cc.wound = 0
		ws._close()
	for pair in [["albero", "truppe", "albero"], ["truppe", "truppe", ""], ["prigionieri", "truppe", "prigionieri"], ["clan", "clan", ""], ["talenti", "personaggio", ""],
			["inventario", "inventario", ""], ["missioni", "missioni", ""], ["mercante", "mercante", ""], ["regno", "regno", ""], ["enciclopedia", "enciclopedia", ""]]:
		if _want(pair[0]):
			ws.open_book(pair[1], pair[2], -1)
			await _snap(pair[0])
			ws.close_book()
	for bn in [["albero_tiro", "tiro", "xbows"], ["albero_cavalli", "cavalli", "lightcav"], ["albero_nord", "boreali", "bor_axes"], ["albero_steppa", "steppa", "ste_horsearch"],
			["albero_savana", "savana", "sav_elephants"], ["albero_isole", "isole", "iso_corsairs"], ["albero_glorie", "glorie", "jarlguard"]]:
		if _want(bn[0]):
			ws.open_book("truppe", "albero", -1)
			ws.modal.tree_branch = bn[1]
			ws.modal.sel_unit = bn[2]
			ws.modal._refresh()
			await _snap(bn[0], 2.5)
			ws.close_book()
	for tab in ["reclute", "taverna", "mercato", "rocca"]:
		if _want(tab):
			cc.towns[0]["pool"] = {"recruit": 12, "militia": 8, "archers": 6, "spears": 5}
			ws._open_town(0, tab)
			await _snap(tab, 2.5)
			ws._close()
	if _want("market"):
		cc.gold = 4200
		cc.mules = 5
		cc.wagons = 1
		for t in cc.towns:
			Borghi.ensure_town(cc, t)
			Commercio.record(cc, t)
		var r0: Array = Commercio.routes(cc, 1)
		var tid := int(r0[0]["from"]) if not r0.is_empty() else 0
		Cronache.trade(cc, cc.towns[tid], str(r0[0]["good"]), 12)
		cc.cargo["vino"] = 14
		cc.paid["vino"] = 19.0
		Regno.own_caravan(cc, tid, 1500, 1)
		for sb2 in ["compra", "vendi", "viveri", "trasporto", "carovane"]:
			TradeUI.sub = sb2
			ws._open_town(tid, "mercato")
			await _snap("market_" + sb2, 2.0)
			ws._close()
		ws.open_book("mercante", "rotte", -1)
		await _snap("market_book", 2.0)
		ws.close_book()
	for sb in ["feudi", "squadre", "condotta"]:
		if _want("clan_" + sb):
			ws.open_book("clan", sb, -1)
			await _snap("clan_" + sb)
			ws.close_book()
	if _want("signore"):
		ws._hero_talk(int(Nobili.suitors(cc)[0]["id"]), func(): ws._close())
		await _snap("signore", 2.5)
		ws._close()
	if _want("incontro"):
		for pp in cc.parties:
			if pp["kind"] == "lord" and pp.has("hero"):
				ws._on_encounter(int(pp["id"]))
				break
		await _snap("incontro", 2.5)
		ws._close()
	if _want("persuasione"):
		ws._persuade(int(Nobili.suitors(cc)[0]["id"]), "sposa", func(): ws._close())
		await _snap("persuasione", 2.5)
		ws._close()
	if _want("enci"):
		ws.open_book("enciclopedia", "truppe", -1)
		await _snap("enci", 3.0)
		ws.close_book()
	if _want("impostazioni"):
		Game.goto("settings")
		await _snap("impostazioni", 1.5)
		var pagers := Game.screen.find_children("*", "", true, false).filter(func(n): return n is Pager)
		if not pagers.is_empty():
			pagers[0].turn(1)
			await _snap("impostazioni_2", 0.8)
	if _want("nuova"):
		Game.goto("newgame")
		await _snap("nuova", 2.5)
		var ed: LookEditor = Game.screen.editor
		for t in ["viso", "capelli", "abiti", "stemma", "destriero"]:
			ed.tab = t
			ed.view = "figura" if t in ["abiti", "stemma"] else ("cavallo" if t == "destriero" else "volto")
			ed.yaw = LookEditor._facing(ed.view)
			ed._view_row()
			ed._rebuild()
			ed._model()
			await _snap("nuova_" + t, 1.5)
	if _want("rapida"):
		var t0 := Time.get_ticks_msec()
		Game.goto("quick")
		print("quick built in ms ", Time.get_ticks_msec() - t0)
		await _snap("rapida", 2.5)
	tree.quit()
