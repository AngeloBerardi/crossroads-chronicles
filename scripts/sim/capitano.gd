class_name Capitano
extends RefCounted
## The captain's one tree: everything he learns is a talent. One point at every level (two to
## start with) and one more every five levels, spent in six branches:
##   Armi      his own steel, the footmen and the shooters
##   Comando   how many follow, what they cost, how fast they become soldiers
##   Sella     riding, charges, the captain's guard
##   Strada    marching, food, carts, healing
##   Mercato   prices, loot, ransoms, contracts, forge and shops
##   Corona    court, fiefs, peace, sieges
## Six rows per branch; a row opens with points already spent in that branch. Talents of the same
## fork shut each other out, and the last row holds two supreme talents of which one is taken.
## Every effect is read by the campaign or the battle through Eroe.fx and Eroe.sk.
## Pure and static: the choices live in Campaign.hero["tal"] = {id: rank}.

const BRANCHES := ["armi", "comando", "sella", "strada", "mercato", "corona"]
const BRANCH_NAME := {"armi": "Armi", "comando": "Comando", "sella": "Sella", "strada": "Strada", "mercato": "Mercato", "corona": "Corona"}
const BRANCH_DESC := {
	"armi": "Il ferro: il tuo braccio, i fanti e i tiratori.",
	"comando": "Guidare uomini: quanti ti seguono, quanto costano, quanto presto diventano soldati.",
	"sella": "A cavallo: le cariche, la guardia del capitano, il fianco del nemico.",
	"strada": "In marcia: passo, viveri, carri e feriti.",
	"mercato": "Il denaro: prezzi, bottino, riscatti, condotte, fucina e botteghe.",
	"corona": "Il potere: corte, feudi, tregue e assedi.",
}
const BRANCH_ICON := {"armi": "sword", "comando": "banner", "sella": "horse", "strada": "compass", "mercato": "coin", "corona": "crown"}
## the opening of each row: points already spent in the branch
const ROW_AT := [0, 3, 6, 10, 15, 20]

## what each effect says: [text, how much a unit of the effect shows as]
const FX_TEXT := {
	"men": ["Uomini al seguito +%d", 1], "wage": ["Paghe -%d%%", 100], "morale": ["Morale in battaglia +%d", 1],
	"recruit_px": ["Addestramento delle reclute +%d", 1], "recruit": ["Costo delle reclute -%d%%", 100],
	"turn": ["Prigionieri che passano con voi +%d%%", 100], "guard": ["Guardia del capitano +%d", 1],
	"slots": ["Reclute dai notabili +%d", 1], "train": ["Addestramento al giorno +%d", 1],
	"bxp": ["Esperienza dalle battaglie +%d%%", 100], "promo": ["Costo delle promozioni -%d%%", 100],
	"tier4": ["Apre il quarto grado delle truppe", 1], "tier5": ["Apre il quinto grado: i gendarmi", 1],
	"xp": ["Esperienza dei reparti +%d", 1], "cavpromo": ["Promozioni a cavallo -%d%%", 100],
	"charge": ["Cariche +%d%%", 100], "pxneed": ["Punti per promuovere -%d%%", 100], "hit": ["Colpi a segno +%d%%", 100],
	"inf_def": ["Difesa della fanteria +%d", 1], "ranged": ["Danno dei tiratori +%d%%", 100],
	"flank": ["Colpi ai fianchi +%d%%", 100], "cry": ["Grido di guerra più pronto del %d%%", 100],
	"enemy_morale": ["Morale del nemico -%d", 1], "loot": ["Bottino +%d%%", 100], "price": ["Prezzi migliori del %d%%", 100],
	"food": ["Viveri consumati -%d%%", 100], "speed": ["Marcia +%d%%", 100], "ransom": ["Riscatti +%d%%", 100],
	"contract": ["Paga delle condotte +%d%%", 100], "tax": ["Rendite dei feudi +%d%%", 100],
	"workshop": ["Rendite delle botteghe +%d%%", 100], "influence": ["Influenza +%d%%", 100], "rel": ["Persuasione +%d%%", 3],
	"heal": ["Caduti che si salvano +%d%%", 100], "siege": ["Danno alle porte +%d%%", 100],
	"engines": ["Macchine d'assedio +%d%%", 100], "climb": ["Scalata delle mura +%d%%", 100],
	"cargo": ["Carico dei carri +%d", 1], "peace": ["Tributi di pace -%d%%", 100], "party": ["Reparti in campo +%d", 1],
	"prisoners": ["Prigionieri catturati +%d%%", 100], "forge": ["Costo della fucina -%d%%", 100],
	"build": ["Cantieri più rapidi +%d%%", 100], "loyal": ["Lealtà dei feudi +%d", 10],
	"cap_hp": ["Salute del capitano +%d", 1], "cap_dmg": ["Danno del capitano +%d", 1], "cap_spd": ["Capitano più svelto", 1],
	"cap_rng": ["Gittata del capitano +%d", 1], "cap_reload": ["Ricarica del capitano -%d", -1], "cap_mdmg": ["Tiro del capitano +%d", 1],
	"una_mano": ["Spada e scudo +%d", 1], "due_mani": ["Armi a due mani +%d", 1], "aste": ["Armi in asta +%d", 1],
	"arco": ["Arco +%d", 1], "balestra": ["Balestra +%d", 1], "lancio": ["Lancio +%d", 1], "cavalcare": ["Equitazione +%d", 1],
	"atletica": ["Fiato e gambe +%d", 1], "forgiare": ["Fucina +%d", 1], "esplorare": ["Esplorazione +%d", 1],
	"tattica": ["Arte tattica +%d", 1], "furfanteria": ["Furfanteria +%d", 1], "fascino": ["Fascino +%d", 1],
	"comando": ["Arte del comando +%d", 1], "commercio": ["Commercio +%d", 1], "amministrare": ["Amministrazione +%d", 1],
	"medicina": ["Medicina +%d", 1], "ingegneria": ["Ingegneria +%d", 1],
}

