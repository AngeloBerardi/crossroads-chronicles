extends Node
## Translations. Keys are the Italian text (IT only maps the unit_ ids); EN holds English.
## L.t("Battaglia rapida") -> "Quick battle" when Settings.lang == "en".

const IT := {
	"ramo_condotta": "Condotta",
	# the troops of the far cultures
	"unit_bor_levy": "Leva del Nord",
	"unit_bor_axes": "Asce lunghe",
	"unit_bor_hunters": "Cacciatori delle nevi",
	"unit_bor_shields": "Scudi tondi",
	"unit_bor_skiers": "Sciatori",
	"unit_bor_hearth": "Guardie del focolare",
	"unit_bor_riders": "Cavalieri del ghiaccio",
	"unit_jarlguard": "Guardia dei Jarl",
	"unit_bearskins": "Pelli d'orso",
	"unit_greywolves": "Lupi grigi",
	"unit_ste_herder": "Mandriani",
	"unit_ste_fieldarch": "Arcieri di campo",
	"unit_ste_lightlance": "Lancieri leggeri",
	"unit_ste_horsearch": "Arcieri a cavallo",
	"unit_ste_steppebow": "Arcieri della steppa",
	"unit_ste_cataphract": "Lancieri corazzati",
	"unit_ste_falcons": "Falchi del Khan",
	"unit_hordeguard": "Guardia dell'orda",
	"unit_khaneagles": "Aquile del Khanato",
	"unit_mon_levy": "Montanari",
	"unit_mon_pikes": "Picche dei passi",
	"unit_mon_xbow": "Balestrieri di quota",
	"unit_mon_close": "Picche serrate",
	"unit_mon_axes": "Asce di valico",
	"unit_mon_heavyxbow": "Balestre pesanti",
	"unit_mon_riders": "Cavalieri dei passi",
	"unit_ironsquare": "Quadrato di ferro",
	"unit_des_levy": "Leva delle oasi",
	"unit_des_dunes": "Lancieri delle dune",
	"unit_des_slings": "Frombolieri",
	"unit_des_sabres": "Sciabole del deserto",
	"unit_des_camels": "Cammellieri",
	"unit_des_fire": "Lanciatori di fuoco",
	"unit_des_veiled": "Cavalieri velati",
	"unit_sapphirelances": "Lance di zaffiro",
	"unit_sultanbows": "Arcieri del sultano",
	"unit_sav_levy": "Giovani guerrieri",
	"unit_sav_jav": "Giavellottisti",
	"unit_sav_runners": "Corridori",
	"unit_sav_shields": "Grandi scudi",
	"unit_sav_archers": "Arcieri della savana",
	"unit_sav_lions": "Lance del leone",
	"unit_sav_elephants": "Elefanti da guerra",
	"unit_livingtowers": "Torri viventi",
	"unit_hidewall": "Muro di cuoio",
	"unit_for_levy": "Battitori",
	"unit_for_blow": "Cerbottanieri",
	"unit_for_bamboo": "Lame di bambù",
	"unit_for_ambush": "Imboscatori",
	"unit_for_vault": "Arcieri della volta",
	"unit_for_panther": "Guerrieri della pantera",
	"unit_for_buffalo": "Cavalcatori di bufali",
	"unit_templeguard": "Guardiani del tempio",
	"unit_poisonmasters": "Maestri del veleno",
	"unit_iso_levy": "Pescatori in armi",
	"unit_iso_marines": "Fanti di marina",
	"unit_iso_harpoon": "Arpionieri",
	"unit_iso_boarders": "Arrembatori",
	"unit_iso_bowmen": "Arcieri di bordo",
	"unit_iso_corsairs": "Corsari",
	"unit_iso_guns": "Archibugieri di mare",
	"unit_admiralguard": "Guardia dell'ammiraglio",
	"unit_pearldivers": "Nuotatori delle perle",
	"unit_hoplites": "Opliti dei Faraglioni",
	"unit_recruit": "Reclute", "unit_rotellieri": "Rotellieri", "unit_pavesari": "Pavesari", "unit_gendarmi": "Gendarmi",
	"unit_militia": "Milizia", "unit_swords": "Spadaccini", "unit_spears": "Lancieri", "unit_pikes": "Picchieri",
	"unit_halberds": "Alabardieri", "unit_archers": "Arcieri", "unit_xbows": "Balestrieri", "unit_lightcav": "Cavalleggeri",
	"unit_knights": "Cavalieri", "unit_guard": "Guardia del capitano", "unit_bandits": "Briganti", "unit_brigands": "Tiratori briganti",
	"unit_captain": "Capitano",
	"unit_javelin": "Giavellottieri", "unit_macemen": "Mazzieri", "unit_marines": "Fanti di mare", "unit_longbow": "Arco lungo",
	"unit_handgunners": "Schioppettieri", "unit_twohanders": "Spadoni", "unit_mcrossbow": "Balestrieri a cavallo", "unit_stradiots": "Stradiotti",
	"unit_silverguard": "Guardia d'argento", "unit_brokenlances": "Lance spezzate", "unit_arsenal": "Arsenalotti", "unit_thorns": "Mannaie dei Rovi",
	"unit_aurati": "Schioppi d'oro", "unit_ironpikes": "Picche di ferro", "unit_brentacav": "Cavalcanti del Brenta", "unit_foresters": "Cacciatori di Selva",
	"unit_reefmen": "Fiocinatori",
	"unit_ram": "Ariete", "unit_tower": "Torre d'assedio", "unit_catapult": "Catapulta", "unit_trebuchet": "Trabucco", "unit_ballista": "Balista",
}

