// =====================================================================
// DW FILMES - PARTE 4 (GRAFOS) - CONSULTAS CYPHER
// Rode no Neo4j Browser (http://localhost:7474), UMA consulta por vez.
//
// Convencoes do grafo (ver 02_carga_neo4j.cypher):
//   genero principal ......... (f)-[:TEM_GENERO {principal: true}]->(g)
//   ator/atriz principal ..... (a)-[:ATUOU_EM {principal: true}]->(f)
//   janela de lancamento ..... (f)-[:LANCADO_NA]->(j)
//
// GABARITO: cada pergunta original deve devolver o mesmo resultado da
// view correspondente (arquivos em resultados/). Diferencas conhecidas
// estao anotadas na propria consulta.
//
// Duas formas de saida:
//   [RESULT SET] RETURN de valores -> aba "Table" do Browser
//   [GRAFO]      RETURN de nos/caminhos -> aba "Graph" do Browser
// =====================================================================


// =====================================================================
// PARTE A - AS 12 PERGUNTAS DO TRABALHO + META SMART (OBJETIVO)
// =====================================================================

// ---------------------------------------------------------------------
// P1. Dupla diretor + ator/atriz principal com maior ISI medio
//     (pelo menos 3 filmes juntos)
// Gabarito: resultados/p01_dupla_diretor_ator.csv
//           1o = Peter Jackson + Elijah Wood, 3 filmes, ISI 91.7
// ---------------------------------------------------------------------

// P1 [RESULT SET]
MATCH (d:Diretor)-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM {principal: true}]-(a:Ator)
WITH d, a,
     count(f)                   AS filmes,
     avg(f.isi)                 AS isi,
     percentileCont(f.roi, 0.5) AS roi_mediano,
     avg(f.nota)                AS nota
WHERE filmes >= 3
RETURN d.nome AS diretor, a.nome AS ator_principal, filmes,
       round(isi, 1)               AS isi_medio,
       round(100 * roi_mediano, 1) AS roi_mediano_pct,
       round(nota, 1)              AS nota_media
ORDER BY isi_medio DESC
LIMIT 10;

// P1 [GRAFO] as 3 melhores duplas e os filmes que as ligam
MATCH (d:Diretor)-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM {principal: true}]-(a:Ator)
WITH d, a, count(f) AS filmes, avg(f.isi) AS isi
WHERE filmes >= 3
WITH d, a, isi ORDER BY isi DESC LIMIT 3
MATCH p = (d)-[:DIRIGIU]->(:Filme)<-[:ATUOU_EM {principal: true}]-(a)
RETURN p;


// ---------------------------------------------------------------------
// P2. Variacao do ROI e da nota entre filmes de um mesmo diretor com
//     atores principais diferentes (diretores com >= 3 atores distintos)
// Gabarito: resultados/p02_variacao_diretor.csv (406 diretores)
// DIFERENCA CONHECIDA: a view agrupa pelo NOME do diretor e junta os dois
// "George Miller" do DW (sk 1229, de Mad Max, e sk 1294, de The Man from
// Snowy River). No grafo cada pessoa e um no, entao eles ficam separados:
//   view : George Miller | 6 atores | 9 filmes | amplitude ROI 1179.2 | nota 30.0
//   grafo: George Miller | 4 atores | 7 filmes | amplitude ROI 1153.2 | nota 22.0
//   (o outro George Miller tem so 2 atores e fica de fora)
// ---------------------------------------------------------------------

// P2 [RESULT SET] os 10 diretores com mais filmes
MATCH (d:Diretor)-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM {principal: true}]-(a:Ator)
WITH d, a, count(f) AS filmes, percentileCont(f.roi, 0.5) AS roi_mediano, avg(f.nota) AS nota
WITH d,
     count(a)          AS atores_principais,
     sum(filmes)       AS filmes,
     min(roi_mediano)  AS roi_min, max(roi_mediano) AS roi_max,
     min(nota)         AS nota_min, max(nota)       AS nota_max
WHERE atores_principais >= 3
RETURN d.nome AS diretor, atores_principais, filmes,
       round(100 * roi_min, 1)             AS roi_mediano_min_pct,
       round(100 * roi_max, 1)             AS roi_mediano_max_pct,
       round(100 * (roi_max - roi_min), 1) AS amplitude_roi_pct,
       round(nota_min, 1)                  AS nota_min,
       round(nota_max, 1)                  AS nota_max,
       round(nota_max - nota_min, 1)       AS amplitude_nota
ORDER BY filmes DESC, diretor
LIMIT 10;

// P2 [GRAFO] a rede de um diretor: ele no centro, filmes e atores principais
// (dica: no Browser, mude a legenda do no Filme para "roi" ou "nota")
MATCH p = (d:Diretor {nome: 'Steven Spielberg'})-[:DIRIGIU]->(:Filme)<-[:ATUOU_EM {principal: true}]-(:Ator)
RETURN p;


// ---------------------------------------------------------------------
// P3. Janela com maiores receitas e notas, por genero
//     (genero principal x janela, minimo de 10 filmes)
// Gabarito: resultados/p03_genero_janela.csv (45 linhas)
// Cypher nao tem ROW_NUMBER(): a posicao e calculada contando quantas
// janelas do mesmo genero tem valor MAIOR (+1). Em caso de empate as
// duas janelas recebem a mesma posicao (como RANK, e nao ROW_NUMBER).
// ARREDONDAMENTO: Science Fiction | Verao da nota 65.5 aqui e 65.6 na view.
// A media exata e 65.55 (40 filmes). O Postgres calcula em numeric
// (decimal exato) e arredonda para 65.6; o Neo4j usa ponto flutuante
// (double), que guarda 65.549999... e arredonda para 65.5. A mesma
// diferenca aparece na P5. Nao e erro de logica.
// ---------------------------------------------------------------------

