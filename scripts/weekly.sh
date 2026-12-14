#!/usr/bin/env bash
# Coleta semanal do MAL Analytics no Linux/WSL - equivalente a `scripts/tasks.ps1 weekly`
# e a `make weekly`: coleta (temporadas recentes + sua lista) -> dbt build -> recomendador
# -> copia de consulta (publish) -> dados do painel publico (site).
#
# Uso:   ./scripts/weekly.sh
# Log:   logs/weekly-AAAA-MM-DD.log
# Agendamento pelo Windows: .\scripts\register-weekly-task.ps1 -Wsl
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Usa o venv do projeto mesmo sem ativa-lo (ex.: quando roda pelo Agendador do Windows).
if [[ -d "$ROOT/.venv/bin" ]]; then
  export PATH="$ROOT/.venv/bin:$PATH"
fi

mkdir -p logs
LOG="logs/weekly-$(date +%F).log"
exec > >(tee -a "$LOG") 2>&1

echo "=== $(date '+%F %T') - inicio da coleta semanal ==="
malpipe weekly
malpipe dbt build
malpipe recommend
malpipe publish
malpipe site
echo "=== $(date '+%F %T') - fim (ok) ==="