const EN := {
	"unit_recruit": "Recruits", "unit_rotellieri": "Sword-and-buckler men", "unit_pavesari": "Pavise crossbowmen", "unit_gendarmi": "Men-at-arms",
	"unit_militia": "Militia", "unit_swords": "Swordsmen", "unit_spears": "Spearmen", "unit_pikes": "Pikemen",
	"unit_halberds": "Halberdiers", "unit_archers": "Archers", "unit_xbows": "Crossbowmen", "unit_lightcav": "Light horse",
	"unit_knights": "Knights", "unit_guard": "Captain's guard", "unit_bandits": "Brigands", "unit_brigands": "Brigand shooters",
	"unit_captain": "Captain",
	"unit_javelin": "Javelineers", "unit_macemen": "Macemen", "unit_marines": "Sea soldiers", "unit_longbow": "Longbowmen",
	"unit_handgunners": "Handgunners", "unit_twohanders": "Greatswords", "unit_mcrossbow": "Mounted crossbows", "unit_stradiots": "Stradiots",
	"unit_silverguard": "Silver Guard", "unit_brokenlances": "Broken Lances", "unit_arsenal": "Arsenal crossbows", "unit_thorns": "Thorn Cleavers",
	"unit_aurati": "Golden Guns", "unit_ironpikes": "Iron Pikes", "unit_brentacav": "Brenta Riders", "unit_foresters": "Wildwood Hunters",
	"unit_reefmen": "Harpooners",
	"unit_ram": "Ram", "unit_tower": "Siege tower", "unit_catapult": "Catapult", "unit_trebuchet": "Trebuchet", "unit_ballista": "Ballista",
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
	# menus, book pages, troop tree, talents, clan
	"Clan di %s  ·  rango %d": "Clan of %s  ·  rank %d",
	"Fama: %d / %d": "Renown: %d / %d",
	"Influenza: %d": "Influence: %d",
	"Famiglia e capitani": "Family and captains",
	"%s (livello %d)": "%s (level %d)",
	"Coniuge": "Spouse",
	"Figlia": "Daughter",
	"Figlio": "Son",
	"anni": "years",
	"Confermi?": "Sure?",
	"Cedi il comando": "Hand over command",
	"Nessun coniuge: ci si sposa corteggiando alle feste e nei castelli.": "No spouse yet: court someone at a feast or in a castle.",
	"Compagni e specialisti": "Companions and specialists",
	"Nessun compagno. Si trovano nelle locande e nelle taverne.": "No companions yet. Look for them in inns and taverns.",
	"Feudi e presidi": "Fiefs and strongholds",
	"Nessun feudo. Si conquistano con l'assedio, o si ricevono servendo un regno.": "No fiefs. Take one by siege, or earn it serving a realm.",
	"Squadre e carovane in marcia": "Bands and caravans on the march",
	"Nessuna in marcia. I compagni guidano squadre; le carovane si fondano al mercato.": "None on the march. Companions lead bands; caravans are founded at the market.",
	"Bilancio del giorno": "Today's ledger",
	"Gestisci le squadre": "Manage the bands",
	"Senza ruolo": "No post",
	"Rendita +%d al giorno  ·  guarnigione %d / %d  ·  lealtà %d": "Income +%d a day  ·  garrison %d / %d  ·  loyalty %d",
	"%d uomini di scorta  ·  gira le città amiche": "%d escorts  ·  tours the friendly towns",
	"Squadra di %s": "Band of %s",
	"%d uomini  ·  a caccia di briganti": "%d men  ·  hunting brigands",
	"Bilancio netto": "Net balance",
	"%+d fiorini al giorno": "%+d florins a day",
	"Toccate un feudo per mandarci la compagnia.": "Tap a fief to send the company there.",
	"Squadre in giro: %d di %d": "Bands abroad: %d of %d",
	"Una squadra parte con il reparto più numeroso e dà la caccia ai briganti, restando vicina a voi.": "A band leaves with your largest unit and hunts brigands, staying close to you.",
	"Affida una squadra": "Send out a band",
	"Richiama le squadre": "Call the bands back",
	"Serve un compagno: si trovano nelle locande e nelle taverne.": "You need a companion: look in inns and taverns.",
	"La condotta": "The contract",
	"Compagnia libera, senza padroni.": "A free company, with no masters.",
	"Siete vassallo di %s.": "You are a vassal of %s.",
	"regno vostro": "your own realm",
	"Mercenari al soldo di %s fino al giorno %d.": "Mercenaries in the pay of %s until day %d.",
	"Soldo: %d fiorini al giorno": "Pay: %d florins a day",
	"Firmate una condotta in città per servire un regno da mercenari, giurate fedeltà parlando con un signore, o conquistate un castello per fondare un regno vostro.": "Sign a contract in a town to serve a realm for pay, swear fealty when speaking with a lord, or take a castle to found a realm of your own.",
	"Il rango": "Rank",
	"Rango %d  ·  fama %d / %d": "Rank %d  ·  renown %d / %d",
	"Il rango del clan porta più reparti al seguito, più squadre guidate dai compagni e il rispetto dei signori. Si sale con la fama: battaglie, tornei, incarichi.": "A higher clan rank brings more units, more bands led by companions and the respect of lords. It rises with renown: battles, tournaments, tasks.",
	"Rango 1: condotte da mercenario. Rango 2: giurare fedeltà a un regno. Rango 3: fondare un regno vostro. Ogni rango: una bottega e un reparto in più.": "Rank 1: mercenary contracts. Rank 2: swear fealty to a realm. Rank 3: found your own realm. Each rank: one more workshop and one more unit.",
	"Livello %d": "Level %d",
	"Esperienza %d / %d": "Experience %d / %d",
	"Punti talento: %d": "Talent points: %d",
	"Cosa vale adesso": "What it is worth now",
	"Uomini al seguito: %d": "Men you can lead: %d",
	"Addestramento al giorno: +%d a testa": "Training each day: +%d a head",
	"Gradi aperti: fino al %d": "Grades open: up to %d",
	"Un punto a ogni livello. Le righe si aprono con 3, 6 e 10 punti spesi nello stesso ramo.": "One point per level. Rows open after 3, 6 and 10 points spent in the same branch.",
	"per grado": "per rank",
	"Si apre dopo %d punti nel ramo %s.": "Opens after %d points in the %s branch.",
	"Imparato": "Learned",
	"Investi un punto": "Spend a point",
	"Albero delle truppe": "Troop tree",
	"Grado %d": "Grade %d",
	"Aperto dal talento": "Opened by the talent",
	"Talento: %s": "Talent: %s",
	"Maestri d'armi": "Masters at arms",
	"%d punti per salire": "%d points to rise",
	"Vita %d · Att %d · Dif %d": "Life %d · Atk %d · Def %d",
	"Paga %d ogni 10": "Pay %d per 10",
	"Promozioni": "Promotions",
	"È il grado più alto del suo ramo.": "This is the top of its branch.",
	"In compagnia: %d": "In the company: %d",
	"In compagnia: %d  ·  pronti: %d  ·  %d punti a uomo": "In the company: %d  ·  ready: %d  ·  %d points a head",
	"%s  ·  bloccato": "%s  ·  locked",
	"%s  ×%d  ·  %d fiorini": "%s  ×%d  ·  %d florins",
	"%s  ·  %d fiorini a uomo": "%s  ·  %d florins a head",
	"Giorno %d": "Day %d",
	"Compagnia di ventura": "A free company",
	"Strategia e battaglie a plotoni": "Strategy and platoon battles",
	"Con la 0.3 sono cambiati il mondo, gli assedi e le truppe: la vecchia campagna non si può continuare. Iniziatene una nuova.": "Version 0.3 changes the world, the sieges and the troops: the old campaign cannot be continued. Start a new one.",
	"Come si gioca": "How to play",
	"Lingua: %s": "Language: %s",
	"Crediti": "Credits",
	"Ultimo salvataggio": "Last save",
	"%s  ·  livello %d  ·  %d uomini  ·  %d fiorini  ·  giorno %d": "%s  ·  level %d  ·  %d men  ·  %d florins  ·  day %d",
	"L'ultima battaglia si è chiusa di colpo. La grafica è scesa a «%s». Apri il registro e mandami uno screenshot.": "The last battle closed suddenly. Graphics were lowered to \"%s\". Open the log and send me a screenshot.",
	"Apri il registro": "Open the log",
	"%d giorni": "%d days",
	"La festa": "The feast",
	"Signori e musici": "Lords and minstrels",
	"Volontari: %d tipi": "Volunteers: %d kinds",
	"Notabili": "Notables",
	"Reclute e favori (%d)": "Recruits and favours (%d)",
	"Reclute e favori": "Recruits and favours",
	"Signori": "Lords",
	"Il feudo": "The fief",
	"Tasse e cantieri": "Taxes and works",
	"Viveri e merci": "Food and goods",
	"Armaiolo": "Armourer",
	"Armi, cavalli, fucina": "Arms, horses, forge",
	"Mercenari e voci": "Mercenaries and rumours",
	"Palazzo": "Palace",
	"Condotte e incarichi": "Contracts and tasks",
	"Duelli di prova": "Practice duels",
	"Rendono ogni giorno": "Earn every day",
	"Aspetta": "Wait",
	"Un giorno di riposo": "A day of rest",
	"Esci dall'insediamento": "Leave the settlement",
	"Compagnia accampata: %d / %d uomini": "Company in camp: %d / %d men",
	"Gilda": "Guild",
	"Commesse: %d  ·  da consegnare: %d": "Orders: %d  ·  to deliver: %d",
	"Mare chiuso": "Sea closed",
	"Fondaco": "Trading house",
	"Magazzino: %d fiorini": "Warehouse: %d florins",
	"Il clan": "The clan",
	"Feudi e rendite": "Fiefs and income",
	"Squadre e carovane": "Bands and caravans",
	"Rango e condotta": "Rank and contract",
	"Tiro": "Shooting",
	"Cure": "Healing",
	"Marcia": "Marching",
	"Mercato": "Trade",
	"Cariche": "Charges",
	"Paci": "Peace",
	"Morale": "Morale",
	"Viveri": "Food",
	"Compagno": "Companion",
	"Entrate": "Income",
	"Spese": "Expenses",
	"Paga dei reparti": "Unit wages",
	"Paga dei compagni": "Companion wages",
	"Rendite dei feudi": "Fief income",
	"Botteghe": "Workshops",
	"Paga delle guarnigioni": "Garrison wages",
	"Milizia": "Militia",
	"Veterani": "Veterans",
	"Specialisti": "Specialists",
	"Scelti": "Elite",
	"La compagnia": "The company",
	"Prigionieri": "Prisoners",
	"Talenti": "Talents",
	"Abilità": "Skills",
	"Personaggio": "Character",
	"Inventario": "Inventory",
	"Truppe": "Troops",
	"Missioni": "Quests",
	"Mercante": "Merchant",
	"Clan": "Clan",
	"Regno": "Realm",
	"Enciclopedia": "Encyclopedia",
	"Contadini e garzoni appena arruolati. Un bastone, un giacco e tutto da imparare.": "Farmhands and apprentices just signed on. A staff, a padded jack and everything to learn.",
	"Uomini che hanno già tenuto la riga. Falcetto e cappello di paglia, ma non scappano al primo urlo.": "Men who have already held the line. A bill and a straw hat, but they do not run at the first shout.",
	"Tiro rapido a lunga gittata. Nel corpo a corpo vanno protetti.": "Fast shooting at long range. Protect them in close combat.",
	"Scudo e spada in cotta di maglia: la fanteria che apre la mischia.": "Shield and sword in mail: the foot that opens the melee.",
	"Muro di lance e scudi: reggono la carica dei cavalli e tengono il terreno.": "A wall of spears and shields: they take a cavalry charge and hold the ground.",
	"Il dardo passa le armature. Ricarica lenta: vogliono tempo e una buona posizione.": "The bolt goes through armour. Slow to reload: they want time and a good position.",
	"Cavalli veloci per inseguire, aggirare e prendere i tiratori alle spalle.": "Fast horse to chase, flank and take shooters from behind.",
	"Spada e rotella: entrano tra le picche e rompono le righe serrate.": "Sword and buckler: they slip between the pikes and break close ranks.",
	"Lama, punta e uncino: tirano giù i cavalieri e aprono le armature.": "Blade, point and hook: they drag down horsemen and open armour.",
	"Picche lunghissime in quadrato: nessuna cavalleria li prende di fronte.": "Very long pikes in a square: no cavalry takes them from the front.",
	"Balestrieri dietro il grande pavese: tirano al coperto anche sotto le frecce.": "Crossbowmen behind the great pavise: they shoot from cover even under arrows.",
	"Cavalli bardati e lancia in resta: la carica che decide la giornata.": "Barded horses and couched lances: the charge that decides the day.",
	"Il fiore della compagnia: piastra intera, destrieri corazzati, la carica più dura.": "The flower of the company: full plate, armoured chargers, the hardest charge.",
	"Addestramento": "Drill",
	"Tattica": "Tactics",
	"Ventura": "Fortune",
	"Guidare uomini: quanti ti seguono, quanto costano, quanto tengono.": "Leading men: how many follow you, what they cost, how long they hold.",
	"Fare soldati: reclute che crescono svelte e i gradi più alti dell'albero.": "Making soldiers: recruits who learn fast, and the highest grades of the tree.",
	"Il campo: fanteria, tiratori e cavalleria fanno meglio il loro mestiere.": "The field: foot, shooters and horse do their work better.",
	"Il soldo della guerra: bottino, riscatti, condotte, la strada.": "The wages of war: plunder, ransoms, contracts, the road.",
	"+5 uomini al seguito": "+5 men you can lead",
	"Paga puntuale": "Prompt pay",
	"Paghe più basse dell'8%": "Wages 8% lower",
	"Fuochi di bivacco": "Campfires",
	"+4 morale ai reparti in battaglia": "+4 morale to your units in battle",
	"Occhio del reclutatore": "A recruiter's eye",
	"Le reclute arrivano con 10 punti di addestramento a testa, costano il 5% in meno": "Recruits arrive with 10 training points a head and cost 5% less",
	"Bandiera che attira": "A banner that draws men",
	"Il 25% in più dei prigionieri passa con voi": "25% more prisoners join you",
	"Guardia del capitano": "Captain's guard",
	"+3 cavalieri nella guardia del capitano": "+3 horsemen in the captain's guard",
	"Fama di condottiero": "A condottiero's name",
	"+12 uomini al seguito e reclute meno care del 10%": "+12 men you can lead and recruits 10% cheaper",
	"Capitano generale": "Captain general",
	"+25 uomini al seguito, un posto in più dai notabili": "+25 men you can lead, one more place from the notables",
	"Esercizi all'alba": "Drill at dawn",
	"Ogni giorno ogni uomo guadagna 1 punto di addestramento": "Every day each man gains 1 training point",
	"Racconti dei veterani": "Veterans' tales",
	"Addestramento dalle battaglie +25%": "+25% training from battles",
	"Armaioli al seguito": "Armourers in tow",
	"Promozioni meno care del 15%": "Promotions 15% cheaper",
	"Sblocca il quarto grado: picchieri, alabardieri, rotellieri, pavesari, cavalieri": "Opens the fourth grade: pikemen, halberdiers, buckler men, pavise men, knights",
	"Disciplina": "Discipline",
	"I reparti entrano in battaglia più esperti (+1)": "Units enter battle more seasoned (+1)",
	"Scuola di cavalleria": "Riding school",
	"Promozioni a cavallo meno care del 30%, cariche +10%": "Mounted promotions 30% cheaper, charges +10%",
	"Metodo": "Method",
	"Servono il 15% di punti in meno per ogni promozione": "Each promotion needs 15% fewer points",
	"Le lance del condottiero": "The condottiero's lances",
	"Sblocca il quinto grado: i gendarmi": "Opens the fifth grade: the men-at-arms",
	"Occhio per il terreno": "An eye for ground",
	"+2% a colpire per tutti": "+2% to hit for everyone",
	"Muro di scudi": "Shield wall",
	"Fanteria: +1 difesa e +1 armatura": "Foot: +1 defence and +1 armour",
	"Tiro mirato": "Aimed shooting",
	"Tiratori: +8% di danno": "Shooters: +8% damage",
	"Martello e incudine": "Hammer and anvil",
	"Colpi ai fianchi e alle spalle +6%": "Flank and rear blows +6%",
	"Carica travolgente": "Overwhelming charge",
	"Cariche della cavalleria +15%": "Cavalry charges +15%",
	"Grido di guerra": "War cry",
	"Il grido torna pronto prima, +4 morale": "The cry is ready again sooner, +4 morale",
	"Imboscata": "Ambush",
	"Il nemico comincia la battaglia con 8 di morale in meno": "The enemy starts the battle with 8 less morale",
	"Stratega": "Strategist",
	"+4% a colpire e +6 morale a tutti": "+4% to hit and +6 morale for everyone",
	"Mani lunghe": "Light fingers",
	"Bottino +10%": "Plunder +10%",
	"Naso per gli affari": "A nose for business",
	"Prezzi migliori del 4%": "Prices 4% better",
	"Foraggiatori": "Foragers",
	"Viveri il 10% in meno al giorno": "10% less food a day",
	"Marcia forzata": "Forced march",
	"Compagnia più svelta del 4%": "The company is 4% faster",
	"Ricettatore": "Fence",
	"Riscatti +20%": "Ransoms +20%",
	"Condotte d'oro": "Golden contracts",
	"Paga e premi delle condotte +15%": "Contract pay and bonuses +15%",
	"Esattore": "Tax collector",
	"Rendite dei feudi +10% e botteghe +15%": "Fief income +10% and workshops +15%",
	"Signore della guerra": "Warlord",
	"+15% influenza, rapporti più svelti": "+15% influence, relations move faster",
	"Quartiermastro": "Quartermaster",
	"Viveri il 15% in meno, paghe il 5% in meno": "15% less food, wages 5% lower",
	"Esploratore": "Scout",
	"Compagnia più svelta del 5%, vedi più lontano": "Company 5% faster, you see further",
	"Cerusico": "Surgeon",
	"Il 12% dei caduti si salva": "12% of the fallen are saved",
	"Ingegnere": "Engineer",
	"Porte e macchine: +25%": "Gates and engines: +25%",
	"Bice la Balestriera": "Bice the Crossbowwoman",
	"Tiratori più precisi del 15%.": "Shooters 15% more accurate.",
	"Fra' Tommaso": "Friar Tommaso",
	"Un terzo dei caduti si salva dopo ogni battaglia.": "A third of the fallen are saved after every battle.",
	"Gualtiero l'Esploratore": "Gualtiero the Scout",
	"La compagnia marcia più svelta del 12%.": "The company marches 12% faster.",
	"Nanni il Mercante": "Nanni the Merchant",
	"Compri e vendi a prezzi migliori del 15%.": "You buy and sell at prices 15% better.",
	"Ser Orso": "Ser Orso",
	"Le cariche dei cavalli colpiscono il 30% più forte.": "Cavalry charges hit 30% harder.",
	"Madonna Lucrezia": "Lady Lucrezia",
	"Paci e alleanze più facili e meno care.": "Peace and alliances come easier and cheaper.",
	"Il Moro": "The Moor",
	"Tutti i reparti hanno più morale (+8).": "All units have more morale (+8).",
	"Vanna la Cuoca": "Vanna the Cook",
	"La compagnia consuma un quarto di viveri in meno.": "The company eats a quarter less food.",
	"Baldo il Sergente": "Baldo the Sergeant",
	"Le reclute arrivano già addestrate.": "Recruits arrive already trained.",
	"Ugolino il Genio": "Ugolino the Engineer",
	"Negli assedi la guarnigione nemica è più debole del 25%.": "In sieges the enemy garrison is 25% weaker.",
	"Città": "City",
	"Castello": "Castle",
	"signore: ": "lord: ",
	"capitale": "capital",
	"Il tuo feudo": "Your fief",
	"Prosperità": "Prosperity",
	"Cibo": "Food",
	"Lealtà": "Loyalty",
	"Rendita": "Income",
	"Torneo": "Tourney",
	"Festa": "Feast",
	"Porto": "Harbour",
	"Peste": "Plague",
	"Stima": "Esteem",
	"povera": "poor",
	"operosa": "busy",
	"Taverna": "Tavern",
	"Banco": "Bank",
	"Conto %d  ·  debito %d": "Account %d  ·  debt %d",
	"Magazzino": "Warehouse",
	"Navi per %d porti": "Ships to %d harbours",
	"%d merci custodite": "%d goods stored",
	"Arena": "Arena",
	"Rocca": "Keep",
	"Torneo in corso!": "Tourney on!",
	"Fanteria": "Foot",
	"Tiratori": "Shooters",
	"Cavalleria": "Horse",
	"Vita": "Life",
	"Attacco": "Attack",
	"Difesa": "Defence",
	"Danno": "Damage",
	"Armatura": "Armour",
	"Indietro": "Back",
	"in miseria": "destitute",
	"fiorente": "thriving",
	"ricchissima": "very rich",
	"ramo_condotta": "Leadership",
}

