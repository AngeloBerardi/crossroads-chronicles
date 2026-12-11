# Piano

Un passo = una sessione = un ramo = una PR. Modello consigliato tra parentesi (Sonnet 5.5 per quasi tutto; Opus 5.5 dove serve giudizio o occhio).

## Fase 0 — Fondamenta (fatto, v0.1)
- Motore a plotoni, IA a 4 livelli, terreno, scala per impostazione, test.
- Resa pixel 3D con MultiMesh, bandiere, frecce, contorni; HUD legno e ottone con medaglioni.
- Capitano in persona (joystick, carica, grido).
- Campagna: mappa, città, reclute, condotte, signori, briganti, assedi semplici, salvataggio.
- Menu con battaglia dal vivo, battaglia rapida, impostazioni, italiano e inglese, musica e suoni generati.
- APK automatico.

## Fase 0.5 — Le Cronache (fatto, v0.2)
- Capitano con livelli e sei abilità; origine e difficoltà a inizio partita.
- Stagioni e meteo (marce, paghe, pioggia e nebbia in battaglia, neve), viveri e fame.
- Mercato con sei merci e carri, bottega del capitano (arma, armatura, cavallo).
- Dieci compagni con doti uniche nelle locande; villaggi (viveri, milizia, razzia), monasteri (cure), rovine (tesori o agguati).
- Tornei in tre turni e duelli in persona; assedi, feudi con rendita e guarnigione, signori che li riprendono.
- Diplomazia: pace comprata, alleanze; otto eventi di strada con scelte.
- Grafica: strade, mare animato, nuvole con ombra, pioggia e neve, polvere in battaglia.

## Fase 0.7 — Il mondo vivo (fatto, v0.3)
- In battaglia le truppe dello stesso tipo si uniscono in un solo plotone (le perdite tornano a ogni reparto della compagnia).
- Signori con carattere (onorevole, avido, crudele, prudente, ambizioso) e memoria del rapporto; dialoghi: resa, tregua comprata, incarichi, notizie, giuramento di fedeltà (vassallo con rendita), sfida.
- Briganti che si arrendono o si uniscono a te; carovane e contadini sulle strade che spostano i prezzi e si possono proteggere, commerciare o depredare.
- Prigionieri: riscatto in città o arruolamento; promozioni dei reparti veterani (alberi di truppe).
- Incarichi dai notabili delle città (consegne, briganti, scorte) e dai signori (briganti, sconfiggi un nemico).
- Botteghe in città che rendono ogni giorno; regni con un maresciallo che raduna i signori su un bersaglio; regni che cadono e signori che passano ad altri.

## Fase 0.9 — Signoria (fatto, v0.4)
- Assedi con mura, torri e porta: si sfonda la porta o si sale con le scale; i difensori sul camminamento colpiscono meglio chi sale.
- Ordini per gruppo in battaglia (Fanti, Tiratori, Cavalli); signori alleati vicini combattono al tuo fianco con il loro generale, i rinforzi nemici si uniscono al nemico.
- Feudi: mura, mercato, caserma, granaio; tasse, lealtà, governatore (un compagno), rivolte.
- Signoria tua: i signori con cui hai un buon rapporto lasciano il loro sovrano e giurano a te; dichiari guerra a nome tuo.
- Clan: rango per fama, squadre guidate dai compagni che cacciano briganti, carovane della compagnia che girano e guadagnano.
- Feste nei castelli, corteggiamento e matrimonio con dote; persuasione legata al carisma; taglie per razzie e saccheggi.
- I signori razziano i villaggi nemici; covi di briganti che generano bande e si possono distruggere.
- Talenti del capitano ai livelli 3 e 6 di ogni abilità.

## Ancora da fare
| Area | Cosa | Fase |
|---|---|---|
| Battaglia | torri d'assedio e catapulte costruite sulla mappa; difendere le proprie città in battaglia campale | 1 |
| Regno | politiche, consiglio e voto, eredi e successione | 2 |
| Capitano | armi a distanza in persona, inventario a slot | 2 |
| Testi | inglese per tutte le schermate nuove | 1 |
| Co-op e TV | un telefono oste, gli altri comandano; battaglia sullo schermo comune | 4 |

## Fase 1 — Il campo (prossima)
1. **Prova sul telefono vero** e taratura: fps a 250/400/800 figure, dimensione dei bersagli, sensibilità dei gesti (Sonnet · medio).
2. **Formazioni vere**: cuneo, quadrato contro i cavalli, testuggine; cambio di formazione con il tempo di riordino (Sonnet · alto).
3. **Ordini ad attaccare in movimento**: tocco lungo su un nemico = carica, doppio tocco su un plotone = seleziona tutti quelli dello stesso tipo, gruppi richiamabili 1–4 (Sonnet · medio).
4. **Terreno che conta**: fiumi con guadi e ponti, villaggi, pali e trincee nello schieramento (Sonnet · alto).
5. **Polvere, sangue moderato, fumo dei colpi, ombre più morbide** (Opus · medio, resa).

## Fase 2 — I modelli
6. Modelli a blocchi più ricchi per ogni truppa e regno (elmi, scudi dipinti con stemmi generati), cavalli con bardature (Opus · medio).
7. Animazioni nello shader: morte che cade, ferito, rotta che corre con le braccia alzate, cavallo al galoppo (Sonnet · alto).
8. Assedio: mura, scale, ariete, porta (riprende le idee della versione web) (Sonnet · alto).

