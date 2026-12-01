class_name Eroe
extends RefCounted
## The captain as a person: six attributes, eighteen skills that grow by doing (0..300),
## focus points that speed up learning, a choice of two perks at 30, 90 and 160 points,
## five traits shaped by deeds, and the roles companions take in the company.
## Pure and static: everything lives in Campaign.hero.

const ATTR := {
	"vigore": ["una_mano", "due_mani", "aste"],
	"controllo": ["arco", "balestra", "lancio"],
	"resistenza": ["cavalcare", "atletica", "forgiare"],
	"astuzia": ["esplorare", "tattica", "furfanteria"],
	"socialita": ["fascino", "comando", "commercio"],
	"intelletto": ["amministrare", "medicina", "ingegneria"],
}
const ATTR_NAME := {"vigore": "Vigore", "controllo": "Controllo", "resistenza": "Resistenza", "astuzia": "Astuzia", "socialita": "Socialità", "intelletto": "Intelletto"}
const SKILL_NAME := {
	"una_mano": "Una mano", "due_mani": "Due mani", "aste": "Armi in asta",
	"arco": "Arco", "balestra": "Balestra", "lancio": "Lancio",
	"cavalcare": "Cavalcare", "atletica": "Atletica", "forgiare": "Forgiare",
	"esplorare": "Esplorare", "tattica": "Tattica", "furfanteria": "Furfanteria",
	"fascino": "Fascino", "comando": "Comando", "commercio": "Commercio",
	"amministrare": "Amministrare", "medicina": "Medicina", "ingegneria": "Ingegneria",
}
const SKILL_DESC := {
	"una_mano": "Spade, asce e mazze con lo scudo. Cresce colpendo in mischia.",
	"due_mani": "Spadoni e asce a due mani. Cresce colpendo in mischia.",
	"aste": "Lance, picche e alabarde. Cresce colpendo e caricando.",
	"arco": "Tiro con l'arco del capitano. Cresce colpendo da lontano.",
	"balestra": "Tiro con la balestra. Cresce colpendo da lontano.",
	"lancio": "Giavellotti e asce da lancio.",
	"cavalcare": "Il capitano in sella e la marcia della compagnia. Cresce viaggiando a cavallo.",
	"atletica": "Fiato e gambe. Cresce marciando e combattendo a piedi.",
	"forgiare": "La fucina: forgiare e fondere armi. Cresce lavorando il ferro.",
	"esplorare": "Vedere prima e più lontano, trovare la strada. Cresce viaggiando.",
	"tattica": "Lo schieramento e i colpi dei reparti. Cresce vincendo battaglie, anche contro forze maggiori.",
	"furfanteria": "Bottino, prigionieri, briganti. Cresce razziando e vendendo prigionieri.",
	"fascino": "Rapporti con signori e popolani. Cresce parlando e convincendo.",
	"comando": "Quanti uomini ti seguono e quanto tengono. Cresce guidando la compagnia.",
	"commercio": "Prezzi migliori e botteghe che rendono. Cresce comprando e vendendo.",
	"amministrare": "Feudi, tasse e viveri. Cresce governando città e castelli.",
	"medicina": "Feriti che tornano nei ranghi. Cresce curando dopo le battaglie.",
	"ingegneria": "Assedi, macchine e mura. Cresce assediando e costruendo.",
}
const TIERS := [30, 90, 160]