## Lingue del gioco: sigla -> nome scritto nella propria lingua.
const NAMES := {"it": "Italiano", "en": "English", "es": "Español", "fr": "Français", "de": "Deutsch", "pt": "Português"}
const TABLES := {
	"en": preload("res://scripts/i18n/en.gd"), "es": preload("res://scripts/i18n/es.gd"),
	"fr": preload("res://scripts/i18n/fr.gd"), "de": preload("res://scripts/i18n/de.gd"),
	"pt": preload("res://scripts/i18n/pt.gd"),
}
## Solo per gli strumenti (tools/pseudo_audit): al posto di ogni testo restano ¤ e i
## segnaposto, così a schermo si leggono solo le scritte che non passano di qui;
## `missing` raccoglie le chiavi passate di qui che non hanno traduzione.
var pseudo := false
var missing := {}

func t(k: String) -> String:
	if pseudo:
		return _pseudo(k)
	var l: String = Settings.lang
	if l == "it":
		return IT.get(k, k)
	var v := _known(k, l)
	if v != "":
		return v
	if _made_lang != l or _made.size() > 4000:
		_made.clear()
		_made_lang = l
	if not _made.has(k):
		var built := _compose(k, l)
		_made[k] = built if built != "" else str(IT.get(k, k))
	return _made[k]

