clear; clc;
close all;
imposta_percorsi;   % funzioni/ e test/

%% ========================================================================
%  MAIN2.m  -  Variante di MAIN.m con il set ridotto di metodi e indicatori
%
%  MAIN.m resta il riferimento e non si modifica. Differenze di MAIN2:
%    - Fase 2: rimossi Nash Bargaining (= Marginal Contribution con d_i = 0),
%      Stratified Expected Value (scarto ~23% dallo Shapley esatto) e
%      Pearson-Sharing Rate (quasi identico alla Pearson Key); fuori da Tfair
%      MinMax_pro, MinMax_con, QoS_orig, QoS_new, EI_new. Poi tolti anche la
%      Marginal Contribution come metodo (resta il calcolo dei contributi
%      marginali, riferimento del Fairness Index) e Jain.
%    - Fase 1: Shapley esatto e Adaptive Sampling Shapley, due set di
%      risultati per regime (fase1_shapley_vs_as.m).
%    - Fase 5: soglia di rilevanza del 5% di v(N) sulle inversioni di
%      graduatoria degli indicatori in euro annui (§7b).
%    - Fase 7a: v(S) calcolata una volta e passata a Shapley, Nucleolo ed
%      eccesso di coalizione (shapley_cer_cached, nucleolus_cer_cached).
%    - §0: variabile d'ambiente MAIN2_SCHEDE (facoltativa) per analizzare
%      solo alcune schede; vuota = tutte quelle fino a MAIN2_MAX_UTENTI membri
%      (default 18), livello 0 di CER_configuration/ piu' le varianti con PA
%      di CER_configuration_PA/ (elenco_schede_cer.m). MAIN2_RIPRENDI=1
%      riparte dal checkpoint di un run interrotto.
%
%  MAIN.m  -  Analisi energetica ed economica della CER
%
%  Pipeline (ripetuta per ogni CER di CER_configuration/):
%    0)  Le CER da analizzare (elenco delle schede + ciclo)
%    0a) Configurazione       (lettura della scheda dati della CER)
%    1)  Caricamento dati     (profili di carico + generazione PV)
%    2)  Elaborazione CER     (richiesta totale, energia condivisa, venduta)
%    3)  Analisi economica    (ricavi mensili e annuali, tabella riepilogo)
%   3b-3m) Ripartizione dei benefici con dodici modelli di ripartizione
%    3n) Confronto tra i modelli
%    4)  Costo energia da rete (PUN 2025, per utente e per modalita)
%    5)  Visualizzazione      (istogrammi, profili, confronti)
%    6)  Risultati della CER  (messi da parte in RESULTS per i confronti)
%
%  Questo file e' un ORCHESTRATORE: coordina i passi e commenta le scelte di
%  modello, ma delega il lavoro agli helper (load_cer_data, report_allocation,
%  plot_*). Le sezioni restano indipendenti e facili da estendere.
%
%  NON contiene dati. Membri, tariffe, potenze, impianti, redditi, costi di
%  investimento e parametri di governance stanno tutti nelle schede operative
%  di CER_configuration/, lette da load_cer_input.m. E non ne analizza una
%  sola: le legge tutte, una per giro di ciclo. Aggiungere una comunita' allo
%  studio vuol dire mettere un file in quella cartella, non toccare questo.
%  ========================================================================


%% ========================================================================
%  0) LE CER DA ANALIZZARE
%
%  Ogni scheda di CER_configuration/ e' una comunita' diversa: cambiano i
%  membri, quanti di loro hanno un impianto, quanta potenza c'e' installata.
%  Tutto il resto del file non lo sa e non deve saperlo - gira una volta per
%  scheda, sempre nello stesso modo.
%
%  L'elenco si costruisce dalla cartella, non a mano. Le schede si chiamano
%  CER_<C>_<P>_<E>.txt, e il pattern lascia fuori scenario_economico.txt, che
%  e' lo scenario comune a tutte e non una comunita'. Aggiungere una CER allo
%  studio significa copiare un file li' dentro: qui non si tocca nulla.
%  ========================================================================

CARTELLA_CER = "CER_configuration";