// P3 [RESULT SET]
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WITH g, j,
     count(f)                       AS filmes,
     percentileCont(f.receita, 0.5) AS receita,
     avg(f.nota)                    AS nota,
     avg(f.critica)                 AS critica
WHERE filmes >= 10
WITH g, collect({janela: j.nome, filmes: filmes, receita: receita,
                 nota: nota, critica: critica}) AS combos
UNWIND combos AS c
RETURN g.nome AS genero_principal, c.janela AS janela_mercado, c.filmes AS filmes,
       round(c.receita / 1e6, 1) AS receita_mediana_mi,
       round(c.nota, 1)          AS nota_media,
       1 + size([x IN combos WHERE x.receita > c.receita]) AS pos_receita,
       1 + size([x IN combos WHERE x.nota > c.nota])       AS pos_nota,
       round(c.critica, 1)       AS critica_media,
       CASE WHEN c.critica IS NULL THEN size(combos)
            ELSE 1 + size([x IN combos WHERE x.critica > c.critica]) END AS pos_critica
ORDER BY genero_principal, janela_mercado;


// ---------------------------------------------------------------------
// P4. 1o trimestre x janela de fim de ano
// Gabarito: resultados/p04_trimestre1_fim_de_ano.csv
//           1o trimestre: 765 filmes | fim de ano: 579 filmes
// O trimestre sai da propria data: f.data.quarter
// ---------------------------------------------------------------------

// P4 [RESULT SET]
MATCH (f:Filme)-[:LANCADO_NA]->(j:Janela)
WHERE f.data.quarter = 1 OR j.nome = 'Fim de Ano'
WITH f, CASE WHEN f.data.quarter = 1 THEN '1o trimestre (jan-mar)'
             ELSE 'Fim de ano (15/11-31/12)' END AS periodo
RETURN periodo,
       count(f) AS filmes,
       round(percentileCont(f.receita, 0.5) / 1e6, 1) AS receita_mediana_mi,
       round(100 * percentileCont(f.roi, 0.5), 1)     AS roi_mediano_pct,
       round(avg(f.nota), 1) AS nota_media,
       round(avg(f.isi), 1)  AS isi_medio,
       round(100 * avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END), 1) AS taxa_prejuizo_pct
ORDER BY periodo;


// ---------------------------------------------------------------------
// P5. Menor taxa de prejuizo por genero principal x janela (>= 15 filmes)
// Gabarito: resultados/p05_prejuizo_genero_janela.csv
//           1o = Science Fiction | Fim de Ano, 17 filmes, 0.0%
// Science Fiction | Verao: nota 65.5 aqui x 65.6 na view (arredondamento
// de ponto flutuante, explicado na P3).
// ---------------------------------------------------------------------

// P5 [RESULT SET]
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WITH g, j,
     count(f) AS filmes,
     avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END) AS taxa,
     percentileCont(f.roi, 0.5) AS roi,
     avg(f.nota) AS nota
WHERE filmes >= 15
RETURN g.nome AS genero_principal, j.nome AS janela_mercado, filmes,
       round(100 * taxa, 1) AS taxa_prejuizo_pct,
       round(100 * roi, 1)  AS roi_mediano_pct,
       round(nota, 1)       AS nota_media
ORDER BY taxa_prejuizo_pct, filmes DESC
LIMIT 10;


// ---------------------------------------------------------------------
// P6. Produtora com maior ISI por US$ 10 mi de orcamento medio
//     (produtora principal, minimo de 10 filmes)
// Gabarito: resultados/p06_produtora_isi_orcamento.csv
//           1o = Fox Searchlight Pictures, 42 filmes, 51.92
// ---------------------------------------------------------------------

// P6 [RESULT SET]
MATCH (p:Produtora)-[:PRODUZIU]->(f:Filme)
WHERE p.nome <> '(nao informado)'
WITH p, count(f) AS filmes, avg(f.isi) AS isi, avg(f.orcamento) AS orcamento
WHERE filmes >= 10
RETURN p.nome AS produtora, filmes,
       round(isi, 1)                    AS isi_medio,
       round(orcamento / 1e6, 1)        AS orcamento_medio_mi,
       round(isi / (orcamento / 1e7), 2) AS isi_por_10mi
ORDER BY isi_por_10mi DESC
LIMIT 10;


// ---------------------------------------------------------------------
// P7. A partir de que faixa de orcamento o ROI mediano para de crescer?
//     (10 faixas com o mesmo numero de filmes)
// Gabarito: resultados/p07_faixa_orcamento.csv
//           faixa 1: ROI mediano 213.6% | faixa 10: 160.3%
//           faixa 3: 145.8% (com o desempate abaixo; a view sem desempate
//           mostrava 151.6% - ver CORRECAO)
// Cypher nao tem NTILE() nem LAG(): os dois sao imitados com listas.
//   NTILE: 3888 filmes / 10 = 388 resto 8 -> as 8 primeiras faixas tem
//          389 filmes e as 2 ultimas 388 (igual ao SQL).
//   LAG:   compara cada faixa com a anterior pela posicao na lista.
// DESEMPATE: Point Blank e Bonnie and Clyde tem o mesmo orcamento
// (US$ 16.341.909,35) e caem na fronteira entre as faixas 3 e 4. Sem um
// criterio de desempate, cada banco escolhe uma ordem, e a mediana da
// faixa 3 muda. Por isso a ordenacao e por orcamento E pela chave (sk).
// CORRECAO na view: NTILE(10) OVER (ORDER BY orcamento, sk_filme).
// Diferencas de 0.1 nas variacoes sao arredondamento de ponto flutuante
// (ver nota na P3).
// ---------------------------------------------------------------------

