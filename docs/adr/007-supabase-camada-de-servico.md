# ADR 007 — Supabase como camada de serviço das marts agregadas

**Status:** aceito · **Data:** 2026-12

## Contexto

O painel público (ADR 006) é um retrato estático: bom para leitura, mas não permite consultar os
dados com filtros próprios nem consumi-los de outro lugar (notebook, outro site, Power BI na nuvem).
O DuckDB é um arquivo local e não serve consultas pela internet. Ao mesmo tempo, os termos das fontes
(MAL, AniList) não permitem redistribuir a base linha a linha.

## Decisão

- **DuckDB continua sendo o motor.** O dbt não muda; nenhum modelo precisa ser portado para Postgres.
- **Supabase (Postgres 17, região São Paulo) como camada de serviço.** `scripts/publish_to_supabase.py`
  copia o schema `analytics` da cópia de consulta (`mal_reports.duckdb`) para o schema `marts`, usando a
  extensão `postgres` do DuckDB (`ATTACH ... (TYPE postgres)`). Tabela existente é atualizada com
  DELETE + INSERT, para preservar permissões e políticas.
- **API REST gerada pelo Supabase (PostgREST)** sobre o schema `marts`, só leitura.
- **Só agregados são públicos.** Row Level Security ligado em todas as tabelas; política de leitura
  anônima apenas nas marts agregadas (estúdio, temporada, gênero, ano, top-N). Marts linha a linha
  (animes, dubladores, staff, franquias) ficam no banco, mas fechadas. A regra está versionada em
  `scripts/supabase_access.sql`, idempotente.
- **Tabelas novas nascem fechadas** (`alter default privileges ... revoke`): abrir uma mart é decisão
  explícita, registrada na lista do SQL.
- **Segredos fora do Git:** senha do banco só em variável de ambiente; a chave *publishable* pode
  aparecer no README, porque o RLS limita o que ela lê.

## Consequências

- Os dados agregados podem ser consultados ao vivo, com filtro, ordenação e paginação pela URL.
- Publicar é um passo extra depois do build (`python scripts/publish_to_supabase.py`).
- Plano gratuito: projeto pausa após um período sem uso; reativar pelo dashboard não perde dados.
- Abrir uma mart nova exige rever se ela é agregada o bastante para os termos das fontes.
