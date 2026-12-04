# Funzioni del gioco di riferimento e dove sono da noi

Elenco di ciò che i grandi giochi «sandbox» medievali (compagnia sulla mappa, regni, battaglie in campo) offrono,
con lo stato da noi. Ci si ispira alle meccaniche, mai a nomi, grafica o testi.
Legenda: **fatto**, *in parte*, — manca.

## Mappa della campagna
| Funzione | Stato | Dove |
|---|---|---|
| Barra in basso: personaggio, inventario, truppe, missioni, clan, regno, enciclopedia | **fatto** | `world/world_screen.gd` `_nav`, `world/libro.gd` |
| Tempo: pausa, avanti, veloce, aspetta (accampati) | **fatto** | `world_screen.gd` `_time` |
| Oro, influenza, uomini, viveri (giorni), morale sempre in vista | **fatto** | `_hud_update` |
| Regni con re, capitali, castelli, confini, guerre e paci | **fatto** | `sim/campaign.gd` |
| Signori con carattere che viaggiano, assediano, si alleano | **fatto** | `campaign.gd`, `sim/mondo.gd` |
| Carovane, contadini, briganti, covi | **fatto** | `mondo.gd`, `regno.gd` |
| Villaggi, monasteri, locande, rovine | **fatto** | `sim/cronache.gd` |
| Eventi di strada | **fatto** | `cronache.gd` |
| Stagioni e meteo | **fatto** | `cronache.gd` |

## Città (menu sopra la mappa)
| Funzione | Stato |
|---|---|
| Menu con voci: reclute, mercato, armaiolo, taverna, palazzo, arena, botteghe, aspetta | **fatto** (`_town_menu`) |
| Taverna: mercenari, compagni, voci, mercante di riscatti, offrire da bere | **fatto** |
| Palazzo: condotta (mercenari), incarichi dei notabili, giuramento di fedeltà, governo del feudo | **fatto** |
| Arena: torneo a tre turni, allenamento | **fatto** |
| Botteghe da comprare | **fatto** |
| Taglie e guardie | **fatto** |
| Camminare per le strade in prima persona | — (fuori per ora) |

## Personaggio
| Funzione | Stato |
|---|---|
| Sei attributi, diciotto abilità (0–300) che crescono facendo | **fatto** (`sim/eroe.gd`) |
| Focus: limite e ritmo di apprendimento | **fatto** |
| Talenti del capitano: un punto a livello, quattro rami (Condotta, Addestramento, Tattica, Ventura), righe che si aprono con i punti spesi | **fatto** (`sim/capitano.gd`, 32 talenti, ognuno letto dal gioco) |
| Compagnia piccola che cresce col capitano; albero delle truppe a cinque gradi con rami; promozioni uomo per uomo | **fatto** (`sim/truppe.gd`) |
| In battaglia gli uomini si raccolgono per tipo (fanteria, tiratori, cavalleria) | **fatto** (`BattleSim`, blocchi misti) |
| Livelli: un punto focus a livello, un punto attributo ogni tre | **fatto** |
| Tratti (onore, misericordia, valore, generosità, calcolo) mossi dalle azioni, graditi o no dai signori | **fatto** |
| Persuasione a più passi nei dialoghi | **fatto** (`sim/nobili.gd`: argomenti con abilità e rischio, barra, colpi da maestro e passi falsi) |

## Inventario ed equipaggiamento
| Funzione | Stato |
|---|---|
| Undici slot: quattro armi, testa, mantello, corpo, mani, gambe, cavallo, bardatura | **fatto** (`sim/armeria.gd`) |
| 55 pezzi in cinque gradi, per cultura; statistiche e peso | **fatto** |
| Armaiolo per città, scorte che cambiano ogni settimana | **fatto** |
| Bottino dopo la battaglia nelle salmerie | **fatto** |
| Peso delle salmerie che rallenta la marcia | **fatto** |
| Fucina: forgiare e fondere | **fatto** (semplificata) |
| Equipaggiamento civile separato | — |
| Equipaggiare i compagni | — |

## Truppe
| Funzione | Stato |
|---|---|
| Promozioni ad albero con esperienza | **fatto** |
| Morale della compagnia (cibo vario, paghe, vittorie), diserzione | **fatto** |
| Prigionieri: arruolarli, venderli, liberarli | **fatto** |
| Limite di reparti dal comando e dal rango del clan | **fatto** |
| Ruoli dei compagni: quartiermastro, esploratore, cerusico, ingegnere | **fatto** |

