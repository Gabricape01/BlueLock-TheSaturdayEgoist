# Changelog

## V9.17.1 · Duello diviso sopra/sotto

Correzione di Gabri dopo V9.17.0: lo schermo del Duello va diviso a metà in orizzontale, un giocatore da una parte e uno dall'altra.
- `rhythm_duel.gd` passa in **verticale** (720×1280, come il Ritmo; più alto sui telefoni lunghi): metà in basso GIOCATORE 1 con la linea di tocco vicino al suo bordo, metà in alto GIOCATORE 2 con la stessa tavola **ruotata di 180°** (le tessere vanno verso il bordo alto). Colonne di G2 specchiate per chi guarda dall'altra parte. Le fasce dei punteggi stanno ai lati della linea di mezzo e non contano come colonne; pausa al centro.
- Tutti i testi in partita (nome, brano, punti, PERFETTO/BUONO/MANCATO, combo, conto alla rovescia, HAI VINTO / HAI PERSO / PAREGGIO con precisione e combo) sono disegnati dritti per ciascun giocatore. Rivincita e Menu minigiochi in un riquadro sulla linea di mezzo.
- Menu Duello: spiegazione aggiornata (telefono sul tavolo, uno di fronte all'altro).
- Logica di gioco, brani, punteggio e Infinito invariati.
Test headless in locale (Godot 4.6): test_endless_duel 43 PASS (nuovi controlli metà sopra/sotto e colonne specchiate), catture minigiochi 25 (duello ora 720×1280). Nessuna prova su dispositivo.

## V9.17.0 · Ritmo: Infinito e Duello a 2 giocatori

Richieste di Gabri: un livello extra infinito (solo tasti da toccare, sempre più veloce, al primo errore perdi, per vedere chi è più bravo) e un duello a metà schermo a testa, in Minigiochi.
- **Infinito** (`story/minigames/rhythm_endless.gd`, estende rhythm.gd): righe generate 6 s in anticipo da un generatore con seme (casuale in gioco, fisso nei test), solo tessere singole e doppie, mai più di 2 per riga, sulla griglia di mezzo battito a 140 BPM. Velocità continua: corsia = 0,62 + 0,73·e^(−t/150) s (×1,0 all'inizio, ×1,6 a 3 min, ×1,9 a 5 min, mai sotto il limite di leggibilità 0,62 s); posizione integrata, le tessere restano attaccate. Livello ogni 32 battiti (~14 s, banner "LIVELLO n"): 1 una tessera per battito, 2 metà frasi a mezzo battito, 3 doppie (6%→30%), 4 salti tra colonne lontane, 5 trilli, 6+ file di doppie alternate. Massimo misurato ~6,7 tessere/s (Extra 4 a Normale 5,3). Timing di Normale invariato. Primo errore (MANCATO o A VUOTO) = fine corsa. Punteggio = tessere prese (punti come secondo criterio). Le tessere giudicate escono dalla lista: memoria costante.
- **Classifica Infinito**: 10 corse migliori in minigames.cfg (sezione "endless") con nome, tessere, tempo, livello, velocità, data. Il nome si scrive a fine corsa e resta per la corsa dopo. Schermata "Classifica infinito" dal menu.
- **Musica in loop**: `tools/minigames/gen_endless.py` taglia 128 battiti (54,86 s) a piena intensità dal preset orchestrale "xinf_infinito" e riporta la coda (riverbero, delay) sull'inizio: nessuno stacco al giro. In gioco l'Ogg gira in loop e l'orologio conta i giri (`heard_time()`, nuovo punto di estensione di rhythm.gd; comportamento dei brani invariato).
- **Duello 2 giocatori** (`story/minigames/rhythm_duel.gd`): telefono in orizzontale, metà sinistra GIOCATORE 1, metà destra GIOCATORE 2, 4 colonne a testa, un motore Ritmo per giocatore con un solo orologio e una sola musica. Brani: i 4 extra (solo tocchi, max 2 dita a testa) a Normale. Nessuna eliminazione; a fine brano vince chi ha più punti, pareggio se uguali. Schermata finale con vincitore, punti, precisione, combo; Rivincita. Pausa al centro. Tastiera: A S D F / J K L ;.
- **Menu Minigiochi**: nel riquadro destro, sotto Partita a ritmo, la sezione Extra con Infinito (record), Classifica infinito, Duello 2 giocatori.
- CI: nuova suite `tests/test_endless_duel.gd` (41 controlli), catture minigiochi 17 → 25.
Test headless in locale (Godot 4.6): test_endless_duel 41 PASS, test_minigames 261, test_story_rhythm 62, test_rhythm_match 69, test_adventure 100, suite capitoli verdi; 25 catture minigiochi. Musica del loop non ascoltata da me. Nessuna prova su dispositivo.

## V9.16.0 · App pulita per il regalo

Richiesta di Gabri: togliere ciò che non si usa più (QTE, tiro disegnato, ecc.) e le parti di debug, senza toccare storia e Ritmo.
- **Rimossi**: QTE (story/minigames/qte.gd e 5 pacchetti), Ego Striker / tiro disegnato (hero_mode, 14 livelli), Allenamento libero, vecchio motore calcio 3D (engine/ tranne audio_director.gd, gameplay/, lab/, interface/ tranne ego_theme.gd, 7 modelli GLB e i generatori dei personaggi), AI_BALANCE_PLAN.md. La storia usava già solo il Ritmo: `launch()` non era più raggiungibile.
- **Debug fuori dal menu**: Test capitoli, Test touch (diagnostica), Libreria sprite. `start_test_chapter()` resta solo per i test headless, senza pulsante; a fine capitolo di prova si torna alla home.
- **Menu**: home con Carica e Archivio (rilettura dei capitoli, attivo con un salvataggio). Minigiochi ridisegnato su due riquadri: Ritmo e Partita a ritmo. Impostazioni senza "Difficoltà assistita" (valeva solo per QTE e vecchie prove).
- **Build release**: APK Android ed EXE Windows esportati con `--export-release`, firmati con la stessa chiave dei debug precedenti (si installano sopra). Filtri di export: esclusi docs, test, tools, catture CI e Markdown.
- **Repository**: tolte le catture CI committate (ci-ch00…04, ci-story, ~150 MB) e due PNG di prova; ora in .gitignore. `tests/validate_assets.py` ora controlla che ogni asset citato dal codice esista (prima validava i GLB). CI senza i 20 passi del motore calcio.
- Storia, Ritmo, Partite a ritmo, salvataggi e musiche invariati.
Test headless in locale (Godot 4.6): test_minigames 261 PASS (−50 controlli QTE/tiro), test_story_rhythm 62, test_rhythm_match 69, test_adventure, test_ch00…06, test_ch06_market, test_story_content/script, test_visual, test_immersion, test_polish, test_sprite_library verdi; smoke test pulito; catture: storia 10, minigiochi 17. Nessuna prova su dispositivo.

## V9.15.0 · Ritmo: 4 livelli extra

Richiesta di Gabri dopo V9.14: 3-4 livelli fuori dalla storia, più difficili e più veloci, senza scatti, solo combinazioni veloci di tasti, mai più di 2 tasti insieme.
- **4 brani extra** in Minigiochi → Ritmo (dopo il cap. 07, frecce ◀ ▶) e in Classifica, **sempre disponibili** (non serve finire la storia), in oro, "EXTRA n di 4": Extra 1 · Contropiede (132 BPM, Barou), Extra 2 · Tiki-taka (138, Bachira), Extra 3 · Raffica (144, Kaiser ruba la combo), Extra 4 · Ego assoluto (150, Rin ruba la combo). Non cambiano storia né salvataggi.
- **Solo tessere singole e doppie** (più il tiro finale a due colonne): niente scatti, tenute, tiri caricati, muri, colonne coperte o falli. Mai più di 2 tessere nella stessa riga (controllato da test).
- **Più veloci della storia**: due tessere per battito dalla prima fase, tavola più rapida (Normale da 1,0→0,78 s di corsia a 0,92→0,72 s; cap. 07 1,1→0,8), mai sotto il limite di leggibilità 0,62 s. Densità a Normale 4,3 / 4,6 / 4,8 / 5,3 tessere/s (storia max 3,3); World Class fino a ~6,1. Serie da 40-45 (Extra 1) fino a 52-56 (Extra 4), ~60-88 note con i doppi di Egoist/World Class. Nuove figure: "roll" (spazzata 0-1-2-3) e "alt" (metà sinistra / metà destra, i pollici si alternano). Durata 90-115 s.
- Stelle a punteggio, sfida per la ★3 e classifica come gli altri brani. Timing invariato (PERFETTO sul bordo basso), tessere attaccate.
- **Musiche nuove** (generate, una per brano): dark electro, funk-pop con clave, electro rock frigio, orchestrale epico. Non ascoltate da me.
- Classifica: righe più basse quando i brani sono più di 13, così 17 entrano nello schermo.
Test headless in locale (Godot 4.6): test_minigames 311 PASS (nuovi controlli extra), test_adventure 98, test_story_rhythm 62, test_rhythm_match 69, test_hero 100, test_polish 34; render minigiochi 20 catture (3 nuove: menu, classifica, Extra 4 World Class). Brani storia rigenerati identici. Nessuna prova su dispositivo.

## V9.14.0 · Serie più lunghe, PERFETTO sul bordo basso

Prova di Gabri su V9.13.0: velocità giusta, servono combo più lunghe e un timing diverso.
- **Serie 1,5 volte più lunghe** in tutti i 13 brani (velocità invariata): cap. 00 15-18 tessere, cap. 01-02 18-23, cap. 03-05 30-38, provini cap. 06 45-50, Kaiser 48-53, cap. 07 (Rin, sempre il massimo) 50-53; con i doppi di Egoist/World Class si arriva a ~70 note per serie. Brani più lunghi (81-142 s, prima 59-103 s), musiche e 4 partite rigenerate. Testi delle fasi aggiornati ("Serie da …"). Le meccaniche obbligatorie di una serie che non entrano nella loro riga passano alla riga dopo (prima a volte sparivano).
- **Nuovo timing**: PERFETTO quando il **bordo basso** della tessera è sulla linea (finestra ±85/65/50/40 ms per Facile/Normale/Egoist/World Class). BUONO un po' prima (fino a 160/130/110/90 ms, mai oltre mezza tessera) oppure in ritardo **fino a quando la linea arriva a metà tessera**. Oltre metà tessera: MANCATO. Prima della finestra il tocco non prende la tessera. Prima nota di una serie: anticipo e PERFETTO 1,3 volte più larghi. Tessere lunghe: partono col bordo basso sul battito e finiscono (rilascio, svolta dello scatto) quando il bordo alto o la svolta arriva sulla linea; non vengono più accorciate di mezza riga. Tiro caricato: rilascio con finestra BUONO simmetrica come prima.
- **Stelle**: soglie ricalcolate dal generatore sui brani nuovi (~35% / 58% / 82% del punteggio perfetto, Normale).
- Partite a ritmo: un'azione si può chiudere quando una tessera lunga finisce esattamente sulla riga successiva.
- Test: nuovi controlli su bordo basso, BUONO in anticipo e fino a metà tessera, MANCATO oltre; i controlli "rifiuta un tocco a N ms" ora sono in anticipo (in ritardo vale la regola della metà tessera).
Test headless in locale (Godot 4.6): test_minigames 257 PASS, test_rhythm_match 69, test_story_rhythm 62, test_adventure 98, test_hero 100 e le altre suite verdi. Musiche non ascoltate da me. Nessuna prova su dispositivo.

## V9.13.0 · Ritmo più veloce, PERFETTO sulla linea, scatto e musiche

Prova di Gabri su V9.12.0: troppo facile (tutti i livelli al primo colpo con 2 stelle), scatto poco affidabile, bisognava toccare prima della linea, musiche tutte uguali.
- **Velocità progressiva**: la tavola accelera in modo continuo dall'inizio all'ultima nota (`scroll` → `scroll_end` nel brano; posizione integrata, quindi le tessere restano attaccate mentre accelera). Partenza e arrivo crescono capitolo per capitolo (Normale: cap. 00 1,6→1,3 s di corsia, cap. 01 1,45→1,1, cap. 03 1,35→1,0, cap. 05 1,3→0,95, cap. 06 1,2→0,9, Kaiser 1,15→0,85, cap. 07 1,1→0,8). Fattori livello 1,2 / 1,0 / 0,93 / 0,87, minimo 0,62 s (V9.12: una velocità fissa ~1,8 s a Normale).
- **Righe veloci**: nelle fasi avanzate una riga dura mezzo battito (campo `step` della fase, `r` sulla nota): fino a ~4 tessere al secondo nei capitoli finali, sempre a due pollici. Normale: da 1,2 (cap. 00) a 3,2 tessere/s di media (Kaiser). Le fasi iniziano sulla battuta.
- **PERFETTO a metà tessera**: sul battito la linea taglia il centro della tessera (prima il bordo basso: sembrava di dover toccare prima). Tessere lunghe: la linea è a metà della prima riga; il tiro caricato si lascia ancora quando il bordo alto arriva sulla linea. Finestre di giudizio invariate e centrate. Tessere lunghe sulla stessa griglia delle altre: finiscono (e lo scatto gira) mezza riga prima, così sono allineate in parallelo con le tessere vicine; il rilascio del tiro caricato si giudica quando il bordo alto arriva sulla linea.
- **Scatto**: il pollice che tiene la tessera conta come spostato appena va 50 px verso la colonna di arrivo (non serve più superare il confine); spostarsi prima della svolta va bene (lo scatto parte quando la scia gira), tornare indietro lo annulla; uscire dal tocco chiude la nota giusta. Margine dopo la svolta 0,35 s. Grafica dello scatto scelta da Gabri tra 4 proposte ("Diagonale"): una sola tessera di un colore che alla svolta piega in diagonale nella colonna accanto, con una scia chiara.
- **Stelle**: giocatori simulati più bravi (errori 4,5% / 1,8% / 0,5%): soglie ~35% / 60% / 83% del punteggio perfetto (prima ~25/45/70%).
- **Musiche**: l'intensità cresce anche col tempo passato nel brano e la melodia propria di ogni traccia (hook del preset) entra dalla seconda fase invece che solo nelle ultime: con le fasi lunghe di V9.12 metà brano era solo batteria e basso, uguale per tutti i generi. 13 brani + 4 partite rigenerati.
- Test: controlli nuovi su metà tessera, accelerazione, tessere attaccate a fine brano, capitoli più veloci, scatto anticipato. Due soglie cambiate per scelta di design (non per nascondere errori): densità Normale ≤ 3,0 tessere/s (prima 2,0) e azioni delle partite fino a MAX_ACTION + 8 note (una tenuta porta con sé righe veloci).
Test headless in locale (Godot 4.6): test_minigames 252 PASS, test_rhythm_match 69, test_story_rhythm 62, test_adventure 98 e le altre suite di storia verdi; render minigiochi 17 catture. Musiche non ascoltate da me (generate): da confermare a orecchio. Nessuna prova su dispositivo.

## V9.12.0 · Ritmo come Piano Tiles: tessere attaccate, serie lunghe, due dita

Richieste di Gabri (foto di riferimento di Piano Tiles 2): tessere simmetriche e attaccate, colori diversi ok; mai combinazioni da tre dita; serie molto più lunghe e pause corte, partite ben oltre i 40 s.
- **Tessere a righe**: i brani stanno su una griglia di righe (una riga = un battito). Dentro una serie c'è una tessera per riga (due per un doppio), quindi tutte le tessere hanno la stessa altezza e ognuna parte esattamente dove finisce la precedente. Le tessere riempiono tutta la colonna, angoli vivi, piede più scuro, cucitura scura tra due tessere della stessa colonna, cuciture bianche sottili tra le colonne, una sola linea di colpo. Le tessere già suonate scendono sbiadite (come in Piano Tiles), le mancate diventano rosse. Tessere lunghe (tieni, tiro caricato, scatto) alte quanto le righe che coprono, con riempimento mentre tieni; lo scatto è una tessera lunga che prosegue nella colonna accanto.
- **Una velocità per brano** (media delle velocità di fase precedenti, quindi invariata in media): tutte le righe hanno la stessa altezza. Il cartello di fase sta sotto la linea di colpo e non copre più le tessere in arrivo. Anteprima della prima serie disegnata a righe attaccate.
- **Due dita al massimo**: tenute e tiri caricati solo nelle colonne esterne, mai due note lunghe insieme, nessun doppio mentre tieni (controllo `two_fingers()` nel generatore, il brano non si genera se serve un terzo dito). Dribbling e altre tenute: non esistono più nei brani.
- **Serie lunghe**: cap. 00-02 da 10-15 tessere, cap. 03-05 da 20-25, cap. 06 da 30-35, cap. 07 (Rin) 33-35 con le figure più difficili (salti larghi, ripetizioni, doppi). Una riga vuota tra due serie, figure che cambiano ogni 4-7 righe. Facile gioca il primo 60% di ogni serie; Egoist e World Class aggiungono una seconda tessera in alcune righe (doppi). Durata: da 61 s (cap. 00) a 145 s (cap. 07). Il cap. 07 non usa più il vecchio brano a tre colonne (`legacy3.py` rimosso).
- **Musica** rigenerata sulla nuova durata (13 brani + 4 partite).
- **Stelle a punteggio** (richiesta di Gabri): ogni stella è una quota del punteggio di una partita perfetta a quel livello (calcolato dal gioco con una partita automatica fuori schermo), tarata con il giocatore simulato che ora replica il punteggio del gioco (moltiplicatore combo, Flow, bonus doppio/tiro/serie, barra del duello). Pausa e obiettivi mostrano i punti per ★, ★★, ★★★; la sfida resta necessaria per la terza. Le partite a ritmo tengono le stelle a precisione.
- Tocco a vuoto: perdonato solo entro la finestra della tessera di quella colonna (prima 0,5 s, troppo largo con righe ogni mezzo secondo).
Test headless in locale (Godot 4.6): test_minigames 245 PASS, test_story_rhythm 62, test_rhythm_match 69, test_adventure 98, test_football 1095 e le altre suite di storia verdi; render 17 + 13 + 9 catture. validate_assets fallisce uguale su main in locale (asset generati in CI). Nessuna prova su dispositivo.

## V9.11.0 · Menu in stile manga, classifica Ritmo, via il Blocco 09

Richieste di Gabri: menu e opzioni nella grafica manga attuale, togliere l'area esplorabile (inutile), teste NEL più piccole, una schermata punteggi del Ritmo per rigiocare.
- **Stile delle schermate di menu** (Impostazioni, Minigiochi, Classifica, Ego Striker, Partita a ritmo, Archivio, Prossima prova, Abilità Ego, Profilo, Test): stessa voce della schermata iniziale. Titolo grande inclinato su fascia nera con taglio blu, linee cinetiche manga che convergono da destra, riquadri "vignetta" (fondo inchiostro, cornice bianca, ombra nera netta, striscia di colore per la sezione), pulsanti inclinati in corsivo pesante (blu = azione principale). Le schermate di storia tengono la loro intestazione, con le linee cinetiche al posto delle strisce. Nuovi helper `Art.menu_button`, `Art.focus_lines`, `panel()`, `menu_chrome()`.
- **Impostazioni** rifatte a righe: testo istantaneo, difficoltà assistita, musica (interruttori Attivo/Spento), ritardo audio (−/+), livello del Ritmo. Preferenze nello stesso `prefs.cfg`.
- **Classifica Ritmo** (Minigiochi → Classifica): elenco delle 13 tracce con il record al livello scelto, schede livello, top 5 (punti, precisione, combo, stelle, data) con il record in evidenza, stato vuoto con invito a giocare, "Gioca a livello …"; l'uscita dal brano torna alla classifica. Legge `minigames.cfg` (sezione `scores`) già scritto dal pannello finale: nessun formato nuovo.
- **Blocco 09 rimosso**: corridoio, stanze, conversazioni, missioni, prove di precisione e corsie facoltative. "Prossima prova" ha Inizia la prova, Profilo e Salva. I salvataggi con `stage` "hub" vengono letti e riprendono dal briefing; uscire da una prova torna al briefing. I dati `quest` in chapter.json restano ma non sono più usati.
- **Sprite NEL**: margine trasparente sull'atlas (`nel_scale` 0.8 in sprite_manifest.json), busto all'80% ancorato in basso, teste in scala con il cast Blue Lock. Vale in dialoghi, colloqui e libreria sprite.
- Test aggiornati (adventure, ch01, ch06, immersion, story_content, visual) e nuovi controlli in test_minigames (classifica, ritorno dalla classifica, impostazioni). render_story: 12 catture (03_brief al posto di blocco, palestra e potenza).
Test headless in locale (Godot 4.6): 35 suite verdi; test_audio, test_character_rigs, test_motion_lab e validate_assets richiedono gli asset generati in CI (falliscono uguale su main in locale). Render story/minigames/rhythm_match/hero/ch06/ch07 senza errori. Nessuna prova su dispositivo.

## V9.10.2 · Finale: rivelazione della maglia

"Apri il regalo" ora è una vera scena di rivelazione, nello stile del cap. 07 (bianco e nero, inchiostro, UI blu).
- **Pacchetto Secret Santa** chiuso al centro, con raggi manga che girano e respiro leggero. Si apre toccando il pacchetto o "Apri il pacchetto".
- **Apertura**: il pacchetto trema, il coperchio vola via, lampo bianco, la maglia MARCO «GRISE» N° 09 entra con un rimbalzo; i testi di prima entrano uno alla volta (testo invariato). Nuovo pulsante "Riapri il pacchetto".
- **Suoni nuovi** in `tools/generate_audio.py`: `unwrap` (carta strappata) e `reveal` (salita + accordo + colpo). 26 WAV.
- **Maglia di Gabri** (`art/ch07/07_maglia.webp`, rossa/nera/oro) **a colori**, senza filtro inchiostro: l'unico colore del finale in bianco e nero. Il pacchetto resta disegnato in codice (immagine facoltativa `07_pacchetto.webp`, vedi `docs/arte-cap06-07.md`, sezione 5). Con "Animazioni istantanee" attivo la scena salta l'animazione.
- `render_ch07.gd`: 3 catture in più (pacchetto, apertura, maglia), 16 in totale. `test_immersion`: controlli su pacchetto, apertura e testo.
Test headless in locale (Godot 4.6): test_immersion verde, render_ch07 16 catture. Nessuna prova su dispositivo.

## V9.10.1 · Capitoli 06-07: tavole, sprite NEL e sfondi

Dal feedback di Gabri: a Kaiser mancavano le espressioni, il cap. 06 mostrava poche tavole e il cap. 07 usava ancora il vecchio impaginato. Decisione: 06 e 07 in bianco e nero. Il codice è pronto per l'arte nuova; finché un file manca resta un segnaposto. Elenco file e dimensioni in `docs/arte-cap06-07.md`.
- **Cap. 07 sul sistema dei capitoli 00-05**: tavole a tutto schermo per le righe fuori campo, scena visual novel (sfondo + sprite separati di Grise, Ego, Isagi) per le battute, tavola per scelta e risposta. Tutto con filtro inchiostro. Le righe aggiunte per il club scelto seguono la stessa regia. Tolti i riferimenti a file mai esistiti (`art/portraits`, `art/cg`, `art/bg`).
- **Tavole del cap. 06 nei dialoghi**: la tavola si apre quando cambia l'inquadratura, poi si torna agli sprite (prima solo sulle righe fuori campo). Tre tavole nuove previste (07-09), con segnaposto.
- **Personaggi NEL con più pose**: tutti e sei i personaggi NEL con 10 espressioni (`nel_poses` in sprite_manifest.json). Kaiser e Noa alternano le pose quando parlano, i Master passano da "parla" a "sorriso" dopo la risposta. Senza atlas si ripiega sul busto unico di nel_cast.png.
- **Sfondi dedicati previsti** per sala e campo NEL, stanza dei colloqui, ufficio e spogliatoi del 07, con gli sfondi attuali come segnaposto.
- **Arte di Gabri aggiunta**: 6 atlas NEL con 10 espressioni (Kaiser, Noa, Prince, Lavinho, Snuffy, Loki), 4 tavole del 06 (tra cui la nuova 10_noa_grise), 5 tavole del 07, 4 sfondi (sala e campo NEL, stanza colloqui, ufficio). Pose del pacchetto: neutral, smile, smirk, angry, surprised, sad, serious, determined, embarrassed, shocked. Aggiunte anche la tavola 07 «Ci sono» e lo sfondo degli spogliatoi del 07: nessun segnaposto in uso.
- Nuova cattura `tests/render_ch07.gd` (13 frame 06-07, artefatto CI).
Test headless in locale (Godot 4.6): test_ch06 (con nuovi controlli su tavole nel flusso e pose NEL), test_visual, test_story_content, test_story_script, test_adventure 105, test_polish 34, test_immersion 60, test_ch06_market, test_ch05, test_sprite_library verdi; render_ch07 13 catture, render_ch06 17. Nessuna prova su dispositivo.

## V9.10.0 · Ritmo stile Piano Tiles a quattro colonne, serie e musica per capitolo

Dal feedback di Gabri: difficoltà dalla lunghezza delle serie (non da velocità o nuove meccaniche), grafica tipo Piano Tiles a tema Blue Lock, musica che sembrava sempre uguale.
- **Quattro colonne** a fascia intera (un quarto dello schermo, 180 px di progetto): SX, CENTRO SX, CENTRO DX, DX (tastiera A S D F, J K L ;, frecce ← ↓ ↑ →). **Grafica uguale al Ritmo V9.9.9** (sfondo del luogo, duello Grise-rivale, Flow, Pressione, fasi, effetti): al posto dei cerchi ci sono **tessere lunghe e strette come in Piano Tiles** (116×210 px di progetto, tutte uguali, senza scritte né prospettiva; il bordo basso cade sul tempo), nel colore della colonna (ciano, viola, rosa, arancio); una tessera si accorcia solo se la successiva nella stessa colonna è troppo vicina. Il bersaglio sulla linea è un rettangolo; una linea sottile unisce le tessere della stessa serie. Tolti il pallone che saliva e la scritta ×N.
- **Tocco a vuoto = errore** ("A VUOTO"): un tocco in una colonna senza tessere vicine (0,5 s) conta come errore e costa la serie in corso.
- **Serie**: note senza pause più lunghe di un battito. Un errore dentro una serie annulla i colpi già fatti nella serie (il resto della serie conta da solo); una serie completa vale un bonus ("SERIE ×N"). La prima tessera di ogni serie ha la finestra più larga del 30% e mostra la lunghezza (×N). Sopra le colonne "SERIE x/N".
- **Scala di difficoltà** (lunghezza delle serie a Normale): cap. 00 3-4, cap. 01 4-5, cap. 02 4-6, cap. 03 5-6, cap. 04 6-7, cap. 05 7-8, provini cap. 06 8-9, Kaiser 9-10. Cap. 07 (Rin) resta il riferimento: stesso ritmo della V9.9.9 convertito a quattro colonne (serie fino a 10 battiti). Densità Normale 0,9–1,7 note/s (cap. 07 2,1). Le partite usano gli stessi brani, quindi le stesse serie.
- **Stelle ricalibrate per livello** (`stars_lv`): soglie calcolate con un giocatore simulato (1★ = 7% di errori, 2★ = 3,5%, 3★ = 1,2%, 75% delle prove riuscite) con la regola delle serie.
- **Tiro caricato solo nelle colonne esterne**. Il pollice che carica resta legato alla sua colonna anche se scivola oltre la linea, e le altre colonne restano toccabili con l'altro pollice (prima un pollice che scivolava cambiava colonna e il tiro finiva FUORI).
- **Anteprima di 3 secondi** della prima serie prima del brano (la musica parte dopo). **Ripresa dalla pausa con 3-2-1**.
- **Catene** del cap. 07 assorbite dalle serie (stessa regola, più leggera: i colpi dopo l'errore contano).
- **Musica**: i 13 brani della V9.9.5-9.9.9 usavano tutti lo stesso generatore orchestrale con la stessa melodia, accordi quasi uguali e tonalità vicine (cambiavano solo BPM e intensità); le partite riusavano il brano del capitolo. Ora ogni brano ha un preset (`PRESETS` in `tools/minigames/gen_music.py`) con genere, tonalità, modo, melodia propria, sezione A/B alternata per fase e finale alzato di un tono. Generi: cap. 00 funk-pop, cap. 01 elettronica cupa, cap. 02 phonk, cap. 03 rock, cap. 04 tensione (pizzicati e orologio), cap. 05 cinematico col battito, München orchestrale (minore armonica), Manshine elettronica dorica, Barcha funk con clave, Ubers tensione, Paris phonk, Kaiser orchestrale, cap. 07 orchestrale con chitarre. Le 4 partite hanno un arrangiamento proprio con il pubblico dello stadio (`match_ch02/05/06/07.ogg`: funk, rock, elettronica, cinematico).
- **Android**: versionCode = 1000 + numero della run CI (sale a ogni build), così il nuovo APK si installa sopra il vecchio. Firma stabile: keystore di debug da secret `ANDROID_DEBUG_KEYSTORE_BASE64` se presente, altrimenti dalla cache di Actions; l'impronta SHA-256 del certificato finisce nei log.
- Generatore: `tools/minigames/gen_charts.py` riscritto (serie, quattro colonne, calibrazione); il vecchio generatore a tre colonne resta in `legacy3.py` solo per il cap. 07.
Test headless in locale: suite del passo "Campaign save" tutte verdi (test_minigames 235 PASS, test_story_rhythm 62 PASS, test_rhythm_match 69 PASS); catture render_minigames 17, render_story_minigames 13, render_rhythm_match 9; smoke test senza errori. Nessuna prova su dispositivo: multi-touch, tocco a vuoto e taratura delle soglie da verificare su Android.

## V9.9.9 · Ritmo verticale a tre colonne

Dal feedback di Gabri dopo la prova su telefono. Dialoghi, tavole, regole delle partite (niente "5 errori di fila" nelle partite) e stile della musica invariati.
- **Solo il Ritmo in verticale**: `rhythm.gd` passa lo schermo in portrait quando entra in scena (content scale 720 × 1280, orientamento sensor portrait su Android) e lo riporta com'era quando esce; menu, dialoghi e tavole restano orizzontali. Sui telefoni alti le colonne si allungano (fino a 1800 px di progetto).
- **Tre colonne** SX, CENTRO, DX. Ogni colonna è una fascia intera dello schermo (terzi di 240 px), sotto la barra in alto. Finestre di tempismo più larghe (Normale: PERFETTO 65 ms, BUONO 150 ms), scorrimento più lento, Pressione più tollerante (Facile 10, Normale 8, Egoist 6, World Class 4 errori di fila).
- **Nuove note**: doppie su qualsiasi coppia di colonne (unite da una barra), **scatto** = nota lunga che a metà gira nella colonna accanto (si trascina il pollice; con la tastiera si preme il tasto della nuova colonna).
- **Tolti**: dribbling a serpentina, cambi di BPM a metà brano (anche il "secondo tempo +8%" delle partite), inversioni, scivolata (swipe) e residui di finte/note fantasma.
- **Restano**: note singole e lunghe, catene, falli, muro, colonna marcata, boss che ruba la combo, tiro caricato, stelle e sfide, abilità Ego, classifica personale.
- **Abilità Ego Metavisione**: pulsante RALLENTA, 3 secondi al 60% (prima 75%).
- **Bug**: nella colonna marcata alcune note (lunghe, doppie, tiri caricati) restavano visibili sopra la copertura, che era disegnata sotto le note e semitrasparente. Ora la copertura è opaca e disegnata sopra le note; tutte le note della colonna coperta sono marcate.
- **Brani rigenerati** per 3 colonne (`tools/minigames/gen_charts.py`, musica rigenerata con un solo BPM). Densità Normale: 1,0–2,35 note/s (prima fino a ~2,5 nei brani principali). Partite: gol in attacco 75% (prima 85%), difesa 60% (prima 70%), contropiede 70%, finale +3%.
Test headless in locale: tutte le suite del passo "Campaign save" verdi (test_minigames 194 PASS, test_story_rhythm 62 PASS), test_rhythm_match 68 PASS; catture render_minigames 15, render_story_minigames 13, render_rhythm_match 9, render_story 14. Nessuna prova su dispositivo: rotazione e tocchi a tre fasce da verificare su Android.

## V9.9.8 · Nuovo menu principale e icona app

- **Menu principale** ricostruito sul riferimento: illustrazione di Grise con gli occhiali a tutto schermo (`art/menu/sfondo_menu.webp`, 183 KB al posto del PNG da 2,4 MB), titolo THE SATURDAY EGOIST in alto a sinistra, quattro pulsanti inclinati (Continua, Nuova partita, Minigiochi, Impostazioni) su pannello scuro diagonale, etichetta GRISE / 09 a destra, versione in basso a destra. Su schermi larghi titolo e pulsanti restano sul bordo sinistro, l'etichetta su quello destro.
- Carica manuale, Allenamento, Test capitoli/Extra e Test touch restano raggiungibili da una riga secondaria sotto i pulsanti.
- **Icona**: nuova icona scudo col 9 come icona del progetto (`assets/icon.png`) e icona Android (192 px + adaptive foreground/background 432 px).
Test headless: test_adventure, test_minigames, test_visual, test_immersion, test_polish verdi in locale. Nessuna prova su dispositivo.

## V9.9.8 · Nuovo copione narrativo (Copione V9.9.8)

Storia riscritta dal copione `Copione_V9.9.8.pdf`: 24 scene, dodici lineari e dodici con una scelta di dialogo, più i cinque colloqui dei club (Noel Noa, Chris Prince, Lavinho, Marc Snuffy, Julian Loki). Vignette e sprite esistenti invariati.
- **Scelte senza effetti**: le scelte di dialogo non danno più Rivalità/Intesa/Controllo e non cambiano il gameplay (tolti bonus al timer, boost del campo e override del portatore). Restano memorizzate solo per i richiami.
- **Scene lineari**: l'ultima battuta porta alla scena successiva senza scelta ("Alla fine" al posto di "Alla scelta").
- **Richiami** in apertura della scena 2 in base alla risposta della scena 1.
- **Colloqui dei club** (nel_clubs.json): nuove battute, risposte e verdetti. La regia del cap. 06 ora segue chi parla, non gli indici fissi.
- **Correzioni richieste**: (1) cap. 07 scena 1 dice "Sette. Uno è autogol", coerente col cap. 00 e col sette a matita; (2) cap. 05 scene 1-2 introducono "osservatori" e "dossier" con battute di contesto (aggiunte, non nel PDF); (3) il club scelto nel cap. 06 cambia il cap. 07: battuta di Ego nella scena 1, messaggio del Master nella scena 2, battuta di Ego e chiusura della firma nella scena 3, clausola nel contratto (battute scritte da me nello stile del copione).
- Vecchi salvataggi a metà scena ripartono dall'inizio della scena (story_revision 2).
Test headless: test_story_content, test_ch00-06, test_ch06_market, test_adventure, test_polish, test_visual, test_immersion, test_balance, test_story_pair verdi; nuovo test_story_script. Catture rigenerate (ch01 25, ch02 33, ch03 29, ch04 30). tests/validate_assets.py fallisce con KeyError 'skins' (controllo GLB, non toccato da questa PR). Nessuna prova su dispositivo.

## V9.9.3-match · Partita a ritmo (sperimentale)

Prova separata, solo nel menu Minigiochi (non nella storia). Da tenere solo se funziona sul telefono.
- **Partita a ritmo**: stesso motore del Ritmo (story/minigames/rhythm.gd, comportamento invariato), estesa in story/minigames/rhythm_match.gd. Il brano è diviso in azioni di 8-16 note, alternate attacco/difesa. Attacco: precisione ≥85% = GOL, sotto = azione sfumata. Difesa: sotto il 70% = gol subito. Le ultime due azioni chiedono +5%.
- **Contropiede**: difesa ≥95% trasforma l'azione successiva in attacco (basta l'80%). **Flow**: attacco giocato in Flow senza errori = gol sicuro.
- **Rigori** se pari a fine brano: 5 note singole, segna solo il PERFETTO. Il rigorista avversario è un'estrazione con seme fisso (50/60/70/80% per livello), poi morte improvvisa; dopo 10 tiri l'avversario non segna più, dopo 15 ancora pari = sconfitta.
- **Vittoria** necessaria per salvare le stelle; le stelle misurano la precisione del brano (rigori esclusi). Niente Pressione nelle partite: gli errori di fila non fanno perdere, decidono solo i gol.
- **Cap. 02 e 05 più difficili** (scelte di Gabri): *Pressing*, cioè in difesa più note marcate che compaiono tardi (densità per livello; le finte non ci sono più, sostituite da dribbling e tiro caricato); *Rimonta del rivale*, +5% di soglia in difesa per ogni gol di vantaggio (massimo 90%); *Secondo tempo*, dal 45' il brano accelera dell'8% (musica e note insieme). Niente velocità di scorrimento extra: la difficoltà viene dagli schemi, non dalla velocità. Opzioni per partita in matches.json; Kaiser e Rin invariate.
- **Muro e marcatura prima** (dopo la prova di Gabri su Kaiser e Rin, vale per tutto il Ritmo): il cambio di corsia del muro scatta al 30% del percorso invece che al 60%, le note marcate compaiono al 25% invece che al 50%. A livello Normale nel finale di Kaiser restano circa 0,7 s per reagire invece di 0,36 s.
- Interfaccia: tabellone con minuto e risultato, striscia delle azioni (azzurro attacco, rosso difesa, oro gol/contropiede, verde difesa riuscita), riga live con precisione e soglia, GOL! grande con palla in volo.
- Quattro partite sui brani dei cap. 02, 05, 06 (Kaiser) e 07: story/minigames/matches.json. Voce "Partita a ritmo · prova" in Minigiochi. Il livello scelto vale anche qui.
Test: tests/test_rhythm_match.gd 68 PASS headless (Godot 4.6 locale, sopra V9.9.3); test_minigames 148, test_adventure 105, test_story_rhythm 56 invariati. 9 catture controllate (tests/render_rhythm_match.gd; il pareggio dei rigori è impostato dallo script). Nessuna prova su dispositivo.

## V9.9.8 · Dribbling e tiro caricato al posto delle finte

Richiesta di Gabri: le finte (frasi di Bachira da ripetere e note dorate da non toccare) non funzionano, perché le note si vedono arrivare.
- **Dribbling** (nota viola a serpentina): tieni premuto e trascina il pollice a destra e sinistra nella tua metà dello schermo seguendo la scia. Un anello verde sulla linea di colpo mostra dove stare (rosso se esci). Fuori scia per più di 0,25 s o dito alzato: PALLA PERSA. Tolleranza per livello 90/72/64/56 px. L'altro pollice intanto batte il tempo.
- **Tiro caricato** (nota d'oro con bersaglio): premi per caricare, l'anello si riempie e diventa verde; il rilascio è il momento giudicato. Perfetto: GOL, buono: GOL SPORCO, presto: TIRO DEBOLE, tardi: FUORI.
- Finte e frasi da ripetere tolte da tutti i brani; i falli rossi restano come note da non toccare. Cap. 00 chiude col sinistro caricato; cap. 01 e 03 Dribbling; cap. 02 Uno-due, Dribbling di Bachira, Tiro caricato; cap. 04 Tiro nascosto; cap. 05 Sangue freddo; München e Kaiser con tiri caricati anche a metà battuta; cap. 07 Tiri e falli e Bachira a serpentina. Musica invariata (stesse fasi).
- Fine brano: conteggio Gol e Dribbling al posto di Finte.
Test headless: test_minigames 160 (nuovi test su carica, rilascio, scia e palla persa), test_story_rhythm 60, test_adventure 105, test_ch01/02/03/05 e market superati; catture storia 13. Nessuna prova su dispositivo.

## V9.9.7 · Difficoltà dai pattern, non dalla velocità

Regola di Gabri: la difficoltà deve venire dalle combinazioni, non da una velocità impossibile.
- Discesa delle note mai sotto 1,3 s a Normale (MIN_SCROLL). Egoist ×0,92 e World Class ×0,85 invece di ×0,82 e ×0,70: World Class va da 0,76 s a circa 1,1 s nei finali.
- Rampe di BPM più moderate: Kaiser 136 → 146 (era 144 → 160), cap. 07 128 → 140 (era 132 → 152), Manshine 124 → 136 (era 128 → 148), cap. 05 92 → 114 e finale 116 (era 124/126), cambi di ritmo del cap. 03 104/122/108/124.
- Più note di combinazione ai livelli alti: extra Egoist 40% → 50%, World Class 75% → 85%.
Test headless: test_minigames 148, test_story_rhythm 60, test_adventure 105, test_ch01/03/05 e market superati.

## V9.9.6 · Muro e marcatura leggibili

- Muro: la nota cambia corsia a un terzo della discesa invece che al 60% (JUMP_AT 0.6 → 0.3). Marcatura: le note coperte compaiono a un quarto della corsia invece che a metà (LATE_SHOW 0.5 → 0.25). A Normale nel finale di Kaiser il tempo per reagire passa da circa 0,36 s a 0,7 s. Su segnalazione di Gabri dopo la prova su telefono; stessi valori della partita a ritmo (PR 8).
Test headless: test_minigames 148, test_story_rhythm 60, test_adventure 105.

## V9.9.5 · Musica epica orchestrale e capitoli più vari

- **Musica**: tutti i 13 brani rigenerati nello stile orchestrale epico approvato (archi, coro, tamburi da guerra, ottoni). La tensione sale per capitolo: dal replay calmo del cap. 00 al finale del cap. 07, con ostinati in sedicesimi, ottoni bassi e accordi di tritono nei capitoli più pericolosi. Nuovo stile "orchestral" in tools/minigames/gen_music.py (parametro danger). Brani originali, sostituibili.
- **Pattern nuovi**: generatore a frasi di 8 battute (motivo, risposta, variazione, chiusura) con un vocabolario ritmico per capitolo: base, spinta, controtempo, veloce, terzine. Battute uniche dal 71–88% al 93–100%; ritmi unici dal 16–44% al 56–82%.
- **Ogni capitolo ha la sua identità**: niente più fase "Tocco" uguale per tutti (resta solo nel tutorial). Cap. 01 Gabbia; cap. 02 Frase lunga (una battuta intera da ricordare) e Specchio (risposta con lati invertiti); cap. 03 Conduzione con note lunghe e Cambi di ritmo (104/128/110/132 BPM); cap. 04 Lettura in controtempo; cap. 05 Cuore a mille (accelera da 92 a 124 BPM); club del cap. 06 diversi (München controtempi, Manshine sprint che accelera, Barcha terzine, Ubers sistema che si inverte ogni 4 battute, Paris falli e catene); Kaiser Impact che sale fino a 160 BPM; cap. 07 richiama Bachira e accelera fino a 152 BPM.
- **Un po' più lunghi**: cap. 01 99 → 114 s, cap. 02 79 → 93 s, cap. 04 75 → 87 s, cap. 05 102 → 126 s, Kaiser 53 → 61 s, cap. 07 67 → 91 s. Facile salta le note fuori griglia (sedicesimi e sincopi).
Test headless: test_minigames 148, test_story_rhythm 60, test_adventure 105, test_immersion 60, test_hero 100, test_ch00–06 e market superati; catture 14 + 12 + 14. Nessun ascolto né prova su dispositivo da parte mia.

## V9.9.4 · Ritmo: obiettivi in pausa, frasi di Bachira punite

- **Pausa**: mostra gli obiettivi delle stelle (precisione per ★, ★★, ★★★, sfida della terza stella), la precisione finora e, nella storia, le ★★ necessarie per andare avanti.
- **Cap. 02 botta e risposta**: toccare i cerchi gialli di Bachira ora è un errore (combo azzerata, Pressione +1, sfida "zero errori" persa) e ogni tocco annulla un PERFETTO nella precisione. Il cerchio toccato diventa rosso. Spammare non conviene più.
Test headless: test_story_rhythm 60 PASS, test_minigames 148, test_adventure 105, test_ch02 superato; 12 catture storia. Nessuna prova su dispositivo.

## V9.9.3 · Tutta la storia a Ritmo, sblocco con 2 stelle, abilità Ego

- **Ogni prova della storia è un brano Ritmo**, dialoghi e panel invariati prima e dopo. Cap. 00 "Il replay" (tutorial, chiusura col sinistro). Cap. 01 "Tre varchi" contro Rin. Cap. 02 "Il terzo uomo": botta e risposta con Bachira (le sue frasi sono cerchi vuoti, poi le ripeti). Cap. 03 "Quattro cambi di lato". Cap. 04 "Punto cieco": note che compaiono tardi e muro. Cap. 05: intro manga, poi "Il tunnel" (battito, respiro, partita). Cap. 06: un brano per club (München, Manshine, Barcha, Ubers, Paris X Gen) per il provino, poi "Kaiser" con boss per tutto il brano e tempo che sale 120 → 144 BPM. Cap. 07 "Il settimo": tutte le meccaniche, prima del contratto.
- Ego Striker esce dalla storia (resta nel menu Minigiochi). Partite 3v3/4v4, Smarcamento e 2v2 non sono più usati nella campagna; il codice resta.
- **Sblocco con 2 stelle**: senza ★★ il risultato mostra solo Riprova ed Esci. Il capitolo successivo si apre solo dopo.
- **Livello minimo crescente**: cap. 00–03 da Facile, cap. 04–06 da Normale, finale cap. 07 solo World Class. Nel riepilogo il pulsante Livello salta i livelli non ammessi.
- **Abilità Ego** sbloccate con gli XP della campagna (non si spendono): Seconda vita (40 XP, un errore in più), Istinto da bomber (80 XP, Flow più rapido), Metavisione (140 XP, 3 s al 75% una volta per brano, pulsante META o tasto S), Corpo a corpo (200 XP, primo fallo gratis). Uno slot, due dal cap. 05. Si equipaggiano dal riepilogo della prova.
- **Menu Minigiochi**: selettore ◀ ▶ con tutti i 13 brani, stelle totali.
- Compiti dei cap. 01–05 riscritti per il Ritmo. Le stelle di Kaiser contano nel cap. 06.
- Musica: 10 brani segnaposto nuovi generati (sostituibili: file, BPM, offset e mappa del tempo nella traccia).
Test headless: test_story_rhythm 56 PASS (nuovo), test_minigames 148, test_adventure 105, test_immersion 60, test_hero 100, test_polish 34, test_ch00–06 e test_ch06_market superati. 11 catture storia + 14 minigiochi controllate. Nessuna prova su dispositivo.

## V9.9.2 · Ritmo: catene, falli, muro, cambio di tempo, boss, sfide, classifica

- **Catene** (note legate in oro): vanno prese tutte, se ne manchi una si perde l'intera catena, colpi compresi. Bonus se completa.
- **Falli** (note rosse con X): toccarli costa 2 Pressione, lasciarli passare è pulito.
- **Muro**: la nota scende nella corsia sbagliata e passa in quella vera all'ultimo, quando compare il muro del difensore.
- **Cambio di tempo**: il BPM cambia a metà brano (cap. 01 finale 112, cap. 03 finale 124, cap. 05 respiro 78 → 88 → 98). Griglia, note e musica seguono la stessa mappa ("tempo" nella traccia).
- **Boss rivale**: nelle fasi centrali del cap. 01, se sbagli con almeno 5 di combo Rin te la ruba. 8 colpi di fila la riprendono, altrimenti a fine fase è persa.
- **Sfide per la terza stella**: cap. 01 zero errori, cap. 03 combo 100, cap. 05 PERFETTO almeno 90%. Visibili in alto e nel risultato.
- **Classifica personale**: top 5 per traccia e livello (punteggio, precisione, stelle), salvata in minigames.cfg, evidenziata nel risultato.
- Nuove fasi: cap. 01 Catene (con Rin boss); cap. 03 Falli e Muro. I finali combinano tutte le meccaniche della traccia.
- La musica resta sostituibile: ogni traccia indica file, BPM, offset, lead_in e mappa del tempo. I brani generati sono segnaposto.
Test: tests/test_minigames.gd 146 PASS headless; test_adventure 99, test_polish 34, test_ch01/03/05 superati; 14 catture controllate. Nessuna prova su dispositivo.

## V9.9.1 · Ritmo: musiche nuove e livello World Class

- **Musiche nuove**, una per capitolo. Le scrive da zero tools/minigames/gen_music.py (numpy + scipy, Ogg Vorbis). Cap. 01: elettronica dark con accordi supersaw in sidechain, arpeggio in sedicesimi e melodia. Cap. 03: electro-rock con power chord stoppati, backbeat e doppia chitarra solista. Cap. 05: cinematico, dal battito del cuore con pianoforte agli archi, ai tom e all'inno finale. Ogni fase apre uno strato. Prima di ogni fase ci sono rullata, riser e impatto, poi un piatto all'ingresso. Effetti: delay ping-pong e riverbero. Griglia e durata invariate.
- **Livello World Class** sopra Egoist: finestre ±32/±75 ms, scorrimento ×0,70, 3 errori di fila concessi, note extra sul pollice libero (197/250/177 note contro le 175/228/155 di Egoist). Selezionabile dal menu Minigiochi e dal riepilogo della prova nella storia.
Test: tests/test_minigames.gd 129 PASS headless (Godot 4.6 locale). test_adventure 99, test_hero 100, test_polish 34, test_ch01/03/05 superati. Undici catture controllate. Nessuna prova su dispositivo: ascolto e sincronizzazione da verificare su Android.

## V9.9.0 · Minigiochi dentro la storia

Su richiesta: Ritmo ed Ego Striker entrano nella campagna. Il QTE resta fuori (da rifare).
- **Cap. 01**: Ritmo "Tre varchi", poi Ego Striker "Il primo passaggio" come tiro finale. Sostituisce il tocco su 3 corsie.
- **Cap. 03**: Ritmo "Quattro cambi di lato", poi Ego Striker "Contro Rin" (3 momenti). Sostituisce Dribbling su 3 corsie e lo scenario 8.
- **Cap. 05**: dopo l'intro manga, Ritmo "Il tunnel", poi la partita 4 contro 4.
- Cap. 02, 04 e 06 invariati (3v3, Smarcamento + 2v2, provino/mercato/duello).
- **Stelle → XP e Flow**: migliori stelle per capitolo salvate nel checkpoint; +5 XP per stella a fine capitolo, +2% di Flow iniziale per stella nelle partite (massimo +20%). Mostrate nel risultato e nel dossier.
- **Corridoio facoltativo**: dopo i dialoghi compare una schermata "Prossima prova" con missione, passi del capitolo, livello del Ritmo, stelle e Flow. "Inizia la prova" parte subito; "Blocco 09 · facoltativo" apre il corridoio come prima.
- Ritmo in storia: "Continua" a fine traccia, anche dopo una sconfitta (senza stelle). Pausa → Esci torna al blocco. Ego Striker in storia: "Continua" a fine livello, "Blocco" esce, dopo 2 azioni fallite compare "Prosegui con penalità". Il finale usa un salvataggio separato (user://grise_story_hero.json) e non sblocca la mappa dei Minigiochi.
- Testi: missioni cap. 01 e 05 aggiornate, nota della Sala video corretta (sequenza di quattro tocchi su 3 corsie), versione del menu test non più fissa a V9.7.4.
- Salvataggi vecchi: le fasi "hub" e "play" restano valide; la nuova fase "brief" è accettata dal caricamento.
Test (Godot 4.6 headless locale): test_adventure 99 PASS (campagna completa fino al contratto passando da Ritmo ed Ego Striker, ripresa a metà Ritmo), capitoli 00-06, story_pair, story_content, visual (schermata prova senza sovrapposizioni), immersion, polish, balance, minigames 121, hero 100, hud, replay, flow, camera, 4v4, defense, match engine, football. 7 catture controllate (tests/render_story_minigames.gd; il risultato del finale è forzato dallo script). Nessuna prova su dispositivo.

## V9.8.2 · Ego Striker: niente rallentatore, pressing, piazzati

Su richiesta: rallentatore tolto, gioco sempre a velocità reale.
- **Feedback forti**: scritta grande che compare e sfuma (GOL!, PARATA!, RESPINTA!, INTERCETTO!, SCIVOLATA!, USCITA BASSA!), vibrazione su Android (gol, contatti, ricezione).
- **Pressing**: quando un compagno riceve, i difensori entro 7 m lo attaccano dopo il loro tempo di reazione e, se aspetti troppo, entrano in scivolata (azione persa, si può riavvolgere). Il portiere esce basso sul portatore dentro l'area. Il giocatore che scivola si abbassa e si inclina.
- **Compagni**: dopo il passaggio chi ha passato va a prendersi il ritorno (dai-e-vai), chi è largo si sovrappone sulla fascia, chi è centrale taglia verso il primo palo.
- **Portiere**: tiri forti o lontani dal corpo vengono respinti (non bloccati) e la palla resta giocabile per la ribattuta.
- **Calci piazzati**: livello 11 Punizione (barriera di 3 a 9 m che salta sul tiro) e livello 12 Calcio d'angolo (il primo pallone parte sempre alto). Mappa a 12 livelli (36 stelle).
Test: test_hero 100 PASS (pressing e scivolata, uscita bassa, dai-e-vai, sovrapposizione, barriera, angolo alto, nessun rallentatore, 15/15 momenti vincibili), test_football, minigames 121, adventure, hud, replay, defense, 4v4, flow, camera, capitoli 00-06 ok. 10 catture controllate. Nessuna prova su dispositivo.

## V9.8.1 · Ego Striker: lunghezza del tratto, tiro solo verso porta, AI

Su richiesta: la velocità del dito non conta più.
- **Passaggio o tiro** dipende da dove finisce la linea: su un compagno o nello spazio = passaggio; nello specchio = tiro, solo entro 25 m e con la porta davanti (entro 70°), altrimenti "FUORI TIRO" in rosso e non parte nulla. Conta solo dove si alza il dito: una linea che attraversa la porta verso l'angolo finisce nell'angolo.
- **Potenza dalla lunghezza** del tratto; **palla alta automatica** se la linea passa sopra un difensore o supera 22 m.
- **Fisica plausibile**: la linea diventa una sola curva (arco con rigonfiamento massimo 30% della distanza, effetto massimo 45, mai invertito). Cerchi e zig-zag non vengono seguiti.
- **AI**: il portiere esce sulla linea palla-porta per chiudere l'angolo e in tuffo copre 1,3 m sotto 1,9 m di altezza (para i tiri centrali, gli angoli lo battono); dopo un passaggio i compagni attaccano primo palo, secondo palo, dischetto e lati dell'area. Solo in Ego Striker.
- h06: Barou in mezzo al cross (palla alta automatica); testi dei livelli aggiornati.
Test: test_hero 85 PASS (linea e curva unica, potenza da lunghezza, palla alta automatica, tiri fuori portata rifiutati, portiere, inserimenti, 13/13 momenti vincibili con l'AI nuova), test_football 1095, test_minigames 121 (Ritmo V9.7.8 unito), adventure 80, hud 13, smoke ok. Catture controllate rigenerate. Nessuna prova su dispositivo.

## V9.8.0 · Ego Striker: tiro disegnato stile Score! Hero

Nuova modalità **Ego Striker** (Minigiochi → Ego Striker) che riprende il ciclo di gioco di Score! Hero con nomi, grafica e storia nostri. Codice e documenti di Score! Hero non sono pubblici: meccaniche ricavate da recensioni e gameplay.
- **La palla segue la linea disegnata**: il tratto viene proiettato sul campo e trasformato, prima del calcio, in un programma di effetto per ogni passo (inseguimento della linea con lo stesso integratore del gioco). In volo nessuna correzione; qualsiasi contatto annulla il programma, quindi difensori e portiere possono sempre intercettare. Se la linea è troppo stretta per la velocità, il tiro rallenta finché la palla riesce a seguirla.
- **Velocità dello swipe = forza**: lento rasoterra morbido, veloce più forte; sui passaggi uno swipe molto veloce alza la palla (scavalca la linea). Linea che finisce nello specchio = tiro all'altezza disegnata. Barra forza e indicazioni RASOTERRA / PALLA ALTA / TIRO mentre disegni.
- **Aggancio morbido**: se la linea finisce entro 2,6 m da un compagno, la coda piega sui suoi piedi. Cerchio di arrivo e cerchi rossi sui difensori che toccherebbero la palla.
- **Ricezione e colpi di prima**: chi riceve si gira verso la porta; finestra di 1,5 s con indicatore DI PRIMA / AL VOLO / DI TESTA. Rallentatore quando la palla arriva al compagno e sul tiro in porta (passi fissi a 60 Hz, solo il tempo reale si allunga: fisica deterministica).
- **Livelli**: mappa con 10 livelli del cap. 01 (gameplay/hero_levels.json), sbloccati in fila; scheda pre-livello con contesto e obiettivi; livelli a 1-3 momenti; 3 stelle (completa + 2 obiettivi tra tiro a giro, senza riavvolgere, assist, di prima, di testa, al volo, da fuori area, passaggio alto, numero di passaggi, marcatore). 2 riavvolgimenti per livello; azione fallita → Riavvolgi o Riprova; gol → replay, stelle, Avanti. Progressi offline in user://hero_progress_v1.json. Niente energia, monete o pubblicità.
- Allenamento libero e campagna invariati: il nuovo percorso si attiva solo in Ego Striker.
Test: nuova suite tests/test_hero.gd (75 PASS headless, Godot 4.6 locale): linea seguita entro 0,45 m, tiro a giro nell'angolo disegnato, determinismo, forza da swipe, palla alta che scavalca, rewind, layout dei 10 livelli, tutti i 13 momenti vincibili con una linea disegnata, cross di h06 colpibile di testa (1,28 m), stelle e salvataggio, scena e menu. Regressioni locali: test_football 1095, test_minigames 92, adventure 80, hud, replay, defense, 4v4, match, editor, AI, camera, flow, capitoli 00–06 superati; smoke test ok. test_audio fallisce anche sulla base (audio non generato in locale). Sette catture controllate (tests/render_hero.gd, simulazione avanzata dallo script, linee sintetiche). Nessuna prova su dispositivo: feeling dello swipe e soglie di velocità da tarare su Android.

## V9.7.8 · Ritmo: niente Cambio lato, finale con tutte le meccaniche

- Rimosso il Cambio lato (nota da trascinare) da gioco, tracce e test, su richiesta.
- Ogni fase introduce un comando. La fase finale li ripete tutti a blocchi e poi insieme nello stesso blocco: cap. 01 finte, marcatura e doppio passo; cap. 03 lunghe, finte, doppio passo e scivolata; cap. 05 battito, respiro, flash e due blocchi di inversione. L'inversione ora è un intervallo di battute ("inverts" nella traccia), non solo una fase intera.
- Tracce rigenerate: cap. 01 ~84 s, cap. 03 ~94 s, cap. 05 ~105 s. Musica rigenerata sulla nuova griglia.
Test: tests/test_minigames.gd 121 PASS headless, con un controllo per traccia che il finale contenga ogni meccanica delle fasi precedenti. Undici catture controllate. Nessuna prova su dispositivo.

## V9.7.7 · Ritmo v3: livelli, musica originale e nuove meccaniche

- **Musica**: tre brani originali generati da tools/minigames/gen_music.py (numpy, Ogg Vorbis in story/minigames/music/). Sono costruiti sulla griglia della traccia: ogni fase aggiunge uno strato (cassa e basso, rullante e accordi, charleston e arpeggio, melodia, finale con sedicesimi). Ci sono un crescendo prima di ogni fase e un piatto sul primo colpo. Le percussioni generate a runtime restano come riserva.
- **Livelli** (menu Minigiochi → Livello): Facile (finestre ×1,5, scorrimento più lento, niente note "min 1", 8 errori concessi), Normale (±50/±110 ms), Egoist (±40/±90 ms, scorrimento ×0,82, note extra sul pollice libero). Il livello si salva nelle preferenze. Il QTE conserva il suo interruttore "assistito".
- **Pressione**: 5 errori di fila (8 in Facile) fanno perdere il duello con 0 stelle. Un colpo riuscito azzera la barra.
- **Nuove meccaniche**: Marcatura (cap. 01, Rin copre una corsia e le note compaiono a metà corsia), Cambio lato (cap. 03, tocca e trascina il pollice nell'altra metà; da tastiera premi l'altro tasto), Inversione (cap. 05, SX e DX scambiati per una fase). Fasi finali più dense con raffiche di crome e terzine.
- Tracce: cap. 01 ~82 s, cap. 03 ~107 s, cap. 05 ~97 s; note Facile/Normale/Egoist 125/145/167, 173/219/244, 107/125/146.
Test: tests/test_minigames.gd 118 PASS headless (Godot 4.6 locale). test_adventure 80, test_story_pair 4, test_polish 34, test_immersion 60, test_visual e test_hud 13 superati. Undici catture controllate. Nessuna prova su dispositivo: sincronizzazione della musica e trascinamento del Cambio lato da verificare su Android.

## V9.7.6 · Ritmo v2: grafica e fasi progressive

Ritmo rifatto graficamente e più lungo: corsie in prospettiva con griglia che scorre, cerchi di colpo a terra, barre Flow e Duello, pillole delle fasi in alto, fascia di annuncio a ogni nuova fase, sprite di Grise e del rivale con aura in Flow, risultato con stelle e statistiche.
- Fasi progressive per traccia (velocità crescente): Tocco → Finte → Doppio passo → Scivolata → Tiro. Nuove note: **scivolata** (viola, swipe verso l'alto o W/Su, da non toccare), **doppio** (due lati insieme, bonus), **tiro** (due lati insieme, spinge il duello).
- **Flow**: si carica con i colpi, a pieno 8 s di punti ×2. Moltiplicatore combo fino a ×4. **Duello**: ogni frase completata spinge la barra contro il rivale; errori e finte toccate la abbassano.
- Tracce rigenerate da tools/minigames/gen_charts.py: cap. 01 112 note ~66 s, cap. 03 201 note ~96 s, cap. 05 91 note ~78 s.
Test: tests/test_minigames.gd 92 PASS headless (Godot 4.6 locale); nove catture controllate (tests/render_minigames.gd). Nessuna prova su dispositivo. QTE invariato, da ridisegnare.

## V9.7.5 · Minigiochi Ritmo e QTE (sezione di prova)

Nuova voce **Minigiochi** nel menu principale, separata dalla campagna: Tiro disegnato (allenamento libero esistente), Ritmo e QTE giocabili uno per uno. I record (stelle) si salvano in un file a parte e non toccano autosave o salvataggio manuale.
- **Ritmo** (story/minigames/rhythm.gd): due corsie, metà sinistra dello schermo = sinistro, metà destra = destro; tasti A/D o frecce su Windows. Note tap, lunghe (da tenere) e finte (F, da non toccare). Finestre ±50 ms perfetto, ±110 ms buono, larghe ×1,5 in modalità assistita. Base ritmica originale generata a runtime alla velocità della traccia; orologio agganciato alla posizione audio, regolabile con il ritardo audio (−200/+200 ms) nel menu Minigiochi. Tre tracce JSON: cap. 01 Tre varchi (Rin legge le abitudini), cap. 03 Quattro cambi di lato (sinistro = note lunghe), cap. 05 Il tunnel.
- **QTE** (story/minigames/qte.gd): momenti "lettura" su campo fermo dall'alto con 3 opzioni; la scelta giusta è calcolata dalle posizioni (linea libera, avanzamento, bonus tiro), non fissata a mano. Momenti "parata" contro il Kaiser Impact con finta. Cinque pacchetti JSON: cap. 00, 02, 04, 05 e Kaiser.
- Nessuna modifica a fisica, motore, scenari o capitoli. I minigiochi non sono ancora inseriti nel flusso della storia.
Test: nuova suite tests/test_minigames.gd (81 PASS headless con Godot 4.6 locale), test_adventure 80, test_hud 13, test_football 1095 PASS, suite dei capitoli 00–06, story_pair, story_content, visual, immersion, polish, balance e sprite_library superate; smoke test della scena principale senza errori. Sette catture controllate (tests/render_minigames.gd, orologio avanzato dallo script). Nessuna prova su dispositivo: sincronizzazione audio, multitouch a due pollici e leggibilità da verificare su Android.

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

## 9.7.1 • Neo Egoist League

- Aggiunta selezione esplicita dei cinque club, colloqui originali per ruolo del Master, due risposte per ciascuno, focus di crescita persistente e accesso QA al capitolo 06 (anche diretto alla selezione).
- Ripresa del colloquio e della risposta; aggiornamento del nome del club nei checkpoint legacy senza ripetere lo scouting già avviato. Conservati indice e prove di scouting e isolamento dei salvataggi QA.
- Riutilizzo esclusivo di asset locali; nessuna modifica al motore calcistico o ai dati narrativi dei capitoli 00–05 e 07. Nessuna nuova abilità associata al focus.
- Locale Godot 4.8: sette GLB validati, import e smoke test riusciti; 31/32 suite headless superate, 646 controlli del capitolo 06 e 1095 PASS football. Test visuale: sei errori di input sintetico riprodotti identici sulla baseline V9.6.1; nessuna regressione nota in questo confronto.
- CI ufficiale Godot 4.6: aggiunti test capitolo 06 su sorgente e pacchetti Windows/Android e 11 screenshot controllati. Risultato, export e rendering da verificare. Test su dispositivo fisico, asta, nuove illustrazioni e nuove prove ancora aperti.

## 8.0.0 • build offline di prova

- Allineati titolo e versioni. Conservati identificativo Android e cartella dei salvataggi. Escluso il laboratorio di movimento dai pacchetti.
- Godot 4.6 in locale, 24 suite superate, 1952 controlli PASS, copertura scenari 48/48. Alcune suite producono avvisi ObjectDB alla chiusura. Firma Android v2 e v3 verificata.
- Test di campagna sui dati estratti da APK e incorporati in EXE fino al ricaricamento del finale. Aggiunto alla CI. Rendering e funzionamento nativo su telefono e Windows ancora da verificare.

## 7.4.0 • Espressioni e ritmo

- 32 battute, 16 richiami alle scelte e migrazione delle seconde scene. Nove ritratti e transizione continua tra battute.
- Tema originale di 40 secondi in loop, volume variabile, preferenza persistente ed effetti sulle scelte e sui risultati.
- Lettura della finta ai livelli superiori. Su 40 ingressi per livello verso il marcatore, il possesso resta a Grise 14, 8, 6 e 2 volte contro 14, 8, 8 e 8 nella V7.3. In direzione opposta resta a Grise 40 volte su 40 in ciascun livello. Campione sintetico definito in tests/test_balance.gd.

## 7.3.0 • Immersion
- Scatto con finta e taglio senza palla nella simulazione. Rilevamento dei contrasti durante l’azione, limiti del campo, snapshot, replay, pannelli manga.
- Camminata nelle stanze, postazioni, prove di potenza e precisione, ricordi. Separata la schermata di conversazione per evitare di aggiornare un avatar già rimosso.
- Firma persistente, contratto e carta PNG. Regalo accessibile dopo la firma. Test di integrazione headless Godot 4.7.2. Verifica visiva ed export grafici su dispositivo ancora aperti.


## 7.2.0 • Visual
- Due atlanti WebP e un inserto dalla roadmap. Interfaccia manga, scelte dinamiche, camera offensiva dedicata e riepilogo XP. Nessuna modifica ai dati di salvataggio.
- Test headless Godot 4.7.2 a 1280×720. Corretto il margine fra palla e comandi inferiori. Catture di scena e collaudo grafico su dispositivo da verificare.


## 7.1.0 • Story
- Sami e Nico rimangono nel prologo esterno. Le scene interne e le indicazioni in campo usano i personaggi del progetto.
- 211 battute di scena, 52 risposte, 6 incarichi, salvataggi per scena e migrazione V7.0. Verifiche headless delle risposte, dell’archivio e delle ricompense uniche. Immagini e verifica su telefono ancora aperte.


## 7.0.0 • Adventure
- Prima campagna giocabile con menu, dialoghi JSON, archivio, inventario, bonus, blocco e prove brevi. Storia originale per Marco.
- Aggancio ai turni 3v3 e 4v4, ripresa dagli ultimi turni confermati, prova offensiva 2v2 con portiere. Corretto il caricamento numerico del timer e invertita la disposizione iniziale quando parte il compagno.
- Test headless Godot 4.7.2 per percorso e salvataggi con esiti controllati, più quattro sequenze fisiche 2v2. Da provare su dispositivo e con rendering. Dialoghi e grafica provvisori, niente nuove animazioni.


## 5.10.0 • Motion Lab
- Scena debug isolata, confronto con i rig di partita, otto GLB forniti, shader toon, espressioni, pesi e proiezioni delle caviglie. Tangenti automatiche disattivate per i GLB senza UV.
- Timeline a 30 fps e campioni di rilascio a 100/290 ms. Misura dei vertici di scarpa, suola e tacchetti rispetto a una palla fissa. Con Grise il tiro di prima mostra un distacco di circa 82 cm, il tiro normale una compenetrazione di circa 8 cm nel riferimento statico. Le clip di partita e la fisica rimangono invariate.
- Godot 4.7.2 locale, headless. Import e smoke test, 131 verifiche del laboratorio, 1095 verifiche football. Avviso di risorse audio residue alla chiusura. Da verificare rendering, prestazioni Android e contatto effettivo della scarpa. Le catture CI sono dimostrazioni controllate.

## 5.9.8.3 (Tactical Memory — CI success 48973682905)
- Record actual allied pass/lob lane after 2 m of uncontested travel; commit only confirmed turns, retaining last eight observations.
- Bounded one-defender lateral adaptation (1.2 m) when sufficient dominant-lane evidence exists. No input prediction, no physical stat boost.
- Preserve rewind, checkpoint compatibility, training isolation and reset on new match. Add 41 assertions for 3v3/4v4.
- Memory is lane-only and match-local; thresholds provisional. 2v2, balance, advanced dribbling, device playtest remain open. No artistic changes.

## 5.9.8.2 (Autonomous Opponents — CI success 48973161460)
- Add visible-state utility ranking of legal pass, carry and shot candidates, with character action preferences in both integrated formats.
- Chain physically completed rival actions in the same scene; commit before the human gesture, cap at four opponent decisions per situation without synthetic goals.
- Resolve allied swept contacts, intended rival receptions and goal-line crossing order; allow counterattack with the actual recovering ally. Preserve guided defense drills.
- Add 36 assertions; memory, 2v2, advanced dribbling and balance remain open. No artistic changes.

## 5.9.8.1 (Individual AI — CI success 48972218879)
- Add individual utility profiles, bounded off-ball lane refinement for both teams, contextual rival pass ranking and follow-up shot placement. Preserve scripted drill action types and human defensive intervention.
- Add 15 dedicated assertions, keep the 46 shared-team/roster checks and previous regression suites. No changes to art, physical attributes, or difficulty parameters.
- Autonomous rival pass/carry/shoot selection, 2v2 integration, tactical adaptation and balancing remain open.

## 5.9.8 (Unified team AI)
- Shared globally optimized unique marking, role stability and defensive support in 3v3/4v4.
- First CI 48971687192 passed all 46 roster/team assertions but failed a stale expected count; corrected in f8eb9d4. Full rerun 48971983565.

## 5.9.7 (4v4 — CI da verificare)
- Add 4v4 format with four outfield players per team and auxiliary Blue Lock Man; two generic slots reuse existing models, no art changes.
- Extend offensive AI, reception, contact, coverage, camera, replay, checkpoints, and Scenario Lab to variable 7/9 entities. Initial collective support during defense; Grise still makes the intervention.
- Preserve 3v3, legacy checkpoint and training behavior. Add 26 integration assertions and CI exports. First CI 48970614375 failed in Scenario Lab: typed player ID assignment and unassigned animations on hidden actors. Fix both; rerun 48970791693 pending verification.
- Prepare V5.9.8 tactical AI/balance plan. No final tuning, new character art or physical Android playtest claimed.

## 5.9.6 (Full Match 3v3 — CI completata)
- Add six alternating attacking and defending situations with fixed teams Grise/Isagi/Bachira and Rin/Barou/Nagi.
- Confirm actual goals or neutral turns; keep checkpoint, replay isolation, retry and legacy checkpoint support.
- Recover into counterattack; rival interceptions and failed pressing can lead to a defendable shot without resetting positions.
- Add match tests and update CI artifact labels. CI 48969895954 passed all suites and both exports. Not a continuous free-roaming match; collective defense, playable goalkeeper, balance and physical Android testing remain open. No artistic changes.

## 5.9.5 (Defensive Gameplay — CI completata)
- Add isolated deterministic defense module: Grise follows drawn ground waypoints with finite acceleration; rival pass, carry and shot; swept contact and distinct failed/recovered/blocked results.
- Three selectable drills, four difficulties, live counterattack after recovery, pause/rewind and replay isolation. No changes to character assets, arena or offensive physics.
- Add defense tests to full CI. Match-integrated defense, collective marking and player goalkeeper remain open.
- V5.9.4 CI run 48966880949 completed successfully; V5.9.5 CI run 48967975055 passed all suites, 48/48 standard scenarios and both exports. Physical device testing remains open.

## 5.9.4 (Match Engine — verifica pendente)
- Add six-turn offensive match mode using existing scenarios, provisional/confirmed scores, win/draw/loss, pass and kick totals, and isolated JSON checkpoint.
- Rewind/reset discard provisional outcomes; replay never confirms points. Resume restarts the last unconfirmed turn. Training and custom editor remain independent.
- Rivals receive simulated points for failed objectives; interactive defending and real 3v3/4v4 remain future work.
- Add match state and HUD regression suite to CI. No claim of successful new CI or Android device test yet.

## Verification update — 2026-12-12
- [V5.9.3 CI run 159](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882) completed successfully including all regression suites, 48/48 standard scenario coverage, 20 gameplay captures, 21 portrait renders, Windows and signed Android debug exports.
- V5.9.2 and V5.9.1 full CI runs also confirmed successful. Historical entries below retain the implementation history; "pending" refers to their original checkpoint, not the current baseline. Physical device and campaign testing remain open.
- README and ROADMAP synchronized with actual controls, current scope and remaining original campaign requirements. Next: V5.9.4 Match Engine. No gameplay changes in this documentation update.

## 5.9.3 (Audio and Sound Design)
- Generate 24 original WAVs offline, bounded spatial audio pool, dynamic music, individual Flow cues, contact/step/goal/UI sounds and replay event playback.
- Persistent four-channel volume settings with previews. Restore camera explicitly before result-screen captures; no simulation change.
- Add 16 audio checks, audio settings screenshot, package WAV assets. V5.9.2 full CI succeeded; V5.9.3 full CI succeeded (run 159).

## 5.9.2 (UI and UX)
- Compact sports HUD, touch targets, holder portrait and Flow card, unified dark-blue theme, modal pause menu and animated success/failure panels.
- Preserve scenario selection, difficulty, editor, replay, camera and rewind. Add UI checks and actual screenshots. V5.9.1 and V5.9.2 CI completed successfully.

## 5.9.1 (Flow and abilities)
- Deterministic Flow gauge, arm/cancel, one-action consumption and pass-based recharge. Grise shot speed, Isagi lane guidance and direct shot, Bachira run speed and curved delivery. Higher difficulty enemy rotation: Rin reaction, Barou press, Nagi aerial control. Rewind restores charge and rival rotation.
- Character-colored aura, HUD and recorded replay effects; 27 new checks and three real in-game captures. Existing normal engine behavior unchanged when Flow disabled; training starts with full gauge. V5.9 CI passed both exports.

## 5.9 (Scenario Lab)
- Tactical visual editor with drag placement, 0.25 m grid, initial holder, required receiver, goal/pass objective and difficulty. Twelve built-in templates, local validated JSON library and live custom playtest.
- Custom tests never overwrite standard progress. Existing replay, camera and engine preserved.
- Add 25 validation/persistence/integration checks and three real editor/playtest captures. V5.8.1 passed all CI steps; new editor CI pending.

## 5.8.1 (replay)
- Record bounded visual snapshots of the last kick; interpolate ball, actors, clip positions and facial weights. Three camera angles, three rates, restart and exit. Auto replay after a goal with cinematic direction enabled.
- Freeze simulation during playback; restore camera, live visuals and UI on exit. Clear recording on reset and rewind. No changes to football engine or global time scale.
- Add 18 replay checks and three real recorded-shot replay screenshots. V5.8 CI passed 48/48 scenarios and both exports.

## 5.8 (cinematic camera)
- Optional auto framing of passes, shots, curved shots and goals; smooth transitions back to Hero with manual view and aiming precedence.
- Eight camera checks, seven real Godot captures including actual simulated pass and shot, controlled goal demonstrations. Retain arena polish and existing football mechanics.
- Replay and slow motion deferred to 5.8.1. CI/device validation pending.

## 5.7.1 (arena polish)
- Add procedural metallic seams/rivets, structural braces, richer turf and lighting pools, animated screens and 2x MSAA.
- Goal-state driven cosmetic net ripple and display status; reset effects on rewind and scenario reset. Physics unchanged.
- Six additional arena tests and four actual Godot screenshots, including a controlled goal-effect demonstration. Device performance pending.

## 5.7 (arena base)
- Procedural turf, batched markings and sloped goal nets, modular indoor walls, LED strips, access doors, signs and camera-aware roof.
- Rebalance field lighting with cool fill, keep deterministic football and provisional facial character models unchanged.
- Add 14 arena assertions and three actual gameplay captures. CI and mobile visual performance pending.

## 5.6.1 facial polish (CI pending)
- Five blend shapes and visual-only automatic blink, focus, joy, effort and surprise linked to play state. Character Lab supports expression selection.
- 49 additional runtime checks, exported morph target validation and a 21-frame real Godot portrait render suite. Gameplay untouched.

## 5.6.1 (character art, CI pending)
- Replace shared recolored hair locks with individually authored swept geometry and scalp caps, distinctive eye openings, eyeliner, irises, eyebrows and jaw proportions. Add synthetic keeper face plate and visor.
- Add portrait framing and animation pause to Character Lab; verify facial/hair components and preserve skin and clip tests.
- Keep gameplay unchanged. V5.6 CI run 75 passed, 48/48 configurations and both exports; new art needs visual approval.

## 5.6 (character overhaul, CI pending)
- Generate seven individually proportioned characters with signature hair locks, facial and kit detail, material-batched geometry and 15-joint weighted skin.
- Preserve six authored animations, add three-band toon lighting, selective ink outlines and bone-attached shirt numbers.
- Add separate CharacterShowcase scene; validate normalized joint weights and imported rigs/animations. CI packages regenerated source assets; raw branch archive requires regeneration.
- Final artistic likeness, facial rig, refined deformation and motion quality require further review. V5.5.4 CI run 62 passed, 48/48 scenarios and both exports.

## 5.5.4 (control and spin, CI pending)
- Improve friendly first-touch control for high-speed passes (42 + 6 × individual control in m/s relative speed), retaining actual contact height/radius, opponent interceptions, and contested balls.
- Increase automatic kick spin with speed/distance and solve initial heading against the target, reducing spin only when the requested bend is not physically reachable. Compare the raw stroke and projected arc in both directions. No in-flight steering.
- Add 33 regression checks for actual fast receptions, rival deflections, and visible left/right curved passes and shots. V5.5.3 corrected CI run 57 passed, including 48/48 configurations and both exports.

## 5.5.3 (advanced gameplay, CI pending)
- Add catch/parry distinction from impact speed, reach and height, dissipative live rebounds and contact event feedback.
- Allow an optional quick gesture within 450 ms of reception to strike the ball from the actual impact point, including elevated contacts. Keep direct reception state in rewind. Visual first-time and keeper animations are provisional.
- Refine endpoint-aware curve fitting and replace the giant range outline with a compact directional guide. No manual kick modes or predicted replacement strokes.
- Add 63 regression assertions; repeat scenario search. V5.5.2 CI run 49 passed, including 48/48 configurations and both debug exports.

## 5.5.2 (unified gesture, CI pending)
- Remove kick type and power selectors from the HUD. Display only the original drawn stroke and a directional range outline.
- Fit the signed bend by minimizing screen-space distance between the stroke and simulated free flight on release. Power and loft depend on distance; goal target elevation is derived from the gesture endpoint.
- Initial range: 38 m, 110 degrees either side of holder facing. Extreme or contradictory strokes remain approximations; no in-flight steering.
- Add 21 automatic-kick checks and run scenario search using only the unified kick. V5.5.1 CI run 42 passed with 48/48 configurations.

## 5.5.1 (CI pending)
- Detect first ball contact against moving players continuously, including ball height, and resolve contacts chronologically. Deflections start at the actual contact point.
- Smooth the visual first touch over 180 ms, pause aiming during that transition, ease actor turns and update animation speed continuously.
- Add 51 contact geometry checks; rerun the full scenario search. V5.5 baseline CI run 38 passed, including 48/48 scenario configurations and both debug exports.

## 5.5 (gesture physics, CI pending)
- Fit a single signed arc from the drawn gesture and use inverse fixed-step simulation to aim towards the endpoint. No in-flight steering or endpoint snapping.
- Show a single blue physically realizable path instead of separate raw and yellow preview paths. Extreme or contradictory gestures are approximated, not reproduced literally.
- Add 90 shot endpoint and curvature regression checks. V5.4.1 completed CI and bounded search found a solution for 48/48 configurations; new mechanics must be revalidated.

## 5.4.1 (CI pending)
- Update chase assignments at 0.20 s intervals with incumbent hysteresis; retain unique goal-side cover assignments with a continuity preference.
- Add bounded separation steering using a shared position snapshot, without teleportation or guaranteed reception.
- Add 144 regression assertions and a bounded winning-sequence search for 12 scenarios at 4 difficulty levels. Unresolved search cases are reported, not treated as proof of impossibility.
- Device playtesting and subjective quality assessment remain outstanding.

## 5.4
- Introduce differentiated character roles, primary chasers and off-ball runs; 144 tactical tests added. CI run 28 succeeded including both debug exports.

## 5.3 (partial, CI pending)
- Reject unsupported kick types and non-finite gesture inputs before mutating state.
- Clear transient launch and timing state on reset and rewind.
- Add 350 parameterized checks (100 rolling, 100 mirrored spin, 144 launch/rewind, 6 invalid inputs) to the existing football regression script. These do not replace full match, UI or device tests.
- No Android device validation or campaign integration yet. Existing camera and asset checks remain unchanged.

## 5.2 (in development)
- Elevated Hero camera with adjustable orbit, zoom and pan; smooth interpolation for preset transitions and receiving decisions.
- Automatic tracking is limited to Hero mode. Tactical, free and close-up modes preserve manual framing.
- Lock the camera projection while drawing a pass or shot; release it when the gesture ends or is cancelled.
- Add 13 headless camera assertions to CI. Visual framing, touch behavior and performance still need real-device testing.

## 5.1.1 (in development)
- Added Godot 4.6 CI workflow: GLB validation, project import, football regression, main-scene smoke check and debug exports.
- Added ignore rules for generated builds, signing keys and logs.
- Added trace diagnostics for short-pass reception and replay state comparison. First CI baseline: 52/54 football assertions passed; short-pass reception and the original replay assertion failed. Final results pending.
- Added development instructions and roadmap.

## 5.1
- Initial Godot football training prototype with 12 scenarios, 4 difficulty levels, 7 procedural characters and 42 animation clips.
- Android export configured locally by the project owner. Campaign and final visual quality remain outside this prototype.
