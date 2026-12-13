// 1. RESTRICOES: garantem unicidade e criam indices
CREATE CONSTRAINT filme_sk     IF NOT EXISTS FOR (n:Filme)       REQUIRE n.sk   IS UNIQUE;
CREATE CONSTRAINT diretor_sk   IF NOT EXISTS FOR (n:Diretor)     REQUIRE n.sk   IS UNIQUE;
CREATE CONSTRAINT ator_sk      IF NOT EXISTS FOR (n:Ator)        REQUIRE n.sk   IS UNIQUE;
CREATE CONSTRAINT produtora_sk IF NOT EXISTS FOR (n:Produtora)   REQUIRE n.sk   IS UNIQUE;
CREATE CONSTRAINT genero_sk    IF NOT EXISTS FOR (n:Genero)      REQUIRE n.sk   IS UNIQUE;
CREATE CONSTRAINT janela_nome  IF NOT EXISTS FOR (n:Janela)      REQUIRE n.nome IS UNIQUE;
CREATE CONSTRAINT faixa_nome   IF NOT EXISTS FOR (n:FaixaEtaria) REQUIRE n.nome IS UNIQUE;

// 2. NOS
LOAD CSV WITH HEADERS FROM 'file:///nos_filmes.csv' AS row
MERGE (f:Filme {sk: toInteger(row.sk_filme)})
SET f.titulo       = row.titulo,
    f.data         = date(row.data_lancamento),
    f.ano          = toInteger(row.ano),
    f.orcamento    = toFloat(row.orcamento),
    f.receita      = toFloat(row.receita),
    f.roi          = toFloat(row.roi),
    f.nota         = toFloat(row.nota),
    f.critica      = toFloat(row.critica),
    f.isi          = toFloat(row.isi),
    f.prejuizo     = (row.prejuizo = '1'),
    f.isi_completo = (row.ind_isi_completo = '1')
MERGE (j:Janela {nome: row.janela_mercado})
MERGE (f)-[:LANCADO_NA]->(j);

LOAD CSV WITH HEADERS FROM 'file:///nos_diretores.csv' AS row
MERGE (n:Diretor {sk: toInteger(row.sk_diretor)}) SET n.nome = row.nome;

LOAD CSV WITH HEADERS FROM 'file:///nos_atores.csv' AS row
MERGE (n:Ator {sk: toInteger(row.sk_ator)}) SET n.nome = row.nome;

LOAD CSV WITH HEADERS FROM 'file:///nos_produtoras.csv' AS row
MERGE (n:Produtora {sk: toInteger(row.sk_produtora)}) SET n.nome = row.nome;

LOAD CSV WITH HEADERS FROM 'file:///nos_generos.csv' AS row
MERGE (n:Genero {sk: toInteger(row.sk_genero)}) SET n.nome = row.nome;

// 3. ARESTAS
LOAD CSV WITH HEADERS FROM 'file:///rel_dirigiu.csv' AS row
MATCH (d:Diretor {sk: toInteger(row.sk_diretor)})
MATCH (f:Filme   {sk: toInteger(row.sk_filme)})
MERGE (d)-[:DIRIGIU]->(f);

LOAD CSV WITH HEADERS FROM 'file:///rel_produziu.csv' AS row
MATCH (p:Produtora {sk: toInteger(row.sk_produtora)})
MATCH (f:Filme     {sk: toInteger(row.sk_filme)})
MERGE (p)-[:PRODUZIU]->(f);

LOAD CSV WITH HEADERS FROM 'file:///rel_atuou.csv' AS row
MATCH (a:Ator  {sk: toInteger(row.sk_ator)})
MATCH (f:Filme {sk: toInteger(row.sk_filme)})
MERGE (a)-[r:ATUOU_EM]->(f)
SET r.ordem = toInteger(row.ordem_credito), r.principal = (row.ind_principal = '1');

LOAD CSV WITH HEADERS FROM 'file:///rel_genero.csv' AS row
MATCH (f:Filme  {sk: toInteger(row.sk_filme)})
MATCH (g:Genero {sk: toInteger(row.sk_genero)})
MERGE (f)-[r:TEM_GENERO]->(g)
SET r.principal = (row.ind_principal = '1');

LOAD CSV WITH HEADERS FROM 'file:///rel_comprou.csv' AS row
MATCH (g:Genero {sk: toInteger(row.sk_genero)})
MERGE (fx:FaixaEtaria {nome: row.faixa_etaria})
MERGE (fx)-[c:COMPROU]->(g)
SET c.ingressos = toInteger(row.ingressos), c.taxa_recompra_pct = toFloat(row.taxa_recompra_pct);