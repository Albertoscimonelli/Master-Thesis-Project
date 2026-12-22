"""Differenze fra due analisi complete: PRIMA (con le comunita' al 100% di prosumer) e DOPO (senza).

Legge soltanto; scrive solo in --uscita:
  controlli.txt    cio' che NON deve cambiare: ogni comunita' rimasta ha gli stessi numeri, e cosi'
                   le tabelle delle fasce 1-3 (accordo fra indicatori, vincitori, T03, T05, T08, T11)
  differenze.csv   una riga per grandezza aggregata, comprese le tabelle T01-T11 della presentazione:
                   Prima, Dopo, Differenza
  verdetti.csv     conclusioni di robustezza: verdetto prima e dopo, sparite, nuove
  sintesi.md       le differenze piu' grandi, tabella per tabella

Serve aggregato/presentazione/ (tabelle_presentazione.py) in entrambe le cartelle.

Uso:  python -I CER_repliche/confronta_prima_dopo.py --prima outputs/repliche/unito --dopo <radice>/unito --uscita <cartella>
Esce con codice 1 se cambia qualcosa che non doveva.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import pandas as pd

TOLL = 1e-9
# tabella di aggregato/ -> (chiavi, colonne numeriche da confrontare)
AGGREGATE = {
    "varianza": (["Indicatore"], ["penetrazione", "taglia", "interazione", "partecipanti"]),
    "perdite": (["Scelto", "Perde"], ["mediana"]),
    "inversioni": (["Sweep", "Fisso"], ["mediana"]),
    "composizione": (["Indicatore", "Confronto"], ["mediana_inv"]),
    "pareto": (["InsiemeCriteri", "Metodo"], ["mediana"]),
    "soglia": (["Gruppo"], ["Comunita", "QuotaMax", "QuotaMediana", "Sopra55"]),
    "van": (["Metodo", "Gruppo", "Fascia"], ["VAN_min_mediana", "QuotaComunitaConNegativi"]),
}
EXPORT = {
    "comunita": ["Composizione", "Scheda"],
    "tfair_lungo": ["Composizione", "Scheda", "Metodo"],
    "punteggi_orientati": ["Composizione", "Scheda", "Metodo", "Indicatore"],
    "quote_membri": ["Composizione", "Scheda", "Metodo", "Membro"],
    "virtuosita": ["Composizione", "Scheda", "Membro"],
}
# tabelle della presentazione: nome -> (file, chiavi). Le colonne numeriche restanti sono le misure;
# nei file larghi (una colonna per indicatore o gruppo) il nome della colonna diventa la misura.
PRESENTAZIONE = {
    "T01": ("T01_poli_tutte", ["Metodo"]),
    "T02": ("T02_matrice_perdite_tutte", ["A", "B"]),
    "T03": ("T03_perdite_per_fascia_tutte", ["A", "B", "Fascia"]),
    "T04": ("T04_perdite_per_gruppo", ["A", "B"]),
    "T05": ("T05_perdite_gruppo_fascia", ["A", "B", "Gruppo", "Fascia"]),
    "T05b": ("T05b_verso_per_replica", ["A", "B", "Gruppo"]),
    "T06": ("T06_perdite_16_livelli", ["A", "B", "nImprese", "nPA"]),
    "T07": ("T07_punteggi_mediani", ["Insieme", "Metodo", "Indicatore"]),
    "T08": ("T08_caso_peggiore_per_gruppo", ["Metodo"]),
    "T08f": ("T08_caso_peggiore_gruppo_fascia", ["Metodo", "Gruppo", "Fascia"]),
    "T09": ("T09_varianza_punteggi_tutte", ["Indicatore"]),
    "T10": ("T10_varianza_perdite", ["scelto", "sacrificato"]),
    "T11": ("T11_tau_gruppo_fascia", ["A", "B", "Gruppo", "Fascia"]),
}
CON_FASCIA = ["T03", "T05", "T08f", "T11"]     # le righe delle fasce 1-3 non devono cambiare
FASCE = {"sintesi/tau_per_fascia.csv": ["IndicatoreA", "IndicatoreB", "Fascia"],
         "confronto/griglia_vincitori.csv": ["Indicatore", "Membri", "Fascia"]}


def diverse(a: pd.DataFrame, b: pd.DataFrame, chiavi: list[str], ignora=()) -> int:
    """Righe di b che in a mancano o hanno valori diversi; le righe solo in a contano anch'esse."""
    m = a.merge(b, on=chiavi, how="outer", suffixes=("_a", "_b"), indicator=True)
    male = m._merge != "both"
    for c in [c for c in a.columns if c not in chiavi and c in b.columns and c not in ignora]:
        x, y = m[c + "_a"], m[c + "_b"]
        if pd.api.types.is_numeric_dtype(x) and pd.api.types.is_numeric_dtype(y):
            uguali = np.isclose(x.astype(float), y.astype(float), rtol=TOLL, atol=TOLL, equal_nan=True)
        else:
            x, y = x.fillna("").astype(str), y.fillna("").astype(str)
            if c == "PrimiAPari":     # "A = B" e "B = A" sono lo stesso pari merito
                x, y = (v.str.split(" = ").map(sorted).str.join(" = ") for v in (x, y))
            uguali = x == y
        male |= ~uguali
    return int(male.sum())


