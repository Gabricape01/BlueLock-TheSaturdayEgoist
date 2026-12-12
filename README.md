# BLUE LOCK — The Saturday Egoist
**Versione in sviluppo: V5.9.4 — Match Engine. Ultima baseline verificata: V5.9.3.**  
Regalo privato offline per Grise; Godot 4.6, GDScript, GL Compatibility, Android ARM64 landscape e Windows. Il nuovo motore è un ambiente di allenamento: **non è ancora la campagna completa**. Il prototipo HTML precedente e main restano preservati.

## Download e verifica
- [Ultimo collaudo completo, run 159](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882) — success.
- [Progetto Godot con asset rigenerati](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16612184077)
- [APK debug Android](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16613001135)
- [Build Windows debug](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16612208704)
- [20 schermate reali](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16612213878)
- [24 campioni audio](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16612541603)
- [Log dei test](https://github.com/Gabricape01/BlueLock-TheSaturdayEgoist/actions/runs/48964540882/artifacts/16612816355)

Gli artefatti Actions hanno scadenza; usare il run più recente per rigenerarli. Gli APK debug richiedono installazione consentita da Android e non sono una release pubblica. Nessun test su telefono fisico attestato.

## Avvio
Scaricare il progetto CI (estrarre anche l'eventuale ZIP interno), installare Godot 4.6 Standard, importare `project.godot`, premere F5. Per il branch sorgente grezzo, rigenerare prima modelli e audio:
```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install numpy==2.2.6 scipy==1.15.3 trimesh==4.6.13
.\.venv\Scripts\python.exe tools/generate_characters.py
.\.venv\Scripts\python.exe tools/generate_audio.py
```
Per esportare Android: template Godot corrispondenti, OpenJDK 17, Android SDK e preset Android. Per Windows usare il preset Windows Desktop. Non includere chiavi di firma nel repository.

## Match Engine (5.9.4, collaudo da completare)
Menu > Nuovo match: sei azioni offensive (finalizzazione, piazzato, effetto, triangolazione, uno contro uno e Chemical Reaction). Un obiettivo completato vale un gol Grise; errore, uscita o gol senza obiettivo vale un punto rivale simulato. Non è ancora una partita 3v3 con difesa giocabile. Conferma registra il risultato e avanza; Riprova/Rewind o Reset annullano il risultato provvisorio. Replay non altera il punteggio. Il match termina con vittoria, pareggio o sconfitta e statistiche di passaggi e calci. Menu > Continua match ripristina il checkpoint dell'ultimo turno confermato (`user://match_v594.json`); un nuovo match sostituisce il precedente. Allenamento torna al percorso indipendente. Difficoltà fissa per il match. Il salvataggio non ripristina un calcio in corso.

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
| Audio | engine/audio_director.gd, tools/generate_audio.py — 24 WAV sintetizzati |
| Personaggi | tools/generate_characters.py, skin_character.py, character_art.py — sette modelli pesati, sei clip e cinque blend shapes; non definitivi |
| Salvataggi | user://training_51.json, custom_scenarios_v1.json, audio_v593.cfg — non sono salvataggi della campagna |

## Collaudo
Run 159 completato: 7 GLB, import, 154 rig/volti, 21 camera, 20 arena, 18 replay, 25 editor, 27 Flow, 13 HUD, 16 audio, regressioni football (soglia CI >=1095), ricerca automatica 48/48 combinazioni risolte, smoke test, 21 ritratti e 20 catture, export Windows e APK Android firmato debug. Ricerca di vincibilità con motore standard, non certificazione di divertimento o bilanciamento Flow.
```bash
python3 tests/validate_assets.py
godot --headless --path . --editor --import
godot --headless --path . --script tests/test_football.gd
godot --headless --path . --script tests/test_scenario_playability.gd
```
Le suite complete e gli export sono definiti in .github/workflows/godot-ci.yml.

## Prossimi passi
Validazione V5.9.4 Match Engine, V5.9.5 difesa, V5.9.6 3v3, V5.9.7 4v4, V5.9.8 bilanciamento, V5.9.9 menu, V5.10 asset finali, V5.11 animazioni, V6.0 vertical slice, V6.1–7.0 campagna. Vedere [ROADMAP.md](ROADMAP.md) per criteri e backlog, [CHANGELOG.md](CHANGELOG.md) per cronologia. Lavorare su branch versionati, non sovrascrivere main.
