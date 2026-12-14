"""Grafico da P2 com as duas medidas da pergunta: amplitude do ROI mediano e da nota.

Le resultados/p02_variacao_diretor.csv (conteudo da vw_p02_variacao_diretor) e grava
p02_variacao_diretor_roi_nota.png em graficos/claro e graficos/escuro. Os dois paineis
usam o mesmo eixo de diretores e escalas proprias, porque ROI (pontos percentuais) e
nota (0 a 100) tem unidades diferentes.

Uso, a partir da raiz do repositorio:
    .venv\\Scripts\\python graficos\\p02_roi_nota.py
"""
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

import gerar_graficos as G

RAIZ = Path(__file__).resolve().parent.parent


def p02(tema, saida, df):
    med_n = df.amplitude_nota.median()
    med_r = df.amplitude_roi_pct.median()
    top = df.head(12).iloc[::-1]
    g = G.Grafico(tema, "P2 · Mesma direção, atores principais diferentes",
                  "Amplitude do ROI mediano (esquerda) e da nota média do público (direita) entre os atores "
                  f"principais de cada diretor (12 diretores com mais filmes). Medianas entre os {len(df)} "
                  f"diretores: {G.br(med_r, 0)} p.p. no ROI e {G.br(med_n)} pontos na nota",
                  "vw_p02_variacao_diretor", largura=12, altura=6.2, colunas=2, sharey=True)
    t = g.t
    y = np.arange(len(top))

    ax = g.eixos[0]
    maior = top.amplitude_roi_pct.max()
    ax.barh(y, top.amplitude_roi_pct, height=0.62, edgecolor=t['fundo'], linewidth=2,
            color=[t['destaque'] if v == maior else t['neutro'] for v in top.amplitude_roi_pct])
    lim = maior * 1.32
    ax.set_xlim(0, lim)
    for yi, r in zip(y, top.itertuples()):
        ax.text(r.amplitude_roi_pct + lim * 0.01, yi, f"{G.br(r.amplitude_roi_pct, 0)} p.p.",
                va='center', fontsize=8.5, color=t['texto'])
    ax.set_yticks(y, [f"{r.diretor} ({r.atores_principais} atores)" for r in top.itertuples()])
    ax.tick_params(axis='y', labelcolor=t['texto'])
    ax.set_xlabel("Amplitude do ROI mediano (pontos percentuais)")
    ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: G.br(v, 0)))

    ax = g.eixos[1]
    ax.hlines(y, top.nota_min, top.nota_max, color=t['neutro'], linewidth=3)
    ax.scatter(top.nota_min, y, s=55, color=t['neutro'], zorder=3, edgecolor=t['fundo'], linewidth=2)
    ax.scatter(top.nota_max, y, s=55, color=t['destaque'], zorder=3, edgecolor=t['fundo'], linewidth=2)
    for yi, r in zip(y, top.itertuples()):
        ax.text(r.nota_max + 0.8, yi, f"{G.br(r.amplitude_nota)} pts", va='center', fontsize=8.5, color=t['texto'])
    ax.set_xlim(35, 98)
    ax.tick_params(axis='y', length=0)
    ax.set_xlabel("Nota média do público (0 a 100) — cinza: menor · destaque: maior")

    g.fig.subplots_adjust(left=0.2, wspace=0.08, right=0.98)
    g.salvar(Path(saida) / "p02_variacao_diretor_roi_nota.png", topo=0.8)


if __name__ == '__main__':
    G.configurar_fonte()
    dados = pd.read_csv(RAIZ / 'resultados' / 'p02_variacao_diretor.csv')
    for tema in ('claro', 'escuro'):
        p02(tema, RAIZ / 'graficos' / tema, dados)
    print('p02_variacao_diretor_roi_nota.png gravado em graficos/claro e graficos/escuro')