def presentazione(unito: Path, t: str) -> pd.DataFrame:
    nome, chiavi = PRESENTAZIONE[t]
    f = unito / "aggregato" / "presentazione" / f"{nome}.csv"
    if t == "T08f":     # due righe di intestazione: gruppo e fascia
        w = pd.read_csv(f, header=[0, 1], index_col=0)
        w.index.name, w.columns.names = "Metodo", ["Gruppo", "Fascia"]
        d = w.stack(["Gruppo", "Fascia"], future_stack=True).rename("Valore").reset_index().dropna()
        return d.assign(Fascia=d.Fascia.astype(int))
    d = pd.read_csv(f)
    # T05b: la colonna si chiama secondo l'ultima fascia (f4 prima, f3 dopo)
    return d.rename(columns=lambda c: "repliche_f1_maggiore_ultima" if c.startswith("repliche_f1_") else c)


def invarianti(prima: Path, dopo: Path) -> tuple[list[str], bool]:
    righe, ok = [], True
    rep = [d.name for d in sorted(dopo.glob("r[0-9][0-9]"))]
    attese = [d.name for d in sorted(prima.glob("r[0-9][0-9]"))]
    if rep != attese:
        righe.append(f"ERRORE repliche diverse: prima {len(attese)}, dopo {len(rep)}")
        ok = False
    for r in [x for x in rep if x in attese]:
        com = pd.read_csv(prima / r / "export/comunita.csv")
        via = set(com[com.Penetrazione_pct >= 100 - 1e-6].Scheda)
        prove = [(f"export/{n}.csv", k, lambda d: d[~d.Scheda.isin(via)]) for n, k in EXPORT.items()]
        prove += [(f"tabelle/{f}", k, lambda d: d[d.Fascia <= 3]) for f, k in FASCE.items()]
        for f, k, tieni in prove:
            a, b = tieni(pd.read_csv(prima / r / f)), pd.read_csv(dopo / r / f)
            # SegnoCambiaFraGruppi confronta le fasce fra loro: togliendone una puo' cambiare
            n = diverse(a, b, k, ignora=("SegnoCambiaFraGruppi",))
            ok &= n == 0
            if n:
                righe.append(f"ERRORE {r} {f}: {n} righe diverse su {len(a)}")
        righe.append(f"{r}: {len(com)} comunita' prima, {len(pd.read_csv(dopo / r / 'export/comunita.csv'))} dopo")
    for t in CON_FASCIA:
        a, b = (presentazione(p, t) for p in (prima, dopo))
        a, b = a[a.Fascia <= 3], b
        chiavi = PRESENTAZIONE[t][1]
        m = a.merge(b, on=chiavi, how="outer", suffixes=("_a", "_b"))
        n = 0
        for c in [c for c in a.columns if c not in chiavi]:
            n += int((~np.isclose(m[c + "_a"], m[c + "_b"], rtol=0, atol=1e-9, equal_nan=True)).sum())
        ok &= n == 0
        if n:
            righe.append(f"ERRORE presentazione {t}: {n} valori diversi nelle fasce 1-3")
    return righe, bool(ok)


