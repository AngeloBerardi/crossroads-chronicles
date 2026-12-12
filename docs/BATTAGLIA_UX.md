# Battaglie: come renderle più comode da giocare

Valutazione del 11 dicembre 2026, fatta leggendo `battle_screen.gd`, `command_bar.gd`, `reg_card.gd`, `battle_sim.gd` (schieramento e ordini) e guardando gli scatti di `--hud` (schieramento, abilità, capitano, assedi) e la versione nel browser. Non cambia nessuna regola della simulazione: tutto quello che segue sta nell'interfaccia, tranne gli schieramenti rapidi, che sono una funzione pura del motore e si testano.

## Che cosa funziona già (da non toccare)
- Disegnare la linea di battaglia con un dito: lunghezza = fronte, verso = avanti. È il gesto migliore del gioco.
- Gli stendardi sopra i plotoni (bersaglio grande, mostrano tipo, uomini, morale) e le carte in basso con i gruppi Tutti / Fanti / Tiratori / Cavalli.
- La barra delle abilità sopra le carte, che compare solo quando serve.
- Il capitano in sella, la minimappa, la pausa.
- Nel browser il mouse fa già da dito (`emulate_touch_from_mouse`), la rotella zooma, il tasto destro ruota, il centrale sposta.

## Dove si perde tempo o si sbaglia

| # | Problema | Dove si vede | Conseguenza |
|---|---|---|---|
| 1 | Gli ordini dati non si vedono: dopo un tocco o una linea non resta nessuna meta, nessuna freccia, nessun bersaglio. L'unico segno è l'anteprima mentre si trascina. | `battle_view.gd`: `draw_ghost` è l'unico disegno di destinazione | Non si capisce se l'ordine è partito, dove va il plotone, chi sta attaccando chi. Si rida lo stesso ordine due volte. |
| 2 | Il nemico non si vede. Alla partenza la camera sta a 70 unità e il campo è 240: lo schieramento avversario è fuori schermo, in minimappa è un puntino bianco. | scatto `1_schieramento`, `2_abilita` | Si schiera «alla cieca»: l'unica informazione è la riga di testo sul comandante. |
| 3 | Con un plotone scelto un dito non sposta più la visuale: trascinare disegna una linea (o sposta il plotone). Per muoversi serve la seconda mano o deselezionare tutto. | `_on_field_input`: `drag_mode` = `line`/`move` se c'è selezione | Il gesto più comune (guardare altrove mentre si comanda) è il più scomodo. Con il mouse nel browser non c'è alcun modo di spostarsi a sinistro-trascinando. |
| 4 | Un tocco sul terreno con una selezione è subito un ordine di marcia, senza conferma né annullamento. | `_tap` | Un tocco sbagliato manda un plotone dove non si voleva; non c'è «annulla ultimo ordine». |
| 5 | La selezione passa solo dalle carte o dal tocco su uno stendardo. Niente selezione ad area, niente «tutti quelli dello stesso tipo» con un doppio tocco, niente gruppi salvati. Con più di 6-7 plotoni le carte scorrono di lato. | `_on_card`, `RegCard` | Per «fanti + arcieri a sinistra» servono più tocchi e a volte uno scorrimento mentre il tempo corre. |
| 6 | Il pannello Ordini è una scheda larga 584 × 252 px che copre il basso-sinistra, con quattro schede e fino a sette pulsanti: per un ordine servono apertura, scheda, pulsante (3 tocchi), poi bisogna richiuderlo per vedere il campo. | `_build_fan`, `_fill_orders` | Gli ordini che si danno di più (Carica, Tieni, Formazione) costano tre tocchi e nascondono i plotoni. |
| 7 | Schieramento: ogni plotone si piazza a mano, uno alla volta (scegli la carta, disegna la linea); niente schieramenti pronti, niente «ripristina», niente scambio di due plotoni, nessun indizio sul terreno (alture, boschi) dentro la zona. | `auto_deploy`, `deploy_move`, `top_msg` | Cinque minuti di prova per ottenere una linea classica; chi vuole solo giocare lascia lo schieramento automatico. |
| 8 | Tempo: solo ×1 / ×2 / ×4 e pausa. La pausa permette di dare ordini ma non si vede che si sta «in pausa tattica»; manca un ×0,5 e il rallentatore automatico mentre si dà un ordine. | `_cycle_speed`, `_toggle_pause` | Nelle mischie fitte si decide a vuoto o si arriva in ritardo. |
| 9 | Nessuna scheda di informazione: toccando un plotone (o un nemico) non si leggono abilità, stanchezza, munizioni, ordine in corso, chi lo contrasta. | `RegCard._draw` mostra solo uomini, morale e munizioni | I contrari delle truppe (picche contro cavalli, quadrato) vanno imparati a memoria. |
| 10 | Browser e tastiera: nessun tasto (pausa, scorrimento, rotazione, gruppi), nessun passaggio del mouse, niente tasto destro per ordinare. Il tocco emulato basta per giocare ma è lento. | `project.godot`, `_on_field_input` | Su computer si gioca come su telefono, senza i vantaggi di mouse e tastiera. |

## Proposte, in ordine di valore

