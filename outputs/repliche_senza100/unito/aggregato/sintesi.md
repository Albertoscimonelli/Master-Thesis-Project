# Repliche dei partecipanti, blocco unito

Repliche analizzate: 20 (r01, r02, r03, r04, r05, r06, r07, r08, r09, r10, r11, r12, r13, r14, r15, r16, r17, r18, r19, r20). r00 (persone sole) non entra nei risultati.

Regola di lettura: una conclusione **regge** se vale in almeno il 75% delle repliche (15/20, test del segno a due code p = 0,041), **si inverte** se vale in al piu' il 25%, altrimenti **dipende dai partecipanti**. **Forte**: almeno il 85% (17/20). Fra parentesi l'intervallo esatto di Clopper-Pearson al 95%; per le mediane, fra quadre, l'intervallo al 95% delle statistiche d'ordine.

## Il numero di repliche basta?

| Tipo di conclusione | Conclusioni | Reggono | Forti | Dipendono | Si invertono | Meta' concordi | Bootstrap: stesso verdetto (mediana) |
|---|---|---|---|---|---|---|---|
| tau | 79 | 76 | 76 | 3 | 0 | 78/79 | 100% |
| vincitore | 168 | 166 | 163 | 2 | 0 | 163/168 | 100% |
| capovolgimento | 2 | 2 | 2 | 0 | 0 | 2/2 | 100% |
| soglia | 1 | 1 | 1 | 0 | 0 | 1/1 | 100% |
| **tutte** | 250 | 245 | 242 | 5 | 0 | 244/250 | 100% |

## Capovolgimento con la penetrazione e soglia regolatoria

| Conclusione | Repliche | Verdetto | Meta' concordi |
|---|---|---|---|
| tau(Gini, IS) scende di almeno 0,3 dalla fascia 1 alla 3 | 20/20 (83%-100%) | regge (forte) | si |
| tau(FI, IS) negativo in fascia 1 e positivo in fascia 3 | 20/20 (83%-100%) | regge (forte) | si |
| nessuna comunita' con imprese sopra il 55% | 20/20 (83%-100%) | regge (forte) | si |

## Chi vince (livello base: quota delle celle in cui il metodo e' fra i primi, pari compresi)

| Indicatore | Primi tre metodi, tutte le celle di tutte le repliche |
|---|---|
| Gini | Equal Split 100%, Cascading Tree 5% |
| FairnessIndex | Variance Least Core 100%, Shapley 35%, Proportional to Consumption 12% |
| Sigma | Variance Least Core 99%, Shapley 34%, Proportional to Consumption 10% |
| EccessoMax_EUR | Variance Least Core 100%, Shapley 92%, Tri-level EP 46% |
| CoalizioniInstabili | Variance Least Core 100%, Shapley 26%, Remuneration Model 1 17% |
| ForzaIncentivante | Similarity-Utilization 100%, Pearson Key 98%, Tri-level EP 95% |
| AllineamentoVirtu | Similarity-Utilization 100%, Pearson Key 86%, Tri-level EP 78% |
| AllineamentoVirtu_lordo | Remuneration Model 1 47%, Variance Least Core 44%, Shapley 37% |

| Indicatore | Celle | Repliche col vincitore modale (media) |
|---|---|---|
| Gini | 219 | 99% |
| FairnessIndex | 219 | 90% |
| Sigma | 219 | 92% |
| EccessoMax_EUR | 219 | 85% |
| CoalizioniInstabili | 219 | 89% |
| ForzaIncentivante | 219 | 89% |
| AllineamentoVirtu | 219 | 84% |
| AllineamentoVirtu_lordo | 219 | 78% |

## Accordo fra criteri (tau-b medio per fascia, livello base)