% MAIN2: le schede sono quelle di CER_configuration/ (livello 0, solo domestici)
% piu' le varianti con PA di CER_configuration_PA/PA1..PA3, fino a un tetto di
% membri. L'elenco e il suo auto-test stanno in elenco_schede_cer.m.
%
% IL TETTO. Oltre 18 membri Shapley e Nucleolo non si calcolano (2^n, README
% §14.1); l'eccesso di coalizione si', fino a 25 (dal 30/10/2026,
% coalition_excess_enum). Oltre 25 il Variance Least Core non converge.
% Il default e' 18, cioe' il run con tutti i metodi e la stabilita':
% MAIN2_MAX_UTENTI=25 porta alla griglia fino a 25 (con MAIN2_CARTELLA=griglia25,
% perche' compute_indicator_agreement tiene i soli metodi comuni a tutte le
% comunita'). Le variabili si leggono qui perche' il clear in testa cancella
% qualunque variabile preparata prima.
TETTO_ENV = strtrim(string(getenv("MAIN2_MAX_UTENTI")));
if strlength(TETTO_ENV) > 0
    MAX_UTENTI = str2double(TETTO_ENV);
    assert(isfinite(MAX_UTENTI) && MAX_UTENTI >= 1 && MAX_UTENTI == round(MAX_UTENTI), ...
           'MAIN2_MAX_UTENTI: serve un intero positivo (ricevuto "%s")', TETTO_ENV);
else
    MAX_UTENTI = 18;
end

% Selezione facoltativa, vince sul tetto. Nomi di scheda separati da ';': senza
% cartella e' una scheda di CER_configuration/, per esempio
% MAIN2_SCHEDE="CER_2_3_0;CER_4_4_0"; con cartella e' una variante con PA, per
% esempio MAIN2_SCHEDE="CER_5_5_0;PA2/CER_5_5_0". Vuota = tutte fino al tetto.
SELEZIONE = strtrim(string(getenv("MAIN2_SCHEDE")));
if strlength(SELEZIONE) > 0
    nomiVoluti = strtrim(split(SELEZIONE, ";"));
else
    nomiVoluti = strings(0, 1);
end

% Asse imprese (CER_configuration_IND/, README 7.11), spento di default:
% MAIN2_IND=1 aggiunge le schede con 1-3 imprese (ND1..ND3) e con imprese e PA
% (ND{k}_PA{p}). Senza, l'elenco e quindi il run sono quelli di prima.
CON_IND = strtrim(string(getenv("MAIN2_IND"))) == "1";

% Radice facoltativa delle schede (repliche dei partecipanti, CER_repliche/):
% MAIN2_RADICE=CER_repliche/r01 legge CER_configuration, CER_configuration_PA e
% CER_configuration_IND da quella cartella invece che dalla root del progetto.
% Vuota = le cartelle di sempre, e la chiamata a elenco_schede_cer e' quella di prima.
RADICE = strtrim(string(getenv("MAIN2_RADICE")));
OPT_ELENCO = struct('cartellaBase', CARTELLA_CER, 'maxUtenti', MAX_UTENTI, ...
                    'selezione', nomiVoluti, 'conIND', CON_IND);
if strlength(RADICE) > 0
    RADICE = strip(replace(RADICE, "\", "/"), "right", "/");
    assert(isfolder(RADICE + "/" + CARTELLA_CER), ...
           'MAIN2_RADICE: manca %s/%s', RADICE, CARTELLA_CER);
    CARTELLA_CER = RADICE + "/" + CARTELLA_CER;
    OPT_ELENCO.cartellaBase = CARTELLA_CER;
    OPT_ELENCO.cartellaPA   = RADICE + "/CER_configuration_PA";
    OPT_ELENCO.cartellaIND  = RADICE + "/CER_configuration_IND";
    fprintf('  Schede da %s (MAIN2_RADICE)\n', RADICE);
end

% Percorsi con '/' e non fullfile: MATLAB lo accetta su ogni sistema, ed e' la
% stessa barra dei percorsi [FILE] dentro le schede. Livello 0 per primo, poi
% PA1, PA2, PA3 (e con MAIN2_IND ND1, ND1_PA1, ..., ND3_PA3); dentro ogni
% cartella in ordine alfabetico (l'ordine di dir dipende dal filesystem, quello
% dei risultati no).
[SCHEDE, INFO_SCHEDE] = elenco_schede_cer(OPT_ELENCO);
N_CER  = numel(SCHEDE);

fprintf('\n=== CER da analizzare: %d ===\n', N_CER);
if strlength(SELEZIONE) > 0
    fprintf('  Selezione esplicita da MAIN2_SCHEDE (il tetto di membri non si applica)\n');
else
    fprintf('  Tetto: %d membri (MAIN2_MAX_UTENTI)\n', MAX_UTENTI);
end
for lv = unique(INFO_SCHEDE.LivelloCartella).'
    fprintf('  Livello %s: %d comunita''\n', etichetta_livello(lv), ...
            nnz(INFO_SCHEDE.LivelloCartella == lv));
end
fprintf('  %s\n', SCHEDE);

% Un elemento per CER, riempito in coda a ogni giro (§6). Serve perche' a fine
% esecuzione il workspace contiene solo l'ULTIMA comunita': senza, i confronti
% fra CER non avrebbero piu' i dati su cui lavorare.
RESULTS = struct('scheda', {}, 'nome', {}, 'nUsers', {}, 'userNames', {}, ...
                 'Tcmp', {}, 'Tfair', {}, 'Tfin', {}, 'metodi', {}, ...
                 'soglia', {}, ...
                 'shared_annual', {}, 'sold_annual', {}, 'vGrand', {}, ...
                 'rev_tot_annual', {}, 'contendibleShare', {}, ...
                 'isProsumer', {}, 'forza', {}, 'forzaLorda', {}, ...
                 'penetrazione', {}, 'NPV', {}, 'tempo_analisi_s', {}, ...
                 'tempo_figure_s', {}, 'CFG', {}, 'fase1', {}, ...
                 'etichetta', {}, 'nPA', {}, 'isPA', {}, ...
                 'nND', {}, 'isND', {}, 'livello', {});


%% ========================================================================
%  0b) QUALI FIGURE PRODURRE, E DOVE FINISCONO
%
%  Non e' un dato della comunita' ma una preferenza di presentazione, e sta
%  qui - PRIMA del ciclo - per due motivi. Il primo e' che serve anche alla
%  §7, che gira dopo il ciclo e non vedrebbe una variabile nata dentro. Il
%  secondo e' che ogni giro produce una ventina di figure: con piu' schede si
%  arriva a qualche decina di finestre aperte, che non e' un modo di lavorare.
%
%  I grafici di DETTAGLIO (uno per metodo: i sedici grafici a rete piu' la
%  barra dello Shapley) sono OPT-IN, perche' da soli sono diciassette figure e
%  dicono per un metodo alla volta quello che il confronto d'insieme della §3s
%  dice per tutti insieme. Si accendono quando serve guardare un metodo, non
%  per abitudine.
%
%  Con .esporta le figure finiscono su file (PDF vettoriale per la tesi + PNG),
%  una cartella per scheda; con .chiudi le finestre si chiudono dopo il
%  salvataggio, cosi' il giro successivo parte pulito.
%
%  ========================================================================

FIG = struct( ...
    'profili',      false,  ...   % profili di consumo, 4 giorni tipo
    'energia',      false,  ...   % mensili, PV vs domanda, mappa oraria, durata, TIP_h
    'dettaglio',    false, ...   % 17 grafici di dettaglio, uno per metodo (opt-in)
    'metodi',       false,  ...   % confronto delle quote fra i sedici metodi
    'equita',       false,  ...   % indici, scostamento dal merito, trade-off
    'finanza',      false,  ...   % VAN, tempo di ritorno, composizione del flusso
    'confrontoCER', true,  ...   % confronto fra comunita' (§7, dopo il ciclo)
    'esporta',      false,  ...   % salva le figure su file (vedi nota qui sopra)
    'chiudi',       false,  ...   % chiude le finestre dopo il salvataggio
    'cartella',     "outputs/figures_main2");   % MAIN2: non sovrascrive MAIN

% --- Le tabelle di risultato su file --------------------------------------
%  Interruttore SEPARATO da quello delle figure, e non per simmetria: le figure
%  sono un servizio, queste tabelle sono un risultato. Con .esporta delle figure
%  spento - che e' lo stato attuale - un export gestito dallo stesso flag non
%  girerebbe mai, e i CSV che rispondono alla domanda di ricerca non esisterebbero.
%  A differenza delle figure questi file si VERSIONANO: sono ASCII, pesano poco e
%  si leggono in diff. Le ragioni per esteso in: help save_tables
CSV = struct( ...
    'esporta',  true, ...
    'cartella', "outputs/tables_main2");   % MAIN2: non sovrascrive MAIN

% MAIN2: cartella di uscita facoltativa da fuori, come MAIN2_SCHEDE. Serve a
% tenere separati due run sullo stesso codice: le comunita' fino a 18 membri
% (tutti i metodi, stabilita' compresa) e la griglia fino a 25 (solo i metodi
% che scalano, perche' compute_indicator_agreement tiene i metodi comuni a
% TUTTE le comunita'). Per esempio MAIN2_CARTELLA="griglia25" scrive in
% outputs/tables_main2_griglia25 e outputs/figures_main2_griglia25. Vuota =
% le cartelle di sempre.
SUFFISSO = strtrim(string(getenv("MAIN2_CARTELLA")));
if strlength(SUFFISSO) > 0
    assert(~isempty(regexp(SUFFISSO, '^[A-Za-z0-9_-]+$', 'once')), ...
           'MAIN2_CARTELLA: solo lettere, cifre, _ e - (ricevuto "%s")', SUFFISSO);
    CSV.cartella = CSV.cartella + "_" + SUFFISSO;
    FIG.cartella = FIG.cartella + "_" + SUFFISSO;
end
fprintf('  Tabelle in %s\n', CSV.cartella);

% --- Checkpoint e ripresa --------------------------------------------------
%  Il run completo dura ore, e un errore a meta' (il 5 ottobre un MILP del
%  Variance Least Core ando' in timeout su CER_18_7_0) farebbe perdere tutto.
%  Dopo ogni comunita' RESULTS si salva in outputs/checkpoint_main2[_suffisso].mat;
%  con MAIN2_RIPRENDI=1 si ricarica e il ciclo riparte dalla prima comunita' non
%  fatta. Il checkpoint non cambia nessun numero: e' la stessa struct, scritta
%  su disco. Vale solo per lo stesso elenco di schede: se non coincide con
%  l'inizio dell'elenco attuale ci si ferma, invece di mescolare due run.
FILE_CHECKPOINT = "outputs/checkpoint_main2";
if strlength(SUFFISSO) > 0
    FILE_CHECKPOINT = FILE_CHECKPOINT + "_" + SUFFISSO;
end
FILE_CHECKPOINT = FILE_CHECKPOINT + ".mat";

PRIMO = 1;
if strtrim(string(getenv("MAIN2_RIPRENDI"))) == "1"
    assert(isfile(FILE_CHECKPOINT), ...
           'MAIN2_RIPRENDI: manca il checkpoint %s, non c''e'' niente da riprendere.', ...
           FILE_CHECKPOINT);
    K = load(FILE_CHECKPOINT, 'RESULTS');
    nFatte = numel(K.RESULTS);
    assert(nFatte <= N_CER && isequal(string({K.RESULTS.scheda}).', SCHEDE(1:nFatte)), ...
           ['MAIN2_RIPRENDI: le %d comunita'' del checkpoint non coincidono con ' ...
            'l''inizio dell''elenco attuale (MAIN2_SCHEDE, MAIN2_MAX_UTENTI o ' ...
            'MAIN2_CARTELLA diversi dal run interrotto).'], nFatte);
    RESULTS = K.RESULTS;
    % Checkpoint scritti prima dell'asse imprese: senza imprese il livello e' il
    % numero di PA, e i campi nuovi si ricostruiscono senza ambiguita'.
    if ~isfield(RESULTS, 'livello')
        for c = 1:nFatte
            RESULTS(c).nND     = 0;
            RESULTS(c).isND    = false(size(RESULTS(c).isPA));
            RESULTS(c).livello = RESULTS(c).nPA;
        end
    end
    PRIMO   = nFatte + 1;
    fprintf('  RIPRESA: %d comunita'' gia'' fatte, si riparte dalla %d.\n', nFatte, PRIMO);
    clear K nFatte
end


% --- Cronometro dell'intera esecuzione ------------------------------------
%  tic con un identificatore esplicito, non il tic/toc globale: quello e' uno
%  solo per tutto MATLAB, e qualunque funzione chiamata piu' sotto che lo usi
%  per conto proprio azzererebbe questo senza che nessuno se ne accorga. Con
%  l'identificatore i due cronometri non si vedono.
T_TOT = tic;


% --- Un giro per comunita' -----------------------------------------------
%  clearvars qui non e' prudenza generica. Le CER hanno numero di membri
%  diverso, quindi quasi ogni vettore di questo file cambia lunghezza da un
%  giro all'altro: una variabile sopravvissuta alla CER precedente non darebbe
%  errore, darebbe un risultato sbagliato in silenzio. Sopravvivono solo le
%  variabili del ciclo, elencate qui - T_TOT compreso, altrimenti il cronometro
%  verrebbe azzerato dal primo giro.
%
%  Nessun try/catch: se una scheda e' rotta l'esecuzione si ferma li', con
%  l'errore in chiaro, invece di nasconderlo in un riepilogo di fine batch.
for iCER = PRIMO:N_CER

    clearvars -except CARTELLA_CER SCHEDE INFO_SCHEDE N_CER iCER PRIMO RESULTS FIG CSV T_TOT FILE_CHECKPOINT

    % Cronometro di QUESTA comunita'. Sta dopo il clearvars, quindi nasce e
    % muore dentro il giro: quello che serve dopo finisce in RESULTS (§6).
    T_CER = tic;

    SCHEDA = SCHEDE(iCER);

    fprintf('\n\n########################################################################\n');
    fprintf('#  CER %d/%d  -  %s\n', iCER, N_CER, SCHEDA);
    fprintf('########################################################################\n');

    %% ========================================================================
    %  0a) CONFIGURAZIONE DELLA CER
    %
    %  Tutti i dati della comunita' stanno in una sola scheda: membri, categorie,
    %  tariffe, potenze impegnate, impianti, redditi, costi di investimento. Qui
    %  resta solo il flusso di calcolo. QUALE scheda non si decide piu' qui: e'
    %  quella del giro di ciclo, gia' pronta in SCHEDA.
    %
    %  I campi lasciati a '?' nella scheda NON vengono passati ai metodi: ognuno
    %  applica il proprio default e lo dichiara come ipotesi attiva nel registro
    %  stampato a fine esecuzione. Riempire un '?' spegne una riga di quel
    %  registro, ed e' cosi' che si misura quanto e' pronta l'analisi.
    %  ========================================================================

    % La scheda di questo giro, scelta dal ciclo della §0. Il nome dice chi abita
    % la CER: CER_<consumatori>_<prosumer>_<produttori puri>. Prezzi, costi e
    % soglie di poverta' non stanno li' dentro: sono gli stessi per tutte le CER e
    % la scheda se li tira dietro da scenario_economico.txt. CER_input.txt e' la
    % guida commentata alla compilazione, e non viene letta da qui.
    CFG = load_cer_input(SCHEDA);

    % --- Costanti temporali --------------------------------------------------
    ANNO    = CFG.cer.anno;
    N_HOURS = CFG.cer.n_ore;
    N_DAYS  = N_HOURS / 24;

    % Griglia oraria canonica dell'anno (asse di riferimento per tutti i dati)
    tGrid = (datetime(ANNO,1,1,0,0,0) : hours(1) : datetime(ANNO,12,31,23,0,0)).';
    assert(numel(tGrid) == N_HOURS, ...
           '%s: n_ore = %d incoerente con l''anno %d, che ha %d ore.', ...
           SCHEDA, N_HOURS, ANNO, numel(tGrid));

    % --- Parametri economici -------------------------------------------------
    P_SELL = CFG.mercato.prezzo_vendita_EUR_kWh;   % energia venduta in rete [€/kWh]

    % Incentivo CER su energia condivisa: tariffa incentivante premio (TIP)
    % oraria (eq. 3.1), calcolata in §1c da compute_cer_incentive.m sul prezzo
    % zonale orario. Parametri della formula:
    ZONA_CER    = CFG.cer.zona_mercato;   % per FC_zonale - deve essere coerente
                                          % con [FILE].prezzi_zonali

    % Potenza che seleziona lo scaglione TP_base/CAP della tariffa. Lo scaglione
    % e' dell'IMPIANTO - "in base al valore della potenza impianto/sezione della
    % medesima UP", Regole Operative GSE 16/07/2025 par. 2.2.2.1.2 - non della
    % comunita': sommare le potenze faceva scivolare in 70/110 anche CER da 76 kW
    % di impianto massimo, solo perche' il TOTALE superava i 200 kW. Il conto, e
    % la guardia che verifica che tutti gli impianti condividano lo scaglione,
    % stanno in cer_tip_bracket_power.m.
    if CFG.noto.mercato.tip_potenza_rif_kW
        potenzaImposta = CFG.mercato.tip_potenza_rif_kW;
    else
        potenzaImposta = NaN;
    end
    [P_PV_NOM_KW, infoTIP] = cer_tip_bracket_power(CFG.impianti, potenzaImposta);

    % Il fattore di riduzione F si DERIVA dal contributo in conto capitale
    % (§1c, cer_reduction_factor.m). Qui si legge solo l'eventuale valore
    % imposto a mano nella scheda, che ha la precedenza sulla derivazione:
    % serve per riprodurre un conguaglio GSE gia' emesso senza dover ricostruire
    % l'intensita' del contributo che l'ha generato. NaN = non imposto.
    if CFG.noto.mercato.tip_fattore_riduzione
        F_IMPOSTO = CFG.mercato.tip_fattore_riduzione;
    else
        F_IMPOSTO = NaN;
    end

    % --- Modalita tariffarie PUN ---------------------------------------------
    % L'elenco delle modalita' esistenti. Quale sia la tariffa DI CIASCUN UTENTE
    % e' un dato della scheda ([MEMBRI].tariffa), usato in §3a.
    Modalita = ["MONORARIA", "BIORARIA", "ORARIO_VARIABILE"];

    % --- Flag di visualizzazione ---------------------------------------------
    % Stanno nella struct FIG della §0b, che sopravvive al clearvars: servono
    % anche alla §7, dopo il ciclo, e valgono per tutte le comunita'.

    % Nomi dei mesi (per tabelle e grafici)
    meseNomi = ["Gennaio";"Febbraio";"Marzo";"Aprile";"Maggio";"Giugno"; ...
                "Luglio";"Agosto";"Settembre";"Ottobre";"Novembre";"Dicembre"];

    % --- Impianti fotovoltaici -----------------------------------------------
    % Ogni impianto e' "dietro al contatore" di UN giocatore: la sua produzione
    % copre prima l'autoconsumo del proprietario, e solo l'eccedenza va alla CER
    % (dettagli in load_cer_data.m). La struct arriva dalla sezione [IMPIANTI]
    % della scheda, una riga per impianto: aggiungerne uno non richiede alcuna
    % modifica al codice.
    %
    % Il campo .kWp appartiene all'IMPIANTO, non all'utente. Cosi' e' impossibile
    % dichiarare potenza di generazione a chi non ha impianti, e la cosa regge da
    % sola quando gli impianti diventano molti.
    pvPlants = CFG.impiantiStruct;


    %% ========================================================================
    %  1) CARICAMENTO DATI
    %  ========================================================================

    loadFile = fullfile(CFG.radice, CFG.file.profili_carico);
    D = load_cer_data(loadFile, pvPlants, tGrid);

    userNames         = D.userNames;
    nUsers            = D.nUsers;
    loadUsers         = D.loadUsers;
    loadTotal         = D.loadTotal;
    genPV_raw         = D.genPV_raw;
    genPVSurplus      = D.genPVSurplus;
    genForShare       = D.genForShare;
    loadForShare      = D.loadForShare;
    loadTotalForShare = D.loadTotalForShare;

    % --- Soglia oltre la quale i metodi a enumerazione 2^n vengono saltati ---
    % Shapley, Nucleolo, Nash Bargaining (via cer_coalition_values) e l'eccesso
    % di coalizione (che enumera per conto suo) costano tutti 2^n valutazioni.
    % Il test di scala in outputs/report/scaling_metodi_ripartizione.md misura
    % 9 min per lo Shapley, 18 per il Nucleolo e oltre 25 per il Nash a n = 21:
    % oltre questa soglia non e' lentezza, e' impraticabilita'. Gli altri tredici
    % metodi scalano (il Variance Least Core per row-generation, gli altri in
    % O(H*n)) e proseguono normalmente. Vedi README §14.1.
    skipGameTheory = nUsers > 18;
    % Dal 30/10/2026, da 19 a 25 membri v(S) si enumera lo stesso, una volta e senza
    % matrice di incidenza (cer_coalition_values_blocchi): serve al Variance Least
    % Core, che la enumerava gia' per conto suo, e all'eccesso di coalizione
    % (coalition_excess_enum), cioe' alla domanda "questa ripartizione regge?".
    % Shapley e Nucleolo restano fuori: lo Shapley costerebbe pochi secondi con
    % v(S) pronta, ma a queste taglie la scelta e' l'Adaptive Sampling (README
    % §7.11.6); il Nucleolo partirebbe da un LP con 2^n vincoli. Il tetto di 25 e'
    % quello dell'enumerazione del VLC (opts.denseMaxPlayers): 2^25 double, 268 MB.
    stabilitaEnum = skipGameTheory && nUsers <= 25;
    if stabilitaEnum
        fprintf(['\n  [BYPASS] %d utenti (> 18): Shapley e Nucleolo richiederebbero\n' ...
                 '  2^%d valutazioni e vengono SALTATI. L''eccesso di coalizione si\n' ...
                 '  calcola sulla v(S) enumerata una volta (fino a 25 membri). Si prosegue\n' ...
                 '  con gli 11 metodi scalabili (README §14.1).\n'], nUsers, nUsers);
    elseif skipGameTheory
        fprintf(['\n  [BYPASS] %d utenti (> 18): Shapley, Nucleolo\n' ...
                 '  ed Eccesso di coalizione richiederebbero 2^%d valutazioni e vengono\n' ...
                 '  SALTATI. Si prosegue con gli 11 metodi scalabili (README §14.1).\n'], ...
                nUsers, nUsers);
    end

    % --- Membri della scheda, riordinati sull'ordine delle colonne del CSV ---
    % L'identita' dei giocatori nasce dal CSV (una colonna = un utente); la
    % scheda e' scritta a mano e puo' elencarli in altro ordine. Da qui in poi
    % M.<campo> e' sempre [nUsers x 1] e allineato a userNames.
    M = align_members_to_users(CFG, userNames);

    % --- Livello PA: quanti membri sono pubbliche amministrazioni -------------
    % E' il terzo asse della griglia (taglia, penetrazione, composizione). Si
    % legge dai DATI della scheda e si confronta con la cartella da cui viene:
    % una variante finita nella cartella sbagliata si ferma qui, prima di
    % produrre numeri attribuiti al livello sbagliato.
    % Con l'asse imprese (MAIN2_IND) il livello e' il codice 10*imprese + PA
    % (etichetta_livello): le imprese sono i membri terziario, commerciale e
    % industriale, cioe' i non domestici privati. Senza imprese il codice e' il
    % numero di PA di sempre.
    isPA = (string(M.categoria) == "PA");
    nPA  = sum(isPA);
    isND = ismember(string(M.categoria), ["terziario", "commerciale", "industriale"]);
    nND  = sum(isND);
    livello = 10 * nND + nPA;
    assert(nPA <= 9 && livello == INFO_SCHEDE.LivelloCartella(iCER), ...
           '%s: ha %d imprese e %d PA (livello %s) ma sta nella cartella del livello %s.', ...
           SCHEDA, nND, nPA, etichetta_livello(livello), ...
           etichetta_livello(INFO_SCHEDE.LivelloCartella(iCER)));


    %% ========================================================================
    %  1c) PREZZO ZONALE E TARIFFA INCENTIVANTE CER (TIP_h)
    %
    %  Il prezzo zonale orario (mercato del giorno prima, MGP) alimenta la
    %  formula 3.1 della tariffa incentivante premio: al posto di un incentivo
    %  CER costante si ottiene un vettore orario P_CER_h, coerente con la griglia
    %  oraria canonica tGrid. Vedi compute_cer_incentive.m per i dettagli.
    %
    %  FATTORE F: UNA TARIFFA SOLA NON BASTA PIU'
    %    Con un contributo in conto capitale la tariffa e' decurtata di (1-F),
    %    ma NON sull'energia afferente ai punti di prelievo esenti - persone
    %    fisiche ed enti (cer_reduction_factor.m). La tariffa smette quindi di
    %    essere una grandezza sola e diventa due:
    %
    %      P_CER_lordo  tariffa piena, quella che spetta ai membri ESENTI
    %      P_CER_h      tariffa EFFICACE di comunita', cioe' la lorda pesata
    %                   ora per ora sulla quota esente del carico residuo
    %
    %    P_CER_h e' quella che vale per il RICAVO (§3) e per i metodi che si
    %    limitano a spartire v(N). I metodi che valutano anche le SOTTO-
    %    coalizioni ricevono invece la lorda piu' la maschera di esenzione,
    %    perche' ogni coalizione ha la propria quota esente: vedi
    %    cer_shared_value.m. Le due strade danno lo stesso v(N) per
    %    costruzione, ed e' verificato da un assert in §3b.
    %  ========================================================================

    zonalPriceFile = fullfile(CFG.radice, CFG.file.prezzi_zonali);
    Pz_h           = load_zonal_price(zonalPriceFile, tGrid);
    P_CER_lordo    = compute_cer_incentive(Pz_h, P_PV_NOM_KW, ZONA_CER, 0);

    % --- Fattore F e membri esenti ------------------------------------------
    [F_RIDUZIONE, esenteF, infoF] = cer_reduction_factor( ...
        CFG.investimento.contributo_conto_capitale_pct, M.categoria);

    if ~isnan(F_IMPOSTO)
        F_RIDUZIONE = F_IMPOSTO;   % la scheda impone F: vince sulla derivazione
    end

    % Quota esente del carico residuo di COMUNITA', ora per ora. Nelle ore a
    % carico nullo non c'e' energia condivisa da attribuire e la quota resta 0:
    % moltiplica comunque uno zero.
    wEsN     = zeros(N_HOURS, 1);
    okLoad   = loadTotalForShare > 0;
    wEsN(okLoad) = sum(loadForShare(okLoad, esenteF), 2) ./ loadTotalForShare(okLoad);

    P_CER_h = P_CER_lordo .* (1 - F_RIDUZIONE * (1 - wEsN));

    % Le sole opzioni di gioco: chi le riceve valuta v(S) con la quota esente
    % della coalizione, chi non le riceve lavora gia' sulla tariffa efficace.
    optF = struct('esente', esenteF, 'F', F_RIDUZIONE);

    fprintf('\n=== Tariffa incentivante CER (TIP_h) ===\n');
    fprintf('  Prezzo zonale medio: %7.2f EUR/MWh\n', mean(Pz_h));
    fprintf('  TIP lorda media:     %7.2f EUR/MWh  (%.4f EUR/kWh)\n', ...
            mean(P_CER_lordo)*1000, mean(P_CER_lordo));

    % Le potenze che scelgono lo scaglione, una riga per impianto: e' la stessa
    % informazione che il GSE mette a disposizione del Referente - "il valore
    % della tariffa premio applicata a ogni impianto incentivato", par. 2.2.2.
    % La riga del totale c'e' apposta per renderlo visibile: e' il numero che
    % decideva prima, e su CER_0_7_0 e CER_1_6_0 decideva male.
    if infoTIP.fonte == "imposta"
        fprintf('  Scaglione:           potenza imposta in scheda, %.1f kW\n', ...
                P_PV_NOM_KW);
    else
        if infoTIP.aggregato
            unitaDetta = "impianto (righe aggregate per POD)";
        else
            unitaDetta = "impianto";
        end
        fprintf('  Scaglione per %s, potenza di riferimento %.1f kW:\n', ...
                unitaDetta, P_PV_NOM_KW);
        for k = 1:numel(infoTIP.unita)
            fprintf('    %-14s %7.1f kW   scaglione %d\n', ...
                    infoTIP.unita(k), infoTIP.potenze(k), infoTIP.scaglione(k));
        end
        if numel(infoTIP.unita) > 1
            fprintf('    %-14s %7.1f kW   (somma: NON sceglie lo scaglione)\n', ...
                    "TOTALE", sum(infoTIP.potenze));
        end
    end

    if F_RIDUZIONE > 0
        fprintf('  Fattore F:           %7.3f', F_RIDUZIONE);
        if ~isnan(F_IMPOSTO)
            fprintf('   (imposto in scheda)\n');
        else
            fprintf('   (conto capitale al %.1f%% dell''investimento)\n', infoF.pct);
        end
        fprintf('  Membri esenti da F:  %d su %d  (%s)\n', ...
                sum(esenteF), nUsers, strjoin(userNames(esenteF), ', '));
        fprintf('  Quota esente del carico residuo: %.1f%% (media pesata sul condiviso)\n', ...
                100 * sum(min(genPVSurplus, loadTotalForShare) .* wEsN) ...
                    / max(eps, sum(min(genPVSurplus, loadTotalForShare))));
        fprintf('  TIP efficace media:  %7.2f EUR/MWh  (%+.1f%% sulla lorda)\n', ...
                mean(P_CER_h)*1000, 100*(mean(P_CER_h)/mean(P_CER_lordo) - 1));
    else
        fprintf('  Fattore F:           %7.3f   (nessun contributo in conto capitale)\n', ...
                F_RIDUZIONE);
    end
    fprintf('  TIP_h min / max:     %7.2f / %7.2f EUR/MWh\n', ...
            min(P_CER_h)*1000, max(P_CER_h)*1000);


    %% ========================================================================
    %  2) ELABORAZIONE ENERGETICA (CER)
    %
    %  Per ogni ora:
    %    energia immessa       = eccedenza PV dopo l'autoconsumo dei proprietari
    %    energia condivisa     = min(immessa, richiesta residua)
    %    energia non condivisa = max(0, immessa - richiesta residua)
    %
    %  Condivisa e non condivisa sono le due PARTI dell'energia immessa, non due
    %  destinazioni alternative: la condivisione e' virtuale (Regole Operative
    %  GSE 16/07/2025, Appendice A, p. 155: l'energia condivisa e' "il minimo tra
    %  l'energia elettrica immessa ai fini della condivisione e l'energia
    %  elettrica prelevata"). Il produttore vende TUTTA l'immessa (§3). La
    %  variabile sold conserva il nome storico ma e' la sola parte NON condivisa:
    %  serve al bilancio energetico e agli indicatori di Dynge, non al ricavo.
    %  ========================================================================

    shared = min(genPVSurplus, loadTotalForShare);      % energia condivisa CER      [kWh/h]
    sold   = max(0, genPVSurplus - loadTotalForShare);  % immessa NON condivisa      [kWh/h]

    % Identita' del bilancio: le due parti ricompongono l'immessa, ora per ora.
    assert(max(abs(shared + sold - genPVSurplus)) < 1e-9 * max(1, max(genPVSurplus)), ...
           'Bilancio: condivisa + non condivisa diversa dall''energia immessa');

    % Riorganizzazione in matrici 24 x 365 (riga = ora 0..23, colonna = giorno)
    % Nota: demand_24x365/gen_24x365 usano i valori "grezzi" (intera comunita' e
    % intera produzione) solo per la visualizzazione d'insieme in §5; shared/sold
    % riflettono invece il modello con autoconsumo del proprietario (§1).
    shared_24x365 = reshape(shared,    24, N_DAYS);
    sold_24x365   = reshape(sold,      24, N_DAYS);
    demand_24x365 = reshape(loadTotal, 24, N_DAYS);
    gen_24x365    = reshape(genPV_raw, 24, N_DAYS);

    % Aggregati mensili (kWh)
    monthOfHour    = month(tGrid);
    shared_monthly = accumarray(monthOfHour, shared, [12 1]);
    sold_monthly   = accumarray(monthOfHour, sold,   [12 1]);

    % Totali annuali (kWh)
    shared_annual = sum(shared_monthly);
    sold_annual   = sum(sold_monthly);

    fprintf('\n=== Bilancio CER annuale ===\n');
    fprintf('  Energia condivisa: %9.1f kWh\n', shared_annual);
    fprintf('  Energia non condivisa: %9.1f kWh\n', sold_annual);
    fprintf('  Energia immessa:   %9.1f kWh  (venduta per intero, sez. 3)\n', ...
            shared_annual + sold_annual);


    %% ========================================================================
    %  3) ANALISI ECONOMICA
    %  ========================================================================

    % Incentivo orario (TIP_h): il ricavo condiviso si somma ora per ora prima
    % di aggregare per mese, non piu' come prodotto di uno scalare costante.
    rev_shared_monthly = accumarray(monthOfHour, shared .* P_CER_h, [12 1]);  % [€]
    % --- Vendita: su TUTTA l'energia immessa ---------------------------------
    % Fino al 13/10/2026 la vendita si calcolava sulla sola parte NON condivisa,
    % come se il kWh condiviso fosse ceduto al vicino invece che venduto. Nella
    % CER italiana non e' cosi': la messa a disposizione dell'impianto "rileva
    % esclusivamente ai fini della erogazione dei benefici economici connessi
    % alla condivisione dell'energia e, come previsto dal TIAD, non rileva ai
    % fini della valorizzazione economica dell'energia immessa in rete che
    % rimane liberamente definibile dal produttore" (Regole Operative GSE
    % 16/07/2025, par. 1.2.2, p. 17). Il produttore vende quindi tutta
    % l'immessa, e sulla parte condivisa la CER riceve in PIU' la TIP.
    %
    % Il lato dei consumi era gia' coerente con questa lettura: costUser (§3a)
    % e' calcolato sul carico pieno, senza sconti per l'energia condivisa.
    %
    % Esempio, CER_4_1_0: 1819 kWh condivisi e 1811 non condivisi. Prima la
    % vendita valeva 1811 x 0,11 = 199 EUR, ora (1819 + 1811) x 0,11 = 399 EUR.
    % v(S) e le quote dei metodi non cambiano: ripartiscono la sola TIP.
    injected_monthly   = accumarray(monthOfHour, genPVSurplus, [12 1]);       % energia immessa [kWh]
    rev_sold_monthly   = injected_monthly * P_SELL;                           % ricavo da vendita dell'immessa [€]
    rev_tot_monthly    = rev_shared_monthly + rev_sold_monthly;
    rev_tot_annual     = sum(rev_tot_monthly);
    rev_sold_annual    = sum(rev_sold_monthly);

    % ricavo da vendita sul mercato: NON passa per il gioco cooperativo, va ai
    % proprietari degli impianti (vedi §3b-§3f e plot_benefit_network.m)

    % --- Vendita attribuita a ciascun prosumer --------------------------------
    % Ognuno vende la PROPRIA immissione: l'eccedenza dietro il suo contatore,
    % ora per ora. Con un solo impianto e' tutto del suo proprietario, come prima.
    revSoldPerPlayer   = sum(genForShare, 1).' * P_SELL;  % [nUsers x 1]  [EUR/anno]

    assert(abs(sum(revSoldPerPlayer) - rev_sold_annual) < 1e-6 * max(1, rev_sold_annual), ...
           'Vendita: la ripartizione per utente non somma al totale annuo');

    % --- Tabella riepilogativa (12 mesi + riga totale annuo) -----------------
    % E_venduta_kWh e' la parte NON condivisa (nome storico); Ric_venduta_E e'
    % la vendita dell'intera immessa, quindi non e' E_venduta_kWh x P_SELL.
    Mese            = [meseNomi;                "TOTALE ANNO"];
    E_condivisa_kWh = [shared_monthly;          shared_annual];
    E_venduta_kWh   = [sold_monthly;            sold_annual];
    E_immessa_kWh   = [injected_monthly;        sum(injected_monthly)];
    Ric_condivisa_E = [rev_shared_monthly;      sum(rev_shared_monthly)];
    Ric_venduta_E   = [rev_sold_monthly;        sum(rev_sold_monthly)];
    Ric_totale_E    = [rev_tot_monthly;         rev_tot_annual];

    Treport = table(Mese, E_condivisa_kWh, E_venduta_kWh, E_immessa_kWh, ...
                    Ric_condivisa_E, Ric_venduta_E, Ric_totale_E);

    fprintf('\n=== Riepilogo economico mensile/annuale ===\n');
    disp(Treport);
    fprintf('  Ricavo totale annuo: €%.2f\n', rev_tot_annual);


    %% ========================================================================
    %  3a) COSTO ENERGIA DA RETE SENZA CER (baseline)
    %
    %  Costo annuo di approvvigionamento di ciascun utente nelle tre modalita'
    %  tariffarie PUN, cioe' quanto spenderebbe NON partecipando alla CER.
    %
    %  Il calcolo sta qui e non piu' in §4 perche' e' la baseline y_noLEM
    %  dell'eq. 19 di Dynge & Cali, che serve agli indicatori di equita' della
    %  §3t. La §4 continua a presentarne la tabella: si e' spostato il conto,
    %  non il risultato.
    %
    %  DUE GRANDEZZE DIVERSE, e serve tenerle distinte:
    %    costMat  [nUsers x 3]  quanto spenderebbe ciascuno in OGNUNA delle tre
    %                           modalita' - la tabella comparativa della §4
    %    costUser [nUsers x 1]  quanto spende DAVVERO, con la tariffa che ha in
    %                           bolletta ([MEMBRI].tariffa) - la baseline della §3t
    %  ========================================================================

    % Profilo prezzi orario per ciascuna modalita'
    priceByMod = cell(1, numel(Modalita));
    for m = 1:numel(Modalita)
        TTprice       = profilo_prezzi_pun_2025(Modalita(m));
        priceByMod{m} = TTprice.Prezzo;          % [N_HOURS x 1]
    end

    % Costo annuo = somma( prezzo_orario .* consumo_orario )
    costMat = zeros(nUsers, numel(Modalita));
    for u = 1:nUsers
        for m = 1:numel(Modalita)
            costMat(u, m) = sum(priceByMod{m} .* loadUsers(:, u));
        end
    end

    % --- Costo con la tariffa EFFETTIVA di ciascun utente --------------------
    % costMat risponde a "quanto spenderebbe ciascuno in ognuna delle tre
    % modalita'": e' la tabella comparativa della §4, e resta. costUser risponde
    % a "quanto spende davvero", incrociando il profilo di carico con la tariffa
    % che quell'utente ha in bolletta ([MEMBRI].tariffa nella scheda).
    %
    % E' la baseline y_noLEM dell'eq. 19 usata dagli indicatori della §3t. Prima
    % si assumeva la MONORARIA per tutti; ora la differenza fra i membri riflette
    % anche il contratto, non la sola collocazione oraria dei consumi.
    % iModUser si conserva perche' serve di nuovo in §3v: il risparmio da
    % autoconsumo va valutato allo stesso prezzo orario con cui qui si valuta la
    % spesa, altrimenti le due grandezze non sono confrontabili.
    costUser = zeros(nUsers, 1);
    iModUser = zeros(nUsers, 1);
    for u = 1:nUsers
        iModUser(u) = find(Modalita == M.tariffa(u), 1);
        costUser(u) = costMat(u, iModUser(u));
    end


    %% ========================================================================
    %  3b) DISTRIBUZIONE DEI BENEFICI - SHAPLEY VALUE
    %
    %  Primo modello di ripartizione dei ricavi della CER. L'incentivo
    %  sull'energia condivisa viene diviso tra i giocatori (impianto PV +
    %  consumatori) secondo lo Shapley value del gioco cooperativo
    %  (Moncecchi et al., Appl. Sci. 2020). Con pochi consumatori lo Shapley
    %  e' calcolato in forma esatta su ogni singolo utente, senza
    %  l'approssimazione per gruppi del paper.
    %
    %    Giocatori : PV (produttore) + consumatori
    %    Valore    : v(S) = sum_t min(genPV, load_S) * P_CER_h(t) (0 senza PV)
    %
    %  NOTA: qui "genPV" e "load_S" sono al netto dell'autoconsumo del
    %  proprietario dell'impianto (genPVSurplus, loadForShare calcolati in
    %  §1): l'energia gia' autoconsumata dietro al contatore del proprietario
    %  non e' energia condivisibile con la CER e va esclusa dal gioco.
    %  ========================================================================

    % --- MAIN2, Fase 7a: v(S) una volta sola ---------------------------------
    % Shapley, Nucleolo ed eccesso di coalizione (§3t) enumerano le stesse 2^n
    % coalizioni con gli stessi argomenti. Si calcola qui una volta e si passa
    % ai tre: shapley_cer_cached e nucleolus_cer_cached sono copie identiche
    % degli originali che accettano opts.v, coalition_excess lo accetta gia'.
    % Risultati identici bit per bit: test_regressione_cache_v.m.
    % Dal 30/10/2026 v(S) si enumera a blocchi vettorizzati, con l'algoritmo che il
    % VLC usa da 19 a 25 membri (cer_coalition_values_blocchi.m): a 18 membri da
    % 50-70 s a circa 1 s. Cambia solo l'ordine delle somme: risultati entro 1e-13,
    % tabelle identiche al byte (test_cer_coalition_values_blocchi.m,
    % outputs/repliche/controlli_fase1/).
    if ~skipGameTheory
        T_metodo = tic;
        [vCache, playersCache, AincCache] = cer_coalition_values_blocchi( ...
            genForShare, loadForShare, userNames, P_CER_lordo, optF.esente, optF.F);
        fprintf('  [cronometro] v(S) per 2^%d coalizioni (una volta sola): %s\n', ...
                nUsers, format_duration(toc(T_metodo)));
        optGT         = optF;
        optGT.v       = vCache;
        optGT.players = playersCache;
        optGT.A_inc   = AincCache;
    elseif stabilitaEnum
        % Da 19 a 25 membri (§1): la stessa v(S) senza A_inc ([2^n x n], 6,7 GB a
        % 25 membri), per il VLC (§3e) e per l'eccesso di coalizione (§3t). Prima la
        % enumerava il VLC da se' con lo stesso algoritmo: allocazione identica bit
        % per bit (test_coalition_excess_enum.m).
        T_metodo = tic;
        vCache = cer_coalition_values_blocchi(genForShare, loadForShare, userNames, ...
                                              P_CER_lordo, optF.esente, optF.F);
        fprintf('  [cronometro] v(S) per 2^%d coalizioni (una volta sola): %s\n', ...
                nUsers, format_duration(toc(T_metodo)));
    end

    if skipGameTheory
        fprintf('  [BYPASS] Shapley esatto non calcolato (2^%d coalizioni).\n', nUsers);
    else
        T_metodo = tic;
        Sh = shapley_cer_cached(genForShare, loadForShare, userNames, P_CER_lordo, optGT);
        fprintf('  [cronometro] Shapley esatto: %s\n', format_duration(toc(T_metodo)));

        % Le due strade per arrivare a v(N) devono coincidere per COSTRUZIONE:
        % tariffa lorda con esenzione applicata coalizione per coalizione (quella
        % che percorrono Shapley, Nucleolo, Nash, VLC e le tre approssimazioni) e
        % tariffa efficace di comunita' (quella che ricevono gli altri metodi e il
        % ricavo della §3). Se divergono, il fattore F si sta applicando due volte
        % da una parte o sparendo dall'altra - ed e' un errore che senza questo
        % assert si vedrebbe solo come uno scarto inspiegabile fra i metodi.
        vGrandEff = sum(min(sum(genForShare, 2), sum(loadForShare, 2)) .* P_CER_h);
        assert(abs(Sh.vGrand - vGrandEff) <= 1e-6 * max(1, abs(vGrandEff)), ...
               ['v(N) incoerente fra le due strade del fattore F: EUR %.6f con la ' ...
                'tariffa lorda piu'' esenzione per coalizione, EUR %.6f con la ' ...
                'tariffa efficace di comunita''.'], Sh.vGrand, vGrandEff);
        report_allocation(Sh, "Shapley");

        % Coerenza con l'analisi economica: il valore distribuito coincide con il
        % ricavo annuo da energia condivisa calcolato nella sezione 3.
        assert(abs(Sh.vGrand - sum(rev_shared_monthly)) < 1e-6, ...
               'Shapley: valore distribuito incoerente con il ricavo da condivisa');

        % --- Grafico distribuzione ------------------------------------------
        % Ogni colonna e' un utente e si divide in due colori: la quota CER
        % (Shapley) e il ricavo dalla vendita diretta dell'eccedenza sul mercato,
        % che non passa dal gioco cooperativo e spetta ai soli prosumer.
        %
        % Sta sotto FIG.dettaglio con i grafici a rete, ed e' la stessa ragione:
        % e' il dettaglio di UN metodo, e quello che dice per lo Shapley il
        % confronto della §3s lo dice per tutti e sedici insieme.
        if FIG.dettaglio
            figure('Name', 'Distribuzione Shapley', 'Color', 'w');
            hBar = bar([Sh.phi, revSoldPerPlayer], 'stacked');
            hBar(1).FaceColor = method_color("Shapley");
            hBar(2).FaceColor = [0.90 0.45 0.15];   % vendita energia eccedente (mercato)
            grid on; box on;
            xticks(1:numel(Sh.players));
            xticklabels(strrep(Sh.players, '_', '\_')); xtickangle(45);
            ylabel('Ricavo [€/anno]');
            legend(hBar, {'Quota CER (Shapley)', 'Vendita energia eccedente'}, 'Location', 'northeast');
            title(sprintf('Ripartizione incentivo CER condivisa  |  Totale CER = €%.0f', Sh.vGrand));
        end

        % --- Grafico a rete: cabina primaria + benefici + verso del flusso ---
        if FIG.dettaglio, plot_benefit_network(Sh.players, Sh.phi, "Shapley", revSoldPerPlayer); end
    end


    %% ========================================================================
    %  3c) DISTRIBUZIONE DEI BENEFICI - NUCLEOLO
    %
    %  Secondo modello di ripartizione, sulla STESSA funzione caratteristica
    %  v(S) usata dallo Shapley (quindi direttamente confrontabile). Il Nucleolo
    %  (Fioriti et al., Appl. Energy 2021, eq. 7) distribuisce il valore
    %  massimizzando in modo lessicografico il surplus della coalizione piu'
    %  scontenta, risolvendo una sequenza di problemi lineari. A differenza
    %  dello Shapley, se il Core e' non-vuoto il Nucleolo vi appartiene ed e'
    %  quindi STABILE (nessuna sotto-coalizione conviene).
    %  ========================================================================

    if skipGameTheory
        fprintf('  [BYPASS] Nucleolo non calcolato (2^%d coalizioni).\n', nUsers);
    else
        T_metodo = tic;
        Nu = nucleolus_cer_cached(genForShare, loadForShare, userNames, P_CER_lordo, optGT);
        fprintf('  [cronometro] Nucleolo: %s\n', format_duration(toc(T_metodo)));

        coreMsg = "fuori dal Core";
        if Nu.inCore, coreMsg = "nel Core (stabile)"; end
        report_allocation(Nu, "Nucleolo", ...
            sprintf('  %-25s: EUR %9.2f  ->  %s', 'Surplus min (theta)', Nu.thetaMin, coreMsg));

        % --- Grafico a rete: cabina primaria + benefici + verso del flusso ---
        if FIG.dettaglio, plot_benefit_network(Nu.players, Nu.phi, "Nucleolo", revSoldPerPlayer); end
    end


    %  3d) NASH BARGAINING - RIMOSSO IN MAIN2 (Fase 2)
    %  Con d_i = v({i}) = 0, sempre vero in questo gioco, la sua formula chiusa
    %  e' alpha_i/sum(alpha)*v(N) con alpha_i = v(N) - v(N\{i}): coincide con la
    %  Marginal Contribution normalizzata (§3n), che resta.


    %% ========================================================================
    %  3e) DISTRIBUZIONE DEI BENEFICI - VARIANCE LEAST CORE
    %
    %  Quarto modello di ripartizione, sulla STESSA funzione caratteristica v(S)
    %  degli altri tre. Il Variance Least Core (Ferrucci, Fioriti, Poli, IEEE PES
    %  ISGT Europe 2025) sceglie, fra tutte le allocazioni del Least Core (quelle
    %  che massimizzano il surplus della coalizione piu' scontenta, quindi
    %  STABILI), l'unica a distanza quadratica minima dalla ripartizione
    %  uniforme: e' quindi al tempo stesso stabile ed UNIVOCA, a differenza del
    %  Least Core che e' un insieme.
    %
    %  A differenza degli altri metodi NON enumera le 2^n coalizioni: usa la
    %  ROW-GENERATION (Master + Separation MILP, eq. 15-17 del paper), che genera
    %  solo le poche coalizioni realmente vincolanti. E' questa la scelta che
    %  rende il metodo applicabile a comunita' con decine o centinaia di membri.
    %  Fino a 25 membri, pero', la separazione e' un argmin sull'enumerazione
    %  di v(S), molto piu' veloce del MILP ripetuto a ogni iterazione: si passa
    %  la v(S) gia' calcolata in §3b (fino a 18 per Shapley e Nucleolo, da 19 a
    %  25 per l'eccesso di coalizione; fino al 30/10/2026 da 19 a 25 la enumerava
    %  variance_least_core_cer stessa). Vedi variance_least_core_cer.m.
    %  ========================================================================

    T_metodo = tic;
    optVLC = optF;
    % Nelle repliche a 25 membri la fase theta_LC ha superato le 1000
    % iterazioni del default (README 7.11.6): 5000 lasciano margine, e chi
    % converge prima fa le stesse identiche iterazioni (dal 31/10/2026).
    optVLC.maxIter = 5000;
    if ~skipGameTheory || stabilitaEnum
        optVLC.v = vCache;
    end
    VLC = variance_least_core_cer(genForShare, loadForShare, userNames, ...
                                  P_CER_lordo, optVLC);
    fprintf('  [cronometro] Variance Least Core: %s\n', format_duration(toc(T_metodo)));

    coreMsgVLC = "fuori dal Core";
    if VLC.inCore, coreMsgVLC = "nel Core (stabile)"; end
    report_allocation(VLC, "Variance Least Core", [ ...
        string(sprintf('  %-25s: EUR %9.2f  ->  %s', ...
                       'Surplus min (theta_LC)', VLC.thetaLC, coreMsgVLC)), ...
        string(sprintf('  %-25s: %d iterazioni (LC) + %d (VLC), %d coalizioni generate su %d', ...
                       'Row-generation', VLC.iterLC, VLC.iterVLC, ...
                       size(VLC.coalitions, 1), 2^numel(VLC.players) - 2))]);

    % Controllo incrociato: il primo LP del Nucleolo E' l'LP del Least Core,
    % quindi i due surplus minimi devono coincidere. E' la verifica piu' forte
    % che la row-generation non abbia trascurato coalizioni vincolanti.
    %
    % ATTENZIONE, I DUE NON OTTIMIZZANO SULLO STESSO INSIEME, ED E' VOLUTO. Il
    % VLC impone x >= 0 (lb = [zeros(n,1); -Inf], eq. 9), il Nucleolo lascia le
    % x libere: e' il nucleolo sulle PRE-imputazioni, che e' la definizione
    % standard. I due surplus coincidono finche' il vincolo di non negativita'
    % non morde, ed e' il caso su tutte le schede di oggi. Se questo assert
    % cadesse su una scheda nuova, il primo sospetto NON e' un bug in uno dei
    % due risolutori: e' che quel vincolo abbia iniziato a mordere. Si verifica
    % guardando se min(Nu.phi) < 0.
    %
    % Sopra la soglia di §1 il Nucleolo non e' stato calcolato: il VLC gira lo
    % stesso (la row-generation e' nata per queste taglie), resta senza il suo
    % controllo incrociato.
    if skipGameTheory
        fprintf(['  [BYPASS] Controllo incrociato theta_LC vs Nucleolo saltato:\n' ...
                 '  richiede il Nucleolo, non calcolato a %d utenti.\n'], nUsers);
    else
        assert(abs(VLC.thetaLC - Nu.thetaMin) < 1e-6 * max(1, abs(VLC.vGrand)), ...
               'Variance Least Core: theta_LC diverso dal surplus minimo del Nucleolo');
    end

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(VLC.players, VLC.phi, "Variance Least Core", revSoldPerPlayer); end


    %% ========================================================================
    %  3f) DISTRIBUZIONE DEI BENEFICI - EQUAL SPLIT
    %
    %  Quinto modello, il piu' semplice possibile: l'incentivo sull'energia
    %  condivisa viene diviso in parti UGUALI tra tutti i giocatori, senza
    %  guardare a produzione o consumo. Serve da benchmark elementare per
    %  misurare quanto i modelli di teoria dei giochi si discostino da una
    %  ripartizione paritaria. Vedi equal_split_cer.m per i dettagli.
    %  ========================================================================

    ES = equal_split_cer(genForShare, loadForShare, userNames, P_CER_h);
    report_allocation(ES, "Equal Split");

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(ES.players, ES.phi, "Equal Split", revSoldPerPlayer); end


    %% ========================================================================
    %  3g) DISTRIBUZIONE DEI BENEFICI - PROPORTIONAL TO CONSUMPTION
    %
    %  Sesto modello, secondo benchmark elementare: l'incentivo sull'energia
    %  condivisa viene diviso in proporzione al consumo di ciascun utente nelle
    %  sole ore "utili" (energia condivisa di comunita' > 0). Chi consuma di
    %  piu' nelle ore in cui la CER matura benefici economici riceve una quota
    %  maggiore. Vedi proportional_consumption_cer.m per i dettagli.
    %  ========================================================================

    PC = proportional_consumption_cer(genForShare, loadForShare, userNames, P_CER_h);
    report_allocation(PC, "Proportional to Consumption");

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(PC.players, PC.phi, "Proportional to Consumption", revSoldPerPlayer); end


    %% ========================================================================
    %  3h) DISTRIBUZIONE DEI BENEFICI - REMUNERATION MODEL 1
    %
    %  Settimo modello, da Candela, Di Silvestre, Gallo, Riva Sanseverino,
    %  Sciume', Zizzo, "A Remuneration Model of Energy Community Members in
    %  Italy", IEEE BLORIN 2022. L'incentivo si divide in due quote (alpha per i
    %  consumatori, beta per i produttori/prosumer) pesate sulla potenza
    %  di ciascuna classe: potenza di PRELIEVO per i consumatori
    %  ([MEMBRI].P_prel_kW) e potenza di GENERAZIONE per i produttori
    %  ([IMPIANTI].kWp) - due grandezze fisiche distinte, dichiarate in due
    %  tabelle distinte della scheda proprio per non confonderle.
    %  All'interno di ciascuna classe la quota oraria e' proporzionale
    %  all'energia di quell'ora. Vedi remuneration_model1_cer.m.
    %  ========================================================================

    % Potenza impegnata in prelievo: colonna P_prel_kW di [MEMBRI], gia'
    % riordinata sull'ordine dei giocatori da align_members_to_users.
    ratedLoadKW = M.P_prel_kW;

    % Potenza di generazione: derivata dagli IMPIANTI, non da una tabella per
    % utente. Chi possiede piu' impianti somma le rispettive potenze; chi non ne
    % possiede resta a 0 automaticamente.
    ratedGenKW = zeros(nUsers, 1);
    for p = 1:numel(pvPlants)
        ownerIdx = find(userNames == pvPlants(p).owner, 1);
        ratedGenKW(ownerIdx) = ratedGenKW(ownerIdx) + pvPlants(p).kWp;
    end

    RM1 = remuneration_model1_cer(genForShare, loadForShare, userNames, P_CER_h, ...
                                  ratedLoadKW, ratedGenKW);
    report_allocation(RM1, "Remuneration Model 1", ...
        sprintf('  %-25s: alpha=%.3f  beta=%.3f  (prelievo %.0f kW / generazione %.0f kWp)', ...
                'Pesi di classe', RM1.alpha, RM1.beta, ...
                sum(RM1.ratedLoadKW(RM1.consumerEligible)), ...
                sum(RM1.ratedGenKW(RM1.producerEligible))));

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(RM1.players, RM1.phi, "Remuneration Model 1", revSoldPerPlayer); end


    %% ========================================================================
    %  3i) DISTRIBUZIONE DEI BENEFICI - CASCADING TREE
    %
    %  Ottavo modello, da Trevisan, Ghiani, Pilo, "Economic Benefits
    %  Redistribution Methodology for Renewable Energy Communities", 2022.
    %  L'incentivo si scompone ricorsivamente in un albero di categorie
    %  (riserve, quota fissa, quota variabile -> prelievi/immissione ->
    %  produttori+prosumer/soli prosumer), con pesi di ramo di default
    %  (scelte di governance della REC, non derivabili dai dati - vedi
    %  cascading_tree_cer.m per i dettagli e per come modificarli via opts).
    %  ========================================================================

    % I quattro pesi di ramo sono scelte di governance, non dati: stanno nella
    % sezione [GOVERNANCE] della scheda. Lasciarli a '?' riporta ai default.
    optCT = opts_from_config(CFG.governance, CFG.noto.governance, [ ...
        "ct_riserva",        "reservoirFraction"
        "ct_quota_fissa",    "fixedFraction"
        "ct_quota_prelievi", "withdrawalsFraction"
        "ct_quota_prosumer", "prosumersOnlyFraction"]);

    CT = cascading_tree_cer(genForShare, loadForShare, userNames, P_CER_h, optCT);
    foldMsg = "";
    if CT.prosumersOnlyFolded
        foldMsg = "  (nessun vero prosumer: pool soli-prosumer assorbita in immissione generale)";
    end
    report_allocation(CT, "Cascading Tree", [ ...
        string(sprintf('  %-25s: EUR %9.2f (riserva)  EUR %9.2f (montepremi totale)', ...
                       'Trattenuto / totale', CT.reservoirAmount, CT.totalIncentive)), ...
        string(sprintf('  %-25s: fisso=%.0f prelievi=%.0f immissione=%.0f prosumer=%.0f%s', ...
                       'Pool [EUR]', CT.pools.fixed, CT.pools.withdrawals, ...
                       CT.pools.feedInGeneral, CT.pools.prosumersOnly, foldMsg))]);

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(CT.players, CT.phi, "Cascading Tree", revSoldPerPlayer); end


    %% ========================================================================
    %  3j) DISTRIBUZIONE DEI BENEFICI - WEIGHTED SOLIDARITY
    %
    %  Nono modello, da Marrasso, Martone, Perugini, Roselli, "Towards a fair
    %  revenue distribution of a Renewable Energy Community through a
    %  proportional energy consumption model application", J. Phys.: Conf. Ser.
    %  3143 (2025) 012113. Peso orario = componente tecnica (energia condivisa +
    %  carico dell'utente) + componente di solidarieta' (punteggio a scalini sul
    %  costo unitario dell'energia, proxy di poverta' energetica); i quattro
    %  coefficienti della formula sono scelti su un fronte di Pareto tra indice
    %  di Gini minimo e reddito medio massimo degli utenti a rischio poverta'
    %  energetica. Vedi weighted_solidarity_cer.m per i dettagli.
    %
    %  NOTA: questo e' l'unico metodo che NON usa le tariffe per utente della
    %  scheda. Stima il costo unitario Cu internamente da un'unica modalita'
    %  tariffaria (opts.tariffMode, default MONORARIA), perche' la sua API
    %  prende uno scalare e non un vettore. E' anche il motivo per cui il suo
    %  Cu varia cosi' poco fra i membri (README §12): riflette la collocazione
    %  oraria dei consumi, non il contratto ne' la vulnerabilita' economica.
    %  ========================================================================

    WS = weighted_solidarity_cer(genForShare, loadForShare, userNames, P_CER_h);
    report_allocation(WS, "Weighted Solidarity", [ ...
        string(sprintf('  %-25s: alpha1=%.0f alpha2=%.0f beta1=%.0f beta2=%.0f', ...
                       'Combinazione Pareto-ottima', WS.alpha1, WS.alpha2, WS.beta1, WS.beta2)), ...
        string(sprintf('  %-25s: %.4f  (%d combinazioni Pareto-ottime)', ...
                       'Indice di Gini', WS.giniIndex, WS.nParetoPoints))]);

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(WS.players, WS.phi, "Weighted Solidarity", revSoldPerPlayer); end


    %% ========================================================================
    %  3k) DISTRIBUZIONE DEI BENEFICI - PEARSON KEY (chiave dinamica M3)
    %
    %  Decimo modello, da Gianaroli, Ricci, Sdringola, Ancona, Branchini, Melino, "Development
    %  of dynamic sharing keys: Algorithms supporting management of renewable
    %  energy community and collective self consumption", Energy & Buildings 311
    %  (2024) 114158 (metodo M3).
    %
    %  E' il primo modello che NON ripartisce direttamente il denaro: ripartisce
    %  ora per ora l'ENERGIA condivisa tra gli utenti con una chiave dinamica, e
    %  solo alla fine la valorizza con la tariffa incentivante P_CER_h. La chiave
    %  premia il SINCRONISMO: per ogni giorno si calcola la correlazione di
    %  Pearson tra il profilo di consumo dell'utente e il profilo di immissione
    %  della comunita', rimappata in [0,1]. L'energia oraria si distribuisce con
    %  quei pesi e con il vincolo SH_i <= consumo_i, ridistribuendo iterativamente
    %  a chi resta cio' che eccede il consumo di chi viene "cappato"
    %  (allocate_shared_energy.m). Vedi pearson_key_cer.m per i dettagli.
    %  ========================================================================

    PK = pearson_key_cer(genForShare, loadForShare, userNames, P_CER_h);
    report_allocation(PK, "Pearson Key", ...
        sprintf('  %-25s: media %+.3f  (min %+.3f / max %+.3f tra gli utenti)', ...
                'Correlazione Pearson', mean(PK.pMeanUser), ...
                min(PK.pMeanUser), max(PK.pMeanUser)));

    % L'energia distribuita ora per ora deve coincidere con l'energia condivisa
    % della comunita' calcolata nella sezione 2: e' il controllo piu' diretto che
    % l'algoritmo iterativo di cap non perda ne' crei energia.
    assert(abs(sum(PK.sharedEnergy) - shared_annual) < 1e-6 * max(1, shared_annual), ...
           'Pearson Key: energia condivisa ripartita incoerente con il bilancio CER');

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(PK.players, PK.phi, "Pearson Key", revSoldPerPlayer); end


    %  3l) PEARSON-SHARING RATE - RIMOSSO IN MAIN2 (Fase 2)
    %  Quasi indistinguibile dalla Pearson Key (§3k), che resta come
    %  rappresentante delle chiavi dinamiche.


    %% ========================================================================
    %  3m) DISTRIBUZIONE DEI BENEFICI - SIMILARITY-UTILIZATION
    %
    %  Dodicesimo modello, da M. Bilardo, "A fair dynamic incentive allocation
    %  method for virtual energy sharing in renewable energy communities that
    %  rewards members' virtuosity and engagement", Renewable Energy 255 (2025)
    %  123756. Come le due chiavi dinamiche precedenti e' un metodo
    %  "performance-based", ma ripartisce l'incentivo GIORNO PER GIORNO con un
    %  fattore che premia la "virtuosita' energetica", prodotto di due termini:
    %    theta = similarita' COSENO tra il profilo giornaliero di carico
    %            dell'utente e quello di generazione della comunita' (premia chi
    %            consuma quando la comunita' produce; ignora le quantita');
    %    eta   = quota del fabbisogno giornaliero che la generazione di comunita'
    %            riesce a coprire, min(1, E_gen/E_load) (penalizza chi consuma
    %            piu' di quanto la comunita' produca).
    %  Vedi similarity_utilization_cer.m per i dettagli.
    %
    %  SCELTA DI MODELLO: theta ed eta sono qui calcolati sui profili NETTI
    %  (genForShare/loadForShare), come tutti gli altri metodi del progetto. Il
    %  paper li calcola invece sui profili LORDI dietro al contatore; per
    %  riprodurlo alla lettera basta passare gli opts, senza altre modifiche:
    %
    %    SU = similarity_utilization_cer(genForShare, loadForShare, userNames, ...
    %             P_CER_h, struct('loadForFactors', loadUsers, ...
    %                             'genForFactors',  genPV_raw));
    %
    %  Il montepremi v(N) non cambia in nessuno dei due casi. Vedi GUIDA §15.3.
    %  ========================================================================

    SU = similarity_utilization_cer(genForShare, loadForShare, userNames, P_CER_h);
    report_allocation(SU, "Similarity-Utilization", [ ...
        string(sprintf('  %-25s: media %.3f (min %.3f / max %.3f tra gli utenti)', ...
                       'Similarita'' theta', mean(SU.thetaMean), ...
                       min(SU.thetaMean), max(SU.thetaMean))), ...
        string(sprintf('  %-25s: media %.3f (min %.3f / max %.3f tra gli utenti)', ...
                       'Utilizzo eta', mean(SU.etaMean), ...
                       min(SU.etaMean), max(SU.etaMean)))]);

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(SU.players, SU.phi, "Similarity-Utilization", revSoldPerPlayer); end


    %% ========================================================================
    %  3n) CONTRIBUTI MARGINALI - SOLO COME RIFERIMENTO DI MERITO
    %
    %  MAIN2: la Marginal Contribution NON e' piu' un metodo di ripartizione
    %  (fuori da Tcmp, da metodi e dagli indicatori). Resta il calcolo, perche'
    %  il Fairness Index della §3t misura la distanza di ogni metodo dalla
    %  distribuzione per contributo BC_i = v(N) - v(N\{i}), che e' MC.mcRaw.
    %  Nessuna stampa e nessun grafico: e' un ingrediente, non un risultato.
    %  ========================================================================

    MC = marginal_contribution_cer(genForShare, loadForShare, userNames, ...
                                   P_CER_lordo, optF);


    %  3o) STRATIFIED EXPECTED VALUE - RIMOSSO IN MAIN2 (Fase 2)
    %  Scarto medio ~23% dallo Shapley esatto sulle 20 comunita' <= 18 membri:
    %  e' un approssimatore che non regge su questi dati, non una regola.


    %% ========================================================================
    %  3p) DISTRIBUZIONE DEI BENEFICI - ADAPTIVE SAMPLING SHAPLEY
    %
    %  Quindicesimo modello: l'approssimazione per CAMPIONAMENTO STRATIFICATO
    %  ADATTIVO di O'Brien, El Gamal, Rajagopal (IEEE Trans. Smart Grid 2015),
    %  che nel paper di Cremers et al. fa da riferimento "stato dell'arte"
    %  (§4.1.3 e Appendice C). Per ogni giocatore estrae M coalizioni casuali,
    %  distribuendo i campioni fra gli strati in proporzione alla dispersione
    %  stimata dei contributi marginali.
    %
    %  E' l'unico metodo STOCASTICO del progetto: il seed lo rende riproducibile,
    %  ma cambiandolo i numeri cambiano - ed e' esattamente la critica che il
    %  paper gli muove (in una CER i membri devono poter riverificare il conto).
    %  Con soli 6 giocatori gli strati hanno al massimo 10 coalizioni, quindi
    %  M = 1000 campioni le enumerano molte volte e la stima converge di fatto
    %  allo Shapley esatto. Vedi adaptive_sampling_shapley_cer.m.
    %  ========================================================================

    % M e seed vengono dalla scheda: il seed e' cio' che rende riverificabile
    % l'unico conto stocastico del progetto, quindi va dichiarato insieme ai dati
    % e non nascosto in un default.
    optAS = opts_from_config(CFG.governance, CFG.noto.governance, [ ...
        "as_campioni", "M"
        "as_seed",     "seed"], optF);

    AS = adaptive_sampling_shapley_cer(genForShare, loadForShare, userNames, ...
                                       P_CER_lordo, optAS);
    report_allocation(AS, "Adaptive Sampling Shapley", [ ...
        string(sprintf('  %-25s: M = %d campioni/giocatore, seed = %d (metodo STOCASTICO)', ...
                       'Campionamento', AS.M, AS.seed)), ...
        string(sprintf('  %-25s: %.4f  (v(N) / somma delle stime grezze)', ...
                       'Fattore di normalizz.', AS.normFactor))]);

    % --- Grafico a rete: cabina primaria + benefici + verso del flusso -------
    if FIG.dettaglio, plot_benefit_network(AS.players, AS.phi, "Adaptive Sampling Shapley", revSoldPerPlayer); end


    %% ========================================================================
    %  3q) ACCURATEZZA DELLE APPROSSIMAZIONI DELLO SHAPLEY
    %
    %  I tre metodi di §3n-3p approssimano la STESSA grandezza gia' calcolata in
    %  forma esatta in §3b. Qui si misura di quanto se ne discostino, con la
    %  differenza relativa percentuale del paper (eq. 16):
    %
    %    RD(phi_i) = |phi_stimato_i - phi_Shapley_i| / |phi_Shapley_i| * 100
    %
    %  e la sua media sui giocatori (eq. 17; nel paper e' pesata sulla numerosita'
    %  delle classi, qui ogni utente e' una classe a se', quindi e' una media
    %  semplice). E' la riproduzione, sui nostri dati, delle Tabelle E.3-E.4 del
    %  paper.
    %
    %  RISULTATO: la graduatoria del paper si ROVESCIA. Da noi la Marginal
    %  Contribution sbaglia ~1%, il campionamento adattivo ~1.5% e la Stratified
    %  Expected Value ~22%, mentre nel paper e' quest'ultima la piu' accurata.
    %  Il motivo e' strutturale, non numerico: SEV rappresenta ogni strato con un
    %  utente MEDIO, ipotesi ragionevole quando l'impianto e' in comproprieta' fra
    %  tutti (il caso del paper) e insostenibile quando la generazione e' di un
    %  solo membro su sei (il nostro), perche' spalma su tutti una produzione che
    %  in realta' e' di uno solo. E' un esito da riportare come tale: misura fino
    %  a che punto le approssimazioni pensate per comunita' OMOGENEE reggano su
    %  una comunita' con un unico prosumer pivotale.
    %  ========================================================================

    % Senza lo Shapley esatto non c'e' termine di paragone: sopra la soglia di §1
    % questa sezione non ha un riferimento da misurare e viene saltata per intero.
    % E' anche il motivo per cui le tre approssimazioni esistono - a queste taglie
    % sono l'unico modo di avere un valore di Shapley, non un'alternativa piu'
    % rapida a un valore che si potrebbe comunque calcolare.
    if skipGameTheory
        fprintf(['\n=== Accuratezza delle approssimazioni dello Shapley ===\n' ...
                 '  [BYPASS] Confronto saltato: richiede lo Shapley ESATTO come\n' ...
                 '  riferimento, non calcolato a %d utenti. L''Adaptive Sampling\n' ...
                 '  resta nel confronto della §3s, senza misura dello scarto.\n'], nUsers);
    else
        % MAIN2: la Marginal Contribution non e' piu' un metodo, resta il solo AS.
        approxPhi = AS.phi;

        % Un giocatore con Shapley nullo non ha una differenza RELATIVA definita:
        % si riporta NaN invece di dividere per zero.
        okShapley = abs(Sh.phi) > 1e-9 * max(1, abs(Sh.vGrand));
        RD = nan(size(approxPhi));
        RD(okShapley, :) = 100 * abs(approxPhi(okShapley, :) - Sh.phi(okShapley)) ...
                               ./ abs(Sh.phi(okShapley));

        Trd = table(Sh.players(:), Sh.phi, AS.phi, RD(:,1), ...
                    'VariableNames', {'Giocatore', 'ShapleyEsatto_EUR', ...
                                      'AdaptiveSampling_EUR', 'AS_RD_pct'});
        fprintf('\n=== Accuratezza delle approssimazioni dello Shapley (eq. 16 del paper) ===\n');
        disp(Trd);
        fprintf('  %-25s: AS %.4f%%\n', ...
                'RD media (eq. 17)', mean(RD(:,1), 'omitnan'));

        % I tre approssimatori giocano lo stesso gioco degli altri metodi: se il
        % montepremi non coincide con quello dello Shapley esatto, il confronto
        % della §3q non sta misurando l'errore di approssimazione ma un errore di
        % modello.
        assert(max(abs([MC.vGrand, AS.vGrand] - Sh.vGrand)) < 1e-6 * max(1, abs(Sh.vGrand)), ...
               'Approssimazioni Shapley: v(N) diverso da quello dello Shapley esatto');
    end

    % --- MAIN2, Fase 1: Shapley esatto e Adaptive Sampling Shapley -----------
    % Fino a 18 utenti sono due metodi separati, ciascuno con i propri
    % risultati; oltre, l'Adaptive Sampling Shapley sostituisce lo Shapley
    % esatto, che non e' calcolato. Si mette da parte cio' che serve ai due set
    % di risultati della fase 1 (fase1_shapley_vs_as.m, dopo il ciclo).
    FASE1REC = struct('regime', "", 'nUsers', nUsers, ...
        'penetrazione', CFG.riepilogo.penetrazione_prosumer_pct, ...
        'players', string(userNames(:)), 'vGrand', AS.vGrand, ...
        'phiAS', AS.phi, 'phiShapley', [], ...
        'M', AS.M, 'seed', AS.seed, 'normFactor', AS.normFactor);
    if skipGameTheory
        FASE1REC.regime = "gt18";
    else
        FASE1REC.regime     = "le18";
        FASE1REC.phiShapley = Sh.phi;
    end


    %% ========================================================================
    %  3r) TRI-LEVEL: OWNERSHIP + PROPORTIONAL + ENERGY POVERTY (LIHC)
    %
    %  Metodo tri-livello di Campagna, Rancilio, Radaelli, Merlo (SEGAN 39, 2024,
    %  101471), eq. 11-15. E' l'unico modello del progetto che misura la poverta'
    %  energetica con un indicatore riconosciuto (LIHC) invece di un proxy.
    %
    %  *** IMPLEMENTAZIONE PROVVISORIA ***
    %  Gira su DATI SEGNAPOSTO: reddito delle famiglie, spesa gas, markup dal PUN
    %  al prezzo di bolletta, mediana nazionale della spesa energetica. Undici
    %  ipotesi sono attive e vengono stampate qui sotto a ogni esecuzione. I numeri
    %  prodotti NON sono risultati. Il registro completo, con la procedura per
    %  rimuovere ciascuna ipotesi, sta nell'header della funzione: i dati
    %  provvisori vivono TUTTI li' dentro, deliberatamente, e non in questo file,
    %  cosi' c'e' un unico posto da aprire quando arrivano i dati veri.
    %
    %      help tri_level_ep_cer          il registro delle 11 ipotesi
    %      grep -n IPOTESI tri_level_ep_cer.m    i punti nel codice
    %
    %  MONTEPREMI: a differenza degli altri quindici modelli, questo ripartisce
    %  ENTRAMBI i ricavi, perche' il livello Owners redistribuisce proprio il
    %  ricavo di vendita (Fig. 7 del paper). Quindi TL.vGrand = v(N) + vendita,
    %  non v(N) - stessa situazione dichiarata dal Cascading Tree. Per il confronto
    %  della §3s si usa TL.phiFromShared, che somma esattamente a v(N).
    %  ========================================================================

    % --- Dati della scheda che spengono le ipotesi del metodo ----------------
    % Ogni campo passato qui e' una riga in meno nel registro stampato sotto; i
    % campi assenti lasciano al metodo il proprio default, che il metodo dichiara.
    % Un vettore per membro si passa SOLO se la colonna della scheda non ha
    % nemmeno un '?': un vettore con un buco non e' un dato.
    optTL = struct('revSold', rev_sold_annual);

    optTL = opts_from_config(CFG.mercato, CFG.noto.mercato, [ ...
        "markup_retail",      "retailMarkup"
        "prezzo_gas_EUR_kWh", "gasPrice"], optTL);

    optTL = opts_from_config(CFG.poverta, CFG.noto.poverta, [ ...
        "mediana_spesa_energetica_EUR",  "medianEnergyExpense"
        "quota_n_pct",                   "nPct"
        "tetto_quota_EP",                "capEP"
        "usa_profondita_poverta",        "useContinuous"
        "applica_tetto_bolletta",        "billCap"], optTL);

    % Chi e' un nucleo domestico: dichiarato in [MEMBRI].categoria invece che
    % dedotto dal nome. Un "comune_1_kWh" di categoria domestica sfuggirebbe
    % all'euristica sui nomi; la categoria no.
    optTL.isHousehold = M.isHousehold;

    % y*: soglia di poverta' per ADULTO EQUIVALENTE (Istat/Eurostat, 60% del reddito
    % mediano equivalente), non per percettore: per percettore non e' pubblicata.
    % L'indice LIHC (eq. 12) confronta il reddito netto PER PERCETTORE con y*, quindi
    % la soglia del nucleo i, y*_eq x scala_equiv_i, si converte in soglia per
    % percettore dividendo per n_perc_i: (y - s_e)/N_inc < y*_i  <=>  y - s_e <
    % y*_eq x scala_equiv. Famiglie piu' numerose hanno cosi' una soglia piu' alta
    % (la scala OCSE modificata pesa 1,0 / 0,5 / 0,3, vedi compila_scala_equiv.py).
    if CFG.noto.poverta.soglia_poverta_EUR_equivalente
        assert(M.noto.scala_equiv && M.noto.n_perc, ...
               ['soglia_poverta_EUR_equivalente e'' compilata ma le schede non hanno ' ...
                'scala_equiv e n_perc: lanciare CER_LoadProfiles/compila_scala_equiv.py e compila_n_perc.py']);
        optTL.povertyThreshold = CFG.poverta.soglia_poverta_EUR_equivalente ...
                                 .* M.scala_equiv ./ M.n_perc;
    end

    if M.noto.reddito_EUR,    optTL.income          = M.reddito_EUR;    end
    if M.noto.n_perc,         optTL.nIncomeEarners  = M.n_perc;         end
    if M.noto.mutuo_EUR_anno, optTL.mortgagePerUser = M.mutuo_EUR_anno; end

    % La spesa gas e' gia' in euro nella colonna euro_gas, compilata da
    % CER_LoadProfiles/arricchisci_schede.py (fonti in DATA_SOURCES.md). Le
    % schede col vecchio formato hanno invece gas_kWh: lo si valorizza al prezzo
    % di comunita', e servono noti entrambi.
    if M.noto.euro_gas
        optTL.gasExpense = M.euro_gas;
    elseif M.noto.gas_kWh && CFG.noto.mercato.prezzo_gas_EUR_kWh
        optTL.gasExpense = M.gas_kWh * CFG.mercato.prezzo_gas_EUR_kWh;
    end

    % Quote di proprieta' dalle quote di investimento effettivamente versate.
    % align_members_to_users azzera il flag se sono tutte nulle: in quel caso non
    % sono un dato di proprieta' ma la sua assenza, e il metodo deduce le quote
    % dalla produzione dichiarandolo.
    if M.noto.quota_inv_EUR
        optTL.ownershipShare = M.quota_inv_EUR / sum(M.quota_inv_EUR);
    end

    TL = tri_level_ep_cer(genForShare, loadForShare, userNames, P_CER_h, optTL);

    report_allocation(TL, "Tri-level EP", [ ...
        string(sprintf('  %-25s: %d su %d membri (%s)', 'Vulnerabili (LIHC)', ...
                       TL.nVulnerable, nUsers, ...
                       strjoin(cellstr(TL.players(TL.isVulnerable)), ', '))), ...
        string(sprintf('  %-25s: %.2f%% del montepremi totale (n%% = %.2f%%, tetto %.0f%%)', ...
                       'Quota poverta'' energ.', 100*TL.shareEP, 100*TL.nPct, 100*TL.capEP)), ...
        string(sprintf('  %-25s: condivisa EUR %.2f + vendita EUR %.2f', ...
                       'Montepremi', TL.revShared, TL.revSold))]);

    fprintf('\n=== Ipotesi ancora attive (tri_level_ep_cer) ===\n');
    disp(TL.assumptions);

    % Il montepremi e' la somma dei due ricavi calcolati in §3: se non torna, il
    % metodo sta ripartendo una torta diversa da quella che la CER ha incassato.
    assert(abs(TL.vGrand - (sum(rev_shared_monthly) + rev_sold_annual)) ...
           < 1e-6 * max(1, rev_tot_annual), ...
           'Tri-level EP: montepremi incoerente con i ricavi della sezione 3');

    % La parte finanziata dall'energia condivisa deve valere esattamente v(N):
    % e' cio' che rende la colonna confrontabile con gli altri quindici metodi.
    assert(abs(sum(TL.phiFromShared) - sum(rev_shared_monthly)) ...
           < 1e-6 * max(1, sum(rev_shared_monthly)), ...
           'Tri-level EP: la quota da energia condivisa non somma a v(N)');

    % Test di degenerazione: azzerando la quota di solidarieta', il tri-livello
    % deve collassare ESATTAMENTE nello stato attuale del progetto, cioe' vendita
    % attribuita pro-quota ai proprietari (revSoldPerPlayer, §3) e montepremi
    % condiviso ripartito in proporzione al consumo. Se questo assert cade, e'
    % rotta la composizione dei livelli, non i dati segnaposto.
    % La chiave di proprieta' resta quella dedotta dalla produzione anche se la
    % scheda dichiara le quote di investimento: il test confronta phiFromSold con
    % la ripartizione PRO-QUOTA SULLA PRODUZIONE della §3, e con quote di
    % cofinanziamento diverse dalla produzione i due valori divergerebbero per
    % ragioni di modello, non di codice. E' la composizione dei livelli che si
    % vuole testare, non la chiave.
    optDeg = rmfield_if(optTL, 'ownershipShare');
    optDeg.nPct  = 0;
    optDeg.quiet = true;

    TLdeg = tri_level_ep_cer(genForShare, loadForShare, userNames, P_CER_h, optDeg);
    % Il confronto per singolo membro vale SOLO con un impianto. Con piu'
    % impianti le due grandezze rispondono a due domande diverse, entrambe
    % legittime e citate dal paper (Campagna et al. 2024, sez. 2.2.1):
    %   revSoldPerPlayer  la vendita resta al prosumer che l'ha prodotta,
    %                     attribuita ora per ora ("can be kept by the prosumer
    %                     with the installed PV plant"). E' lo stato attuale
    %                     del progetto, quello sommato agli altri quindici.
    %   phiFromSold       la vendita e' conferita alla CER e ridistribuita per
    %                     QUOTA DI INVESTIMENTO ("redirected from the prosumer
    %                     to the REC and split considering a sharing method").
    % Il criterio 1 della sez. 2.2.2 e' esplicito: la chiave Owners "pays back
    % who paid for the system, DISREGARDING WHERE THE SYSTEM IS LOCATED", cioe'
    % ignora di proposito la produzione. Con un impianto solo le due chiavi
    % coincidono per forza (ownKey e' un vettore indicatore) e il collasso e'
    % esatto; con piu' impianti divergono per modello, non per codice - il
    % paper lo dice nei risultati di Teglio: li' i due criteri si somigliavano
    % "only because the installations are located on the building of the same
    % members who invested [...] the results would be very different in a
    % different set-up". Questa CER e' quel different set-up.
    if height(CFG.impianti) == 1
        assert(max(abs(TLdeg.phiFromSold - revSoldPerPlayer)) < 1e-9 * max(1, rev_sold_annual), ...
               ['Tri-level EP: con n%% = 0 la ripartizione della vendita non coincide ' ...
                'con quella pro-quota della sezione 3']);
    else
        % Cio' che resta verificabile in generale: il montepremi di vendita
        % dev'essere ridistribuito per intero, senza crearne ne' perderne.
        assert(abs(sum(TLdeg.phiFromSold) - rev_sold_annual) < 1e-9 * max(1, rev_sold_annual), ...
               ['Tri-level EP: con n%% = 0 la vendita ridistribuita non somma ' ...
                'al ricavo da vendita della sezione 3']);
    end

    % --- Grafico a rete -------------------------------------------------------
    % Vendita a zero: per questo metodo e' GIA' dentro phi (vedi header), passarla
    % di nuovo la conterebbe due volte.
    if FIG.dettaglio, plot_benefit_network(TL.players, TL.phi, "Tri-level EP", zeros(nUsers, 1)); end


    %% ========================================================================
    %  3s) CONFRONTO TRA I MODELLI DI RIPARTIZIONE
    %
    %  Tabella e grafico riepilogativi che confrontano, sulla STESSA funzione
    %  caratteristica v(S), i modelli di ripartizione calcolati finora.
    %  Aggiungere un nuovo modello = una colonna nella tabella e un elemento
    %  nella struct "metodi", nient'altro.
    %
    %  NOTA: CT.vGrand (Cascading Tree) coincide col v(N) degli altri metodi
    %  solo perche' il default e' opts.reservoirFraction=0 (nessuna riserva
    %  trattenuta); con una riserva > 0 sarebbe legittimamente piu' piccolo -
    %  per costruzione, non per errore (vedi cascading_tree_cer.m).
    %
    %  NOTA: del Tri-level EP entra qui TL.phiFromShared, non TL.phi. Quel metodo
    %  ripartisce anche il ricavo di vendita, che per tutti gli altri sta fuori dal
    %  gioco ed e' impilato a parte nel grafico: usare TL.phi lo conterebbe due
    %  volte e la barra non sarebbe piu' confrontabile. Il totale sui due
    %  montepremi resta in TL.phi, riportato nella §3r.
    %  ========================================================================

    % I tre metodi a enumerazione 2^n entrano in tabella e in `metodi` SOLO se
    % sono stati calcolati (soglia di §1). Sopra la soglia le loro colonne
    % spariscono invece di riempirsi di NaN: gli indici di equita' della §3t
    % rifiutano per contratto qualunque NaN in [metodi.phi] (fairness_index_bm,
    % coalition_excess, compute_incentive_strength), quindi un segnaposto
    % silenzioso non passerebbe comunque, e fallirebbe lontano dalla causa.
    % Il confronto FRA le CER a valle regge un insieme di metodi diverso da
    % comunita' a comunita': interseca i nomi comuni, non assume le sedici
    % colonne (plot_cer_comparison/local_metodi_comuni, compute_indicator_agreement).
    Tcmp = table(userNames(:), VLC.phi, ES.phi, PC.phi, ...
                 RM1.phi, CT.phi, WS.phi, PK.phi, SU.phi, ...
                 AS.phi, TL.phiFromShared, ...
                 'VariableNames', {'Giocatore', 'VarianceLeastCore_EUR', ...
                                   'EqualSplit_EUR', 'ProportionalConsumption_EUR', ...
                                   'RemunerationModel1_EUR', 'CascadingTree_EUR', ...
                                   'WeightedSolidarity_EUR', 'PearsonKey_EUR', ...
                                   'SimilarityUtilization_EUR', ...
                                   'AdaptiveSampling_EUR', 'TriLevelEP_EUR'});

    % I due a enumerazione: vuoti sopra soglia, in testa sotto - cosi' tabella,
    % grafici e indici restano identici a prima quando la CER e' piccola.
    if skipGameTheory
        metodiGT = struct('nome', {}, 'phi', {});
    else
        metodiGT = struct('nome', {"Shapley", "Nucleolo"}, ...
                          'phi',  {Sh.phi,    Nu.phi});
        Tcmp = addvars(Tcmp, Sh.phi, Nu.phi, 'After', 'Giocatore', ...
                       'NewVariableNames', {'Shapley_EUR', 'Nucleolo_EUR'});
    end

    metodi = [metodiGT, struct( ...
        'nome', {"Variance Least Core", ...
                  "Equal Split", "Proportional to Consumption", ...
                  "Remuneration Model 1", "Cascading Tree", "Weighted Solidarity", ...
                  "Pearson Key", "Similarity-Utilization", ...
                  "Adaptive Sampling Shapley", "Tri-level EP"}, ...
        'phi',  {VLC.phi, ...
                  ES.phi,     PC.phi,   RM1.phi,           CT.phi,  WS.phi, ...
                  PK.phi,    SU.phi, ...
                  AS.phi,  TL.phiFromShared})];

    fprintf('\n=== Confronto tra i modelli di ripartizione [€/anno] ===\n');
    disp(Tcmp);

    % --- Due grafici, due domande diverse ------------------------------------
    % Il grafico a barre tiene gli EURO e impila la vendita di eccedenza, che
    % sta fuori dal gioco cooperativo: risponde a "quanto incassa ciascuno".
    % La mappa tiene le QUOTE in percentuale di v(N): risponde a "che FORMA ha
    % questa ripartizione", ed e' l'unica delle due che regga sedici metodi -
    % con sedici barre per giocatore ciascuna e' larga 0.05 tick.
    if FIG.metodi
        % Il theta_min nel titolo lo porta il Nucleolo: senza di lui resta il
        % solo montepremi. ES.vGrand e' lo stesso v(N) di Sh.vGrand - stessa
        % formula, senza enumerare le coalizioni - ed e' disponibile a ogni taglia.
        if skipGameTheory
            titoloConfronto = sprintf( ...
                'Confronto modelli di ripartizione  |  Totale CER = €%.0f', ES.vGrand);
        else
            titoloConfronto = sprintf( ...
                'Confronto modelli di ripartizione  |  Totale CER = €%.0f  |  \\theta_{min}=%.0f €', ...
                Nu.vGrand, Nu.thetaMin);
        end
        plot_allocation_comparison(metodi, userNames, revSoldPerPlayer, titoloConfronto);

        plot_allocation_heatmap(metodi, userNames, ES.vGrand, ...
            sprintf('Quote di ripartizione dei %d modelli  -  %s', ...
                    numel(metodi), CFG.cer.nome));
    end


    %% ========================================================================
    %  3t) INDICI DI VALUTAZIONE DELL'EQUITA'
    %
    %  Le sezioni §3b-§3s dicono QUANTO prende ciascuno con ciascun metodo, ma non
    %  dicono quale ripartizione sia piu' equa. Questa sezione li giudica, con dieci
    %  indicatori presi da tre articoli:
    %
    %    Dynge, Cali, "Distributive energy justice in local electricity markets:
    %    Assessing the performance of fairness indicators", Applied Energy 384
    %    (2025) 125463 - eq. 11, 12, 15, 16, 17, 18, 19.
    %
    %    Casalicchio, Manzolini, Prina, Moser, "From investment optimization to
    %    fair benefit distribution in renewable energy community modelling",
    %    Applied Energy 310 (2022) 118447 - eq. 10, 12-13, 14.
    %
    %    Volpato, Carraro, Dal Cin, Rech, "On the Different Fair Allocations of
    %    Economic Benefits for Energy Communities", Energies 17 (2024) 4788 - eq. 23.
    %
    %  Piu' il Gini e il Jain grezzi, che di quegli indici sono il nucleo (EI =
    %  1 - Gini, QoS = Jain) ed e' con quelli che ragiona la letteratura.
    %
    %  QUATTRO DOMANDE DIVERSE. Gli indicatori non misurano la stessa cosa in modi
    %  diversi: rispondono a domande che possono dare risposte opposte.
    %    MinMax, QoS, EI, Gini, Jain   quanto e' UNIFORME la ripartizione
    %    Fairness Index                quanto e' vicina al MERITO di ciascuno
    %    Forza incentivante            quanto PREMIA IL SINCRONISMO fra prelievo
    %                                  e immissione (compute_incentive_strength)
    %    Eccesso di coalizione         se REGGE, cioe' se qualche sottogruppo ha
    %                                  convenienza a uscire dalla CER
    %  L'Equal Split e' primo sulla prima domanda (EI = 1, Gini = 0), vale ZERO
    %  sulla terza per costruzione ed e' ULTIMO sulla quarta (nove coalizioni
    %  vorrebbero uscire). Guardare una colonna sola porta a conclusioni sbagliate.
    %
    %  La terza domanda e' l'unica SENZA VERSO NORMATIVO: "piu' incentivante" non
    %  vuol dire "piu' equo", ed e' un asse di progetto, non un giudizio. Per
    %  questo non entra nella mappa di plot_fairness_indicators, il cui contratto
    %  di colore dichiara che il freddo vuol dire sempre "piu' equo".
    %
    %  DUE ESCLUSIONI MOTIVATE (dettagli in GUIDA §18)
    %    QoE (Dynge eq. 13-14) richiede il prezzo di mercato locale lambda_t, che
    %    in una CER a condivisione virtuale non esiste: tutti comprano dalla rete
    %    al prezzo retail e l'incentivo arriva ex post. Il paper stesso non ne
    %    propone modifiche e ne rinvia la valutazione ad altri meccanismi di
    %    prezzo (§6.2.1).
    %
    %    Price of Fairness (Volpato et al., stesso paper dell'eccesso di
    %    coalizione, eq. 21) confronta due OTTIMIZZAZIONI DI ESERCIZIO, le cui variabili
    %    decisionali sono i flussi P2G/P2P e la domanda spostabile. Qui quelle
    %    variabili non esistono - shared(t) = min(sum gen, sum load) e'
    %    deterministico, l'incentivo e' uniforme fra i membri, la domanda e'
    %    rigida - quindi il PoF sarebbe identicamente nullo per costruzione.
    %    Servirebbe aggiungere una leva operativa (load shifting o accumulo).
    %
    %  LEGGERE PRIMA I NUMERI: tre indici degenerano su questa topologia (un solo
    %  prosumer, attribuzione pro-quota, flussi fisici invarianti). Le avvertenze
    %  stanno negli header dei due moduli:
    %      help fairness_indicators_lem
    %      help fairness_index_bm
    %  ========================================================================

    % Baseline "senza CER" (y_noLEM dell'eq. 19): costo annuo di
    % approvvigionamento di ciascun membro con la PROPRIA tariffa, calcolato in
    % §3a. Prima si assumeva la monoraria per tutti; ora due membri con lo stesso
    % profilo ma contratti diversi hanno baseline diverse, che e' il punto
    % dell'indicatore.
    costNoCER = costUser;

    % --- Indice di comunita': eterogeneita' della composizione (eq. 10) -------
    % Non dipende da come si ripartiscono i benefici: descrive CHI c'e' nella CER.
    % La tipologia arriva da [MEMBRI].categoria, dichiarata, invece che dedotta
    % dal nome utente: due membri possono avere nomi simili e categorie diverse.
    HET = gini_heterogeneity(userNames, struct('memberTypes', M.categoria));

    % --- Indice di comunita': eterogeneita' di FORMA --------------------------
    % L'indice qui sopra conta le ETICHETTE, questo confronta i RITMI. Serve
    % perche' Shapley, Nucleolo e VLC si distinguono da una ripartizione
    % volumetrica solo se i membri consumano in momenti diversi: se le forme
    % fossero tutte uguali il confronto fra meccanismi non mostrerebbe nulla.
    % Carichi LORDI, come per l'indice categoriale: descrive chi c'e' nella CER,
    % non l'esito della condivisione. Il registro delle ipotesi (scelta della
    % metrica) resta in SHP.assumptions.
    SHP = shape_heterogeneity(loadUsers, userNames, ...
                              struct('memberTypes', M.categoria, 'quiet', true));

    fprintf('\n=== Indici di valutazione dell''equita'' ===\n');
    fprintf('  %-34s: %.4f  (%d tipologie su %d membri)\n', ...
            'Gini di eterogeneita'' (eq. 10)', HET.G, numel(HET.types), nUsers);
    fprintf('  %-34s: %.4f  (0 = stessi ritmi, 2 = mai sovrapposti)\n', ...
            'Eterogeneita'' di forma (L1)', SHP.L1);
    fprintf('  %-34s: %.4f dentro tipologia, %.4f fra tipologie\n', ...
            '  ripartita', SHP.dentroTipologia, SHP.traTipologie);

    % --- Un pacchetto di indicatori per ciascuno dei sedici metodi -----------
    nMet   = numel(metodi);
    FIND   = cell(nMet, 1);
    optInd = struct('costNoCER', costNoCER, 'monthOfHour', monthOfHour, 'quiet', true);
    for k = 1:nMet
        optInd.name = metodi(k).nome;
        FIND{k} = fairness_indicators_lem(metodi(k).phi, genForShare, loadForShare, optInd);
    end

    % Il MinMax originale misura il PRELIEVO DA RETE, che in una CER non cambia al
    % cambiare di chi prende i soldi: deve venire identico per tutti e sedici. Se
    % questo assert cade, qualcosa sta contaminando i flussi fisici con la
    % ripartizione monetaria.
    minMaxOrigAll = cellfun(@(F) F.minMaxOrig, FIND);
    assert(max(abs(minMaxOrigAll - minMaxOrigAll(1))) < 1e-12, ...
           ['Indici di equita'': il MinMax originale varia tra i metodi, ma in una ' ...
            'CER i flussi fisici sono invarianti rispetto alla ripartizione']);
    fprintf('  %-34s: %.4f  (uguale per tutti i metodi, vedi header sez. 3t)\n', ...
            'MinMax originale (eq. 11)', minMaxOrigAll(1));
    fprintf('  %-34s: %d prosumer, %d consumatori (rho = %.2f)\n', ...
            'Composizione', FIND{1}.nProsumer, FIND{1}.nConsumer, FIND{1}.rho);

    % Quanta energia condivisa e' davvero in palio. Nelle ore in cui l'immissione
    % copre l'intero carico residuo ognuno riceve esattamente il proprio carico e
    % nessuna chiave di ripartizione puo' cambiarlo: se questa frazione e' bassa,
    % gli indicatori ENERGETICI (MinMax_con, QoS, Jain) descrivono la comunita' e
    % non il metodo, ed e' normale che vengano quasi identici fra i sedici.
    fprintf('  %-34s: %.1f%% (%.0f kWh su %.0f) - il resto matura in ore in cui\n', ...
            'Energia contendibile', 100*FIND{1}.contendibleShare, ...
            FIND{1}.contendibleEnergy, FIND{1}.sharedTotal);
    fprintf('  %-34s  l''immissione copre l''intero carico e la chiave e'' ininfluente\n', '');

    % --- Fairness Index rispetto alla distribuzione per contributo (eq. 12-14)
    % BC_i = v(N) - v(N\{i}) e' gia' calcolato: e' MC.mcRaw della §3n.
    BM = fairness_index_bm([metodi.phi], MC.mcRaw, [metodi.nome], ...
                           struct('playerNames', userNames, 'quiet', true));

    % --- Stabilita': eccesso di coalizione (Volpato eq. 23) ------------------
    % Unica colonna che non guarda l'uniformita' della ripartizione ne' la sua
    % aderenza al merito, ma se REGGE: per ogni sottogruppo confronta quanto
    % genererebbe uscendo dalla CER con quanto riceve restandoci.
    % La stessa tariffa lorda e la stessa esenzione dei metodi: se qui si
    % passasse la tariffa efficace, le quote e i v(S) starebbero su due giochi
    % diversi e l'eccesso di coalizione non vorrebbe dire nulla.
    %
    % Anche questo indicatore enumera le 2^n coalizioni, e per conto suo: il costo
    % sta nel numero di UTENTI, non di metodi, quindi non basta aver saltato
    % Shapley, Nucleolo e Nash - sopra la soglia di §1 va saltato pure lui, o si
    % fermerebbe qui (coalition_excess impone opts.maxPlayers, default 20). La
    % domanda "questa ripartizione REGGE?" resta senza risposta a queste taglie:
    % e' una proprieta' della definizione (guarda TUTTI i sottogruppi), non una
    % rinuncia implementativa. Le colonne restano in tabella, a NaN, per non far
    % credere che l'eccesso sia nullo.
    %
    % Dal 30/10/2026 la risposta c'e' fino a 25 membri. Da 19 a 25 l'eccesso si
    % calcola con coalition_excess_enum sulla v(S) della §3b: stesse uscite di
    % coalition_excess, senza la matrice di incidenza e senza tenere l'eccesso di
    % ogni coalizione (a 25 membri 6,7 + 3,2 GB). Le colonne restano NaN solo
    % oltre 25. Fino a 18 non cambia niente.
    if skipGameTheory && ~stabilitaEnum
        fprintf(['  [BYPASS] Eccesso di coalizione non calcolato: 2^%d sottogruppi\n' ...
                 '  da valutare. Le colonne EccessoMax_EUR e CoalizioniInstabili\n' ...
                 '  restano NaN.\n'], nUsers);
        EX = struct('maxExcess',   nan(numel(metodi), 1), ...
                    'nUnstable',   nan(numel(metodi), 1), ...
                    'nCoalitions', NaN, ...
                    'vGrand',      ES.vGrand, ...
                    'table',       table());
    elseif stabilitaEnum
        T_metodo = tic;
        EX = coalition_excess_enum([metodi.phi], [metodi.nome], vCache, userNames, ...
                                   struct('quiet', true));
        fprintf('  [cronometro] Coalition Excess (senza matrice di incidenza): %s\n', ...
                format_duration(toc(T_metodo)));
    else
        optEX = optF;
        optEX.quiet = true;
        optEX.v     = vCache;        % MAIN2, Fase 7a: la stessa v(S) della §3b
        optEX.A_inc = AincCache;
        T_metodo = tic;
        EX = coalition_excess([metodi.phi], [metodi.nome], genForShare, loadForShare, ...
                              userNames, P_CER_lordo, optEX);
        fprintf('  [cronometro] Coalition Excess: %s\n', format_duration(toc(T_metodo)));
    end

    % --- Forza incentivante della regola (asse di virtuosita' di Bilardo) ----
    % La QUARTA domanda: non quanto e' uniforme la ripartizione, ne' quanto e'
    % vicina al merito, ne' se regge - ma quanto PREMIA IL SINCRONISMO fra
    % prelievo e immissione. E' il termine "incentive strength of the rule" della
    % domanda di ricerca, e senza questa colonna il modello non sa esprimerlo.
    %
    % Si misura proiettando la deviazione dall'uniforme di ciascun metodo
    % sull'asse di virtuosita', che e' il fattore theta*eta gia' calcolato dalla
    % §3o. Zero = l'Equal Split, che non trasmette alcun segnale; uno = la regola
    % di Bilardo, che e' pura virtuosita'. Vedi help compute_incentive_strength.
    %
    % DUE ASSI, NON UNO. Sui profili NETTI il carico residuo del proprietario
    % dell'impianto e' nullo proprio nelle ore di eccedenza, quindi la sua
    % similarita' crolla e ogni metodo che premi i prosumer risulta negativo: e'
    % un artefatto della convenzione, non una proprieta' della regola. L'asse
    % LORDO - i flussi dietro contatore, la lettura letterale del paper - non ha
    % quel difetto. Si calcolano entrambi e si stampa il coseno fra i due: se e'
    % basso, la graduatoria dipende dalla convenzione e va detto.
    % SUl e' SOLO una sorgente d'asse: non entra in metodi, non entra in Tcmp, e
    % il montepremi non cambia (vedi similarity_utilization_cer.m).
    SUl = similarity_utilization_cer(genForShare, loadForShare, userNames, P_CER_h, ...
              struct('loadForFactors', loadUsers, 'genForFactors', genPV_raw));

    optFZ = struct('playerNames', userNames, 'quiet', true);
    FZ    = compute_incentive_strength([metodi.phi], SU,  [metodi.nome], optFZ);
    FZl   = compute_incentive_strength([metodi.phi], SUl, [metodi.nome], optFZ);

    % --- Inclusione: quanto va ai vulnerabili LIHC (revisione 13/10/2026) ---
    % La nozione di "inclusion" della domanda di ricerca. Chi e' vulnerabile lo
    % decide la STESSA classificazione LIHC del Tri-level EP (§3r), con gli
    % stessi parametri di scenario: la regola sta in un posto solo. 1 = i
    % vulnerabili ricevono in proporzione al loro numero (Equal Split); NaN =
    % nessun vulnerabile in questa comunita'. Vedi help inclusion_index.
    INC = inclusion_index([metodi.phi], TL.isVulnerable, [metodi.nome]);

    % P50, y* e markup decidono CHI e' vulnerabile: finche' sono a '?' il
    % Tri-level usa i propri segnaposto, e l'indicatore poggia su quelli.
    parSegnaposto = strings(0, 1);
    if ~CFG.noto.poverta.mediana_spesa_energetica_EUR,  parSegnaposto(end+1) = "mediana_spesa_energetica_EUR"; end
    if ~CFG.noto.poverta.soglia_poverta_EUR_equivalente, parSegnaposto(end+1) = "soglia_poverta_EUR_equivalente"; end
    if ~CFG.noto.mercato.markup_retail,                 parSegnaposto(end+1) = "markup_retail"; end
    fprintf('\n=== Inclusione (vulnerabili LIHC) ===\n');
    fprintf('  Vulnerabili: %d su %d membri', INC.nVulnerable, nUsers);
    if INC.nVulnerable > 0
        fprintf(' (%s)\n', strjoin(cellstr(userNames(TL.isVulnerable)), ', '));
    else
        fprintf(' - indicatore non definito (NaN) in questa comunita''\n');
    end
    if ~isempty(parSegnaposto)
        fprintf(['  ATTENZIONE: chi e'' vulnerabile dipende da parametri ancora a ''?'':\n' ...
                 '    %s\n  (default del Tri-level, README par. 7.7). Da compilare in scenario_economico.txt.\n'], ...
                strjoin(parSegnaposto, ', '));
    end

    % --- Tabella di confronto -------------------------------------------------
    % MAIN2 (Fase 2): fuori MinMax_pro, MinMax_con, QoS_orig, QoS_new, EI_new
    % e Jain. EI_orig resta perche' lo usano plot_cer_comparison_main2 e
    % l'ancora tau(EI,Gini) della §7b; CoalizioniInstabili perche' la usa
    % plot_fairness_tradeoff.
    %
    % MAIN2, Fase 2 della revisione (13/10/2026): l'eccesso anche in % di v(N).
    % In euro non si confronta fra taglie: 20 EUR pesano molto in una CER che si
    % divide 40 EUR e poco in una che se ne divide 1100. Dentro una comunita' le
    % due colonne ordinano i metodi allo stesso modo, quindi nell'analisi di
    % §7b ne entra una sola (la colonna in euro, a cui e' tarata la soglia di
    % rilevanza del 5% di v(N)). QuoteNulle e ForzaIncentivante_lordo restano
    % qui come diagnostica ma escono dall'analisi: vedi §7b.
    Tfair = table([metodi.nome].', ...
                  cellfun(@(F) F.eiOrig,    FIND), ...
                  cellfun(@(F) F.gini,      FIND), ...
                  BM.FI, BM.sigma, INC.index, BM.nZeroShare, EX.maxExcess, EX.nUnstable, ...
                  100 * EX.maxExcess / ES.vGrand, ...
                  FZ.IS, FZ.align, FZl.IS, FZl.align, ...
                  'VariableNames', {'Metodo', 'EI_orig', ...
                                    'Gini', 'FairnessIndex', 'Sigma', 'InclusioneLIHC', ...
                                    'QuoteNulle', 'EccessoMax_EUR', 'CoalizioniInstabili', ...
                                    'EccessoMax_pct_vN', ...
                                    'ForzaIncentivante', 'AllineamentoVirtu', ...
                                    'ForzaIncentivante_lordo', 'AllineamentoVirtu_lordo'});
    fprintf('\n=== Indicatori di equita'' per metodo ===\n');
    disp(Tfair);

    % La colonna QuoteNulle non e' decorativa: senza, il Fairness Index si legge
    % male. L'eq. 14 ha DUE branche e la seconda restituisce un INTERO, il numero
    % di membri lasciati a zero. Un FI di 1.00 con QuoteNulle = 1 vuol dire "un
    % membro escluso", non "distanza massima dal riferimento": e' un'altra unita' di
    % misura, e va confrontato solo con gli altri metodi che hanno quote nulle.
    if any(BM.nZeroShare > 0)
        fprintf(['  NOTA: %d metodi lasciano qualcuno a quota zero e finiscono nella\n' ...
                 '  branca INTERA dell''eq. 14 (FI = numero di esclusi). Il loro FI non\n' ...
                 '  e'' confrontabile con quello dei metodi a quote tutte positive.\n'], ...
                sum(BM.nZeroShare > 0));
    end

    % --- Stabilita' della coalizione, in dettaglio ---------------------------
    fprintf('\n=== Stabilita'': eccesso di coalizione (eq. 23) ===\n');
    if skipGameTheory && ~stabilitaEnum
        fprintf('  [BYPASS] Non calcolato a %d utenti (2^%d sottogruppi).\n', ...
                nUsers, nUsers);
    else
        fprintf(['  e_S = v(S) - somma delle quote di S. POSITIVO = quel sottogruppo\n' ...
                 '  guadagnerebbe di piu'' uscendo dalla CER. Esaminate %d coalizioni proprie.\n'], ...
                EX.nCoalitions);
        disp(sortrows(EX.table, 'EccessoMax_EUR'));
    end

    fprintf('\n=== Distribuzione di riferimento per contributo (eq. 13) ===\n');
    disp(BM.tablePlayers);

    fprintf('\n=== Ipotesi attive (indici di equita'') ===\n');
    disp(HET.assumptions);
    disp(FIND{1}.assumptions);
    disp(BM.assumptions);
    if BM.nZeroContribution > 0
        fprintf(['  ATTENZIONE: %d membri su %d hanno contributo marginale nullo. La\n' ...
                 '  distribuzione di riferimento e'' degenere e il Fairness Index premia\n' ...
                 '  chi concentra tutto sui membri pivotali: e'' un esito STRUTTURALE\n' ...
                 '  della topologia (un solo impianto), non un errore di calcolo.\n' ...
                 '  Vedi "COSA ASPETTARSI" in: help fairness_index_bm\n'], ...
                BM.nZeroContribution, nUsers);
    end

    % --- Diagnostica: energia implicita da phi vs energia nativa del metodo ---
    % Pearson Key e Pearson-Sharing Rate ripartiscono nativamente l'ENERGIA ora
    % per ora, gli altri quattordici solo gli euro. Qui si misura quanto la regola
    % implicita (pesi costanti pari a phi) si discosti da quella nativa. NON e' un
    % assert: uno scarto grande e' informazione sul metodo - vuol dire che la sua
    % chiave oraria e' molto diversa da una chiave piatta - non un errore.
    nativi = struct('nome', {"Pearson Key"}, ...
                    'SH',   {PK.SH});
    fprintf('\n=== Energia condivisa: implicita da phi vs nativa del metodo ===\n');
    for k = 1:numel(nativi)
        idx     = find([metodi.nome] == nativi(k).nome, 1);
        implNat = sum(nativi(k).SH, 1).';
        impl    = FIND{idx}.sharedByUser;
        fprintf('  %-24s: scarto L1 = %.2f%% dell''energia condivisa annua\n', ...
                nativi(k).nome, 100 * sum(abs(impl - implNat)) / sum(implNat));
    end

    % --- Verifiche ------------------------------------------------------------
    % Dominio: gli indicatori di Dynge sono rapporti o medie pesate di rapporti,
    % quindi stanno in [0,1]. Un valore fuori significa formula sbagliata, non
    % mercato strano.
    inDomain = @(v) all(isnan(v) | (v >= -1e-12 & v <= 1 + 1e-12));
    assert(inDomain(Tfair.EI_orig)    && inDomain(Tfair.Gini), ...
           'Indici di equita'': un indicatore e'' uscito da [0,1]');

    % L'Equal Split distribuisce parti uguali: il Gini di un vettore uniforme e'
    % zero esatto, quindi il suo EI originale deve valere 1. E' il test piu' netto
    % su gini_index.
    iES = find([metodi.nome] == "Equal Split", 1);
    assert(abs(Tfair.EI_orig(iES) - 1) < 1e-12, ...
           'Indici di equita'': EI originale dell''Equal Split diverso da 1');

    % Stessa ancora per l'inclusione: parti uguali danno ai vulnerabili
    % esattamente la loro quota di membri, quindi l'indice vale 1.
    if INC.nVulnerable > 0
        assert(abs(Tfair.InclusioneLIHC(iES) - 1) < 1e-12, ...
               'Inclusione: l''Equal Split non vale 1');
    end

    % La normalizzazione dell'eq. 10 di Cremers coincide con l'eq. 13 di
    % Casalicchio: MC.phi/v(N) E' la distribuzione di riferimento. Quindi la
    % Marginal Contribution ha FI nullo se tutti i contributi sono positivi, e
    % altrimenti cade nella branca degli interi con FI = numero di quote nulle.
    % MAIN2: la Marginal Contribution non e' piu' fra i metodi, quindi la
    % verifica gira su una chiamata a parte, che non entra in nessuna tabella.
    BMmc = fairness_index_bm(MC.phi, MC.mcRaw, "Marginal Contribution", ...
                             struct('playerNames', userNames, 'quiet', true));
    if all(MC.mcRaw > 0)
        assert(abs(BMmc.FI) < 1e-9, ...
               'Indici di equita'': la Marginal Contribution non ha FI = 0');
    else
        assert(BMmc.FI == nUsers - sum(BMmc.D(:,1) > 1e-9), ...
               'Indici di equita'': branca degli interi dell''eq. 14 incoerente');
    end

    % L'energia implicita deve restare energia della CER: quello che si attribuisce
    % ai membri e' esattamente l'energia condivisa di comunita', ne' piu' ne' meno.
    assert(abs(sum(FIND{1}.sharedByUser) - shared_annual) < 1e-6 * max(1, shared_annual), ...
           'Indici di equita'': l''energia attribuita non somma a quella condivisa');

    % Il Nucleolo MINIMIZZA per costruzione l'eccesso della coalizione piu'
    % scontenta, e lo dichiara come surplus (segno opposto: thetaMin = -e_max). Se
    % queste due grandezze non coincidono, o l'eccesso e' calcolato su una v(S)
    % diversa da quella del gioco, oppure il Nucleolo non sta risolvendo il suo
    % problema. Il Variance Least Core deve dare lo stesso valore, avendo lo stesso
    % livello di Least Core (gia' confrontato in §3e).
    %
    % Le tre verifiche sotto vivono tutte sull'eccesso di coalizione: sopra la
    % soglia di §1 non e' stato calcolato (e due delle tre vogliono comunque il
    % Nucleolo), quindi si saltano insieme. Il VLC resta verificato dal suo
    % report e dalla §3e. Da 19 a 25 membri ci sono le due verifiche sul VLC
    % subito dopo.
    if ~skipGameTheory
        iNu  = find([metodi.nome] == "Nucleolo", 1);
        iVLC = find([metodi.nome] == "Variance Least Core", 1);
        tolEx = 1e-6 * max(1, abs(EX.vGrand));
        assert(abs(EX.maxExcess(iNu) + Nu.thetaMin) < tolEx, ...
               'Indici di equita'': eccesso massimo del Nucleolo diverso da -thetaMin');
        %
        % Il VLC va verificato con la SUA tolleranza, non con tolEx. Nucleolo ed
        % eccessi sono esatti; il VLC no, per costruzione: la row-generation
        % rilassa i vincoli del master di tolConv, quindi la sua allocazione si
        % appoggia al bordo rilassato del Least Core e l'eccesso massimo risulta
        % piu' alto di -thetaLC di esattamente quel rilassamento. Confrontarlo con
        % tolEx (= meta' di tolConv) faceva fallire l'assert su qualunque CER in
        % cui il vincolo di Least Core e' attivo, cioe' quasi sempre: era la
        % soglia a essere sbagliata, non l'allocazione. Lo scarto residuo vale
        % frazioni di centesimo di euro e non tocca nessun risultato economico.
        assert(abs(EX.maxExcess(iVLC) + VLC.thetaLC) < max(tolEx, VLC.tolConv), ...
               'Indici di equita'': eccesso massimo del VLC diverso da -thetaLC');

        % ...e deve essere il MINIMO fra tutti i metodi, di nuovo per costruzione.
        assert(EX.maxExcess(iNu) <= min(EX.maxExcess) + tolEx, ...
               'Indici di equita'': il Nucleolo non e'' il metodo con eccesso minimo');
    end

    % Da 19 a 25 membri (dal 30/10/2026) l'eccesso c'e' e il Nucleolo no: restano
    % le due verifiche sul VLC, con la sua tolleranza come sopra. La seconda prende
    % il posto di quella sul Nucleolo: il VLC sta nel Least Core con x >= 0, quindi
    % nessuna ripartizione non negativa ha un eccesso massimo piu' basso del suo,
    % se non del rilassamento della row-generation. I metodi con qualche quota
    % negativa stanno fuori dal confronto: per loro il vincolo non vale.
    if stabilitaEnum
        iVLC   = find([metodi.nome] == "Variance Least Core", 1);
        tolEx  = 1e-6 * max(1, abs(EX.vGrand));
        tolVLC = max(tolEx, VLC.tolConv);
        assert(abs(EX.maxExcess(iVLC) + VLC.thetaLC) < tolVLC, ...
               'Indici di equita'': eccesso massimo del VLC diverso da -thetaLC');
        nonNeg = all([metodi.phi] >= 0, 1);
        assert(EX.maxExcess(iVLC) <= min(EX.maxExcess(nonNeg)) + tolVLC, ...
               'Indici di equita'': il VLC non e'' il metodo con eccesso minimo');
    end

    % --- Le due ancore della forza incentivante ------------------------------
    % Sono esatte per costruzione, quindi sono il test piu' netto sulla metrica:
    % l'Equal Split non trasmette alcun segnale (deviazione dall'uniforme nulla,
    % quindi numeratore nullo) e la regola di Bilardo E' l'unita' di misura
    % (denominatore = suo numeratore). Se cadono, o l'asse e' stato costruito con
    % un P_CER diverso da quello della §3o, oppure l'ordine dei membri e' saltato.
    iSU = find([metodi.nome] == "Similarity-Utilization", 1);
    if FZ.identificabile
        assert(abs(Tfair.ForzaIncentivante(iES)) < 1e-12, ...
               'Forza incentivante: l''Equal Split non vale zero');
        assert(abs(Tfair.ForzaIncentivante(iSU) - 1) < 1e-12, ...
               'Forza incentivante: la regola di riferimento non vale uno');
        % NOTA: il COSENO del riferimento NON vale uno, e non deve valerlo. La
        % regola di Bilardo rinormalizza la chiave GIORNO PER GIORNO, quindi la
        % sua ripartizione annua non e' proporzionale alla media pesata del
        % fattore: e' la stessa cosa vista da due angoli diversi, non lo stesso
        % vettore. Vale uno solo l'INDICE, perche' quello e' definito come
        % rapporto alla proiezione del riferimento. Che il coseno resti sotto uno
        % e' anzi la prova che la metrica non e' circolare: se l'asse fosse
        % l'output della regola invece del segnale grezzo, varrebbe uno per
        % costruzione e la colonna misurerebbe se stessa.
        assert(all(abs(Tfair.AllineamentoVirtu) <= 1 + 1e-12), ...
               'Forza incentivante: il coseno e'' uscito da [-1,1]');
        assert(all(FZ.virtuosita >= -1e-12 & FZ.virtuosita <= 1 + 1e-12), ...
               'Forza incentivante: la virtuosita'' e'' uscita da [0,1]');
    end
    % L'ancora dello zero deve valere su ENTRAMBI gli assi: non dipende
    % dall'asse, solo dal fatto che la ripartizione sia uniforme.
    if FZl.identificabile
        assert(abs(Tfair.ForzaIncentivante_lordo(iES)) < 1e-12, ...
               'Forza incentivante: l''Equal Split non vale zero sull''asse lordo');
    end
    % Le quote di ogni metodo devono sommare a uno: e' cio' che rende la
    % proiezione una covarianza, e senza sommerebbe un termine di media spurio.
    assert(max(abs(sum(FZ.deviazione, 1))) < 1e-12, ...
           'Forza incentivante: le quote di qualche metodo non sommano a uno');
    % I pesi giornalieri esauriscono il montepremi: se non lo facessero, l'asse
    % sarebbe costruito su una frazione dell'anno senza che nulla lo segnali.
    assert(abs(sum(SU.dailyIncentive) - ES.vGrand) < 1e-6 * max(1, ES.vGrand), ...
           'Forza incentivante: l''incentivo giornaliero non somma a v(N)');
    assert(isequal(FZ.players, string(userNames(:).')), ...
           'Forza incentivante: l''ordine dei membri non coincide con quello del gioco');

    % --- Quanto costa la convenzione sui profili -----------------------------
    % Non e' un assert ma informazione: se i due assi sono poco allineati, la
    % graduatoria per forza incentivante dipende da una scelta di modello, e la
    % tesi deve dirlo invece di presentarne una sola.
    cosAssi = (FZ.virtuositaC.' * FZl.virtuositaC) / (FZ.normaAsse * FZl.normaAsse);
    fprintf('\n=== Forza incentivante: netti contro lordi ===\n');
    fprintf('  %-34s: %+.3f  (1 = stessa graduatoria di virtuosita'')\n', ...
            'Coseno fra i due assi', cosAssi);
    % MAIN2: in MAIN qui c'era la riga 1 etichettata "Shapley", che sopra i 18
    % utenti e' invece il Variance Least Core. Si cerca il metodo per nome.
    iShRif = find([metodi.nome] == "Shapley", 1);
    if isempty(iShRif), iShRif = find([metodi.nome] == "Adaptive Sampling Shapley", 1); end
    fprintf('  %-34s: %+.3f netto / %+.3f lordo\n', ...
            metodi(iShRif).nome, Tfair.ForzaIncentivante(iShRif), ...
            Tfair.ForzaIncentivante_lordo(iShRif));
    fprintf('  %-34s: %+.3f netto / %+.3f lordo\n', ...
            'Similarity-Utilization', Tfair.ForzaIncentivante(iSU), ...
            Tfair.ForzaIncentivante_lordo(iSU));
    % Quanto la regola di riferimento sta ESSA STESSA sull'asse grezzo: la
    % distanza da 1 e' l'effetto della rinormalizzazione giornaliera, ed e' la
    % misura di quanto la metrica NON sia una tautologia.
    fprintf('  %-34s: %+.3f  (< 1 per la rinormalizzazione giornaliera)\n', ...
            'Coseno del riferimento sull''asse', Tfair.AllineamentoVirtu(iSU));
    if cosAssi < 0.8
        fprintf(['  ATTENZIONE: i due assi sono poco allineati. La graduatoria per\n' ...
                 '  forza incentivante dipende dalla convenzione sui profili, e il\n' ...
                 '  risultato va riportato su entrambi. Vedi "PROFILI NETTI O LORDI"\n' ...
                 '  in: help compute_incentive_strength\n']);
    end

    % --- Mappa di calore ------------------------------------------------------
    % Un pannello per DOMANDA (vedi header): uniformita', merito, stabilita'. Non
    % si possono mettere sulla stessa scala perche' hanno versi diversi - e per
    % l'eccesso di coalizione il meglio non sta ne' a 0 ne' a 1, ma il piu' in
    % basso possibile, anche molto sotto zero.
    pannelli = struct( ...
        'nome',       {'Allocazione ed equita''',                         'Disuguaglianza e distanza dal merito',            'Stabilita'' della coalizione'}, ...
        'indicatori', {"EI_{orig}",                                       ["Gini", "Fairness Index", "\sigma"],              ["Eccesso max [€]", "Coalizioni instabili"]}, ...
        'valori',     {Tfair.EI_orig, ...
                                                                          [Tfair.Gini, Tfair.FairnessIndex, Tfair.Sigma],    [Tfair.EccessoMax_EUR, Tfair.CoalizioniInstabili]}, ...
        'bestIsOne',  {true,                                              false,                                             false}, ...
        'etichettaVerso', {'',                                            '',                                                'piu'' basso = piu'' stabile'});

    % Titolo su due righe: la seconda porta gli indici di COMUNITA', che non hanno
    % una colonna nella mappa perche' non dipendono dal metodo, piu' la frazione di
    % energia contendibile - senza la quale le colonne energetiche quasi costanti
    % sembrerebbero un errore invece che il risultato che sono.
    if FIG.equita
        plot_fairness_indicators([metodi.nome], pannelli, [ ...
            "Indici di equita' distributiva dei sedici modelli di ripartizione"; ...
            sprintf(['MinMax originale = %.2f (uguale per tutti)  |  Gini di eterogeneita'' = %.2f' ...
                     '  |  energia contendibile = %.1f%%'], ...
                    minMaxOrigAll(1), HET.G, 100*FIND{1}.contendibleShare)]);

        % --- Il Fairness Index, aperto per membro ----------------------------
        % La mappa qui sopra del Fairness Index tiene solo lo scalare: dice
        % QUANTO un metodo si discosta dal merito, non da che parte. BM.deviation
        % e' gia' calcolato e porta il segno membro per membro.
        plot_merit_deviation(BM, userNames, [metodi.nome]);

        % --- La sintesi: uniformita' contro stabilita' ------------------------
        % Le tre domande della §3t possono dare risposte opposte, e nella mappa
        % di calore stanno in pannelli separati con scale normalizzate per
        % colonna: il rapporto fra loro va ricostruito a mente. Sul piano si
        % vede, e con esso quali metodi sono scelte difendibili e quali sono
        % dominati da un altro su entrambi i criteri.
        %
        % Uno dei due assi e' l'eccesso di coalizione: oltre 25 membri non
        % esiste, e il piano avrebbe una sola dimensione. Meglio non disegnarlo
        % che disegnarne uno mezzo vuoto. Da 19 a 25 c'e' (dal 30/10/2026, §3t).
        if skipGameTheory && ~stabilitaEnum
            fprintf(['  [BYPASS] Piano uniformita'' x stabilita'' non disegnato:\n' ...
                     '  manca l''asse della stabilita'' (eccesso di coalizione).\n']);
        else
            plot_fairness_tradeoff(Tfair, ES.vGrand, ...
                sprintf('Uniformita'' contro stabilita''  -  %s', CFG.cer.nome));
        end
    end


    %% ========================================================================
    %  3u) AMMISSIBILITA' REGOLATORIA - SOGLIA DI ENERGIA INCENTIVABILE
    %
    %  La §3t giudica i sedici metodi sull'equita'; questa li giudica sulla
    %  NORMA. Il Decreto CACER (DM MASE 7 dicembre 2023 n. 414, art. 3 comma 2
    %  lett. g e Allegato 1 par. 3-4; Regole Operative GSE del 16 luglio 2025,
    %  par. 2.2.2.1.3 e Appendice B par. 4) fissa un valore soglia dell'energia
    %  condivisa incentivabile, espresso in percentuale dell'energia immessa in
    %  rete: 55% con la sola tariffa premio, 45% in caso di cumulo con un
    %  contributo in conto capitale. L'importo di premio che eccede quella
    %  soglia NON puo' essere destinato ai membri che sono imprese: spetta ai
    %  soli consumatori diversi dalle imprese, o a finalita' sociali con
    %  ricadute sui territori dove stanno gli impianti.
    %
    %  E' un controllo POST-HOC, e sta FUORI dai metodi per un motivo preciso:
    %  la norma non dice come ripartire, dice dove non puo' finire una parte del
    %  gia' ripartito. Entrare nei sedici metodi li renderebbe non piu'
    %  confrontabili con i rispettivi paper, che e' il punto del confronto della
    %  §3s. E' anche l'ordine in cui la norma stessa opera: il GSE verifica il
    %  superamento della soglia A CONGUAGLIO, su base annuale, sull'esito della
    %  ripartizione.
    %
    %  DUE ESITI DIVERSI, DA NON CONFONDERE. Se la quota incentivata sta sotto
    %  la soglia il vincolo e' NON BINDING, l'eccedenza e' nulla e nessun metodo
    %  puo' violarlo: e' un fatto della configurazione energetica, non dei
    %  meccanismi. Solo se e' BINDING ha senso chiedersi quale metodo assegni
    %  alle imprese piu' del consentito.
    %  ========================================================================

    % Energia immessa in rete: e' l'eccedenza dopo l'autoconsumo del
    % proprietario, cioe' esattamente cio' che il modello condivide o vende
    % (§2). Non e' la produzione lorda, che comprende anche il dietro-contatore.
    E_immessa_annual = shared_annual + sold_annual;

    % QUALE DELLE DUE SOGLIE. Il discrimine e' il cumulo con un contributo in
    % conto capitale, che la scheda gia' dichiara: [INVESTIMENTO].
    % contributo_conto_capitale_pct. Non serve una chiave nuova, e quel campo -
    % finora letto e validato ma mai usato - comincia da qui ad alimentare un
    % calcolo. Se e' a '?' si ripiega sul fattore F: l'Allegato 1 par. 3 lo fa
    % variare linearmente CON l'intensita' del contributo (0 senza contributo,
    % 0,50 al 40% di copertura), quindi F > 0 implica contributo presente. Se
    % nessuno dei due e' noto resta il regime base, soglia al 55%.
    if CFG.noto.investimento.contributo_conto_capitale_pct
        contoCapitale = CFG.investimento.contributo_conto_capitale_pct > 0;
    else
        contoCapitale = F_RIDUZIONE > 0;
    end

    SOG = premium_excess_threshold([metodi.phi], [metodi.nome], M.categoria, ...
                                   shared_annual, E_immessa_annual, ...
                                   struct('contoCapitale', contoCapitale, ...
                                          'playerNames',   userNames));


    %% ========================================================================
    %  3v) VAN, TIR E TEMPO DI RITORNO PER MEMBRO
    %
    %  Fin qui il modello si fermava al flusso di cassa ANNUO: [INVESTIMENTO] e
    %  [MEMBRI].quota_inv_EUR erano letti, validati e mai usati. Qui quel flusso
    %  viene attualizzato, e la domanda cambia - non piu' "quanto prende ciascuno
    %  quest'anno" ma "a chi conviene l'investimento".
    %
    %  IL PERIMETRO: L'INVESTIMENTO INTERO, NON LA SOLA CER
    %    La quota di incentivo phi_i da sola non e' il flusso dell'investimento.
    %    Chi installa un fotovoltaico lo fa per l'autoconsumo: la CER e' il modo
    %    di valorizzare l'ECCEDENZA, cioe' la parte che avanza. Addebitare a
    %    phi_i i 42.000 EUR di quota dell'industria di CER_2_5_0 significherebbe
    %    imputare all'adesione un investimento che compra i pannelli, e ottenere
    %    tempi di ritorno oltre la vita utile per impianti che rientrano in pochi
    %    anni.
    %
    %    Il flusso e' quindi:
    %      + risparmio in bolletta da autoconsumo dietro contatore
    %      + ricavo dalla vendita dell'energia immessa    (revSoldPerPlayer, §3:
    %        tutta l'immessa, condivisa compresa)
    %      + quota di incentivo CER                       (metodi(k).phi, §3b-3r)
    %      - OPEX degli impianti posseduti
    %      - rata del mutuo                               ([MEMBRI].mutuo_EUR_anno)
    %    e all'anno 0 l'esborso [MEMBRI].quota_inv_EUR.
    %
    %  IL RISPARMIO DA AUTOCONSUMO NON ESISTEVA
    %    costUser (§3a) e' calcolato sul carico LORDO: e' quanto spenderebbe il
    %    membro senza impianto e senza CER, ed e' giusto cosi' perche' serve da
    %    baseline agli indicatori di equita'. Ma allora il risparmio che il
    %    proprietario gia' incassa - l'energia che il suo impianto gli copre
    %    prima di offrire il resto alla comunita' - non compariva in nessuna
    %    variabile. E' loadUsers - loadForShare, per costruzione di
    %    load_cer_data.m, valutato al prezzo orario della tariffa che quel membro
    %    ha davvero in bolletta: lo stesso con cui §3a valuta la spesa, altrimenti
    %    risparmio e costo non sarebbero confrontabili.
    %
    %  SEDICI METODI, SEDICI VAN
    %    Il flusso dipende da come si ripartisce l'incentivo, quindi il VAN pure.
    %    Si calcolano tutte e sedici le colonne in una chiamata sola: e' il
    %    confronto della §3s portato dal ricavo annuo alla redditivita', ed e'
    %    li' che si vede se la scelta del metodo cambia la convenienza di
    %    qualcuno o solo la sua quota.
    %  ========================================================================

    % Senza le quote di investimento non c'e' niente da attualizzare. Non e' un
    % caso da riempire con un default: un VAN calcolato su un esborso inventato
    % e' peggio di nessun VAN, perche' ha l'aria di un risultato.
    if ~M.noto.quota_inv_EUR
        FIN  = struct([]);
        Tfin = table();
        fprintf(['\n=== Redditivita'' per membro: NON CALCOLATA ===\n' ...
                 '  [MEMBRI].quota_inv_EUR non e'' compilata in questa scheda.\n' ...
                 '  Senza l''esborso di ciascuno, VAN, TIR e tempo di ritorno\n' ...
                 '  non sono definiti: si compili la colonna per ottenerli.\n']);
    else
        % --- Risparmio da autoconsumo dietro contatore ---------------------------
        autocons = loadUsers - loadForShare;              % [N_HOURS x nUsers] [kWh/h]
        assert(all(autocons(:) >= -1e-9), ...
               ['Autoconsumo negativo: loadForShare dovrebbe essere il carico ' ...
                'RESIDUO, quindi mai superiore al carico lordo.']);

        risparmioAutocons = zeros(nUsers, 1);
        for u = 1:nUsers
            risparmioAutocons(u) = sum(priceByMod{iModUser(u)} .* autocons(:, u));
        end

        % --- OPEX per membro ------------------------------------------------------
        % Preferenza al dato di scheda; in mancanza, la sola quota VARIABILE degli
        % O&M, che e' proporzionale alla taglia e quindi attribuibile all'impianto.
        % om_fisso_EUR_anno resta fuori di proposito: viene da optimizer_PV.m, dove
        % descrive un progetto di taglia industriale, e cinquemila euro l'anno su una
        % famiglia da 12 kWp non sono un costo, sono un errore di scala.
        opexUser  = zeros(nUsers, 1);
        opexNoto  = ismember("opex_EUR_anno", string(CFG.impianti.Properties.VariableNames)) ...
                    && CFG.noto.impianti.opex_EUR_anno;
        for p = 1:height(CFG.impianti)
            iOwner = find(userNames == CFG.impianti.proprietario(p), 1);
            if isempty(iOwner), continue; end
            if opexNoto
                opexUser(iOwner) = opexUser(iOwner) + CFG.impianti.opex_EUR_anno(p);
            elseif CFG.noto.investimento.om_variabile_EUR_MWp_anno
                opexUser(iOwner) = opexUser(iOwner) + ...
                    CFG.investimento.om_variabile_EUR_MWp_anno * CFG.impianti.kWp(p) / 1000;
            end
        end

        % --- Flusso annuo, una colonna per metodo di ripartizione ----------------
        mutuoUser = M.mutuo_EUR_anno;
        mutuoUser(isnan(mutuoUser)) = 0;      % non dichiarato = nessuna rata

        baseAnnua = risparmioAutocons + revSoldPerPlayer - opexUser - mutuoUser;
        cfAnnual  = baseAnnua + [metodi.phi];         % [nUsers x nMetodi]

        capexUser = M.quota_inv_EUR;
        capexUser(isnan(capexUser)) = 0;

        optFin = opts_from_config(CFG.investimento, CFG.noto.investimento, [
                     "tasso_sconto",    "discountRate"
                     "vita_utile_anni", "lifetimeYears" ]);

        FIN = compute_financial_metrics(capexUser, cfAnnual, optFin);

        % --- Tabella: il metodo di riferimento in chiaro, gli altri per il VAN ---
        % Shapley fa da riferimento perche' e' il primo metodo della §3s e quello a
        % cui gli altri vengono confrontati per tutto il resto del progetto.
        % MAIN2, Fase 1: oltre 18 utenti l'Adaptive Sampling Shapley
        % sostituisce lo Shapley anche come riferimento (MAIN ripiegava sul
        % primo metodo della lista, cioe' il Variance Least Core).
        iRif    = find([metodi.nome] == "Shapley", 1);
        if isempty(iRif), iRif = find([metodi.nome] == "Adaptive Sampling Shapley", 1); end
        if isempty(iRif), iRif = 1; end
        nomeRif = metodi(iRif).nome;

        Tfin = table(userNames(:), capexUser, risparmioAutocons, revSoldPerPlayer, ...
                     metodi(iRif).phi, opexUser + mutuoUser, cfAnnual(:, iRif), ...
                     FIN.NPV(:, iRif), FIN.IRR(:, iRif), FIN.payback(:, iRif), ...
                     FIN.note(:, iRif), ...
                     'VariableNames', {'Giocatore', 'Investimento_E', ...
                                       'Risp_autocons_E', 'Vendita_E', ...
                                       char(matlab.lang.makeValidName( ...
                                        "Incentivo_" + nomeRif + "_E")), ...
                                       'OPEX_mutuo_E', 'Flusso_annuo_E', ...
                                       'VAN_E', 'TIR', 'Payback_anni', 'Nota'});

        fprintf('\n=== Redditivita'' per membro (%s, %d anni al %.1f%%) ===\n', ...
                nomeRif, FIN.lifetimeYears, 100*FIN.discountRate);
        fprintf(['  Perimetro: l''INVESTIMENTO, non la sola CER. Il flusso annuo somma il ' ...
                 'risparmio da\n  autoconsumo, la vendita dell''eccedenza e la quota di ' ...
                 'incentivo, meno OPEX e mutuo.\n' ...
                 '  TIR "NaN" e payback 0 su chi non ha investito non sono errori: ' ...
                 'vedi la colonna Nota.\n']);
        disp(Tfin);

        % Il VAN dei sedici metodi affiancati: dice se la scelta del meccanismo
        % sposta la CONVENIENZA di qualcuno o solo la sua quota.
        Tvan = array2table(FIN.NPV, 'VariableNames', cellstr([metodi.nome]), ...
                           'RowNames', cellstr(userNames));
        fprintf('\n=== VAN per membro e per metodo [EUR] ===\n');
        disp(Tvan);

        if ~isempty(FIN.assumptions)
            fprintf('\n  Ipotesi attive nel calcolo finanziario:\n');
            disp(FIN.assumptions);
        end

        if FIG.finanza
            plot_financial_metrics(Tfin, FIN, metodi, nomeRif, metodi(iRif).phi);
        end

    end


    %% ========================================================================
    %  4) COSTO ENERGIA DA RETE (PUN 2025)
    %  Costo annuo di approvvigionamento per ogni utente e per ogni modalita'
    %  tariffaria, calcolato in §3a. I profili prezzo del 2025 condividono la
    %  griglia canonica.
    %  ========================================================================

    Tcost = array2table(costMat, ...
            'VariableNames', cellstr(Modalita), ...
            'RowNames', cellstr(userNames));
    Tcost{'COMUNITA', :} = sum(costMat, 1);      % riga con il totale comunita'

    % Le tre colonne sono il confronto; queste due dicono quale vale davvero.
    % La spesa annua non e' un dato della scheda: si ottiene incrociando la
    % tariffa dichiarata dal membro con il suo profilo di carico orario.
    Tcost.Tariffa   = [M.tariffa; "-"];
    Tcost.Effettivo = [costUser;  sum(costUser)];

    fprintf('\n=== Costo annuo energia da rete (PUN 2025) [€] ===\n');
    fprintf(['  Le prime tre colonne confrontano le modalita'' tariffarie; ' ...
             '"Effettivo" e'' la spesa\n  con la tariffa che ciascun membro ha ' ...
             'davvero ([MEMBRI].tariffa nella scheda).\n']);
    disp(Tcost);


    %% ========================================================================
    %  5) VISUALIZZAZIONE
    %
    %  Le tre figure "d'insieme" (mensili, PV vs domanda, profili tipo) sono
    %  quelle storiche. Le tre nuove guardano la stessa energia da tre angoli
    %  che gli aggregati mensili e le medie giornaliere non possono dare:
    %  l'ORA in cui la CER condivide, la DURATA delle grandezze in gioco, e il
    %  PREZZO a cui quell'energia viene incentivata.
    %  ========================================================================

    if FIG.energia
        plot_cer_energy(meseNomi, shared_monthly, shared_annual, ...
                        rev_shared_monthly, rev_sold_monthly, rev_tot_annual);

        plot_pv_vs_demand(gen_24x365, demand_24x365, shared_24x365, N_DAYS);

        % --- Ore sature: quelle in cui la chiave di ripartizione non conta ---
        % Stessa espressione di fairness_indicators_lem, ed e' il punto: se le
        % due divergessero, la mappa direbbe una cosa e il numero stampato in
        % §3t un'altra. L'assert lega la figura a quel numero invece di
        % lasciarle libere di scollarsi in silenzio.
        oreSature = shared > 0 & genPVSurplus >= loadTotalForShare;
        assert(sum(oreSature) == FIND{1}.nSaturatedHours, ...
               ['Mappa oraria: la maschera di saturazione non coincide con quella ' ...
                'degli indici di equita'' (§3t)']);

        % Tre stati per ora: 0 nessuna condivisione, 1 contendibile, 2 satura.
        statoOra = zeros(N_HOURS, 1);
        statoOra(shared > 0)  = 1;
        statoOra(oreSature)   = 2;

        plot_hourly_map(shared_24x365, sold_24x365, reshape(statoOra, 24, N_DAYS), ...
                        FIND{1}.contendibleShare, ANNO);

        plot_duration_curves(genPVSurplus, loadTotalForShare, shared, sold);

        plot_incentive_price(tGrid, Pz_h, P_CER_h, shared, meseNomi);
    end

    if FIG.profili
        plot_load_profiles(tGrid, loadUsers, userNames, ANNO);
    end


    %% ====================================================================
    %  6) RISULTATI DI QUESTA CER
    %
    %  L'ultima cosa del giro. Quello che serve dopo il ciclo va messo via
    %  adesso, perche' il clearvars del giro successivo cancella tutto il
    %  resto. Le tabelle si portano dietro i nomi dei membri, quindi restano
    %  leggibili anche accanto a CER di taglia diversa.
    %  ====================================================================

    RESULTS(iCER).scheda         = SCHEDA;
    RESULTS(iCER).nome           = CFG.cer.nome;
    RESULTS(iCER).nUsers         = nUsers;
    RESULTS(iCER).userNames      = userNames;
    RESULTS(iCER).Tcmp           = Tcmp;
    RESULTS(iCER).Tfair          = Tfair;
    RESULTS(iCER).Tfin           = Tfin;   % vuota se quota_inv_EUR non e' nota
    RESULTS(iCER).metodi         = metodi;
    RESULTS(iCER).soglia         = SOG;
    RESULTS(iCER).shared_annual  = shared_annual;
    RESULTS(iCER).sold_annual    = sold_annual;
    RESULTS(iCER).rev_tot_annual = rev_tot_annual;
    RESULTS(iCER).CFG            = CFG;

    % Il livello PA (0..3) e la maschera dei membri PA, allineata a userNames:
    % servono all'analisi un livello alla volta e al confronto con / senza PA.
    % L'etichetta distingue le varianti omonime (CER_5_5_0 esiste in ogni
    % livello): e' il nome della comunita' nelle stampe e nelle cartelle delle
    % figure, mentre le tabelle continuano a usare il nome base della scheda.
    RESULTS(iCER).etichetta      = INFO_SCHEDE.Etichetta(iCER);
    RESULTS(iCER).nPA            = nPA;
    RESULTS(iCER).isPA           = isPA;
    RESULTS(iCER).nND            = nND;      % imprese (asse MAIN2_IND)
    RESULTS(iCER).isND           = isND;
    RESULTS(iCER).livello        = livello;  % 10*nND + nPA: il gruppo della §7

    % Serviti dal confronto fra CER della §7, e non ricavabili da quello che
    % c'e' gia': v(N) e' il montepremi in palio (il resto del ricavo e'
    % vendita, che sta fuori dal gioco), la frazione contendibile dice quanto
    % la scelta del metodo conti davvero, e isProsumer e' l'unico modo di
    % sommare le quote per categoria quando i membri cambiano da una CER
    % all'altra.
    RESULTS(iCER).vGrand           = ES.vGrand;
    RESULTS(iCER).contendibleShare = FIND{1}.contendibleShare;
    RESULTS(iCER).isProsumer       = FIND{1}.isProsumer;

    % Le due strutture della forza incentivante per intero, non solo le colonne
    % gia' finite in Tfair: portano .beta, che e' l'unica grandezza della
    % famiglia confrontabile FRA comunita' (IS ha un denominatore specifico della
    % configurazione), e la virtuosita' per membro, senza cui la colonna non si
    % puo' spiegare a chi legge.
    RESULTS(iCER).forza      = FZ;
    RESULTS(iCER).forzaLorda = FZl;

    % --- L'asse di composizione, e il terzo criterio della domanda -----------
    % La penetrazione si prende dalla SCHEDA e non dal nome del file: il nome e'
    % un'etichetta, mentre questo campo e' validato riga per riga contro la
    % tabella dei membri da valida_riepilogo (tolleranza 0.5 punti). E' anche
    % l'unico modo di ordinare le comunita' senza dipendere dall'ordinamento
    % LESSICOGRAFICO delle schede della §0, che con schede a una cifra mette le
    % comunita' in ordine di penetrazione DECRESCENTE.
    RESULTS(iCER).penetrazione = CFG.riepilogo.penetrazione_prosumer_pct;

    % Il VAN di TUTTI e sedici i metodi, non solo quello di riferimento che
    % finisce in Tfin. Senza, la "sostenibilita' economica della partecipazione"
    % - il terzo criterio della domanda di ricerca - non e' confrontabile fra
    % metodi: si vedeva una volta a schermo come Tvan e spariva. Vuoto quando la
    % scheda non compila quota_inv_EUR, che e' il caso in cui Tfin e' vuota.
    if isempty(FIN)
        RESULTS(iCER).NPV = [];
    else
        RESULTS(iCER).NPV = FIN.NPV;
    end

    % MAIN2, Fase 1: Shapley esatto / Adaptive Sampling Shapley di questa CER
    RESULTS(iCER).fase1 = FASE1REC;

    % Il tempo dell'ANALISI, letto prima di salvare le figure: sono due lavori
    % di natura diversa e conviene tenerli separati. Il calcolo e' quello che
    % non si puo' evitare; l'export delle figure e' un servizio, si spegne con
    % un flag, ed e' spesso il piu' lento dei due - un PDF vettoriale con
    % migliaia di punti costa piu' di un'intera ripartizione. Sommarli darebbe
    % un numero solo, da cui non si capisce cosa valga la pena di togliere.
    tempoAnalisi = toc(T_CER);

    % --- Le figure di questa CER su file -------------------------------------
    % Una cartella per scheda, cosi' i nomi delle figure non collidono fra
    % comunita'. Chiudere le finestre e' anche cio' che fa partire pulito il
    % giro successivo: MAIN.m fa close all una volta sola, in testa.
    if FIG.esporta
        etichetta = RESULTS(iCER).etichetta;     % PA2/CER_5_5_0: niente collisioni
        fprintf('\n=== Figure di %s ===\n', etichetta);
        save_figures(fullfile(FIG.cartella, etichetta), ...
                     struct('chiudi', FIG.chiudi));
    end

    RESULTS(iCER).tempo_analisi_s = tempoAnalisi;
    RESULTS(iCER).tempo_figure_s  = toc(T_CER) - tempoAnalisi;

    fprintf('\n=== Tempi di %s ===\n', CFG.cer.nome);
    fprintf('  %-25s: %s\n', 'Analisi',  format_duration(RESULTS(iCER).tempo_analisi_s));
    fprintf('  %-25s: %s\n', 'Figure',   format_duration(RESULTS(iCER).tempo_figure_s));
    fprintf('  %-25s: %s\n', 'Totale CER', format_duration(toc(T_CER)));

    % Checkpoint: RESULTS fino a questa comunita' compresa (vedi §0).
    save(FILE_CHECKPOINT, 'RESULTS');

