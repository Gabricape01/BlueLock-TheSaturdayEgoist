## V9.7.2 · Revisione locale del capitolo 06
Aprire project.godot, premere F5 e scegliere Test capitoli → 06 → Capitolo completo. Solo selezione salta le tre scene. Zoom + mostra la tavola. Le scelte di prova sono isolate dalla campagna.
Sei tavole narrative attive, Noa con capelli chiari, incontro con Kaiser, Kaiser Impact, consiglio di Noa, cinque colloqui e verdetti per club ed esito. Shader monocromatico sulle tavole del capitolo 06. Grise viene composto con gli sprite della campagna nei colloqui. Gli stemmi dell’interfaccia sono monogrammi originali. Revisione 2. Gli scudetti sono sovrapposti alle quattro divise con ricamo e alla maglia di Noa anche nello zoom. La giacca di Loki è priva di ricamo. Le decorazioni a parete e le immagini sorgente sono invariate. Esportazione locale bloccata dai template mancanti e dalla configurazione Android incompleta.
Il salvataggio 9.7.1 riparte dall’inizio della scena parlata riscritta, mantenendo le scelte confermate. Modelli animati ripristinati dalla build validata V9.6.1. Nessuna modifica al motore.
Godot 4.8 locale, 32/32 suite superate, 822 controlli capitolo 06, 1095 PASS football. Il test degli input ripristina il gioco dopo il tocco su Pausa prima di simulare il mouse. Tutti i controlli originali restano attivi. Catture software 1280×720 mediante tests/render_nel_review.gd e tests/render_review_story.gd, rispettivamente user://review e user://reviewstory. Esiti controllati. Avviso cache shader non scrivibile durante il rendering. Nessuna verifica su dispositivo o build esportata. Per compilare seguire la sezione Avvio. CI di riferimento [V9.7.1](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49762698035).

---

## Osservazioni storiche sullo ZIP prima delle correzioni
# The Saturday Egoist · Revisione prima della pubblicazione
Confronto fra ZIP 9.7, sceneggiatura V9 (prima stesura), 33 WebP narrativi in art/ch00–06 incluse sei varianti, cinque PNG dei colloqui e sette tavole esterne della lega. Controllo visivo delle composizioni e riscontro nel codice. Non è un confronto pixel per pixel né una certificazione di fedeltà al manga.

## Capitolo 06 · priorità alta
- Le sei scene WebP hanno due esportazioni ciascuna. In 04_noa.webp Noa è moro, in 04_noa(1).webp ha capelli chiari e uno stemma. Usare la seconda per continuità con il colloquio. Le altre cinque coppie sembrano equivalenti per composizione. Conservate entrambe nello ZIP per la revisione.
- Nessuna delle sei tavole è collegata al flusso narrativo 9.7.1. Il gioco passa dal briefing al ricordo del sabato e al provino. A pp. 10–11 il PDF prevede l’ingresso di Kaiser, il tiro, la spiegazione di Isagi e il consiglio di Noa. Anche le reazioni finali attuali sono di Rin/Ego e non variano per club. Non forzare le tavole su battute estranee.
- 01 mostra cinque schermi ma gli emblemi sono astratti. 02 rende bene le rose, ma non mostra chiaramente la divisa del club. 03 mostra l'impatto, non la rete che si gonfia. 05 mette i due faccia a faccia senza gli osservatori identificabili o la distanza di campo descritta. 06 è un'azione generica senza il numero 9 visibile. I sei soggetti hanno accenti ciano, in contrasto con i cinque colloqui in bianco e nero.
- Paris X Gen è associato a talento e competizione nel PDF, a velocità decisionale nel gioco. Va scelta la formulazione prima di allineare la regia.

## Colloqui integrati
I cinque PNG originali sono conservati a 1672 × 941, senza ritagli. La scena si apre anche a pieno schermo tramite VIGNETTA +. Il disegno appare sia nella domanda sia nella risposta. I Master rimangono indicati per ruolo come nel gioco ricevuto.
- Grise ha capelli scuri e occhiali in tutti e cinque. Rispetto a 05_confronto i capelli sono più lisci e a ciocche appuntite. A Parigi è quasi di spalle, quindi il viso è poco verificabile. Nessun errore anatomico macroscopico confermato. La mano protesa del Barcha ha cinque dita, con forte scorcio.
- Barcha ha un veliero sul muro e un diverso scudetto sul petto e nella tavola di allenamento. München usa una spada senza le iniziali BM del montaggio. Il simbolo di Parigi è semplificato rispetto all'arena. Ubers e Manshine mantengono le insegne più leggibili. La fascia di Snuffy scende sugli occhi nella tavola di gruppo ma non nel colloquio.
- Le sette immagini esterne (Ego, cinque Master e cinque ambienti) sono riferimenti, non incluse nel pacchetto. Il montaggio di Parigi mostra già il ragazzo con gli occhiali in divisa. Evitare di anticiparlo come tesserato prima della scelta.

## Capitoli precedenti e finale
- 00: nel telefono compare «Candidato n. 9» anziché «009». Il marchio è sul display, il riflesso nelle lenti è poco leggibile. 07 e 08 sono inquadrature molto simili della navetta. Il 9 sulla divisa è invece corretto.
- 01: sirena e confronto coerenti. Il display segna 02:00, mentre la prova interattiva ha un timer decisamente più breve. Chiarire se sono fasi diverse.
- 02: i due terzetti sono leggibili. Nella triangolazione le frecce sostituiscono il motivo dei pezzi di puzzle del PDF.
- 03: 01_tiro_diretto mostra prima il tiro immediato e poi il controllo, in ordine inverso a p. 7. Il diagramma confronta correttamente le due soluzioni. Il capitolo riusa l'occasione persa del prologo e non ha un panel dedicato al portiere olografico.
- 04: lavagna e primo piano doppio coerenti. Il punto cieco è ripreso in obliquo, non esattamente dall'alto. L'arco indica il movimento di Grise.
- 05: numero 9, tunnel e stadio coerenti. In 02_controllo Ego appare su un monitor davanti a Grise e Anri, invece di essere ripreso fisicamente alla console. È una variante di regia.
- 07: manca una cartella di tavole dedicate. Il finale usa immagini condivise e interfaccia. Non ci sono cinque illustrazioni individuali da verificare.
- La palette storica usa accenti azzurri e il rosso della sirena. Se il vincolo monocromatico si applica a tutto il gioco, serve una revisione globale separata.

## Verifica
Godot 4.8 headless. Superati test_ch06 (756 controlli), test_adventure, test_ch05 e test_story_content. Nessuna prova fisica Android o controllo grafico di una build esportata. Il progetto mantiene la versione 9.7.1 in attesa di pubblicazione. Gli audio sono rigenerati dallo script incluso.