### Blocco A — vedere e controllare (il più utile; qualche giorno di lavoro)
1. **Ordini visibili.** Per i plotoni scelti: bandierina di meta con filo che parte dal plotone, freccia rossa verso il bersaglio dell'attacco, scudo per «Tieni», fronte finale disegnato a terra (lo stesso `ghost` dell'anteprima). Per gli altri plotoni solo una traccia sottile. Costo: medio (`battle_view.gd`), nessun rischio per il motore.
2. **Camera intelligente.** Allo schieramento inquadrare i due eserciti (zoom largo, poi si stringe su di noi dopo «Alla battaglia!»); un pulsante «Vista d'insieme» che alterna zoom largo e vista corrente; minimappa con i nemici in rosso e la zona visibile. Costo: piccolo.
3. **Spostarsi con la selezione.** Un dito che parte dal vuoto sposta la visuale; per disegnare la linea si parte da un plotone scelto o dallo stendardo (già oggi `move`), oppure con una breve pressione. Opzione nelle impostazioni («Disegna la linea: trascinando / con pressione lunga») per chi preferisce il comportamento attuale. Costo: piccolo, ma cambia un'abitudine: va provato su telefono.
4. **Selezione migliore.** Doppio tocco su un plotone = tutti quelli dello stesso tipo; trascinamento con pressione lunga sul vuoto = selezione ad area; gruppi salvati (tocco lungo su una carta numerata, tocco per richiamarli; Ctrl+1…9 da tastiera); cerchio sotto i plotoni scelti già c'è. Costo: medio.
5. **Annulla ultimo ordine** (un pulsante accanto a Ordini, valido per i plotoni scelti) e filtro dei tocchi troppo vicini a un bordo o a un gesto di spostamento. Costo: piccolo (il motore ha già `order_*`; basta ricordare lo stato precedente dei plotoni toccati).

### Blocco B — schieramento
6. **Schieramenti pronti**, funzione pura in `BattleSim` (testabile): *Classico* (fanti al centro, tiratori dietro, cavalli sulle ali), *Tenaglia* (cavalli e fanti leggeri avanti sulle ali, picche al centro), *Ala destra / sinistra rinforzata*, *Difesa in profondità* (picche e scudi avanti, riserva dietro, tiratori su un'altura se c'è). Un pulsante «Schieramenti» accanto a «Alla battaglia!» apre una piccola scheda con l'anteprima.
7. **Ripristina e scambia.** «Ripristina» riporta lo schieramento automatico; trascinando una carta su un'altra si scambiano i posti.
8. **Che cosa ho davanti.** La scheda del nemico (già in `_build_foe`) diventa un riquadro con le icone dei suoi reparti e, per i nostri, un indicatore di vantaggio/svantaggio («Cavalli: attenzione alle picche»). Il terreno dentro la zona è evidenziato (alture, boschi, vigne).
9. **Toccare il campo per piazzare.** Con un plotone scelto, un tocco nella zona lo mette lì (oltre alla linea). Costo: piccolo.

### Blocco C — comandare più in fretta
10. **Barra rapida degli ordini.** Cinque pulsanti sempre visibili sopra le carte quando c'è una selezione: Carica, Tieni, Avanza, Ripiega, Formazione (apre una scelta con sette formazioni). Il pannello grande resta per gli ordini rari. Tre tocchi diventano uno. Costo: medio.
11. **Tempo.** ×0,5 in più; «pausa tattica» con fascia ben visibile e comandi attivi; opzione «rallenta a ¼ mentre dai ordini» (parte quando si tocca una carta o si apre un pannello). Costo: piccolo.
12. **Scheda del plotone.** Tocco prolungato su stendardo o carta (o passaggio del mouse) mostra: nome, uomini, morale, stanchezza, munizioni, ordine in corso, abilità e controabilità («ferma i cavalli»). Costo: medio.
13. **Feedback tattile e sonoro.** Vibrazione leggera quando l'ordine parte, suono diverso per muovi/attacca/tieni, avviso quando un reparto sta per rompersi (morale basso) con un tocco sulla scheda che porta la visuale lì.

### Blocco D — browser e computer
14. **Schema mouse + tastiera** attivo se non c'è touch (`DisplayServer.is_touchscreen_available()` falso): clic sinistro seleziona, trascinare sul vuoto = selezione ad area, clic destro = marcia/attacco, trascinare col destro = linea di battaglia, centrale o bordo dello schermo = sposta, rotella = zoom, Q/E ruota, WASD o frecce sposta, Spazio pausa, 1-3 velocità, Ctrl+1…9 gruppi, H tieni, C carica, F formazioni, Esc menu. Passaggio del mouse sopra uno stendardo = scheda del plotone. Costo: medio; non tocca il telefono.
15. **Schermo intero** nel menu delle impostazioni del browser e suggerimento «ruota il telefono» se la finestra è in verticale.

## Come lo suddividerei in PR
1. **Ordini visibili + camera + spostarsi con la selezione** (punti 1, 2, 3, 5): la differenza più sentita.
2. **Schieramento** (6, 7, 8, 9) con test sul motore per gli schieramenti pronti.
3. **Selezione e barra rapida** (4, 10, 11, 12).
4. **Mouse e tastiera per il browser** (14, 15), che riusa selezione, gruppi e barra rapida della PR 3.
Ogni PR aggiunge i testi nelle sei lingue, il test `_tongues` e gli scatti `--hud` prima/dopo.

## Cosa serve da te per decidere
- Il punto 3 cambia un gesto che oggi funziona a modo suo: preferisci il tocco sul vuoto che sposta la visuale (consigliato) o resta com'è con un'impostazione?
- Il punto 11 (rallentatore mentre si danno ordini): acceso di serie o spento?
- Il ×0,5 e la pausa tattica visibile vanno bene per tutti i livelli di difficoltà, o vuoi limitarli alle battaglie rapide e all'addestramento?