## Fase 3 — La campagna
9. Città con mercati, prezzi e merci; feudi tuoi che rendono (Sonnet · alto).
10. Compagni con nome, talenti e dialoghi (riprende `VVOC` della Taverna, riscritto) (Opus · medio per i testi).
11. Fondare un regno, diplomazia, regni che si accorpano (Sonnet · alto).
12. Stagioni e meteo che cambiano marce e battaglie (Sonnet · medio).

## Fase 4 — Insieme
13. Co-op: un telefono fa da oste e simula, gli altri mandano ordini (il motore è già a passo fisso e con seme) (Opus · alto).
14. Schermo comune: la battaglia su TV via casting, i telefoni come comandi (Sonnet · alto).

## Fuori per ora
Pagamenti, server, servizi a pagamento, iOS.

## Patch «Regni» (mondo grande)
- Mappa 720 m con rilievi a creste, coste frastagliate, laghi e fino a 9 fiumi che scavano la valle.
- Sei regni (Valdora, Serrata, Lagune, Rovi, Aurelia, Monteferro) con re in campo, capitale, castelli con signore, confini colorati visibili da lontano, guerre e paci ogni 5 giorni.
- 24 città, 14 castelli, villaggi attorno a ogni insediamento, monasteri, locande, rovine.
- Terreno a 300×300 celle (quattro volte i poligoni), occlusione dai pendii, campi vicino alle città, strade; nebbia che si dirada allontanando la camera.
- Restano: macchine d'assedio, difesa delle proprie città, eredi e politiche dei regni, armi a distanza del capitano, traduzioni EN delle nuove scritte.

## Patch «Libro del capitano» (interfaccia nuova e sistemi da gioco di ruolo)
- Interfaccia nuova: pannelli scuri a vetro, barra in basso con sette libri, tempo con pausa, città con menu a voci.
- Personaggio a sei attributi e diciotto abilità, talenti a scelta, tratti (`sim/eroe.gd`).
- Inventario vero: undici slot, 55 pezzi, armaiolo, bottino, fucina (`sim/armeria.gd`).
- Clan, influenza, leggi votate, eserciti (`sim/politica.gd`); morale della compagnia.
- Campo d'assedio con macchine; battaglia con quattro famiglie di ordini, sette formazioni, minimappa, capitano tiratore.
- Contro i crash: qualità grafica a tre livelli, discesa automatica se l'app muore in battaglia, registro leggibile nelle impostazioni.
- Elenco completo e stato: `docs/FUNZIONI.md`.
- Restano: figli ed eredi, difesa delle proprie città, equipaggiare i compagni, persuasione a barra, traduzioni EN delle nuove scritte.

## Patch «Mondo vivo» (la gente del mondo)
- Nobiltà vera (`sim/nobili.gd`): signori con clan, età, famiglie, nascite e morti, successioni, prigionieri da riscattare, clan che cambiano bandiera, persuasione a turni e trattativa.
- Insediamenti vivi (`sim/borghi.gd`): notabili con reclute e favori, prosperità, lealtà, sicurezza, cibo, milizia, edifici in coda, villaggi produttivi, mercato a scorte con 19 merci, botteghe a catena.
- Consiglio del regno (`sim/politica.gd`): 33 leggi, decisioni su guerra, pace, leggi e feudi, influenza per spostare il voto; il rango del clan apre condotte e vassallaggio.
- Restano: compagni equipaggiabili, difesa delle proprie città, traduzioni EN.

## Patch «Aria aperta» (la grafica)
- Nuova luce, cielo con nuvole e monti, ore del giorno e meteo veri in battaglia, in mappa e nel menu.
- Prati d'erba nel vento, chiome di foglie, rocce, guglie, colline boscose oltre il campo, mare e fiumi nuovi, polline, lucciole, stormi.
- Soldati più leggibili, stendardi che sventolano, mura di pietra calda, carrellata d'apertura.
- Da provare sul telefono: fluidità con qualità Media e Alta.

## Patch «Un mondo in scala» (v0.4)
- Cavalli, soldati e capitano rifatti: forme morbide, passo, trotto e galoppo veri.
- La mappa è in scala (un'unità circa tre metri): città grandi con porte sulle strade, ponti, campi, monti alti.
- Zoom continuo dal regno agli uomini: da vicino compagnie in colonna con bandiere, carri e accampamenti; il tempo rallenta fino al passo d'uomo; erba, cespugli e sassi.
- Più leggera sul telefono: tre livelli di dettaglio in battaglia, figurine lontane semplificate, tetto ai fotogrammi, risoluzione 3D ridotta a scelta, contatore.
- Da provare sul telefono vero: fluidità da vicino nel bosco e durata della batteria.

## Patch «Legno e ottone» (menu e bottoni)
- Cornici, bottoni, schede e icone incise ridisegnati; barra a capitoli in alto.
- Dietro menu principale, città e luoghi c'è il posto vero in 3D (`Vista`).
- Albero delle truppe a cinque gradi con i nostri soldati in 3D; talenti a costellazione; pagina del clan con ritratti, feudi, squadre e bilancio.
- Busti 3D per capitano, compagni, famiglia e signori.
- Restano: traduzioni EN delle scritte più vecchie (la maggior parte), aiuto «Come si gioca» in inglese.
