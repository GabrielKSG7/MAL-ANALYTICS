# API pública no Supabase

As marts **agregadas** do projeto ficam disponíveis numa API REST só de leitura, servida pelo
[Supabase](https://supabase.com) (Postgres gerenciado). Decisão e motivos: [ADR 007](adr/007-supabase-camada-de-servico.md).

## Consultar

- **URL base:** `https://mcrhinbqeiasbfvkokpv.supabase.co/rest/v1/`
- **Chave pública (publishable):** `sb_publishable_Yli88BOJGvuSVDYtdW6Qyg_mpGHDVVu`
- **Schema:** `marts` (cabeçalho `Accept-Profile: marts`)

```bash
curl "https://mcrhinbqeiasbfvkokpv.supabase.co/rest/v1/mart_hidden_gems?select=title,mean_score,gem_score&limit=5" \
  -H "apikey: sb_publishable_Yli88BOJGvuSVDYtdW6Qyg_mpGHDVVu" \
  -H "Accept-Profile: marts"
```

No PowerShell, use `curl.exe` e quebre as linhas com crase (`` ` ``).

Filtros e ordenação vão na própria URL (sintaxe do PostgREST):

| Quero | URL |
|---|---|
| Joias escondidas de 2025 | `mart_hidden_gems?season_year=eq.2025` |
| Top 10 estúdios por qualidade | `mart_studio_performance?order=quality_rank.asc&limit=10` |
| Só algumas colunas | `mart_season_trends?select=season_year,season_name,avg_score,top_title` |
| Gêneros em um intervalo de anos | `mart_genre_trends?season_year=gte.2015&season_year=lte.2025` |

Os nomes de coluna de cada mart estão no [dicionário de dados](data-dictionary.md).

## Tabelas públicas

| Mart | Grão |
|---|---|
| `mart_studio_performance` | estúdio |
| `mart_season_trends` | temporada |
| `mart_score_inflation` | ano de estreia |
| `mart_genre_trends` | gênero × ano |
| `mart_drop_rate_by_genre` | gênero |
| `mart_episode_trends` | ano |
| `mart_my_profile_vs_mal` | dimensão do perfil do autor (gênero, estúdio, formato, década) |
| `mart_hidden_gems` | top-N (mesmo recorte do painel público) |

As demais marts (linha a linha: animes, dubladores, staff, franquias) também são publicadas no banco,
mas **sem acesso anônimo**, por causa dos termos de uso das fontes.

## Publicar (manutenção)

1. Rode o pipeline normalmente (`make build` / `.\scripts\tasks.ps1 build`), que gera `data/mal_reports.duckdb`.
2. Defina a senha do banco (uma vez): `setx SUPABASE_DB_PASSWORD "..."` e reabra o terminal.
3. `python scripts/publish_to_supabase.py`
4. Se o script avisar de **tabelas novas**, decida se são agregadas o bastante, ajuste a lista em
   `scripts/supabase_access.sql` e rode o arquivo no SQL Editor do Supabase.

Variáveis opcionais: `SUPABASE_DB_HOST`, `SUPABASE_DB_USER` (Session pooler, botão **Connect** no
dashboard) e `REPORTS_DB_PATH`.

## Segurança

- **RLS ligado em todas as tabelas**; a política `leitura publica` só existe nas marts da lista acima e
  só permite `select`.
- A chave publishable é feita para ficar exposta: sem política, ela não lê nada.
- A senha do banco e a chave `secret` nunca entram no repositório.
