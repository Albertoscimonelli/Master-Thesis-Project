# outputs: quali risultati valgono

Stato al 3 novembre 2026 ([manuale](../docs/MANUALE.md), §7.12-§7.14).

## Risultati della tesi

| Cartella | Contenuto |
|---|---|
| `repliche/unito/aggregato/` | Numeri in chiaro: `sintesi.md`, `robustezza.csv`, `van.csv`, `soglia.csv` |
| `repliche/unito/rNN/` | Tabelle ed export di ogni replica, per rifare l'analisi |
| `tesi_finale/` | Figure, tabelle LaTeX, `numeri_tesi.tex`, `conclusioni.csv` |
| `repliche_senza100/unito/` | Come `repliche/unito/`, senza le comunità al 100% di prosumer (219 su 295 per replica) |
| `tesi_finale_senza100/` | Come `tesi_finale/`, senza il 100%; in `differenze/` il confronto prima/dopo |
| `report/RISULTATI_repliche_2026-11-03.html` | Rapporto commentato |

## Di supporto

| Cartella | Contenuto |
|---|---|
| `repliche/fino15/`, `da18/`, `da20a25/` | Blocchi di taglia da cui nasce la lettura unita |
| `repliche/controlli_*`, `prova_*` | Controlli di regressione e prove |
| `workspace/` | Strumenti dell'analisi ([LEGGIMI](workspace/LEGGIMI.md)) |

## Superati: non citare

`tables/`, `tables_main2*/`, `tables_tesi*/`, gli export in `workspace/` e gli altri file di
`report/` dei run del 13-28 ottobre. Eccezione: `report/scaling_metodi_ripartizione.md` e
`report/validazione_lombardia100.md` restano riferimenti tecnici.

Un nuovo run di `MAIN2` senza `MAIN2_CARTELLA` riscrive `tables_main2/`.
