# Piano: analisi senza comunità al 100% di prosumer

22 dicembre 2026. Stato: approvato il 22 dicembre 2026, correggendo anche le fasce delle tabelle della presentazione.

Si tolgono le 76 comunità con il 100% di prosumer e si rifà tutta l’analisi sulle 219 rimaste, in tutte le repliche. Si aggiungono le 11 tabelle della presentazione e, alla fine, una dashboard con i risultati e le differenze. Le simulazioni non vanno ripetute: serve circa un’ora di MATLAB sul tuo PC. Il lavoro sta nel branch `claude/project-thread-u3kbxw`, con un commit per ogni passo.

## 1. Obiettivo

Ripetere le analisi della tesi (20 repliche più r00, da 5 a 25 membri, dieci metodi) senza il livello di penetrazione al 100%, e misurare che cosa cambia.

**Che cos’è r00.** È la replica di controllo, con le schede originali. Verifica il generatore delle repliche e non entra in nessun risultato: quelli vengono da r01-r20.

**Come è definita la penetrazione.** È il campo `penetrazione_prosumer_pct` della scheda. Vale 100 solo nelle schede `CER_0_N_0`, cioè senza consumatori puri. Ogni taglia ha quattro fasce e il 100% è sempre la quarta.

| Comunità per replica | Prima | Tolte | Dopo |
| --- | --- | --- | --- |
| Solo famiglie | 28 | 7 | 21 |
| Con PA | 80 | 21 | 59 |
| Con imprese (anche con PA) | 187 | 48 | 139 |
| Totale | 295 | 76 | 219 |
| Totale su 20 repliche | 5900 | 1520 | 4380 |

**Lettura scelta.** Ho inteso «togliere» il livello, non sostituirlo con un altro (per esempio 90%). Vale anche per le varianti con PA e imprese. Sostituirlo richiederebbe schede e simulazioni nuove, quindi un altro piano.

## 2. Soluzione proposta

1. Per ogni replica si parte dal checkpoint già unito, che contiene i risultati delle 295 comunità, e si tolgono quelle al 100%.
2. `MAIN2` riparte da lì con i comandi che ha già (`MAIN2_RIPRENDI` e `MAIN2_SCHEDE`). Trova tutte le comunità calcolate e rifà solo l’analisi fra comunità.
3. La catena Python (`analisi_finale.sh` e `analisi_aggiuntive.py`) produce aggregati, figure, tabelle LaTeX e rapporto in cartelle nuove.
4. Lo script di confronto mette a fianco prima e dopo.

**I risultati «prima» sono già al sicuro.** Sono versionati in `outputs/repliche/unito/` e `outputs/tesi_finale/`, insieme ai 63 checkpoint dei tre blocchi di taglia. Il nuovo lavoro non ci scrive sopra.

### Obiezioni considerate

| Obiezione | Risposta |
| --- | --- |
| I risultati di una comunità dipendono dalle altre? | No. `MAIN2` azzera le variabili a ogni comunità; il confronto fra comunità viene dopo il ciclo. Per questo non serve risimulare. |
| Senza il 100% le fasce cambiano numero? | No. Le fasce sono ranghi dentro la taglia. Alcune varianti con PA e imprese non hanno le fasce basse, ma ho controllato che la fascia 3 c’è sempre: 1, 2 e 3 restano le stesse. |
| Non basta filtrare le tabelle già pronte? | Solo in parte. Inversioni, perdite fra criteri, gruppi di indicatori, fronte di Pareto ed effetto della composizione sono calcolati su tutte le comunità insieme e vanno rifatti in MATLAB. |
| Meglio rifare tutto da zero? | Darebbe gli stessi numeri. Secondo i registri il solo blocco da 20-25 membri ha richiesto da 2 a 5 ore per quasi ogni replica. |
| Togliere un livello dopo aver visto i risultati è una scelta di comodo? | È l’obiezione che resta. Nella tesi va motivata, e consiglio di citare i risultati con il 100% come verifica di sensibilità. La motivazione è una tua scelta. |

## 3. Tabelle della presentazione

Le 11 tabelle sono chiare e si possono aggiungere come nuovo passo di `analisi_finale.sh`. Ho provato `tabelle_presentazione.py` fuori dalla repository: sui dati attuali legge 5900 comunità e finisce in circa un minuto. Usa file già versionati, quindi non serve MATLAB. Servono tre adattamenti.

| Punto | Problema | Soluzione proposta |
| --- | --- | --- |
| T5b | Senza il 100% lo script si ferma, perché confronta la fascia 1 con la 4. | Confrontare la prima fascia con l’ultima presente: 1 contro 3. |
| Numero della fascia | In 23 comunità su 295 per replica la fascia è sbagliata. Dove mancano le schede con pochi prosumer, la prima presente viene chiamata fascia 1 anche se è la 2 o la 3. | Prendere la fascia dalla scheda omonima di sole famiglie, come fa già `aggrega_repliche.py`. |
| Nomi dei file | `_5900` non è più vero: le comunità diventano 4380. | Usare il suffisso `_tutte`. |

