# Arte da generare: capitoli 06-07 (V9.10.1)

## Stato al 18/12/2026: arte completa (pacchetti di Gabri aggiunti)
- **Sprite**: 6 atlas completi, 10 pose ciascuno (neutral, smile, smirk, angry, surprised, sad, serious, determined, embarrassed, shocked). Le pose del pacchetto sostituiscono l'elenco previsto sotto.
- **Tavole 06**: 07_anri_club (da 04_cinque_club), 08_fermo_immagine (da 02_kaiser_impact), 09_ego_scelta (da 01_sala_nel), più la nuova 10_noa_grise (da 03_noa_grise, scena 3 riga 7).
- **Tavole 07**: 01_ufficio, 02_video_sette, 03_armadietto, 05_sette_matita (da 04_firma_7), 06_firma (da 05_sabato_prossimo). 04_ci_sono aggiunta.
- **Sfondi**: sala_nel, campo_nel (da campo_notturno), colloquio, ufficio. ch07/spogliatoi aggiunto.
- Le immagini sono a colori scuri: il filtro inchiostro le rende in bianco e nero (i colori degli stemmi in 07_anri_club diventano grigi).


Stile: **bianco e nero**, inchiostro manga come `art/ch06/nel_cast.png` e le tavole `art/ch06/*.webp` (decisione di Gabri del 18/12/2026). Il gioco applica comunque il filtro inchiostro su 06 e 07, quindi va bene anche un'immagine leggermente colorata.
Finché un file manca, il gioco mostra un segnaposto (indicato sotto). Basta aggiungere il file con il nome esatto: nessuna modifica al codice.
Formato di consegna: PNG. La conversione in `.webp` e il montaggio degli atlas li faccio io.

## 1. Sprite NEL (36 immagini)
Una PNG per posa. **Sfondo trasparente**, mezzo busto dalla vita in su, personaggio centrato e di fronte, stessa inquadratura per tutte le pose dello stesso personaggio. Cella 400 × 480 (rapporto 5:6; anche 800 × 960). Riferimento: `art/sprites/atlases/grise.webp`.
Nome file: `<personaggio>_<posa>.png`. Destinazione dopo il montaggio: `art/sprites/atlases/<personaggio>.webp` (2000 × 960, griglia 5 × 2, ordine come sotto).
Segnaposto: il busto unico di `art/ch06/nel_cast.png` per ogni posa.

| Personaggio | Pose (in ordine) |
|---|---|
| kaiser (10) | neutral, speaking, smirk, arrogant, provocative, surprised, angry, focused, thinking, commanding |
| noa (10) | neutral, speaking, serious, analytical, approving, surprised, thinking, commanding, focused, determined |
| prince (4) | neutral, speaking, smile, serious |
| lavinho (4) | neutral, speaking, smile, serious |
| snuffy (4) | neutral, speaking, smile, serious |
| loki (4) | neutral, speaking, smile, serious |

Uso: Kaiser e Noa alternano le pose quando parlano (cap. 06); i Master usano speaking nel colloquio e smile dopo la risposta (Noa: speaking).

## 2. Tavole cap. 06 (3 immagini)
16:9 orizzontale, 1656 × 924 (minimo 1280 × 720). Percorso: `art/ch06/<nome>.webp`.

| File | Momento | Segnaposto |
|---|---|---|
| 07_anri_club | Scena 1, righe 3-4: Anri presenta i cinque club con un dossier davanti ai cinque schermi | 01_cinque_schermi |
| 08_fermo_immagine | Scena 2, righe 10-13: Isagi mostra a Grise il fermo immagine del Kaiser Impact (portiere che si muove, pallone già partito) | 03_kaiser_impact |
| 09_ego_scelta | Scena 3, ultima riga: Ego sul monitor, «I cinque club stanno aspettando» | 01_cinque_schermi |

## 3. Tavole cap. 07 (6 immagini)
16:9 orizzontale, 1656 × 924 (minimo 1280 × 720). Percorso: `art/ch07/<nome>.webp`.

| File | Momento | Segnaposto |
|---|---|---|
| 01_ufficio | Scena 1 apertura: ufficio di notte, lampada accesa, contratto sulla scrivania con una macchia d'inchiostro | ch00/10_ego_monitor |
| 02_video_sette | Scena 1, «Riascolta gli ultimi due secondi»: il video della partita di sabato, la voce che urla «Sette!» | ch00/02_sette_gol |
| 03_armadietto | Scena 2 apertura: armadietto aperto, telefono con batteria all'1% | ch00/04_notifica |
| 04_ci_sono | Scena 2 finale: display del telefono, chat del gruppo, «Ci sono» e pollice sul tasto invio | ch00/04_notifica |
| 05_sette_matita | Scena 3: margine del contratto con un 7 scarabocchiato a matita | ch00/07_decisione |
| 06_firma | Scena 3 scelta e finale: Grise firma il contratto, penna in mano | ch00/07_decisione |

## 4. Sfondi (5 immagini)
16:9, 1664 × 936 (minimo 1280 × 720), **senza personaggi**: sopra ci vanno gli sprite. Lasciare libera la parte bassa (ci va il testo).

| File | Uso | Segnaposto |
|---|---|---|
| art/backgrounds/ch06/sala_nel.webp | Cap. 06 scena 1 e battute di Ego/Anri: sala briefing NEL con schermi | ch02/sala_video |
| art/backgrounds/ch06/campo_nel.webp | Cap. 06 scene 2-3: campo di allenamento NEL | ch02/campo |
| art/backgrounds/ch06/colloquio.webp | Cap. 06 colloqui con i cinque Master | tessera generica del club |
| art/backgrounds/ch07/ufficio.webp | Cap. 07 scene 1 e 3: ufficio contratti di notte | tessera generica "ufficio" |
| art/backgrounds/ch07/spogliatoi.webp | Cap. 07 scena 2: spogliatoi con armadietti | ch05/spogliatoi |

Totale: 50 immagini (36 sprite, 9 tavole, 5 sfondi).

## 5. Regalo finale (2 immagini, facoltative)
Schermata "Apri il regalo" dopo la firma. Senza file il gioco disegna pacchetto e maglia in inchiostro (segnaposto già bello da vedere). PNG con **sfondo trasparente**, poi convertito in webp. Il filtro inchiostro le rende in bianco e nero.

| File | Dimensioni | Uso |
|---|---|---|
| art/ch07/07_maglia.webp | 1024 × 1024 (quadrata) | **Presente** (Gabri, 18/12). Maglia rivelata a destra del testo, 515 × 515, a colori (senza filtro) |
| art/ch07/07_pacchetto.webp | 1024 × 904 | Pacchetto chiuso al centro, 340 × 300 a schermo (con l'immagine non c'è l'animazione del coperchio, solo scossa e lampo) |
