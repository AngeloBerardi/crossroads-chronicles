class_name Capitano
extends RefCounted
## The captain's talents: what a level buys. One point at every level (two to start with), spent
## in four branches that are the four jobs of a condottiero:
##   Condotta      how many men follow you, what they cost, how they hold together
##   Addestramento how fast recruits become soldiers; the fourth and fifth grades of the tree
##   Tattica       what your blocks do on the field
##   Ventura       the money of war: loot, ransoms, contracts, the road
## Each branch has three rows; a row opens with points already spent in the branch (0, 3, 6)
## and the crown talent at 10. Ranks stack. Nothing here is decoration: every effect is read
## by the campaign or the battle (see the keys in Eroe.fx).
## Pure and static: the choices live in Campaign.hero["tal"] = {id: rank}.

const BRANCHES := ["condotta", "addestramento", "tattica", "ventura"]
const BRANCH_NAME := {"condotta": "Condotta", "addestramento": "Addestramento", "tattica": "Tattica", "ventura": "Ventura"}
const BRANCH_DESC := {
	"condotta": "Guidare uomini: quanti ti seguono, quanto costano, quanto tengono.",
	"addestramento": "Fare soldati: reclute che crescono svelte e i gradi più alti dell'albero.",
	"tattica": "Il campo: fanteria, tiratori e cavalleria fanno meglio il loro mestiere.",
	"ventura": "Il soldo della guerra: bottino, riscatti, condotte, la strada.",
}
const BRANCH_ICON := {"condotta": "banner", "addestramento": "troops", "tattica": "sword", "ventura": "coin"}
## the opening of each row: points already spent in the branch
const ROW_AT := [0, 3, 6, 10]

## id: [branch, row, name, description per rank, max rank, effects per rank]
const TAL := {
	# ---- Condotta
	"compagnia": ["condotta", 0, "Compagnia", "+5 uomini al seguito", 3, {"men": 5.0}],
	"paga": ["condotta", 0, "Paga puntuale", "Paghe più basse dell'8%", 2, {"wage": 0.08}],
	"bivacco": ["condotta", 1, "Fuochi di bivacco", "+4 morale ai reparti in battaglia", 2, {"morale": 4.0}],
	"reclutatore": ["condotta", 1, "Occhio del reclutatore", "Le reclute arrivano con 10 punti di addestramento a testa, costano il 5% in meno", 2, {"recruit_px": 10.0, "recruit": 0.05}],
	"bandiera": ["condotta", 2, "Bandiera che attira", "Il 25% in più dei prigionieri passa con voi", 1, {"turn": 0.25}],
	"guardia": ["condotta", 2, "Guardia del capitano", "+3 cavalieri nella guardia del capitano", 2, {"guard": 3.0}],
	"fama": ["condotta", 2, "Fama di condottiero", "+12 uomini al seguito e reclute meno care del 10%", 1, {"men": 12.0, "recruit": 0.1}],
	"generale": ["condotta", 3, "Capitano generale", "+25 uomini al seguito, un posto in più dai notabili", 1, {"men": 25.0, "slots": 1.0}],
	# ---- Addestramento
	"alba": ["addestramento", 0, "Esercizi all'alba", "Ogni giorno ogni uomo guadagna 1 punto di addestramento", 3, {"train": 1.0}],
	"racconti": ["addestramento", 0, "Racconti dei veterani", "Addestramento dalle battaglie +25%", 2, {"bxp": 0.25}],
	"armaioli": ["addestramento", 1, "Armaioli al seguito", "Promozioni meno care del 15%", 2, {"promo": 0.15}],
	"maestri": ["addestramento", 1, "Maestri d'armi", "Sblocca il quarto grado: picchieri, alabardieri, rotellieri, pavesari, cavalieri", 1, {"tier4": 1.0}],
	"disciplina": ["addestramento", 1, "Disciplina", "I reparti entrano in battaglia più esperti (+1)", 2, {"xp": 1.0}],
	"cavallerizza": ["addestramento", 2, "Scuola di cavalleria", "Promozioni a cavallo meno care del 30%, cariche +10%", 1, {"cavpromo": 0.3, "charge": 0.1}],
	"metodo": ["addestramento", 2, "Metodo", "Servono il 15% di punti in meno per ogni promozione", 2, {"pxneed": 0.15}],
	"lance": ["addestramento", 3, "Le lance del condottiero", "Sblocca il quinto grado: i gendarmi", 1, {"tier5": 1.0}],
	# ---- Tattica
	"terreno": ["tattica", 0, "Occhio per il terreno", "+2% a colpire per tutti", 2, {"hit": 0.02}],
	"scudi": ["tattica", 0, "Muro di scudi", "Fanteria: +1 difesa e +1 armatura", 2, {"inf_def": 1.0}],
	"mira": ["tattica", 0, "Tiro mirato", "Tiratori: +8% di danno", 2, {"ranged": 0.08}],
	"incudine": ["tattica", 1, "Martello e incudine", "Colpi ai fianchi e alle spalle +6%", 2, {"flank": 0.06}],
	"carica": ["tattica", 1, "Carica travolgente", "Cariche della cavalleria +15%", 2, {"charge": 0.15}],
	"grido": ["tattica", 2, "Grido di guerra", "Il grido torna pronto prima, +4 morale", 1, {"cry": 0.3, "morale": 4.0}],
	"imboscata": ["tattica", 2, "Imboscata", "Il nemico comincia la battaglia con 8 di morale in meno", 2, {"enemy_morale": 8.0}],
	"stratega": ["tattica", 3, "Stratega", "+4% a colpire e +6 morale a tutti", 1, {"hit": 0.04, "morale": 6.0}],
	# ---- Ventura
	"mani": ["ventura", 0, "Mani lunghe", "Bottino +10%", 3, {"loot": 0.1}],
	"affari": ["ventura", 0, "Naso per gli affari", "Prezzi migliori del 4%", 2, {"price": 0.04}],
	"foraggio": ["ventura", 1, "Foraggiatori", "Viveri il 10% in meno al giorno", 2, {"food": 0.1}],
	"marcia": ["ventura", 1, "Marcia forzata", "Compagnia più svelta del 4%", 2, {"speed": 0.04}],
	"riscatti": ["ventura", 1, "Ricettatore", "Riscatti +20%", 2, {"ransom": 0.2}],
	"condotte": ["ventura", 2, "Condotte d'oro", "Paga e premi delle condotte +15%", 2, {"contract": 0.15}],
	"rendite": ["ventura", 2, "Esattore", "Rendite dei feudi +10% e botteghe +15%", 2, {"tax": 0.1, "workshop": 0.15}],
	"signore": ["ventura", 3, "Signore della guerra", "+15% influenza, rapporti più svelti", 1, {"influence": 0.15, "rel": 1.0}],
}