## La voce di tabella per `k` nella lingua `l` (inglese se manca), "" se non c'è.
func _known(k: String, l: String) -> String:
	var table: Dictionary = TABLES[l].T if TABLES.has(l) else {}
	if table.has(k):
		return table[k]
	if EN.has(k):
		return EN[k]
	return TABLES["en"].T.get(k, "")

# ---------------------------------------------------------------- frasi composte
## I motori compongono frasi già riempite ("Sgomina i briganti vicino a Altamura",
## "danno 10  ·  attacco +3"): qui si riconosce lo schema tra le chiavi con
## segnaposto, si traducono i pezzi e si rimette tutto insieme.
const SPEC := "%(?:%|[-+0-9.]*[sdfi])"
const JOINTS := ["\n", "  ·  ", ", "]
var _shapes: Array = []     # [RegEx, chiave], le più precise per prime
var _made := {}             # frase composta -> traduzione, per la lingua _made_lang
var _made_lang := ""

func _compose(k: String, l: String) -> String:
	# un nome di merce usato in minuscolo
	if k != "" and k[0] == k[0].to_lower() and k[0] != k[0].to_upper():
		var up := _known(k[0].to_upper() + k.substr(1), l)
		if up != "":
			return up if l == "de" else up[0].to_lower() + up.substr(1)
	if _shapes.is_empty():
		_build_shapes()
	for s in _shapes:
		var m: RegExMatch = s[0].search(k)
		if m:
			return _fill(_known(s[1], l), m)
	for j in JOINTS:
		if k.contains(j):
			var out: PackedStringArray = []
			var changed := false
			for part in k.split(j):
				var tr := t(part)
				changed = changed or tr != part
				out.append(tr)
			if changed:
				return j.join(out)
	return ""

