class_name Capitano
extends RefCounted
## The captain's talents: the only thing a level buys, and the only thing that makes him better.
## One point at every level, one more every fifth, spent in six branches:
##   Armi     the captain himself: blows, armour, the duel, the forge
##   Comando  how many men follow you, how they train and how they fight
##   Sella    horses: the captain's and the company's
##   Strada   the march, the stores, the wounded, the sea
##   Mercato  the money of war: prices, loot, ransoms, shops, contracts
##   Corona   lords, fiefs, sieges, the council
## Each branch is a tree of nine steps: three talents a step and one crown talent at the end.
## A step opens with points already spent in the branch; at some steps two talents exclude each
## other (a fork). Nothing here is decoration: every effect is read by the campaign or by the
## battle (through Eroe.fx, the one place where engines read them).
## Pure and static: the choices live in Campaign.hero["tal"] = {id: 1}.

const BRANCHES := ["armi", "comando", "sella", "strada", "mercato", "corona"]
const BRANCH_NAME := {"armi": "Armi", "comando": "Comando", "sella": "Sella", "strada": "Strada", "mercato": "Mercato", "corona": "Corona"}
const BRANCH_DESC := {
	"armi": "Il capitano in persona: colpi, corazza, duelli e fucina.",
	"comando": "Gli uomini: quanti ti seguono, come si addestrano, come combattono.",
	"sella": "I cavalli: quello del capitano e quelli della compagnia.",
	"strada": "La marcia, i viveri, i feriti e il mare.",
	"mercato": "Il soldo della guerra: prezzi, bottino, riscatti, botteghe, condotte.",
	"corona": "Signori, feudi, assedi e consiglio.",
}
const BRANCH_ICON := {"armi": "sword", "comando": "banner", "sella": "horse", "strada": "map", "mercato": "coin", "corona": "crown"}
## points already spent in the branch that open each step
const ROW_AT := [0, 1, 3, 5, 7, 9, 12, 15, 18]

