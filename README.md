# BLUE LOCK — The Saturday Egoist

## V5.7 — Arena base
Arena indoor a moduli, erba procedurale, porte con rete a maglie, pannelli e copertura adattiva alla camera. Il motore e i personaggi provvisori V5.6.1 restano invariati. Usare l'artefatto CI `BlueLock-V5.9.3-Audio-Godot-Project` per il progetto con GLB rigenerati. Le immagini `V5.9.3-Actual-Gameplay-Screenshots` sono catture reali della scena Training.
## V5.6.1 — Character art

I modelli pesati V5.6.1 vengono generati prima dell'importazione. Per provarli senza Python, scaricare l'artefatto CI `BlueLock-V5.6.1-Facial-Godot-Project` ed estrarre anche lo ZIP interno, poi importare `project.godot`. Lo ZIP del branch contiene ancora i GLB V5.1 di partenza: per ottenere quelli V5.6.1 eseguire dalla cartella del progetto:

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install numpy==2.2.6 scipy==1.15.3 trimesh==4.6.13
.\.venv\Scripts\python.exe tools/generate_characters.py
```

Aprire `gameplay/CharacterShowcase.tscn` e premere F6 per ispezionare i sette personaggi, cambiare animazione, ruotare e zoomare. F alterna ritratto e figura intera; P mette in pausa l'animazione; V cambia espressione (neutra, concentrazione, gioia, sforzo, sorpresa, occhi chiusi). I volti e i capelli sono ridisegnati in geometria 3D specifica per personaggio; la somiglianza artistica resta da verificare visivamente. F5 avvia il gioco. I modelli sono procedurali con skin a 15 ossa e sei clip ereditate; il rig è predisposto per il rifacimento delle animazioni. Non sono ancora asset artistici definitivi, ma dispongono ora di cinque blend shape facciali (non di un rig facciale completo).

## Documentazione del prototipo V5.1

Progetto sorgente Godot 4.6 (GDScript, renderer Compatibility). Il gioco HTML 5.0 resta il riferimento narrativo e non è sovrascritto. Questa consegna è un prototipo isolato di allenamento: non contiene ancora gli episodi della campagna, i salvataggi del browser, XP o abilità speciali.

### Avvio su PC
1. Estrai lo ZIP. Installa Godot 4 (edizione standard, non .NET) da https://godotengine.org/download/windows/.
2. Apri Godot, Importa, scegli `project.godot` in questa cartella. Attendi l'importazione dei sette GLB.
3. Premi F6 con Training.tscn aperta o F5 per avviare il progetto.

### Controlli
- Trascina dal pallone per disegnare la traiettoria: Passaggio, Pallonetto o Tiro (modalità nella barra inferiore). Per il tiro mira alla porta avversaria, verso -Z. Il cursore Forza scala la velocità iniziale; un arco nel gesto applica spin.
- Da qualunque altro punto del campo trascina per orbitare liberamente; mouse destro orbita sempre. Rotellina per zoom, tasto centrale per pan. Q/E ruota, C cambia camera, Spazio centra, R rewind, Esc pausa.
- Android: un dito dal pallone disegna; un dito altrove ruota; due dita zoom/pan; doppio tocco vicino a un giocatore per avvicinarsi. Il pulsante camera alterna Hero, Libera, Tattica, Ravvicinata. Centra torna alla visuale iniziale.
- In decisione la fisica è ferma, ma la camera è libera. Durante il volo si muovono sia compagni sia avversari. Rewind ripristina lo snapshot prima del calcio. Nessun costo o limite ai tentativi. I record delle prove completate vengono salvati in `user://training_51.json`.

### Android (APK debug per test privato)
Il progetto è predisposto, **non è un APK compilato**. Da Godot su Windows: installa i template di esportazione della stessa versione (Editor > Manage Export Templates), OpenJDK 17 e Android SDK; configura i relativi percorsi in Editor Settings > Export > Android. Poi Project > Export > Android > Export Project, seleziona APK e debug. Crea la cartella `build` se necessario. Il preset usa arm64, orientamento orizzontale, nessuna autorizzazione Internet esplicita. Per telefoni più vecchi abilita anche armeabi-v7a. Istruzioni ufficiali: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

### Architettura
- `engine/football.gd`: simulazione a 60 Hz separata dalla grafica, gravità, rotolamento, rimbalzo, spin, predizione dei punti futuri, velocità/accelerazione/reazione individuali, competizione sul pallone e rewind. Non imposta a priori chi riceve. Il portiere ha limiti di movimento e altezza separati. La fisica è semplificata e non usa RigidBody3D, per controllare la ripetibilità.
- `engine/camera_rig.gd`: orbit, zoom, pan, quattro inquadrature.
- `engine/arena.gd`: arena procedurale, porte e reti, illuminazione; pareti nascoste quando impediscono la visuale.
- `engine/toon.gdshader`: materiale toon iniziale; non include contorni o skinning avanzato.
- `gameplay/scenarios.gd`: 12 scenari configurabili, 10 ripresi dal prototipo più 2 per contesa e palla vagante.
- `gameplay/training.gd`: collegamento tra simulazione, scene, asset, controlli touch/mouse e HUD.
- `assets/*.glb`: sette varianti procedurali con palette, corporature e capelli differenziati e 6 clip ciascuna (Idle, Run, Sprint, Pass, Shot, Receive). Le parti sono articolate rigidamente: non sono ancora modelli finali con mesh pesata. Grise usa un aspetto provvisorio.
- `tools/generate_characters.py`, `tools/character_base.py`: sorgenti Python per rigenerare gli asset (numpy, scipy, trimesh).

