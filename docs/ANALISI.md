# Analisi critica (dicembre 2026)

Dove siamo, cosa non funziona ancora e dove lavorare. Scritta dopo la patch «Truppe e capitano».

## Cosa abbiamo
Un mondo grande e bello da guardare, battaglie a blocchi con morale e formazioni, una campagna con
regni, signori, commercio, feudi, clan, leggi, tornei. Tanto, forse troppo.

## Perché sembra ancora fatto a macchina
1. **Larghezza al posto di profondità.** Una trentina di sistemi (banco, gilda, contrabbando,
   fondaci, persuasione, leggi, matrimoni...) e quasi nessuno si lega agli altri. Ogni sistema
   è una pagina con dei numeri: il giocatore non li sente nelle sue scelte. I giochi del genere
   che funzionano hanno un nucleo stretto e profondo (compagnia + battaglia) e il resto lo serve.
2. **Effetti invisibili.** «+3% a colpire», «+5 morale»: numeri che non si vedono mai accadere.
   Un talento deve cambiare cosa fai (un grado di truppe nuovo, più uomini, un ordine nuovo),
   non solo una percentuale. La patch Truppe va in questa direzione; il resto va rivisto così.
3. **Nessuna storia, nessun volto.** I signori hanno nomi generati e dialoghi a modello; gli eventi
   hanno tutti la stessa voce. Mancano personaggi scritti a mano con un carattere e conseguenze che
   tornano dopo giorni.
4. **La prima ora non ha una strada.** Si parte, si vede tutto, non si sa cosa fare. Serve una
   catena di primi obiettivi (venti uomini, il primo covo, la prima condotta, il primo castello).
5. **La battaglia non ha peso fisico.** Con pochi uomini ogni colpo dovrebbe sentirsi: urti,
   cadute, suoni, il capitano che grida, la camera che segue la carica.
6. **Identità visiva presa in prestito.** Ottone, pergamene e ingranaggi sono l'estetica generica
   del fantasy da telefono. Il nostro tema è unico: le compagnie di ventura del Quattrocento
   italiano. Lì c'è un'identità che nessuno usa: gli affreschi di battaglia del primo
   Rinascimento (lance a raggiera, gualdrappe a colori pieni, cavalli tondi, aranceti sullo
   sfondo), l'araldica dei comuni, le mappe a volo d'uccello delle città, i codici miniati.
7. **Bilanciamento mai giocato.** I numeri sono stati scelti, non provati. Servono simulazioni
   automatiche (cento campagne di sessanta giorni) che misurino oro, uomini e livelli nel tempo.
8. **Salvataggi che si rompono a ogni patch.** Va bene ora, non quando qualcuno gioca davvero:
   da qui in avanti servono conversioni.

## Dove lavorare (in ordine)
1. **Nucleo**: congelare i sistemi nuovi; la campagna gira attorno a compagnia, condotte e battaglie.
   Nascondere o fondere ciò che non serve al nucleo (banco e fondaci nel mercante, leggi nel regno).
2. **Prima ora**: catena di obiettivi guidati, con ricompense che insegnano i sistemi uno alla volta.
3. **Uomini con un nome**: dal terzo grado in su i veterani hanno nome, tratti e storia; muoiono
   per davvero. È il cuore emotivo dei giochi di compagnie mercenarie.
4. **Battaglia che si sente**: reazioni ai colpi, suoni per arma, carica con rallentamento, bandiere
   che cadono, ordini a voce. Schede dei blocchi leggibili.
5. **Direzione artistica**: una tavola di riferimento dagli affreschi e dalle miniature del
   Quattrocento; ridisegnare HUD, icone e figure con quella palette (ocra, cinabro, verde rame,
   azzurrite, oro a foglia) al posto del fantasy generico.
6. **Scrittura**: venti eventi e otto compagni scritti a mano, con scelte che tornano.
7. **Bilanciamento**: un banco di prova automatico in `tests/` per le curve di oro e uomini.
8. **Prestazioni**: tetto di triangoli e chiamate per il telefono, misurato sul Pixel 8.

## La patch «Truppe e capitano» (fatta)
- La compagnia parte con 15 uomini; il tetto cresce con il livello del capitano, i talenti di
  Condotta e il rango del clan. Bande, signori e guarnigioni sono in scala.
- Albero a cinque gradi con rami: Reclute → Milizia o Arcieri → Lancieri, Spadaccini,
  Cavalleggeri, Balestrieri → Picchieri, Alabardieri, Rotellieri, Pavesari, Cavalieri → Gendarmi.
  Gli uomini accumulano punti di addestramento (battaglie, esercizi) e si promuovono pochi alla
  volta; il quarto e il quinto grado li apre il capitano.
- In battaglia gli uomini si raccolgono per tipo: fanteria, tiratori, cavalleria (blocchi misti
  con statistiche medie; le perdite tornano alle pile giuste).
- Talenti: un punto a livello in quattro rami; ogni talento è letto dal gioco.