## how each effect is told: [sentence, what the value is multiplied by to fill it]
const FX_TEXT := {
	"men": ["+%d uomini al seguito", 1.0], "wage": ["Paghe più basse del %d%%", 100.0], "morale": ["+%d morale ai reparti", 1.0],
	"recruit": ["Reclute meno care del %d%%", 100.0], "recruit_px": ["Le reclute arrivano con %d punti di addestramento", 1.0],
	"turn": ["+%d%% di prigionieri che passano con voi", 100.0], "guard": ["+%d cavalieri nella guardia del capitano", 1.0],
	"slots": ["+%d posti dai notabili", 1.0], "train": ["+%d addestramento al giorno a testa", 1.0], "bxp": ["Addestramento dalle battaglie +%d%%", 100.0],
	"promo": ["Promozioni meno care del %d%%", 100.0], "tier4": ["Apre il quarto grado delle truppe", 0.0], "tier5": ["Apre il quinto grado delle truppe", 0.0],
	"xp": ["Reparti più esperti in battaglia (+%d)", 1.0], "cavpromo": ["Promozioni a cavallo meno care del %d%%", 100.0],
	"pxneed": ["%d%% di punti in meno per ogni promozione", 100.0], "charge": ["Cariche della cavalleria +%d%%", 100.0],
	"hit": ["+%d%% a colpire per tutti", 100.0], "inf_def": ["Fanteria: +%d difesa e armatura", 1.0], "cav_def": ["Cavalleria: +%d difesa e armatura", 1.0],
	"cav_speed": ["Cavalleria più veloce del %d%% in battaglia", 100.0], "cav_xp": ["Cavalleria più esperta (+%d)", 1.0],
	"ranged": ["Tiratori: +%d%% di danno", 100.0], "flank": ["Colpi ai fianchi e alle spalle +%d%%", 100.0],
	"cry": ["Il grido torna pronto il %d%% prima", 100.0], "enemy_morale": ["Il nemico comincia con %d di morale in meno", 1.0],
	"party": ["+%d reparti al seguito", 1.0], "cap_hp": ["Capitano: +%d vita", 1.0], "cap_atk": ["Capitano: +%d attacco", 1.0],
	"cap_def": ["Capitano: +%d difesa", 1.0], "cap_dmg": ["Capitano: +%d danno", 1.0], "cap_armor": ["Capitano: +%d armatura", 1.0],
	"cap_spd": ["Capitano più veloce in battaglia", 0.0], "cap_charge": ["Capitano: carica +%d", 1.0], "cap_rng": ["Capitano: gittata +%d", 1.0],
	"cap_mdmg": ["Capitano: +%d danno da tiro", 1.0], "cap_reload": ["Capitano: ricarica più svelta", 0.0], "duel": ["Nei duelli +%d%% di bravura", 100.0],
	"wound": ["Ferite guarite il %d%% prima", 100.0], "forge": ["La fucina costa il %d%% in meno", 100.0], "forge_tier": ["Si forgiano armi di rango più alto", 0.0],
	"siege": ["Porte e mura cedono il %d%% prima", 100.0], "engines": ["Macchine d'assedio +%d%%", 100.0], "climb": ["Scalate delle mura +%d%%", 100.0],
	"renown": ["+%d%% di fama dalle imprese", 100.0], "loot": ["Bottino +%d%%", 100.0], "speed": ["Compagnia più svelta del %d%%", 100.0],
	"ride": ["A cavallo la compagnia è più svelta del %d%%", 100.0], "sight": ["Si vede il %d%% più lontano", 100.0],
	"rough": ["Monti e boschi rallentano il %d%% in meno", 100.0], "food": ["Viveri il %d%% in meno", 100.0], "heal": ["Il %d%% dei caduti si salva", 100.0],
	"cargo": ["+%d posti per le merci", 1.0], "sea_speed": ["In mare si va il %d%% più svelti", 100.0], "sea_food": ["In mare viveri il %d%% in meno", 100.0],
	"storm": ["Tempeste e pirati più rari del %d%%", 100.0], "pirate": ["Negli arrembaggi +%d di morale", 1.0], "fare": ["Navi e passaggi meno cari del %d%%", 100.0],
	"scout": ["%d%% di cogliere il nemico di sorpresa", 100.0], "escape": ["Fuga dalla prigionia +%d%%", 100.0], "capture": ["Rischio di cattura ridotto del %d%%", 100.0],
	"price": ["Prezzi migliori del %d%%", 100.0], "gossip": ["Più notizie sui prezzi (+%d%%)", 100.0], "ransom": ["Riscatti +%d%%", 100.0],
	"contract": ["Paga e premi delle condotte +%d%%", 100.0], "guild": ["La stima delle gilde cresce il %d%% in più", 100.0], "workshop": ["Botteghe +%d%%", 100.0],
	"caravan": ["+%d posti sulle vostre carovane", 1.0], "holdings": ["Miniere, saline e mulini +%d%%", 100.0],
	"prisoners": ["+%d%% di prigionieri dopo la vittoria", 100.0], "bank": ["Il banco vi tratta meglio del %d%%", 100.0], "duty": ["Dazi più bassi del %d%%", 100.0],
	"rout": ["Dopo una sconfitta si salva il %d%% dell'oro che andava perso", 100.0], "tax": ["Rendite dei feudi +%d%%", 100.0],
	"charm": ["Persuadere è più facile (+%d%%)", 100.0], "rel": ["I rapporti con i signori crescono più svelti", 0.0],
	"build": ["Costruzioni più rapide e meno care (%d%%)", 100.0], "loyal": ["Lealtà delle vostre città +%d", 10.0],
	"garrison": ["+%d uomini al giorno nelle guarnigioni", 1.0], "peace": ["Le paci costano il %d%% in meno", 100.0], "influence": ["Influenza +%d%%", 100.0],
}