## two perks per tier and skill: [name, description, effects]
const PERKS := {
	"una_mano": [[["Lama svelta", "+2 attacco al capitano", {"cap_atk": 2.0}], ["Scudo alto", "+2 difesa al capitano", {"cap_def": 2.0}]],
		[["Colpo netto", "+3 danno al capitano", {"cap_dmg": 3.0}], ["Spadaccini", "Fanti con la spada: +3% a colpire", {"hit": 0.03}]],
		[["Maestro di scherma", "+4 attacco e +2 danno", {"cap_atk": 4.0, "cap_dmg": 2.0}], ["Muro di scudi", "Formazione serrata più salda (+morale)", {"morale": 5.0}]]],
	"due_mani": [[["Fendente", "+3 danno al capitano", {"cap_dmg": 3.0}], ["Spalle larghe", "+30 vita al capitano", {"cap_hp": 30.0}]],
		[["Spezzascudi", "+2 attacco al capitano", {"cap_atk": 2.0}], ["Terrore", "I nemici vicini perdono morale (+carica)", {"charge": 0.08}]],
		[["Furia", "+5 danno al capitano", {"cap_dmg": 5.0}], ["Ferro e sangue", "+50 vita al capitano", {"cap_hp": 50.0}]]],
	"aste": [[["Punta ferma", "+2 attacco al capitano", {"cap_atk": 2.0}], ["Selva di picche", "Fanti con l'asta: +3% a colpire", {"hit": 0.03}]],
		[["Lancia in resta", "Cariche del capitano +25", {"cap_charge": 25.0}], ["Reggere la carica", "+5 morale ai reparti", {"morale": 5.0}]],
		[["Cavaliere", "+4 danno al capitano", {"cap_dmg": 4.0}], ["Muraglia", "+8% a colpire contro i fianchi", {"flank": 0.06}]]],
	"arco": [[["Occhio fino", "Tiratori +5%", {"ranged": 0.05}], ["Corda tesa", "+2 danno di tiro del capitano", {"cap_mdmg": 2.0}]],
		[["Raffica", "Tiratori +8%", {"ranged": 0.08}], ["Arciere a cavallo", "Il capitano tira anche in corsa (+gittata)", {"cap_rng": 20.0}]],
		[["Maestro d'arco", "+4 danno di tiro del capitano", {"cap_mdmg": 4.0}], ["Nugolo di frecce", "Tiratori +12%", {"ranged": 0.12}]]],
	"balestra": [[["Carica rapida", "Ricarica del capitano più svelta", {"cap_reload": -10.0}], ["Quadrelli pesanti", "Tiratori +5%", {"ranged": 0.05}]],
		[["Perforare", "+3 danno di tiro del capitano", {"cap_mdmg": 3.0}], ["Pavesari", "+5 morale ai reparti", {"morale": 5.0}]],
		[["Mira di ferro", "Tiratori +12%", {"ranged": 0.12}], ["Balestriere scelto", "+5 danno di tiro del capitano", {"cap_mdmg": 5.0}]]],
	"lancio": [[["Polso", "+2 danno al capitano", {"cap_dmg": 2.0}], ["Scaramucce", "Tiratori +4%", {"ranged": 0.04}]],
		[["Giavellotto", "+20 vita al capitano", {"cap_hp": 20.0}], ["Pioggia di ferro", "Tiratori +6%", {"ranged": 0.06}]],
		[["Colpo che abbatte", "+4 danno al capitano", {"cap_dmg": 4.0}], ["Tiratori svelti", "Tiratori +10%", {"ranged": 0.1}]]],
	"cavalcare": [[["Buona sella", "Compagnia più svelta del 3%", {"speed": 0.03}], ["Cavallerizzo", "+0,4 velocità del capitano", {"cap_spd": 0.4}]],
		[["Marcia forzata", "Compagnia più svelta del 5%", {"speed": 0.05}], ["Cariche travolgenti", "Cariche +15%", {"charge": 0.15}]],
		[["Nato in sella", "+0,6 velocità e +30 carica al capitano", {"cap_spd": 0.6, "cap_charge": 30.0}], ["Squadroni", "Cariche +25%", {"charge": 0.25}]]],
	"atletica": [[["Fiato lungo", "+20 vita al capitano", {"cap_hp": 20.0}], ["Passo svelto", "Compagnia più svelta del 3%", {"speed": 0.03}]],
		[["Pellaccia", "+2 armatura al capitano", {"cap_armor": 2.0}], ["Fanti instancabili", "+4 morale ai reparti", {"morale": 4.0}]],
		[["Indomito", "+50 vita al capitano", {"cap_hp": 50.0}], ["Marce notturne", "Compagnia più svelta del 6%", {"speed": 0.06}]]],
	"forgiare": [[["Mantice", "La fucina costa il 15% in meno", {"forge": 0.15}], ["Ferro buono", "Le armi forgiate vendono il 10% in più", {"forge_sell": 0.1}]],
		[["Tempra", "La fucina costa il 25% in meno", {"forge": 0.25}], ["Rifinitura", "+1 danno alle armi del capitano", {"cap_dmg": 1.0}]],
		[["Mastro fabbro", "La fucina costa il 40% in meno", {"forge": 0.4}], ["Corazzaio", "+2 armatura al capitano", {"cap_armor": 2.0}]]],
	"esplorare": [[["Occhio lungo", "Vedi più lontano sulla mappa", {"sight": 0.2}], ["Sentieri", "Compagnia più svelta del 3%", {"speed": 0.03}]],
		[["Guide", "Compagnia più svelta del 5%", {"speed": 0.05}], ["Imboscata", "+5% fianchi e spalle", {"flank": 0.05}]],
		[["Vedetta", "Vedi molto più lontano", {"sight": 0.4}], ["Cacciatori", "Viveri: il 15% in meno al giorno", {"food": 0.15}]]],
	"tattica": [[["Occhio per il terreno", "+2% a colpire", {"hit": 0.02}], ["Ordine chiuso", "+4 morale ai reparti", {"morale": 4.0}]],
		[["Martello e incudine", "Fianchi e spalle fanno più male", {"flank": 0.08}], ["Ritirata ordinata", "Fuga dagli scontri più sicura", {"flee": 0.25}]],
		[["Stratega", "+4% a colpire", {"hit": 0.04}], ["Riserve", "+1 reparto al seguito", {"party": 1.0}]]],
	"furfanteria": [[["Mani lunghe", "Bottino +10%", {"loot": 0.1}], ["Catene", "Più prigionieri dopo le vittorie", {"prisoners": 0.15}]],
		[["Ricettatore", "Riscatti +20%", {"ransom": 0.2}], ["Amici dei briganti", "Bottino +15% sui briganti", {"loot": 0.15}]],
		[["Razziatore", "Bottino +20%", {"loot": 0.2}], ["Mercante di uomini", "Riscatti +35%", {"ransom": 0.35}]]],
	"fascino": [[["Bella parola", "Rapporti che crescono più svelti", {"rel": 1.0}], ["Voce del popolo", "Reclute meno care del 5%", {"recruit": 0.05}]],
		[["Diplomatico", "La pace costa il 20% in meno", {"peace": 0.2}], ["Seduttore", "Il corteggiamento riesce più spesso", {"woo": 0.15}]],
		[["Principe di corte", "Rapporti ancora più svelti e +10% influenza", {"rel": 1.0, "influence": 0.1}], ["Tribuno", "Reclute meno care del 12%", {"recruit": 0.12}]]],
	"comando": [[["Voce di ferro", "Il grido torna pronto prima", {"cry": 0.25}], ["Paga puntuale", "Paghe più basse del 5%", {"wage": 0.05}]],
		[["Condottiero nato", "+1 reparto al seguito", {"party": 1.0}], ["Veterani", "+5 morale ai reparti", {"morale": 5.0}]],
		[["Capitano di ventura", "+2 reparti al seguito", {"party": 2.0}], ["Bandiera che attira", "Più prigionieri accettano di passare con voi", {"turn": 0.3}]]],
	"commercio": [[["Naso per gli affari", "Prezzi migliori del 4%", {"price": 0.04}], ["Carri capienti", "+20 carichi di merci", {"cargo": 20.0}]],
		[["Rete di botteghe", "Le botteghe rendono il 20% in più", {"workshop": 0.2}], ["Mercante", "Prezzi migliori del 6%", {"price": 0.06}]],
		[["Banchiere", "Le botteghe rendono il 35% in più", {"workshop": 0.35}], ["Re dei mercati", "Prezzi migliori del 8%", {"price": 0.08}]]],
	"amministrare": [[["Esattore", "Rendite dei feudi +10%", {"tax": 0.1}], ["Granai", "Viveri: il 10% in meno al giorno", {"food": 0.1}]],
		[["Buon governo", "Lealtà dei feudi in crescita", {"loyal": 0.5}], ["Economo", "Paghe più basse del 8%", {"wage": 0.08}]],
		[["Signore illuminato", "Rendite +20% e più lealtà", {"tax": 0.2, "loyal": 0.5}], ["Cancelliere", "+15% influenza", {"influence": 0.15}]]],
	"medicina": [[["Bende pulite", "Il 10% dei caduti si salva", {"heal": 0.1}], ["Erbe", "Il capitano guarisce più svelto (+20 vita)", {"cap_hp": 20.0}]],
		[["Chirurgo", "Il 15% dei caduti si salva", {"heal": 0.15}], ["Ospedale da campo", "+4 morale ai reparti", {"morale": 4.0}]],
		[["Medico di guerra", "Il 25% dei caduti si salva", {"heal": 0.25}], ["Quarantena", "Nessun uomo perso per le malattie: +10% caduti salvati", {"heal": 0.1}]]],
	"ingegneria": [[["Arieti", "La porta cede prima (+20%)", {"siege": 0.2}], ["Scale", "Si sale sulle mura più svelti", {"climb": 0.2}]],
		[["Macchine", "Le macchine d'assedio costano il 20% in meno", {"engines": 0.2}], ["Mura salde", "Gli edifici dei feudi costano il 15% in meno", {"build": 0.15}]],
		[["Ingegnere militare", "La porta cede molto prima (+40%)", {"siege": 0.4}], ["Architetto", "Gli edifici costano il 30% in meno", {"build": 0.3}]]],
}