| Coppia | Fascia | Mediana [IC 95%] | Min / max | Repliche col segno della mediana |
|---|---|---|---|---|
| Gini - ForzaIncentivante | 1 | -0,34 [-0,35; -0,30] | -0,43 / -0,26 | 100% |
| Gini - ForzaIncentivante | 2 | -0,78 [-0,80; -0,77] | -0,81 / -0,74 | 100% |
| Gini - ForzaIncentivante | 3 | -0,83 [-0,83; -0,82] | -0,84 / -0,80 | 100% |
| FairnessIndex - ForzaIncentivante | 1 | -0,57 [-0,60; -0,56] | -0,68 / -0,51 | 100% |
| FairnessIndex - ForzaIncentivante | 2 | 0,32 [0,27; 0,35] | 0,21 / 0,39 | 100% |
| FairnessIndex - ForzaIncentivante | 3 | 0,50 [0,49; 0,52] | 0,45 / 0,58 | 100% |
| Gini - FairnessIndex | 1 | 0,30 [0,26; 0,33] | 0,17 / 0,41 | 100% |
| Gini - FairnessIndex | 2 | -0,22 [-0,26; -0,19] | -0,28 / -0,14 | 100% |
| Gini - FairnessIndex | 3 | -0,38 [-0,41; -0,37] | -0,43 / -0,35 | 100% |
| FairnessIndex - EccessoMax_EUR | 1 | 0,58 [0,54; 0,59] | 0,52 / 0,64 | 100% |
| FairnessIndex - EccessoMax_EUR | 2 | 0,82 [0,80; 0,83] | 0,75 / 0,87 | 100% |
| FairnessIndex - EccessoMax_EUR | 3 | 0,89 [0,87; 0,90] | 0,84 / 0,96 | 100% |

## Inversioni di graduatoria lungo gli assi

| Asse | Fisso | Mediana [IC 95%] | Min-max |
|---|---|---|---|
| penetrazione | n = 10 | 17% [16%; 18%] | 13%-19% |
| penetrazione | n = 15 | 15% [14%; 15%] | 12%-16% |
| penetrazione | n = 18 | 17% [15%; 18%] | 12%-19% |
| penetrazione | n = 20 | 17% [16%; 18%] | 14%-20% |
| penetrazione | n = 25 | 13% [13%; 14%] | 12%-16% |
| penetrazione | n = 5 | 22% [19%; 23%] | 18%-25% |
| penetrazione | n = 8 | 20% [19%; 21%] | 16%-22% |
| taglia | fascia 1 (~27%) | 13% [13%; 15%] | 11%-16% |
| taglia | fascia 2 (~50%) | 18% [17%; 19%] | 12%-23% |
| taglia | fascia 3 (~75%) | 7% [6%; 7%] | 6%-12% |

## Da cosa dipendono i punteggi (quota della varianza, livello base)

| Indicatore | Penetrazione | Taglia | Interazione | Partecipanti |
|---|---|---|---|---|
| Gini | 58% | 7% | 26% | 9% |
| FairnessIndex | 79% | 8% | 7% | 6% |
| Sigma | 78% | 7% | 10% | 5% |
| EccessoMax_EUR | 69% | 9% | 6% | 16% |
| CoalizioniInstabili | 69% | 7% | 14% | 10% |
| ForzaIncentivante | 77% | 13% | 5% | 6% |
| AllineamentoVirtu | 79% | 6% | 5% | 10% |
| AllineamentoVirtu_lordo | 5% | 45% | 22% | 28% |

## Composizione (PA e imprese) rispetto al livello base

| Confronto | Coppie invertite (mediana) | Vincitore cambia (mediana) |
|---|---|---|
| PA0 contro ND>=1 | 10% | 3% |
| PA0 contro PA>=1 | 10% | 8% |
| PA0-ND1 | 4% | 5% |
| PA0-ND1_PA1 | 9% | 2% |
| PA0-ND1_PA2 | 11% | 7% |
| PA0-ND1_PA3 | 10% | 4% |
| PA0-ND2 | 11% | 3% |
| PA0-ND2_PA1 | 12% | 2% |
| PA0-ND2_PA2 | 11% | 2% |
| PA0-ND2_PA3 | 9% | 2% |
| PA0-ND3 | 10% | 3% |
| PA0-ND3_PA1 | 11% | 2% |
| PA0-ND3_PA2 | 10% | 2% |
| PA0-ND3_PA3 | 9% | 3% |
| PA0-PA1 | 7% | 6% |
| PA0-PA2 | 12% | 4% |
| PA0-PA3 | 12% | 15% |

## Perdite di trade-off principali (perdita ottimistica media)