## id: [branch, step, name, effects, fork ("" or the name of a choice between two)]
const TAL := {
	# ---- armi
	"polso": ["armi", 0, "Polso fermo", {"cap_atk": 1.0}, ""],
	"fiato": ["armi", 0, "Fiato lungo", {"cap_hp": 25.0}, ""],
	"cuoio": ["armi", 0, "Cuoio e ferro", {"cap_armor": 1.0}, ""],
	"stoccata": ["armi", 1, "Stoccata", {"cap_dmg": 2.0}, ""],
	"guardia_alta": ["armi", 1, "Guardia alta", {"cap_def": 2.0}, ""],
	"arciere": ["armi", 1, "Occhio d'arciere", {"cap_rng": 15.0, "cap_mdmg": 2.0}, ""],
	"scudo_braccio": ["armi", 2, "Scudo al braccio", {"cap_def": 3.0, "cap_armor": 1.0}, "armi_a"],
	"due_pugni": ["armi", 2, "Colpo a due mani", {"cap_dmg": 5.0}, "armi_a"],
	"forgia": ["armi", 2, "Mani da fabbro", {"forge": 0.15}, ""],
	"duellante": ["armi", 3, "Duellante", {"duel": 0.15}, ""],
	"cicatrici": ["armi", 3, "Cicatrici", {"wound": 0.25}, ""],
	"incocco": ["armi", 3, "Incocco svelto", {"cap_reload": -8.0}, ""],
	"prima_fila": ["armi", 4, "In prima fila", {"cap_hp": 40.0, "morale": 3.0}, "armi_b"],
	"tiro_maestro": ["armi", 4, "Tiro da maestro", {"cap_mdmg": 5.0, "cap_rng": 20.0}, "armi_b"],
	"guardia_scelta": ["armi", 4, "Guardia scelta", {"guard": 3.0}, ""],
	"maestro_arme": ["armi", 5, "Maestro d'arme", {"cap_atk": 3.0, "duel": 0.1}, ""],
	"segreti_fuoco": ["armi", 5, "Segreti del fuoco", {"forge": 0.2, "forge_tier": 1.0}, ""],
	"tempra": ["armi", 5, "Tempra", {"cap_hp": 35.0, "wound": 0.25}, ""],
	"furia": ["armi", 6, "Furia", {"cap_dmg": 6.0, "cap_atk": 2.0}, "armi_c"],
	"bastione": ["armi", 6, "Bastione", {"cap_armor": 3.0, "cap_def": 3.0}, "armi_c"],
	"sfondatore": ["armi", 6, "Sfondatore", {"siege": 0.2}, ""],
	"cento_campi": ["armi", 7, "Cento campi", {"cap_hp": 50.0, "cap_atk": 2.0}, ""],
	"esempio": ["armi", 7, "L'esempio", {"morale": 5.0, "xp": 1.0}, ""],
	"trofei": ["armi", 7, "Trofei", {"loot": 0.1, "renown": 0.15}, ""],
	"lama_crocevia": ["armi", 8, "La lama del Crocevia", {"cap_hp": 80.0, "cap_dmg": 6.0, "cap_atk": 4.0, "duel": 0.2, "enemy_morale": 6.0}, ""],
	# ---- comando
	"compagnia": ["comando", 0, "Compagnia", {"men": 6.0}, ""],
	"alba": ["comando", 0, "Esercizi all'alba", {"train": 1.0}, ""],
	"terreno": ["comando", 0, "Occhio per il terreno", {"hit": 0.02}, ""],
	"paga": ["comando", 1, "Paga puntuale", {"wage": 0.08}, ""],
	"scudi": ["comando", 1, "Muro serrato", {"inf_def": 1.0}, ""],
	"mira": ["comando", 1, "Tiro a salve", {"ranged": 0.08}, ""],
	"massa": ["comando", 2, "Fanterie di massa", {"men": 14.0}, "comando_a"],
	"scelti": ["comando", 2, "Pochi e scelti", {"xp": 1.0, "wage": 0.05}, "comando_a"],
	"maestri": ["comando", 2, "Maestri d'armi", {"tier4": 1.0}, ""],
	"racconti": ["comando", 3, "Racconti dei veterani", {"bxp": 0.25}, ""],
	"incudine": ["comando", 3, "Martello e incudine", {"flank": 0.08}, ""],
	"bivacco": ["comando", 3, "Fuochi di bivacco", {"morale": 5.0}, ""],
	"assalto": ["comando", 4, "Dottrina d'assalto", {"charge": 0.1, "hit": 0.02}, "comando_b"],
	"difesa": ["comando", 4, "Dottrina di difesa", {"inf_def": 2.0, "morale": 3.0}, "comando_b"],
	"metodo": ["comando", 4, "Metodo", {"pxneed": 0.15, "promo": 0.1}, ""],
	"grido": ["comando", 5, "Grido di guerra", {"cry": 0.3, "morale": 3.0}, ""],
	"reclutatore": ["comando", 5, "Occhio del reclutatore", {"recruit_px": 12.0, "recruit": 0.08}, ""],
	"luogotenenti": ["comando", 5, "Luogotenenti", {"party": 2.0, "men": 6.0}, ""],
	"imboscata": ["comando", 6, "Imboscata", {"enemy_morale": 10.0}, "comando_c"],
	"ordine_ferro": ["comando", 6, "Ordine di ferro", {"morale": 8.0}, "comando_c"],
	"lance": ["comando", 6, "Le lance del condottiero", {"tier5": 1.0}, ""],
	"quadri": ["comando", 7, "Quadri veterani", {"train": 2.0, "xp": 1.0}, ""],
	"carriaggio": ["comando", 7, "Maestro del carriaggio", {"men": 10.0, "food": 0.05}, ""],
	"stratega": ["comando", 7, "Stratega", {"hit": 0.04, "flank": 0.04}, ""],
	"generale": ["comando", 8, "Capitano generale", {"men": 30.0, "morale": 10.0, "hit": 0.04, "party": 2.0}, ""],
	# ---- sella
	"assetto": ["sella", 0, "Assetto", {"ride": 0.04}, ""],
	"sperone": ["sella", 0, "Sperone", {"cap_charge": 15.0}, ""],
	"striglia": ["sella", 0, "Striglia e biada", {"cavpromo": 0.1}, ""],
	"cavalleggeri": ["sella", 1, "Scuola dei cavalli", {"charge": 0.08}, ""],
	"passo_lungo": ["sella", 1, "Passo lungo", {"speed": 0.03}, ""],
	"finimenti": ["sella", 1, "Finimenti saldi", {"capture": 0.2}, ""],
	"lancia_resta": ["sella", 2, "Lancia in resta", {"cap_charge": 25.0, "cap_dmg": 2.0}, "sella_a"],
	"tiro_sella": ["sella", 2, "Tiro dalla sella", {"cap_mdmg": 3.0, "cap_reload": -5.0}, "sella_a"],
	"scorta": ["sella", 2, "Scorta a cavallo", {"guard": 2.0}, ""],
	"mandria": ["sella", 3, "Mandria al seguito", {"cavpromo": 0.2}, ""],
	"galoppo": ["sella", 3, "Galoppo", {"cap_spd": 0.6}, ""],
	"avanscoperta": ["sella", 3, "Avanscoperta", {"scout": 0.1, "sight": 0.15}, ""],
	"bardature": ["sella", 4, "Cavalli bardati", {"cav_def": 2.0}, "sella_b"],
	"corse": ["sella", 4, "Corse leggere", {"cav_speed": 0.1, "flank": 0.04}, "sella_b"],
	"travolgente": ["sella", 4, "Carica travolgente", {"charge": 0.15}, ""],
	"sella_nobile": ["sella", 5, "Sella nobile", {"cap_hp": 30.0, "cap_charge": 15.0}, ""],
	"caccia_fianchi": ["sella", 5, "Caccia ai fianchi", {"flank": 0.08}, ""],
	"staffette": ["sella", 5, "Staffette", {"speed": 0.04, "gossip": 0.15}, ""],
	"cuneo": ["sella", 6, "Cuneo", {"charge": 0.2}, "sella_c"],
	"finta_fuga": ["sella", 6, "Finta fuga", {"cav_def": 1.0, "enemy_morale": 5.0}, "sella_c"],
	"veterani_sella": ["sella", 6, "Veterani in sella", {"cav_xp": 1.0}, ""],
	"destrieri": ["sella", 7, "Destrieri da guerra", {"cap_hp": 40.0, "cap_spd": 0.5}, ""],
	"giostra": ["sella", 7, "Giostra", {"renown": 0.2, "charge": 0.08}, ""],
	"colonne": ["sella", 7, "Colonne montate", {"ride": 0.06}, ""],
	"centauro": ["sella", 8, "Il centauro", {"charge": 0.25, "cap_charge": 40.0, "speed": 0.05, "cav_def": 2.0}, ""],
	# ---- strada
	"gambe": ["strada", 0, "Buone gambe", {"speed": 0.03}, ""],
	"foraggio": ["strada", 0, "Foraggiatori", {"food": 0.1}, ""],
	"occhi": ["strada", 0, "Occhi aperti", {"sight": 0.2}, ""],
	"sentieri": ["strada", 1, "Sentieri", {"rough": 0.25}, ""],
	"bende": ["strada", 1, "Ferri e bende", {"heal": 0.08}, ""],
	"bisacce": ["strada", 1, "Bisacce", {"cargo": 15.0}, ""],
	"marcia_forzata": ["strada", 2, "Marcia forzata", {"speed": 0.07}, "strada_a"],
	"marcia_ordinata": ["strada", 2, "Marcia ordinata", {"morale": 4.0, "wage": 0.04}, "strada_a"],
	"piede_marino": ["strada", 2, "Piede marino", {"sea_speed": 0.15}, ""],
	"agguati": ["strada", 3, "Agguati", {"scout": 0.2}, ""],
	"gallette": ["strada", 3, "Gallette di bordo", {"sea_food": 0.3}, ""],
	"convalescenza": ["strada", 3, "Convalescenza", {"wound": 0.3}, ""],
	"pionieri": ["strada", 4, "Pionieri", {"rough": 0.35, "siege": 0.1}, "strada_b"],
	"passatori": ["strada", 4, "Passatori", {"escape": 0.2, "capture": 0.2}, "strada_b"],
	"stelle": ["strada", 4, "Leggere le stelle", {"sea_speed": 0.15, "storm": 0.25}, ""],
	"ospedale": ["strada", 5, "Ospedale da campo", {"heal": 0.12}, ""],
	"caccia_pesca": ["strada", 5, "Caccia e pesca", {"food": 0.15}, ""],
	"nostromo": ["strada", 5, "Nostromo", {"storm": 0.25, "pirate": 8.0}, ""],
	"vele_corsa": ["strada", 6, "Vele da corsa", {"sea_speed": 0.2, "pirate": 10.0}, "strada_c"],
	"armatore": ["strada", 6, "Armatore", {"fare": 0.3, "cargo": 30.0}, "strada_c"],
	"guide": ["strada", 6, "Guide del luogo", {"rough": 0.2, "sight": 0.2}, ""],
	"mille_leghe": ["strada", 7, "Mille leghe", {"speed": 0.04, "food": 0.08}, ""],
	"amici_porto": ["strada", 7, "Amici nei porti", {"fare": 0.2, "rel": 1.0}, ""],
	"sopravvivenza": ["strada", 7, "Pellaccia dura", {"heal": 0.05, "wound": 0.2, "capture": 0.2}, ""],
	"giro_mondo": ["strada", 8, "Il giro del mondo", {"speed": 0.08, "sea_speed": 0.25, "food": 0.15, "storm": 0.3, "sight": 0.3}, ""],
	# ---- mercato
	"affari": ["mercato", 0, "Naso per gli affari", {"price": 0.03}, ""],
	"mani": ["mercato", 0, "Mani lunghe", {"loot": 0.1}, ""],
	"voci": ["mercato", 0, "Voci di piazza", {"gossip": 0.2}, ""],
	"muli_buoni": ["mercato", 1, "Muli buoni", {"cargo": 20.0}, ""],
	"ricettatore": ["mercato", 1, "Ricettatore", {"ransom": 0.15}, ""],
	"condotte_oro": ["mercato", 1, "Condotte d'oro", {"contract": 0.1}, ""],
	"grossista": ["mercato", 2, "Grossista", {"price": 0.05}, "mercato_a"],
	"spogliare": ["mercato", 2, "Spogliare il campo", {"loot": 0.2}, "mercato_a"],
	"gilda": ["mercato", 2, "Uomo di gilda", {"guild": 0.5}, ""],
	"botteghe": ["mercato", 3, "Mastro di bottega", {"workshop": 0.2}, ""],
	"capocarovana": ["mercato", 3, "Capocarovana", {"caravan": 20.0}, ""],
	"fiducia": ["mercato", 3, "Banco di fiducia", {"wage": 0.06}, ""],
	"monopolio": ["mercato", 4, "Monopolio", {"workshop": 0.25, "holdings": 0.25}, "mercato_b"],
	"libero": ["mercato", 4, "Libero mercante", {"price": 0.04, "gossip": 0.2}, "mercato_b"],
	"schiavi_no": ["mercato", 4, "Taglie e riscatti", {"prisoners": 0.15, "ransom": 0.15}, ""],
	"miniere": ["mercato", 5, "Maestro di miniere", {"holdings": 0.3}, ""],
	"interessi": ["mercato", 5, "Interessi", {"bank": 0.3}, ""],
	"dogane": ["mercato", 5, "Amici in dogana", {"duty": 0.5}, ""],
	"prestatore": ["mercato", 6, "Prestatore", {"bank": 0.4, "contract": 0.1}, "mercato_c"],
	"fondachi": ["mercato", 6, "Fondachi", {"cargo": 40.0, "price": 0.02}, "mercato_c"],
	"forziere": ["mercato", 6, "Forziere nascosto", {"rout": 0.5}, ""],
	"empori": ["mercato", 7, "Rete di empori", {"workshop": 0.2, "holdings": 0.2}, ""],
	"tributi": ["mercato", 7, "Tributi", {"tax": 0.1}, ""],
	"soldo_alto": ["mercato", 7, "Il soldo più alto", {"contract": 0.2}, ""],
	"principe_mercanti": ["mercato", 8, "Principe dei mercanti", {"price": 0.06, "workshop": 0.3, "holdings": 0.3, "ransom": 0.25, "cargo": 50.0}, ""],
	# ---- corona
	"parola": ["corona", 0, "Parola data", {"charm": 0.06}, ""],
	"esattore": ["corona", 0, "Esattore", {"tax": 0.08}, ""],
	"genieri": ["corona", 0, "Genieri", {"siege": 0.15}, ""],
	"corte": ["corona", 1, "Maniere di corte", {"rel": 1.0}, ""],
	"capomastro": ["corona", 1, "Capomastro", {"build": 0.15}, ""],
	"bandiera": ["corona", 1, "Bandiera che attira", {"turn": 0.2}, ""],
	"clemente": ["corona", 2, "Mano clemente", {"loyal": 1.0}, "corona_a"],
	"pugno": ["corona", 2, "Pugno di ferro", {"tax": 0.12, "garrison": 2.0}, "corona_a"],
	"ambasciatore": ["corona", 2, "Ambasciatore", {"peace": 0.2}, ""],
	"consiglio": ["corona", 3, "Voce in consiglio", {"influence": 0.15}, ""],
	"notabili": ["corona", 3, "Amico dei notabili", {"slots": 1.0}, ""],
	"macchine": ["corona", 3, "Mastro delle macchine", {"engines": 0.2}, ""],
	"popolo": ["corona", 4, "Signore del popolo", {"loyal": 1.0, "recruit": 0.1}, "corona_b"],
	"nobilta": ["corona", 4, "Signore dei nobili", {"charm": 0.08, "influence": 0.15}, "corona_b"],
	"scale": ["corona", 4, "Scale e rampini", {"climb": 0.25}, ""],
	"tesoriere": ["corona", 5, "Tesoriere", {"tax": 0.1, "build": 0.1}, ""],
	"oratore": ["corona", 5, "Oratore", {"charm": 0.1}, ""],
	"presidi": ["corona", 5, "Presidi", {"garrison": 3.0}, ""],
	"conquistatore": ["corona", 6, "Conquistatore", {"siege": 0.25, "engines": 0.15}, "corona_c"],
	"pacificatore": ["corona", 6, "Pacificatore", {"peace": 0.3, "rel": 1.0}, "corona_c"],
	"nome_signore": ["corona", 6, "Nome da signore", {"renown": 0.2, "men": 8.0}, ""],
	"mecenate": ["corona", 7, "Mecenate", {"influence": 0.2, "renown": 0.1}, ""],
	"legislatore": ["corona", 7, "Legislatore", {"loyal": 1.0, "tax": 0.08}, ""],
	"castellano": ["corona", 7, "Castellano", {"garrison": 3.0, "build": 0.15}, ""],
	"sovrano": ["corona", 8, "Il sovrano", {"influence": 0.3, "tax": 0.15, "charm": 0.1, "rel": 1.0, "men": 15.0, "loyal": 1.0}, ""],
}

