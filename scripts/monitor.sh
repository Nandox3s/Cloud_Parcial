#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p logs

if [[ -f .env ]]; then
  set -a
  source .env
  set +a
fi

HEALTH_URL="${HEALTH_URL:-http://localhost:8000/health}"
SLI_THRESHOLD_MS="${SLI_THRESHOLD_MS:-500}"
SAMPLES="${SAMPLES:-5}"
SLEEP_SECONDS="${SLEEP_SECONDS:-1}"

log() {
  echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] $*" | tee -a logs/monitor.log
}

success=0
total_ms=0
max_ms=0
violations=0

log "Inicio monitoreo SRE: url=${HEALTH_URL}, muestras=${SAMPLES}, umbral=${SLI_THRESHOLD_MS}ms"

docker compose ps | tee -a logs/monitor.log || true

for i in $(seq 1 "$SAMPLES"); do
  result="$(curl -sS -o /tmp/health_body.txt -w '%{http_code} %{time_total}' "$HEALTH_URL" || true)"
  http_code="$(echo "$result" | awk '{print $1}')"
  time_total="$(echo "$result" | awk '{print $2}')"

  if [[ -z "$http_code" || "$http_code" == "000" || -z "$time_total" ]]; then
    latency_ms=999999
  else
    latency_ms="$(awk -v seconds="$time_total" 'BEGIN { printf "%d", seconds * 1000 }')"
  fi

  total_ms=$(( total_ms + latency_ms ))
  if (( latency_ms > max_ms )); then
    max_ms=$latency_ms
  fi

  if [[ "$http_code" == "200" ]]; then
    success=$(( success + 1 ))
  fi

  if [[ "$http_code" != "200" || "$latency_ms" -gt "$SLI_THRESHOLD_MS" ]]; then
    violations=$(( violations + 1 ))
    log "Muestra ${i}: VIOLACION SLI http=${http_code} latencia=${latency_ms}ms body=$(cat /tmp/health_body.txt 2>/dev/null || true)"
  else
    log "Muestra ${i}: OK http=${http_code} latencia=${latency_ms}ms"
  fi

  sleep "$SLEEP_SECONDS"
done

avg_ms=$(( total_ms / SAMPLES ))
availability="$(awk -v ok="$success" -v total="$SAMPLES" 'BEGIN { printf "%.0f", (ok/total)*100 }')"

log "Resultado: availability=${availability}% avg=${avg_ms}ms max=${max_ms}ms violations=${violations}"

if [[ "$availability" == "100" && "$violations" == "0" ]]; then
  log "Monitoring passed: availability=100% and /health stayed under ${SLI_THRESHOLD_MS}ms across ${SAMPLES} samples"
  exit 0
fi

log "Monitoring failed: revisar disponibilidad, latencia o healthchecks."
exit 1
