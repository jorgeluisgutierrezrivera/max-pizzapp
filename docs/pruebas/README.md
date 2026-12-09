# Pruebas

Cada requisito que el sistema dice cumplir tiene aquí **su prueba y su reporte**. Los
reportes viven en [`reportes/`](reportes/), con nombre fijo: cada uno lleva adentro la fecha,
la versión y el entorno en que se corrió, y el historial de Git guarda los anteriores (D-57).
La tabla de casos del final es la fuente del apartado 2.8 del documento.

## La sexta línea de la entrega

```bash
cd backend && npm ci && npm test
```

Corre en un clon limpio, sin base de datos, sin Keycloak y sin `.env`: solo necesita Node 24.
Su reporte es [`reportes/api.txt`](reportes/api.txt) (y [`reportes/api-junit.xml`](reportes/api-junit.xml),
en JUnit). Para volver a escribirlo: `cd backend && npm run test:reporte`.

**La integración continua lo demuestra en cada `push`** (D-59): una máquina de GitHub, que
parte de un clon limpio, como el de quien revise el repositorio, corre ese comando, la suite de la app y la
de integración, contra un PostgreSQL que levanta para la corrida. El resultado de cada corrida
está en la pestaña
[*Actions*](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/pruebas.yml)
del repositorio, con los reportes de la API y de la integración como artefactos.

## Los niveles de prueba