const TRAITS := ["onore", "misericordia", "valore", "generosita", "calcolo"]
const TRAIT_NAME := {"onore": "Onore", "misericordia": "Misericordia", "valore": "Valore", "generosita": "Generosità", "calcolo": "Calcolo"}
const TRAIT_LEVELS := ["Spregevole", "Dubbio", "", "Stimato", "Esemplare"]

## companion roles in the company and what they bring
const ROLES := {
	"quartiermastro": {"name": "Quartiermastro", "desc": "Viveri il 15% in meno, paghe il 5% in meno", "fx": {"food": 0.15, "wage": 0.05}},
	"esploratore": {"name": "Esploratore", "desc": "Compagnia più svelta del 5%, vedi più lontano", "fx": {"speed": 0.05, "sight": 0.25}},
	"cerusico": {"name": "Cerusico", "desc": "Il 12% dei caduti si salva", "fx": {"heal": 0.12}},
	"ingegnere": {"name": "Ingegnere", "desc": "Porte e macchine: +25%", "fx": {"siege": 0.25, "engines": 0.15}},
}

# old six skills (0..6) -> new skills (0..300)
const OLD := {"comando": "comando", "tattica": "tattica", "commercio": "commercio", "carisma": "fascino", "forza": "una_mano", "cavalcare": "cavalcare"}

