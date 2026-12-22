"""Tabelle aggiunte per la presentazione della tesi (dicembre 2026).

aggrega_repliche.py calcola perdite, tau e varianza sulle sole comunita' domestiche
(livello PA0, 560 comunita'). Questo script estende le stesse analisi a tutte le
comunita' (20 repliche x 295 schede = 5.900; 4.380 senza il 100% di prosumer) e le separa per
gruppo di composizione.

Legge  outputs/repliche/unito/rNN/tabelle/[LIVELLO/]sintesi/rimpianto_per_comunita.csv
       outputs/repliche/unito/rNN/tabelle/[LIVELLO/]sintesi/tau_per_cella.csv
Scrive outputs/repliche/unito/aggregato/presentazione/*.csv

Uso:   python tabelle_presentazione.py [cartella 'unito']
Va messo in CER_repliche/ (il percorso predefinito e' ../outputs/repliche/unito).
"""
import itertools
import math
import re
import sys
from pathlib import Path

import numpy as np
import pandas as pd

QUI = Path(__file__).resolve().parent
UNITO = Path(sys.argv[1]) if len(sys.argv) > 1 else QUI.parent / "outputs" / "repliche" / "unito"
OUT = UNITO / "aggregato" / "presentazione"
REPLICHE = range(1, 21)

IND = ["Gini", "FairnessIndex", "Sigma", "EccessoMax_EUR", "CoalizioniInstabili",
       "ForzaIncentivante", "AllineamentoVirtu", "AllineamentoVirtu_lordo"]
METODI = ["Shapley", "Variance Least Core", "Equal Split", "Proportional to Consumption", "Pearson Key",
          "Similarity-Utilization", "Remuneration Model 1", "Cascading Tree", "Weighted Solidarity", "Tri-level EP"]
GRUPPI = ["H", "H+PA", "H+SME", "H+PA+SME"]   # solo famiglie, + edifici pubblici, + imprese, + entrambi
TOL_PARI = 0.10            # pari merito: rimpianto entro il 10% dell'intervallo min-max
TOL_ECCESSO_PCT_VN = 5.0   # per l'eccesso massimo: entro il 5% di v(N)

# coppie (scelto, sacrificato) mostrate nelle slide 15 e nella dispensa
COPPIE_FIGURA = [("ForzaIncentivante", "FairnessIndex"), ("Gini", "ForzaIncentivante"),
                 ("Gini", "FairnessIndex"), ("FairnessIndex", "EccessoMax_EUR")]
COPPIE_VARIANZA = [("ForzaIncentivante", "FairnessIndex"), ("FairnessIndex", "ForzaIncentivante"),
                   ("Gini", "ForzaIncentivante"), ("ForzaIncentivante", "Gini"), ("Gini", "FairnessIndex"),
                   ("FairnessIndex", "Gini"), ("FairnessIndex", "EccessoMax_EUR")]
COPPIE_TAU = [("Gini", "ForzaIncentivante"), ("FairnessIndex", "ForzaIncentivante"),
              ("Gini", "FairnessIndex"), ("FairnessIndex", "EccessoMax_EUR")]


# ---------------------------------------------------------------- lettura
def gruppo(livello: str) -> str:
    if livello == "PA0":
        return "H"
    if livello.startswith("PA"):
        return "H+PA"
    if "_PA" in livello:
        return "H+PA+SME"
    return "H+SME"


def leggi(nome: str) -> pd.DataFrame:
    """Unisce un file di sintesi su tutte le repliche e tutti i 16 livelli di composizione."""
    parti = []
    for r in REPLICHE:
        base = UNITO / f"r{r:02d}" / "tabelle"
        file = [base / "sintesi" / nome] + sorted(base.glob(f"*/sintesi/{nome}"))
        for f in file:
            if not f.exists():
                continue
            liv = "PA0" if f.parent.parent == base else f.parent.parent.name
            x = pd.read_csv(f)
            x["Livello"], x["Replica"] = liv, r
            parti.append(x)
    d = pd.concat(parti, ignore_index=True)
    d["Gruppo"] = d.Livello.map(gruppo)
    # La Fascia dei file di sintesi conta le penetrazioni presenti nel livello: dove mancano schede
    # (livelli con edifici pubblici o imprese) parte da 1 piu' in alto. Vale quella della scheda PA0,
    # come in aggrega_repliche.con_fascia.
    b = d[d.Livello == "PA0"].drop_duplicates(["Replica", "Scheda"]).set_index(["Replica", "Scheda"]).Fascia
    nuova = b.reindex(pd.MultiIndex.from_frame(d[["Replica", "Scheda"]])).to_numpy()
    if np.isnan(nuova.astype(float)).any():
        sys.exit(f"{nome}: schede senza la corrispondente del livello PA0")
    d["Fascia"] = nuova.astype(int)
    return d