end


% --- L'analisi fra comunita' si fa UN LIVELLO PA ALLA VOLTA ---------------------
%  Le funzioni di §7a-§7c identificano le comunita' dal nome base della scheda
%  (CER_5_5_0), che si ripete in ogni livello PA: su RESULTS mescolato
%  ranking_grid si ferma (stessa taglia, stessa penetrazione) e le tabelle non
%  saprebbero dire di quale livello parlano. Il corpo del ciclo qui sotto e' percio'
%  l'analisi di sempre (§7, §7a, §7b, §7c), applicata al sottoinsieme di un livello:
%  dentro il ciclo RESULTS e' quel sottoinsieme, RESULTS_TUTTE tiene tutto.
%
%    livello 0   percorsi di uscita di sempre: <tabelle>/{confronto,fase1,sintesi},
%                figure e Fase 1 (Shapley contro Adaptive Sampling) comprese
%    livello k   <tabelle>/PAk/{confronto,sintesi}; niente figure e niente Fase 1,
%                che e' una verifica dei metodi e non dipende dalla composizione
%                (con MAIN2_IND anche <tabelle>/ND1/, <tabelle>/ND2_PA1/, ...)
%
%  Il livello e' il codice 10*imprese + PA (etichetta_livello), non il solo
%  numero di PA: una scheda con imprese e senza PA non e' una scheda del livello 0.
%  Senza imprese i due coincidono e il run e' quello di sempre.
%  Il confronto fra i livelli, cioe' "con / senza PA" e "con / senza imprese",
%  viene dopo (§7d).
RESULTS_TUTTE = RESULTS;
LIVELLI       = unique([RESULTS_TUTTE.livello]);
CSV_BASE      = CSV;
FIG_BASE      = FIG;
LIV = struct('livello', {}, 'idx', {}, 'cartella', {}, 'AGR', {}, 'GRID', {}, ...
             'REV', {}, 'SINT', {}, 'PERD', {}, 'CLUS', {}, 'SENS', {});

