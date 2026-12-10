class_name Lessons
extends RefCounted
## The three lessons, each played on the real thing: a skirmish against a band that waits for you,
## a bout with a master at arms, and the first steps on the map of a new campaign.

const MASTER := "Maestro Benvenuto"

static func _rect(c: Control) -> Rect2:
	return c.get_global_rect() if c != null and c.is_visible_in_tree() else Rect2()

# ---------------------------------------------------------------- the skirmish

static func battle_cfg(look: Dictionary) -> Dictionary:
	var mine: Array = []
	for t in [["spears", 32], ["swords", 32], ["archers", 28], ["lightcav", 20]]:
		mine.append({"type": t[0], "men": t[1], "xp": 3})
	var theirs: Array = []
	for t in [["militia", 24], ["recruits", 22], ["archers", 14]]:
		theirs.append({"type": t[0], "men": t[1], "xp": 0})
	var cfg := {"lesson": true, "biome": "green", "seed": 12, "hour": 10.5, "weather": "Sereno", "max_per_side": mini(260, Settings.max_per_side),
		"armies": [{"regs": mine, "captain": true, "faction": "player", "ai": -1},
			{"regs": theirs, "captain": false, "faction": "bandits", "ai": -1}]}
	if not look.is_empty():
		cfg["hero_look"] = look
	return cfg

static func battle(b: Control) -> Guide:
	var sim: BattleSim = b.sim
	var of := func(type: String) -> int:
		for r in sim.regs:
			if r.side == 0 and r.type == type:
				return r.id
		return -1
	var spears: int = of.call("spears")
	var horse: int = of.call("lightcav")
	var card := func(id: int) -> Rect2:
		for c in b.cards:
			if c.reg_id == id:
				return _rect(c)
		return Rect2()
	var mem := {"n": 0}
	sim.event.connect(func(kind: String, _d: Dictionary):
		if kind == "swing":
			mem["n"] = int(mem["n"]) + 1)
	var middle := func() -> Vector2:
		var at := Vector2.ZERO
		var n := 0
		for r in sim.regs:
			if r.side == 0 and not r.captain and r.is_active():
				at += r.pos
				n += 1
		return at / maxf(1.0, float(n))
	var steps: Array = [
		{"title": "La visuale", "text": "Trascina il dito sul campo per spostare lo sguardo. Con due dita avvicini, allontani e ruoti la visuale. Provaci.",
			"enter": func():
				mem["p"] = b.pivot
				mem["d"] = b.dist,
			"done": func() -> bool: return (b.pivot as Vector3).distance_to(mem["p"]) > 10.0 or absf(b.dist - float(mem["d"])) > 10.0},
		{"title": "Scegli un reparto", "text": "In basso ci sono le carte dei tuoi plotoni. Tocca quella dei Lancieri (o il loro stendardo sul campo).",
			"enter": func(): b.sel = [],
			"target": func() -> Rect2: return card.call(spears),
			"done": func() -> bool: return b.sel.has(spears)},
		{"title": "Schierarli", "text": "Tocca il terreno per mandare lì i Lancieri. Se trascini il dito disegni la linea: la lunghezza è il fronte.",
			"enter": func(): mem["s"] = sim.regs[spears].pos,
			"done": func() -> bool: return (sim.regs[spears].pos as Vector2).distance_to(mem["s"]) > 3.0},
		{"title": "Alla battaglia", "text": "Quando lo schieramento ti piace, dai il segnale.",
			"target": func() -> Rect2: return _rect(b.start_btn),
			"done": func() -> bool: return sim.phase != "deploy"},
		{"title": "Avanzare insieme", "text": "Tocca la carta Tutti, poi un punto del campo davanti a te: marciano insieme tenendo la forma.",
			"enter": func():
				b.sel = []
				mem["m"] = middle.call(),
			"target": func() -> Rect2: return card.call(-1),
			"done": func() -> bool: return b.sel.size() >= 3 and (middle.call() as Vector2).distance_to(mem["m"]) > 4.0},
		{"title": "La carica", "text": "Scegli i Cavalleggeri e tocca un nemico. La cavalleria sfonda arcieri e fianchi scoperti; le lance di fronte la fermano.",
			"enter": func(): b.sel = [],
			"target": func() -> Rect2: return card.call(horse),
			"done": func() -> bool: return sim.regs[horse].order == "attack" or sim.regs[horse].engaged},
		{"title": "Le mosse d'arme", "text": "Con un reparto scelto, sopra le carte compare la barra dei suoi comandi: ogni arma ha la sua mossa (muro di lance, salva, carica a fondo). Usane una.",
			"target": func() -> Rect2: return _rect(b.cmd_bar),
			"done": func() -> bool:
				for r in sim.regs:
					if r.side == 0 and not r.captain and (r.boost_t > 0 or r.cd > 0):
						return true
				return false},
		{"title": "In sella al capitano", "text": "Premi il ritratto: combatti tu, in mezzo ai tuoi.",
			"target": func() -> Rect2: return _rect(b.cap_btn),
			"done": func() -> bool: return sim.direct, "place": "top"},
		{"title": "Il tuo braccio", "text": "La leva a sinistra ti muove. A destra: fendente, colpo pesante, parata (tienila), schivata, grido di guerra. Dai tre colpi.",
			"enter": func(): mem["n"] = 0,
			"done": func() -> bool: return int(mem["n"]) >= 3 or not sim.direct},
		{"title": "Torna generale", "text": "Premi di nuovo il ritratto per riprendere il comando di tutto il campo.",
			"target": func() -> Rect2: return _rect(b.cap_btn),
			"done": func() -> bool: return not sim.direct},
		{"title": "Ora tocca a loro", "text": "Il nemico si muove. Un reparto che cade a pezzi, preso di fianco o alle spalle, rompe e fugge: gli ordini a sinistra servono a non farti sorprendere. Vinci lo scontro!",
			"enter": func():
				if sim.ai[1] == null:
					sim.ai[1] = AiGeneral.new(sim, 1, 0)},
	]
	var g := Guide.open(b, steps)
	# leaving the lesson early still gives the enemy his general
	g.over.connect(func(_finished: bool):
		if sim.phase != "over" and sim.ai[1] == null:
			sim.ai[1] = AiGeneral.new(sim, 1, 0))
	return g