| Nivel | Qué prueba | Herramienta | Comando | Necesita | Reporte |
|---|---|---|---|---|---|
| **API** | Cada ruta, el token y el rol, la validación, el precio, los estados, el canal en vivo y el contrato OpenAPI. La base es simulada y anota cada consulta; los tokens los firma un emisor local | `node:test` (Node 24) | `cd backend && npm test` | Node | [`api.txt`](reportes/api.txt), [`api-junit.xml`](reportes/api-junit.xml) |
| **Integración** (tarjeta 15) | Lo que la base simulada no puede probar, **ejecutado por PostgreSQL**: el número del día con ventas simultáneas, la venta que falla a mitad, el día de Bolivia, el precio histórico, dos personas sobre el mismo pedido y las restricciones del esquema. La API real, con un pool de 10 conexiones como en producción; cada caso, en su base desechable con las migraciones | `node:test` y `pg`, contra PostgreSQL 17 | `cd backend && npm run test:integracion` | Node y un PostgreSQL de la misma máquina: el `docker run` del [README](../../README.md#pruebas) | [`integracion.txt`](reportes/integracion.txt) |
| **App** | La venta, los pedidos, la cocina, la señal de demora, el acceso en la web y en el APK, la sesión, el canal y sus cortes, los avisos, los anchos de pantalla y el contraste | `flutter_test` | `cd frontend && flutter test` | Flutter 3.44.8 | [`app.txt`](reportes/app.txt) |
| **Las dos, con sus reportes** | | | `bash scripts/correr-pruebas.sh` | Node y Flutter | `api.txt`, `app.txt` |
| **Sondas de punta a punta** | Lo mismo que una persona, contra un entorno real, en seis sondas: el acceso por PKCE con las cuentas de prueba, la salud y el token, la carta y los pedidos en la base de verdad con las carreras que decide su bloqueo, la matriz de errores y la disponibilidad de los productos | Python 3, sin paquetes | `python pruebas/correr_sondas.py` | El entorno levantado, o la URL pública y la contraseña de prueba | [`sonda-*.txt`](reportes/) |
| **Tiempo real** (RNF-01) | Cuánto tarda en llegar cada aviso en vivo, del cambio a la otra pantalla, en 30 repeticiones | `socket.io-client` (Node), desde Python | `python pruebas/tiempo-real/medir_aviso.py` | Igual que las sondas | [`tiempo-real.txt`](reportes/tiempo-real.txt) |
| **Carga** (RNF-01) | El listado de pedidos con 50 activos y 5 usuarios a la vez: el percentil 95 | k6, en Docker | `python pruebas/carga/medir_carga.py` | Docker, y lo mismo que las sondas | [`carga-k6.txt`](reportes/carga-k6.txt) |
| **Disponibilidad** (RNF-05) | Que la API responda 200 en `GET /api/v1/salud`, las 24 horas, desde el 23-sep | UptimeRobot, plan gratuito, desde Norteamérica | automático, cada 5 minutos | — | El panel del monitor (capturas del 2 y del 10-oct) y su [página de estado pública](https://stats.uptimerobot.com/AvecPe8ITs) |
| **Integración continua** | Las tres suites, en un clon limpio, en cada `push`: la API con `npm ci && npm test`; la app con `flutter analyze` y `flutter test`; la integración, contra un servicio `postgres:17-alpine` | GitHub Actions ([`pruebas.yml`](../../.github/workflows/pruebas.yml)), Ubuntu 24.04, Node 24.15.0, Flutter 3.44.8, PostgreSQL 17 | automático; o *Run workflow* en *Actions* | — | [Las corridas](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/pruebas.yml), con los artefactos `reporte-api` y `reporte-integracion` |

Las sondas, la medición del tiempo real y la carga crean pedidos de prueba con datos
ficticios y los cierran al terminar. Contra producción se corren fuera del horario de
atención del local, de 18:00 a 23:30.

## La usabilidad y los anchos (RNF-03 y RNF-04)

**Un paso es una sección del formulario de venta** (D-60): el cliente, los productos y
confirmar. Desde la tutoría del 24-sep la venta es un solo formulario. En la computadora, la
pantalla numera *1 · Cliente*, *2 · Pizzas* y *3 · Bebidas*, y la observación y *Confirmar*
están en el pedido, a la derecha. En la tableta y el celular no hay lugar para el pedido al
costado: la observación pasa a ser *4 · Observación para cocina* y *Confirmar* queda en la
barra de abajo. Las pizzas y las bebidas son un mismo paso, los productos, y elegir una pizza
en su ventana también es parte de ese paso. **Lo que un pedido exige es el cliente, al menos
una pizza y confirmar: las bebidas y la observación son opcionales.** La prueba *el cliente,
los productos y confirmar, en la misma pantalla: cada toque cae en su sección* hace una venta
completa en esos tres pasos y comprueba que ninguno lleva a otra pantalla.

**Los cuatro estados, en cada vista que consume datos.** Cada celda es el nombre de su prueba:

| Vista | Cargando | Con datos | Vacío | Error |
|---|---|---|---|---|
| **La venta** (la carta), `pantalla_recepcion_test.dart` | *cargando* | *todo a la vista: el cliente, las pizzas, las bebidas y el pedido…* | *carta vacía: lo dice, en vez de una pantalla en blanco* | *error: el mensaje del servidor, y reintentar vuelve a pedir* |
| **Los pedidos de recepción**, `pedidos_de_recepcion_test.dart` | *cargando: lo dice mientras la lectura viaja, y después muestra los pedidos* | *número del día, cliente, para llevar, celular, líneas, lo agregado con su hora, total y estado* | *sin pedidos lo dice, en vez de una pantalla en blanco* | *error: el mensaje del servidor, y Reintentar vuelve a leer* |
| **La cola de cocina**, `pantalla_cocina_test.dart` | *cargando, y luego la cola* | *número, cliente, para llevar, las pizzas con mitades y extras, las bebidas aparte y la observación* | *sin pedidos lo dice, en vez de una pantalla en blanco* | *si la API falla, el mensaje y Reintentar* |

El acceso también lee del servidor (`/sesion`), y tiene su espera y su error con *Reintentar*
(`segun_rol_test.dart`); el estado vacío no le corresponde.

**Los dos anchos del RNF-04**, 1366 × 768 (una computadora portátil) y 768 × 1024 (una tableta
vertical), se prueban en las tres vistas con lo que más ocupa: un nombre largo, una pizza
mitad y mitad con extra, una observación larga, lo agregado y un pedido de cada estado; en
cocina, también la banda de canal caído y la franja del sonido apagado. La comprobación
(`test/anchos_del_rnf04.dart`) mira tres cosas: que Flutter no reporte un desborde, que
ningún texto visible quede fuera del ancho de la pantalla y que nada se desplace de lado.
Quedan afuera, a propósito, la tira de extras del modal de la pizza y cada campo de texto de
una línea, que corre lo escrito cuando no cabe, como en cualquier formulario: ninguno de los
dos desplaza la página. Antes de usarla, la comprobación se calibró: rechazó un texto fuera de
la pantalla, una lista que se desplazaba de lado y un desborde.

Estas pruebas **no reemplazan la prueba en los navegadores** que pide el RNF-04 (Chrome y
Edge): por eso CP-27 se aprobó recién con las capturas en los dos navegadores y el APK en
dos teléfonos (8-oct).

## La tabla de casos

Camino feliz y error de cada requisito *Must* (RF-01 a RF-07), los casos de seguridad, los
requisitos no funcionales, RF-13 (la disponibilidad de los productos), la integridad de los
datos en PostgreSQL real, RF-10 (la señal de demora), los reportes y el historial, y los
respaldos y la restauración. **Obtenido** es lo que
dio la última corrida; **Evidencia**, dónde verlo: un reporte de esta carpeta, una prueba
automática por su nombre, un commit o una captura. **Estado:** ✅ aprobado; 🟡 parcial, con
lo que le falta dicho en la fila.

### Los requisitos *Must*

| ID | Criterio | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-01 | CA-01.1 | Una cuenta con credenciales válidas entra por Keycloak | Recibe su token con su rol, de 60 min, y va a su pantalla | Las dos cuentas, con su rol, la API en la audiencia y 60 min | ✅ | [`sonda-acceso.txt`](reportes/sonda-acceso.txt); app: *con codigo y state correctos: canjea el codigo y entra*, *recepcion va a la pantalla de recepcion, con su nombre*, *cocina va a la pantalla de cocina* |
| CP-02 | CA-01.2 | Una contraseña equivocada | Keycloak no entrega código ni token | *Credenciales rechazadas* | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-03 | CA-02.1 | Recepción vende productos disponibles y confirma | El pedido se crea pendiente, con su número del día y el precio que calcula el servidor | 201, pendiente, Bs 193, número del día | ✅ | [`sonda-pedidos.txt`](reportes/sonda-pedidos.txt) (*venta mixta de Bs 193*); app: *una venta completa: el cuerpo exacto que se envía…* |
| CP-04 | CA-02.2 | Una venta sin productos | No se crea; *"Agregue al menos un producto"* | 400 `VENTA_INVALIDA`; la app no deja confirmar | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt); app: *confirmar sin lo necesario dice qué falta y no envía nada* |
| CP-05 | CA-03.1 | Cocina cambia el estado de un pedido | Recepción lo ve en menos de 2 s, sin recargar | Peor caso de 450 ms en 30 repeticiones (mediana 155 ms), en producción, el 7-oct | ✅ | [`tiempo-real.txt`](reportes/tiempo-real.txt) (*cambio de estado -> recepcion*) |
| CP-06 | CA-03.2 | Se cae el canal en vivo | Aviso y *Recargar* para ver el estado actual | La banda al segundo; sin red, en el acto; *Recargar* relee sin recargar la página | ✅ | app: *un corte en vivo se avisa al segundo…*, *Recargar lee de nuevo…*; tarjeta 07 (`5ba384a`) |
| CP-07 | CA-04.1 | Cocina marca listo un pedido | Recepción recibe el aviso: suena, dice quién y lo cuenta | El aviso, el contador de la pestaña y el título del navegador | ✅ | app: *suena, avisa quién, cuenta en la pestaña y lo dice el título del navegador* |
| CP-08 | CA-04.2 | No hay pedidos listos | Pantalla vacía, sin avisos pendientes | *"No hay pedidos por atender"* | ✅ | app: *sin pedidos lo dice, en vez de una pantalla en blanco* (pedidos de recepción) |
| CP-09 | CA-05.1 | Recepción entrega un pedido listo | Pasa a entregado y sale de la lista | 200, entregado, con el historial de los cuatro pasos | ✅ | [`sonda-pedidos.txt`](reportes/sonda-pedidos.txt) (*recepcion lo entrega*); API: *matriz: recepcion lleva un pedido listo a entregado: 200* |
| CP-10 | CA-05.2 | Recepción intenta entregar uno que no está listo | No se permite | 409 | ✅ | [`sonda-pedidos.txt`](reportes/sonda-pedidos.txt) (*no se entrega lo que no esta listo*); API: *matriz: recepcion lleva un pedido pendiente a entregado: 409* |
| CP-11 | CA-06.1 | Recepción confirma un pedido nuevo | Aparece en cocina en menos de 2 s, al final de la cola | Al final y marcado *Nuevo*; peor caso de 162 ms en 30 repeticiones (mediana 156 ms), en producción, el 7-oct | ✅ | app: *un pedido nuevo aparece solo, al final, marcado "Nuevo", y suena el timbre*; [`tiempo-real.txt`](reportes/tiempo-real.txt) (*pedido nuevo -> cocina*) |
| CP-12 | CA-06.2 | No hay pedidos pendientes | Cocina ve la pantalla vacía | *"No hay pedidos en cocina"* | ✅ | app: *sin pedidos lo dice, en vez de una pantalla en blanco* (cocina) |
| CP-13 | CA-07.1 | Cocina empieza un pedido y después lo marca listo | Pendiente → en preparación → listo | 200 y 200, con quién hizo cada paso | ✅ | [`sonda-pedidos.txt`](reportes/sonda-pedidos.txt) (*cocina lo empieza*, *cocina lo marca listo*); app: *Empezar lo pasa a en preparación; Listo lo saca de la cola* |
| CP-14 | CA-07.2 | Cocina intenta cambiar un pedido entregado | No se permite: es un estado final | 409 | ✅ | API: *matriz: cocina lleva un pedido entregado a en_preparacion: 409* |

### Seguridad

| ID | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|
| CP-15 | Una ruta protegida sin token | 401 | 401 `TOKEN_AUSENTE` | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-16 | Un token con la firma alterada | 401 | 401 `TOKEN_INVALIDO` | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-17 | Cocina intenta vender, cancelar o agregar | 403 | 403 `ROL_SIN_PERMISO`, los tres | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-18 | Recepción intenta empezar un pedido | 403 | 403 `ROL_SIN_PERMISO` | ✅ | [`sonda-pedidos.txt`](reportes/sonda-pedidos.txt) (*recepcion no empieza un pedido*) |
| CP-19 | Una cuenta nueva, sin rol | 403 en todas las rutas | 403 `ROL_SIN_PERMISO` | ✅ | Tarjeta 09, fase B (`f8072da`); API: *la cola sin token: 401; con un token sin rol: 403*; app: *una cuenta sin rol del sistema no entra a ninguna pantalla* |
| CP-20 | Datos inválidos: celular, nulo, cantidad, filtro, número de pedido, motivo, cuerpo que no es JSON | 400 en el formato único | 400, con su código cada uno | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-21 | Un cuerpo de 150 KB o con otro juego de caracteres | 413 / 415 | 413 y 415 | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) |
| CP-22 | Más de 600 peticiones por minuto desde una IP | 429 a partir de la 601 | 600 respondieron, 100 recibieron 429 | ✅ | Tarjeta 09, fase A (`fb19f9c`); API: *pasado el limite, 429 en el formato unico…* |

