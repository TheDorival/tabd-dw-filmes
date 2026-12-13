SET search_path TO sch_dw_filmes;

-- NOS -------------------------------------------------------------
COPY (SELECT sk_filme, titulo, data_lancamento, ano, janela_mercado,
             orcamento, receita, roi, nota, critica, isi,
             prejuizo::int AS prejuizo, ind_isi_completo
        FROM vw_filme)
  TO '/grafo/import/nos_filmes.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_diretor, nome_diretor AS nome FROM dim_diretor d
       WHERE EXISTS (SELECT 1 FROM ft_desempenho_filme f WHERE f.sk_diretor = d.sk_diretor))
  TO '/grafo/import/nos_diretores.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_ator, nome_ator AS nome FROM dim_ator a
       WHERE EXISTS (SELECT 1 FROM br_filme_ator b WHERE b.sk_ator = a.sk_ator))
  TO '/grafo/import/nos_atores.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_produtora, nome_produtora AS nome FROM dim_produtora p
       WHERE EXISTS (SELECT 1 FROM ft_desempenho_filme f WHERE f.sk_produtora = p.sk_produtora))
  TO '/grafo/import/nos_produtoras.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_genero, nome_genero AS nome FROM dim_genero)
  TO '/grafo/import/nos_generos.csv' WITH (FORMAT csv, HEADER);

-- ARESTAS ---------------------------------------------------------
COPY (SELECT sk_diretor, sk_filme FROM ft_desempenho_filme)
  TO '/grafo/import/rel_dirigiu.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_produtora, sk_filme FROM ft_desempenho_filme)
  TO '/grafo/import/rel_produziu.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_ator, sk_filme, ordem_credito, ind_principal FROM br_filme_ator)
  TO '/grafo/import/rel_atuou.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT sk_filme, sk_genero, ind_principal FROM br_filme_genero)
  TO '/grafo/import/rel_genero.csv' WITH (FORMAT csv, HEADER);

COPY (SELECT c.faixa_etaria, v.sk_genero, COUNT(*) AS ingressos,
             ROUND(100.0 * AVG(v.ind_recompra), 1) AS taxa_recompra_pct
        FROM ft_vendas_ingressos v
        JOIN dim_cliente c ON c.sk_cliente = v.sk_cliente
       GROUP BY c.faixa_etaria, v.sk_genero)
  TO '/grafo/import/rel_comprou.csv' WITH (FORMAT csv, HEADER);