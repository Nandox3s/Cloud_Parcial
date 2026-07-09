#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p backups logs

if [[ ! -f .env ]]; then
  echo "ERROR: No existe .env. Copia .env.example como .env y configura valores reales." | tee -a logs/backup.log
  exit 1
fi

set -a
source .env
set +a

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="backups/postgres_cloudapp_${TIMESTAMP}.dump"

{
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Inicio backup: ${BACKUP_FILE}"

  docker compose exec -T \
    -e PGPASSWORD="${POSTGRES_PASSWORD}" \
    db pg_dump \
    -U "${POSTGRES_USER}" \
    -d "${POSTGRES_DB}" \
    -Fc > "${BACKUP_FILE}"

  if [[ ! -s "${BACKUP_FILE}" ]]; then
    echo "ERROR: El backup se genero vacio."
    rm -f "${BACKUP_FILE}"
    exit 1
  fi

  echo "OK: Backup creado correctamente: ${BACKUP_FILE}"
  echo "Tamaño: $(du -h "${BACKUP_FILE}" | awk '{print $1}')"
} | tee -a logs/backup.log