// P7 [RESULT SET]
MATCH (f:Filme)
WITH f ORDER BY f.orcamento, f.sk
WITH collect(f) AS filmes
WITH filmes, size(filmes) AS n, size(filmes) / 10 AS q, size(filmes) % 10 AS r
UNWIND range(0, n - 1) AS i
WITH filmes[i] AS f,
     CASE WHEN i < r * (q + 1) THEN i / (q + 1) + 1
          ELSE (i - r * (q + 1)) / q + r + 1 END AS faixa
WITH faixa,
     count(f)                         AS qtd,
     min(f.orcamento)                 AS orc_min,
     max(f.orcamento)                 AS orc_max,
     percentileCont(f.orcamento, 0.5) AS orc_mediano,
     percentileCont(f.roi, 0.5)       AS roi_mediano,
     avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END) AS taxa
ORDER BY faixa
WITH collect({faixa: faixa, qtd: qtd, orc_min: orc_min, orc_max: orc_max,
              orc_mediano: orc_mediano, roi: roi_mediano, taxa: taxa}) AS linhas
UNWIND range(0, size(linhas) - 1) AS i
WITH linhas[i] AS l, CASE WHEN i = 0 THEN null ELSE linhas[i - 1].roi END AS roi_anterior
RETURN l.faixa AS faixa, l.qtd AS filmes,
       round(l.orc_min / 1e6, 1)     AS orcamento_min_mi,
       round(l.orc_max / 1e6, 1)     AS orcamento_max_mi,
       round(l.orc_mediano / 1e6, 1) AS orcamento_mediano_mi,
       round(100 * l.roi, 1)         AS roi_mediano_pct,
       round(100 * (l.roi - roi_anterior), 1) AS variacao_vs_faixa_anterior_pp,
       round(100 * l.taxa, 1)        AS taxa_prejuizo_pct
ORDER BY faixa;


// ---------------------------------------------------------------------
// P8. Nota do publico: ator principal com x sem outro lancamento nos
//     12 meses anteriores (qualquer posicao no elenco)
// Gabarito: resultados/p08_lancamento_anterior.csv
//           com: 1479 filmes, nota 64.77 | sem: 2388 filmes, nota 64.98
// Aqui o grafo ajuda: "o ator tem OUTRO filme nos 365 dias antes" e um
// caminho Ator->Filme, testado com EXISTS { } para cada filme.
// ---------------------------------------------------------------------

// P8 [RESULT SET]
MATCH (a:Ator)-[:ATUOU_EM {principal: true}]->(f:Filme)
WITH f, EXISTS {
  MATCH (a)-[:ATUOU_EM]->(outro:Filme)
  WHERE outro.data >= f.data - duration({days: 365})
    AND outro.data <  f.data
} AS teve_lancamento_anterior
RETURN CASE WHEN teve_lancamento_anterior
            THEN 'Com lancamento nos 12 meses anteriores'
            ELSE 'Sem lancamento nos 12 meses anteriores' END AS grupo,
       count(f)                AS filmes,
       round(avg(f.nota), 2)   AS nota_media,
       round(stDev(f.nota), 2) AS desvio_nota,
       round(avg(f.isi), 1)    AS isi_medio
ORDER BY grupo;

// P8 [GRAFO] exemplo: filmes de um ator em sequencia (legenda do Filme = "data")
MATCH p = (a:Ator {nome: 'Tom Hanks'})-[:ATUOU_EM]->(f:Filme)
WHERE 1993 <= f.ano <= 1999
RETURN p;


// ---------------------------------------------------------------------
// P9. Generos com menor desvio-padrao do ISI
//     (cada filme conta em TODOS os seus generos; minimo de 50 filmes)
// Gabarito: resultados/p09_desvio_isi_genero.csv
//           1o = History, 134 filmes, desvio 17.26
// ---------------------------------------------------------------------

// P9 [RESULT SET]
MATCH (f:Filme)-[:TEM_GENERO]->(g:Genero)
WITH g, count(f) AS filmes, avg(f.isi) AS isi, stDev(f.isi) AS desvio
WHERE filmes >= 50
RETURN g.nome AS genero, filmes,
       round(isi, 1)    AS isi_medio,
       round(desvio, 2) AS desvio_padrao_isi
ORDER BY desvio_padrao_isi;


// ---------------------------------------------------------------------
// P10. Qual variavel mais discrimina o sucesso (epsilon-quadrado do ISI)
//      Categorias com menos de 5 filmes viram "Outros".
// Gabarito: resultados/p10_discriminacao_variaveis.csv
//           Diretor 0.075 | Produtora 0.064 | Elenco 0.062 | Genero 0.023 | Janela 0.020
// Aqui diretor, ator e produtora sao identificados pelo no (sk), e nao
// pelo nome. Conferi no Postgres: com essa troca os valores continuam
// iguais na 3a casa decimal.
// Formula: eps2 = (SQ_entre - (k - 1) * SQ_dentro / (n - k)) / SQ_total
// ---------------------------------------------------------------------