### Requisitos no funcionales

| ID | Requisito | Métrica | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|
| CP-23 | RNF-01 | Peor caso de 30 propagaciones < 2 s | El pedido nuevo, 162 ms; el cambio de estado, 450 ms; lo agregado, 166 ms; la disponibilidad, 315 ms. En producción, el 7-oct (el 2-oct: 303, 262 y 705 ms) | ✅ | [`tiempo-real.txt`](reportes/tiempo-real.txt) |
| CP-24 | RNF-01 | Percentil 95 del listado con 50 activos y 5 usuarios < 2 s | 296 ms en 235 lecturas, ninguna fallida. En producción | ✅ | [`carga-k6.txt`](reportes/carga-k6.txt) |
| CP-25 | RNF-02 | Keycloak, token de 60 min, HTTPS, Argon2, rol en el servidor | El token sale de Keycloak por PKCE, con su rol y 60 min (CP-01). La API responde 401 sin token o con la firma alterada (CP-15, CP-16) y 403 con el rol equivocado o sin rol (CP-17 a CP-19). En producción, el 6-oct: `http://` redirige con 308 a `https://`; la app y Keycloak envían `Strict-Transport-Security: max-age=31536000`; el certificado es de Let's Encrypt, válido hasta el 22-dic-2026. Las contraseñas, con Argon2id | ✅ | Las filas CP-01 y CP-15 a CP-19, con sus reportes; [`sonda-salud.txt`](reportes/sonda-salud.txt) (401 `TOKEN_AUSENTE` y `TOKEN_INVALIDO`, y cada cuenta reconocida con su rol); la política `hashAlgorithm(argon2)` en [`realm-maxpizzapp.json`](../../docker/keycloak/realm-maxpizzapp.json) y en [`endurecer.sh`](../../docker/keycloak/endurecer.sh). Verificado además en vivo ante el docente, con Postman contra producción, el 5-oct: cada token decodificado con su rol y su hora de vencimiento, y el mismo token, pasada esa hora, rechazado con 401 `TOKEN_EXPIRADO` |
| CP-26 | RNF-03 | La venta en 3 pasos o menos; 4 estados en cada vista con datos | La venta en 3 pasos, sin cambiar de pantalla; los 4 estados en las 3 vistas, 12 de 12 | ✅ | app: *el cliente, los productos y confirmar, en la misma pantalla: cada toque cae en su sección*; las 12 pruebas de los estados, en la sección de arriba |
| CP-27 | RNF-04 | Sin desplazamiento horizontal a 1366 y 768 px; Chrome y Edge | **Automático:** en las pruebas de la app, nada se desborda ni se desplaza de lado en las 3 vistas, a los 2 tamaños. **En un navegador, en producción:** en Edge 154.0.4258.53, 16 capturas, 8 por tamaño, con el ciclo de un pedido de la venta a la cancelación, sin desplazamiento de lado. En Chrome 154 (154.0.8037.98 en la captura de su versión), el 8-oct, con el modo dispositivo: la venta de recepción a 1366 × 768 y a 768 × 1024, sin desplazamiento de lado. **El APK**, en dos teléfonos: un Honor 50 con Android 13 (tarjeta 12) y, el 8-oct de 20:41 a 20:46, un **Huawei Y9s con Android 10**, con el APK 0.4.0 contra producción: la instalación, el acceso con la cuenta de cocina, el pedido 36 que llega en vivo, lo agregado, *Empezar* y *Listo*, y el panel *Carta* con *Agotar todas* y *Reponer todas*, con recepción en Chrome viendo cada aviso | ✅ | app: *la venta de punta a punta*, *los pedidos* y *la cola*, a 1366 × 768 y a 768 × 1024; capturas del 2-oct en Edge (`rnf04-1366-01` a `08` y `rnf04-768-01` a `08`); la versión de Chrome, captura del 7-oct (`chrome-version`), y la venta en Chrome, capturas del 8-oct (`rnf04-chrome-1366-venta` y `rnf04-chrome-768-venta`); el APK: tarjeta 12, fase E, y en el segundo teléfono, capturas del 8-oct (`apk-y9s-01` a `13`, con recepción en `pc-y9s-01` a `11`) |
| CP-28 | RNF-05 | ≥ 99 % de respuestas 200 en 7 días o más; aviso de canal caído < 10 s | **100 %** del 23-sep a la 01:19 al 2-oct a las 21:48, hora de Bolivia, el corte del caso: 9 días y 20 horas, unos 2840 sondeos, de los que unos 650 caen en la franja de 18:00 a 23:30. Ningún incidente y 0 minutos caído en las vistas de 24 h, 7 y 30 días del panel. Respuesta media de 48 ms. **La continuidad, después:** al 10-oct a las 13:08, el mismo monitor llevaba 17 días y 11 horas seguidos al 100 %, sin incidentes (unos 5030 sondeos), con 60 ms de respuesta media en la última hora. La vista de 30 días del panel incluye días anteriores al monitor: no son 30 días medidos. El aviso de canal caído, al segundo (CP-06) | ✅ | UptimeRobot, el monitor *Max Pizzapp — salud de la API*, que pide `GET /api/v1/salud` cada 5 minutos (capturas del panel del 2-oct, `uptimerobot-01` y `02`, y del 10-oct, `uptimerobot-05`, con la página de estado, `uptimerobot-04`); el aviso: CP-06 |

