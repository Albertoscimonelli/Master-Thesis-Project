# Guida rapida per Claude

Tesi sulle CER in Italia. Modello MATLAB a due livelli: Layer 1 (bilancio energetico
aggregato e valorizzazione) e Layer 2 (allocazione fra i membri). Rispondi in italiano.

## Regole
- Nessuna modifica al codice senza un piano approvato. L'architettura a due layer,
  l'organizzazione di file e funzioni principali, il flusso dei dati e le interfacce
  non si toccano.
- Non inventare valori: ogni parametro ha una fonte citabile. Distingui letto e assunto.
- Dopo una modifica: esegui, confronta prima e dopo (`outputs/workspace/strumenti/confronta_csv.py`).
  La pipeline è deterministica: le tabelle devono uscire identiche al byte.

## Dove cercare
| Cerco | Vado in |
|---|---|
| Funzioni | `funzioni/<gruppo>/` (dati, layer1_valorizzazione, layer2_allocazione, indicatori, confronto_comunita, grafici, salvataggio, solo_main1, dimensionamento_pv); test in `test/`; path con `imposta_percorsi` |
| Flusso completo dell'analisi | `MAIN2.m` (indice delle sezioni nell'intestazione) |
| Cosa fa un file | `docs/STRUTTURA_PROGETTO2.txt` §5, oppure la prima riga del file |
| Metodo, indicatore, «README §x» | `docs/MANUALE.md` (cerca il titolo del paragrafo con grep) |
| Formule dei metodi | `docs/GUIDA_modelli_distribuzione.md` |
| Bilancio e valorizzazione (Layer 1) | `funzioni/dati/load_cer_data.m`, `funzioni/layer1_valorizzazione/`, `MAIN2.m` |
| Schede e scenario | `CER_configuration/`, lette da `funzioni/dati/load_cer_input.m` |
| Risultati validi | `outputs/repliche/unito/aggregato/`, `outputs/tesi_finale/` |

## Attenzione ai file grandi
Non leggere per intero `docs/MANUALE.md`, `docs/GUIDA_modelli_distribuzione.md`,
`MAIN.m`, `MAIN2.m` né i CSV in `outputs/`: usa grep e leggi solo le parti che servono.
`outputs/tables_main2*/` e `tables_tesi*/` sono run superati.
