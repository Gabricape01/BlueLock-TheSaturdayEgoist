# BLUE LOCK — The Saturday Egoist
**Versione: V9.17.1 — Ritmo: modalità Infinita con classifica e Duello a 2 giocatori (schermo diviso sopra/sotto) in Minigiochi.**  
Regalo privato offline per Grise; Godot 4.6, GDScript, GL Compatibility, Android ARM64 landscape (il Ritmo gira in verticale) e Windows. Il menu avvia la campagna di otto capitoli oppure i Minigiochi.

## V9.17.1 · Duello sopra/sotto
Il Duello ora si gioca col **telefono in verticale appoggiato sul tavolo**, i due giocatori uno di fronte all'altro: GIOCATORE 1 ha la metà in basso (le tessere scendono verso di lui), GIOCATORE 2 la metà in alto, capovolta (le tessere scendono verso di lui dall'altra parte). Punteggi e risultato ("HAI VINTO!" / "HAI PERSO") sono scritti dritti per ciascuno. Rivincita e menu sulla linea di mezzo.

## V9.17.0 · Infinito e Duello
**Minigiochi → Extra → Infinito**: le tessere non finiscono mai. Solo tessere da toccare (singole o doppie, mai più di due dita), stesso timing dei brani a Normale. La tavola accelera sempre (da 1,35 s di corsia verso il limite di 0,62 s, ×1,9 a 5 minuti) e ogni 32 battiti sale il **livello**: righe da mezzo battito, poi doppie, scale, salti tra colonne lontane, trilli, file di doppie. **Al primo errore la corsa finisce** (tessera mancata o tocco a vuoto). Punteggio = tessere prese. Classifica delle 10 corse migliori con il **nome** di chi le ha fatte (si scrive a fine corsa) in **Classifica infinito**. Musica orchestrale in loop da 128 battiti senza stacchi (`python3 tools/minigames/gen_endless.py`).
**Minigiochi → Extra → Duello 2 giocatori**: telefono in orizzontale, GIOCATORE 1 metà sinistra, GIOCATORE 2 metà destra, quattro colonne a testa. Si sceglie uno dei 4 brani extra (solo tocchi); stesse tessere per tutti e due, nessuno viene eliminato, a fine brano vince chi ha più punti (schermata con vincitore e Rivincita). Windows: giocatore 1 A S D F, giocatore 2 J K L ; o le frecce.

## V9.16.0 · App pulita, build release
Tolto tutto ciò che la storia e il Ritmo non usano più: QTE, Ego Striker / tiro disegnato, Allenamento libero e il vecchio motore calcio 3D (engine/, gameplay/, lab/, modelli GLB, relativi test). Tolte le parti di debug dal menu: Test capitoli, Test touch, Libreria sprite. Home: Continua, Nuova partita, Minigiochi, Impostazioni, più Carica e Archivio (rileggi i capitoli sbloccati). Minigiochi: Ritmo (17 brani, classifica, livello) e Partita a ritmo. APK e EXE esportati in **release**, firmati con la stessa chiave di prima: si installano sopra le versioni precedenti. Le sezioni più vecchie qui sotto sono cronologia: parlano anche di modalità ora rimosse.

## V9.15.0 · Ritmo: 4 livelli extra
In Minigiochi → Ritmo, dopo il cap. 07, quattro brani EXTRA sempre disponibili (Contropiede, Tiki-taka, Raffica, Ego assoluto): più veloci della storia, solo tessere singole e doppie, mai più di due dita. Stelle e classifica come gli altri brani.

## V9.14.0 · Serie più lunghe, PERFETTO sul bordo basso
Serie 1,5 volte più lunghe in tutti i brani, stessa velocità. **Tocca quando il bordo basso della tessera arriva sulla linea**: PERFETTO. Un attimo prima, o in ritardo finché la linea non arriva a metà tessera: BUONO. Oltre: MANCATO.

## V9.13.0 · Ritmo più veloce, PERFETTO sulla linea
La tavola accelera piano piano durante il brano (come Piano Tiles) e ogni capitolo parte più veloce del precedente; nelle fasi avanzate arrivano righe da due tessere per battito. **Tocca quando la linea taglia la tessera a metà**: lì è PERFETTO. Scatto: tieni premuto e sposta il pollice verso la colonna indicata, anche un po' prima della svolta (conta quando la scia gira). Ogni brano fa sentire la sua melodia già dalla seconda fase. Stelle più difficili.

## V9.12.0 · Ritmo come Piano Tiles
Le tessere riempiono la colonna e arrivano a righe attaccate: una tessera per riga, tutte alte uguali, tocca la colonna quando il bordo basso della tessera arriva sulla linea. Serie lunghe (10-15 nei primi capitoli, 20-25 a metà, 30-35 nel cap. 06 e con Rin nel cap. 07) separate da una sola riga vuota; un errore annulla la serie. Le stelle si prendono col **punteggio** (i punti per ogni stella sono nel menu di pausa). Mai più di due dita: tenute e tiri caricati solo nelle colonne esterne, nessun doppio mentre tieni. Generatore: `python3 tools/minigames/gen_charts.py` (numpy, scipy, ffmpeg).