**Lo que el sondeo no ve.** Uno cada 5 minutos no ve un corte más corto que eso, como los
segundos que tarda en reiniciarse la API en un despliegue, ni los 3 minutos del mantenimiento
del servidor del 8-oct. El RNF-05 define la medición así,
y por eso el 100 % se declara con su método y sus fechas, no como «nunca se cortó».

### RF-13: la disponibilidad de los productos (*Should*)

Cada rol agota y repone lo que maneja (D-76): cocina, las pizzas y los extras; recepción, las
bebidas, que tiene en el mostrador.

| ID | Criterio | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-29 | CA-13.1 | Cocina agota una pizza, o todas; recepción, una bebida o todas | La venta deja de ofrecerlo en menos de 2 s, sin recargar, y el servidor rechaza venderlo | La venta lo apaga al instante, y sin pizzas muestra *"No quedan pizzas: las repone cocina"*. Venderlo, 409 `PRODUCTO_NO_DISPONIBLE`. El aviso a recepción, peor caso de 315 ms en 30 repeticiones (mediana 158 ms). En producción, el 7-oct | ✅ | [`sonda-disponibilidad.txt`](reportes/sonda-disponibilidad.txt) (*CA-13.1: una venta nueva con la bebida agotada: 409*, *una venta con un extra agotado: 409*); [`tiempo-real.txt`](reportes/tiempo-real.txt) (*disponibilidad -> recepcion*); app: *cocina agota una pizza: la venta la apaga sin empezar de nuevo, y un aviso lo dice*, *cocina agota todas las pizzas: un solo aviso, la banda y Agregar pizza apagado*; capturas del 7-oct, `apk-16` a `21` y `pc-11` a `24` |
| CP-30 | CA-13.2 | Se agota un producto que ya está en un pedido | El pedido no cambia; solo se impiden las ventas nuevas | El pedido siguió con sus 2 líneas, Bs 70 y *pendiente* | ✅ | [`sonda-disponibilidad.txt`](reportes/sonda-disponibilidad.txt) (*CA-13.2: el pedido sigue con sus lineas, total y estado*); API: *cocina marca una pizza agotada: 200 con el producto, y avisa quien la marco* (una sola consulta, que no nombra ningún pedido) |
| CP-31 | CA-13.3 (D-76) | Un rol intenta agotar o reponer lo del otro: recepción, una pizza o los extras; cocina, una bebida | 403, sin cambiar nada; su panel ni lo muestra | 403 `ROL_SIN_PERMISO` en las dos rutas y en los dos sentidos, con la categoría; nada cambió. El panel de cocina muestra pizzas y extras; el de recepción, solo bebidas | ✅ | [`sonda-errores.txt`](reportes/sonda-errores.txt) (los cuatro *intenta reponer*); [`sonda-disponibilidad.txt`](reportes/sonda-disponibilidad.txt) (*cocina no puede agotarla*, *recepcion no puede agotarlos*); API: *… (D-76): 403 ROL_SIN_PERMISO, no cambia nada y no avisa*; app: *abre lo de cocina por categoría, sin las bebidas…*; capturas `apk-13` a `15` y `pc-13` |