// P10 [RESULT SET]
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela),
      (d:Diretor)-[:DIRIGIU]->(f),
      (p:Produtora)-[:PRODUZIU]->(f)
OPTIONAL MATCH (a:Ator)-[:ATUOU_EM {principal: true}]->(f)
WITH f.isi AS isi,
     [['Elenco (ator principal)', coalesce(toString(a.sk), '(sem elenco)')],
      ['Genero (principal)',      g.nome],
      ['Diretor',                 toString(d.sk)],
      ['Produtora (principal)',   toString(p.sk)],
      ['Janela de lancamento',    j.nome]] AS pares
UNWIND pares AS par
WITH par[0] AS variavel, par[1] AS categoria, isi
// 1) junta as categorias pequenas em "Outros"
WITH variavel, categoria, collect(isi) AS valores
WITH variavel, CASE WHEN size(valores) >= 5 THEN categoria ELSE 'Outros' END AS cat, valores
UNWIND valores AS isi
WITH variavel, cat, collect(isi) AS valores
// 2) media de cada categoria
WITH variavel, cat, valores, size(valores) AS n_cat,
     reduce(s = 0.0, x IN valores | s + x) / size(valores) AS media_cat
WITH variavel, collect({cat: cat, n: n_cat, media: media_cat, valores: valores}) AS cats
// 3) media geral, somas de quadrados e numero de categorias
WITH variavel, cats,
     reduce(s = 0, c IN cats | s + c.n) AS n,
     size(cats) AS k,
     size([c IN cats WHERE c.cat <> 'Outros']) AS k_proprias
WITH variavel, cats, n, k, k_proprias,
     reduce(s = 0.0, c IN cats | s + c.n * c.media) / n AS media_geral
WITH variavel, n, k, k_proprias,
     reduce(s = 0.0, c IN cats | s + c.n * (c.media - media_geral) ^ 2) AS sq_entre,
     reduce(s = 0.0, c IN cats |
            s + reduce(t = 0.0, x IN c.valores | t + (x - c.media) ^ 2)) AS sq_dentro
WITH variavel, n, k, k_proprias, sq_entre, sq_dentro, sq_entre + sq_dentro AS sq_total
RETURN variavel,
       k_proprias AS categorias_com_5_ou_mais_filmes,
       round(sq_entre / sq_total, 3) AS eta2,
       round((sq_entre - (k - 1) * sq_dentro / (n - k)) / sq_total, 3) AS epsilon2
ORDER BY epsilon2 DESC;


// ---------------------------------------------------------------------
// P11. Sucesso equilibrado por genero principal x janela
//      ROI > mediana geral E aprovacao da critica >= 70% E nota >= 70;
//      so filmes com critica; combinacoes com >= 15 filmes
// Gabarito: resultados/p11_sucesso_equilibrado.csv
//           1o = Crime | Fim de Ano, 16 filmes, 10 equilibrados, 62.5%
// ---------------------------------------------------------------------

// P11 [RESULT SET]
MATCH (x:Filme)
WITH percentileCont(x.roi, 0.5) AS roi_mediano_geral
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WHERE f.critica IS NOT NULL
WITH g, j,
     count(f) AS filmes,
     sum(CASE WHEN f.roi > roi_mediano_geral AND f.critica >= 70 AND f.nota >= 70
              THEN 1 ELSE 0 END) AS equilibrados,
     percentileCont(f.roi, 0.5) AS roi,
     avg(f.critica) AS critica,
     avg(f.nota)    AS nota
WHERE filmes >= 15
RETURN g.nome AS genero_principal, j.nome AS janela_mercado, filmes,
       equilibrados AS filmes_equilibrados,
       round(100.0 * equilibrados / filmes, 1) AS taxa_equilibrio_pct,
       round(100 * roi, 1) AS roi_mediano_pct,
       round(critica, 1)   AS critica_media,
       round(nota, 1)      AS nota_media
ORDER BY taxa_equilibrio_pct DESC, filmes DESC
LIMIT 10;


// ---------------------------------------------------------------------
// P12. Perfil do espectador (faixa etaria) por genero
// Gabarito: resultados/p12_perfil_espectador.csv (colunas ingressos,
//           taxa_recompra_pct e pct_ingressos_do_genero)
// O grafo so tem as colunas exportadas em rel_comprou.csv; pessoas,
// preco medio e assento superior ficaram de fora.
// ---------------------------------------------------------------------

// P12 [RESULT SET]
MATCH (:FaixaEtaria)-[c:COMPROU]->(g:Genero)
WITH g, sum(c.ingressos) AS total_genero
MATCH (fx:FaixaEtaria)-[c:COMPROU]->(g)
RETURN g.nome AS genero, fx.nome AS faixa_etaria,
       c.ingressos AS ingressos,
       c.taxa_recompra_pct AS taxa_recompra_pct,
       round(100.0 * c.ingressos / total_genero, 1) AS pct_ingressos_do_genero
ORDER BY genero, faixa_etaria;

// P12 [GRAFO] grafo bipartido faixa etaria -> genero
// Antes do print: no painel do resultado, clique em COMPROU e troque a
// legenda (caption) para "ingressos" - o peso e a informacao deste grafo.
MATCH p = (:FaixaEtaria)-[:COMPROU]->(:Genero)
RETURN p;


