# -*- coding: utf-8 -*-
"""Comprueba que el sistema RESTAURADO atiende: inicio de sesion y pedido (tarjeta 19).

La corre scripts/ensayar-restauracion.sh, con el sistema levantado a partir de los dos
respaldos. Recorre lo mismo que hace el local en una noche:

  1. Recepcion inicia sesion con una cuenta QUE VIENE DEL RESPALDO, por el mismo flujo
     del navegador (pantalla de acceso de Keycloak, codigo de autorizacion y PKCE). Si
     el respaldo de Keycloak no trajo las cuentas, las contrasenas o las llaves de firma,
     esto falla aca o en el paso siguiente.
  2. Lee la carta restaurada y registra un pedido (una pizza entera, para llevar).
  3. Cocina inicia sesion, lo ve en su cola y lo empieza.

Variables (las pone el script): KEYCLOAK_URL, API_URL, KEYCLOAK_DEMO_PASSWORD (la
contrasena de las cuentas, leida sin mostrarla; nunca se imprime), y opcionales
USUARIO_RECEPCION y USUARIO_COCINA (por omision recepcion.demo y cocina.demo).

El pedido queda solo en la base del ensayo, que el script borra al terminar.
"""
import importlib.util
import json
import os
import sys
import time
import urllib.error
import urllib.request

AQUI = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    'identidad', os.path.join(AQUI, '..', 'identidad', 'probar_acceso_pkce.py'))
identidad = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(identidad)

API = os.environ['API_URL'].rstrip('/')
RECEPCION = os.environ.get('USUARIO_RECEPCION', 'recepcion.demo')
COCINA = os.environ.get('USUARIO_COCINA', 'cocina.demo')
INICIO = time.monotonic()
fallas = []


def llamar(metodo, ruta, token, cuerpo=None):
    datos = None if cuerpo is None else json.dumps(cuerpo).encode('utf-8')
    peticion = urllib.request.Request(API + ruta, method=metodo, data=datos)
    peticion.add_header('Content-Type', 'application/json')
    peticion.add_header('Authorization', 'Bearer ' + token)
    try:
        with urllib.request.urlopen(peticion, timeout=15) as r:
            return r.status, json.loads(r.read().decode('utf-8'))
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode('utf-8') or '{}')


def comprobar(descripcion, correcto, detalle=''):
    if not correcto:
        fallas.append(descripcion)
    print('  %s %-55s %5.1f s  %s' % ('OK ' if correcto else 'MAL', descripcion,
                                      time.monotonic() - INICIO, detalle))
    if not correcto:
        sys.exit('El sistema restaurado NO paso la prueba: %s' % descripcion)


def iniciar_sesion(usuario):
    token = identidad.obtener_token(usuario, informar=lambda *_: None)
    comprobar('%s inicia sesion (Keycloak, PKCE)' % usuario, bool(token.get('access_token')))
    return token['access_token']


print('Keycloak:', identidad.KC)
print('API:     ', API)

recepcion = iniciar_sesion(RECEPCION)

estado, cuerpo = llamar('GET', '/productos?categoria=pizza&disponible=true', recepcion)
pizzas = cuerpo.get('productos', []) if estado == 200 else []
comprobar('la carta restaurada tiene pizzas disponibles', bool(pizzas),
          '%d pizzas' % len(pizzas))
pizza = pizzas[0]

venta = {
    'paraLlevar': True,
    'cliente': {'nombre': 'Ensayo de restauracion'},  # sin celular: no toca a ningun cliente
    'lineas': [{'productoId': pizza['id'], 'cantidad': 1}],
    'totalEsperado': pizza['precio'],
}
estado, cuerpo = llamar('POST', '/pedidos', recepcion, venta)
pedido = cuerpo.get('pedido', {})
comprobar('recepcion registra un pedido', estado == 201 and pedido.get('id'),
          '%s; n.o %s del dia, %s, Bs %s' % (estado, pedido.get('numero'), pizza['nombre'],
                                             pedido.get('total')))

cocina = iniciar_sesion(COCINA)
estado, cuerpo = llamar('GET', '/pedidos?estado=pendiente,en_preparacion', cocina)
cola = [p.get('id') for p in cuerpo.get('pedidos', [])] if estado == 200 else []
comprobar('cocina lo ve en su cola', pedido['id'] in cola, '%d pedidos en la cola' % len(cola))

estado, cuerpo = llamar('PATCH', '/pedidos/%s/estado' % pedido['id'], cocina,
                        {'estado': 'en_preparacion'})
comprobar('cocina lo empieza', estado == 200
          and cuerpo.get('pedido', {}).get('estado') == 'en_preparacion', str(estado))

print('El sistema restaurado atiende: %d de %d comprobaciones en %.1f s.'
      % (6 - len(fallas), 6, time.monotonic() - INICIO))