for lv = LIVELLI

    idxLivello = find([RESULTS_TUTTE.livello] == lv);
    RESULTS    = RESULTS_TUTTE(idxLivello);

    CSV.cartella = CSV_BASE.cartella;
    FIG          = FIG_BASE;
    if lv > 0
        CSV.cartella     = fullfile(CSV_BASE.cartella, etichetta_livello(lv));
        FIG.confrontoCER = false;
    end

    % Niente puo' sopravvivere dal livello precedente: con una comunita' sola
    % questi restano vuoti, e un valore vecchio finirebbe attribuito al livello sbagliato.
    F1 = [];  GRID = [];  SINT = [];  PERD = [];  CLUS = [];  SENS = [];

    fprintf('\n\n########################################################################\n');
    fprintf('#  ANALISI FRA COMUNITA'' - LIVELLO %s (%d comunita'')\n', ...
            etichetta_livello(lv), numel(RESULTS));
    fprintf('########################################################################\n');

    %% ========================================================================
    %  7) CONFRONTO FRA LE COMUNITA' ANALIZZATE
    %
    %  Dentro il ciclo una CER non puo' vedere le altre: il clearvars di ogni giro
    %  azzera tutto, ed e' voluto. Qui invece RESULTS le ha tutte, e si puo'
    %  finalmente chiedere cosa cambi al cambiare della comunita' - quanto pesa un
    %  prosumer in piu' sul bilancio, sul montepremi in palio e sulle quote che
    %  ciascun modello assegna.
    %
    %  Si confrontano solo grandezze di comunita' e grandezze NORMALIZZATE: le CER
    %  hanno un numero di membri diverso, e "il terzo utente" non e' la stessa
    %  persona in due schede diverse.
    %  ========================================================================

    if FIG.confrontoCER && numel(RESULTS) > 1
        plot_cer_comparison_main2(RESULTS);   % MAIN2: copia senza Jain

        % Il Gini su tre assi: comunita' x metodo x indice. Il pannello (d) del
        % grafico qui sopra riassume in un numero per CER quanto la scelta del
        % metodo sposti il Gini; questo tiene tutte le coppie e mostra anche QUALE
        % metodo faccia cosa, e se l'ordine fra i metodi regga al cambio di
        % comunita'.
        plot_gini_3d(RESULTS);

        if FIG.esporta
            fprintf('\n=== Figure di confronto fra CER ===\n');
            save_figures(fullfile(FIG.cartella, "confronto"), ...
                         struct('chiudi', FIG.chiudi));
        end

    end


    %% ========================================================================
    %  7b) ACCORDO FRA INDICATORI E INVERSIONI DI GRADUATORIA
    %
    %  Le due clausole finali della domanda di ricerca (§2.6 della tesi): "to what
    %  extent do different fairness indicators agree in evaluating them; and to what
    %  extent does this ranking depend on the composition of the community".
    %
    %  Fin qui il progetto rispondeva a entrambe con delle FIGURE. Il README §7.0
    %  racconta il caso piu' netto - l'Equal Split primo su EI e Gini e ultimo sulla
    %  stabilita', il Nucleolo l'opposto - plot_fairness_tradeoff lo rende geometrico
    %  e plot_gini_3d mostra se l'ordine fra i metodi regga al cambio di comunita'.
    %  Ma sono racconto e figura: quanto due indicatori concordino, e dove due metodi
    %  si scambino di posto, andava ricostruito a occhio. Qui si estrae.
    %
    %  NON STA DIETRO A FIG. E' analisi, non presentazione, e la §8 fa gia' quella
    %  distinzione ("il calcolo e' quello che serve, l'export delle figure e' un
    %  servizio"). Con FIG.esporta spento un blocco messo dentro if FIG.confrontoCER
    %  non girerebbe mai. Solo la SCRITTURA e' condizionata, e al suo flag.
    %
    %  L'ORDINE DELLE COMUNITA' NON E' QUELLO DI RESULTS. La §0 ordina le schede in
    %  modo lessicografico, che con schede a una cifra le mette in penetrazione
    %  DECRESCENTE: extract_ranking_reversals riordina per penetrazione crescente
    %  leggendola dal [RIEPILOGO], che load_cer_input valida contro la tabella membri.
    %  ========================================================================

    %% ========================================================================
    %  7a) MAIN2 - FASE 1: SHAPLEY ESATTO E ADAPTIVE SAMPLING SHAPLEY
    %
    %  Due set di risultati distinti, uno per regime:
    %    <= 18 utenti  Shapley esatto e Adaptive Sampling Shapley affiancati,
    %                  con lo scarto del secondo dal primo
    %    >  18 utenti  il solo Adaptive Sampling Shapley, che sostituisce lo
    %                  Shapley esatto non calcolabile
    %  Tabelle e figure si scrivono sempre: sono il risultato della fase, non un
    %  servizio di presentazione. Nomi di file e titoli dichiarano il regime.
    %  ========================================================================

    if lv == 0
        F1 = fase1_shapley_vs_as(RESULTS, struct( ...
                'cartellaTabelle', fullfile(CSV.cartella, "fase1"), ...
                'cartellaFigure',  fullfile(FIG.cartella, "fase1")));
    end

    % --- Cosa entra nell'analisi (revisione del 13/10/2026, README §7.6) -------
    % METODI. L'Adaptive Sampling Shapley approssima lo Shapley con uno scarto
    % dell'1% circa: dove lo Shapley esatto c'e' in TUTTE le comunita' lo
    % duplicherebbe, raddoppiando coppie, pareggi e presenze sul fronte. Esce da
    % tau, inversioni, vincitori e Pareto e resta in Tfair. Sopra i 18 membri lo
    % Shapley esatto non c'e', e l'AS resta come suo sostituto.
    % INDICATORI. Restano in Tfair come diagnostica, ma non sono criteri:
    %   QuoteNulle               discrimina i metodi in 1 comunita' su 20
    %   ForzaIncentivante_lordo  denominatore quasi nullo sui profili lordi:
    %                            valori fino a +-13 e inversioni nell'82% delle
    %                            serie; come controllo resta il coseno lordo
    %   EccessoMax_pct_vN        dentro una comunita' ordina come EccessoMax_EUR
    haShapleyOvunque = all(arrayfun(@(r) any([r.metodi.nome] == "Shapley"), RESULTS));
    if haShapleyOvunque
        ESCLUSI_METODI = "Adaptive Sampling Shapley";
    else
        ESCLUSI_METODI = strings(0, 1);
    end
    ESCLUSI_INDICATORI = ["QuoteNulle", "ForzaIncentivante_lordo", "EccessoMax_pct_vN"];
    testoEsclusi = "(nessuno)";
    if ~isempty(ESCLUSI_METODI), testoEsclusi = strjoin(ESCLUSI_METODI, ', '); end
    fprintf('\n  Fuori dall''analisi - metodi: %s; indicatori: %s\n', ...
            testoEsclusi, strjoin(ESCLUSI_INDICATORI, ', '));

    AGR = compute_indicator_agreement(RESULTS, struct( ...
              'escludiMetodi', ESCLUSI_METODI, 'escludiIndicatori', ESCLUSI_INDICATORI));

    % --- L'ancora esatta: EI_orig = 1 - Gini ---------------------------------
    % fairness_indicators_lem calcola eiOrig = 1 - gini sullo STESSO vettore di
    % risparmi, quindi dopo l'orientamento il tau fra i due deve valere +1 esatto, e
    % puo' valerlo perche' le strutture di pareggio sono identiche per costruzione.
    % Un singolo assert che esercita insieme la tabella dei versi, la regola dei
    % pareggi e l'implementazione del tau-b: se cade, l'orientamento e' sbagliato e
    % la tabella delle inversioni direbbe il contrario del vero.
    iEI   = find(AGR.indicators == "EI_orig", 1);
    iGini = find(AGR.indicators == "Gini",    1);
    for c = 1:numel(AGR.schede)
        if AGR.discrimina(iEI, c) && AGR.discrimina(iGini, c)
            assert(abs(AGR.tau(iEI, iGini, c) - 1) < 1e-12, ...
                   'Accordo fra indicatori: tau(EI_orig, Gini) diverso da +1 su %s', ...
                   AGR.schede(c));
        end
        % Simmetria e diagonale unitaria: la matrice deve restare una matrice di
        % correlazione anche dove qualche indicatore non ordina niente.
        M = AGR.tau(:, :, c);
        assert(isequaln(M, M.'), ...
               'Accordo fra indicatori: matrice non simmetrica su %s', AGR.schede(c));
        assert(all(abs(diag(M) - 1) < 1e-12), ...
               'Accordo fra indicatori: diagonale diversa da 1 su %s', AGR.schede(c));
        assert(all(abs(M(~isnan(M))) <= 1 + 1e-12), ...
               'Accordo fra indicatori: un tau e'' uscito da [-1,1] su %s', AGR.schede(c));
    end

    % --- MAIN2, Fase 5: soglia di rilevanza pratica ---------------------------
    % Due metodi sono A PARI su un indicatore se distano meno della soglia di
    % rilevanza: una differenza piu' piccola non cambia in modo apprezzabile la
    % convenienza di nessuno. Indicatori in euro annui (EccessoMax_EUR): 5% di
    % v(N). Tutti gli altri: 10% dell'escursione fra i metodi della comunita'.
    % Prima la tolleranza era solo numerica (indicator_tie_tol.m) e la soglia
    % valeva per il solo EccessoMax_EUR. Dettagli: help apply_relevance_threshold.
    %
    % Agisce su cio' che legge AGR.tolTie, cioe' inversioni di graduatoria
    % (extract_ranking_reversals) e vincitori della griglia (ranking_grid). NON
    % sul tau di Kendall, gia' calcolato dentro compute_indicator_agreement con
    % la tolleranza numerica.
    SOGLIA_RILEVANZA = 0.05;                       % frazione di v(N), indicatori in euro
    SOGLIA_ESCURSIONE = 0.10;                      % frazione dell'escursione, gli altri
    AGR = apply_relevance_threshold(AGR, [RESULTS.vGrand], struct( ...
              'fracVN', SOGLIA_RILEVANZA, 'fracEscursione', SOGLIA_ESCURSIONE));
    fprintf('\n  Soglia di rilevanza: %.0f%% di v(N) sugli indicatori in euro (%s), %.0f%% dell''escursione sugli altri\n', ...
            100 * SOGLIA_RILEVANZA, strjoin(AGR.indicators(AGR.regolaSoglia == "vN"), ', '), 100 * SOGLIA_ESCURSIONE);

    if numel(RESULTS) > 1
        % Con piu' taglie la penetrazione si ripete (50% a 8, 10, 18, 20 membri) e
        % un asse unico non e' ordinabile: la griglia taglia x penetrazione si legge
        % un fattore alla volta, con l'altro fermo. Con una taglia sola resta lo
        % sweep di penetrazione, cioe' la scansione di sempre.
        GRID = ranking_grid(AGR, RESULTS);
        REV  = reversals_by_axis(AGR, GRID);

        if FIG.confrontoCER
            plot_ranking_grid(GRID);
            if FIG.esporta
                save_figures(fullfile(FIG.cartella, "confronto"), ...
                             struct('chiudi', FIG.chiudi));
            end
        end

        % Il dettaglio e il sommario devono contare la stessa cosa: sono due viste
        % della stessa scansione, e uno scarto vorrebbe dire che una delle due perde
        % righe.
        assert(height(REV.inversioni) == sum(REV.sommario.nInversioni), ...
               'Inversioni: il dettaglio e il sommario non contano lo stesso numero');

        % La penetrazione DICHIARATA nella scheda contro quella CONTATA dai profili:
        % la prima e' un dato di configurazione, la seconda viene dal fatto che un
        % membro porti o no generazione nel gioco. Se divergono, l'asse su cui si
        % misura la dipendenza dalla composizione non e' quello che si crede.
        contata = 100 * arrayfun(@(r) sum(r.isProsumer)/r.nUsers, RESULTS);
        assert(max(abs(AGR.penetrazione - contata)) <= 0.5, ...
               'Inversioni: penetrazione dichiarata e contata divergono di piu'' di 0.5 punti');

        % MAIN2: l'avviso sul pavimento 1/n di Jain e MinMax non serve piu', perche'
        % entrambi sono fuori da Tfair.
    else
        GRID = [];
        REV  = struct('inversioni', table(), 'sommario', table(), 'perSweep', table());
        fprintf('\n  Una sola comunita'': le inversioni non sono definite.\n');
    end

    if CSV.esporta
        cartellaCSV = fullfile(CSV.cartella, "confronto");
        fprintf('\n=== Tabelle di confronto su file ===\n');
        daScrivere = struct( ...
            'accordo_indicatori', AGR.table, ...
            'orientamenti',       AGR.orientation);
        if numel(RESULTS) > 1
            daScrivere.inversioni_di_graduatoria = REV.inversioni;
            daScrivere.inversioni_sommario       = REV.sommario;
            daScrivere.inversioni_per_sweep      = REV.perSweep;
            daScrivere.griglia_vincitori         = GRID.table;
            daScrivere.griglia_interazione       = GRID.interazione;
        end
        save_tables(cartellaCSV, daScrivere);
    end

    %% ========================================================================
    %  7c) SINTESI: ACCORDO PER FASCIA E TAGLIA, FRONTE DI PARETO, QUOTE AI PROSUMER
    %
    %  Le tabelle di §7b sono in formato lungo e rispondono alla domanda di ricerca
    %  solo dopo una rilettura. Queste tre la riassumono: come cambia il tau-b fra
    %  indicatori con la penetrazione e con la taglia, quali metodi restano non
    %  dominati guardando piu' criteri insieme (con la stessa soglia di rilevanza
    %  delle inversioni), quanto premio va ai prosumer rispetto alla loro quota di
    %  membri. Dettagli: help sintesi_risultati. Si scrive sotto CSV.cartella/sintesi.
    %  ========================================================================

    if numel(RESULTS) > 1
        cartellaSintesi = "";
        if CSV.esporta, cartellaSintesi = fullfile(CSV.cartella, "sintesi"); end
        fprintf('\n=== Sintesi dei risultati ===\n');
        % escludiMetodi vuoto: l'AS e' gia' escluso a monte (§7b), e solo dove lo
        % Shapley esatto c'e'; sopra i 18 membri deve restare sul fronte.
        SINT = sintesi_risultati(RESULTS, AGR, struct('cartella', cartellaSintesi, ...
                                                      'escludiMetodi', strings(0, 1)));

        % --- Punti (ii) e (iii) della domanda (revisione 13/10/2026) --------------
        % (ii) QUANTO costa un criterio in termini di un altro: il rimpianto di
        %      ogni metodo e la perdita su B di chi vince su A (help tradeoff_losses).
        % (iii) QUALI indicatori bastano: gruppi di indicatori che ordinano i metodi
        %      allo stesso modo, un rappresentante per gruppo, e due prove che il
        %      sottoinsieme basti (help indicator_clusters).
        PERD = tradeoff_losses(AGR, RESULTS);
        CLUS = indicator_clusters(AGR);

        % Sensibilita' alla soglia di rilevanza (0, 5, 10, 20% dell'escursione,
        % con la meta' in % di v(N) sugli indicatori in euro): stessi RESULTS e
        % stesse esclusioni di §7b, soglia diversa. Vedi help sensibilita_soglia.
        SENS = sensibilita_soglia(RESULTS, struct( ...
                   'escludiMetodi', ESCLUSI_METODI, 'escludiIndicatori', ESCLUSI_INDICATORI));
        fprintf('\n=== Sensibilita'' alla soglia di rilevanza (quota di coppie invertite) ===\n');
        for s = unique(SENS.perSweep.FracEscursione).'
            q = SENS.perSweep.QuotaInvertite(SENS.perSweep.FracEscursione == s & ...
                                             SENS.perSweep.Sweep == "penetrazione");
            fprintf('  soglia %4.1f%% dell''escursione: penetrazione %3.0f%% - %3.0f%%\n', ...
                    100 * s, 100 * min(q), 100 * max(q));
        end

        fprintf('\n=== Sottoinsieme minimo di indicatori (tau medio >= 0.5) ===\n');
        gP = CLUS.gruppi(CLUS.gruppi.TaglioTau == 0.5, :);
        for g = 1:height(gP)
            fprintf('  %-26s <- %s\n', gP.Rappresentante(g), gP.Indicatori(g));
        end
        fprintf('  Concordanza delle coppie con il rappresentante: minima %.3f\n', ...
                min(CLUS.sufficienza.ConcordanzaCoppie(CLUS.sufficienza.TaglioTau == 0.5)));
        fprintf('  Fronte di Pareto uguale con i soli rappresentanti: %d comunita'' su %d\n', ...
                nnz(CLUS.pareto.Coincidono), height(CLUS.pareto));
        if ~isempty(CLUS.esclusi)
            fprintf('  Non ammessi (discriminano in poche comunita''): %s\n', strjoin(CLUS.esclusi, ', '));
        end

        if CSV.esporta
            save_tables(cartellaSintesi, struct( ...
                'rimpianto_per_comunita', PERD.rimpianto, ...
                'rimpianto_medio',        PERD.rimpiantoMedio, ...
                'perdite_tradeoff',       PERD.perdite, ...
                'perdite_tradeoff_fascia', PERD.perditeFascia, ...
                'perdite_dettaglio',      PERD.perditeDettaglio, ...
                'cluster_fusioni',        CLUS.fusioni, ...
                'cluster_gruppi',         CLUS.gruppi, ...
                'cluster_sufficienza',    CLUS.sufficienza, ...
                'cluster_pareto',         CLUS.pareto, ...
                'sensibilita_soglia_sweep',     SENS.perSweep, ...
                'sensibilita_soglia_vincitori', SENS.vincitori));
        end
    end

    % Tutto cio' che il confronto fra livelli (§7d) deve poter rileggere: gli
    % indici delle comunita' di questo livello dentro RESULTS_TUTTE, e le
    % strutture di analisi. AGR porta i punteggi orientati e le tolleranze di pareggio.
    LIV(end+1) = struct('livello', lv, 'idx', idxLivello, 'cartella', CSV.cartella, ...
                        'AGR', AGR, 'GRID', GRID, 'REV', REV, 'SINT', SINT, ...
                        'PERD', PERD, 'CLUS', CLUS, 'SENS', SENS); %#ok<SAGROW>