**La correzione delle fasce cambia alcuni numeri già mostrati.** Riguarda le tabelle per fascia: T3, T5, T5b, T8 (gruppo × fascia), T9, T10 e T11. Cambiano solo i gruppi con edifici pubblici e il totale; sole famiglie e sole imprese restano uguali.

| Perdita nella figura della slide 15 | Slide | Fasce corrette |
| --- | --- | --- |
| Forza incentivante → Fairness Index, famiglie + PA + imprese, fascia 3 | 0,53 | 0,64 |
| Forza incentivante → Fairness Index, famiglie + PA, fascia 3 | 0,45 | 0,49 |
| Gini → forza incentivante, famiglie + PA, fascia 2 | 0,74 | 0,70 |

Per le quattro coppie della figura il conteggio delle repliche (T5b) non cambia, quindi «20 repliche su 20» resta valido. Le tabelle si calcolano con la stessa regola prima e dopo, così il confronto misura solo l’effetto del 100%.

### Che cosa cambia senza il 100%

Anteprima con le fasce corrette, sulle 4380 comunità:

| Risultato | Slide | Senza il 100% |
| --- | --- | --- |
| Miglior caso peggiore (slide 16) | Weighted Solidarity, 0,24 | Shapley, 0,22 (Weighted Solidarity 0,21) |
| Varianza del Fairness Index dovuta alla composizione (slide 17) | 51% | 65% |
| Varianza della forza incentivante dovuta alla composizione (slide 17) | 27% | 52% |
| Perdita Forza incentivante → Fairness Index (slide 14) | 0,60 | 0,68 |

## 4. Dashboard

È l’ultimo passo, quando i numeri sono definitivi. Sarà una pagina privata su claude.ai, visibile solo a te finché non la condividi. I dati vengono da un file prodotto da uno script versionato, quindi ogni numero è tracciabile.

| Scheda | Contenuto |
| --- | --- |
| Risultati | Tutti i risultati nuovi con tre fasce: conclusioni e robustezza, chi vince su ogni indicatore, accordo, perdite, varianza, inversioni, Pareto, soglia del 55%, VAN e le 11 tabelle. Filtri per gruppo, fascia e meccanismo. |
| Differenze in sintesi | Conclusioni che reggono, cambiano o spariscono, e gli spostamenti più grandi. |
| Differenze in dettaglio | Ogni tabella con prima, dopo e differenza, filtrabile. |
| Controlli | Esito delle verifiche: comunità rimaste invariate, fasce 1-3 invariate, numero di comunità e repliche. |

## 5. File coinvolti

Nessuna modifica a `MAIN2.m`, alle funzioni in `funzioni/` o ai due layer. I percorsi sono quelli della repository riordinata.

| File | Cosa cambia |
| --- | --- |
| `CER_repliche/unisci_senza100.sh` | Nuovo. Per ogni replica toglie il 100% dal checkpoint, lancia `MAIN2` e salva tabelle ed export. |
| `CER_repliche/togli_penetrazione100.m` | Nuovo. Filtra i risultati leggendo la penetrazione, non il nome del file. Si ferma se non restano 219 comunità. |
| `CER_repliche/confronta_prima_dopo.py` | Nuovo. Confronto prima/dopo (sezione 7), esteso alle 11 tabelle. La bozza è pronta. |
| `CER_repliche/analisi_finale.sh` | Opzione per il numero di comunità attese (senza opzione resta 295) e nuovo passo per le tabelle della presentazione. |
| `CER_repliche/analisi_aggiuntive.py` | Oggi si blocca senza la fascia 4: tre punti danno per scontato che ci sia, e un controllo si aspetta 5900 comunità. |
| `CER_repliche/rapporto_repliche.py` | Oggi si rifiuta di scrivere il rapporto se non trova 295 comunità e quattro fasce. Vanno adattati anche i testi che parlano di quattro fasce e del 100%. |
| `CER_repliche/grafici_repliche.py` | Solo il titolo della figura G11, che cita la fascia 4. |
| `.gitignore`, `outputs/LEGGIMI.md` | Regole e descrizione delle cartelle nuove. |

Si aggiungono altri due file nuovi:

- `CER_repliche/tabelle_presentazione.py`: il tuo script con i tre adattamenti della sezione 3. Scrive in `aggregato/presentazione/`.
- `CER_repliche/dati_dashboard.py`: raccoglie risultati, differenze e controlli nel file letto dalla dashboard.