static func tal(c: Campaign) -> Dictionary:
	if not c.hero.has("tal"):
		c.hero["tal"] = {}
	return c.hero["tal"]

static func rank(c: Campaign, id: String) -> int:
	return 1 if int(tal(c).get(id, 0)) > 0 else 0

static func spent(c: Campaign, branch := "") -> int:
	var n := 0
	var t := tal(c)
	for id in t:
		if TAL.has(id) and int(t[id]) > 0 and (branch == "" or TAL[id][0] == branch):
			n += 1
	return n

## all the points a captain has ever had: one a level (and one to start), one more every fifth
## level, plus the ones his past gave him
static func earned(c: Campaign) -> int:
	var lvl := int(c.hero.get("lvl", 1))
	return lvl + 1 + lvl / 5 + int(c.hero.get("free", 0))

static func points(c: Campaign) -> int:
	return maxi(0, earned(c) - spent(c))

static func row_open(c: Campaign, branch: String, row: int) -> bool:
	return spent(c, branch) >= ROW_AT[row]

## the talent already taken that shuts this one out ("" if none)
static func rival(c: Campaign, id: String) -> String:
	var fork: String = TAL[id][4]
	if fork == "":
		return ""
	for other in tal(c):
		if other != id and TAL.has(other) and TAL[other][4] == fork and int(tal(c)[other]) > 0:
			return other
	return ""