end

RESULTS = RESULTS_TUTTE;
CSV     = CSV_BASE;
FIG     = FIG_BASE;


%% ========================================================================
%  7d) LA PRESENZA DI PA CAMBIA LA GRADUATORIA?
%
%  La parte "composizione per categoria" della domanda di ricerca. Per ogni
%  scheda presente a livello 0 e a un livello con PA (stesso N, stessi C e P:
%  cambia solo CHI sono i prosumer) si mettono a fianco i punteggi orientati e le
%  tolleranze di pareggio che §7b ha gia' calcolato per ciascun livello, e si
%  chiede: quali coppie di metodi si scambiano di posto, cambia il vincitore,
%  quanto va ai membri PA, reggono i trade-off e il sottoinsieme minimo.
%  Niente viene ricalcolato: stessa soglia di rilevanza delle inversioni lungo
%  penetrazione e taglia, quindi i numeri sono confrontabili con quelli. Dettagli
%  e definizioni: help confronto_pa. Tabelle in <tabelle>/confronto_PA/.
%  Con MAIN2_IND lo stesso confronto vale per i livelli con imprese (ND1,
%  ND2_PA1, ...): ogni livello si mette a fianco del livello 0 omonimo, e c'e'
%  in piu' la scansione lungo l'asse delle imprese PA0 > ND1 > ND2 > ND3.
%  ========================================================================