static func skills() -> Array:
	var a: Array = []
	for at in ATTR:
		a.append_array(ATTR[at])
	return a

static func attr_of(sk: String) -> String:
	for at in ATTR:
		if sk in ATTR[at]:
			return at
	return "vigore"

## make sure the hero dictionary has the new shape (old saves are converted once)
static func ensure(c: Campaign) -> void:
	var h: Dictionary = c.hero
	if h.has("attr"):
		return
	var old: Dictionary = h.get("sk", {})
	h["attr"] = {}
	for at in ATTR:
		h["attr"][at] = 2
	h["focus"] = {}
	h["sk"] = {}
	h["sx"] = {}
	for sk in skills():
		h["focus"][sk] = 0
		h["sk"][sk] = 10
		h["sx"][sk] = 0.0
	for k in old:
		if OLD.has(k):
			h["sk"][OLD[k]] = maxi(10, int(old[k]) * 40)
	h["fp"] = int(h.get("pts", 0)) + 2
	h["ap"] = 0
	h["perks"] = {}
	h["traits"] = {}
	for t in TRAITS:
		h["traits"][t] = 0
	h["roles"] = {}
	h["pts"] = 0

## fresh hero shaped by the origin chosen in the new campaign screen
static func create(c: Campaign, origin: String) -> void:
	c.hero["attr"] = null
	c.hero.erase("attr")
	c.hero["sk"] = {}
	ensure(c)
	var h: Dictionary = c.hero
	var boost := {
		"mercenario": [["vigore", "socialita"], ["una_mano", "comando", "tattica"], {"una_mano": 50, "comando": 40, "tattica": 30, "cavalcare": 30}],
		"esule": [["astuzia", "socialita"], ["tattica", "fascino", "aste"], {"tattica": 50, "fascino": 40, "aste": 40, "cavalcare": 40}],
		"mercante": [["socialita", "intelletto"], ["commercio", "amministrare", "fascino"], {"commercio": 60, "amministrare": 30, "fascino": 30}],
		"brigante": [["controllo", "astuzia"], ["arco", "furfanteria", "esplorare"], {"arco": 50, "furfanteria": 50, "esplorare": 30}],
	}
	var b: Array = boost.get(origin, boost["mercenario"])
	for at in b[0]:
		h["attr"][at] = 3
	for sk in b[1]:
		h["focus"][sk] = 1
	for sk in b[2]:
		h["sk"][sk] = int(b[2][sk])