static func can_take(c: Campaign, id: String) -> bool:
	if not TAL.has(id):
		return false
	var d: Array = TAL[id]
	return points(c) > 0 and rank(c, id) == 0 and rival(c, id) == "" and row_open(c, d[0], int(d[1]))

static func take(c: Campaign, id: String) -> bool:
	if not can_take(c, id):
		return false
	tal(c)[id] = 1
	c._note("Il capitano impara: %s.", [TAL[id][2]])
	return true

## sum of an effect over the talents taken
static func fx(c: Campaign, key: String) -> float:
	var v := 0.0
	var t := tal(c)
	for id in t:
		if TAL.has(id) and int(t[id]) > 0:
			v += float(TAL[id][3].get(key, 0.0))
	return v

## talents of a branch step by step, in order
static func rows(branch: String) -> Array:
	var out: Array = []
	for k in ROW_AT.size():
		out.append([])
	for id in TAL:
		if TAL[id][0] == branch:
			out[int(TAL[id][1])].append(id)
	return out

## what a talent does, as [sentence, value or null] pieces for the view to translate and fill
static func describe(id: String) -> Array:
	var out: Array = []
	var d: Dictionary = TAL[id][3]
	for k in d:
		var t: Array = FX_TEXT[k]
		if float(t[1]) == 0.0:
			out.append([t[0], null])
		else:
			out.append([t[0], int(round(float(d[k]) * float(t[1])))])
	return out