## V9.11.0 · Menu manga, classifica Ritmo, niente Blocco 09
Le schermate di menu (Impostazioni, Minigiochi, Classifica, Ego Striker, Partita a ritmo, Archivio, Prossima prova, Abilità Ego, Profilo) hanno lo stile della schermata iniziale: titolo inclinato su fascia nera, linee cinetiche manga, riquadri con cornice bianca e ombra netta, pulsanti inclinati. **Impostazioni**: interruttori Attivo/Spento, ritardo audio e livello del Ritmo. **Minigiochi → Classifica**: per ogni traccia e livello le 5 partite migliori (punti, precisione, combo, stelle, data) e "Gioca a livello …"; l'uscita dal brano torna alla classifica. **Blocco 09 rimosso**: dopo i dialoghi la schermata Prossima prova porta direttamente alla prova (Profilo e Salva restano lì); i salvataggi fermi nel corridoio riprendono dal briefing. Sprite NEL: busto all'80% (teste più piccole).

## V9.10.2 · Rivelazione della maglia
Dopo la firma, "Apri il regalo" mostra il pacchetto del Secret Santa: toccalo (o "Apri il pacchetto") per aprirlo e vedere la maglia MARCO «GRISE» N° 09. "Riapri il pacchetto" la rivede.

## V9.10.1 · Capitoli 06-07
Il cap. 07 usa tavole e scene con sprite come i capitoli precedenti, in bianco e nero come il 06. Nel 06 le tavole compaiono durante i dialoghi. Sprite NEL con 10 espressioni, tavole e sfondi nuovi; Elenco in `docs/arte-cap06-07.md`. Test capitoli → 06 mostra le tavole nel flusso; il 07 si vede proseguendo dal Capitolo completo del 06 o da Archivio (se sbloccato).

