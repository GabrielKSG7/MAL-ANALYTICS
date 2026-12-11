"""Publica as marts de analytics no Supabase (Postgres gerenciado).

O DuckDB continua sendo o motor do pipeline; o Supabase é só a camada de serviço.
Lê a cópia de consulta (`data/mal_reports.duckdb`, gerada por `malpipe publish`) e copia
o schema `analytics` para o schema `marts` do projeto no Supabase.

- Tabela nova: criada com CREATE TABLE AS (nasce fechada: RLS e permissões em
  scripts/supabase_access.sql decidem o que fica público).
- Tabela existente: DELETE + INSERT, preservando permissões e políticas de RLS.

Uso (da raiz do repositório):
    $env:SUPABASE_DB_PASSWORD = "..."     # ou setx, uma vez
    python scripts/publish_to_supabase.py

Variáveis de ambiente:
    SUPABASE_DB_PASSWORD  (obrigatória) senha do banco
    SUPABASE_DB_HOST      host do Session pooler (padrão abaixo)
    SUPABASE_DB_USER      usuário do pooler, no formato postgres.<project-ref>
    REPORTS_DB_PATH       caminho da cópia de consulta do DuckDB
"""

import os
import sys
from pathlib import Path

import duckdb

RAIZ = Path(__file__).resolve().parent.parent
DUCKDB_PATH = os.environ.get("REPORTS_DB_PATH", str(RAIZ / "data" / "mal_reports.duckdb"))
SCHEMA_ORIGEM = "analytics"
SCHEMA_DESTINO = "marts"

HOST = os.environ.get("SUPABASE_DB_HOST", "aws-1-sa-east-1.pooler.supabase.com")
USER = os.environ.get("SUPABASE_DB_USER", "postgres.mcrhinbqeiasbfvkokpv")
PWD = os.environ.get("SUPABASE_DB_PASSWORD")


def main() -> None:
    if not PWD:
        sys.exit("Defina SUPABASE_DB_PASSWORD antes de rodar.")

    con = duckdb.connect(DUCKDB_PATH)
    con.execute("INSTALL postgres; LOAD postgres;")
    try:
        con.execute(
            f"ATTACH 'host={HOST} port=5432 dbname=postgres user={USER} "
            f"password={PWD} sslmode=require' AS sb (TYPE postgres)"
        )
    except duckdb.Error as e:
        # o DuckDB repete a connection string inteira no erro: nunca mostrar a senha
        sys.exit(f"Falha ao conectar no Supabase: {str(e).replace(PWD, '***')}")

    origem = [
        r[0]
        for r in con.execute(
            "select table_name from duckdb_tables() "
            "where database_name = current_database() and schema_name = ? order by 1",
            [SCHEMA_ORIGEM],
        ).fetchall()
    ]
    destino = {
        r[0]
        for r in con.execute(
            "select table_name from duckdb_tables() where database_name = 'sb' and schema_name = ?",
            [SCHEMA_DESTINO],
        ).fetchall()
    }

    novas = []
    for t in origem:
        if t in destino:
            con.execute(f"DELETE FROM sb.{SCHEMA_DESTINO}.{t}")
            con.execute(f"INSERT INTO sb.{SCHEMA_DESTINO}.{t} SELECT * FROM {SCHEMA_ORIGEM}.{t}")
        else:
            con.execute(f"CREATE TABLE sb.{SCHEMA_DESTINO}.{t} AS SELECT * FROM {SCHEMA_ORIGEM}.{t}")
            novas.append(t)
        n = con.execute(f"SELECT count(*) FROM {SCHEMA_ORIGEM}.{t}").fetchone()[0]
        print(f"ok: {t} ({n} linhas)")

    print(f"\n{len(origem)} tabelas publicadas em {SCHEMA_DESTINO}.")
    if novas:
        print("Tabelas novas (fechadas até rodar scripts/supabase_access.sql):", ", ".join(novas))


if __name__ == "__main__":
    main()