### La integridad de los datos en PostgreSQL real

Lo que el esquema y el código prometen, comprobado con la base ejecutando cada consulta
(tarjeta 15). Las carreras se disparan por HTTP contra la API real, con peticiones
simultáneas que compiten por el pool y por los bloqueos (D-83), y repiten la carrera sobre
diez pedidos a la vez. Las aserciones miran lo que quedó en la base, no qué respuesta llegó
primero. Cada caso se nombra en [`integracion.txt`](reportes/integracion.txt) por su número.

| ID | Regla | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-32 | `pg_advisory_xact_lock` y `max()+1` (`pedidos/crear.js`) | 30 ventas de recepción lanzadas a la vez | Los números 1 a 30, sin repetidos ni huecos, en el orden de llegada (`creado_en`), que es el de la cola de cocina | 30 respuestas 201, los números 1 a 30, en el orden de `creado_en`. Sin el bloqueo, 4 de 30 (ver abajo) | ✅ | *1. treinta ventas a la vez…* |
| CP-33 | La venta es una transacción: `BEGIN` … `COMMIT` o `ROLLBACK` | Una venta falla al guardar su primera línea, cuando ya guardó el cliente, tomó el número y guardó el pedido (un disparador que existe solo en la base de prueba); después llega otra | La fallida responde error y no deja cliente, pedido, líneas ni historial; la siguiente recibe el número que la fallida no gastó | 500 `ERROR_INTERNO`; de la fallida no quedó nada; la siguiente, el número 2 | ✅ | *2. una venta que falla a mitad…* |
| CP-34 | `UNIQUE (dia, numero_del_dia)` | Insertar directo en la base un pedido con el número 1 de hoy, ya usado, y otro con el número 1 de ayer | El de hoy, rechazado; el de ayer, aceptado | `23505` `pedido_numero_del_dia_unico`; el de ayer entró | ✅ | *3. un numero del dia repetido…* |
| CP-35 | `dia`, la fecha de Bolivia (columna generada) | Cuatro pedidos de ayer, el último a las 23:30 de Bolivia, que en UTC ya es hoy; después, dos ventas | Las ventas de hoy reciben el 1 y el 2 | El 1 y el 2; el de las 23:30 cuenta como de ayer | ✅ | *4. el numero del dia empieza en 1…* |
| CP-36 | Precio histórico: `precio_unitario` y `total`, guardados al vender | Vender una pizza, subir su precio Bs 10 en la carta, leer el pedido y volver a vender | El pedido conserva el precio con que se vendió; una venta armada con la carta vieja se rechaza; la nueva usa el precio nuevo | La línea y el total, con el precio viejo, en la API y en la base; 409 `PRECIO_CAMBIADO`; la nueva, con el precio nuevo | ✅ | *5. el pedido conserva el precio…* |
| CP-37 | `SELECT … FOR UPDATE` (`pedidos/estados.js`) | Dos *Empezar* de cocina a la vez sobre el mismo pedido, en diez pedidos | Uno gana (200) y el otro recibe 409; el historial tiene un solo paso a *en preparación* | Diez de diez: 200 y 409 `TRANSICION_NO_PERMITIDA`, con un solo paso. Sin el `FOR UPDATE`, 200 y 200 (ver abajo) | ✅ | *6. dos «Empezar» de Cocina a la vez…* |
| CP-38 | `SELECT … FOR UPDATE` | *Cancelar* de recepción y *Empezar* de cocina a la vez, en diez pedidos | Gana uno: cancelado **o** en preparación, nunca los dos ni ninguno; el historial dice lo mismo | Diez de diez coherentes: 6 cancelados y 4 en preparación. La proporción cambia de una corrida a otra (de 6 a 9 cancelados en las cinco corridas del 2-dic): compiten de verdad | ✅ | *7. «Cancelar» de Recepcion y «Empezar»…* |
| CP-39 | `SELECT … FOR UPDATE` (`pedidos/agregar.js`) y la versión del pedido (D-37) | *Agregar* una pizza y *Listo* a la vez, en diez pedidos en preparación | O la pizza entra y *Listo* se rechaza porque cocina no la vio, o *Listo* gana y la pizza se rechaza; el total es la suma de las líneas | Diez de diez: en 8 entró la pizza (*Listo*, 409 `PEDIDO_CAMBIADO`) y en 2 ganó *Listo* (la pizza, 409 `AGREGADO_NO_PERMITIDO`); el total cuadró en los diez | ✅ | *8. «Agregar» una pizza y «Listo» a la vez…* |
| CP-40 | Los `CHECK` del esquema | Insertar directo en la base, sin la API: cantidad 0, precio negativo, dos mitades del mismo sabor, un motivo en un paso que no es cancelación, una cancelación sin motivo o con el motivo en blanco, el número del día 0 y un pedido pendiente sin cliente | Cada una, rechazada por su restricción (`23514`); no queda nada | Las ocho, cada una con el nombre de su restricción; la base quedó como estaba | ✅ | *9. las reglas de dominio las hace cumplir la base…* |
| CP-41 | La venta directa de bebidas | Dos ventas directas intercaladas con dos pedidos | Nace entregada, sin cliente, sin número y sin *para llevar*, con su paso en el historial; no gasta números | Entregadas, sin cliente ni número; los pedidos recibieron el 1 y el 2 | ✅ | *10. la venta directa de bebidas…* |

