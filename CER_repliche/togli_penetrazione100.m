function togli_penetrazione100(fileRisultati, suffisso, fileSelezione, attese, soglia)
%TOGLI_PENETRAZIONE100  Checkpoint di MAIN2 senza le comunita' al 100% di prosumer.
%
%   togli_penetrazione100(fileRisultati, suffisso, fileSelezione, attese, soglia)
%
%   Carica RESULTS (di norma il checkpoint unito di una replica, 295 comunita'), tiene le
%   comunita' con penetrazione minore di `soglia` e scrive:
%     outputs/checkpoint_main2_<suffisso>.mat  RESULTS filtrato, nello stesso ordine
%     fileSelezione                            le etichette rimaste separate da ';', cioe' il
%                                              valore di MAIN2_SCHEDE per lo stesso elenco
%   Poi MAIN2 con MAIN2_RIPRENDI=1, MAIN2_CARTELLA=<suffisso> e quella selezione trova tutte
%   le comunita' gia' fatte e rifa' la sola analisi fra comunita'. Nessun numero di una
%   comunita' viene ricalcolato o modificato.
%
%   Il filtro legge RESULTS.penetrazione, cioe' il dato della scheda che load_cer_input ha
%   validato, e non il nome del file.
%
%   attese   numero di comunita' che devono restare: se non torna ci si ferma
%   soglia   def. 100. Inf = non togliere niente (serve al controllo sulla replica intera)
%
%   Vedi anche: unisci_senza100.sh, unisci_blocchi, MAIN2 (checkpoint e ripresa)

    if nargin < 5 || isempty(soglia), soglia = 100; end

    K = load(fileRisultati, 'RESULTS');
    RESULTS = K.RESULTS;
    prima = numel(RESULTS);
    RESULTS = RESULTS([RESULTS.penetrazione] < soglia - 1e-6);

    assert(numel(RESULTS) == attese, ...
           'togli_penetrazione100: restano %d comunita'' su %d, attese %d (%s)', ...
           numel(RESULTS), prima, attese, fileRisultati);

    save("outputs/checkpoint_main2_" + suffisso + ".mat", 'RESULTS');
    f = fopen(fileSelezione, 'w');
    assert(f > 0, 'togli_penetrazione100: non riesco a scrivere %s', fileSelezione);
    fprintf(f, '%s', strjoin(string({RESULTS.etichetta}), ";"));
    fclose(f);
    fprintf('togli_penetrazione100: %d comunita'' tenute su %d\n', numel(RESULTS), prima);
end