def differenze(prima: Path, dopo: Path) -> pd.DataFrame:
    parti = []
    for nome, (chiavi, valori) in AGGREGATE.items():
        a, b = (pd.read_csv(p / "aggregato" / f"{nome}.csv", dtype={c: str for c in chiavi}) for p in (prima, dopo))
        m = a.merge(b, on=chiavi, how="outer", suffixes=("_a", "_b"))
        voce = m[chiavi].fillna("").agg(" | ".join, axis=1)
        for v in valori:
            parti.append(pd.DataFrame({"Tabella": nome, "Voce": voce, "Misura": v,
                                       "Prima": m[v + "_a"], "Dopo": m[v + "_b"]}))
    for t, (_, chiavi) in PRESENTAZIONE.items():
        a, b = (presentazione(p, t).astype({c: str for c in chiavi}) for p in (prima, dopo))
        m = a.merge(b, on=chiavi, how="outer", suffixes=("_a", "_b"))
        voce = m[chiavi].agg(" | ".join, axis=1)
        for v in [c for c in a.columns if c not in chiavi and pd.api.types.is_numeric_dtype(a[c])]:
            parti.append(pd.DataFrame({"Tabella": t, "Voce": voce, "Misura": v,
                                       "Prima": m[v + "_a"], "Dopo": m[v + "_b"]}))
    d = pd.concat(parti, ignore_index=True)
    return d.assign(Differenza=d.Dopo - d.Prima)


def verdetti(prima: Path, dopo: Path) -> pd.DataFrame:
    a, b = (pd.read_csv(p / "aggregato/robustezza.csv")[["Tipo", "Conclusione", "k", "n", "Verdetto"]]
            for p in (prima, dopo))
    m = a.merge(b, on=["Tipo", "Conclusione"], how="outer", suffixes=("_prima", "_dopo"))
    m["Esito"] = np.select([m.Verdetto_dopo.isna(), m.Verdetto_prima.isna(), m.Verdetto_prima == m.Verdetto_dopo],
                           ["sparita", "nuova", "uguale"], "cambiata")
    return m


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--prima", type=Path, required=True)
    ap.add_argument("--dopo", type=Path, required=True)
    ap.add_argument("--uscita", type=Path, required=True)
    a = ap.parse_args()
    a.uscita.mkdir(parents=True, exist_ok=True)
    log, ok = invarianti(a.prima, a.dopo)
    log.append("Le comunita' rimaste e le fasce 1-3 non cambiano." if ok else "CAMBIA QUALCOSA CHE NON DOVEVA.")
    (a.uscita / "controlli.txt").write_text("\n".join(log) + "\n", encoding="utf-8")
    D, V = differenze(a.prima, a.dopo), verdetti(a.prima, a.dopo)
    D.to_csv(a.uscita / "differenze.csv", index=False)
    V.to_csv(a.uscita / "verdetti.csv", index=False)
    L = ["# Differenze: con e senza comunita' al 100% di prosumer", "", log[-1], "",
         "Conclusioni di robustezza: " + ", ".join(f"{n} {e}" for e, n in V.Esito.value_counts().items()) + "."]
    for (t, mis), s in D.groupby(["Tabella", "Misura"], sort=False):
        s = s.dropna(subset=["Differenza"])
        s = s[s.Differenza.abs() > TOLL]
        s = s.reindex(s.Differenza.abs().sort_values(ascending=False).index).head(10)
        L += ["", f"## {t}: {mis}", ""]
        L += ["Nessuna differenza."] if s.empty else \
            ["| Voce | Prima | Dopo | Differenza |", "|---|---|---|---|"] + \
            [f"| {r.Voce.replace(' | ', ', ')} | {r.Prima:.3f} | {r.Dopo:.3f} | {r.Differenza:+.3f} |" for r in s.itertuples()]
    (a.uscita / "sintesi.md").write_text("\n".join(L) + "\n", encoding="utf-8")
    print("\n".join(log[-3:]))
    print(L[4])
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