// ---------------------------------------------------------------------
// META SMART (objetivo do trabalho) - validacao retrospectiva
// Regras montadas so com 1960-2010 e avaliadas em 2011-2015.
// Gabarito: resultados/meta_smart.csv
// Exporte o resultado como export/meta_smart_results.csv.
//   1 Linha de base   | 65 comb. | 865 filmes | 27.4% | nota 63.72
//   2 Regra inicial   | 14 comb. | 198 filmes | 20.7% | nota 61.70
//   3 Regra final     |  8 comb. |  75 filmes | 18.7% | nota 64.53
// ---------------------------------------------------------------------

// META SMART [RESULT SET]
// 1) historico (ate 2010) por genero principal x janela, >= 15 filmes
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WHERE f.ano <= 2010
WITH g.nome + ' | ' + j.nome AS combo,
     count(f) AS n,
     avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END) AS taxa,
     avg(f.nota) AS nota
WHERE n >= 15
WITH collect({combo: combo, taxa: taxa, nota: nota}) AS historico
// 2) nota media historica geral
MATCH (h:Filme) WHERE h.ano <= 2010
WITH historico, avg(h.nota) AS nota_historica
// 3) corte do terco inferior da taxa de prejuizo
UNWIND historico AS c
WITH historico, nota_historica, percentileCont(c.taxa, 1.0 / 3) AS corte
WITH [c IN historico WHERE c.taxa <= corte | c.combo] AS inicial,
     [c IN historico WHERE c.taxa <= corte AND c.nota >= nota_historica | c.combo] AS final
// 4) teste em 2011-2015
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WHERE 2011 <= f.ano <= 2015
WITH f, g.nome + ' | ' + j.nome AS combo, inicial, final
UNWIND [[1, 'Linha de base (todos os lancamentos 2011-2015)', true],
        [2, 'Regra inicial (so taxa de prejuizo)',            combo IN inicial],
        [3, 'Regra final (prejuizo e nota historica)',        combo IN final]] AS definicao
WITH f, combo, definicao
WHERE definicao[2]
WITH definicao[0] AS ordem, definicao[1] AS grupo,
     count(DISTINCT combo) AS combinacoes,
     count(f) AS filmes,
     avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END) AS taxa,
     percentileCont(f.roi, 0.5) AS roi,
     avg(f.nota) AS nota
ORDER BY ordem
WITH collect({ordem: ordem, grupo: grupo, combinacoes: combinacoes, filmes: filmes,
              taxa: taxa, roi: roi, nota: nota}) AS linhas
WITH linhas, linhas[0].taxa AS taxa_base, linhas[0].nota AS nota_base
UNWIND linhas AS l
RETURN l.ordem AS ordem, l.grupo AS grupo, l.combinacoes AS combinacoes, l.filmes AS filmes,
       round(100 * l.taxa, 1)                  AS taxa_prejuizo_pct,
       round(100 * l.roi, 1)                   AS roi_mediano_pct,
       round(l.nota, 2)                        AS nota_media,
       round(l.nota - nota_base, 2)            AS diferenca_nota,
       round(100 * (1 - l.taxa / taxa_base), 1) AS reducao_prejuizo_pct,
       round(100 * taxa_base * 0.8, 1)         AS meta_taxa_prejuizo_pct,
       round(nota_base - 2, 2)                 AS meta_nota_minima,
       (l.taxa <= taxa_base * 0.8 AND l.nota >= nota_base - 2) AS dentro_dos_limites
ORDER BY ordem;


// =====================================================================
// PARTE B - PERGUNTAS SUBSTITUTAS, MAIS ADEQUADAS A GRAFOS
// Os valores "esperado" abaixo foram calculados com Python sobre os
// mesmos CSVs exportados do DW, nao pelo Neo4j: servem de conferencia.
// =====================================================================

// ---------------------------------------------------------------------
// B1 (no lugar de P3). Quais generos mais aparecem juntos nos mesmos
//     filmes, e essas combinacoes tem ISI maior?
// Esperado: 1o par = Thriller + Action, 572 filmes, ISI 53.0
//           maior ISI (>= 50 filmes) = Adventure + Animation, 96 filmes, ISI 62.6
// g1.sk < g2.sk conta cada par uma vez so (sem isso, A-B e B-A).
// ---------------------------------------------------------------------

// B1 [RESULT SET]
MATCH (g1:Genero)<-[:TEM_GENERO]-(f:Filme)-[:TEM_GENERO]->(g2:Genero)
WHERE g1.sk < g2.sk
WITH g1, g2, count(f) AS filmes, avg(f.isi) AS isi
WHERE filmes >= 50
RETURN g1.nome AS genero_1, g2.nome AS genero_2, filmes, round(isi, 1) AS isi_medio
ORDER BY filmes DESC
LIMIT 15;

// B1 [GRAFO] passo 1: grava a coocorrencia como aresta derivada
// (32 pares com >= 100 filmes; rode uma vez so)
MATCH (g1:Genero)<-[:TEM_GENERO]-(f:Filme)-[:TEM_GENERO]->(g2:Genero)
WHERE g1.sk < g2.sk
WITH g1, g2, count(f) AS filmes, avg(f.isi) AS isi
WHERE filmes >= 100
MERGE (g1)-[c:COOCORRE]-(g2)
SET c.filmes = filmes, c.isi_medio = round(isi, 1);