# ---------------------------------------------------------------- the bout

static func duel_cfg(look: Dictionary) -> Dictionary:
	var me := {"name": "Allievo", "weapon": "spada", "shield": true, "hp": 120.0, "armor": 5.0, "skill": 0.2, "power": 1.0, "helm": "", "armour": "mail"}
	if not look.is_empty():
		me["look"] = look
	var him := {"name": MASTER, "weapon": "spada", "shield": true, "hp": 130.0, "armor": 4.0, "skill": 0.1, "power": 0.8, "helm": "cap", "armour": "cloth"}
	return {"duel": true, "lesson": true, "seed": 7, "style": "paziente", "level": 0, "weather": "Sereno", "biome": "green", "title": "Lezione d'armi", "fighters": [me, him]}

static func duel(s: Control) -> Guide:
	var sim: DuelSim = s.sim
	var did := {}
	var heard := func(kind: String, d: Dictionary):
		var who := int(d.get("by", d.get("i", -1)))
		if who == 0:
			did[kind] = int(did.get(kind, 0)) + 1
			if kind == "windup" and bool(d.get("heavy", false)):
				did["heavy"] = int(did.get("heavy", 0)) + 1
	sim.event.connect(heard)
	sim.ai_on = [false, false]
	var wait := {"t": 1.5, "n": 0}
	var close := func():
		# the master keeps his distance for the lesson, and nobody falls before the real bout
		var me: DuelSim.Fighter = sim.f[0]
		var him: DuelSim.Fighter = sim.f[1]
		var gap := me.pos - him.pos
		him.move = gap.normalized() if gap.length() > float(him.w["reach"]) else Vector2.ZERO
		me.hp = maxf(me.hp, me.hp_max * 0.6)
		him.hp = maxf(him.hp, him.hp_max * 0.6)
		me.wind = maxf(me.wind, 60.0)
		him.wind = maxf(him.wind, 60.0)
	var strikes := func(delta: float, heavy: bool):
		close.call()
		wait["t"] = float(wait["t"]) - delta
		if float(wait["t"]) <= 0.0 and sim.can_act(1):
			sim.lower(1)
			wait["n"] = int(wait["n"]) + 1
			sim.attack(1, [DuelSim.HIGH, DuelSim.LEFT, DuelSim.RIGHT, DuelSim.THRUST][int(wait["n"]) * 3 % 4], heavy)
			wait["t"] = 2.6
	var covers := func(delta: float):
		close.call()
		wait["t"] = float(wait["t"]) - delta
		if float(wait["t"]) <= 0.0 and sim.can_act(1):
			wait["n"] = int(wait["n"]) + 1
			sim.guard(1, [DuelSim.HIGH, DuelSim.LEFT, DuelSim.RIGHT][int(wait["n"]) % 3])
			wait["t"] = 2.2
	var fresh := func():
		did.clear()
		wait["t"] = 1.2
		sim.lower(1)
	var steps: Array = [
		{"title": "La guardia", "text": "Il maestro attacca: guarda da che parte porta l'arma e copriti dallo stesso lato con il pollice sinistro. Para due colpi.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.guard),
			"tick": func(d: float): strikes.call(d, false),
			"done": func() -> bool: return int(did.get("block", 0)) + int(did.get("parry", 0)) >= 2},
		{"title": "La parata", "text": "Alza la guardia all'ultimo istante, proprio mentre il colpo arriva: è una parata, e lui resta scoperto.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.guard),
			"tick": func(d: float): strikes.call(d, false),
			"done": func() -> bool: return int(did.get("parry", 0)) >= 1},
		{"title": "Colpire", "text": "Pollice destro: un tocco su un lato è un fendente da quel lato. Colpiscilo dove non si copre, due volte.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.atk),
			"tick": func(d: float): covers.call(d),
			"done": func() -> bool: return int(did.get("hit", 0)) >= 2},
		{"title": "Il colpo pesante", "text": "Tieni premuto invece di toccare: colpisce molto di più e spacca le guardie, ma lo vede arrivare.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.atk),
			"tick": func(d: float): close.call(),
			"done": func() -> bool: return int(did.get("heavy", 0)) >= 1},
		{"title": "La finta", "text": "Mentre carichi, scivola con il dito su un altro lato: il colpo cambia strada e lui si copre dalla parte sbagliata.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.atk),
			"tick": func(d: float): covers.call(d),
			"done": func() -> bool: return int(did.get("feint", 0)) >= 1},
		{"title": "Il calcio", "text": "Contro chi resta chiuso dietro lo scudo, un calcio da vicino gli apre la guardia.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.keys["kick"]),
			"tick": func(d: float): covers.call(d),
			"done": func() -> bool: return int(did.get("kick", 0)) >= 1},
		{"title": "La schivata", "text": "I colpi pesanti non si parano a lungo: schivali. Ogni mossa costa fiato, la barra verde.",
			"enter": fresh, "target": func() -> Rect2: return _rect(s.keys["dodge"]),
			"tick": func(d: float): strikes.call(d, true),
			"done": func() -> bool: return int(did.get("dodge", 0)) >= 1},
		{"title": "Sul serio", "text": "Ora il maestro combatte davvero. Nel torneo ogni campione ha il suo carattere: leggilo prima di colpire.",
			"enter": func():
				sim.f[1].move = Vector2.ZERO
				sim.lower(1)
				sim.ai_on = [false, true]},
	]
	# the card stays to the side: the master and his blade must be seen
	for step in steps:
		step["place"] = "left"
	var g := Guide.open(s, steps)
	g.over.connect(func(_finished: bool): sim.ai_on = [false, true])
	return g

