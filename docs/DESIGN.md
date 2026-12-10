# Progetto: perché è fatto così

## Da dove viene
La Compagnia di ventura della Taverna (web, three.js r128, ogni soldato un agente, il giocatore guidava il capitano) non poteva diventare una battaglia a plotoni: il modello era sbagliato, non la potenza. Qui si riparte con un motore nativo (Godot 4.5) e un modello a **plotoni**.

## Battaglia (`BattleSim`)
- Passo fisso di 0,1 s, seme: stessa partenza, stessa battaglia (prove ripetibili; base per la co-op con un telefono che fa da oste).
- **Plotone** (`Regiment`): ancora (centro della prima fila), fronte, file (`width`), ranghi; ogni soldato ha un posto (`slot`) e lo raggiunge. I posti si ricompattano quando cadono gli uomini.
- **Scala**: `max_per_side` nelle impostazioni. Se gli uomini sono di più, ogni figura vale `ratio` uomini; perdite e premi tornano in uomini veri.
- **Mischia** figura contro figura: colpo ogni 1,2–2 s, probabilità da attacco/difesa, **fianco +12%, spalle +25%**, carica (bonus che si spegne contro picche e lance di fronte), altura ±7%, fatica, morale. Le cariche forti respingono.
- **Tiro**: salve con ricarica e frecce contate; la probabilità dipende da densità, distanza, bosco (copertura), formazione larga, armatura meno perforazione, altura.
- **Morale** per plotone: cala per le perdite (più in fretta quando il plotone è già decimato), per i colpi sul fianco e alle spalle, per gli amici in rotta, per la morte del capitano; risale lontano dalla mischia e vicino al capitano (aura +10). Sotto 28 vacilla, sotto 10 va in rotta; può riprendersi.
- **Capitano**: figura unica con guardia. In «comando diretto» si guida col joystick; il grido (ogni 40 s) rianima i plotoni vicini.
- **Fine**: un lato senza plotoni attivi, oppure 70 s senza sangue dopo i primi 150 s, oppure 15 minuti.

## Generale nemico (`AiGeneral`)
| Livello | Nome | Cosa fa |
|---|---|---|
| 0 | Recluta | tutti alla carica |
| 1 | Capitano | linea, arcieri che arretrano dietro i fanti, cavalli sui fianchi, risposta ai cavalli nemici |
| 2 | Veterano | prende l'altura, tiene una riserva, martello e incudine (i cavalli aspettano che i fanti nemici siano impegnati), sceglie i bersagli (vacillanti, impegnati, tiratori) |
| 3 | Maestro di guerra | in più caccia il capitano scoperto |
Misurato dai test: a truppe pari il Veterano batte la Recluta in 5 casi su 6 o più.

## Resa
- Mondo dipinto all'aria aperta, a piena risoluzione: una sola luce per tutto (`air.gdshaderinc`), a due toni morbidi, con cielo, nuvole, monti lontani e foschia che cambiano con l'ora e il tempo. La pixel art resta come finitura facoltativa.
- La scena non deve mai nascondere il gioco: gli alberi spariscono sopra i plotoni, sulla linea di vista e intorno alla compagnia; l'erba si abbassa dove stanno gli uomini; la camera in mappa sale se c'è un monte di mezzo.
- Camera: vicina scende tra gli uomini e apre l'orizzonte, lontana guarda dall'alto. All'inizio di ogni battaglia una carrellata (un tocco la accorcia).
- Niente file di modelli né texture disegnate a mano: tutto in codice, più due immagini generate da `tools/make_textures.py`.
- Soldati: `MultiMesh` per tipo di modello, modelli a blocchi (`MeshKit`), animazione nello shader (passo, affondo, corsa), colore della squadra al posto del magenta. Caduti a terra. Niente file di modelli: tutto in codice.
- Bandiere per plotone, anelli di selezione, frecce in arco, anteprima della linea (quadratini dove staranno gli uomini).

## Menu
Legno scuro e ottone. Dove un disegno metterebbe un'illustrazione c'è il gioco vero: il luogo in 3D dietro il menu, i soldati e i volti dai modelli di battaglia (fotografati una volta in un piccolo studio). Un solo bottone d'ottone per schermata, pagine al posto dello scorrimento.

## Comandi (telefono)
Tocco su un plotone = selezione; tocco sul campo = marcia; trascinare con selezione = **disegnare la linea** (lunghezza = fronte, verso = avanti); tocco su un nemico = attacco. Due dita: spostare, avvicinare, ruotare. Medaglione sinistro = ordini a ventaglio (Carica, Tieni, Corsa, Larga, Tiro libero, Ripiega); medaglione destro = capitano in persona.

## Campagna (`Campaign`)
Mappa 360×360 da rumore con mari e monti, 14 città divise tra 4 regni, signori che pattugliano e assediano, briganti, guerre e paci ogni 9 giorni. La compagnia vive di paghe giornaliere: senza oro diserta. Le **condotte** (contratti) rendono ogni giorno e per ogni nemico battuto, e decidono chi ti è nemico. Scontri tra eserciti del computer risolti al volo; i tuoi sul campo, oppure «lascia fare ai capitani» (simulazione senza grafica).