// B1 [GRAFO] passo 2: desenha a rede de generos
// Antes do print: no painel do resultado, clique em COOCORRE e troque a
// legenda (caption) para "filmes" - o peso e a informacao deste grafo.
MATCH p = (:Genero)-[:COOCORRE]-(:Genero)
RETURN p;


// ---------------------------------------------------------------------
// B2 (no lugar de P4). Qual o menor caminho de colaboracao entre dois
//     atores? ("numero de Kevin Bacon")
// Esperado: Rodrigo Santoro -> Kevin Bacon = 6 arestas = 3 filmes
//   (ex.: I Love You Phillip Morris -> Jim Carrey -> Bruce Almighty ->
//    Jennifer Aniston -> Picture Perfect). Se houver mais de um caminho
//    do mesmo tamanho, o Neo4j pode mostrar outro; o tamanho e o mesmo.
// A aresta e percorrida sem direcao: ator -> filme <- ator -> filme ...
// ---------------------------------------------------------------------

// B2 [GRAFO]
MATCH (a:Ator {nome: 'Rodrigo Santoro'}), (b:Ator {nome: 'Kevin Bacon'})
MATCH p = shortestPath((a)-[:ATUOU_EM*..12]-(b))
RETURN p, length(p) / 2 AS filmes_no_caminho;


// ---------------------------------------------------------------------
// B3 (no lugar de P5). Quais diretores e atores principais mais
//     aparecem nos filmes de sucesso equilibrado?
// Esperado (678 filmes equilibrados): Steven Spielberg 17 (diretor),
//   Tom Hanks 13 (ator); Clint Eastwood aparece 2 vezes (10 como diretor,
//   9 como ator), porque no DW diretor e ator sao dimensoes separadas.
// ---------------------------------------------------------------------

// B3 [RESULT SET]
MATCH (x:Filme)
WITH percentileCont(x.roi, 0.5) AS roi_mediano_geral
MATCH (pessoa)-[r:DIRIGIU|ATUOU_EM]->(f:Filme)
WHERE f.roi > roi_mediano_geral AND f.critica >= 70 AND f.nota >= 70
  AND (type(r) = 'DIRIGIU' OR r.principal)
RETURN labels(pessoa)[0] AS papel, pessoa.nome AS nome, count(f) AS filmes_equilibrados
ORDER BY filmes_equilibrados DESC
LIMIT 10;

// B3 [GRAFO] os filmes equilibrados de Spielberg e seus atores principais
MATCH (x:Filme)
WITH percentileCont(x.roi, 0.5) AS roi_mediano_geral
MATCH p = (d:Diretor {nome: 'Steven Spielberg'})-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM {principal: true}]-(:Ator)
WHERE f.roi > roi_mediano_geral AND f.critica >= 70 AND f.nota >= 70
RETURN p;


// ---------------------------------------------------------------------
// B4 (no lugar de P6). Quais diretores conectam mais produtoras
//     diferentes (pontes entre estudios)?
// Esperado: Ridley Scott 17 | Steven Soderbergh 15 | Woody Allen 14 |
//           Oliver Stone 14 | Renny Harlin 14
// ---------------------------------------------------------------------

// B4 [RESULT SET]
MATCH (d:Diretor)-[:DIRIGIU]->(:Filme)<-[:PRODUZIU]-(p:Produtora)
WITH d, collect(DISTINCT p.nome) AS produtoras
RETURN d.nome AS diretor, size(produtoras) AS qtd_produtoras, produtoras
ORDER BY qtd_produtoras DESC, diretor
LIMIT 10;

// B4 [GRAFO]
MATCH p = (:Diretor {nome: 'Ridley Scott'})-[:DIRIGIU]->(:Filme)<-[:PRODUZIU]-(:Produtora)
RETURN p;


// ---------------------------------------------------------------------
// B5 (no lugar de P7). Quais atores ligam os extremos de orcamento: tem
//     filmes lucrativos entre os 10% mais baratos e os 10% mais caros?
// Esperado (grafo/conferir_substitutas.py): 137 atores; 2 baratos e 4 caros:
//   Jennifer Lawrence, Ryan Reynolds, Scarlett Johansson, Sylvester Stallone
//   e Tom Hardy
// Orcamento < US$ 1.000 e erro da fonte e fica fora do lado barato.
// ---------------------------------------------------------------------

// B5 [RESULT SET]
MATCH (x:Filme)
WITH percentileCont(x.orcamento, 0.1) AS p10, percentileCont(x.orcamento, 0.9) AS p90
MATCH (barato:Filme)<-[:ATUOU_EM]-(a:Ator)-[:ATUOU_EM]->(caro:Filme)
WHERE 1000 <= barato.orcamento <= p10 AND NOT barato.prejuizo
  AND caro.orcamento >= p90 AND NOT caro.prejuizo
WITH a, count(DISTINCT barato) AS baratos, count(DISTINCT caro) AS caros
RETURN a.nome AS ator, baratos AS filmes_baratos, caros AS filmes_caros
ORDER BY CASE WHEN baratos < caros THEN baratos ELSE caros END DESC,
         baratos + caros DESC, ator
LIMIT 10;