| Si sceglie | Si perde | Mediana [IC 95%] | Min-max |
|---|---|---|---|
| Gini | EccessoMax_EUR | 0,70 [0,68; 0,71] | 0,66-0,75 |
| Gini | ForzaIncentivante | 0,76 [0,76; 0,77] | 0,75-0,78 |
| ForzaIncentivante | Gini | 0,86 [0,85; 0,87] | 0,82-0,89 |
| FairnessIndex | EccessoMax_EUR | 0,00 [0,00; 0,00] | 0,00-0,00 |
| EccessoMax_EUR | FairnessIndex | 0,00 [0,00; 0,00] | 0,00-0,00 |

## Insieme ridotto di indicatori

| Taglio di tau | Indicatore | Rappresentante modale | Concordanza delle coppie (mediana, min) |
|---|---|---|---|
| 0.7 | AllineamentoVirtu | ForzaIncentivante | 1,00, 1,00 |
| 0.7 | AllineamentoVirtu_lordo | AllineamentoVirtu_lordo | 1,00, 1,00 |
| 0.7 | CoalizioniInstabili | Sigma | 0,99, 0,97 |
| 0.7 | EccessoMax_EUR | Sigma | 0,96, 0,94 |
| 0.7 | FairnessIndex | Sigma | 1,00, 1,00 |
| 0.7 | ForzaIncentivante | ForzaIncentivante | 1,00, 1,00 |
| 0.7 | Gini | EI_orig | 1,00, 1,00 |
| 0.7 | Sigma | Sigma | 1,00, 1,00 |
| 0.5 | AllineamentoVirtu | ForzaIncentivante | 1,00, 1,00 |
| 0.5 | AllineamentoVirtu_lordo | AllineamentoVirtu_lordo | 1,00, 1,00 |
| 0.5 | CoalizioniInstabili | Sigma | 0,99, 0,97 |
| 0.5 | EccessoMax_EUR | Sigma | 0,96, 0,94 |
| 0.5 | FairnessIndex | Sigma | 1,00, 1,00 |
| 0.5 | ForzaIncentivante | ForzaIncentivante | 1,00, 1,00 |
| 0.5 | Gini | EI_orig | 1,00, 1,00 |
| 0.5 | Sigma | Sigma | 1,00, 1,00 |
| 0.3 | AllineamentoVirtu | ForzaIncentivante | 1,00, 1,00 |
| 0.3 | AllineamentoVirtu_lordo | AllineamentoVirtu_lordo | 1,00, 0,70 |
| 0.3 | CoalizioniInstabili | Sigma | 0,99, 0,97 |
| 0.3 | EccessoMax_EUR | Sigma | 0,96, 0,94 |
| 0.3 | FairnessIndex | Sigma | 1,00, 1,00 |
| 0.3 | ForzaIncentivante | ForzaIncentivante | 1,00, 1,00 |
| 0.3 | Gini | EI_orig | 1,00, 1,00 |
| 0.3 | Sigma | Sigma | 1,00, 1,00 |

## Fronte di Pareto (quota di comunita' in cui il metodo non e' dominato, mediana)

| Insieme di criteri | Metodi con quota mediana >= 50% |
|---|---|
| Equita(Gini) + Incentivo(IS) + Sostenibilita(VAN_min) | Equal Split 100%, Similarity-Utilization 90%, Remuneration Model 1 81%, Shapley 62%, Variance Least Core 62% |
| Equita(Gini) + Incentivo(coseno lordo) + Sostenibilita(VAN_min) | Equal Split 100%, Remuneration Model 1 67% |
| Merito(FI) + Stabilita(Eccesso) + Incentivo(IS) | Variance Least Core 100%, Pearson Key 86%, Tri-level EP 86%, Proportional to Consumption 52% |
| Tutti i criteri normativi + IS + VAN_min | Equal Split 100%, Variance Least Core 95%, Remuneration Model 1 93%, Pearson Key 86%, Tri-level EP 79%, Shapley 67%, Proportional to Consumption 50% |

## Soglia regolatoria (energia condivisa / immessa)

| Gruppo | Comunita' | Max | Mediana | Sopra 55% | Repliche con almeno una sopra 55% | Taglie sopra 55% |
|---|---|---|---|---|---|---|
| households only | 420 | 81,4% | 25,8% | 70 | 20 | 5 8 10 15 18 20 25 |
| with firms | 2780 | 34,7% | 9,5% | 0 | 0 | - |
| with public buildings | 1180 | 36,1% | 12,8% | 0 | 0 | - |

