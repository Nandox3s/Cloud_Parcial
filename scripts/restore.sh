#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

if [[ $# -lt 1 ]]; then
  echo "Uso: bash scripts/restore.sh backups/postgres_cloudapp_<fecha>.dump" | tee -a logs/restore.log
  exit 1
fi

BACKUP_FILE="$1"

if [[ ! -f "$BACKUP_FILE" ]]; then
  echo "ERROR: No existe el archivo de backup: $BACKUP_FILE" | tee -a logs/restore.log
  exit 1
fi

if [[ ! -f .env ]]; then
  echo "ERROR: No existe .env. Copia .env.example como .env y configura valores reales." | tee -a logs/restore.log
  exit 1
fi

set -a
source .env
set +a

RESTORE_TIMEOUT_SECONDS="${RESTORE_TIMEOUT_SECONDS:-180}"
HEALTH_URL="${HEALTH_URL:-http://localhost:8000/health}"
START_SECONDS="$(date +%s)"

log() {
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*" | tee -a logs/restore.log
}

wait_for_health() {
  local deadline=$(( $(date +%s) + RESTORE_TIMEOUT_SECONDS ))
  until curl -fsS "$HEALTH_URL" >/dev/null 2>&1; do
    if (( $(date +%s) > deadline )); then
      return 1
    fi
    sleep 2
  done
}

log "Inicio restore desde: ${BACKUP_FILE}"
log "Deteniendo API temporalmente para restauracion controlada."
docker compose stop api >/dev/null || true

log "Ejecutando pg_restore --clean --if-exists."
cat "$BACKUP_FILE" | docker compose exec -T \
  -e PGPASSWORD="${POSTGRES_PASSWORD}" \
  db pg_restore \
  --clean \
  --if-exists \
  --no-owner \
  -U "${POSTGRES_USER}" \
  -d "${POSTGRES_DB}"

log "Levantando API nuevamente."
docker compose up -d api >/dev/null

if wait_for_health; then
  END_SECONDS="$(date +%s)"
  DURATION=$(( END_SECONDS - START_SECONDS ))
  log "OK: Servicio recuperado. RTO=${DURATION}s. Healthcheck UP."
else
  log "ERROR: La API no respondio saludable antes de ${RESTORE_TIMEOUT_SECONDS}s."
  exit 1
fi
