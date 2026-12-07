#!/usr/bin/env bash
# ==========================================================
# Trae a esta computadora el ultimo respaldo del servidor (tarjeta 19).
#
# Uso, desde la raiz del repositorio (Git Bash en Windows):
#   bash scripts/traer-respaldos.sh root@IP-DEL-SERVIDOR [CARPETA]
#
# Un respaldo que vive solo en el servidor se pierde con el servidor:
# esta es la copia de afuera (D-87). Usa el mismo acceso por llave SSH
# con el que ya se administra el servidor, asi que no hace falta guardar
# ninguna credencial nueva alla.
#
# QUE HACE
#   1. Pregunta al servidor cual es el ultimo par de respaldos
#      (negocio y Keycloak, con la misma fecha y hora).
#   2. Si ya estan en CARPETA, no hace nada.
#   3. Si no, los copia y compara su huella SHA-256 con la del
#      servidor: una copia que no coincide se borra y se avisa.
#
# CARPETA, por omision ~/respaldos-maxpizzapp: SIEMPRE fuera del
# repositorio. Los respaldos tienen datos de clientes y las llaves de
# Keycloak: no se suben a ningun lado ni se comparten.
# ==========================================================
set -euo pipefail

DESTINO="${1:?Uso: bash scripts/traer-respaldos.sh root@IP-DEL-SERVIDOR [CARPETA]}"
CARPETA="${2:-$HOME/respaldos-maxpizzapp}"
REMOTA=/opt/respaldos

mkdir -p "$CARPETA"

# El ultimo respaldo de la base del negocio que tenga su par de Keycloak.
MARCA="$(ssh "$DESTINO" "cd $REMOTA && for f in \$(ls -1r maxpizzapp-*.dump); do m=\${f#maxpizzapp-}; m=\${m%.dump}; [ -f keycloak-\$m.dump ] && { echo \$m; break; }; done")"
[ -n "$MARCA" ] || { echo "El servidor no tiene ningun par de respaldos en $REMOTA" >&2; exit 1; }
echo "==> Ultimo respaldo del servidor: $MARCA (hora UTC)"

for base in maxpizzapp keycloak; do
  archivo="$base-$MARCA.dump"
  if [ -f "$CARPETA/$archivo" ]; then
    echo "    $archivo ya estaba en $CARPETA"
    continue
  fi
  scp -q "$DESTINO:$REMOTA/$archivo" "$CARPETA/$archivo.parcial"
  remota="$(ssh "$DESTINO" "sha256sum $REMOTA/$archivo" | cut -d' ' -f1)"
  local_="$(sha256sum "$CARPETA/$archivo.parcial" | cut -d' ' -f1)"
  if [ "$remota" != "$local_" ]; then
    rm -f "$CARPETA/$archivo.parcial"
    echo "La copia de $archivo no coincide con la del servidor: se borro. Volver a correr." >&2
    exit 1
  fi
  mv "$CARPETA/$archivo.parcial" "$CARPETA/$archivo"
  echo "    $archivo copiado y verificado (SHA-256 igual al del servidor)"
done
echo "==> Listo, en $CARPETA"