## VAN per metodo (analisi complementare, tutte le comunita')

| Metodo | Gruppo | VAN minimo, mediana [p10; p90] EUR | Comunita' con almeno un VAN negativo |
|---|---|---|---|
| Cascading Tree | households only | 494 [308; 652] | 0% |
| Cascading Tree | with firms | 828 [377; 1590] | 0% |
| Cascading Tree | with public buildings | 1046 [429; 2094] | 0% |
| Equal Split | households only | 776 [368; 1000] | 0% |
| Equal Split | with firms | 1933 [878; 4661] | 0% |
| Equal Split | with public buildings | 2550 [779; 6231] | 0% |
| Pearson Key | households only | -136 [-152; -108] | 100% |
| Pearson Key | with firms | -66 [-104; 35] | 86% |
| Pearson Key | with public buildings | -71 [-110; 131] | 81% |
| Proportional to Consumption | households only | -89 [-121; -25] | 94% |
| Proportional to Consumption | with firms | -61 [-99; 50] | 81% |
| Proportional to Consumption | with public buildings | -58 [-107; 161] | 78% |
| Remuneration Model 1 | households only | 407 [191; 649] | 0% |
| Remuneration Model 1 | with firms | 316 [142; 470] | 0% |
| Remuneration Model 1 | with public buildings | 423 [223; 626] | 0% |
| Shapley | households only | 303 [23; 452] | 2% |
| Shapley | with firms | 403 [77; 613] | 0% |
| Shapley | with public buildings | 502 [123; 799] | 1% |
| Similarity-Utilization | households only | -131 [-149; -100] | 100% |
| Similarity-Utilization | with firms | -5 [-85; 357] | 52% |
| Similarity-Utilization | with public buildings | 6 [-84; 934] | 48% |
| Tri-level EP | households only | -135 [-151; -109] | 100% |
| Tri-level EP | with firms | -83 [-112; 6] | 89% |
| Tri-level EP | with public buildings | -85 [-120; 118] | 85% |
| Variance Least Core | households only | 126 [-33; 406] | 25% |
| Variance Least Core | with firms | 29 [-61; 353] | 37% |
| Variance Least Core | with public buildings | 284 [-70; 537] | 22% |
| Weighted Solidarity | households only | 279 [-4; 426] | 12% |
| Weighted Solidarity | with firms | 474 [140; 1004] | 0% |
| Weighted Solidarity | with public buildings | 533 [136; 1170] | 1% |

## Quota dell'incentivo ai prosumer (livello base, mediana per fascia)

| Metodo | Fascia 1 | Fascia 2 | Fascia 3 |
|---|---|---|---|
| Cascading Tree | 48% | 62% | 78% |
| Equal Split | 27% | 50% | 75% |
| Pearson Key | 1% | 4% | 15% |
| Proportional to Consumption | 4% | 13% | 30% |
| Remuneration Model 1 | 25% | 41% | 56% |
| Shapley | 43% | 29% | 33% |
| Similarity-Utilization | 1% | 4% | 13% |
| Tri-level EP | 1% | 4% | 15% |
| Variance Least Core | 35% | 19% | 22% |
| Weighted Solidarity | 31% | 57% | 80% |

## Sensibilita' alla soglia di rilevanza (livello base)

| Escursione | Frazione di v(N) | Celle col vincitore cambiato (mediana, max) | Altro metodo primo (max) |
|---|---|---|---|
| 0.0 | 0.0 | 44%, 53% | 0 |
| 0.05 | 0.025 | 18%, 23% | 0 |
| 0.1 | 0.05 | 0%, 0% | 0 |
| 0.2 | 0.1 | 21%, 28% | 0 |

## Shapley esatto contro Adaptive Sampling (fino a 18 membri)

| Membri | Scarto relativo medio % (mediana) | Scarto massimo % (max) | Spearman minimo (min) |
|---|---|---|---|
| 5 | 1,46 | 5,53 | 0,90 |
| 8 | 1,23 | 6,87 | 0,88 |
| 10 | 1,28 | 8,45 | 0,92 |
| 15 | 1,66 | 10,13 | 0,96 |
| 18 | 1,38 | 8,34 | 0,96 |