def rimpianti() -> pd.DataFrame:
    d = leggi("rimpianto_per_comunita.csv")
    d = d[d.Indicatore.isin(IND)].copy()
    d["Metodo"] = d.Metodo.replace({"Adaptive Sampling Shapley": "Shapley"})
    d["Score"] = 1 - d.Rimpianto
    d["Pari"] = (d.Rimpianto <= TOL_PARI + 1e-9) | (
        (d.Indicatore == "EccessoMax_EUR") & (d.Rimpianto_pct_vN <= TOL_ECCESSO_PCT_VN + 1e-9))
    return d


# ---------------------------------------------------------------- perdite A -> B
CHIAVE = ["Replica", "Livello", "Scheda", "Membri", "Fascia", "Gruppo"]


def perdite_per_comunita(d: pd.DataFrame) -> pd.DataFrame:
    """Per ogni comunita' e coppia (A, B): fra i meccanismi primi o pari merito su A,
    il rimpianto piu' basso su B (lettura ottimistica, come tradeoff_losses.m)."""
    R = d.pivot_table(index=CHIAVE + ["Metodo"], columns="Indicatore", values="Rimpianto")
    P = d.pivot_table(index=CHIAVE + ["Metodo"], columns="Indicatore", values="Pari", aggfunc="max")
    righe = []
    for k, r in R.groupby(level=CHIAVE):
        p = P.loc[r.index]
        for a in IND:
            if a not in r or r[a].isna().all():
                continue
            primi = p[a].fillna(False).astype(bool).values
            for b in IND:
                if a == b or b not in r or r[b].isna().all():
                    continue
                rb = r[b].values[primi]
                righe.append(k + (a, b, np.nanmin(rb) if len(rb) else np.nan))
    return pd.DataFrame(righe, columns=CHIAVE + ["A", "B", "loss"])


def per_replica(L, per=()):
    """Media sulle comunita' di ogni replica."""
    return L.groupby(["Replica", "A", "B", *per]).loss.mean()


def riassunto(r, per=()):
    g = r.groupby(["A", "B", *per])
    return pd.DataFrame({"mediana": g.median(), "p10": g.quantile(.1), "p90": g.quantile(.9)})


# ---------------------------------------------------------------- scomposizione della varianza
FATTORI = {"pen": "Fascia", "size": "Membri", "comp": "Livello"}


def _r2(celle, pesi, fattori):
    if not fattori:
        return 0.0
    X = pd.get_dummies(celle[[FATTORI[f] for f in fattori]].astype(str), drop_first=True).astype(float)
    X.insert(0, "c", 1.0)
    w = np.sqrt(pesi)
    b, *_ = np.linalg.lstsq(X.values * w[:, None], celle.y.values * w, rcond=None)
    fit = X.values @ b
    m = np.average(celle.y, weights=pesi)
    return (pesi * (fit - m) ** 2).sum() / (pesi * (celle.y - m) ** 2).sum()