I risultati nuovi vanno in `outputs/repliche_senza100/` e `outputs/tesi_finale_senza100/`: circa 140 MB di export e 77 MB di tabelle. Propongo di versionare tabelle, aggregati e risultati finali, e di lasciare sul PC gli export, che ripetono dati già presenti.

## 6. Effetti attesi e rischi

Ho provato la catena Python su una copia filtrata, fuori dalla repository. I numeri qui sotto sono un’anteprima, da confermare con il run.

| Risultato | Prima | Dopo (anteprima) |
| --- | --- | --- |
| Conclusioni di robustezza che reggono | 328 su 334 | 245 su 250 |
| τ(Gini, forza incentivante) scende di almeno 0,3 | 20/20, fascia 1 → 4 | 20/20, fascia 1 → 3 |
| Shapley fra i primi sul Fairness Index (solo famiglie, mediana) | 50% | 33% |
| Varianza spiegata dalla penetrazione, Fairness Index | 72% | 79% |
| Varianza spiegata dalla penetrazione, forza incentivante | 69% | 77% |
| Varianza spiegata dalla taglia, allineamento lordo | 29% | 45% |
| Comunità di sole famiglie con almeno un VAN negativo, Shapley | 25% | 2% |
| Comunità di sole famiglie con almeno un VAN negativo, Equal Split | 9% | 0% |
| Comunità sopra la soglia del 55% (solo famiglie) | 70 su 560 | 70 su 420 |

- **Non deve cambiare:** ogni numero delle singole comunità rimaste e ogni risultato delle fasce 1-3.
- **Reggono nell’anteprima:** i tre poli (Equal Split su Gini, Variance Least Core su merito e stabilità, Pearson Key e Tri-level EP sull’incentivo) e il capovolgimento fra merito e incentivo.
- **Ancora da misurare:** le analisi che richiedono MATLAB, elencate nella sezione 2.
- **Si perde:** tutto ciò che la tesi dice sulla fascia 4.

**Rischio principale.** I due insiemi di risultati potrebbero confondersi. Per questo hanno cartelle separate, e `numeri_tesi.tex` della tesi non si tocca in questo lavoro.

**Fuori da questo piano:**

- L’aggiornamento della tesi. I capitoli 4, 6, 7 e 8, i sommari e alcune tabelle citano la fascia 4 o le 295 comunità.
- Gli errori già annotati in `Modifiche_da_fare.md`, come le repliche senza vittorie escluse dalle mediane. Correggerli insieme mescolerebbe due effetti nel confronto.

## 7. Come verifichiamo

1. **Stesso codice prima e dopo.** Si rifà la replica r01 con tutte le 295 comunità sulla repository riordinata. Le tabelle devono coincidere con quelle versionate. Se non coincidono, ci si ferma.
2. **Una replica di prova.** Si lancia r01 senza il 100% e si controllano le 219 comunità, i 16 livelli di composizione e i 10 metodi. Solo dopo si lanciano le altre.
3. **Invarianti su tutte le repliche.** Lo script di confronto si ferma con un errore se una comunità rimasta, l’accordo fra indicatori o i vincitori nelle fasce 1-3 sono cambiati.
4. **Differenze.** Lo stesso script scrive una tabella prima/dopo per varianza, perdite, inversioni, composizione, Pareto, soglia e VAN, l’elenco delle conclusioni cambiate e una sintesi leggibile.

**Tabelle della presentazione.** Prima di correggere le fasce, lo script deve ridare i numeri del tuo originale sui dati attuali. Così ogni differenza successiva è attribuibile alla sola correzione.

Ho provato la bozza dello script sulla copia filtrata. Passa sui dati corretti e segnala sia un valore alterato sia una comunità mancante, inseriti apposta.

## 8. Passi, commit e tempi

Ogni riga è un commit nel branch. Il codice lo scrive Sonnet 5.6.

| Commit | Contenuto | Dove |
| --- | --- | --- |
| 0 | Questo piano, in `docs/analisi_finale/` | Cloud, già fatto |
| 1 | Script che toglie il 100% e rilancia l’analisi fra comunità | Cloud |
| 2 | Adattamento degli script Python a tre fasce | Cloud |
| 3 | Tabelle della presentazione, prima come l’originale e poi con le fasce corrette (due commit) | Cloud |
| 4 | Codice del confronto prima/dopo | Cloud |
| 5 | Controllo su r01 e risultati di tutte le repliche (circa 1 ora) | MATLAB sul tuo PC |
| 6 | Aggregati, figure, tabelle e rapporto senza il 100% | PC o cloud |
| 7 | Differenze prima/dopo | PC o cloud |
| 8 | Dati della dashboard e pubblicazione della pagina | Cloud |

Nel cloud MATLAB non c’è, quindi i due passi centrali richiedono il PC acceso. Servono le cartelle `CER_repliche/r00`-`r20`, che non sono versionate: se mancano, `genera_repliche.py` le ricrea identiche in 1-2 minuti.
