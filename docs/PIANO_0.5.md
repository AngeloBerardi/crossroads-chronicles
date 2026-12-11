# Piano 0.5 «Il mondo intero»

Richiesta dell'11 dicembre 2026. Questo file serve a ripartire senza rifare lo studio.

## Stato
- [x] Caricamento (schermata iniziale e di passaggio): vedi `scripts/ui/loading.gd`
- [x] Albero unico dei talenti (sei rami, `scripts/sim/capitano.gd`; via attributi e abilità)
- [x] Mondo grande: continenti, climi, mare (`mappa.gd`, `mare.gd`, `relief.gd`, `atlas.gd`)
- [x] Flora e fauna per bioma (`flora.gd`, `fauna.gd`, `beasts.gd`)
- [x] Truppe per cultura: sette culture da 7 truppe più 15 truppe di gloria dei regni (64 nuovi tipi, circa 100 in tutto); modelli in `troop_specs.gd` e `troop_models.gd`
- Fatto in una sola richiesta di unione invece di una per tappa. `Campaign.VERSION` è 5: le vecchie partite non continuano.
- Da guardare sul telefono: prestazioni della mappa grande e dei branchi, leggibilità dell'albero a undici pagine.

## 1. Mondo: il compromesso scelto
Una sfera vera non conviene (percorsi, camera, riquadri e salvataggi andrebbero riscritti). Si fa un pianeta «a cilindro»:
- est e ovest si ricongiungono (si può fare il giro del mondo); nord e sud finiscono nei ghiacci;
- la latitudine decide il clima, quindi il bioma;
- l'orizzonte si curva nello shader (`air.gdshaderinc`: y -= d²/2R) e l'atlante, tutto allargato, diventa un globo che ruota;
- misura 5760×2880 (otto volte l'attuale), 4 o 5 grandi continenti più isole, generati dal seme;
- riquadri caricati a pezzi come ora; simulazione fine solo nel continente del capitano, gli altri a passi di un giorno;
- si salva il seme più ciò che cambia. `Campaign.VERSION` sale: **le vecchie partite non continuano** (dirlo all'utente).

Mare: porti, passaggio a pagamento, poi navi proprie; rotte calcolate su griglia larga; tempeste, pirati, viveri di bordo; in mare il tempo corre.
Scoperta: si parte da una regione, il resto dell'atlante è coperto; ogni continente ha le sue guerre e crisi.

## 2. Biomi (flora e fauna)
| Bioma | Alberi e piante | Animali |
|---|---|---|
| temperato | quelli di ora | cervi, cinghiali, lupi |
| mediterraneo | ulivo, cipresso, pino, vite | capre, pecore |
| bosco boreale | abete, betulla, larice | alci, orsi, lupi |
| tundra e ghiacci | arbusti, licheni | renne, foche |
| steppa | erba alta, arbusti | cavalli selvatici, bisonti |
| deserto | palma, cactus, rocce | cammelli, avvoltoi |
| savana | acacia, baobab | gazzelle, elefanti, leoni |
| foresta pluviale | palme, liane, bambù | pappagalli, scimmie, tigri |

## 3. Truppe
Circa otto culture, ciascuna legata ai biomi, con albero a cinque gradi (fanti, tiratori, cavalieri) più una linea nobile; mercenari nelle locande, predoni diversi per bioma. Obiettivo 80-100 tipi.
- crocevia (temperato e mediterraneo): le truppe di ora
- nord: asce lunghe, scudi tondi, arcieri, sciatori
- steppa: arcieri a cavallo, lancieri leggeri
- deserto: cammellieri, cavalleria corazzata leggera, lanciatori di fuoco
- savana: giavellotti, grandi scudi, elefanti
- foresta: cerbottane, imboscatori
- monti: picche, balestre
- isole: fanti di marina, arrembatori
Ogni tipo nuovo vuole: numeri in `data.gd`, modello in `figures.gd`, ritratto, nome nelle sei lingue, uso nell'IA e nei reclutatori (`borghi.gd`). Nomi inventati, niente fazioni copiate.

## 4. Talenti al posto di abilità e talenti
Oggi: attributi e abilità (`eroe.gd`) più quattro rami di talenti (`capitano.gd`). Si tiene solo l'albero:
- sei rami: Armi, Comando, Sella, Strada (marcia, viveri, mare), Mercato, Corona;
- circa 25 nodi per ramo, con bivi che si escludono e un talento supremo in fondo;
- un punto a livello, più uno ogni cinque; nodi lontani chiedono punti spesi nel ramo;
- via i punti attributo e abilità; `Eroe.fx` resta l'unico punto da cui i motori leggono gli effetti, i compagni tengono ruoli semplici.

## Ordine
1 caricamento, 2 talenti, 3 mondo e mare, 4 biomi, 5 truppe. Una richiesta di unione per tappa, così si prova sul telefono man mano.
