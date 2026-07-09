#!/usr/bin/env bash
set -euo pipefail

# Este script NO monta el disco EBS desde cero.
# Solo prepara la carpeta esperada por la bitacora cuando el volumen ya esta montado.

POSTGRES_DATA_DIR="${POSTGRES_DATA_DIR:-/mnt/ebs/postgres-data}"

sudo mkdir -p "$POSTGRES_DATA_DIR"
sudo chown -R "$USER:$USER" "$POSTGRES_DATA_DIR"
chmod 700 "$POSTGRES_DATA_DIR"

echo "OK: carpeta persistente preparada en $POSTGRES_DATA_DIR"
echo "Verifica con: df -h | grep /mnt/ebs"