cartellaPA = "";
if CSV.esporta, cartellaPA = fullfile(CSV.cartella, "confronto_PA"); end
C_PA = confronto_pa(RESULTS, LIV, struct('cartella', cartellaPA));

%% ========================================================================
%  8) TEMPO DI ESECUZIONE
%
%  Il conto si chiude qui, e si chiude DAVVERO: la somma dei tempi per
%  comunita' piu' il confronto della §7 deve dare il totale, senza un residuo
%  non spiegato. E' anche il modo di accorgersi se qualcosa sta costando dove
%  non ce lo si aspetta.
%
%  Analisi e figure restano separate perche' si governano in modo diverso: il
%  calcolo e' quello che serve, l'export delle figure si spegne con FIG.esporta
%  e i grafici di dettaglio con FIG.dettaglio. Sapere quale delle due voci pesa
%  e' l'unico modo per decidere cosa togliere quando l'esecuzione e' lenta.
%  ========================================================================

% I tempi per comunita' sono quelli di TUTTE le comunita' (RESULTS_TUTTE: tutti i
% livelli PA, comprese quelle fatte da una sessione precedente e riprese dal
% checkpoint). Il cronometro T_TOT invece misura solo questa sessione: il
% confronto fra CER si ricava quindi sulla sola parte di questa sessione, e il
% totale e' il lavoro di tutte le sessioni. Senza ripresa PRIMO vale 1 e i due
% conti coincidono con quello di sempre.
tempoAnalisiTot = sum([RESULTS_TUTTE.tempo_analisi_s]);
tempoFigureTot  = sum([RESULTS_TUTTE.tempo_figure_s]);
inSessione      = PRIMO:N_CER;
tempoSessione   = toc(T_TOT);