### Collaudo
Eseguito `python tests/validate_assets.py`: 7 GLB validati strutturalmente (header/chunk, riferimenti, buffer e sei animazioni). Godot e SDK Android non sono disponibili nell'ambiente di preparazione, quindi importazione, shader, gameplay, prestazioni, touch e compilazione APK non sono stati verificati nel motore. Il seguente test è incluso ma **non eseguito**:

```
godot --headless --path . --editor --import
godot --headless --path . --script tests/test_football.gd
```

Il secondo comando verifica ricezione, intercetto, rewind, determinismo, gravità, effetto e inizializzazione delle 48 combinazioni scenario/difficoltà. Non è un test di completabilità di tutti gli scenari. In caso di errori di importazione o parsing, la console Godot indicherà file e riga.

### Prossimi criteri
Prima di portare la campagna: test su Android reale, FPS e gesture, raggiungibilità delle 12 prove, precisione dei filtranti e parate, maggiore qualità dei modelli (skinning, volto, acconciature), migliore qualità delle animazioni di ricezione/sprint e nuove animazioni del portiere. Il target grafico definitivo non è ancora raggiunto.


## V5.8 — Cinematic camera
Regia ON/OFF in gameplay: Hero automatically reframes passes, shots, curved shots and goals. Manual orbit and locked drawing projection take priority. No time scaling or replays yet. Seven captures include actual simulated kicks and two controlled goal-effect demonstrations.


## V5.8.1 — Replay
Replay dell'ultimo calcio a 60 campioni/s, massimo 12 s. Dopo un gol parte automaticamente se Regia ON. Il tasto Replay è disponibile a calcio concluso; velocità 0,25x/0,5x/1x, tre telecamere, ricomincia ed esci. Il replay non risimula il calcio e non altera fisica, obiettivi o salvataggi. Rewind e reset cancellano la registrazione. Il rallentatore riguarda il replay, non la simulazione live.


## V5.9 — Scenario Lab
Dal campo premi Editor. Trascina i sette giocatori, scegli possessore, destinatario, numero minimo di passaggi, gol e difficoltà. Carica un modello di partenza o un'azione salvata; Salva aggiorna la voce corrente, Salva copia ne crea una nuova. I dati sono locali (`user://custom_scenarios_v1.json`, massimo 100 azioni). Prova azione avvia il motore reale. Selezionare un livello originale dal menu ripristina gli scenari standard. Le azioni custom non modificano i record standard. La validazione controlla struttura, limiti e sovrapposizioni, non garantisce che una nuova azione sia vincibile. Il numero di giocatori è ancora fisso e le impostazioni IA usano i quattro livelli esistenti.


## V5.9.1 — Flow
In allenamento il Flow parte pieno. Premi FLOW (o F) quando hai il possesso, poi disegna normalmente: il prossimo calcio valido consuma la barra. Ogni passaggio completato restituisce 25%. Grise: +18% velocità iniziale tiro; Isagi: indicazioni geometriche di passaggio e +15% velocità iniziale tiro di prima; Bachira: +25% velocità di corsa e maggiore effetto disponibile nei passaggi curvi. Ai due livelli più difficili, dopo due passaggi riusciti l'avversario attiva a rotazione Rin, Barou o Nagi al prossimo calcio. Rewind ripristina le cariche. I bonus di tiro sono calcolati prima del volo, non garantiscono un gol. Monster Run è un adattamento al gameplay gestuale senza dribbling libero. Le aure sono effetti procedurali provvisori, registrati anche nel replay.


## V5.9.2 — HUD & UX
HUD compatto, carta del possessore con ritratto illustrato provvisorio, indicatore Flow, menu pausa per scenario/difficoltà/reset/regia/editor, esiti animati con riprova/replay/continua. Menu e replay utilizzano la stessa palette. I test su telefono reale rimangono necessari; i ritratti definitivi arriveranno con i modelli finali.


## V5.9.3 — Audio
24 suoni originali sintetizzati offline, senza asset esterni. Per il sorgente grezzo eseguire `python tools/generate_audio.py` con NumPy prima dell'import; il pacchetto CI contiene già i WAV. Il mixer in Menu > Audio e volumi salva master, musica, effetti e UI in `user://audio_v593.cfg`. Musica ambient/tensione con crossfade, contatti e tiri spaziali, cue Flow individuali, passi, rete, rewind, esiti e suoni del replay a velocità ridotta. Il riverbero è una breve riflessione incorporata nei campioni. I pali non hanno ancora un evento di collisione distinto nel motore, quindi non vengono simulati artificialmente. Nessuna modifica alla fisica.
