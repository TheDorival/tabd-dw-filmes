"""Confere as perguntas substitutas B5, B6, B8 e B9 sem o Neo4j.

Uso:
    python grafo/conferir_substitutas.py

Repete, em pandas, a logica das consultas de grafo/03_consultas.cypher sobre os
mesmos CSVs que o LOAD CSV le (grafo/import) e compara com os resultados que o
Neo4j exportou em grafo/export.
"""

from decimal import ROUND_HALF_UP, Decimal
from itertools import combinations
from pathlib import Path

import pandas as pd

RAIZ = Path(__file__).resolve().parent
ENTRADA, SAIDA = RAIZ / "import", RAIZ / "export"
FILME_REFERENCIA = "The Hateful Eight"


def ler(nome):
    return pd.read_csv(ENTRADA / f"{nome}.csv")


def arred(x):
    """Uma casa decimal, com 5 para cima, como o round() do Cypher."""
    return float(Decimal(str(round(x, 9))).quantize(Decimal("0.1"), ROUND_HALF_UP))


def confere(nome, calculado):
    """Compara com o export do Neo4j, sem diferenciar a pontuacao das listas."""
    def plano(df):
        return df.astype(str).replace({r"[\[\]]": "", r" \| ": ", "}, regex=True).values.tolist()

    neo = pd.read_csv(SAIDA / f"{nome}_results.csv")
    print(f"{nome}: {'igual ao' if plano(neo) == plano(calculado) else 'DIFERENTE do'} resultado do Neo4j")


filmes = ler("nos_filmes").set_index("sk_filme")
atores = ler("nos_atores").set_index("sk_ator").nome
diretores = ler("nos_diretores").set_index("sk_diretor").nome
generos = ler("nos_generos").set_index("sk_genero").nome
atuou = ler("rel_atuou")[["sk_ator", "sk_filme"]].drop_duplicates()
dirigiu = ler("rel_dirigiu")[["sk_diretor", "sk_filme"]].drop_duplicates()
dirigiu = dirigiu[dirigiu.sk_diretor != 0]  # 0 = membro desconhecido do DW


def b9():
    """Generos agrupados pela faixa etaria que mais compra."""
    compras = ler("rel_comprou").sort_values("ingressos", ascending=False)
    maior = compras.groupby("sk_genero").ingressos.transform("max")
    principal = compras[compras.ingressos == maior]
    assert not principal.sk_genero.duplicated().any(), "empate na faixa principal"
    return principal.assign(genero=principal.sk_genero.map(generos))


def b5():
    """Atores com filmes lucrativos entre os 10% mais baratos e os 10% mais caros."""
    p10, p90 = filmes.orcamento.quantile([0.1, 0.9])
    lucro = filmes[filmes.prejuizo == 0]
    baratos = lucro[(lucro.orcamento <= p10) & (lucro.orcamento >= 1000)].index
    caros = lucro[lucro.orcamento >= p90].index
    r = pd.DataFrame({"filmes_baratos": atuou[atuou.sk_filme.isin(baratos)].groupby("sk_ator").size(),
                      "filmes_caros": atuou[atuou.sk_filme.isin(caros)].groupby("sk_ator").size()}).dropna().astype(int)
    r.insert(0, "ator", atores.reindex(r.index))
    r["menor"], r["total"] = r[["filmes_baratos", "filmes_caros"]].min(axis=1), r.filmes_baratos + r.filmes_caros
    r = r.sort_values(["menor", "total", "ator"], ascending=[False, False, True])
    return r.drop(columns=["menor", "total"]), (p10, p90), baratos, caros


def b6():
    """Equipes (diretor + dois ou mais atores) com tres filmes ou mais juntos."""
    elenco = atuou.groupby("sk_filme").sk_ator.apply(lambda s: sorted(s))
    trios = {}
    for d, f in dirigiu.itertuples(index=False):
        for a1, a2 in combinations(elenco.get(f, []), 2):
            trios.setdefault((d, a1, a2), []).append(f)
    equipes = {}
    for (d, a1, a2), fs in trios.items():
        if len(fs) >= 3:
            equipes.setdefault((d, tuple(sorted(fs))), set()).update((a1, a2))
    linhas = []
    for (d, fs), pessoas in equipes.items():
        isi = filmes.isi[list(fs)]
        linhas.append({"diretor": diretores[d], "elenco": ", ".join(sorted(atores[p] for p in pessoas)),
                       "filmes": len(fs), "isi_medio": round(isi.mean(), 1), "desvio_isi": round(isi.std(), 1),
                       "titulos": " | ".join(filmes.titulo[list(fs)]), "_d": isi.std(), "_fs": fs, "_ps": pessoas, "_dir": d})
    return pd.DataFrame(linhas).sort_values("_d")


def b8():
    """Filmes de sucesso equilibrado com mais pessoas em comum com o de referencia."""
    ok = filmes[(filmes.roi > filmes.roi.median()) & (filmes.critica >= 70) & (filmes.nota >= 70)]
    ref = ok.index[ok.titulo == FILME_REFERENCIA]
    assert len(ref) == 1
    # diretor e ator sao nos separados no grafo: a ligacao e pelo no, nao pelo nome
    pessoas = pd.concat([
        dirigiu.assign(no="D" + dirigiu.sk_diretor.astype(str), nome=dirigiu.sk_diretor.map(diretores)),
        atuou.assign(no="A" + atuou.sk_ator.astype(str), nome=atuou.sk_ator.map(atores)),
    ])[["sk_filme", "no", "nome"]]
    dele = set(pessoas.no[pessoas.sk_filme == ref[0]])
    comum = pessoas[pessoas.no.isin(dele) & pessoas.sk_filme.isin(ok.index) & (pessoas.sk_filme != ref[0])]
    comum = comum.drop_duplicates(["sk_filme", "nome"])
    r = comum.groupby("sk_filme").nome.agg(lambda s: ", ".join(sorted(s))).to_frame("ligacoes")
    r.insert(0, "pessoas_em_comum", r.ligacoes.str.count(", ") + 1)
    r.insert(0, "isi", filmes.isi.reindex(r.index).map(arred))
    r.insert(0, "ano", filmes.ano.reindex(r.index))
    r.insert(0, "filme", filmes.titulo.reindex(r.index))
    return r.sort_values(["pessoas_em_comum", "isi", "filme"], ascending=[False, False, True]), ref[0]


if __name__ == "__main__":
    print(b9()[["faixa_etaria", "genero", "ingressos"]].to_string(index=False))
    r5, cortes, _, _ = b5()
    print(f"\nB5: {len(r5)} atores; cortes de orcamento {cortes[0]:,.0f} e {cortes[1]:,.0f}")
    print(r5.head(10).to_string(index=False))
    r6 = b6()
    publico = [c for c in r6.columns if not c.startswith("_")]
    print(f"\nB6: {len(r6)} equipes; desvio mediano {r6._d.median():.1f}; desvio geral {filmes.isi.std():.1f}")
    print(r6[publico].head(10).to_string(index=False))
    r8, _ = b8()
    print(f"\nB8: {len(r8)} filmes ligados a {FILME_REFERENCIA}")
    print(r8.head(10).to_string(index=False))
    print()
    confere("b05", r5.head(10))
    confere("b06", r6[publico].head(10))
    confere("b08", r8.head(10))