# ---------------------------------------------------------------- the road

## from the title screen: `which` is "battle" or "duel", wearing the saved captain if there is one
static func start(which: String) -> void:
	var look: Dictionary = Game.save_summary().get("look", {})
	DB.player_color = Aspetto.colour(look) if not look.is_empty() else Aspetto.colour(Aspetto.standard())
	Game.start_battle(duel_cfg(look) if which == "duel" else battle_cfg(look), "lesson")

static func world(w: Control) -> Guide:
	var c: Campaign = w.c
	var start := Vector2(c.me()["x"], c.me()["y"])
	var steps: Array = [
		{"title": "La tua compagnia", "text": "Tocca un punto della mappa, o il nome di un luogo: la compagnia ci marcia. Il tempo scorre mentre marci; i tasti in alto lo fermano o lo accelerano.",
			"done": func() -> bool: return Vector2(c.me()["x"], c.me()["y"]).distance_to(start) > 6.0 or w.modal != null, "place": "right"},
		{"title": "Le città", "text": "Entra in una città: tocca il suo nome e raggiungila.",
			"done": func() -> bool: return w.modal != null and w.town_seen >= 0, "place": "right"},
		{"title": "Dentro le mura", "text": "«La città» è per le persone: reclute dai notabili, taglie in bacheca, condotte a palazzo, compagni in taverna. «Gli affari» per mercato, armaiolo, botteghe e gilda. Ogni luogo compra e vende a prezzi diversi.",
			"place": "right"},
		{"title": "La prossima meta", "text": "Esci dalla città. In alto a sinistra c'è l'ambizione che stai inseguendo: toccala per vedere le quattro strade che portano alla vittoria.",
			"done": func() -> bool: return w.modal == null, "place": "right"},
		{"title": "Il libro del capitano", "text": "In basso: il tuo personaggio e i talenti, l'equipaggiamento, le truppe da promuovere, gli incarichi, il clan, il regno e l'enciclopedia.",
			"place": "top"},
		{"title": "Paga e viveri", "text": "Ogni giorno gli uomini mangiano e vanno pagati. Senza pane o senza fiorini il morale crolla e disertano. Cerca taglie, condotte e buoni affari. Buona fortuna, capitano.",
			"place": "top"},
	]
	var g := Guide.open(w, steps)
	g.over.connect(func(_finished: bool):
		Settings.toured = true
		Settings.save_cfg())
	return g
