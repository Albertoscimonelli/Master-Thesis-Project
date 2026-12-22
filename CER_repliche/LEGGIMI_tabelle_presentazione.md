# Tabelle aggiunte per la presentazione

Il codice della tesi (`CER_repliche/aggrega_repliche.py`) calcola perdite, τ e varianza solo sulle **560 comunità domestiche** (livello PA0). Per la presentazione le stesse analisi sono state estese a **tutte le 5.900 comunità** e separate per **gruppo di composizione**. Le tabelle nuove sono 11 e le produce tutte lo script `tabelle_presentazione.py`.

## Come usarlo

1. Copia `tabelle_presentazione.py` in `Master-Thesis-Project/CER_repliche/`.
2. Lancialo dopo `aggrega_repliche.py`: `python tabelle_presentazione.py`. Dura circa un minuto.
3. Le tabelle finiscono in `outputs/repliche/unito/aggregato/presentazione/`.

Legge solo due file per replica e per livello di composizione, già presenti nelle uscite: `sintesi/rimpianto_per_comunita.csv` e `sintesi/tau_per_cella.csv`.

## Le fasce (correzione del 22 dicembre 2026)

La fascia di una comunità è quella della scheda omonima del livello PA0. La colonna `Fascia` dei file
`sintesi/` è sbagliata in 23 comunità su 295 per replica (livelli con edifici pubblici o imprese).
Rispetto ai numeri usati nella presentazione cambiano T3, T5, T8 (gruppo × fascia), T9, T10 e T11 e
alcuni conteggi di T5b; T1, T2, T4, T6, T7 e T8 per gruppo non cambiano.

## Regole comuni

- **Punteggio** = 1 − rimpianto (min–max sui dieci meccanismi, per comunità e indicatore).
- **Pari merito**: rimpianto ≤ 0,10, oppure, solo per l'eccesso massimo, ≤ 5% di v(N).
- **Perdita A → B**: tra i meccanismi primi o pari merito su A, il rimpianto più basso su B. È la stessa regola di `tradeoff_losses.m`.
- **Aggregazione delle perdite**: media sulle comunità di ogni replica, poi mediana (e p10, p90) sulle 20 repliche.
- **Gruppi**: H = solo famiglie (560), H+PA = con edifici pubblici (1.600), H+SME = con imprese (960), H+PA+SME = con entrambi (2.780).
- L'Adaptive Sampling Shapley (da 20 membri) è unito a Shapley.

## Le 11 tabelle

| # | File | Contenuto | Dove si usa |
|---|---|---|---|
| T1 | `T01_poli_tutte.csv` | % di comunità in cui ogni meccanismo è primo o pari merito, meccanismo × indicatore | Slide 13 (tre poli) |
| T2 | `T02_matrice_perdite_tutte.csv` (+ `_mediana`) | Matrice dei costi 8 × 8: perdita A → B, mediana, p10, p90 sulle repliche | Slide 14 |
| T3 | `T03_perdite_per_fascia_tutte.csv` | Perdita A → B per fascia di penetrazione (1–4; 1–3 senza il 100%) | Slide 15, dispensa |
| T4 | `T04_perdite_per_gruppo.csv` | Perdita A → B per gruppo di composizione (tutte + 4 gruppi) | Slide 15, dispensa, supporto |
| T5 | `T05_perdite_gruppo_fascia.csv` | Perdita A → B per gruppo × fascia, mediana, p10, p90 | Figura della slide 15 |
| T5b | `T05b_verso_per_replica.csv` | In quante repliche la perdita in fascia 1 supera quella nell'ultima fascia (la 4, oppure la 3 senza il 100%) | Slide 15 ("20 repliche su 20") |
| T6 | `T06_perdite_16_livelli.csv` | Perdita A → B per numero di imprese × numero di edifici pubblici (16 livelli) | Supporto |
| T7 | `T07_punteggi_mediani.csv` (+ `_tutte`) | Punteggio mediano e quartili, meccanismo × indicatore, per tutte e per gruppo | Slide 16 (heat map), supporto |
| T8 | `T08_caso_peggiore_*.csv` | Caso peggiore di ogni meccanismo (minimo degli otto punteggi mediani), per gruppo e per gruppo × fascia, con l'indicatore che lo determina | Slide 16 (0,24), supporto 23 |
| T9 | `T09_varianza_punteggi_tutte.csv` | Quote della varianza dei punteggi (%): penetrazione, taglia, composizione, interazioni, partecipanti | Slide 17 |
| T10 | `T10_varianza_perdite.csv` | Stessa scomposizione applicata alle perdite, per sette coppie | Dispensa (domande sulla slide 15) |
| T11 | `T11_tau_gruppo_fascia.csv` | τ di Kendall per gruppo × fascia, quattro coppie di indicatori | Supporto |

## Note sul calcolo

- **T9 e T10, scomposizione della varianza.** La varianza totale si divide in "dentro la cella" (stessa scheda e livello, repliche diverse = partecipanti) e "fra le celle". Quella fra le celle si ripartisce fra penetrazione, taglia e composizione (16 livelli) con i valori di Shapley dell'R² di regressioni a variabili indicatrici. Quello che le tre variabili non spiegano sono le interazioni. Per T9 le quote sono pesate sulla varianza totale di ogni meccanismo. Rispetto a `varianza.csv` della tesi, che ha quattro fattori sulle sole famiglie, qui c'è in più la composizione.
- **Fattori non incrociati.** Le imprese esistono solo da 15 membri in su, quindi taglia e composizione non sono incrociate. Per questo le interazioni sono ampie (22–42%).

## Verifica

Lo script rifà i numeri usati nelle slide e nella dispensa. Le tabelle T1, T2, T7, T8, T9, T10 e T11 coincidono con quelle calcolate per la presentazione. T3 coincide tranne tre caselle che valgono esattamente x,xx5 e che si arrotondano dall'altra parte: nessuna di queste è nelle slide.
