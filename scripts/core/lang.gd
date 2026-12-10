extends Node
## Translations. Keys are the Italian text (IT only maps the unit_ ids); EN holds English.
## L.t("Battaglia rapida") -> "Quick battle" when Settings.lang == "en".

const IT := {
	"unit_recruit": "Reclute", "unit_rotellieri": "Rotellieri", "unit_pavesari": "Pavesari", "unit_gendarmi": "Gendarmi",
	"unit_militia": "Milizia", "unit_swords": "Spadaccini", "unit_spears": "Lancieri", "unit_pikes": "Picchieri",
	"unit_halberds": "Alabardieri", "unit_archers": "Arcieri", "unit_xbows": "Balestrieri", "unit_lightcav": "Cavalleggeri",
	"unit_knights": "Cavalieri", "unit_guard": "Guardia del capitano", "unit_bandits": "Briganti", "unit_brigands": "Tiratori briganti",
	"unit_captain": "Capitano",
}

const EN := {
	"unit_recruit": "Recruits", "unit_rotellieri": "Sword-and-buckler men", "unit_pavesari": "Pavise crossbowmen", "unit_gendarmi": "Men-at-arms",
	"unit_militia": "Militia", "unit_swords": "Swordsmen", "unit_spears": "Spearmen", "unit_pikes": "Pikemen",
	"unit_halberds": "Halberdiers", "unit_archers": "Archers", "unit_xbows": "Crossbowmen", "unit_lightcav": "Light horse",
	"unit_knights": "Knights", "unit_guard": "Captain's guard", "unit_bandits": "Brigands", "unit_brigands": "Brigand shooters",
	"unit_captain": "Captain",
	"La Compagnia": "The Company", "Marca di Valdora": "March of Valdora", "Signoria di Serrata": "Lordship of Serrata",
	"Repubblica delle Lagune": "Republic of the Lagoons", "Contea dei Rovi": "County of Thorns", "Briganti": "Brigands",
	"Recluta": "Recruit", "Capitano": "Captain", "Veterano": "Veteran", "Maestro di guerra": "Master of war",
	" (nemici)": " (enemy)",
	"%d uomini  ·  %d figure in campo": "%d men  ·  %d figures on the field",
	"%s (%s) sconfigge %s": "%s (%s) defeats %s",
	"%s cade in mano a %s!": "%s falls to %s!",
	"%s offre %d fiorini al giorno per %d giorni, e %d per ogni nemico battuto.": "%s offers %d florins a day for %d days, and %d for every enemy beaten.",
	"Solo con lo stile pixel art. 1 = fini, 5 = grandi.": "Only with the pixel-art style. 1 = fine, 5 = big.",
	"Accampati": "Make camp", "Al comando del capitano": "Leading in person", "Alla battaglia!": "To battle!",
	"Arruola": "Hire", "Avanti!": "Forward!", "Battaglia": "Battle", "Battaglia rapida": "Quick battle",
	"Carica": "Charge", "Chiudi": "Close", "Compagnia": "Company",
	"Compagnie di ventura, battaglie a plotoni, regni che cambiano": "Mercenary companies, platoon battles, shifting kingdoms",
	"Completa i ranghi": "Fill the ranks", "Condotta": "Contract",
	"Condotta firmata con %s per %d giorni.": "Contract signed with %s for %d days.",
	"Condotta: %s fino al giorno %d": "Contract: %s until day %d", "Congeda": "Dismiss", "Continua": "Continue",
	"Continua la campagna": "Continue campaign", "Contorni": "Outlines", "Stile pixel art": "Pixel-art style", "Corsa": "Run", "Cronaca": "Chronicle",
	"Dimensione dei pixel": "Pixel size", "Effetti sonori": "Sound effects", "Esci": "Quit", "Esci dalla città": "Leave town",
	"Fama: %d": "Renown: %d", "Firma la condotta": "Sign the contract", "Formazione larga": "Loose formation",
	"Formazione serrata": "Tight formation", "Forze pari": "Evenly matched", "Generale: ": "General: ", "Giorno": "Day",
	"Giorno %d, ore %d": "Day %d, %d h", "Grido": "Rally", "Guarnigione": "Garrison", "Guerra tra %s e %s!": "War between %s and %s!",
	"I reparti sono di nuovo al completo.": "The platoons are at full strength again.",
	"Il capitano è caduto!": "The captain has fallen!", "Il capitano è ferito gravemente": "The captain is badly wounded",
	"Il condottiero nemico è caduto!": "The enemy commander has fallen!", "Il grido non è pronto": "The rally is not ready",
	"Il nemico": "The enemy", "Impostazioni": "Settings", "In rotta: ": "Routing: ", "Incontro!": "Encounter!",
	"La compagnia ha già dodici reparti.": "The company already has twelve platoons.",
	"La compagnia ripiega, perdendo qualche uomo.": "The company falls back, losing a few men.",
	"La compagnia è pronta. Cerca una condotta in città.": "The company is ready. Look for a contract in town.",
	"La condotta con %s è terminata.": "The contract with %s has ended.", "La tua compagnia": "Your company",
	"Larga": "Loose", "Lascia fare ai capitani": "Let the captains fight it",
	"Le porte restano chiuse: qui sei un nemico.": "The gates stay shut: you are an enemy here.",
	"Le truppe fuggono e la battaglia è persa.": "The troops flee and the battle is lost.", "Lingua": "Language",
	"Menu": "Menu", "Musica": "Music", "Nemici caduti: ": "Enemies fallen: ", "Nemici: ": "Enemies: ",
	"Nessuna condotta": "No contract", "Nessuna recluta di questo tipo.": "No recruits of that kind.",
	"Nessuno da arruolare. Torna fra qualche giorno.": "No one to hire. Come back in a few days.",
	"Non si passa di lì.": "No way through there.", "Nostre perdite: ": "Our losses: ", "Nuova campagna": "New campaign",
	"Oltre questo numero ogni figura vale più uomini. Più basso = più fluido.": "Above this, each figure stands for several men. Lower = smoother.",
	"Ombre": "Shadows", "Ordini": "Orders", "Oro insufficiente.": "Not enough gold.",
	"Paga giornaliera: %d fiorini": "Daily pay: %d florins", "Paghe arretrate: alcuni uomini disertano.": "Pay is late: some men desert.",
	"Partita salvata.": "Game saved.", "Più deboli di noi": "Weaker than us", "Più forti di noi": "Stronger than us",
	"Pochi superstiti si raccolgono attorno a te.": "A few survivors gather around you.", "Reclute": "Recruits", "Regni": "Realms",
	"Resta": "Stay", "Ripiega": "Fall back", "Riprendi": "Resume", "Ritirarsi dal campo?": "Leave the field?", "Ritirata": "Retreat",
	"Salva": "Save", "Salva e torna": "Save and back", "Salva ed esci": "Save and quit",
	"Schieramento: trascina per disegnare la linea": "Deployment: drag to draw the line", "Schierati e combatti": "Deploy and fight",
	"Sconfitta": "Defeat", "Sconfitta. Persi %d fiorini nella fuga.": "Defeat. %d florins lost in the flight.",
	"Sei già sotto condotta con %s.": "You are already under contract with %s.", "Si riorganizzano: ": "Rallying: ",
	"Soldati per schieramento": "Soldiers per side", "Tieni": "Hold", "Tiro a comando": "Fire on order", "Tiro libero": "Fire at will",
	"Tutti": "All", "Vai via": "Leave", "Vittoria": "Victory", "Vittoria! Bottino: %d fiorini.": "Victory! Plunder: %d florins.",
	"città": "towns", "in pace": "at peace", "nessuno, per ora": "none, for now", "ostile": "hostile", "uomini": "men",
	"Ripiegano": "Falling back", "Esci dal comando": "Back to command",
}

func t(k: String) -> String:
	if Settings.lang == "en":
		return EN.get(k, IT.get(k, k))
	return IT.get(k, k)

func unit_name(u: String) -> String:
	return t("unit_" + u)

func faction_name(f: String) -> String:
	return t(DB.FACTIONS.get(f, DB.FACTIONS["bandits"])["name"])
