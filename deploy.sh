#!/bin/bash
# pipefail: sin esto, "pg_dump | gzip" da éxito aunque pg_dump falle y el backup queda vacío
set -eo pipefail

# ===========================================
# MiLiga (many-champs) - Deploy Script
# ===========================================
# Postgres/Redis son compartidos con otra app (docker-compose.shared.yml)
# y Caddy (docker-compose.proxy.yml) corren aparte, una sola vez en el droplet.
#
# Usage:
#   Deploy/update:  ./deploy.sh update
#   View logs:      ./deploy.sh logs [service]
#   DB backup:      ./deploy.sh backup
#   DB restore:     ./deploy.sh restore <file>
#   Status:         ./deploy.sh status
#   Stop:           ./deploy.sh stop

COMPOSE="docker compose -f docker-compose.prod.yml"
SERVICE="app"
PGSQL_CONTAINER="shared_postgres"
BACKUP_DIR="./backups"
BACKUPS_TO_KEEP=7
HEALTH_TIMEOUT=120

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# El nombre de la base sale del .env de produccion (antes solo se leia del shell,
# que no lo tiene, y siempre caia en el valor por defecto)
env_value() { grep -E "^$1=" .env 2>/dev/null | tail -n1 | cut -d= -f2- | tr -d '"'"'"; }
DB_NAME="$(env_value DB_DATABASE)"
DB_NAME="${DB_NAME:-many_champs}"

cmd_update() {
    [ -f .env ] || error ".env no encontrado. Configura .env de produccion primero."
    docker network inspect shared_net >/dev/null 2>&1 || error "Red shared_net no existe. Levanta docker-compose.shared.yml y docker-compose.proxy.yml primero."

    # Variables que el rebrand necesita en produccion (sin ellas se cierran todas las sesiones)
    for var in SESSION_COOKIE CACHE_PREFIX REDIS_PREFIX APP_URL; do
        [ -n "$(env_value "$var")" ] || error "Falta $var en .env (ver .env.example)."
    done

    if [ -d .git ]; then
        log "Actualizando codigo..."
        git pull --ff-only origin main
    fi

    log "Construyendo imagen..."
    # --pull: baja la imagen base aunque haya una con la misma etiqueta en cache
    $COMPOSE build --pull

    # El entrypoint corre las migraciones al arrancar: respaldo antes de tocar la base
    log "Respaldo previo a las migraciones..."
    cmd_backup

    log "Levantando servicios..."
    $COMPOSE up -d --remove-orphans

    wait_healthy

    log "Limpiando imagenes sin uso..."
    docker image prune -f >/dev/null

    log "Deploy completo. PHP en el contenedor: $($COMPOSE exec -T "$SERVICE" php -r 'echo PHP_VERSION;')"
}

# Espera a que el healthcheck del contenedor pase; si no, muestra los logs y falla
wait_healthy() {
    local cid status elapsed=0
    cid="$($COMPOSE ps -q "$SERVICE")"
    [ -n "$cid" ] || error "El contenedor '$SERVICE' no esta corriendo."

    log "Esperando healthcheck (max ${HEALTH_TIMEOUT}s)..."
    while [ "$elapsed" -lt "$HEALTH_TIMEOUT" ]; do
        status="$(docker inspect -f '{{.State.Health.Status}}' "$cid" 2>/dev/null || echo unknown)"
        case "$status" in
            healthy) log "Contenedor sano."; return 0 ;;
            unhealthy) break ;;
        esac
        sleep 5
        elapsed=$((elapsed + 5))
    done

    $COMPOSE logs --tail=80 "$SERVICE"
    error "El contenedor no quedo sano (estado: $status). Revisa los logs de arriba; el backup previo esta en $BACKUP_DIR."
}

cmd_backup() {
    mkdir -p "$BACKUP_DIR"
    local timestamp file
    timestamp=$(date +%Y%m%d_%H%M%S)
    file="$BACKUP_DIR/${DB_NAME}_${timestamp}.sql.gz"

    log "Respaldando base de datos '$DB_NAME'..."
    # --clean --if-exists: el backup se puede restaurar sobre una base con datos
    if ! docker exec "$PGSQL_CONTAINER" pg_dump -U postgres -d "$DB_NAME" --clean --if-exists | gzip > "$file"; then
        rm -f "$file"
        error "pg_dump fallo. No se borraron backups anteriores."
    fi

    # Solo se rota si el backup nuevo es valido: un backup roto no debe borrar los buenos
    if ! gzip -t "$file" 2>/dev/null || [ "$(gzip -dc "$file" | head -c 1 | wc -c)" -eq 0 ]; then
        rm -f "$file"
        error "El backup salio vacio o corrupto. No se borraron backups anteriores."
    fi
    log "Backup guardado en $file ($(du -h "$file" | cut -f1))"

    ls -t "$BACKUP_DIR"/"${DB_NAME}"_*.sql.gz 2>/dev/null | tail -n +$((BACKUPS_TO_KEEP + 1)) | xargs -r rm
}

cmd_restore() {
    local backup_file=$1
    [ -z "$backup_file" ] && error "Uso: ./deploy.sh restore <archivo.sql.gz>"
    [ -f "$backup_file" ] || error "Archivo no encontrado: $backup_file"
    gzip -t "$backup_file" || error "El archivo esta corrupto: $backup_file"

    warn "Esto SOBRESCRIBE la base '$DB_NAME'. La app se detiene mientras tanto. Continuar? (y/N)"
    read -r confirm
    [ "$confirm" = "y" ] || exit 0

    log "Deteniendo la app..."
    $COMPOSE stop "$SERVICE"

    log "Restaurando '$DB_NAME'..."
    # Todo o nada: si una sentencia falla se revierte y la base queda como estaba
    if ! gunzip -c "$backup_file" | docker exec -i "$PGSQL_CONTAINER" psql -U postgres -d "$DB_NAME" \
        -v ON_ERROR_STOP=1 --single-transaction --quiet; then
        $COMPOSE start "$SERVICE"
        error "La restauracion fallo y se revirtio; la base quedo como estaba y la app se volvio a levantar."
    fi

    log "Levantando la app..."
    $COMPOSE start "$SERVICE"
    wait_healthy
    log "Restaurado."
}

cmd_logs() {
    if [ -n "${1:-}" ]; then
        $COMPOSE logs -f "$1"
    else
        $COMPOSE logs -f
    fi
}

cmd_status() { $COMPOSE ps; }
cmd_stop() { $COMPOSE down; log "Servicios detenidos."; }

case "${1:-help}" in
    update)  cmd_update ;;
    logs)    cmd_logs "${2:-}" ;;
    backup)  cmd_backup ;;
    restore) cmd_restore "${2:-}" ;;
    status)  cmd_status ;;
    stop)    cmd_stop ;;
    *)
        echo "Uso: $0 <update|logs|backup|restore|status|stop>"
        ;;
esac