def scomponi(s: pd.DataFrame, col: str) -> dict:
    """Quote della varianza di `col`: penetrazione, taglia, composizione (valori di Shapley
    dell'R2 fra le celle), interazioni (resto fra le celle), partecipanti (dentro la cella)."""
    s = s.assign(Cella=s.Livello + "|" + s.Scheda.astype(str))
    sst = ((s[col] - s[col].mean()) ** 2).sum()
    if sst < 1e-12:
        return None
    ssw = ((s[col] - s.groupby("Cella")[col].transform("mean")) ** 2).sum()
    ssb = sst - ssw
    celle = s.groupby("Cella").agg(y=(col, "mean"), n=(col, "size"), Fascia=("Fascia", "first"),
                                   Membri=("Membri", "first"), Livello=("Livello", "first")).reset_index()
    pesi = celle.n.values.astype(float)
    F = list(FATTORI)
    R = {frozenset(S): _r2(celle, pesi, list(S)) for k in range(len(F) + 1) for S in itertools.combinations(F, k)}
    out = {}
    for f in F:
        altri = [x for x in F if x != f]
        v = sum(math.factorial(len(S)) * math.factorial(len(F) - len(S) - 1) / math.factorial(len(F))
                * (R[frozenset(S) | {f}] - R[frozenset(S)])
                for k in range(len(altri) + 1) for S in itertools.combinations(altri, k))
        out[f] = v * ssb / sst
    out["inter"] = (1 - R[frozenset(F)]) * ssb / sst
    out["part"] = ssw / sst
    out["SST"] = sst
    return out


