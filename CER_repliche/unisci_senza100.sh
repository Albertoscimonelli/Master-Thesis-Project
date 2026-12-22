#!/usr/bin/env bash
# Analisi fra comunita' delle repliche SENZA le comunita' al 100% di prosumer (219 su 295).
# Piano: docs/analisi_finale/PIANO_senza_prosumer_100.md
#
#   bash CER_repliche/unisci_senza100.sh <repliche...>           per esempio $(seq 0 20)
#   bash CER_repliche/unisci_senza100.sh --controllo <repliche>  tutte e 295, per verificare che
#                                                                il codice di oggi ridia le
#                                                                tabelle versionate
#
# Per ogni replica, una dopo l'altra:
#   1. parte dal checkpoint unito outputs/repliche/unito/rNN/checkpoint.mat; se manca (e' locale)
#      lo rifa' dai tre blocchi versionati con unisci_blocchi;
#   2. togli_penetrazione100 toglie le comunita' al 100% di prosumer;
#   3. MAIN2 con MAIN2_RIPRENDI=1 le trova tutte gia' fatte e rifa' la sola analisi fra comunita';
#      poi workspace ed export, come unisci_repliche.sh.
# Uscite in outputs/repliche_senza100/unito/rNN/ (tables/, export/, workspace.mat, log), oppure in
# outputs/repliche_senza100/controllo/rNN/ con --controllo. outputs/repliche/ si legge soltanto.
# Le repliche gia' fatte si saltano. Una riga per replica in avanzamento.txt. Esce con 1 se una
# replica fallisce.
set -u
cd "$(dirname "$0")/.." || exit 1

NOME="unito"; ATTESE=219; SOGLIA=100
if [ "${1:-}" = "--controllo" ]; then NOME="controllo"; ATTESE=295; SOGLIA=Inf; shift; fi
[ $# -gt 0 ] || { echo "uso: bash CER_repliche/unisci_senza100.sh [--controllo] <repliche...>"; exit 2; }
command -v matlab >/dev/null || { echo "MATLAB non e' nel PATH"; exit 1; }

OUT="outputs/repliche_senza100/$NOME"
mkdir -p "$OUT"
FALLITE=0
nota() { echo "$(date '+%F %T') $*" | tee -a "$OUT/avanzamento.txt"; }

for R in "$@"; do
    NN=$(printf "%02d" "$R")
    SUF="rep${NN}_senza100_$NOME"
    DEST="$OUT/r$NN"
    RAD="CER_repliche/r$NN"
    UNITO="outputs/repliche/unito/r$NN/checkpoint.mat"
    if [ -f "$DEST/workspace.mat" ] && [ -d "$DEST/export" ]; then
        nota "r$NN gia' fatta, salto"; continue
    fi
    if [ ! -d "$RAD/CER_configuration" ]; then
        nota "r$NN mancano le schede in $RAD: python -I CER_repliche/genera_repliche.py --repliche $R --max-membri 25"
        FALLITE=1; continue
    fi
    mkdir -p "$DEST"
    INIZIO=$(date +%s)
    nota "r$NN avvio"
    TMPCK=""
    PREPARA=""
    if [ ! -f "$UNITO" ]; then
        # apici singoli: matlab -batch lanciato da bash perde le virgolette doppie
        TMPCK="outputs/checkpoint_main2_${SUF}_intero.mat"
        B="{'outputs/repliche/fino15/r$NN/checkpoint.mat','outputs/repliche/da18/r$NN/checkpoint.mat','outputs/repliche/da20a25/r$NN/checkpoint.mat'}"
        PREPARA="unisci_blocchi('$RAD', $B, '${SUF}_intero', 25);"
        UNITO="$TMPCK"
    fi
    matlab -batch "imposta_percorsi; addpath('CER_repliche'); addpath('outputs/workspace/strumenti'); $PREPARA togli_penetrazione100('$UNITO', '$SUF', '$DEST/schede.txt', $ATTESE, $SOGLIA)" \
        > "$DEST/filtro.log" 2>&1
    ESITO=$?
    if [ $ESITO -eq 0 ]; then
        CMD="MAIN2; vv = intersect({'RESULTS','AGR','LIV','GRID','REV','SINT','F1','PERD','CLUS','SENS'}, who); save('$DEST/workspace.mat', vv{:}); addpath('outputs/workspace/strumenti'); esporta_run_livelli('$DEST/workspace.mat', '$DEST/export')"
        MAIN2_RIPRENDI=1 MAIN2_RADICE="$RAD" MAIN2_MAX_UTENTI=25 MAIN2_IND=1 MAIN2_CARTELLA="$SUF" \
            MAIN2_SCHEDE="$(cat "$DEST/schede.txt")" matlab -batch "$CMD" > "$DEST/main2.log" 2>&1
        ESITO=$?
    fi
    [ -d "outputs/tables_main2_$SUF" ] && rm -rf "$DEST/tables" && mv "outputs/tables_main2_$SUF" "$DEST/tables"
    # il checkpoint filtrato e' una copia: si rifa' in pochi secondi
    rm -f "outputs/checkpoint_main2_$SUF.mat"
    [ -n "$TMPCK" ] && rm -f "$TMPCK"
    [ -d "outputs/figures_main2_$SUF" ] && rm -rf "outputs/figures_main2_$SUF"
    DURATA=$(( $(date +%s) - INIZIO ))
    if [ $ESITO -eq 0 ]; then
        nota "r$NN fatta in $DURATA s"
    else
        rm -f "$DEST/workspace.mat"
        nota "r$NN FALLITA ($ESITO) dopo $DURATA s, vedi $DEST/*.log"; FALLITE=1
    fi
done
exit $FALLITE