static func tal(c: Campaign) -> Dictionary:
	if not c.hero.has("tal"):
		c.hero["tal"] = {}
	return c.hero["tal"]

static func rank(c: Campaign, id: String) -> int:
	return int(tal(c).get(id, 0))

static func spent(c: Campaign, branch := "") -> int:
	var n := 0
	var t := tal(c)
	for id in t:
		if TAL.has(id) and (branch == "" or TAL[id][0] == branch):
			n += int(t[id])
	return n

## points: one per level, one more to start with
static func points(c: Campaign) -> int:
	return maxi(0, int(c.hero.get("lvl", 1)) + 1 - spent(c))

static func row_open(c: Campaign, branch: String, row: int) -> bool:
	return spent(c, branch) >= ROW_AT[row]

static func can_take(c: Campaign, id: String) -> bool:
	if not TAL.has(id):
		return false
	var d: Array = TAL[id]
	return points(c) > 0 and rank(c, id) < int(d[4]) and row_open(c, d[0], int(d[1]))

static func take(c: Campaign, id: String) -> bool:
	if not can_take(c, id):
		return false
	tal(c)[id] = rank(c, id) + 1
	c._note("Il capitano impara: %s.", [TAL[id][2]])
	return true

## sum of an effect over the talents taken
static func fx(c: Campaign, key: String) -> float:
	var v := 0.0
	var t := tal(c)
	for id in t:
		if TAL.has(id):
			v += float(TAL[id][5].get(key, 0.0)) * int(t[id])
	return v

## talents of a branch by row, in order
static func rows(branch: String) -> Array:
	var out: Array = [[], [], [], []]
	for id in TAL:
		if TAL[id][0] == branch:
			out[int(TAL[id][1])].append(id)
	return out