**La suite se probó a sí misma** (2-dic, en local). Una prueba de concurrencia que siempre
pasa podría no estar probando nada. Por eso se quitó a propósito cada mecanismo que dice
probar, uno a la vez, y se volvió a correr:

- **Sin el `pg_advisory_xact_lock`** de `pedidos/crear.js`, de las 30 ventas simultáneas
  **solo 4 se guardaron**; las otras 26 respondieron 500, frenadas por
  `pedido_numero_del_dia_unico`. El caso 1 falló. La restricción evitó los números
  repetidos, pero 26 clientes se habrían quedado sin pedido: hace falta el bloqueo para que
  todas las ventas entren y la restricción para que ningún número se repita.
- **Sin el `FOR UPDATE`** de `pedidos/estados.js`, los dos *Empezar* simultáneos
  respondieron **200 y 200**: los dos creyeron haber ganado. El caso 6 falló.

Después se restauraron los dos archivos y se comprobó con su huella SHA-256 que quedaron
idénticos al original: el código de la API no cambió. Para repetirlo, basta con quitar esa
consulta o esa cláusula y correr `npm run test:integracion`.

### RF-10: la señal de demora (*Could*)

Un pedido que sigue en cocina, pendiente o en preparación, y lleva **más de 15 minutos** desde
que se registró se marca **«Demorado»** (D-84), en la cola de cocina y en *Pedidos* de
recepción (tarjeta 16). Cada pantalla hace la cuenta con el reloj del dispositivo y la hora de
registro que el pedido ya trae: la API y la base no cambiaron. En las pruebas, la hora la fija
la prueba.

| ID | Criterio | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-42 | CA-10.2 | Pedidos pendientes y en preparación a los 14:59 y a los 15:01 de su registro, en la cola de cocina y en *Pedidos* de recepción; un listo de 40 minutos | A los 14:59, nada; a los 15:01, «Demorado», con texto e ícono además del color; el listo, nunca. La cola sigue en orden de llegada | Así en las dos pantallas, también en un celular de 360 px sin desbordes. Listo, entregado y cancelado no se marcan ni a las 2 horas; a los 15:00 justos, todavía no. La letra blanca sobre el rojo de la etiqueta, contraste de 6,5 a 1. **En producción, el 3-dic:** un pedido ficticio pendiente, registrado a las 21:41, mostró «Demorado» con el reloj de arena en *Pedidos* de recepción, en Chrome, y en la cola del APK 0.5.0, en el teléfono, a las 21:57; a los 31 minutos, todavía pendiente, seguía marcado. Después se canceló | ✅ | app: *la señal de demora (RF-10, CA-10.2, D-84)*, en `pantalla_cocina_test.dart` y `pedidos_de_recepcion_test.dart`, y *la etiqueta Demorado (CA-10.2) se lee…* ([`app.txt`](reportes/app.txt)); en producción, capturas del 3-dic (`2026-12-03-demorado-recepcion-pc` y `2026-12-03-demorado-cocina-apk`) |
| CP-43 | CA-10.1 y CA-10.2 | La pantalla abierta mientras el pedido cruza los 15 minutos | La etiqueta aparece sola, sin recargar ni tocar nada | Con el pedido a los 14:50, al pasar 30 s en el dispositivo la tarjeta dice *hace 15 min* y «Demorado», sin volver a leer la cola. En recepción, se va cuando cocina lo marca listo. **En producción, el 3-dic:** con *Pedidos* y la cola abiertas mientras el pedido cruzaba los 15 minutos, la etiqueta apareció en las dos sin recargar; las tarjetas decían todavía *hace 15 min*, porque los minutos se cuentan enteros | ✅ | app: *aparece sola al pasar los 15 minutos…*, en las dos pantallas; en producción, las capturas de CP-42 |

**Las pruebas fallan cuando la regla se rompe.** Se cambió a propósito la regla, una cosa a la
vez, y se corrieron las pruebas de las dos pantallas: con «llegar a 15 minutos» en vez de
«superarlos», falló 1 prueba; sin mirar el estado del pedido, 3; con el umbral en 16 minutos,
7. Después se restauró el archivo y su huella SHA-256 se comparó con la original: idénticas.

### Los reportes y el historial (*Administración*, tarjeta 17)