// B5 [GRAFO] os cinco primeiros atores e os filmes dos dois extremos
MATCH (x:Filme)
WITH percentileCont(x.orcamento, 0.1) AS p10, percentileCont(x.orcamento, 0.9) AS p90
MATCH p = (a:Ator)-[:ATUOU_EM]->(f:Filme)
WHERE a.nome IN ['Jennifer Lawrence', 'Ryan Reynolds', 'Scarlett Johansson',
                 'Sylvester Stallone', 'Tom Hardy']
  AND NOT f.prejuizo AND (1000 <= f.orcamento <= p10 OR f.orcamento >= p90)
RETURN p;


// ---------------------------------------------------------------------
// B6 (no lugar de P9). Quais equipes (um diretor e dois ou mais atores) se
//     repetem em tres filmes ou mais, e quais mantem o ISI mais constante?
// Esperado (grafo/conferir_substitutas.py): 35 equipes; a mais constante e a
//   de O Senhor dos Aneis (Peter Jackson, Elijah Wood, Ian McKellen e
//   Orlando Bloom), 3 filmes, ISI 91.7, desvio 1.1
// O padrao e um triangulo: dois atores e um diretor ligados ao mesmo filme.
// a1.sk < a2.sk conta cada par de atores uma vez so; d.sk 0 = desconhecido.
// ---------------------------------------------------------------------

// B6 [RESULT SET]
MATCH (d:Diretor)-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM]-(a1:Ator)
MATCH (f)<-[:ATUOU_EM]-(a2:Ator)
WHERE a1.sk < a2.sk AND d.sk <> 0
WITH d, a1, a2, f ORDER BY f.sk
WITH d, a1, a2, collect(f) AS filmes
WHERE size(filmes) >= 3
UNWIND [a1, a2] AS a
WITH d, filmes, a ORDER BY a.nome
WITH d, filmes, collect(DISTINCT a.nome) AS elenco
UNWIND filmes AS f
WITH d, filmes, elenco, avg(f.isi) AS isi, stDev(f.isi) AS desvio
RETURN d.nome AS diretor, elenco, size(filmes) AS filmes,
       round(isi, 1) AS isi_medio, round(desvio, 1) AS desvio_isi,
       [f IN filmes | f.titulo] AS titulos
ORDER BY desvio
LIMIT 10;

// B6 [GRAFO] as duas equipes mais constantes, ambas de Peter Jackson
MATCH p = (d:Diretor {nome: 'Peter Jackson'})-[:DIRIGIU]->(f:Filme)<-[:ATUOU_EM]-(a:Ator)
WHERE (f.titulo STARTS WITH 'The Lord of the Rings'
       AND a.nome IN ['Elijah Wood', 'Ian McKellen', 'Orlando Bloom'])
   OR (f.titulo STARTS WITH 'The Hobbit'
       AND a.nome IN ['Ian McKellen', 'Ken Stott', 'Martin Freeman', 'Richard Armitage'])
RETURN p;


// ---------------------------------------------------------------------
// B7 (no lugar de P10). Atores mais conectados (que trabalharam com mais
//     colegas diferentes) tem ISI medio maior? (atores com >= 5 filmes)
// Esperado: <25 colegas: 352 atores, ISI 55.3 | 25-49: 381, 55.1 |
//           50-99: 187, 56.4 | 100+: 24, 57.1
//           mais conectado: Robert De Niro, 173 colegas
// "Colegas" e uma medida de rede (grau no grafo ator-ator): so existe
// porque as relacoes estao modeladas.
// ---------------------------------------------------------------------

// B7 [RESULT SET] por faixa de conexoes
MATCH (a:Ator)-[:ATUOU_EM]->(:Filme)<-[:ATUOU_EM]-(colega:Ator)
WITH a, count(DISTINCT colega) AS colegas
MATCH (a)-[:ATUOU_EM]->(f:Filme)
WITH a, colegas, count(f) AS filmes, avg(f.isi) AS isi
WHERE filmes >= 5
WITH a, isi,
     CASE WHEN colegas < 25  THEN '1. menos de 25 colegas'
          WHEN colegas < 50  THEN '2. 25 a 49 colegas'
          WHEN colegas < 100 THEN '3. 50 a 99 colegas'
          ELSE '4. 100 ou mais colegas' END AS faixa
RETURN faixa, count(a) AS atores, round(avg(isi), 1) AS isi_medio
ORDER BY faixa;

// B7 [RESULT SET] os 10 atores mais conectados
MATCH (a:Ator)-[:ATUOU_EM]->(:Filme)<-[:ATUOU_EM]-(colega:Ator)
WITH a, count(DISTINCT colega) AS colegas
ORDER BY colegas DESC
LIMIT 10
MATCH (a)-[:ATUOU_EM]->(f:Filme)
RETURN a.nome AS ator, colegas, count(f) AS filmes, round(avg(f.isi), 1) AS isi_medio
ORDER BY colegas DESC;


// ---------------------------------------------------------------------
// B8 (no lugar de P11). A partir de um filme de sucesso equilibrado, quais
//     outros filmes equilibrados tem mais pessoas em comum com ele?
// Referencia: The Hateful Eight, um dos 10 filmes de crime no fim de ano que
//   dao a P11 a sua maior taxa.
// Esperado (grafo/conferir_substitutas.py): 16 filmes; com 2 pessoas em comum
//   (Quentin Tarantino e Samuel L. Jackson): Pulp Fiction, Django Unchained e
//   Jackie Brown
// Conta nomes distintos: quem dirige e atua no mesmo filme vale uma pessoa.
// ---------------------------------------------------------------------