## V9.10.0 · Ritmo stile Piano Tiles
Il Ritmo si gioca in verticale su **quattro colonne**: tocca la colonna quando la tessera (rettangolo) arriva nel rettangolo in basso. **Non toccare a vuoto**: un tocco in una colonna senza tessere è un errore. Le tessere (lunghe e strette, come in Piano Tiles) arrivano in **serie**: un errore dentro una serie annulla i colpi già fatti in quella serie; una serie completa dà un bonus. Prima del brano vedi la prima serie per 3 secondi; dopo la pausa si riparte con 3-2-1. Tiro caricato (tessera d'oro, solo colonne esterne): tieni premuto e lascia sul bersaglio d'oro, intanto l'altro pollice gioca le altre colonne. Windows: A S D F (anche J K L ; e ← ↓ ↑ →). Musiche: `python3 tools/minigames/gen_charts.py` rigenera brani e musica (numpy, scipy, ffmpeg). APK: versionCode = 1000 + run CI, si installa sopra la versione precedente se la firma è la stessa.

## V9.9.9 · Ritmo verticale a tre colonne
Il Ritmo (storia, Minigiochi e partite a ritmo) si gioca **in verticale**: entrando il telefono passa in portrait, uscendo il resto del gioco torna orizzontale. Tre colonne, **SX · CENTRO · DX**: ogni colonna è una fascia intera dello schermo, tocca ovunque nella fascia quando la nota arriva nel cerchio. Note lunghe: tieni premuto. **Scatto** (nota lunga che gira): tieni premuto e scivola col pollice nella colonna accanto quando la scia gira. **Doppio**: due note unite da una barra, tocca le due colonne insieme. Tiro caricato: lascia sul cerchio d'oro. Non toccare i FALLI rossi. Colonna MARCATA: le note compaiono all'ultimo, sotto la copertura non si vede nulla. Abilità Ego Metavisione: pulsante **RALLENTA** (3 secondi al 60%). Windows: A S D, J K L o ← ↓ →; Spazio/E = RALLENTA; Esc/P pausa. Un solo BPM per brano. Partite a ritmo: gol con il 75% in attacco, gol subito sotto il 60% in difesa.

## V9.9.3-match · Partita a ritmo (prova)
Minigiochi → **Partita a ritmo · prova**: scegli una delle 4 partite (cap. 02, 05, 06, 07) e il livello. In attacco chiudi l'azione con l'85% di precisione per segnare; in difesa resta sopra il 70% o segnano loro. Difesa quasi perfetta = contropiede; in Flow senza errori = gol sicuro. Pareggio = rigori, segna solo il PERFETTO. Niente Pressione: decidono solo i gol. Cap. 02 e 05: pressing in difesa (più note marcate), il rivale spinge quando sei in vantaggio, dal 45' il brano accelera dell'8%. Devi vincere per salvare le stelle.

## V9.9.3 · Storia a Ritmo
Ogni capitolo finisce con un brano Ritmo. Per andare avanti servono **★★**. Dal cap. 04 niente Facile; il finale del cap. 07 è solo World Class. Nel riepilogo **Abilità Ego** equipaggia le abilità sbloccate con gli XP (una, due dal cap. 05). Metavisione: pulsante **META** in alto a destra (tasto S su Windows). Minigiochi → Ritmo: ◀ ▶ scorrono tutti i 13 brani.

## V9.9.2 · Ritmo: nuove regole
**Catena** (note legate in oro): prendile tutte. **Fallo** (rosso con X): non toccarlo. **Muro**: la nota cambia corsia all'ultimo, colpisci quella vera. In alto a destra c'è la sfida per la terza stella. A fine brano trovi la classifica personale (top 5 per livello).

## V9.9.1 · Ritmo
Il pulsante **Livello** del Ritmo ora ha quattro voci: Facile, Normale, Egoist e World Class (finestre strettissime, 3 errori di fila). Musiche nuove: `python3 tools/minigames/gen_charts.py` rigenera tracce e brani (richiede numpy, scipy e ffmpeg).

## V9.9.0 · Minigiochi nella storia
Dopo i dialoghi di ogni capitolo compare **Prossima prova**: missione, passi, livello del Ritmo (tocca per cambiarlo), stelle e Flow. **Inizia la prova** parte subito; **Profilo** mostra il dossier di Grise. Cap. 01: Ritmo "Tre varchi" → Ego Striker "Il primo passaggio". Cap. 03: Ritmo "Quattro cambi di lato" → Ego Striker "Contro Rin". Cap. 05: intro → Ritmo "Il tunnel" → 4 contro 4. Ogni stella vale +5 XP e +2% di Flow iniziale (max +20%). A fine Ritmo premi **Continua**; in Ego Striker **Continua →**, oppure dopo due azioni fallite **Prosegui con penalità**.

## V9.8.2 · Ego Striker
Menu principale → **Minigiochi → Ego Striker** (12 livelli, con punizione e calcio d'angolo). Scegli un livello, leggi gli obiettivi, premi Gioca. Trascina dal pallone: la linea diventa una curva e la palla la segue. Fine su un compagno = passaggio (tratto più lungo = più forte; si alza da sola sopra un difensore o oltre 22 m). Fine dentro la porta = tiro, solo entro 25 m con la porta davanti. Quando un compagno riceve, disegna subito per il colpo di prima (DI TESTA / AL VOLO). ↶ riavvolge l'ultimo colpo (2 per livello). Quando ricevi non aspettare: i difensori vicini pressano e vanno in scivolata, il portiere esce basso in area. Windows: stesso gesto col mouse.

## V9.7.7 · Ritmo v3
Minigiochi → **Livello** sceglie Facile, Normale o Egoist. 5 errori di fila (8 in Facile) fanno perdere il duello. **Marcatura**: le note nella corsia coperta compaiono tardi. **Inversione**: corsia sinistra = pollice destro e viceversa. La fase finale di ogni traccia combina tutti i comandi. Per rigenerare tracce e musica: `python3 tools/minigames/gen_charts.py` (richiede numpy e ffmpeg).

## V9.7.6 · Ritmo v2
Ritmo: tocca la metà sinistra/destra quando la nota arriva sul cerchio; tieni le note lunghe; non toccare le finte (oro, FINTA); sulla scivolata (viola) scorri verso l'alto (W/Su); doppio e tiro = due lati insieme. Riempi il Flow per punti ×2 e vinci il duello completando le frasi.

## V9.7.5 · Minigiochi
Menu principale → **Minigiochi**. Tiro disegnato apre l'allenamento libero. **Ritmo**: tocca la metà sinistra (sinistro) o destra (destro) quando la nota arriva sul cerchio; tieni premute le note lunghe; non toccare le finte (F). Windows: A/D o frecce, Esc/P pausa. **QTE**: tocca una delle tre opzioni prima che scada il tempo; contro Kaiser tocca l'angolo solo quando compare TIRO. Ritardo audio e modalità assistita si regolano nella stessa schermata.

## V9.7.4 · Mercato del capitolo 06
Dopo il provino, **Mercato →**: scouting, asta (tre round, tre leve), offerte, firma e sfida conclusiva. Dettagli in CHANGELOG.md.

## V9.7.3 · Dialoghi della Neo Egoist League

Test capitoli → 06 → Capitolo completo. Le battute usano lo sfondo e gli sprite separati dei capitoli precedenti. Vignetta + apre la tavola corrispondente. Il Kaiser Impact appare durante la narrazione fuori campo. Solo selezione permette di provare i cinque colloqui. I sei nuovi personaggi hanno una posa ciascuno, separata dalla galleria delle 100 pose.
Verifica locale con Godot 4.8, 32 suite superate e 943 controlli del capitolo. La CI produce 17 schermate controllate e le build debug Android e Windows. Per la prova su dispositivo resta da verificare la leggibilità dei testi. [CI precedente](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49810652706).

## V9.7.2 · Revisione locale del capitolo 06
Aprire project.godot, premere F5 e scegliere Test capitoli → 06 → Capitolo completo. Solo selezione salta le tre scene. Zoom + mostra la tavola. Le scelte di prova sono isolate dalla campagna.
Sei tavole narrative attive, Noa con capelli chiari, incontro con Kaiser, Kaiser Impact, consiglio di Noa, cinque colloqui e verdetti per club ed esito. Shader monocromatico sulle tavole del capitolo 06. Grise viene composto con gli sprite della campagna nei colloqui. Gli stemmi dell’interfaccia sono monogrammi originali. Revisione 2. Gli scudetti sono sovrapposti alle quattro divise con ricamo e alla maglia di Noa anche nello zoom. La giacca di Loki è priva di ricamo. Le decorazioni a parete e le immagini sorgente sono invariate. Esportazione locale bloccata dai template mancanti e dalla configurazione Android incompleta.
Il salvataggio 9.7.1 riparte dall’inizio della scena parlata riscritta, mantenendo le scelte confermate. Modelli animati ripristinati dalla build validata V9.6.1. Nessuna modifica al motore.
Godot 4.8 locale, 32/32 suite superate, 822 controlli capitolo 06, 1095 PASS football. Il test degli input ripristina il gioco dopo il tocco su Pausa prima di simulare il mouse. Tutti i controlli originali restano attivi. Catture software 1280×720 mediante tests/render_nel_review.gd e tests/render_review_story.gd, rispettivamente user://review e user://reviewstory. Esiti controllati. Avviso cache shader non scrivibile durante il rendering. Nessuna verifica su dispositivo o build esportata. Per compilare seguire la sezione Avvio. CI di riferimento [V9.7.1](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/49762698035).

## V9.7.1 • Neo Egoist League
- In campagna, completa il capitolo 05. Dal menu **Test capitoli → 06** avvia il capitolo completo oppure **Solo selezione**. I test non modificano autosave e salvataggio manuale.
- Leggi le tre scene, confronta le cinque filosofie e seleziona Bastard München, Manshine City, FC Barcha, Ubers o Paris X Gen. Conferma la risposta al colloquio del Master: ciascuno ha due rami originali e specifici, con un obiettivo di crescita registrato nel checkpoint e mostrato nel blocco.
- **Continua** ripristina anche il colloquio non terminato e la risposta già confermata. La selezione è mantenuta nel provino e nel capitolo 07; i vecchi checkpoint di scouting conservano il loro indice, con il nome del club aggiornato.
- Si riutilizzano gli ambienti, le illustrazioni e le cinque prove di scouting esistenti. L'obiettivo del Master non introduce nuovi bonus fisici; asta, offerte dinamiche, nuove illustrazioni e duello finale restano aperti.
- Verifica locale Godot 4.8: import, avvio e 31/32 suite headless riusciti, incluso il capitolo 06 (646 controlli) e football (1095 PASS). La suite visuale riproduce gli stessi sei errori di input sintetico sulla V9.6.1; il workflow ufficiale usa Godot 4.6 e non è stato allentato.
- [CI e artefatti V9.7.1](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions?query=branch%3Av9.7-chapter06): controllare il run più recente prima di scaricare APK, Windows, progetto e 11 catture controllate. Esportazioni e rendering del nuovo ramo da verificare in CI; test su dispositivo fisico ancora aperto.

## V8.1 • hotfix Android e vignette

- I tocchi sul campo vengono acquisiti prima dei controlli GUI; un dito disegna dal pallone o ruota la camera da una zona libera, due dita zoomano e spostano la visuale. I tocchi iniziati sulla HUD restano ai pulsanti. Il passaggio in background annulla il gesto.
- Ogni battuta usa un'immagine locale a 655 × 506 unità virtuali, senza ritagliarla. VIGNETTA + apre la vista ingrandita. Se un file individuale non è presente, si usa un'immagine degli atlanti inclusi; per Rin e Anri, senza ritratto disponibile, si mostra l'ambiente. Non sono state create nuove illustrazioni: i ritratti e le scene specifiche mancanti saranno da completare con la regia narrativa.
- Campagna, testi, IA, salvataggi e simulazione restano invariati. Il test visuale include eventi touch sintetici via viewport. Il test su dispositivo Android fisico rimane necessario.
- [Build e test del ramo V8.1](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions?query=branch%3Av8.1-android-visual-hotfix).

## V8.0 • prova offline

- Android ARM64, da Android 7. Apri Grise-V8.apk e installa la build di prova. Usa lo schermo in orizzontale. Una firma debug diversa può impedire l’aggiornamento. Disinstallare cancella i salvataggi locali.
- Windows x64. Estrai lo ZIP e apri Grise-V8.exe. I dati sono incorporati. Il file di prova è privo di firma Authenticode.
- Tocca o fai clic su Nuova partita. Usa Avanti e seleziona le risposte. Nel blocco tocca le porte, in campo trascina dal pallone per passare o tirare. Continua ripristina il salvataggio automatico.
- Per ricompilare servono Godot 4.6 e i suoi modelli, Java e SDK Android con chiave debug locale. Genera i WAV con `python3 tools/generate_audio.py`, esegui `godot --headless --editor --import`, crea la cartella build e usa `godot --headless --export-debug Android` e `godot --headless --export-debug "Windows Desktop"`.
- [Ramo V8.0](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/tree/v8.0-offline). Esportazioni verificate localmente. Gli artefatti delle versioni storiche qui sotto appartengono a build precedenti.

## Espressioni e ritmo • 7.4

- In ciascun capitolo la prima scelta torna come pensiero di Grise dopo la seconda risposta. Continua converte gli indici delle battute della V7.3. I ritratti nuovi riguardano Grise, Sami, Nico ed Ego.
- Impostazioni permette di disattivare il tema della storia. Il livello generale, la musica e gli effetti dei menu seguono il mixer dell’allenamento. In partita rimane solo l’audio del campo.
- Con almeno tre vittorie, nei capitoli 5 e 6 il primo tentativo parte a livello avanzato. Un nuovo tentativo ripristina il livello normale, dal terzo si passa a quello assistito. La preferenza assistita ha sempre priorità. Prova a uscire dalla parte opposta al difensore.

## Immersione • 7.3

- Avvia con F5 e usa Continua per riprendere la campagna esistente. Nel blocco tocca una porta, poi il pavimento per spostarti o un pulsante per raggiungere la persona o l’oggetto indicato. Puoi usare anche le frecce. Gli interni sono illustrazioni con un’area percorribile e due punti interattivi per stanza.
- In palestra premi Calcia nella fascia verde. In sala video ripeti la sequenza. Sul campo tocca i bersagli mobili. Il primo allenamento superato in ciascun capitolo assegna 15 XP, un punto di controllo e 25 punti Flow. I ricordi in mensa e negli spogliatoi danno 5 XP ciascuno, una volta per campagna.
- Nelle azioni offensive di storia usa Dribbla SX/DX se Grise ha palla oppure Taglia SX/DX se la possiede un alleato. Hai una scelta laterale prima del calcio successivo. I difensori possono intervenire durante il movimento. Traccia il tiro o il passaggio come di consueto. Rewind ripristina la situazione precedente. In pausa, Regia disattiva gli inserti manga.
- Il contratto finale è un ricordo di gioco. Firma come Grise sblocca la carta e il regalo. I pulsanti PNG tentano il salvataggio in Download e, se necessario, nella cartella dati del gioco. Controlla il percorso mostrato. Il salvataggio dell’immagine richiede il rendering.
- Esegui godot --headless -s tests/test_immersion.gd per verificare il movimento e il percorso di interazione. Il workflow grafico include anche la verifica dei due PNG.

## Grafica • 7.2

Avvia con F5. Per vedere il prologo da capo usa Extra e seleziona L’invito, oppure scegli Nuova partita. Il menu e le scene usano i tre file WebP in art. Le illustrazioni di Grise e gli ambienti sono originali, la vignetta con Ego è ritagliata dalla roadmap fornita. Le 24 scene riusano vignette e 13 ambienti. I ritratti individuali per tutti i dialoghi sono ancora da produrre.

In attacco la campagna ha una visuale più bassa. Tocca il selettore della visuale per cambiarla. Nei match il tabellone mostra il punteggio incluso il turno in attesa di conferma. La schermata del risultato anticipa gli XP assegnati alla conferma. La barra indica il progresso previsto nel livello, che cambia ogni 60 XP.

Esegui godot --headless -s tests/test_visual.gd per verificare la copertura degli sfondi, le dimensioni dei comandi e la proiezione della palla. Le nove immagini di tests/render_story.gd richiedono un display grafico.

## Storia • 7.1

Il prologo parte dal campo del sabato. Sami e Nico salutano Marco prima della navetta. Dentro il blocco Grise incontra Isagi, Rin, Ego e Anri. I dialoghi sono originali. Le tre scene per capitolo offrono 24 decisioni. Alla scelta salta al prossimo bivio. La prima risposta nelle due scene introduttive aumenta la rivalità e può fornire tempo o controllo, la seconda aumenta l’intesa. La terza scena conserva la scelta della V7.0. Il profilo mostra le statistiche.

Ogni capitolo dal primo al sesto propone una consegna facoltativa. Segui la stanza indicata in basso, accetta e raggiungi la seconda per ottenere 20 XP e un punto intesa. Il salvataggio V7.0 mantiene risultati e progressi. Un dialogo V7.0 non ancora concluso ricomincia dal primo scambio del capitolo.

Per la grafica futura ogni scena in story/chapter.json ha un campo background, un insert per la risposta e una lista portrait allineata alle battute. In assenza dei singoli file il gioco mostra i pannelli illustrati condivisi. Test dei dialoghi con godot --headless -s tests/test_story_content.gd.

## Avventura • 7.0

Nel pacchetto con gli asset generati, apri project.godot e premi F5. Dal clone GitHub esegui prima i due generatori indicati nella sezione Avvio. [Build e catture del ramo](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions?query=branch%3Av7.3-immersion).

- Nuova partita apre l’invito. Continua legge il checkpoint automatico. Salva nella schermata Prossima prova crea un secondo slot. Extra permette di rileggere i capitoli sbloccati senza scrivere sui salvataggi.
- Tocca una porta per camminare fino alla stanza. Incontra due persone per un bonus. Le prove facoltative di memoria aumentano controllo e Flow. Le stanze sono schermate di interazione provvisorie.
- Nelle prove di corsia evita il rosso nella gabbia, aspetta VAI nel dribbling e segui TAGLIA nello smarcamento. In campo trascina dal pallone. Nel 2v2 servono due passaggi e un gol. Nel 3v3 e 4v4 conferma ogni turno. Puoi tornare al blocco o ritirarti dal menu di pausa. Il ritiro registrato come prova persa consente di riprovare o passare oltre.
- Storia e scelte in story/chapter.json. Il campo facoltativo background accetta un percorso res:// per capitolo. Per ora ci sono un ritratto e fondali geometrici. Gli eventi sono originali e provvisori. Il finale contiene la sorpresa.
- Test con godot --headless -s tests/test_adventure.gd e tests/test_story_pair.gd. Il primo usa risultati simulati per il passaggio fra capitoli. Il secondo esegue scambi e gol con il motore reale.

## Motion Lab • versione debug

In pausa scegli **Motion Lab** oppure avvia direttamente `lab/Lab.tscn` con F6 in Godot 4.6. I modelli V2 sono già inclusi. Per il confronto con la partita genera prima gli asset con i comandi della sezione Avvio. Kaiser non ha una controparte. Il laboratorio è isolato dalla simulazione. Chiudi o Esc torna al menu di pausa.

- Trascina per orbitare. Usa i pulsanti di inquadratura e zoom o la rotella. Spazio alterna pausa e riproduzione, le frecce avanzano di 1/30 s. La timeline mostra il tempo nella clip.
- Confronta affianca i modelli alla stessa percentuale del gesto. Scheletro mostra le articolazioni. Pesi evidenzia l'influenza dell'osso selezionato (blu 0%, verde 50%, oro 100%). Le ossa assenti nella versione precedente non colorano vertici.
- Appoggi proietta le caviglie a terra. La seconda misura usa il centro del pallone e la caviglia. La prima misura stima la distanza minima tra i vertici animati della scarpa destra V2 e la superficie di una sfera fissa (raggio 11 cm, centro 42 cm avanti). Un valore negativo indica compenetrazione. La posizione reale di un passaggio in arrivo varia. Normale e Prima campionano Pass e Shot ai tempi di rilascio del motore con velocità 1,75×. Non includono transizioni. FPS e draw call riguardano il frame complessivo.
- Test con `godot --headless --script tests/test_motion_lab.gd`. Le quattro catture controllate e le build sono previste nel [workflow del ramo](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions?query=branch%3Av5.10.0-motion-lab).

## Download e verifica
- [Archivio V5.9.8.2](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460) — success.
- [Progetto Godot](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460/artifacts/16616601096)
- [APK debug Android](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460/artifacts/16616700666)
- [Build Windows debug](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460/artifacts/16615573747)
- [Catture Godot](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460/artifacts/16615909530)
- [Log dei test](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973161460/artifacts/16616680756)
- [CI V5.9.8.3](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48973682905) — completata con successo.

Gli artefatti Actions hanno scadenza; usare il run più recente per rigenerarli. Gli APK debug richiedono installazione consentita da Android e non sono una release pubblica. Nessun test su telefono fisico attestato.

## IA unificata e individuale
In 3v3 e 4v4 il coordinatore assegna marcature globali e ruoli stabili. V5.9.8.1 introduce profili di utilità, rifinitura locale degli smarcamenti, selezione del destinatario e del bersaglio del tiro avversario dopo un recupero. Le azioni guidate mantengono il tipo di azione; scelta autonoma passaggio/conduzione/tiro, interventi difensivi autonomi, integrazione 2v2, adattamento e bilanciamento restano da sviluppare. Nessuna modifica artistica. [Piano e limiti](AI_BALANCE_PLAN.md).

## V5.9.8.2 — autonomia avversaria
Nelle partite integrate 3v3 e 4v4 il possessore rivale valuta passaggi raggiungibili, conduzioni in sei direzioni e tiri verso cinque punti dello specchio. Le preferenze di Rin, Barou e Nagi non impongono più il tipo d'azione. Decisione fissata prima del gesto; nuova decisione dopo ricezione o conduzione completata, senza reset delle posizioni. Le intercettazioni e i blocchi dei compagni richiedono un contatto fisico; il recupero lascia la palla all'effettivo intercettatore. Limite di quattro decisioni rivali per situazione, senza punto artificiale. Le tre prove difensive guidate restano invariate. Memoria tattica, 2v2, bilanciamento, finte avanzate e playtest fisico restano aperti. Le ricezioni avversarie sono ancora limitate al destinatario selezionato. Nessuna modifica artistica.

## V5.9.8.3 — memoria tattica
Nelle partite integrate 3v3 e 4v4 si registrano le corsie X del pallone dopo almeno 2 m di tragitto effettivo di passaggi/lob alleati senza contatto o uscita precedente. Non si leggono destinazione del gesto, tiri o input futuri. Le ultime otto osservazioni confermate sono conservate nel checkpoint; per adattarsi servono almeno tre, quota dominante >=60% e vantaggio di almeno due sul secondo. Un solo difensore avversario fuori palla anticipa lateralmente fino a 1.2 m verso la corsia dominante, senza aumentare velocità o cambiare il giocatore primario. Memoria aggiornata tra turni confermati; rewind/riprova non insegnano azioni scartate, nuova partita e allenamento non ereditano memoria. Non è apprendimento persistente fra match né adattamento a dribbling/tiri. I valori sono iniziali, da bilanciare. Nessuna modifica artistica.

## Avvio
Scaricare il progetto CI (estrarre anche l'eventuale ZIP interno), installare Godot 4.6 Standard, importare `project.godot`, premere F5. Per il branch sorgente grezzo, rigenerare prima modelli e audio:
```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install numpy==2.2.6 scipy==1.15.3 trimesh==4.6.13
.\.venv\Scripts\python.exe tools/generate_characters.py
.\.venv\Scripts\python.exe tools/generate_audio.py
```
Per esportare Android: template Godot corrispondenti, OpenJDK 17, Android SDK e preset Android. Per Windows usare il preset Windows Desktop. Non includere chiavi di firma nel repository.

## Difesa (5.9.5, CI completata)
Dal Menu > Difesa scegli liberamente Intercettazione (Rin), Contrasto e pressing (Barou) oppure Blocco del tiro (Nagi). Traccia da Grise sul campo, non dal pallone: il percorso viene seguito a velocità e accelerazione limitate, mentre l'avversario agisce. La distanza e il momento del contatto determinano l'esito. Rin sceglie la corsia in base a posizione e spazio, Barou conduce, Nagi mira al lato meno coperto. Quattro difficoltà modificano tempo di preparazione e velocità rivale. Se recuperi palla, disegna dal pallone per il contropiede mantenendo le posizioni; il blocco del tiro conclude invece la prova senza attribuire un possesso fittizio. Replay, pausa, Rewind/Reset sono disponibili. Non si modificano modelli, arena, shader, audio o fisica offensiva. È una modalità separata: la difesa dentro il Match Engine, la marcatura collettiva, il portiere controllabile e il 3v3 completo restano da sviluppare. Non sostituisce la campagna.

## 4v4 (5.9.7, CI da verificare)
Menu > Nuovo 4v4: quattro giocatori di movimento per squadra, Blue Lock Man ausiliario. Due slot generici con modelli esistenti riutilizzati (Isagi/Barou), numeri 6/14. Sei turni come il 3v3; quarto giocatore incluso in ricezioni, contatti, ruoli, marcature, telecamera, replay e checkpoint. Copertura difensiva collettiva iniziale, intervento difensivo ancora da Grise. Scenario Lab > Formato 4v4: nove posizioni, selezione del quarto alleato come possessore/destinatario. Nuovo 3v3 e allenamento preservati. La scelta di 3v3/4v4 è salvata nello stesso checkpoint; nuovo match lo sostituisce. Nessun asset nuovo. Test aggiunti, risultati da verificare. IA e bilanciamento non definitivi: [piano 5.9.8](AI_BALANCE_PLAN.md).

## Full Match 3v3 (5.9.6, CI completata)
Menu > Nuovo 3v3: Grise, Isagi e Bachira contro Rin, Barou e Nagi, con Blue Lock Man ausiliario del motore. Sei situazioni alternate attacco/difesa; intercetti e contrasti consentono contropiede nella stessa scena, intercetti rivali e pressing fallito possono portare a un tiro rivale da difendere. Gol reali, blocchi e tiri fuori senza punti automatici. Conferma registra il turno, Riprova annulla l'esito provvisorio, Continua match ripristina il checkpoint. I vecchi checkpoint 5.9.4 sono leggibili; Nuovo 3v3 li sostituisce. Partita a situazioni, non 90 minuti continui: reset delle posizioni tra turni, portiere non controllabile, marcatura collettiva e bilanciamento ancora aperti. Nessuna modifica artistica.

## Match Engine storico (5.9.4, CI completata)
La modalità storica (checkpoint 5.9.4): sei azioni offensive (finalizzazione, piazzato, effetto, triangolazione, uno contro uno e Chemical Reaction). Un obiettivo completato vale un gol Grise; errore, uscita o gol senza obiettivo vale un punto rivale simulato. Non è ancora una partita 3v3 con difesa giocabile. Conferma registra il risultato e avanza; Riprova/Rewind o Reset annullano il risultato provvisorio. Replay non altera il punteggio. Il match termina con vittoria, pareggio o sconfitta e statistiche di passaggi e calci. Menu > Continua match ripristina il checkpoint dell'ultimo turno confermato (`user://match_v594.json`); un nuovo match sostituisce il precedente. Allenamento torna al percorso indipendente. Difficoltà fissa per il match. Il salvataggio non ripristina un calcio in corso.

## Controlli attuali
- Disegnare dal pallone: un unico gesto, senza selettori passaggio/pallonetto/tiro né slider di forza. Distanza, destinazione e curva determinano il calcio; il motore approssima il tratto con una traiettoria fisicamente possibile. Un gesto rapido alla ricezione permette il calcio di prima.
- Mouse: trascinare fuori dal pallone per orbitare, tasto destro orbita, rotella zoom, centrale pan; doppio clic su un giocatore per avvicinarsi. Q/E ruota, C cambia vista, F Flow, Spazio centra, R rewind, Esc pausa.
- Touch: un dito dal pallone disegna, altrove orbita, due dita zoom/pan, doppio tocco vicino a un giocatore per avvicinarsi.
- HUD: Flow, camera, replay, rewind, avanti. Menu pausa: scenario, difficoltà, regia, centra, reset, Scenario Lab, audio. Replay: tre angoli, 0,25x/0,5x/1x, riparti/esci. Rewind ripristina lo stato pre-calcio.
- Character Lab: aprire `gameplay/CharacterShowcase.tscn`, F6; frecce per personaggi/clip, Q/E rotazione, Z/X zoom, F ritratto, P pausa, V espressione.
- Scenario Lab: Menu > Scenario Lab; trascinare sette giocatori, impostare possessore, passaggi, destinatario, gol, difficoltà; salvare o provare. Non garantisce vincibilità dei custom e non altera i record standard.
- Flow: parte a 100% in allenamento, si consuma al prossimo calcio valido, +25% per passaggio riuscito. Grise, Isagi e Bachira hanno bonus/indicazioni; Rin, Barou e Nagi reagiscono ai livelli alti. Valori da bilanciare.
- Audio: Menu > Audio e volumi, quattro controlli persistenti, due anteprime, effetti spaziali e musica originale ambient/tensione; replay riproduce i cue registrati.

## Architettura e stato
| Componente | File / stato |
|---|---|
| Fisica deterministica, contatti, IA e Flow | engine/football.gd — 60 Hz, gesto unificato, rewind; ancora solo situazioni isolate |
| Camera e regia | engine/camera_rig.gd — quattro modalità, composizioni per azioni |
| Arena | engine/arena.gd, shader arena e turf — indoor modulare, schermi e reti dinamiche |
| Replay | engine/replay_tape.gd — snapshot visivi fino a 12 s, non modifica il motore |
| Scenario Lab | gameplay/scenario_library.gd, interface/scenario_editor.gd, scenario_pitch.gd — JSON, massimo 100 azioni |
| Flow | engine/football.gd, flow_aura.gd — bonus provvisori e aure procedurali |
| UI | gameplay/training.gd, interface/ego_theme.gd — HUD, menu, esiti, ritratti provvisori |
| Audio | engine/audio_director.gd, tools/generate_audio.py — 26 WAV sintetizzati |
| Personaggi | tools/generate_characters.py, skin_character.py, character_art.py — sette modelli pesati, sei clip e cinque blend shapes; non definitivi |
| Salvataggi | user://training_51.json, custom_scenarios_v1.json, audio_v593.cfg — non sono salvataggi della campagna |

## Collaudo
```bash
python3 tools/generate_audio.py        # 26 WAV dell'interfaccia (numpy)
python3 tests/validate_assets.py       # ogni asset citato dal codice esiste
godot --headless --path . --editor --import
godot --headless --path . --script tests/test_adventure.gd
godot --headless --path . --script tests/test_minigames.gd
```
Le suite complete (storia, capitoli, Ritmo, partite a ritmo, catture) e gli export release sono in .github/workflows/godot-ci.yml.

## Prossimi passi
Bilanciamento, menu, V5.10.1 skinning di Grise e verifica asset, V5.11 animazioni, V6.0 vertical slice, V6.1–7.0 campagna. Vedere [ROADMAP.md](ROADMAP.md) per criteri e backlog, [CHANGELOG.md](CHANGELOG.md) per cronologia. Lavorare su branch versionati, non sovrascrivere main.
