#!/usr/bin/env bash
# ==========================================================
# Respalda las dos bases del sistema (tarjeta 19).
#
# Uso, en el SERVIDOR, desde cualquier carpeta (lo corre cron todos
# los dias a las 04:00 de Bolivia; tambien se puede correr a mano):
#   bash /opt/maxpizzapp/scripts/respaldar.sh
#
# QUE HACE
#   1. pg_dump -Fc de la base del negocio y de la de Keycloak, desde
#      el contenedor de PostgreSQL. pg_dump solo lee: el sistema sigue
#      atendiendo mientras corre.
#   2. Verifica cada archivo LEYENDOLO ENTERO con pg_restore (sin
#      restaurarlo en ningun lado): un respaldo cortado o ilegible no
#      cuenta como respaldo.
#   3. Recien verificado, le pone su nombre final:
#      maxpizzapp-AAAA-MM-DD-HHMM.dump y keycloak-AAAA-MM-DD-HHMM.dump
#      (hora UTC, la del servidor). Mientras tanto se llama .parcial.
#   4. Rota: conserva todos los de los ultimos 14 dias y, hasta los
#      35 dias, los del domingo (uno por semana del ultimo mes). Solo
#      borra si los dos respaldos de hoy salieron bien.
#   5. Escribe UNA linea por corrida en /opt/respaldos/respaldos.log:
#      OK con los tamanos, o ERROR con el paso que fallo. Si falla,
#      termina con un codigo distinto de 0.
#
# Las dos bases van juntas porque no sirven por separado: la del
# negocio sin la de Keycloak devuelve los pedidos, pero nadie puede
# entrar; la de Keycloak sin la del negocio, cuentas sin pedidos.
#
# Los archivos quedan solo para root (umask 077): la base del negocio
# tiene nombres y celulares de clientes, y la de Keycloak las
# contrasenas cifradas y las llaves que firman los tokens.
#
# LA TAREA DIARIA (una vez, en el servidor; ver README, paso 8):
#   install -m 644 scripts/maxpizzapp-respaldos.cron /etc/cron.d/maxpizzapp-respaldos
#
# Variables opcionales: RESPALDOS_DIR (por omision /opt/respaldos) y
# CONTENEDOR_BD (por omision maxpizzapp-bd).
# ==========================================================
# -E: la trampa de error vale tambien dentro de las funciones.
set -Eeuo pipefail
umask 077
# cron arranca con un PATH minimo: sin esto, puede no encontrar docker.
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$PATH"

DESTINO="${RESPALDOS_DIR:-/opt/respaldos}"
CONTENEDOR="${CONTENEDOR_BD:-maxpizzapp-bd}"
DIAS_TODOS=14
DIAS_DOMINGOS=35
REGISTRO="$DESTINO/respaldos.log"
MARCA="$(date -u +%F-%H%M)"
PASO="inicio"

mkdir -p "$DESTINO"
chmod 700 "$DESTINO"

registrar() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*" >> "$REGISTRO"; }

# Si cualquier comando falla, queda escrito en que paso y se borran
# los archivos a medias: nunca queda un .dump que parezca bueno sin serlo.
fallo() {
  registrar "ERROR en: $PASO"
  echo "ERROR en: $PASO" >&2
  rm -f "$DESTINO"/*.parcial
}
trap fallo ERR

# Una sola corrida a la vez: la de cron y una a mano no se pisan.
PASO="otra corrida en curso"
exec 9>"$DESTINO/.candado"
if command -v flock > /dev/null; then flock -n 9; fi

TAMANO=""
# $1 = nombre del archivo; $2 = base ("" = la del negocio, POSTGRES_DB del
# contenedor). Las variables se leen DENTRO del contenedor: el usuario y la
# contrasena no aparecen en ningun comando ni en este script.
respaldar() {
  local nombre="$1" base="$2"
  local archivo="$DESTINO/$nombre-$MARCA.dump"
  PASO="pg_dump de $nombre"
  docker exec "$CONTENEDOR" sh -c 'pg_dump -Fc -U "$POSTGRES_USER" -d "${1:-$POSTGRES_DB}"' sh "$base" \
    > "$archivo.parcial"
  PASO="verificar $nombre"
  [ -s "$archivo.parcial" ]
  docker exec -i "$CONTENEDOR" pg_restore -f /dev/null < "$archivo.parcial"
  mv "$archivo.parcial" "$archivo"
  TAMANO="$(du -h "$archivo" | cut -f1)"
}

respaldar maxpizzapp ""
NEGOCIO="$TAMANO"
respaldar keycloak keycloak
IDENTIDAD="$TAMANO"

# Rotacion: la fecha sale del NOMBRE del archivo, no de la del sistema de
# archivos, que cambia si alguien copia o toca el archivo.
PASO="rotar"
AHORA="$(date -u +%s)"
BORRADOS=0
for archivo in "$DESTINO"/maxpizzapp-*.dump "$DESTINO"/keycloak-*.dump; do
  [ -e "$archivo" ] || continue
  fecha="$(basename "$archivo" | sed -nE 's/^(maxpizzapp|keycloak)-([0-9]{4}-[0-9]{2}-[0-9]{2})-[0-9]{4}\.dump$/\2/p')"
  [ -n "$fecha" ] || continue  # un nombre que no es de este script: no se toca
  dias=$(( (AHORA - $(date -u -d "$fecha" +%s)) / 86400 ))
  dia_semana="$(date -u -d "$fecha" +%u)"  # 7 = domingo
  if [ "$dias" -ge "$DIAS_DOMINGOS" ] || { [ "$dias" -ge "$DIAS_TODOS" ] && [ "$dia_semana" != 7 ]; }; then
    rm -f "$archivo"
    BORRADOS=$((BORRADOS + 1))
  fi
done

PASO="registro"
CONSERVADOS="$(ls -1 "$DESTINO"/*.dump | wc -l)"
registrar "OK maxpizzapp-$MARCA.dump=$NEGOCIO keycloak-$MARCA.dump=$IDENTIDAD borrados=$BORRADOS conservados=$CONSERVADOS"
echo "Respaldo $MARCA verificado: negocio $NEGOCIO, Keycloak $IDENTIDAD; $BORRADOS viejos borrados, $CONSERVADOS archivos en $DESTINO"