## Clan e regno
| Funzione | Stato |
|---|---|
| Rango del clan dalla fama | **fatto** (`sim/politica.gd`) |
| Influenza | **fatto** |
| Leggi votate dai signori (33, con effetti) | **fatto** |
| Eserciti: chiamare i signori con l'influenza, coesione | **fatto** |
| Mercenario, vassallo, regno proprio | **fatto** |
| Diplomazia: pace, alleanze, guerre | **fatto** |
| Feudi: tasse, edifici, lealtà, governatore, guarnigione | **fatto** |
| Squadre guidate dai compagni, carovane proprie | **fatto** |
| Matrimonio | **fatto** |
| Figli ed eredi | **fatto** (nascite, età, morte, successione dei clan, passaggio del comando all'erede) |
| Conti del clan | **fatto** |

## Assedi
| Funzione | Stato |
|---|---|
| Campo d'assedio: ariete, torri, trabucco | **fatto** |
| Affamare la città | **fatto** |
| Assalto con mura, porta, scale | **fatto** |
| Difendere le proprie città in battaglia | — |

## Battaglia
| Funzione | Stato |
|---|---|
| Reparti dello stesso tipo uniti in un blocco | **fatto** |
| Ordini di movimento: carica, avanza, arretra, tieni, seguimi, corsa, ritirata | **fatto** |
| Fronte: verso il nemico, gira | **fatto** |
| Formazioni: linea, serrata, sparsa, cerchio, quadrato, cuneo, colonna, con effetti | **fatto** |
| Tiro a volontà o a comando | **fatto** |
| Affidare reparti all'intelligenza del campo | **fatto** |
| Minimappa del campo | **fatto** |
| Il capitano in persona, con arco o balestra se li porta | **fatto** |
| Resoconto della battaglia per reparto | **fatto** |

## Enciclopedia
| Funzione | Stato |
|---|---|
| Insediamenti, signori, truppe, oggetti, con ricerca | **fatto** |

## Gente del mondo (patch «Mondo vivo»)
| Funzione | Stato | Dove |
|---|---|---|
| Ogni signore è una persona: clan, età, famiglia, tratti, rapporto con voi | **fatto** | `sim/nobili.gd` |
| Clan che compongono i regni, casa regnante, successione, clan che cambiano bandiera | **fatto** | `nobili.gd` |
| Signori presi prigionieri: riscatto, liberazione, giustizia | **fatto** | `nobili.gd`, libro Truppe |
| Corteggiamento con persuasione e trattativa di dote; nozze, figli | **fatto** | `nobili.gd`, `world_screen.gd` |
| Convincere un capo clan a passare nel vostro regno; chiamarlo nell'esercito; chiedere la pace | **fatto** | `nobili.gd` |
| Trattativa (oro, influenza, prigionieri) | **fatto** | `_barter` |
| Notabili in città e villaggi (mercante, artigiano, capobanda, possidente, capo del villaggio) | **fatto** | `sim/borghi.gd` |
| Reclute dai notabili: sei posti aperti dalla fiducia, qualità dal potere | **fatto** | `borghi.gd` |
| Favori dei notabili (consegne, briganti, mandria, reclute per la milizia, prestiti) | **fatto** | `borghi.gd` |
| Città: prosperità, lealtà, sicurezza, cibo, milizia, ribellioni | **fatto** | `borghi.gd` |
| Edifici a tre livelli in coda, attività di default, pagare per finire | **fatto** | `borghi.gd` |
| Villaggi che producono per la loro città; razzie e ripresa | **fatto** | `borghi.gd` |
| Mercato a scorte: il prezzo segue la merce presente; 19 merci | **fatto** | `borghi.gd` |
| Botteghe a catena (materia prima → lavorato) | **fatto** | `borghi.gd` |
| Decisioni del consiglio: guerra, pace, leggi, a chi va un feudo | **fatto** | `sim/politica.gd` |
| Rango del clan: mercenario da 1, vassallo da 2 | **fatto** | `politica.gd` |
| Premi d'arma ai tornei | **fatto** | `core/game.gd` |
| Equipaggiare i compagni | — |
| Camminare per le città | — (fuori per scelta) |
| Combattere in prima persona | — (fuori per scelta) |
| Difendere le proprie città in battaglia | — |