% Quello che resta e' la §7 e la §7b (confronto fra CER, accordo fra indicatori,
% inversioni di graduatoria e relativi export): non appartengono a nessuna
% comunita' e non hanno un cronometro proprio, ma vanno dichiarati lo stesso,
% altrimenti il totale non tornerebbe e non si capirebbe perche'. La voce e'
% quindi piu' larga di quanto il nome "confronto CER" suggerisca.
tempoConfronto = tempoSessione - sum([RESULTS_TUTTE(inSessione).tempo_analisi_s]) ...
                               - sum([RESULTS_TUTTE(inSessione).tempo_figure_s]);
tempoTotale    = tempoAnalisiTot + tempoFigureTot + tempoConfronto;

fprintf('\n\n=== Tempo di esecuzione ===\n');
for c = 1:N_CER
    fprintf('  %-22s  analisi %10s   figure %10s\n', RESULTS_TUTTE(c).etichetta, ...
            format_duration(RESULTS_TUTTE(c).tempo_analisi_s), ...
            format_duration(RESULTS_TUTTE(c).tempo_figure_s));
end
% Solo ASCII nelle stringhe STAMPATE: il paragrafo e l'euro esistono nei
% commenti di questo file, ma passando dallo stdout di MATLAB in modalita'
% batch escono corrotti, e un riepilogo di tempi illeggibile e' peggio che uno
% senza simboli.
fprintf('  %-22s  %s\n', '-- somma analisi',   format_duration(tempoAnalisiTot));
fprintf('  %-22s  %s\n', '-- somma figure',    format_duration(tempoFigureTot));
fprintf('  %-22s  %s\n', '-- confronto CER',   format_duration(tempoConfronto));
fprintf('  %-22s  %s\n', 'TOTALE',             format_duration(tempoTotale));

fprintf('\n=== Analizzate %d CER in %s. I risultati sono in RESULTS. ===\n', ...
        N_CER, format_duration(tempoTotale));
