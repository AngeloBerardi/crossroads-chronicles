# Crossroads Chronicles

Gioco nativo **Godot 4.5** (GDScript, renderer Mobile) per Android, nato dalla «Compagnia di ventura» della Taverna dei Giochi. Compagnie di ventura, battaglie a plotoni in stile grande strategia, un mondo di regni che cambiano. Telefono in orizzontale (1280×720 di base).

## Comandi
| Comando | Cosa fa |
|---|---|
| `godot --headless --path . --import` | prima volta dopo il clone (registra le `class_name`) |
| `godot --headless --path . --script res://tests/test_runner.gd` | test dei motori (battaglia, IA, scala): **prima di ogni commit** |
| `godot --headless --path . -- --smoke` | passa per ogni schermata; deve stampare `smoke: done` senza `SCRIPT ERROR` |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --shots=/tmp/shots` | screenshot di menu, schieramento, battaglia, mappa, città (solo a fine lavoro); stampa triangoli e chiamate di disegno |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --units=/tmp/units` | primi piani di soldati, cavalli e alberi (`scripts/tools/look_units.gd`) |
L'APK lo compila GitHub Actions (`.github/workflows/build.yml`, immagine `barichello/godot-ci`) e lo pubblica nella release `android` a ogni unione in `main`.

## Dove si mette mano
| Compito | File |
|---|---|
| Numeri delle truppe, regni, culture | `scripts/core/data.gd` (`DB`, statico: usabile nei test) |
| Battaglia (regole) | `scripts/sim/battle_sim.gd` (`BattleSim`), `regiment.gd`, `battle_terrain.gd`, IA `ai_general.gd` |
| Alberi (quercia, castagno, abete, cipresso, pino domestico, ulivo, betulla, pioppo, salice, da frutto), vigne, grano, canne, fiori, erba, sassi | `scripts/battle/flora.gd` (`Flora`) + `shaders/foliage.gdshader` (vento, tinta per istanza, ombra nella chioma) |
| Persone e animali a forme arrotondate (volti, capelli e barbe variabili, elmi torniti, cavalli, contadini, pecore, mucche) | `scripts/battle/figures.gd` (`Figures`); colori per uomo in `shaders/soldier.gdshader` |
| Edifici (pareti, tetti, torri, cupole, merli; i dettagli li disegna lo shader) | `scripts/battle/arch.gd` (`Arch`) + `shaders/building.gdshader` (conci, coppi, finestre, legno, mattoni, paglia) |
| Luoghi della mappa (città, rocche, villaggi, abbazie, locande, rovine, covi, compagnie in marcia), vicino e lontano; disposizione dei campi uguale allo shader (`Places.field_at`) | `scripts/world/places.gd` (`Places`) |
| Suolo, mappa, acqua | `shaders/ground.gdshader` (campo), `shaders/land.gdshader` (campagna: campi, roccia, neve), `shaders/water.gdshader` (mare con fondali, fiumi), rumore in `shaders/noise.gdshaderinc` |
| Battaglia (resa e comandi) | `scripts/battle/battle_view.gd` (MultiMesh, bandiere, frecce), `battle_screen.gd` (camera, gesti, HUD), `mesh_kit.gd` (modelli a blocchi), `shaders/` |
| Campagna (regole) | `scripts/sim/campaign.gd` (`Campaign`: mappa, città, signori, condotte, capitano e livelli, difficoltà, assedi, salvataggio JSON) |
| Cronache (tutto il resto del mondo) | `scripts/sim/cronache.gd` (`Cronache`, statico: stagioni e meteo, viveri, merci, bottega del capitano, compagni, villaggi/monasteri/locande/rovine, tornei, feudi, diplomazia, eventi di strada) |
| Mondo vivo | `scripts/sim/mondo.gd` (`Mondo`, statico: signori con carattere e dialoghi, carovane e contadini, prigionieri, promozioni, incarichi, botteghe, marescialli, regni che cadono) |
| Signoria | `scripts/sim/regno.gd` (`Regno`, statico: feudi con edifici/tasse/lealtà/governatore, signoria tua, clan e squadre, carovane tue, feste e matrimonio, taglie, razzie, covi) |
| Eroe (attributi, abilità, tratti, ruoli) | `scripts/sim/eroe.gd` (`Eroe`, statico) |
| Talenti del capitano (quattro rami, un punto a livello; `Eroe.fx` li somma) | `scripts/sim/capitano.gd` (`Capitano`, statico) |
| Uomini della compagnia: pile per tipo, tetto di uomini, albero a cinque gradi, promozioni | `scripts/sim/truppe.gd` (`Truppe`, statico); in battaglia i blocchi per tipo li fa `BattleSim.setup` |
| Armi, armature, cavalli, armaiolo, bottino, fucina | `scripts/sim/armeria.gd` (`Armeria`, statico) |
| Influenza, leggi, decisioni del consiglio, eserciti, rango del clan, conti | `scripts/sim/politica.gd` (`Politica`, statico) |
| Nobiltà: signori, clan, famiglie, prigionieri, persuasione, trattativa | `scripts/sim/nobili.gd` (`Nobili`, statico) |
| Insediamenti: notabili e reclute, favori, prosperità, edifici, villaggi, mercato a scorte, botteghe | `scripts/sim/borghi.gd` (`Borghi`, statico) |
| Strade, ponti, porti, velocità di marcia | `scripts/sim/strade.gd` (`Strade`, statico) |
| Commercio: specialità, dazi, libro dei prezzi, gilda e commesse, banco, navi, fondaci, luoghi di lavoro, contrabbando; eventi del mondo | `scripts/sim/commercio.gd` (`Commercio`), `scripts/sim/eventi.gd` (`Eventi`) |
| Mappa grande: rilievo e riquadri caricati a pezzi (WorkerThreadPool), atlante | `scripts/world/relief.gd`, `world_tiles.gd`, `atlas.gd`; pagine di commercio `trade_ui.gd`, libro `libro_mercante.gd` |
| Campagna (vista) | `scripts/world/world_screen.gd` (mappa, barra, menu delle città) e `scripts/world/libro.gd` (i sette libri) |
| Schermate e stile | `scripts/ui/` (`UI` legno e ottone, animazioni `juice`/`pop_in`/`slide_in`/`pulse`; `Icons` icone vettoriali SVG scritte nel codice, `Glyph` le disegna; `Medal` medaglione; `Ornate` cornici in ottone, pergamene, barre; `Pager` pagine al posto dello scorrimento: nei menu non si usa `ScrollContainer`), font in `assets/fonts/` (OFL), flusso in `scripts/core/game.gd` |
| HUD della mappa | `scripts/world/hud.gd` (`Hud`: stemma e risorse, tempo, minimappa, barra, avvisi, destinazione), `day_dial.gd`, `minimap.gd`, `world_life.gd` (uccelli, fumo, marcia, nuvole); targhe dei nomi in `world_screen.gd` (`_plate`) |
| Finitura pixel art «dipinta», la grafica del gioco (ogni superficie dipinta con tre tinte del proprio colore calcolate in `light()` su colori da schermo: sole caldo verso il lime, tono medio, ombra blu-verde; natura più satura con `toon_vivid`, pietra e intonaco con `toon_solid`; ambiente quasi spento e tolto di nuovo con `TOON_AMB`; bordi dei toni frastagliati da `toon_jit` su chiome e prati, chiome sfrangiate in foglie, bordi netti, camera ferma sui pixel; mappa e menu con pixel un passo più grossi della battaglia; tavolozza fissa e retino disponibili ma spenti; interruttore `Settings.pixel_art`) | `scripts/battle/pixel_art.gd` (`PixelArt.apply/snap/to_view/to_screen`), `shaders/pixel_post.gdshader`, `shaders/toon.gdshaderinc` (globale `toon`; `#define TOON_JIT` per i bordi frastagliati), colori di sole e ombra in `Look.environment/sun`. Da schermo a vista 3D sempre con `PixelArt.to_view/to_screen` |
| Alberi che non si compenetrano; chiome che si aprono intorno alla compagnia sulla mappa | `Flora.space_out` (battaglia e `world_tiles.gd`); globale `focus` in `foliage.gdshader`, impostato da `world_screen.gd` insieme al segnaposto d'ottone |
| Testi | `scripts/core/lang.gd`: chiave = testo italiano, inglese in `EN`. Ogni testo visibile passa da `L.t()` |
| Suoni e musica | `scripts/core/sfx.gd` (generati in codice) |

