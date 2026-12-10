class_name DB
extends RefCounted
## Game data: unit types, cultures, factions. Numbers are tuned here and nowhere else.

# kind: foot | archer | cav ; mesh: which soldier model the renderer uses
# hp/atk/def/dmg/armor: per soldier. spd m/s walking (running = x1.6). charge: bonus % on impact.
# reach: melee reach (m). anti_cav: hit bonus vs cavalry. rng/ammo/reload(ticks)/mdmg: missile.
# men: the usual size of a squad (what a town or a notable offers at once, what a lord's army
# is built of). tier 1..5: how far up the tree; recruits start at 1, elites need the captain's talents.
const UNITS := {
	"recruit":   {"kind":"foot","mesh":"recruit","hp":8,"atk":2,"def":3,"dmg":3,"armor":0,"spd":2.0,"charge":5,"reach":1.4,"anti_cav":0.05,"morale":34,"cost":15,"upkeep":1,"men":10,"tier":1},
	"militia":   {"kind":"foot","mesh":"militia","hp":9,"atk":3,"def":4,"dmg":4,"armor":1,"spd":2.0,"charge":10,"reach":1.6,"anti_cav":0.10,"morale":42,"cost":30,"upkeep":1,"men":10,"tier":2},
	"archers":   {"kind":"archer","mesh":"archer","hp":8,"atk":2,"def":2,"dmg":3,"armor":1,"spd":2.2,"charge":0,"reach":1.1,"anti_cav":0.0,"morale":40,"cost":45,"upkeep":2,"men":8,"rng":130.0,"ammo":24,"reload":38,"mdmg":6,"pierce":0,"tier":2},
	"swords":    {"kind":"foot","mesh":"sword","hp":12,"atk":6,"def":6,"dmg":6,"armor":3,"spd":2.1,"charge":20,"reach":1.2,"anti_cav":0.0,"morale":58,"cost":70,"upkeep":2,"men":10,"tier":3},
	"spears":    {"kind":"foot","mesh":"spear","hp":11,"atk":4,"def":7,"dmg":5,"armor":3,"spd":2.0,"charge":10,"reach":1.8,"anti_cav":0.25,"morale":55,"cost":60,"upkeep":2,"men":12,"tier":3},
	"xbows":     {"kind":"archer","mesh":"xbow","hp":9,"atk":3,"def":3,"dmg":4,"armor":2,"spd":2.0,"charge":0,"reach":1.1,"anti_cav":0.0,"morale":46,"cost":80,"upkeep":2,"men":8,"rng":110.0,"ammo":18,"reload":60,"mdmg":9,"pierce":3,"tier":3},
	"lightcav":  {"kind":"cav","mesh":"cav","hp":14,"atk":5,"def":4,"dmg":6,"armor":2,"spd":5.5,"charge":55,"reach":1.5,"anti_cav":0.0,"morale":55,"cost":110,"upkeep":4,"men":6,"tier":3},
	"pikes":     {"kind":"foot","mesh":"pike","hp":11,"atk":4,"def":5,"dmg":6,"armor":3,"spd":1.8,"charge":5,"reach":2.6,"anti_cav":0.45,"morale":62,"cost":90,"upkeep":3,"men":14,"tier":4},
	"halberds":  {"kind":"foot","mesh":"halberd","hp":13,"atk":7,"def":5,"dmg":8,"armor":4,"spd":1.9,"charge":15,"reach":2.0,"anti_cav":0.30,"morale":64,"cost":100,"upkeep":3,"men":10,"tier":4},
	"rotellieri":{"kind":"foot","mesh":"rotella","hp":14,"atk":8,"def":8,"dmg":7,"armor":4,"spd":2.2,"charge":25,"reach":1.2,"anti_cav":0.05,"morale":68,"cost":110,"upkeep":3,"men":9,"tier":4},
	"pavesari":  {"kind":"archer","mesh":"pavise","hp":11,"atk":3,"def":6,"dmg":4,"armor":4,"spd":1.8,"charge":0,"reach":1.1,"anti_cav":0.0,"morale":60,"cost":115,"upkeep":3,"men":8,"rng":115.0,"ammo":22,"reload":56,"mdmg":10,"pierce":4,"tier":4},
	"knights":   {"kind":"cav","mesh":"knight","hp":20,"atk":8,"def":7,"dmg":9,"armor":6,"spd":4.6,"charge":90,"reach":1.6,"anti_cav":0.0,"morale":75,"cost":200,"upkeep":7,"men":5,"tier":4},
	"gendarmi":  {"kind":"cav","mesh":"gendarme","hp":24,"atk":10,"def":9,"dmg":11,"armor":8,"spd":4.4,"charge":110,"reach":1.7,"anti_cav":0.0,"morale":88,"cost":300,"upkeep":9,"men":4,"tier":5},
	"guard":     {"kind":"cav","mesh":"knight","hp":22,"atk":9,"def":8,"dmg":9,"armor":6,"spd":4.8,"charge":80,"reach":1.6,"anti_cav":0.0,"morale":85,"cost":0,"upkeep":5,"men":4,"tier":4},
	"bandits":   {"kind":"foot","mesh":"sword","hp":9,"atk":4,"def":3,"dmg":4,"armor":0,"spd":2.3,"charge":20,"reach":1.2,"anti_cav":0.0,"morale":35,"cost":0,"upkeep":0,"men":10,"tier":1},
	"brigands":  {"kind":"archer","mesh":"archer","hp":8,"atk":2,"def":2,"dmg":3,"armor":0,"spd":2.3,"charge":0,"reach":1.1,"anti_cav":0.0,"morale":30,"cost":0,"upkeep":0,"men":6,"rng":100.0,"ammo":14,"reload":45,"mdmg":5,"pierce":0,"tier":1},
}

# The captain (the player's own condottiero or an enemy lord) is a single figure with a bodyguard.
const CAPTAIN := {"kind":"cav","mesh":"captain","hp":90,"atk":11,"def":10,"dmg":12,"armor":7,"spd":5.0,"charge":60,"reach":1.8,"anti_cav":0.0,"morale":100,"cost":0,"upkeep":0,"men":1,"tier":5}

# cultures: what a realm's armies are made of (lords, garrisons, mercenaries)
const CULTURES := {
	"north": ["militia","spears","pikes","halberds","xbows","pavesari","knights"],
	"south": ["militia","swords","rotellieri","spears","archers","lightcav","knights","gendarmi"],
	"coast": ["militia","swords","xbows","pavesari","archers","lightcav","halberds"],
}
# what a town hands out to a stranger: raw recruits and militia, a few shooters; castles one
# trained squad of the realm's speciality. Everything better is made by the captain.
const RECRUITS := {
	"north": {"town": ["recruit","militia","archers"], "castle": ["spears","xbows"]},
	"south": {"town": ["recruit","militia","archers"], "castle": ["swords","lightcav"]},
	"coast": {"town": ["recruit","recruit","archers"], "castle": ["xbows","swords"]},
}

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
	return UNITS.get(t, UNITS["militia"])

static func faction_color(f: String) -> Color:
	return FACTIONS.get(f, FACTIONS["bandits"])["color"]

## Army strength estimate (for AI and the balance bar)
static func power(t: String, men: int) -> float:
	var u: Dictionary = unit(t)
	return men * (u["hp"] * 0.5 + u["atk"] + u["def"] + u["dmg"] + u["armor"] + u.get("mdmg", 0) * 0.5) * (1.6 if u["kind"] == "cav" else 1.0)

static func army_power(regs: Array) -> float:
	var p := 0.0
	for r in regs:
		p += power(r["type"], int(r["men"]))
	return p