static func sk(c: Campaign, s: String) -> int:
	return int(c.hero["sk"].get(s, 0))

static func attr(c: Campaign, a: String) -> int:
	return int(c.hero["attr"].get(a, 2))

static func focus(c: Campaign, s: String) -> int:
	return int(c.hero["focus"].get(s, 0))

## learning limit: past it a skill barely grows
static func limit(c: Campaign, s: String) -> int:
	return 25 + attr(c, attr_of(s)) * 14 + focus(c, s) * 32

static func rate(c: Campaign, s: String) -> float:
	var r := 0.5 + 0.22 * attr(c, attr_of(s)) + 0.55 * focus(c, s)
	var over := sk(c, s) - limit(c, s)
	if over > 0:
		r *= maxf(0.0, 1.0 - over / 30.0)
	return r

static func need(c: Campaign, s: String) -> float:
	return 8.0 + sk(c, s) * 0.45

## a deed that teaches: n is the raw amount of practice
static func practice(c: Campaign, s: String, n: float) -> void:
	if not c.hero["sk"].has(s) or n <= 0.0:
		return
	var h: Dictionary = c.hero
	h["sx"][s] = float(h["sx"].get(s, 0.0)) + n * rate(c, s)
	var gained := 0
	while float(h["sx"][s]) >= need(c, s) and sk(c, s) < 300:
		h["sx"][s] = float(h["sx"][s]) - need(c, s)
		h["sk"][s] = sk(c, s) + 1
		gained += 1
		for t in TIERS.size():
			if sk(c, s) == TIERS[t]:
				c._note("%s raggiunge %d: si può scegliere un talento.", [SKILL_NAME[s], TIERS[t]])
	if gained > 0:
		c.gain_xp(gained * 5)

## a level brings a focus point, every third one an attribute point
static func on_level(c: Campaign) -> void:
	var h: Dictionary = c.hero
	h["fp"] = int(h.get("fp", 0)) + 1
	if int(h["lvl"]) % 3 == 0:
		h["ap"] = int(h.get("ap", 0)) + 1

static func add_focus(c: Campaign, s: String) -> bool:
	var h: Dictionary = c.hero
	if int(h.get("fp", 0)) <= 0 or focus(c, s) >= 5:
		return false
	if focus(c, s) >= attr(c, attr_of(s)) + 1:
		return false
	h["fp"] = int(h["fp"]) - 1
	h["focus"][s] = focus(c, s) + 1
	return true

