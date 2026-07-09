# Startup AWS EC2 - Alta Disponibilidad & SRE

Código recreado a partir de la bitácora de arquitectura. Incluye:

- API FastAPI con endpoints `/health` y `/api/items`.
- PostgreSQL 16 en Docker Compose.
- Red privada Docker para aislar la base de datos.
- Persistencia con `POSTGRES_DATA_DIR`, pensada para `/mnt/ebs/postgres-data` en AWS EC2.
- Healthchecks para API y base de datos.
- Scripts SRE: `backup.sh`, `restore.sh` y `monitor.sh`.
- `.gitignore` para evitar subir `.env`, llaves `.pem`, logs y backups.

## 1. Preparar ambiente

```bash
cp .env.example .env
```

Edita `.env` y cambia la contraseña.

En EC2, crea o verifica la ruta del EBS:

```bash
sudo mkdir -p /mnt/ebs/postgres-data
sudo chown -R $USER:$USER /mnt/ebs/postgres-data
```

Para pruebas locales, puedes cambiar en `.env`:

```env
POSTGRES_DATA_DIR=./data/postgres
```

## 2. Levantar el stack

```bash
docker compose up -d --build
```

Validar contenedores:

```bash
docker compose ps
```

## 3. Probar API

```bash
curl http://localhost:8000/health
curl http://localhost:8000/api/items
```

Crear un item:

```bash
curl -X POST http://localhost:8000/api/items \
  -H "Content-Type: application/json" \
  -d '{"name":"producto-demo","description":"dato persistente"}'
```

## 4. Probar persistencia

```bash
docker compose down
docker compose up -d
curl http://localhost:8000/api/items
```

Los datos deben mantenerse si `POSTGRES_DATA_DIR` apunta al volumen EBS o a una carpeta persistente.

## 5. Backup

```bash
bash scripts/backup.sh
```

El archivo se genera en `backups/` y el registro queda en `logs/backup.log`.

## 6. Restore

```bash
bash scripts/restore.sh backups/postgres_cloudapp_<fecha>.dump
```

El registro queda en `logs/restore.log`.

## 7. Monitor SRE

```bash
bash scripts/monitor.sh
```

El monitor valida 5 muestras de `/health`, disponibilidad 100% y latencia menor a `SLI_THRESHOLD_MS`.

## 8. Prueba de caos sugerida

```bash
docker compose ps
curl http://localhost:8000/health
bash scripts/backup.sh

# Simular falla de API
docker compose stop api
docker compose up -d api
bash scripts/monitor.sh

# Simular borrado y recuperación
bash scripts/restore.sh backups/<ultimo_backup>.dump
bash scripts/monitor.sh
```

## 9. Seguridad

No subir al repositorio:

- `.env`
- `*.pem`
- `backups/`
- `logs/`

Usar siempre `.env.example` como plantilla segura.