## id: [branch, row, name, max rank, effects per rank, fork]
const TAL := {
	# ---- Armi
	"terreno": ["armi", 0, "Occhio per il terreno", 2, {"hit": 0.02}, ""],
	"lama": ["armi", 0, "Scherma di spada", 2, {"una_mano": 30}, ""],
	"picca": ["armi", 0, "Maestro d'asta", 2, {"aste": 30}, ""],
	"arciere": ["armi", 0, "Braccio d'arciere", 2, {"arco": 30, "balestra": 15}, ""],
	"scudi": ["armi", 1, "Muro di scudi", 2, {"inf_def": 1}, ""],
	"mira": ["armi", 1, "Tiro mirato", 2, {"ranged": 0.08}, ""],
	"spadone": ["armi", 1, "A due mani", 2, {"due_mani": 35}, ""],
	"giavellotti": ["armi", 1, "Giavellotti", 1, {"lancio": 50, "cap_mdmg": 2}, ""],
	"fiato": ["armi", 1, "Fiato lungo", 2, {"atletica": 30, "cap_hp": 10}, ""],
	"incudine": ["armi", 2, "Martello e incudine", 2, {"flank": 0.06}, ""],
	"lettura": ["armi", 2, "Lettura del campo", 2, {"tattica": 40}, ""],
	"fabbro": ["armi", 2, "Mano di fabbro", 2, {"forgiare": 40, "forge": 0.08}, ""],
	"duellante": ["armi", 2, "Duellante", 2, {"cap_dmg": 3}, "stile"],
	"baluardo": ["armi", 2, "Baluardo", 2, {"cap_hp": 30}, "stile"],
	"imboscata": ["armi", 3, "Imboscata", 2, {"enemy_morale": 8}, ""],
	"balestriere": ["armi", 3, "Balestra pronta", 2, {"cap_reload": -6, "balestra": 25}, ""],
	"falco": ["armi", 3, "Occhio di falco", 2, {"cap_rng": 3, "cap_mdmg": 1}, ""],
	"grido": ["armi", 3, "Grido di guerra", 1, {"cry": 0.3, "morale": 4}, ""],
	"scorza": ["armi", 4, "Scorza dura", 2, {"cap_hp": 20, "atletica": 20}, ""],
	"mastro": ["armi", 4, "Mastro armaiolo", 1, {"forgiare": 90, "forge": 0.2}, ""],
	"fanti": ["armi", 4, "Fanti di ferro", 2, {"inf_def": 1, "morale": 2}, "scuola"],
	"frecce": ["armi", 4, "Selve di frecce", 2, {"ranged": 0.1, "cap_mdmg": 1}, "scuola"],
	"campione": ["armi", 5, "Campione imbattuto", 1, {"cap_dmg": 6, "cap_hp": 60}, "armi"],
	"stratega": ["armi", 5, "Stratega", 1, {"hit": 0.04, "morale": 6, "tattica": 60}, "armi"],
	# ---- Comando
	"compagnia": ["comando", 0, "Compagnia", 3, {"men": 5}, ""],
	"paga": ["comando", 0, "Paga puntuale", 2, {"wage": 0.08}, ""],
	"alba": ["comando", 0, "Esercizi all'alba", 3, {"train": 1}, ""],
	"racconti": ["comando", 0, "Racconti dei veterani", 2, {"bxp": 0.25}, ""],
	"bivacco": ["comando", 1, "Fuochi di bivacco", 2, {"morale": 4}, ""],
	"reclutatore": ["comando", 1, "Occhio del reclutatore", 2, {"recruit_px": 10, "recruit": 0.05}, ""],
	"armaioli": ["comando", 1, "Armaioli al seguito", 2, {"promo": 0.15}, ""],
	"maestri": ["comando", 1, "Maestri d'armi", 1, {"tier4": 1}, ""],
	"voce": ["comando", 1, "Voce ferma", 2, {"comando": 40}, ""],
	"disciplina": ["comando", 2, "Disciplina", 2, {"xp": 1}, ""],
	"metodo": ["comando", 2, "Metodo", 2, {"pxneed": 0.15}, ""],
	"bandiera": ["comando", 2, "Bandiera che attira", 1, {"turn": 0.25}, ""],
	"severo": ["comando", 2, "Pugno di ferro", 2, {"wage": 0.05, "train": 1}, "modo"],
	"amato": ["comando", 2, "Capitano amato", 2, {"morale": 4, "turn": 0.08}, "modo"],
	"fama": ["comando", 3, "Fama di condottiero", 1, {"men": 12, "recruit": 0.1}, ""],
	"ranghi": ["comando", 3, "Ranghi serrati", 2, {"party": 1}, ""],
	"luogotenenti": ["comando", 3, "Luogotenenti", 2, {"comando": 30, "men": 4}, ""],
	"ronde": ["comando", 3, "Ronde di notte", 1, {"morale": 3, "enemy_morale": 4}, ""],
	"lance": ["comando", 4, "Le lance del condottiero", 1, {"tier5": 1}, ""],
	"colonna": ["comando", 4, "Grande colonna", 2, {"men": 8}, ""],
	"leva": ["comando", 4, "Leva di massa", 1, {"slots": 1, "recruit": 0.15}, "schiera"],
	"scelti": ["comando", 4, "Pochi e scelti", 1, {"xp": 2, "morale": 6}, "schiera"],
	"generale": ["comando", 5, "Capitano generale", 1, {"men": 25, "slots": 1}, "gloria"],
	"leggenda": ["comando", 5, "Compagnia leggendaria", 1, {"morale": 10, "xp": 1, "turn": 0.2}, "gloria"],
	# ---- Sella
	"sella": ["sella", 0, "Buon cavaliere", 2, {"cavalcare": 35}, ""],
	"carica": ["sella", 0, "Carica travolgente", 2, {"charge": 0.15}, ""],
	"guardia": ["sella", 0, "Guardia del capitano", 2, {"guard": 3}, ""],
	"staffe": ["sella", 0, "Staffe corte", 2, {"cap_spd": 0.25}, ""],
	"cavallerizza": ["sella", 1, "Scuola di cavalleria", 1, {"cavpromo": 0.3, "charge": 0.1}, ""],
	"scorta": ["sella", 1, "Scorta fidata", 2, {"guard": 2, "cap_hp": 10}, ""],
	"resta": ["sella", 1, "Lancia in resta", 2, {"aste": 25, "charge": 0.05}, ""],
	"battipista": ["sella", 1, "Battipista", 2, {"speed": 0.02, "esplorare": 25}, ""],
	"ala": ["sella", 2, "Colpo d'ala", 2, {"flank": 0.05}, ""],
	"maniscalco": ["sella", 2, "Maniscalco", 2, {"speed": 0.03}, ""],
	"insella": ["sella", 2, "Tiro in sella", 2, {"arco": 25, "cap_reload": -4}, ""],
	"corazzieri": ["sella", 2, "Corazzieri", 2, {"charge": 0.1, "cap_hp": 15}, "monta"],
	"cavalleggeri": ["sella", 2, "Cavalleggeri", 2, {"cap_spd": 0.4, "speed": 0.03}, "monta"],
	"inseguimento": ["sella", 3, "Inseguimento", 2, {"prisoners": 0.08, "loot": 0.05}, ""],
	"allevatore": ["sella", 3, "Allevatore", 1, {"cavpromo": 0.2, "cavalcare": 40}, ""],
	"zoccoli": ["sella", 3, "Terrore degli zoccoli", 2, {"enemy_morale": 5}, ""],
	"stendardo": ["sella", 3, "Stendardo in testa", 1, {"morale": 5, "cry": 0.15}, ""],
	"centauro": ["sella", 4, "Centauro", 2, {"cavalcare": 40, "cap_spd": 0.2}, ""],
	"riserva": ["sella", 4, "Riserva a cavallo", 2, {"party": 1, "guard": 1}, ""],
	"cuneo": ["sella", 4, "Cuneo", 1, {"charge": 0.25}, "urto"],
	"volteggio": ["sella", 4, "Volteggio", 1, {"flank": 0.1, "cap_spd": 0.4}, "urto"],
	"valanga": ["sella", 5, "Valanga d'acciaio", 1, {"charge": 0.3, "enemy_morale": 8}, "cima"],
	"vento": ["sella", 5, "Cavalieri del vento", 1, {"speed": 0.08, "flank": 0.08, "cap_spd": 0.3}, "cima"],
	# ---- Strada
	"foraggio": ["strada", 0, "Foraggiatori", 2, {"food": 0.1}, ""],
	"marcia": ["strada", 0, "Marcia forzata", 2, {"speed": 0.04}, ""],
	"tracce": ["strada", 0, "Leggere le tracce", 2, {"esplorare": 40}, ""],
	"salmerie": ["strada", 0, "Salmerie ordinate", 2, {"cargo": 10}, ""],
	"vedette": ["strada", 1, "Vedette", 2, {"esplorare": 45}, ""],
	"bende": ["strada", 1, "Impacchi e bende", 2, {"medicina": 50}, ""],
	"gambe": ["strada", 1, "Gambe di marcia", 2, {"atletica": 40}, ""],
	"muli": ["strada", 1, "Muli robusti", 2, {"cargo": 15}, ""],
	"provviste": ["strada", 1, "Provviste secche", 2, {"food": 0.05}, ""],
	"guide": ["strada", 2, "Guide del posto", 2, {"esplorare": 40, "speed": 0.02}, ""],
	"feriti": ["strada", 2, "Carro dei feriti", 2, {"heal": 0.06}, ""],
	"notturne": ["strada", 2, "Marce notturne", 1, {"speed": 0.04, "enemy_morale": 4}, ""],
	"cacciatori": ["strada", 2, "Cacciatori", 2, {"food": 0.06, "arco": 15}, "campo"],
	"fortificato": ["strada", 2, "Campo fortificato", 2, {"morale": 4, "heal": 0.04}, "campo"],
	"scorciatoie": ["strada", 3, "Scorciatoie", 2, {"speed": 0.04}, ""],
	"speziale": ["strada", 3, "Speziale", 2, {"heal": 0.05, "medicina": 40}, ""],
	"carovaniere": ["strada", 3, "Carovaniere", 2, {"cargo": 20, "commercio": 15}, ""],
	"nascondigli": ["strada", 3, "Mille nascondigli", 1, {"furfanteria": 40, "atletica": 30}, ""],
	"cartografo": ["strada", 4, "Cartografo", 1, {"esplorare": 90, "speed": 0.03}, ""],
	"temprati": ["strada", 4, "Uomini temprati", 2, {"food": 0.04, "morale": 3}, ""],
	"fulmine": ["strada", 4, "Compagnia fulmine", 1, {"speed": 0.1}, "passo"],
	"terra": ["strada", 4, "Vivere della terra", 1, {"food": 0.15, "cargo": 20}, "passo"],
	"vie": ["strada", 5, "Signore delle strade", 1, {"speed": 0.1, "food": 0.08, "cargo": 30}, "meta"],
	"nessuno": ["strada", 5, "Nessuno resta indietro", 1, {"heal": 0.15, "morale": 6}, "meta"],
	# ---- Mercato
	"mani": ["mercato", 0, "Mani lunghe", 3, {"loot": 0.1}, ""],
	"affari": ["mercato", 0, "Naso per gli affari", 2, {"price": 0.04}, ""],
	"mestiere": ["mercato", 0, "Mestiere di bottega", 2, {"commercio": 40}, ""],
	"sciolta": ["mercato", 0, "Lingua sciolta", 2, {"fascino": 20, "commercio": 15}, ""],
	"riscatti": ["mercato", 1, "Ricettatore", 2, {"ransom": 0.2}, ""],
	"stive": ["mercato", 1, "Carri capienti", 2, {"cargo": 20}, ""],
	"svelta": ["mercato", 1, "Mano svelta", 2, {"furfanteria": 45}, ""],
	"ceppi": ["mercato", 1, "Ceppi e catene", 2, {"prisoners": 0.1}, ""],
	"condotte": ["mercato", 1, "Condotte d'oro", 2, {"contract": 0.15}, ""],
	"botteghe": ["mercato", 2, "Maestro di botteghe", 2, {"workshop": 0.15}, ""],
	"bilance": ["mercato", 2, "Bilance truccate", 1, {"price": 0.05, "furfanteria": 20}, ""],
	"ferro": ["mercato", 2, "Ferro a buon prezzo", 2, {"forge": 0.1, "forgiare": 20}, ""],
	"parola": ["mercato", 2, "Parola di mercante", 2, {"price": 0.04, "rel": 1}, "nome"],
	"contrabbando": ["mercato", 2, "Contrabbandiere", 2, {"loot": 0.1, "furfanteria": 40}, "nome"],
	"cambio": ["mercato", 3, "Banco e cambio", 2, {"commercio": 40, "price": 0.02}, ""],
	"spoglio": ["mercato", 3, "Spoglio del campo", 2, {"loot": 0.1}, ""],
	"mediatore": ["mercato", 3, "Mediatore di pace", 2, {"peace": 0.1}, ""],
	"celle": ["mercato", 3, "Ingaggi dalle celle", 1, {"turn": 0.2}, ""],
	"gilde": ["mercato", 4, "Amico delle gilde", 2, {"workshop": 0.15, "commercio": 30}, ""],
	"tesoro": ["mercato", 4, "Carri del tesoro", 1, {"cargo": 40, "loot": 0.1}, ""],
	"sangue": ["mercato", 4, "Prezzo del sangue", 1, {"contract": 0.3}, "oro"],
	"flagello": ["mercato", 4, "Flagello dei mercanti", 1, {"loot": 0.3, "ransom": 0.3}, "oro"],
	"principe": ["mercato", 5, "Principe mercante", 1, {"price": 0.1, "workshop": 0.3, "commercio": 80}, "fortuna"],
	"reventura": ["mercato", 5, "Re di ventura", 1, {"contract": 0.3, "loot": 0.2, "wage": 0.15}, "fortuna"],
	# ---- Corona
	"maniere": ["corona", 0, "Buone maniere", 2, {"fascino": 40}, ""],
	"registri": ["corona", 0, "Registri in ordine", 2, {"amministrare": 45}, ""],
	"genio": ["corona", 0, "Occhio d'ingegnere", 2, {"ingegneria": 45}, ""],
	"doni": ["corona", 0, "Doni ai notabili", 1, {"rel": 1, "slots": 1}, ""],
	"rendite": ["corona", 1, "Esattore", 2, {"tax": 0.1, "workshop": 0.15}, ""],
	"capomastri": ["corona", 1, "Capomastri", 2, {"build": 0.1}, ""],
	"giustizia": ["corona", 1, "Giustizia equa", 2, {"loyal": 1}, ""],
	"arieti": ["corona", 1, "Arieti e scale", 2, {"siege": 0.12, "climb": 0.1}, ""],
	"araldo": ["corona", 1, "Araldo", 2, {"influence": 0.08}, ""],
	"macchine": ["corona", 2, "Maestro delle macchine", 2, {"engines": 0.1}, ""],
	"corte": ["corona", 2, "Vita di corte", 2, {"fascino": 30, "rel": 1}, ""],
	"tregua": ["corona", 2, "Arte della tregua", 2, {"peace": 0.15}, ""],
	"giusto": ["corona", 2, "Signore giusto", 2, {"loyal": 1, "tax": 0.03}, "governo"],
	"pesante": ["corona", 2, "Mano pesante", 2, {"tax": 0.12}, "governo"],
	"vassalli": ["corona", 3, "Squadre dei vassalli", 2, {"party": 1, "influence": 0.05}, ""],
	"scalatori": ["corona", 3, "Scalatori", 2, {"climb": 0.2}, ""],
	"erario": ["corona", 3, "Erario", 2, {"tax": 0.08, "amministrare": 30}, ""],
	"oratore": ["corona", 3, "Oratore", 2, {"fascino": 40, "influence": 0.08}, ""],
	"fiorenti": ["corona", 4, "Città fiorenti", 2, {"build": 0.1, "loyal": 1}, ""],
	"espugnatore": ["corona", 4, "Espugnatore", 1, {"siege": 0.3, "engines": 0.1, "ingegneria": 60}, ""],
	"diplomazia": ["corona", 4, "Diplomazia", 1, {"peace": 0.2, "rel": 2}, "scettro"],
	"regale": ["corona", 4, "Pugno regale", 1, {"influence": 0.2, "enemy_morale": 5}, "scettro"],
	"signore": ["corona", 5, "Signore della guerra", 1, {"influence": 0.2, "party": 2, "siege": 0.2}, "trono"],
	"sovrano": ["corona", 5, "Corona di fatto", 1, {"tax": 0.15, "loyal": 2, "influence": 0.2}, "trono"],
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

## one per level, one more to start with, one every five levels, plus what an heir brings
static func points(c: Campaign) -> int:
	var lvl := int(c.hero.get("lvl", 1))
	return maxi(0, lvl + 1 + lvl / 5 + int(c.hero.get("bonus", 0)) - spent(c))

static func row_open(c: Campaign, branch: String, row: int) -> bool:
	return spent(c, branch) >= ROW_AT[row]

## the talent of the same fork already taken, which shuts this one out ("" if none)
static func rival(c: Campaign, id: String) -> String:
	var d: Array = TAL[id]
	if str(d[5]) == "":
		return ""
	for other in tal(c):
		if other != id and TAL.has(other) and TAL[other][0] == d[0] and TAL[other][5] == d[5] and int(tal(c)[other]) > 0:
			return other
	return ""

static func can_take(c: Campaign, id: String) -> bool:
	if not TAL.has(id):
		return false
	var d: Array = TAL[id]
	return points(c) > 0 and rank(c, id) < int(d[3]) and row_open(c, d[0], int(d[1])) and rival(c, id) == ""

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
			v += float(TAL[id][4].get(key, 0.0)) * int(t[id])
	return v

## what one rank gives, as [text, number] pairs; the view translates and fills them
static func lines(id: String) -> Array:
	var out: Array = []
	var f: Dictionary = TAL[id][4]
	for key in f:
		var t: Array = FX_TEXT[key]
		out.append([t[0], int(round(float(f[key]) * float(t[1])))])
	return out

## talents of a branch by row, in order
static func rows(branch: String) -> Array:
	var out: Array = [[], [], [], [], [], []]
	for id in TAL:
		if TAL[id][0] == branch:
			out[int(TAL[id][1])].append(id)
	return out
