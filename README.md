# Master-Thesis-Project: analisi CER

Simulazione e analisi tecnico-economica di **Comunità Energetiche Rinnovabili (CER)**
italiane: profili di carico, bilancio orario dell'energia condivisa, ripartizione
dell'incentivo fra i membri con dodici regole, giudizio di ogni ripartizione con otto
indicatori e confronto su una griglia di comunità (taglia, prosumer, PA e imprese),
ripetuta su 20 estrazioni delle famiglie.

**Autore:** Alberto Scimonelli, Tesi di Laurea Magistrale, 2026

## Dove trovare cosa

| Cerco | Vado in |
|---|---|
| La spiegazione completa del progetto (metodi, indicatori, risultati) | [docs/MANUALE.md](docs/MANUALE.md) |
| Il dettaglio di un file o di una funzione | [docs/STRUTTURA_PROGETTO2.txt](docs/STRUTTURA_PROGETTO2.txt) |
| La derivazione matematica dei metodi di ripartizione | [docs/GUIDA_modelli_distribuzione.md](docs/GUIDA_modelli_distribuzione.md) |
| I risultati della tesi | [outputs/LEGGIMI.md](outputs/LEGGIMI.md) |
| La fonte di un dato delle schede | [DATA_SOURCES.md](DATA_SOURCES.md) |
| Come si compila una scheda | [CER_input.txt](CER_input.txt) |
| La validazione dei profili di carico | [docs/validazione/](docs/validazione/) |
| Audit, vecchie mappe e appunti superati | [docs/storico/](docs/storico/) |

Nel codice e negli altri documenti, i richiami del tipo «README §7.12» indicano i
paragrafi di [docs/MANUALE.md](docs/MANUALE.md).

## Il flusso in due stadi

```
STADIO 1, Python (CER_LoadProfiles/)      STADIO 2, MATLAB (cartella principale)
profili di carico orari    ---------->    MAIN2.m  ---------->  outputs/
          |                                  ^
          v                                  |
CER_configuration*/ (schede)      PV_Generation/ + prezzi zonali MGP 2025
```

I due stadi comunicano solo tramite file.

## Come si esegue

```bash
# Stadio 1, solo se i profili vanno rigenerati (alcune ore)
cd CER_LoadProfiles
python generate_load_profiles.py --config config/simulation_config.lombardia100.yaml
cd ..
python CER_LoadProfiles/arricchisci_schede.py

# Stadio 2, dalla cartella principale
MAIN2_SCHEDE="CER_0_5_0;CER_2_3_0" matlab -batch "MAIN2"

# Repliche e analisi completa
bash CER_repliche/lancia_repliche.sh <blocco> <min_membri> <max_membri> <repliche...>
bash CER_repliche/analisi_finale.sh      # circa 10 minuti, senza MATLAB
```

Le variabili `MAIN2_*`, i tempi e i requisiti (Optimization Toolbox) sono in
[docs/MANUALE.md, §3](docs/MANUALE.md#3-come-eseguirlo).

## Cartelle

| Percorso | Contenuto |
|---|---|
| `MAIN2.m` | Punto d'ingresso dell'analisi |
| `MAIN.m` | Versione precedente, solo storica: i suoi numeri non vanno citati |
| `imposta_percorsi.m` | Aggiunge `funzioni/` e `test/` al path; va eseguito prima di usare una funzione a mano |
| `funzioni/dati/` | Lettura di schede, profili e prezzi |
| `funzioni/layer1_valorizzazione/` | Tariffa incentivante, scaglione, fattore F |
| `funzioni/layer2_allocazione/` | Metodi di ripartizione e v(S) |
| `funzioni/indicatori/` | Equità, stabilità, forza incentivante, soglia, VAN |
| `funzioni/confronto_comunita/` | Accordo fra indicatori, inversioni, trade-off |
| `funzioni/grafici/`, `funzioni/salvataggio/` | Figure e tabelle su file |
| `funzioni/solo_main1/` | Usate solo da `MAIN.m` e dai test |
| `funzioni/dimensionamento_pv/` | `optimizer_PV.m` e `pv_*.m` |
| `test/` | Test e controlli di regressione |
| `CER_configuration/` | Schede delle comunità e scenario economico |
| `CER_configuration_PA/`, `CER_configuration_IND/` | Schede con PA e con imprese |
| `CER_repliche/` | Repliche dei partecipanti e analisi completa |
| `CER_LoadProfiles/` | Generazione e validazione dei profili di carico |
| `PV_Generation/` | Produzione fotovoltaica oraria (PVsyst) |
| `data/` | Dati esterni con la fonte |
| `outputs/` | Risultati |
| `archive/` | Codice superato |