El perfil de solo consulta (D-82) y sus cinco reportes, más el historial
consultable. Los números los calcula la base (D-85): la suite de integración siembra un juego
de datos con sus horas (siete pedidos del 30-nov al 2-dic, uno el día anterior y otro pasada
la medianoche que no deben contarse) y cada reporte tiene que devolver lo calculado a mano.
La matriz de acceso y la validación corren en la suite de la API, con una base que avisa si
alguien la toca.

| ID | Criterio | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-44 | Separación de roles (D-82) | Administración contra las nueve rutas de la operación y el canal en vivo; Recepción y Cocina contra los reportes; Cocina contra el historial; sin token contra las siete rutas nuevas | 403 o 401, y la base sin tocar; el canal la rechaza | 403 en las nueve rutas operativas sin una sola consulta, `ROL_SIN_PERMISO` en el canal, 403 de Recepción y Cocina en los reportes, 401 sin token. Contra la base real, una cancelación de Administración no deja nada en el historial | ✅ | api: *administracion recibe 403 en…*, *recepcion recibe 403 en los cinco reportes…*, *cocina recibe 403 en el historial…*, *sin token, las siete rutas nuevas…*; *el canal rechaza una conexion con un token de administracion…*; integración: *administracion contra la base real…* |
| CP-45 | Validación de los filtros | Sin periodo, fechas con otro formato o inexistentes, *desde* posterior a *hasta*, 93 días, filtros desconocidos o repetidos, categoría, estado o modalidad que no existen, número 0 o con letras, cliente vacío, largo o con caracteres de control, página 0 | 400 `FILTRO_INVALIDO` sin tocar la base; 92 días y un solo día, aceptados | Los 17 casos, 400 sin una consulta; 92 días devuelven 92 días en el gráfico | ✅ | api: *filtro invalido: …* (17) y *el periodo admite 92 dias justos y un solo dia* |
| CP-46 | Los cinco reportes, contra PostgreSQL real | El juego de datos conocido, del 30-nov al 2-dic | R1: 7 pedidos (2, 4 y 1 por día), 4 para comer aquí, 2 para llevar, 1 venta directa. R2: las mitades cuentan media (Champiñones 2, Hawaiana 1), sin cancelados, con los no vendidos. R3: 3 de 6, 50 %, los motivos agrupados sin distinguir mayúsculas, sin nombres de clientes. R4: Bs 218 en 3 entregados, promedio 72,67. R5: medianas y percentil 90 de los cuatro tramos; a los 15 minutos justos no hay demora | Exactamente esos números. El pedido de las 23:30 del 2-dic cuenta ese día y el de las 00:10 del 3-dic no; un periodo sin pedidos responde ceros | ✅ | integración: *R1…* a *R5…* ([`integracion.txt`](reportes/integracion.txt)) |
| CP-47 | El historial consultable | Del más nuevo al más viejo, con filtros por estado, modalidad, número, cliente y página; un pedido con sus líneas y sus cambios | Los filtros combinados; el `%` del cliente se busca literal; el celular solo para Recepción (D-31) | Así, contra la base real y con todo como parámetro (el texto del cliente nunca va en el SQL) | ✅ | integración: *historial: …* (2); api: *historial: los filtros como parametros…* y *…el celular, solo para recepcion* |
| CP-48 | La pantalla de Administración (app) | Una cuenta de Administración; el periodo por atajos y por fechas escritas; las cinco pestañas de reportes, con una API falsa que devuelve los números de CP-46 | Entra a Administración, no a una pantalla operativa (y en el APK, que vaya a la web). Cada pestaña lleva como título el nombre de su reporte y muestra los totales, los gráficos y la tabla de la API, y consulta solo al abrirse o al cambiar el periodo. Un producto que no se vendió no figura entre los más solicitados. Una fecha que no existe, «desde» después de «hasta» o más de 92 días se rechazan sin consultar. Los importes dicen que no son un registro de cobros. Sin desplazamiento horizontal a 1366 y 768 px | Así: 7 pedidos, Bs 218 y promedio Bs 72,67, 50 % de cancelaciones, 21 min de registro a entrega y 1 de 2 demorados; el 31/02 y los 93 días, rechazados en la pantalla, sin llegar al servidor. En el celular, la tira de pestañas se desliza y nada se desborda | ✅ | app: *abre en Pedidos con la ultima semana…*, *cada pestaña lleva como título el nombre de su reporte*, *cada pestaña consulta al abrirse…*, *si no se vendió nada, no hay «más solicitados» con cero*, *controla las fechas como el servidor…*, *RNF-04: … cada pestaña a 1366 × 768* y *a 768 × 1024*, *administracion va a la pantalla de Administracion…*, *una cuenta de Administracion tambien va a la web* ([`app.txt`](reportes/app.txt)) |
| CP-49 | El historial en la app | Administración en su pestaña y Recepción desde *Pedidos*; filtros combinados, número con letras o 0, tres páginas, un pedido cancelado abierto | Busca con lo elegido al tocar *Buscar*; el número acepta solo cifras del 1 al 9999; las páginas siguen con los mismos filtros; el detalle muestra líneas, total, quién registró y cada cambio con su motivo; el celular, solo si lo manda el servidor (Recepción) | Así; Recepción vuelve a *Pedidos* al cerrar el historial, con la venta como estaba | ✅ | app: *busca con los filtros elegidos…*, *el numero solo acepta cifras…*, *las paginas siguen con los mismos filtros*, *al tocar un pedido se ven sus lineas…*, *si el servidor manda el celular (Recepcion)…*, *recepcion abre el historial desde Pedidos…* ([`app.txt`](reportes/app.txt)) |
| CP-50 | El PDF de cada reporte (app) | Las cinco pestañas con la API falsa de CP-48; Productos solo con bebidas; un PDF que no se puede armar; un periodo de 92 días | Cada reporte se descarga con su título, los filtros aplicados, *Generado por* con el nombre y el usuario de la sesión, la fecha y hora de impresión, los totales, los gráficos y las tablas con su total, lo mismo que la pantalla; la letra va dentro del archivo y ningún carácter queda en blanco; una tabla larga sigue en otra hoja; si falla, se avisa | Así: `max-pizzapp-pedidos-2026-11-27-al-2026-12-03.pdf`, generado por *Administracion Demostracion (administracion.demo)* a la hora del reloj de la app; *Categoría: Bebidas* en Productos; los 92 días, en más de una hoja; el error, avisado y sin descarga; el historial, sin botón | ✅ | app: *cada reporte se descarga con lo que se ve, quién lo generó y cuándo*, *si el PDF no se puede armar, lo dice y no descarga nada*, *debajo del título: los filtros, quién lo generó y la fecha y hora de impresión*, *los cinco reportes se arman, con la letra de la app adentro, sin letras en blanco y con su autor*, *un periodo largo sigue en otra página* ([`app.txt`](reportes/app.txt)) |

