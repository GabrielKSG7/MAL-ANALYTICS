-- Acesso público às marts no Supabase (idempotente: pode rodar de novo a qualquer momento).
-- Rodar no SQL Editor do Supabase depois de publicar tabelas novas.
--
-- Regra (ver docs/adr/007-supabase-camada-de-servico.md): só marts AGREGADAS ficam abertas
-- para leitura anônima. Marts linha a linha (animes, dubladores, staff) ficam fechadas,
-- respeitando os termos de uso das fontes (MAL, AniList), que não permitem redistribuir a base.

create schema if not exists marts;
grant usage on schema marts to anon, authenticated;

-- tabelas novas nascem fechadas; abrir é decisão explícita (lista abaixo)
alter default privileges in schema marts revoke select on tables from anon, authenticated;

do $$
declare
  publicas text[] := array[
    'mart_studio_performance',   -- agregado por estúdio
    'mart_season_trends',        -- agregado por temporada
    'mart_score_inflation',      -- distribuição de notas por ano
    'mart_genre_trends',         -- gênero × ano
    'mart_drop_rate_by_genre',   -- agregado por gênero
    'mart_episode_trends',       -- agregado por ano
    'mart_my_profile_vs_mal',    -- perfil do autor, agregado por gênero/estúdio/formato/década
    'mart_hidden_gems'           -- top-N, o mesmo recorte do painel público
  ];
  t record;
begin
  for t in select tablename from pg_tables where schemaname = 'marts' loop
    execute format('alter table marts.%I enable row level security', t.tablename);
    execute format('drop policy if exists "leitura publica" on marts.%I', t.tablename);
    if t.tablename = any(publicas) then
      execute format('grant select on marts.%I to anon, authenticated', t.tablename);
      execute format(
        'create policy "leitura publica" on marts.%I for select to anon, authenticated using (true)',
        t.tablename);
    else
      execute format('revoke select on marts.%I from anon, authenticated', t.tablename);
    end if;
  end loop;
end $$;
