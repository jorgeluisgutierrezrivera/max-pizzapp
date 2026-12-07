#!/usr/bin/env bash
# ==========================================================
# Ensaya la restauracion COMPLETA a partir de los dos respaldos (tarjeta 19).
#
# Uso, desde la raiz del repositorio (Git Bash en Windows o Linux), con
# Docker en marcha, en una maquina que NO es produccion:
#   bash scripts/ensayar-restauracion.sh CARPETA/maxpizzapp-AAAA-MM-DD-HHMM.dump CARPETA/keycloak-AAAA-MM-DD-HHMM.dump
#
# Pide la contrasena de las cuentas con que se entra (por omision
# recepcion.demo y cocina.demo, que comparten contrasena) sin mostrarla.
# Para otras cuentas: USUARIO_RECEPCION=... USUARIO_COCINA=... antes del
# comando; si sus contrasenas son distintas, se corre una vez por cuenta.
#
# QUE HACE, midiendo el tiempo de punta a punta
#   1. Una base PostgreSQL 17 vacia, en un proyecto de Docker aparte
#      (docker/docker-compose.ensayo.yml): no toca produccion ni ninguna
#      instalacion local.
#   2. Restaura las dos bases con pg_restore --exit-on-error y cuenta sus
#      filas (para compararlas con las de produccion al sacar el respaldo).
#   3. Levanta Keycloak y la API SOBRE LO RESTAURADO.
#   4. pruebas/restauracion/probar_restauracion.py: Recepcion inicia
#      sesion con una cuenta del respaldo y registra un pedido; Cocina lo
#      ve en su cola y lo empieza.
#   5. Borra TODO lo del ensayo (contenedores, red y la base con sus
#      datos), salga bien o mal. Los .dump no se tocan.
#
# Con CONSERVAR=1 no borra nada al final (para mirar a mano); despues:
#   docker compose -p maxpizzapp-ensayo -f docker/docker-compose.ensayo.yml down -v
# ==========================================================
set -euo pipefail

NEGOCIO="${1:?Uso: bash scripts/ensayar-restauracion.sh maxpizzapp-....dump keycloak-....dump}"
IDENTIDAD="${2:?Uso: bash scripts/ensayar-restauracion.sh maxpizzapp-....dump keycloak-....dump}"
for f in "$NEGOCIO" "$IDENTIDAD"; do [ -s "$f" ] || { echo "No existe o esta vacio: $f" >&2; exit 1; }; done

cd "$(dirname "$0")/.."
export ENSAYO_KEYCLOAK_PORT="${ENSAYO_KEYCLOAK_PORT:-8183}"
export ENSAYO_API_PORT="${ENSAYO_API_PORT:-3013}"
COMPOSE=(docker compose -p maxpizzapp-ensayo -f docker/docker-compose.ensayo.yml)
PYTHON="$(command -v python3 || command -v python)"

read -rsp "Contrasena de ${USUARIO_RECEPCION:-recepcion.demo} y ${USUARIO_COCINA:-cocina.demo} (no se muestra): " CLAVE
echo
[ -n "$CLAVE" ] || { echo "Sin contrasena no se puede probar el inicio de sesion." >&2; exit 1; }

# La contrasena de la base del ensayo: nueva cada vez, en ningun archivo.
ENSAYO_BD_CLAVE="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
export ENSAYO_BD_CLAVE

limpiar() {
  if [ "${CONSERVAR:-0}" = 1 ]; then
    echo "==> CONSERVAR=1: el ensayo sigue en pie (Keycloak en :$ENSAYO_KEYCLOAK_PORT, API en :$ENSAYO_API_PORT)"
  else
    echo "==> Borrando el ensayo (contenedores, red y base)"
    "${COMPOSE[@]}" down -v --remove-orphans > /dev/null 2>&1 || true
  fi
}
trap limpiar EXIT

# La imagen de la API se arma antes de medir: compilarla no es parte de restaurar.
echo "==> 0. Imagen de la API (no cuenta en el tiempo)"
"${COMPOSE[@]}" build -q backend

segundos() { echo $(( $(date +%s) - INICIO )); }
INICIO="$(date +%s)"

echo "==> 1. Base vacia"
"${COMPOSE[@]}" up -d --wait postgres
BD="$("${COMPOSE[@]}" ps -q postgres)"

echo "==> 2. Restaurando las dos bases ($(segundos) s)"
# Por la entrada estandar: sin docker cp, que en Git Bash cambia las rutas /tmp.
# --no-owner y --no-privileges: todo queda a nombre del usuario del ensayo, porque
# el de produccion aca no existe. --exit-on-error: una base a medias no pasa.
docker exec "$BD" createdb -U ensayo keycloak
docker exec -i "$BD" pg_restore -U ensayo -d maxpizzapp --no-owner --no-privileges --exit-on-error < "$NEGOCIO"
docker exec -i "$BD" pg_restore -U ensayo -d keycloak --no-owner --no-privileges --exit-on-error < "$IDENTIDAD"
echo "    filas restauradas (comparar con las de produccion):"
docker exec "$BD" psql -U ensayo -d maxpizzapp -c "select (select count(*) from producto) productos, (select count(*) from cliente) clientes, (select count(*) from pedido) pedidos, (select count(*) from detalle_pedido) lineas, (select count(*) from historial_estado) historial"
docker exec "$BD" psql -U ensayo -d keycloak -c "select r.name realm, count(u.id) cuentas from realm r left join user_entity u on u.realm_id = r.id group by r.name order by r.name"

echo "==> 3. Keycloak y la API sobre lo restaurado ($(segundos) s; Keycloak tarda en arrancar)"
"${COMPOSE[@]}" up -d --wait keycloak backend

echo "==> 4. Inicio de sesion y pedido ($(segundos) s)"
KEYCLOAK_URL="http://localhost:$ENSAYO_KEYCLOAK_PORT" \
API_URL="http://localhost:$ENSAYO_API_PORT/api/v1" \
KEYCLOAK_DEMO_PASSWORD="$CLAVE" PYTHONIOENCODING=utf-8 \
  "$PYTHON" pruebas/restauracion/probar_restauracion.py

echo "==> Restauracion completa ensayada: de la base vacia al pedido en cocina, $(segundos) s"