// B8 [RESULT SET]
MATCH (x:Filme)
WITH percentileCont(x.roi, 0.5) AS roi_mediano_geral
MATCH (ref:Filme {titulo: 'The Hateful Eight'})<-[:DIRIGIU|ATUOU_EM]-(pessoa)-[:DIRIGIU|ATUOU_EM]->(f:Filme)
WHERE f <> ref AND f.roi > roi_mediano_geral AND f.critica >= 70 AND f.nota >= 70
WITH f, pessoa ORDER BY pessoa.nome
WITH f, collect(DISTINCT pessoa.nome) AS ligacoes
RETURN f.titulo AS filme, f.ano AS ano, round(f.isi, 1) AS isi,
       size(ligacoes) AS pessoas_em_comum, ligacoes
ORDER BY pessoas_em_comum DESC, isi DESC, filme
LIMIT 10;

// B8 [GRAFO] o filme de referencia, as pessoas e os 16 filmes ligados
MATCH (x:Filme)
WITH percentileCont(x.roi, 0.5) AS roi_mediano_geral
MATCH p = (ref:Filme {titulo: 'The Hateful Eight'})<-[:DIRIGIU|ATUOU_EM]-(pessoa)-[:DIRIGIU|ATUOU_EM]->(f:Filme)
WHERE f <> ref AND f.roi > roi_mediano_geral AND f.critica >= 70 AND f.nota >= 70
RETURN p;


// ---------------------------------------------------------------------
// B9 (no lugar de P12). Quais generos tem o mesmo publico principal
//     (a faixa etaria que mais compra ingressos)?
// Esperado (calculado sobre grafo/import/rel_comprou.csv):
//   35-44 -> Action, Horror, Science Fiction | 25-34 -> Comedy | 45-54 -> Drama
// Exporte o resultado como export/b09_results.csv.
// ---------------------------------------------------------------------

// B9 [RESULT SET]
MATCH (fx:FaixaEtaria)-[c:COMPROU]->(g:Genero)
WITH g, fx, c ORDER BY c.ingressos DESC
WITH g, collect(fx.nome)[0] AS publico_principal
RETURN publico_principal AS faixa_etaria_principal,
       collect(g.nome) AS generos, count(g) AS qtd_generos
ORDER BY qtd_generos DESC, faixa_etaria_principal;

// B9 [GRAFO] cada genero ligado so a faixa etaria que mais compra
MATCH (:FaixaEtaria)-[c:COMPROU]->(g:Genero)
WITH g, max(c.ingressos) AS maior
MATCH p = (:FaixaEtaria)-[c:COMPROU]->(g)
WHERE c.ingressos = maior
RETURN p;


// ---------------------------------------------------------------------
// B10 (no lugar da Meta SMART). Para as 8 combinacoes da regra final,
//     quais diretores tem historico (ate 2010) nelas?
// Esperado: Steven Spielberg 9 filmes, ISI 78.9 | Peter Jackson 4, 86.3 |
//           Robert Zemeckis 4, 83.2 | Andrew Adamson 4, 74.7 | John Glen 4, 70.0
// A primeira parte repete o calculo da regra final da Meta SMART.
// ---------------------------------------------------------------------

// B10 [RESULT SET]
MATCH (f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WHERE f.ano <= 2010
WITH g.nome + ' | ' + j.nome AS combo,
     count(f) AS n,
     avg(CASE WHEN f.prejuizo THEN 1.0 ELSE 0.0 END) AS taxa,
     avg(f.nota) AS nota
WHERE n >= 15
WITH collect({combo: combo, taxa: taxa, nota: nota}) AS historico
MATCH (h:Filme) WHERE h.ano <= 2010
WITH historico, avg(h.nota) AS nota_historica
UNWIND historico AS c
WITH historico, nota_historica, percentileCont(c.taxa, 1.0 / 3) AS corte
WITH [c IN historico WHERE c.taxa <= corte AND c.nota >= nota_historica | c.combo] AS final
MATCH (d:Diretor)-[:DIRIGIU]->(f:Filme)-[:TEM_GENERO {principal: true}]->(g:Genero),
      (f)-[:LANCADO_NA]->(j:Janela)
WHERE f.ano <= 2010 AND (g.nome + ' | ' + j.nome) IN final
WITH d, count(f) AS filmes, avg(f.isi) AS isi,
     collect(DISTINCT g.nome + ' / ' + j.nome) AS combinacoes
WHERE filmes >= 3
RETURN d.nome AS diretor, filmes, round(isi, 1) AS isi_medio, combinacoes
ORDER BY filmes DESC, isi_medio DESC
LIMIT 10;

// B10 [GRAFO] os 3 primeiros diretores e seus filmes de aventura nas
// janelas da regra final (Adventure entra em Fim de Ano, Premiacoes e Verao)
// RETURN p devolve os CAMINHOS (nos + arestas), entao o desenho nao
// depende da opcao "Connect result nodes" do Browser.
MATCH p = (d:Diretor)-[:DIRIGIU]->(f:Filme)-[:LANCADO_NA]->(j:Janela)
WHERE d.nome IN ['Steven Spielberg', 'Peter Jackson', 'Robert Zemeckis']
  AND f.ano <= 2010
  AND j.nome <> 'Regular'
  AND EXISTS { (f)-[:TEM_GENERO {principal: true}]->(:Genero {nome: 'Adventure'}) }
RETURN p;