static func add_attr(c: Campaign, a: String) -> bool:
	var h: Dictionary = c.hero
	if int(h.get("ap", 0)) <= 0 or attr(c, a) >= 10:
		return false
	h["ap"] = int(h["ap"]) - 1
	h["attr"][a] = attr(c, a) + 1
	return true

static func perk_open(c: Campaign, s: String, tier: int) -> bool:
	return sk(c, s) >= TIERS[tier] and not c.hero["perks"].has("%s|%d" % [s, tier])

static func pick_perk(c: Campaign, s: String, tier: int, which: int) -> bool:
	if not perk_open(c, s, tier):
		return false
	c.hero["perks"]["%s|%d" % [s, tier]] = which
	return true

static func open_perks(c: Campaign) -> int:
	var n := 0
	for s in skills():
		for t in TIERS.size():
			if perk_open(c, s, t):
				n += 1
	return n

## sum of an effect across chosen perks and companion roles
static func fx(c: Campaign, key: String) -> float:
	var v := 0.0
	var pk: Dictionary = c.hero.get("perks", {})
	for k in pk:
		var parts: PackedStringArray = str(k).split("|")
		if parts.size() != 2 or not PERKS.has(parts[0]):
			continue
		var p: Array = PERKS[parts[0]][int(parts[1])][int(pk[k])]
		v += float(p[2].get(key, 0.0))
	var roles: Dictionary = c.hero.get("roles", {})
	for r in roles:
		if str(roles[r]) != "" and c.companions.has(roles[r]) and ROLES.has(r):
			v += float(ROLES[r]["fx"].get(key, 0.0))
	return v

## the old 0..6 scale, still used by older rules
static func old_level(c: Campaign, k: String) -> int:
	match k:
		"forza":
			return clampi(maxi(maxi(sk(c, "una_mano"), sk(c, "due_mani")), sk(c, "aste")) / 40, 0, 7)
		_:
			return clampi(sk(c, OLD.get(k, k)) / 40, 0, 7)

static func trait_val(c: Campaign, t: String) -> int:
	return int(c.hero.get("traits", {}).get(t, 0))

## deeds move traits slowly: three nudges make one step (-2..2)
static func deed(c: Campaign, t: String, d: int) -> void:
	var h: Dictionary = c.hero
	if not h.has("traits"):
		return
	var key := "_" + t
	h[key] = int(h.get(key, 0)) + d
	if absi(int(h[key])) >= 3:
		var step := signi(int(h[key]))
		h[key] = 0
		var old := trait_val(c, t)
		h["traits"][t] = clampi(old + step, -2, 2)
		if int(h["traits"][t]) != old:
			c._note("Si parla del capitano: %s %s.", [TRAIT_NAME[t], "cresce" if step > 0 else "cala"])

static func trait_label(c: Campaign, t: String) -> String:
	var v := trait_val(c, t)
	var lv: String = TRAIT_LEVELS[v + 2]
	return TRAIT_NAME[t] + (": " + lv if lv != "" else ": nella media")

## lords like captains whose traits match theirs
static func lord_liking(c: Campaign, lord_trait: String) -> int:
	match lord_trait:
		"onorevole": return trait_val(c, "onore") * 2
		"crudele": return -trait_val(c, "misericordia")
		"generoso": return trait_val(c, "generosita") * 2
		"prudente": return trait_val(c, "calcolo")
		"ambizioso": return trait_val(c, "valore")
	return 0

## what a day on the road teaches
static func daily(c: Campaign, moved: bool) -> void:
	var horse: bool = str(c.gear.get("cavallo", "")) != ""
	if moved:
		practice(c, "cavalcare" if horse else "atletica", 3.0)
		practice(c, "esplorare", 2.0)
	var men := c.men(c.me())
	practice(c, "comando", men / 40.0)
	var fiefs := c.towns.filter(func(t): return t["f"] == "player").size()
	if fiefs > 0:
		practice(c, "amministrare", fiefs * 3.0)
	if not c.workshops.is_empty():
		practice(c, "commercio", c.workshops.size() * 0.6)
