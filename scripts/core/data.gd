class_name DB
extends RefCounted
## Game data: unit types, abilities, cultures, factions. Numbers are tuned here and nowhere else.

# kind: foot | archer | cav | engine ; mesh: which soldier model the renderer uses
# hp/atk/def/dmg/armor: per soldier. ap: share of the armour a blow ignores.
# spd m/s walking (running = x1.6). charge: bonus % on impact. reach: melee reach (m).
# anti_cav: bonus against horsemen (long weapons standing still also stop a charge).
# vs_foot: damage bonus against men on foot. rng/ammo/reload(ticks)/mdmg/pierce: missile.
# men: the usual size of a squad. tier 1..5: how far up the tree. ab: the ability it can call.
# skirm: starts in skirmish mode (keeps its distance by itself). realm: only that realm raises it.
const UNITS := {
	"recruit":     {"kind":"foot","mesh":"recruit","hp":8,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":0,"spd":2.0,"charge":5,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":34,"cost":15,"upkeep":1,"men":10,"tier":1,"ab":"rally"},
	"militia":     {"kind":"foot","mesh":"militia","hp":10,"atk":3,"def":4,"dmg":4,"ap":0.1,"armor":1,"spd":2.0,"charge":10,"reach":1.6,"anti_cav":0.15,"vs_foot":0.0,"morale":42,"cost":30,"upkeep":1,"men":10,"cover":0.92,"tier":2,"ab":"rally"},
	"archers":     {"kind":"archer","mesh":"archer","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":40,"cost":45,"upkeep":2,"men":8,"rng":130.0,"ammo":24,"reload":38,"mdmg":6,"pierce":0,"tier":2,"ab":"volley"},
	"javelin":     {"kind":"archer","mesh":"javelin","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.5,"charge":10,"reach":1.4,"anti_cav":0.05,"vs_foot":0.0,"morale":42,"cost":40,"upkeep":1,"men":8,"rng":38.0,"ammo":8,"reload":36,"mdmg":9,"pierce":2,"tier":2,"ab":"skirmish","skirm":true},
	"swords":      {"kind":"foot","mesh":"sword","hp":12,"atk":6,"def":6,"dmg":6,"ap":0.15,"armor":3,"spd":2.1,"charge":20,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":58,"cost":70,"upkeep":2,"men":10,"cover":0.82,"tier":3,"ab":"wall"},
	"spears":      {"kind":"foot","mesh":"spear","hp":12,"atk":4,"def":7,"dmg":5,"ap":0.2,"armor":3,"spd":2.0,"charge":10,"reach":1.9,"anti_cav":0.3,"vs_foot":0.0,"morale":55,"cost":60,"upkeep":2,"men":12,"cover":0.86,"tier":3,"ab":"wall"},
	"macemen":     {"kind":"foot","mesh":"mace","hp":12,"atk":6,"def":4,"dmg":7,"ap":0.75,"armor":3,"spd":2.0,"charge":20,"reach":1.2,"anti_cav":0.1,"vs_foot":0.0,"morale":55,"cost":70,"upkeep":2,"men":10,"tier":3,"ab":"stun"},
	"marines":     {"kind":"foot","mesh":"marine","hp":12,"atk":7,"def":6,"dmg":6,"ap":0.2,"armor":2,"spd":2.5,"charge":30,"reach":1.2,"anti_cav":0.0,"vs_foot":0.1,"morale":60,"cost":75,"upkeep":2,"men":10,"cover":0.86,"tier":3,"ab":"rush"},
	"xbows":       {"kind":"archer","mesh":"xbow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":2.0,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":46,"cost":80,"upkeep":2,"men":8,"rng":115.0,"ammo":18,"reload":60,"mdmg":10,"pierce":4,"tier":3,"ab":"aim"},
	"longbow":     {"kind":"archer","mesh":"longbow","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":85,"upkeep":2,"men":8,"rng":175.0,"ammo":28,"reload":40,"mdmg":8,"pierce":2,"tier":3,"ab":"volley"},
	"handgunners": {"kind":"archer","mesh":"handgun","hp":9,"atk":3,"def":3,"dmg":4,"ap":0.1,"armor":2,"spd":1.9,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":48,"cost":95,"upkeep":3,"men":8,"rng":72.0,"ammo":14,"reload":78,"mdmg":18,"pierce":9,"tier":3,"ab":"salvo"},
	"lightcav":    {"kind":"cav","mesh":"cav","hp":15,"atk":5,"def":4,"dmg":6,"ap":0.2,"armor":2,"spd":5.5,"charge":55,"reach":1.6,"anti_cav":0.0,"vs_foot":0.0,"morale":55,"cost":110,"upkeep":4,"men":6,"tier":3,"ab":"lance"},
	"pikes":       {"kind":"foot","mesh":"pike","hp":12,"atk":5,"def":6,"dmg":6,"ap":0.35,"armor":3,"spd":1.8,"charge":5,"reach":2.9,"anti_cav":0.6,"vs_foot":0.0,"morale":64,"cost":90,"upkeep":3,"men":14,"tier":4,"ab":"brace"},
	"halberds":    {"kind":"foot","mesh":"halberd","hp":13,"atk":7,"def":5,"dmg":8,"ap":0.55,"armor":4,"spd":1.9,"charge":15,"reach":2.1,"anti_cav":0.4,"vs_foot":0.0,"morale":66,"cost":100,"upkeep":3,"men":10,"tier":4,"ab":"hook"},
	"twohanders":  {"kind":"foot","mesh":"zweihander","hp":13,"atk":8,"def":4,"dmg":10,"ap":0.4,"armor":3,"spd":2.0,"charge":25,"reach":1.9,"anti_cav":0.1,"vs_foot":0.35,"morale":68,"cost":115,"upkeep":3,"men":9,"tier":4,"ab":"whirl"},
	"rotellieri":  {"kind":"foot","mesh":"rotella","hp":14,"atk":8,"def":8,"dmg":7,"ap":0.2,"armor":4,"spd":2.2,"charge":25,"reach":1.2,"anti_cav":0.05,"vs_foot":0.15,"morale":68,"cost":110,"upkeep":3,"men":9,"cover":0.68,"tier":4,"ab":"wall"},
	"pavesari":    {"kind":"archer","mesh":"pavise","hp":11,"atk":3,"def":6,"dmg":4,"ap":0.1,"armor":4,"spd":1.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"cost":115,"upkeep":3,"men":8,"rng":120.0,"ammo":22,"reload":54,"mdmg":11,"pierce":4,"tier":4,"ab":"aim","cover":0.55},
	"mcrossbow":   {"kind":"cav","mesh":"mxbow","hp":13,"atk":4,"def":3,"dmg":5,"ap":0.1,"armor":2,"spd":5.3,"charge":10,"reach":1.4,"anti_cav":0.0,"vs_foot":0.0,"morale":52,"cost":150,"upkeep":5,"men":5,"rng":90.0,"ammo":16,"reload":58,"mdmg":10,"pierce":3,"tier":4,"ab":"skirmish","skirm":true},
	"stradiots":   {"kind":"cav","mesh":"stradiot","hp":14,"atk":6,"def":5,"dmg":7,"ap":0.2,"armor":1,"spd":6.1,"charge":45,"reach":2.0,"anti_cav":0.1,"vs_foot":0.0,"morale":58,"cost":140,"upkeep":4,"men":6,"rng":32.0,"ammo":5,"reload":30,"mdmg":9,"pierce":2,"tier":4,"ab":"skirmish","skirm":true},
	"knights":     {"kind":"cav","mesh":"knight","hp":20,"atk":8,"def":7,"dmg":9,"ap":0.35,"armor":6,"spd":4.6,"charge":90,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":75,"cost":200,"upkeep":7,"men":5,"tier":4,"ab":"lance"},
	"gendarmi":    {"kind":"cav","mesh":"gendarme","hp":24,"atk":10,"def":9,"dmg":11,"ap":0.45,"armor":8,"spd":4.4,"charge":110,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":88,"cost":300,"upkeep":9,"men":4,"tier":5,"ab":"lance"},
	# the glories of the realms: one each, raised only at home
	"silverguard": {"kind":"foot","mesh":"silverguard","hp":18,"atk":9,"def":9,"dmg":9,"ap":0.55,"armor":7,"spd":1.8,"charge":15,"reach":2.1,"anti_cav":0.45,"vs_foot":0.1,"morale":88,"cost":230,"upkeep":5,"men":8,"cover":0.8,"tier":5,"ab":"wall","realm":"valdor"},
	"brokenlances":{"kind":"foot","mesh":"brokenlance","hp":21,"atk":10,"def":9,"dmg":10,"ap":0.6,"armor":8,"spd":1.8,"charge":25,"reach":1.9,"anti_cav":0.3,"vs_foot":0.1,"morale":86,"cost":240,"upkeep":6,"men":7,"tier":5,"ab":"stun","realm":"serrata"},
	"arsenal":     {"kind":"archer","mesh":"arsenal","hp":15,"atk":7,"def":6,"dmg":7,"ap":0.3,"armor":5,"spd":2.1,"charge":15,"reach":1.3,"anti_cav":0.05,"vs_foot":0.1,"morale":80,"cost":230,"upkeep":5,"men":8,"rng":120.0,"ammo":20,"reload":46,"mdmg":13,"pierce":6,"tier":5,"ab":"aim","realm":"lagune"},
	"thorns":      {"kind":"foot","mesh":"thorns","hp":17,"atk":11,"def":6,"dmg":13,"ap":0.5,"armor":5,"spd":2.0,"charge":35,"reach":2.1,"anti_cav":0.15,"vs_foot":0.4,"morale":90,"cost":240,"upkeep":6,"men":7,"tier":5,"ab":"whirl","realm":"orsini"},
	"aurati":      {"kind":"archer","mesh":"aurato","hp":12,"atk":5,"def":5,"dmg":5,"ap":0.2,"armor":4,"spd":1.9,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":72,"cost":220,"upkeep":5,"men":8,"rng":88.0,"ammo":16,"reload":64,"mdmg":21,"pierce":11,"tier":5,"ab":"salvo","realm":"aurelia"},
	"ironpikes":   {"kind":"foot","mesh":"ironpike","hp":15,"atk":8,"def":8,"dmg":8,"ap":0.45,"armor":6,"spd":1.8,"charge":5,"reach":3.1,"anti_cav":0.75,"vs_foot":0.0,"morale":88,"cost":200,"upkeep":5,"men":10,"tier":5,"ab":"brace","realm":"ferro"},
	"brentacav":   {"kind":"cav","mesh":"brenta","hp":17,"atk":6,"def":6,"dmg":7,"ap":0.25,"armor":4,"spd":5.4,"charge":30,"reach":1.5,"anti_cav":0.0,"vs_foot":0.0,"morale":76,"cost":260,"upkeep":7,"men":5,"rng":100.0,"ammo":20,"reload":46,"mdmg":12,"pierce":5,"tier":5,"ab":"skirmish","skirm":true,"realm":"brenta"},
	"foresters":   {"kind":"archer","mesh":"forester","hp":12,"atk":6,"def":4,"dmg":6,"ap":0.2,"armor":2,"spd":2.4,"charge":15,"reach":1.3,"anti_cav":0.0,"vs_foot":0.0,"morale":76,"cost":210,"upkeep":4,"men":8,"rng":190.0,"ammo":30,"reload":32,"mdmg":11,"pierce":4,"tier":5,"ab":"volley","realm":"selva"},
	"reefmen":     {"kind":"archer","mesh":"reefman","hp":15,"atk":9,"def":7,"dmg":8,"ap":0.35,"armor":4,"spd":2.5,"charge":35,"reach":1.7,"anti_cav":0.2,"vs_foot":0.1,"morale":80,"cost":200,"upkeep":5,"men":8,"rng":42.0,"ammo":10,"reload":32,"mdmg":13,"pierce":5,"cover":0.86,"tier":5,"ab":"skirmish","skirm":false,"realm":"scogli"},
	"guard":       {"kind":"cav","mesh":"knight","hp":22,"atk":9,"def":8,"dmg":9,"ap":0.35,"armor":6,"spd":4.8,"charge":80,"reach":1.7,"anti_cav":0.0,"vs_foot":0.0,"morale":85,"cost":0,"upkeep":5,"men":4,"tier":4,"ab":"rally"},
	"bandits":     {"kind":"foot","mesh":"bandit","hp":9,"atk":4,"def":3,"dmg":4,"ap":0.1,"armor":0,"spd":2.3,"charge":20,"reach":1.3,"anti_cav":0.0,"vs_foot":0.0,"morale":35,"cost":0,"upkeep":0,"men":10,"tier":1,"ab":""},
	"brigands":    {"kind":"archer","mesh":"brigand","hp":8,"atk":2,"def":2,"dmg":3,"ap":0.0,"armor":0,"spd":2.3,"charge":0,"reach":1.1,"anti_cav":0.0,"vs_foot":0.0,"morale":30,"cost":0,"upkeep":0,"men":6,"rng":100.0,"ammo":14,"reload":45,"mdmg":5,"pierce":0,"tier":1,"ab":""},
}

# The captain (the player's own condottiero or an enemy lord) is a single figure with a bodyguard.
const CAPTAIN := {"kind":"cav","mesh":"captain","hp":90,"atk":11,"def":10,"dmg":12,"ap":0.45,"armor":7,"spd":5.0,"charge":60,"reach":1.8,"anti_cav":0.0,"vs_foot":0.0,"morale":100,"cost":0,"upkeep":0,"men":1,"tier":5,"ab":""}

# siege engines: the crew are the figures, the machine is drawn around them
const ENGINE_UNITS := {
	"ram":       {"kind":"engine","mesh":"recruit","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":1.1,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":70,"men":12,"tier":1,"ab":"","mhp":900.0},
	"tower":     {"kind":"engine","mesh":"recruit","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":70,"men":12,"tier":1,"ab":"","mhp":1400.0},
	"catapult":  {"kind":"engine","mesh":"militia","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.7,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":6,"tier":1,"ab":"","mhp":420.0,"rng":150.0,"ammo":26,"reload":110},
	"trebuchet": {"kind":"engine","mesh":"militia","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":1,"spd":0.0,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":8,"tier":1,"ab":"","mhp":520.0,"rng":215.0,"ammo":18,"reload":190},
	"ballista":  {"kind":"engine","mesh":"xbow","hp":9,"atk":2,"def":3,"dmg":3,"ap":0.0,"armor":2,"spd":0.8,"charge":0,"reach":1.2,"anti_cav":0.0,"vs_foot":0.0,"morale":60,"men":4,"tier":1,"ab":"","mhp":240.0,"rng":160.0,"ammo":30,"reload":70},
}

# abilities: called by the captain's order on a platoon; dur and cd in ticks (tenths of a second)
const ABILITIES := {
	"rally":    {"name":"Alle armi", "icon":"cry", "dur":0, "cd":450, "desc":"Il reparto si rincuora: morale e fiato."},
	"wall":     {"name":"Muro di scudi", "icon":"shield", "dur":160, "cd":300, "desc":"Lenti, ma duri davanti e coperti dai tiri."},
	"brace":    {"name":"Istrice", "icon":"spear", "dur":200, "cd":260, "desc":"Piantate le picche: chi carica si infilza."},
	"hook":     {"name":"Uncini", "icon":"axe", "dur":140, "cd":300, "desc":"Disarcionano i cavalieri e aprono le corazze."},
	"stun":     {"name":"Colpi di maglio", "icon":"hammer", "dur":130, "cd":300, "desc":"Ogni colpo stordisce chi lo riceve."},
	"whirl":    {"name":"Mulinello", "icon":"sword", "dur":110, "cd":320, "desc":"Falciano due uomini a colpo e spezzano gli scudi."},
	"rush":     {"name":"All'arrembaggio", "icon":"run", "dur":80, "cd":280, "desc":"Scatto in avanti e urto più forte."},
	"volley":   {"name":"Raffica", "icon":"bow", "dur":120, "cd":320, "desc":"Il doppio delle frecce per qualche istante."},
	"aim":      {"name":"Tiro mirato", "icon":"target", "dur":150, "cd":300, "desc":"Dardi precisi che passano le corazze."},
	"salvo":    {"name":"Salva", "icon":"fire", "dur":50, "cd":300, "desc":"Un tuono di polvere: strage e terrore."},
	"skirmish": {"name":"Scaramuccia", "icon":"retreat", "dur":0, "cd":10, "desc":"Tiene le distanze e colpisce arretrando (acceso o spento)."},
	"lance":    {"name":"Carica a lancia", "icon":"horse", "dur":90, "cd":360, "desc":"Lance basse e sproni: l'urto è devastante."},
}

# cultures: what a realm's armies are made of (lords, garrisons, mercenaries)
const CULTURES := {
	"north": ["militia","spears","pikes","halberds","twohanders","macemen","xbows","longbow","pavesari","lightcav","knights"],
	"south": ["militia","swords","rotellieri","spears","archers","handgunners","lightcav","mcrossbow","knights","gendarmi"],
	"coast": ["militia","swords","marines","javelin","xbows","pavesari","archers","stradiots","halberds","handgunners"],
}
# what a town hands out to a stranger: raw recruits and militia, a few shooters; castles one
# trained squad of the realm's speciality. Everything better is made by the captain.
const RECRUITS := {
	"north": {"town": ["recruit","militia","archers"], "castle": ["spears","xbows","macemen"]},
	"south": {"town": ["recruit","militia","javelin"], "castle": ["swords","lightcav","handgunners"]},
	"coast": {"town": ["recruit","javelin","archers"], "castle": ["marines","xbows","swords"]},
}
const UNIQUE := {"valdor": "silverguard", "serrata": "brokenlances", "lagune": "arsenal", "orsini": "thorns", "aurelia": "aurati",
	"ferro": "ironpikes", "brenta": "brentacav", "selva": "foresters", "scogli": "reefmen"}

# fictional realms: id -> name key, culture, color
const FACTIONS := {
	"player":  {"name":"La Compagnia","culture":"south","color":Color(0.16,0.30,0.80)},
	"valdor":  {"name":"Marca di Valdora","culture":"north","color":Color(0.86,0.84,0.78)},
	"serrata": {"name":"Signoria di Serrata","culture":"south","color":Color(0.70,0.18,0.16)},
	"lagune":  {"name":"Repubblica delle Lagune","culture":"coast","color":Color(0.15,0.55,0.50)},
	"orsini":  {"name":"Contea dei Rovi","culture":"north","color":Color(0.45,0.30,0.55)},
	"aurelia": {"name":"Principato d'Aurelia","culture":"south","color":Color(0.86,0.55,0.14)},
	"ferro":   {"name":"Lega di Monteferro","culture":"north","color":Color(0.24,0.28,0.32)},
	"brenta":  {"name":"Ducato di Brentavalle","culture":"south","color":Color(0.55,0.62,0.2)},
	"selva":   {"name":"Contea di Selvascura","culture":"north","color":Color(0.2,0.42,0.24)},
	"scogli":  {"name":"Repubblica di Scogliera","culture":"coast","color":Color(0.2,0.36,0.62)},
	"bandits": {"name":"Briganti","culture":"south","color":Color(0.30,0.28,0.24)},
}

const REALMS := ["valdor", "serrata", "lagune", "orsini", "aurelia", "ferro", "brenta", "selva", "scogli"]
const KINGS := {"valdor": "Marchese Aldobrando", "serrata": "Signore Galeazzo", "lagune": "Doge Ottaviano", "orsini": "Conte Ruggero", "aurelia": "Principessa Matilde", "ferro": "Capitano generale Ezzelino", "brenta": "Duca Lamberto", "selva": "Contessa Ermellina", "scogli": "Gonfaloniere Baldassarre"}
const CASTLE_NAMES := ["Rocca di Sasso", "Castel Merlo", "Torre del Lupo", "Rocca Alta", "Castel Vento", "Forte Spina", "Rocca Grigia", "Castel Fosco", "Torre Bruna", "Rocca d'Aquila", "Castel Lago", "Forte Gelso", "Rocca Spaccata", "Castel Corvo", "Torre Salda", "Rocca Verde", "Castel Ferrato", "Forte del Passo", "Rocca Ombrosa", "Castel Gufo", "Torre Cieca", "Forte Sant'Elmo", "Rocca Rupe", "Castel Brina", "Torre dei Venti", "Rocca Serena", "Castel Pietra", "Forte Lupo"]
const TOWN_NAMES := ["Altamura","Borgoforte","Castelrosso","Dorvilla","Fontegrigia","Lucerna","Montalto","Pietrasanta","Rocca Nera","San Velio","Torrechiara","Valfonda","Vicolungo","Corvara","Ponte d'Oro","Acquaviva","Bellaria","Campomoro","Fiumalbo","Grancia","Lago Scuro","Monterosso","Orvalle","Pescara Vecchia","Roccaforte","Serravalle","Terralba","Vallombrosa","Zara Antica","Belmonte","Aquafredda","Borgo Lauro","Casalvento","Dogana","Faleria","Gualdo","Isola Bella","Lavagnola","Marradi Alta","Nocera Bassa","Ostiglia","Pontremoli Nuova","Querceto","Ripalta","Sassoferro","Tolentana","Urbisaglia","Vallerano","Bracciano Alta","Castiglione","Fano Vecchia","Gemona","Lerici","Mirandola","Novalesa","Ortona","Portolungo","Santa Fiora","Trevignano","Varzi"]
const LORD_NAMES := ["Ser Ugo","Donna Bice","Ser Lapo","Messer Guido","Ser Manno","Donna Ghita","Ser Nanni","Messer Taddeo","Ser Bindo","Donna Tessa","Ser Corso","Messer Folco","Donna Lapa","Ser Neri","Messer Arrigo","Donna Cia","Ser Vanni","Messer Ranieri","Ser Gherardo","Donna Agnese","Ser Tano","Messer Ubaldo","Ser Bonifazio","Donna Nella"]

static func unit(t: String) -> Dictionary:
	if t == "captain":
		return CAPTAIN
	if ENGINE_UNITS.has(t):
		return ENGINE_UNITS[t]
	return UNITS.get(t, UNITS["militia"])

## the company flies the colour its captain chose
static var player_color := Color(0.16, 0.30, 0.80)

static func faction_color(f: String) -> Color:
	if f == "player":
		return player_color
	return FACTIONS.get(f, FACTIONS["bandits"])["color"]

## Army strength estimate (for AI and the balance bar), calibrated on the battle engine
static func power(t: String, men: int) -> float:
	var u: Dictionary = unit(t)
	var melee := float(u["hp"]) * 0.6 + float(u["atk"]) + float(u["def"]) + float(u["dmg"]) * (1.0 + float(u.get("ap", 0.0)) * 0.5) + float(u["armor"]) * 1.2
	var shot := 0.0
	if u.has("rng") and u["kind"] != "engine":
		shot = (float(u["mdmg"]) + float(u.get("pierce", 0)) * 0.5) * clampf(float(u["rng"]) / 110.0, 0.5, 1.5) * clampf(50.0 / float(u["reload"]), 0.6, 1.5) * 0.9
	return men * (melee + shot) * (1.5 if u["kind"] == "cav" else 1.0)

static func army_power(regs: Array) -> float:
	var p := 0.0
	for r in regs:
		p += power(r["type"], int(r["men"]))
	return p
