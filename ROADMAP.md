# Roadmap — The Saturday Egoist
Aggiornata il 16/12/2026. Baseline verificata: V9.6.1, [CI #258](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49755603077).
**Legenda:** sviluppato = presente nel ramo attuale e validato dalle suite applicabili; parziale = prototipo non definitivo; pianificato = non implementato nel nuovo motore. I test CI non sostituiscono prove fisiche su smartphone. Il percorso HTML 2.9/5.0 rimane riferimento narrativo; le modifiche Godot non lo sovrascrivono.


## V9.17.1 · Duello diviso sopra/sotto (sviluppata, CI da verificare)
Duello in verticale: metà in basso giocatore 1, metà in alto capovolta giocatore 2 (uno di fronte all'altro). Gate: test_endless_duel 43 PASS, catture duello 720×1280. Da fare: prova su Android con due persone.

## V9.17.0 · Ritmo: Infinito e Duello (sviluppata, CI da verificare)
Modalità Infinita (tessere generate senza fine, velocità sempre crescente, livelli ogni 32 battiti, primo errore = fine, classifica 10 corse con nome, musica in loop) e Duello a schermo diviso per 2 giocatori sui 4 brani extra. Gate: test_endless_duel (endless 12 minuti senza errori, max 2 tessere per riga, ≤6,7 tessere/s, velocità monotona, classifica, duello vincitore/pareggio, menu), test_minigames 261, 25 catture minigiochi. Da fare: prova su Android (tocchi di due giocatori insieme, loop musicale a orecchio, taratura curva di velocità).

## V9.16.0 · App pulita e build release (sviluppata, CI da verificare)
Rimossi QTE, Ego Striker/tiro disegnato, Allenamento e motore calcio 3D; menu senza strumenti di debug; export release. Gate: test_minigames 261 PASS, test_story_rhythm 62, test_rhythm_match 69, suite capitoli verdi. Da fare: prova su Android (installazione sopra la V9.15, menu, storia completa). Il backlog Score! Hero / draw-to-pass sotto è chiuso per scelta di Gabri (17/12: tutto a Ritmo).

## V9.15.0 · Ritmo: 4 livelli extra (sviluppata, CI da verificare)
4 brani fuori dalla storia (132-150 BPM, Normale 4,3-5,3 tessere/s, solo singole e doppie, max 2 dita), musiche proprie, stelle e classifica. Gate: test_minigames 311 PASS, 20 catture minigiochi. Da fare: prova su Android, taratura velocità dopo la prova.

## V9.14.0 · Serie più lunghe e timing sul bordo basso (sviluppata, CI da verificare)
Serie ×1,5 (cap. 00 15-18 … cap. 07 50-53), brani 81-142 s, PERFETTO sul bordo basso, BUONO poco prima o fino a metà tessera, stelle ricalcolate. Gate: test_minigames 257 PASS, test_rhythm_match 69, test_story_rhythm 62. Da fare: prova su Android.

## V9.13.0 · Ritmo più veloce e timing sulla linea (sviluppata, CI da verificare)
Velocità crescente nel brano e tra capitoli (Normale: da 1,6→1,3 s di corsia nel cap. 00 a 1,1→0,8 s nel cap. 07, minimo 0,62 s), righe da mezzo battito nelle fasi avanzate, PERFETTO a metà tessera, scatto anticipabile, melodia propria di ogni brano dalla fase 2, fasi allineate alle battute, soglie stelle più alte. Gate: test_minigames 252 PASS, test_rhythm_match 69, test_story_rhythm 62. Da fare: prova su Android, taratura velocità/stelle dopo la prova, verifica a orecchio delle musiche.

## V9.12.0 · Ritmo come Piano Tiles (sviluppata, CI da verificare)
Tessere a righe attaccate e simmetriche su colonne piene, una velocità per brano, massimo due dita (tenute solo ai lati), serie da 10-15 / 20-25 / 30-35 (Rin il massimo), una riga vuota tra le serie, brani da 61 a 145 s, musica rigenerata, stelle a punteggio (quota del punteggio perfetto). Gate: test_minigames 245 PASS, test_story_rhythm 62, test_rhythm_match 69, 17 + 13 + 9 catture. Da fare: prova su Android, taratura serie/stelle dopo la prova.

## V9.11.0 · Menu manga e classifica Ritmo (sviluppata, CI da verificare)
Stile unico per le schermate di menu, Impostazioni ampliate, classifica personale del Ritmo per traccia e livello, rimossa l'esplorazione del Blocco 09 (corridoio, stanze, prove facoltative), busti NEL ridotti. Da fare: prova su Android, eventuale restyling delle schermate in partita (Ritmo, QTE) con lo stesso linguaggio.

## V9.10.2 · Finale: rivelazione della maglia (sviluppata, CI da verificare)
Pacchetto Secret Santa animato, maglia «GRISE» 09 in primo piano, stinger di rivelazione. Da fare: immagine definitiva della maglia (facoltativa), prova su Android.

## V9.10.1 · Capitoli 06-07: tavole e sprite NEL (sviluppata, CI da verificare)
Cap. 07 su tavole + visual novel in bianco e nero, tavole del 06 nel flusso dei dialoghi, pose multiple per Kaiser, Noa e Master. Arte di Gabri integrata (60 pose NEL, 10 tavole, 5 sfondi). Da fare: prova su Android.

## V9.10.0 · Ritmo stile Piano Tiles (sviluppata, CI da verificare)
Quattro colonne con tessere lunghe e strette stile Piano Tiles al posto dei cerchi, grafica uguale al Ritmo V9.9.9, tocco a vuoto = errore. Difficoltà dalla lunghezza delle serie (un errore annulla la serie), crescente dal cap. 00 al cap. 06, cap. 07 di riferimento. Tiro caricato solo nelle colonne esterne con multi-touch corretto, anteprima 3 s, ripresa 3-2-1, stelle ricalibrate per livello. Musica: genere e melodia propri per brano, arrangiamenti dedicati per le partite. versionCode crescente in CI. Gate: test_minigames 235 PASS, test_rhythm_match 69 PASS, 17 + 13 + 9 catture. Da fare: prova su Android; due nuove meccaniche (in discussione); firma stabile definitiva con il secret del keystore.

## V9.9.9 · Ritmo verticale a tre colonne (sviluppata, CI da verificare)
Ritmo in portrait con tre colonne e fasce di tocco intere, finestre più larghe, brani rigenerati meno fitti (Normale ≤ 2 note/s nei tre brani principali), un BPM per brano. Nuove note doppie su ogni coppia di colonne e scatti (note lunghe su due colonne). Tolti dribbling, cambi di BPM, inversioni, scivolata e note fantasma. Fix: la colonna marcata copre davvero le note. Gate: test_minigames 194 PASS, test_story_rhythm 62 PASS, test_rhythm_match 68 PASS, 15 + 13 + 9 catture. Da fare: prova su Android (rotazione, tocchi a tre fasce), taratura difficoltà dopo la prova.

## V9.9.8 · Nuovo copione narrativo (sviluppata, CI da verificare)
Scene, richiami, colloqui dei club e finale per club dal Copione V9.9.8. Dettagli in CHANGELOG.md.

## V9.9.3-match · Partita a ritmo (sperimentale, CI da verificare)
Brano = partita: azioni attacco/difesa, gol a soglia, contropiede, gol in Flow, rigori. Solo nel menu Minigiochi. Gate: test_rhythm_match 68 PASS, 9 catture, APK in CI. Da decidere dopo prova su Android: tenerla e collegarla alle partite dei cap. 02, 05, 06, 07 nella storia, taratura soglie.

## V9.9.8 · Dribbling e tiro caricato (sviluppata, CI da verificare)
- Fatto: note drib (scia da seguire col pollice) e charge (rilascio giudicato) in rhythm.gd; finte e frasi da ripetere tolte dai brani.
- Da verificare su telefono: tolleranza della scia e finestra del rilascio.

## V9.9.5 · Musica epica e capitoli più vari (sviluppata, CI da verificare)
Stile orchestrale con tensione crescente su tutti i brani, generatore a frasi con vocabolario per capitolo, fasi firma per ogni capitolo e club, brani più lunghi. Da fare: ascolto e prova su Android, eventuale sostituzione con brani CC-BY reali (ambiente con opengameart.org creato per le prossime sessioni).

## V9.9.3 · Storia tutta a Ritmo (sviluppata, CI da verificare)
Brani per cap. 00–07 (5 club + Kaiser nel 06), sblocco con 2 stelle, livello minimo crescente (Normale dal 04, World Class nel finale), abilità Ego con XP, selettore brani. Gate: test_story_rhythm 56 PASS, test_adventure 105, 11 catture storia. Da fare: brani scelti da Gabri al posto dei segnaposto, prova su Android, bilanciamento soglie XP delle abilità, QTE da rifare.

## V9.9.2 · Ritmo: nuove regole (sviluppata, CI da verificare)
Catene, falli, muro, cambio BPM, boss che ruba la combo, sfide per la terza stella, classifica personale. Gate: test_minigames 146 PASS, 14 catture. Prossimo: tutta la storia a Ritmo (tracce cap. 00, 02, 04, 06, 07), sblocco con 2 stelle, livello minimo crescente, abilità Ego.

## V9.9.1 · Ritmo: musiche nuove e World Class (sviluppata, CI da verificare)
Tre brani originali di stile diverso, quarto livello World Class. Gate: test_minigames 129 PASS, 11 catture, APK in CI. Da fare: ascolto e prova su Android.

## V9.9.0 · Minigiochi dentro la storia (sviluppata, CI da verificare)
Ritmo nei cap. 01, 03, 05; Ego Striker come tiro finale nei cap. 01 e 03; stelle → XP e Flow; corridoio facoltativo dietro la schermata "Prossima prova". Gate: test_adventure 99 PASS, 7 catture storia. Da fare: QTE rifatto e inserito (cap. 02, 04, 06), prova su Android, bilanciamento dei livelli Ego Striker scelti per la storia.

## V9.8.2 · Ego Striker: pressing, movimenti, portiere, piazzati (sviluppata, CI da verificare)
Rallentatore tolto, scritte e vibrazione su gol e contatti, pressing con scivolata, uscita bassa del portiere, respinte, dai-e-vai/sovrapposizioni/tagli, punizione con barriera e calcio d'angolo. Gate: test_hero 100 PASS, 10 catture, APK in CI. Da fare: prova su Android, inserimento di Ego Striker nei capitoli della storia.

## V9.8.1 · Ego Striker: lunghezza del tratto, tiro verso porta, AI (sviluppata, CI da verificare)
Potenza dalla lunghezza, palla alta automatica, tiro solo entro 25 m con porta davanti, curva unica fisica, portiere che chiude l'angolo e si tuffa, inserimenti in area. Gate: test_hero 85 PASS, catture controllate, APK in CI. Da fare: prova su Android.

## V9.8.0 · Ego Striker, tiro disegnato stile Score! Hero (sviluppata, CI da verificare)
Palla che segue la linea, forza dalla velocità dello swipe, palla alta, aggancio al compagno, colpi di prima con rallentatore, mappa di 10 livelli a 3 stelle, riavvolgimenti limitati. Gate: test_hero 75 PASS, 7 catture controllate, APK debug in CI. Da fare: taratura soglie swipe su Android reale, livelli per i capitoli 02–07, inserimento nei capitoli della storia, musica e difficoltà del Ritmo.

## V9.7.8 · Ritmo: finale con tutte le meccaniche (sviluppata, CI da verificare)
Cambio lato rimosso. Il finale di ogni traccia combina tutti i comandi. Gate: test_minigames 121 PASS, 11 catture.

## V9.7.7 · Ritmo v3 (sviluppata, CI da verificare)
Livelli Facile/Normale/Egoist, barra Pressione, musica originale a strati, Marcatura, Cambio lato, Inversione. Gate: test_minigames 118 PASS, 11 catture controllate, APK debug in CI. Da fare: prova su Android reale (latenza musica, trascinamento), ridisegno del QTE.

## V9.7.6 · Ritmo v2 (sviluppata, CI da verificare)
Grafica nuova, fasi progressive con scivolata, doppio, tiro, Flow e duello; tracce 66–96 s. Gate: test_minigames 92 PASS, 9 catture controllate, APK debug in CI. Da fare: prova su Android reale, ridisegno completo del QTE.

## V9.7.5 · Minigiochi Ritmo e QTE (sviluppata, CI da verificare)
Menu principale → Minigiochi: Tiro disegnato, Ritmo (3 tracce) e QTE (5 pacchetti) provabili singolarmente, fuori dalla campagna. Piano: alternare nei capitoli tiro disegnato, ritmo e QTE.
Gate: tests/test_minigames.gd 81 PASS, regressioni invariate, 7 catture controllate, APK debug in CI. Da fare: inserimento nella sequenza dei capitoli, QTE dentro la partita 4v4, calibrazione audio e multitouch su Android reale.

## V9.7.4 · Scouting, asta e sfida conclusiva (capitolo 06)

Dopo il provino la conferma porta al **Mercato**: scouting (interesse dei cinque club in base a esito, prove vinte, intesa, rivalità, controllo e club provato), asta in tre round (si spinge su Ingaggio, Minuti da titolare o Libertà di tiro; i club rilanciano di più dove sono forti), offerte ordinate per valore, scelta del club con cui firmare e sfida conclusiva (Chemical Reaction, scenario 10) con la maglia scelta. Il club firmato compare in contratto e carta giocatore. Logica deterministica e senza casualità in story/nel_market.gd; avanzamento salvato in flags.nel_market e ripreso da autosave e salvataggio manuale. La ricompensa del provino resta assegnata una sola volta; la sfida aggiunge +25 XP (vinta) o +10 XP (persa) e non blocca la storia. Nessuna modifica a fisica, motore o capitoli 00–05/07.
Test: nuova suite tests/test_ch06_market.gd (274 controlli headless: logica, interfaccia, salvataggio, ripresa, abbandono del duello, QA), test_ch06 943 controlli, test_adventure, test_story_pair, test_story_content, test_visual, test_immersion, test_polish, test_balance e test_ch05 superati con Godot 4.6 locale. Nessuna cattura grafica nuova, nessun test su dispositivo, CI e build Android/Windows da verificare. tests/validate_assets.py termina con KeyError 'skins' anche senza queste modifiche (da indagare). Non implementati: arte dedicata e dialoghi parlati per asta e offerte, bilanciamento su dispositivo.

## V9.7.3 · Dialoghi della Neo Egoist League

Test capitoli → 06 → Capitolo completo. Le battute usano lo sfondo e gli sprite separati dei capitoli precedenti. Vignetta + apre la tavola corrispondente. Il Kaiser Impact appare durante la narrazione fuori campo. Solo selezione permette di provare i cinque colloqui. I sei nuovi personaggi hanno una posa ciascuno, separata dalla galleria delle 100 pose.
Verifica locale con Godot 4.8, 32 suite superate e 943 controlli del capitolo. La CI produce 17 schermate controllate e le build debug Android e Windows. Per la prova su dispositivo resta da verificare la leggibilità dei testi. [CI precedente](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49810652706).

## V9.7.2 · Revisione locale del capitolo 06
Aprire project.godot, premere F5 e scegliere Test capitoli → 06 → Capitolo completo. Solo selezione salta le tre scene. Zoom + mostra la tavola. Le scelte di prova sono isolate dalla campagna.
Sei tavole narrative attive, Noa con capelli chiari, incontro con Kaiser, Kaiser Impact, consiglio di Noa, cinque colloqui e verdetti per club ed esito. Shader monocromatico sulle tavole del capitolo 06. Grise viene composto con gli sprite della campagna nei colloqui. Gli stemmi dell’interfaccia sono monogrammi originali. Revisione 2. Gli scudetti sono sovrapposti alle quattro divise con ricamo e alla maglia di Noa anche nello zoom. La giacca di Loki è priva di ricamo. Le decorazioni a parete e le immagini sorgente sono invariate. Esportazione locale bloccata dai template mancanti e dalla configurazione Android incompleta.
Il salvataggio 9.7.1 riparte dall’inizio della scena parlata riscritta, mantenendo le scelte confermate. Modelli animati ripristinati dalla build validata V9.6.1. Nessuna modifica al motore.
Godot 4.8 locale, 32/32 suite superate, 822 controlli capitolo 06, 1095 PASS football. Il test degli input ripristina il gioco dopo il tocco su Pausa prima di simulare il mouse. Tutti i controlli originali restano attivi. Catture software 1280×720 mediante tests/render_nel_review.gd e tests/render_review_story.gd, rispettivamente user://review e user://reviewstory. Esiti controllati. Avviso cache shader non scrivibile durante il rendering. Nessuna verifica su dispositivo o build esportata. Per compilare seguire la sezione Avvio. CI di riferimento [V9.7.1](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49762698035).

## V9.7 • Neo Egoist League
- **V9.7.1 — implementata, verifica CI in corso:** cinque club selezionabili, dieci rami di colloquio dei Master originali, checkpoint automatico/manuale, ricongiungimento al blocco e provino esistente; Test capitoli 00–06 isolato. Gate: 646 verifiche locali dedicate, regressione capitoli/football, screenshot effettivi e test da pack Windows/Android in CI.
- **V9.7.2 — completata (in main):** regia e asset specifici del capitolo 06, revisione locale.
- **V9.7.3 — dialoghi:** dialoghi a strati in stile visual novel per il capitolo 06 e le cinque interviste dei Master; aggiunto art/ch06/nel_cast.png.
- **V9.7.4 — sviluppata, CI da verificare:** scouting, asta, offerte, firma e sfida conclusiva (UI placeholder, senza arte dedicata). Restano arte/dialoghi dedicati e bilanciamento su dispositivo.
- **V9.8 — pianificata:** rifinitura del capitolo 07, contratto, regalo e verifica completa.
- Nessuna modifica alla fisica o ai capitoli 00–05/07 nella V9.7.1. La scelta del Master è una preferenza narrativa persistente, non una nuova abilità di campo. Test Android fisico non eseguito.

## V8.0 • build di prova

APK Android ARM64 firmato per test ed EXE Windows x64 con dati incorporati. Prossimo collaudo su dispositivo fisico. Verificare installazione pulita, lettura dei dialoghi, gesto ai bordi del campo, volume, ripresa dopo sospensione, contratto e salvataggio PNG fino al regalo. Prima di distribuire aggiornamenti predisporre una firma stabile. Modelli e animazioni in pausa.

## V7.4 • espressioni e ritmo

Dialoghi con richiami alle scelte, nove primi piani, tema originale e difficoltà adattiva. Restano da verificare su dispositivo il ritaglio dei volti, il volume fra storia e campo, i salvataggi su Android e il percorso completo fino al regalo. Per gli altri interlocutori restano le illustrazioni precedenti. Animazioni 3D in pausa.

## V7.3 • esplorazione e gioco sul campo
Otto interni illustrati con movimento 2D, incontri e postazioni. Scatti laterali con e senza palla in campagna, contrasti, replay e inserti brevi. Prove differenziate, firma e due ricordi esportabili. Restano aperti il collaudo grafico, l’accesso ai PNG su Android, la prova completa del regalo e il bilanciamento su dispositivo. La personalizzazione anatomica resta in pausa.

## V7.2 • prima integrazione visiva
Menu, dialoghi, blocco e stanze, inserti manga, risultati e finale usano le tavole offline. Il campo usa la camera di campagna, il punteggio dinamico e una freccia sul gesto. Restano da verificare la leggibilità con rendering, le prove su telefono, l’esplorazione interna e i ritratti individuali. Modelli e animazioni congelati.

## V7.1 • ampliamento narrativo
24 scene, tre decisioni per capitolo, sei consegne opzionali e reazioni agli esiti. Riferimenti a sfondi, inserti e ritratti predisposti. Restano da produrre e verificare la grafica e le build di destinazione.

## V7.0 • prima campagna
Percorso in otto episodi dalla convocazione al regalo. Il menu collega allenamento e storia, le stanze hanno interazioni, il profilo raccoglie progressi, le scelte influenzano la prova. Salvataggi separati, 3v3 e 4v4 integrati, 2v2 offensivo. Restano da sviluppare dialoghi estesi, illustrazioni, stanze percorribili, duelli e smarcamenti sul campo, premio grafico, bilanciamento e collaudo umano. Motion Lab congelato. I criteri storici sotto rimangono il riferimento per la versione completa.

## Cronologia tecnica
| Versione | Stato | Risultato |
|---|---|---|
| 5.1–5.1.1 | Sviluppato | Prototipo 12 scenari, 4 difficoltà, CI ed export |
| 5.2 | Sviluppato | Hero, orbit/zoom/pan, touch e mouse |
| 5.3 | Sviluppato | Stabilizzazione fisica, suite estesa, anteprima fisica intermedia |
| 5.4–5.4.1 | Sviluppato | IA tattica, marcatura, separazione, ricerca vincibilità |
| 5.5–5.5.1 | Sviluppato | Curve, contatti continui, ricezione e controllo |
| 5.5.2 | Sviluppato | Gesto unico, forza automatica, tratto originale e fit della traiettoria |
| 5.5.3–5.5.4 | Sviluppato | Calcio di prima, prese/respinte, ricezioni veloci e maggiore spin |
| 5.6–5.6.1 | Parziale | Sette modelli 3D pesati, toon, sei clip, cinque morph facciali |
| 5.6.2–5.6.3 | Parziale, percorso artistico | Concept approvati e kit Isagi; generazione gratuita da completare, nessun asset finale integrato |
| 5.7–5.7.1 | Sviluppato | Arena, erba, materiali, luci, schermi, reti e MSAA 2x |
| 5.8 | Sviluppato | Regia per passaggio, tiro, curva e gol |
| 5.8.1 | Sviluppato | Replay isolato, 3 angoli, 3 velocità |
| 5.9 | Sviluppato | Scenario Lab, 7 posizioni fisse e libreria locale |
| 5.9.1 | Sviluppato, bilanciamento aperto | Flow e abilità iniziali, aure, rewind |
| 5.9.2 | Sviluppato | HUD, menu pausa, esiti, scheda giocatore |
| 5.9.3 | Sviluppato | Audio originale, mixer, cue replay e correzione catture esiti |

## Sequenza di lavoro e criteri di accettazione
| Versione | Stato | Obiettivo e gate |
|---|---|---|
| 5.9.4 Match Engine | Sviluppato, CI completata | Sequenze di azioni, punteggio persistente, turni, condizioni di vittoria/sconfitta/pareggio, statistiche; niente doppio conteggio con replay/rewind; reset e ripresa |
| 5.9.5 Difesa | Sviluppato, CI completata | Possesso avversario, lettura linee, movimento/intercetto/contrasto e parata; successo ed errore senza automatismi; test attacco/difesa |
| 5.9.6 3v3 | Sviluppato, CI completata | Team Grise contro Team Rin, regole e roster espliciti, partita completa con azioni offensive/difensive, esiti multipli |
| 5.9.7 4v4 | Implementazione iniziale, CI da verificare | Roster e posizioni variabili, IA/contatti/telecamera/editor senza assunzione di sette giocatori fissi |
| 5.9.8 Bilanciamento | Pianificato | Verifica vincibilità, difficoltà progressiva, Flow, traiettorie estreme, ricezioni, difesa, retry, prove umane |
| 5.9.9 Menu | Pianificato | Nuova/continua, allenamento, sfide, profilo, impostazioni; editor separato da modalità regalo |
| 5.10.0 Motion Lab | Implementato in debug, prova su telefono aperta | Ispezionare 8 GLB, appoggi e pesi, confrontare Grise su 6 clip e tornare alla pausa senza cambiare la simulazione |
| 5.10.1+ Personaggi | Pianificato, dipende asset | Isagi master, tutti gli altri incluso Grise da riferimento approvato; GLB ottimizzati, rig e blend shapes, licenze gratuite |
| 5.11 Animazioni | Pianificato | Piede-palla sincronizzati, corsa, stop, tiro, contrasti, tuffi, celebrazioni, cutscene Flow |
| 6.0 Vertical slice | Pianificato | Partita completa rifinita, APK offline, touch e performance su Android reale, nessun blocco, feedback umano |
| 6.1 Campagna | Pianificato | Portare capitoli e checkpoint dalla storia originale al motore Godot senza perdere scelte |
| 6.2 Dialoghi/cutscene | Pianificato | Regia manga, rami con effetti e rientro, briefing, inserti abilità |
| 6.3 Progressione | Pianificato | XP, livelli, armi, inventario, legami, missioni, extra, ricompense uniche |
| 7.0 Regalo completo | Pianificato | Otto capitoli, cinque club, Kaiser, rivelazione, due PNG finali, end-to-end offline |

## Backlog narrativo da preservare (roadmap originale 2.9)
Requisiti originali. La prima campagna ne copre solo una parte.
| Capitolo | Requisiti originali |
|---|---|
| 00 Invito | Menu, porte, dialogo con Ego, reazioni Isagi/Rin e scelte |
| 01 Entrance Exam | Gabbia, tre partenze (Grise in possesso, libera con Isagi, primo tiro Rin), vantaggi, timer, rivincita, ripresa |
| 02 First Selection | Analisi arma, Isagi, sfide, 3v3, sblocco Direct Shot |
| 03 Second Selection | Swipe Shot contro Blue Lock Man, sette gol, lettura corsie Rin, assistenza, Two-Foot Evolution |
| 04 Third Selection | Quesiti tattici, 2v2, passaggio/smarcamento/ritorno/tiro, recupero errore |
| 05 U-20 | Tunnel, stadio, 3–3, smarcamento/ricezione/tiro decisivo, checkpoint |
| 06 Neo Egoist League | Questionario, cinque prove (Bastard München, Manshine, Barcha, Ubers, Paris X Gen), scouting, offerte, club, Kaiser, Absolute Flow |
| 07 Ingaggio | Colloquio, trasmissione, riepilogo, titoli, rivelazione del regalo e due PNG |
Extra: area libera con stanze, missioni, legami e dossier IT–01; Chemical Formula, Blindside Lab, tutorial, allenamenti; Goal Barrage e altre armi, preferenze, effetti ridotti. Dialoghi a schermo. Nuovo controllo gestuale sostituisce la precedente proposta joystick durante le partite; verificare il caso Entrance Exam. Il supporto iOS era nel piano originale, ma oggi il target tecnico è Android e Windows; iOS resta da valutare, non promesso. Migrazione dei salvataggi HTML e compatibilità checkpoint da progettare.

## Nota V5.9.4
Sei turni offensivi con punti rivali simulati, conferma esplicita, statistiche e checkpoint a inizio turno. Difesa e partite 3v3/4v4 restano versioni successive; il collaudo del ramo 5.9.4 è completato (run 48966880949).

## Nota V5.9.5
Tre prove difensive selezionabili: filtrante di Rin, conduzione di Barou, tiro di Nagi. Movimento gestuale a percorso, contatto fisico, contropiede senza reset di posizione, blocco distinto dal recupero. Nessuna modifica artistica. Restano difesa integrata nei turni del match, marcatura collettiva, portiere controllabile, 3v3/4v4 e prove umane. CI 48967975055 completata con export Windows/Android e tutte le suite. Prove fisiche aperte.

## Nota V5.9.6
Sei situazioni alternate con squadre fisse, gol effettivi e turni neutri; contropiede e tiro rivale dopo perdita di possesso nella stessa scena. Checkpoint compatibile con 5.9.4. Test di integrazione e CI 48969895954 completati; export Android/Windows riusciti. Non è una partita continua, non include marcatura collettiva o portiere giocabile. Arte invariata.

## Nota V5.9.7
Roster esteso a otto giocatori di movimento più BLMan, due slot generici, riuso mesh, IA di supporto e marcatura iniziale, Scenario Lab a sette/nove entità, checkpoint e replay. 26 nuove asserzioni; CI da verificare. Difesa ancora centrata sull'intervento di Grise, niente portiere giocabile. IA tattica e bilanciamento nella [V5.9.8](AI_BALANCE_PLAN.md), non ancora implementati.

## Debito aperto e collaudo
- Personaggi e ritratti provvisori, clip semplici; mesh definitiva Isagi non disponibile. Restare su software gratuito, verificare licenze e hardware.
- Pali senza evento di collisione distinto, audio sintetizzato; effetti Flow ancora geometrici, Bachira senza dribbling libero.
- Motore e Scenario Lab a roster fisso; difesa controllata dall'utente, match completi, campagna e progressione mancanti.
- 48/48 scenari standard risolti dalla ricerca automatica; non copre tutti i custom, Flow attivo, esperienza umana o dispositivi reali.
- Misurare FPS e frame pacing, leggibilità e touch, batteria/temperatura, orientamento, offline e resume da background su Android reale.
- Verificare salvataggi, checkpoint, rami normali/errore/assistiti, intera campagna e due PNG finali.
- Obiettivo qualità prima di nuove feature: mantenere fisica deterministica, traiettorie plausibili, niente endpoint snapping; nessuna regressione accettata. Consegna finale: build provabile, test, immagini effettive e problemi residui.

## Regola di aggiornamento
Per ogni versione aggiornare README (avvio/controlli/artefatti), ROADMAP (stati e prossimi gate), CHANGELOG (modifiche, correzioni, limiti), CI e risultati reali. Lavorare su ramo versionato; conservare main fino a revisione. Segnalare le stime come tali e non trasformare CI verde in certificazione di device.