**Las pruebas fallan cuando la regla se rompe.** Se rompió a propósito una regla a la vez:
contar la mitad como pizza entera, contar como demora los 15 minutos justos, contar los
cancelados como vendidos, abrir la cola a Administración y dejar entrar al canal a cualquier
rol del sistema. Cada cambio hizo fallar al menos una prueba (1, 1, 1, 2 y 1). Después se
restauró cada archivo y su huella SHA-256 se comparó con la original: idénticas.
En el PDF, lo mismo: quitar *Generado por* del encabezado, poner otro autor en el archivo,
tomar la hora de impresión de otro reloj, callar el error, escribir una flecha que la letra no
tiene, no llevar la categoría al PDF y quitar el total de la tabla por día hicieron fallar
1, 1, 1, 1, 1, 3 y 1 pruebas; los archivos volvieron idénticos.

### Los respaldos y la restauración (tarjeta 19)

Dos objetivos: automatizar los respaldos de la base del negocio y de Keycloak, y completar la
prueba de restauración con inicio de sesión y creación de pedidos. Los scripts y cómo se usan, en el
README, paso 8. La fase A se probó en local, con la base de la instalación de prueba; la C,
con el respaldo de producción del 7-dic, y la B, en el servidor, con las dos primeras corridas
automáticas (8 y 9-dic).

| ID | Qué | Escenario | Esperado | Obtenido | Estado | Evidencia |
|---|---|---|---|---|---|---|
| CP-51 | El respaldo, verificado | `respaldar.sh` contra la base; aparte, un respaldo cortado a la mitad | Las dos bases en dos `.dump` con fecha y hora, leídos enteros antes de darlos por buenos; una línea `OK` en el registro. El cortado, rechazado | 76 KB y 252 KB, `OK` en `respaldos.log`. El cortado a los 40 000 bytes: `pg_restore --list` lo dio por bueno (0); leerlo entero, como hace el script, lo rechazó (1, *end of file*) | ✅ | `scripts/respaldar.sh`; PLAN 19, evidencia de la fase A |
| CP-52 | La rotación | Archivos de 5 días, de unos 20 (miércoles y domingo) y de unos 40 (domingo), y uno con otro nombre | Quedan los de los últimos 14 días y, hasta los 35, los del domingo; lo ajeno no se toca | Se borraron el miércoles de 20 días y el domingo de 40 (dos pares); quedaron el de 5 días, el domingo de 20 y el ajeno | ✅ | ídem |
| CP-53 | Un respaldo que falla | El contenedor de la base no existe | `ERROR en:` con el paso en el registro, código distinto de 0, ningún archivo a medias, nada borrado | `ERROR en: pg_dump de maxpizzapp`, código 1, ningún `.parcial` | ✅ | ídem |
| CP-54 | La tarea diaria, en el servidor | `/etc/cron.d/maxpizzapp-respaldos`, a las 08:00 UTC (04:00 de Bolivia) | Dos corridas automáticas con su línea `OK` y sus archivos | Instalada el 7-dic (cron activo, zona `Etc/UTC`); la corrida a mano dejó su `OK` (76 KB y 252 KB). Corrió sola el 8-dic y el 9-dic a las 08:00 UTC: `OK` las dos veces, 76 KB y 252 KB, `conservados=4` y `6`; los seis `.dump` en `/opt/respaldos`, legibles solo por root | ✅ | `scripts/maxpizzapp-respaldos.cron`; PLAN 19, fase B |
| CP-55 | La restauración completa | `ensayar-restauracion.sh` con los dos respaldos, en una máquina que no es producción | Base, Keycloak y API levantados sobre lo restaurado; Recepción inicia sesión con una cuenta del respaldo y registra un pedido; Cocina lo ve y lo empieza; tiempo medido; nada del ensayo queda en pie | En local: 6 de 6, pedido n.º 1 del día, **98 s** de la base vacía al pedido en Cocina; no quedó ningún contenedor, volumen ni red. Con una contraseña equivocada: *credenciales rechazadas*, código 1 y el ensayo borrado igual. Con el respaldo de producción del 7-dic (traído con `traer-respaldos.sh`, huellas iguales): 628 pedidos y 1803 cambios de estado, los mismos de producción; 6 de 6 en **90 s**; nada quedó en pie | ✅ | `pruebas/restauracion/probar_restauracion.py`; README, paso 8 |