# ---------------------------------------------------------------- tabelle
def main():
    OUT.mkdir(parents=True, exist_ok=True)
    d = rimpianti()
    insiemi = {"Tutte": d, **{g: d[d.Gruppo == g] for g in GRUPPI}}
    print("comunita' lette:", d[["Replica", "Livello", "Scheda"]].drop_duplicates().shape[0])

    # T1 - slide 13: % di comunita' in cui il meccanismo e' primo o pari merito
    t1 = (d.groupby(["Metodo", "Indicatore"]).Pari.mean() * 100).unstack().reindex(index=METODI, columns=IND)
    t1.round(1).to_csv(OUT / "T01_poli_tutte.csv")

    # perdite per comunita' (base di T2-T6 e T10)
    L = perdite_per_comunita(d)

    # T2 - slide 14: matrice dei costi 8x8 su tutte le comunita'
    r = per_replica(L)
    t2 = riassunto(r)
    t2.round(4).to_csv(OUT / "T02_matrice_perdite_tutte.csv")
    t2.mediana.unstack().reindex(index=IND, columns=IND).round(2).to_csv(OUT / "T02_matrice_perdite_tutte_mediana.csv")

    # T3 - slide 15 / dispensa: perdite per fascia di penetrazione, tutte le comunita'
    t3 = riassunto(per_replica(L, ["Fascia"]), ["Fascia"])
    t3.round(4).to_csv(OUT / "T03_perdite_per_fascia_tutte.csv")

    # T4 - dispensa / supporto: perdite per gruppo di composizione
    t4 = pd.concat({"Tutte": t2.mediana, **{g: riassunto(per_replica(L[L.Gruppo == g])).mediana for g in GRUPPI}},
                   axis=1)
    t4.round(4).to_csv(OUT / "T04_perdite_per_gruppo.csv")

    # T5 - slide 15: perdite per gruppo x fascia (+ quante repliche hanno fascia 1 > ultima fascia)
    rgf = per_replica(L, ["Gruppo", "Fascia"])
    t5 = riassunto(rgf, ["Gruppo", "Fascia"])
    t5.round(4).to_csv(OUT / "T05_perdite_gruppo_fascia.csv")
    w = rgf.unstack("Fascia")
    ultima = w.columns.max()     # 4, oppure 3 senza il 100% di prosumer
    pd.DataFrame({f"repliche_f1_maggiore_f{ultima}": (w[1] > w[ultima]).groupby(["A", "B", "Gruppo"]).sum(),
                  "repliche": w[1].groupby(["A", "B", "Gruppo"]).count()}).to_csv(OUT / "T05b_verso_per_replica.csv")

    # T6 - supporto: perdite per numero di edifici pubblici e di imprese (16 livelli)
    L["nPA"] = L.Livello.map(lambda l: int(m.group(1)) if (m := re.search(r"PA(\d)", l)) else 0)
    L["nImprese"] = L.Livello.map(lambda l: int(m.group(1)) if (m := re.search(r"ND(\d)", l)) else 0)
    t6 = per_replica(L, ["nImprese", "nPA"]).groupby(["A", "B", "nImprese", "nPA"]).median()
    t6.rename("mediana").round(4).to_csv(OUT / "T06_perdite_16_livelli.csv")

    # T7 - slide 16 e supporto: punteggio mediano (1 = migliore) e quartili, per insieme
    righe = []
    for nome, s in insiemi.items():
        g = s.groupby(["Metodo", "Indicatore"]).Score
        righe.append(pd.DataFrame({"mediana": g.median(), "q1": g.quantile(.25), "q3": g.quantile(.75)})
                     .assign(Insieme=nome))
    t7 = pd.concat(righe).reset_index()[["Insieme", "Metodo", "Indicatore", "mediana", "q1", "q3"]]
    t7.round(4).to_csv(OUT / "T07_punteggi_mediani.csv", index=False)
    t7[t7.Insieme == "Tutte"].pivot(index="Metodo", columns="Indicatore", values="mediana") \
        .reindex(index=METODI, columns=IND).round(2).to_csv(OUT / "T07_punteggi_mediani_tutte.csv")

    # T8 - slide 16 e supporto 23: caso peggiore = minimo degli otto punteggi mediani
    def peggiore(s):
        m = s.groupby(["Metodo", "Indicatore"]).Score.median().unstack()[IND]
        return m.min(axis=1), m.idxmin(axis=1)
    pg = {k: peggiore(s) for k, s in insiemi.items()}
    t8 = pd.DataFrame({k: v[0] for k, v in pg.items()}).sort_values("Tutte", ascending=False)
    t8.round(2).to_csv(OUT / "T08_caso_peggiore_per_gruppo.csv")
    pd.DataFrame({k: v[1] for k, v in pg.items()}).loc[t8.index].to_csv(OUT / "T08_caso_peggiore_indicatore.csv")
    t8b = pd.concat({k: s.groupby(["Fascia", "Metodo", "Indicatore"]).Score.median().unstack()
                     .min(axis=1).unstack(0) for k, s in insiemi.items()}, axis=1).loc[t8.index]
    t8b.round(2).to_csv(OUT / "T08_caso_peggiore_gruppo_fascia.csv")

    # T9 - slide 17: scomposizione della varianza dei punteggi, tutte le comunita', dieci meccanismi
    righe = []
    for (m, i), s in d.groupby(["Metodo", "Indicatore"]):
        q = scomponi(s, "Score")
        if q:
            righe.append(dict(Metodo=m, Indicatore=i, **q))
    V = pd.DataFrame(righe)
    col = ["pen", "size", "comp", "inter", "part"]
    t9 = V.groupby("Indicatore").apply(
        lambda g: pd.Series({c: np.average(g[c], weights=g.SST) for c in col}), include_groups=False).reindex(IND)
    (100 * t9).round(1).to_csv(OUT / "T09_varianza_punteggi_tutte.csv")

    # T10 - dispensa: scomposizione della varianza delle perdite, per coppia
    righe = []
    for a, b in COPPIE_VARIANZA:
        q = scomponi(L[(L.A == a) & (L.B == b)], "loss")
        righe.append(dict(scelto=a, sacrificato=b, **{k: round(100 * v, 1) for k, v in q.items() if k != "SST"}))
    pd.DataFrame(righe).to_csv(OUT / "T10_varianza_perdite.csv", index=False)

    # T11 - supporto: tau di Kendall per gruppo x fascia
    T = leggi("tau_per_cella.csv")
    righe = []
    for a, b in COPPIE_TAU:
        s = T[((T.IndicatoreA == a) & (T.IndicatoreB == b)) | ((T.IndicatoreA == b) & (T.IndicatoreB == a))]
        g = s.groupby(["Replica", "Gruppo", "Fascia"]).TauB.mean().groupby(["Gruppo", "Fascia"])
        righe.append(pd.DataFrame({"mediana": g.median(), "p10": g.quantile(.1), "p90": g.quantile(.9)})
                     .assign(A=a, B=b).reset_index())
    pd.concat(righe)[["A", "B", "Gruppo", "Fascia", "mediana", "p10", "p90"]].round(4) \
        .to_csv(OUT / "T11_tau_gruppo_fascia.csv", index=False)

    print("tabelle scritte in", OUT)


if __name__ == "__main__":
    main()