## Regole (vincolanti)
- I motori (`scripts/sim/`) sono puri: niente nodi, niente autoload tranne `DB`, niente `randf()` globale (solo il loro `rng` con seme). Stessa partenza = stessa battaglia.
- Mai nomi di marchi di giochi commerciali nei testi visibili, nel README o nei commenti pubblici; niente grafica o testi copiati. Ispirarsi sì, copiare no.
- Niente emoji: le icone sono `Glyph`. Un solo bottone d'ottone (`UI.primary`) per schermata. Bersagli di almeno 44 px.
- Costo zero: nessun servizio a pagamento.
- `Settings.max_per_side` decide quante figure per lato: oltre, ogni figura vale più uomini (`Regiment.ratio`). Mai un tetto fisso nel codice.
- Il piano a fasi è in `docs/PIANO.md`; il perché delle scelte in `docs/DESIGN.md`; le funzioni prese a modello e il loro stato in `docs/FUNZIONI.md`.

## Git
Rami `feat/…`, `fix/…`, `art/…`; commit brevi in italiano all'imperativo; PR verso `main` (l'unione la fa l'utente). Un push alla volta.

## Risparmio di token
- `grep -n` e lettura a pezzi; i file grandi sono `battle_sim.gd`, `battle_screen.gd`, `world_screen.gd`, `campaign.gd`.
- Test mirati: il runner è unico e rapido (~1 min). Screenshot solo a fine lavoro.
- Skill Godot in `.claude/skills/` (licenza Apache 2.0, vedi i file NOTICE lì): caricale solo se servono.