func _fill(fmt: String, m: RegExMatch) -> String:
	var out := ""
	var from := 0
	var g := 1
	for sp in RegEx.create_from_string(SPEC).search_all(fmt):
		out += fmt.substr(from, sp.get_start() - from)
		if sp.get_string() == "%%":
			out += "%"
		else:
			out += t(m.get_string(g))
			g += 1
		from = sp.get_end()
	return out + fmt.substr(from)

## Ogni chiave con segnaposto e almeno quattro lettere fisse diventa uno schema.
func _build_shapes() -> void:
	var spec := RegEx.create_from_string(SPEC)
	var letter := RegEx.create_from_string("[A-Za-zÀ-ÿ]")
	var ranked: Array = []
	var keys := {}
	for k in TABLES["en"].T:
		keys[k] = true
	for k in EN:
		keys[k] = true
	for k in keys:
		var found := spec.search_all(k)
		if found.is_empty():
			continue
		var pat := "^"
		var from := 0
		var fixed := ""
		for sp in found:
			var lit: String = k.substr(from, sp.get_start() - from)
			fixed += lit
			pat += _escape(lit)
			var code := sp.get_string()
			if code == "%%":
				pat += "%"
			elif code.ends_with("s"):
				pat += "(.+?)"
			elif code.ends_with("f"):
				pat += "([-+]?\\d+(?:\\.\\d+)?)"
			else:
				pat += "([-+]?\\d+)"
			from = sp.get_end()
		fixed += k.substr(from)
		pat += _escape(k.substr(from)) + "$"
		var n := letter.search_all(fixed).size()
		if n >= 4:
			ranked.append([n, pat, k])
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	for r in ranked:
		_shapes.append([RegEx.create_from_string(r[1]), r[2]])

func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if "\\^$.|?*+()[]{}".contains(ch):
			out += "\\"
		out += ch
	return out

func _pseudo(k: String) -> String:
	if not EN.has(k) and not TABLES["en"].T.has(k):
		missing[k] = true
	var bare := "¤"
	for m in RegEx.create_from_string(SPEC).search_all(str(IT.get(k, k))):
		bare += m.get_string() + "¤"
	return bare

## La lingua dopo questa, nell'ordine di NAMES.
func unit_name(u: String) -> String:
	return t("unit_" + u)

func faction_name(f: String) -> String:
	return t(DB.FACTIONS.get(f, DB.FACTIONS["bandits"])["name"])
