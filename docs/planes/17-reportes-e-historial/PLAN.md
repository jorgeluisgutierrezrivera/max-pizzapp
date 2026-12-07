# Plan 17 — Reportes e historial, con el perfil Administración

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 17 — Reportes e historial, con el perfil Administración
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Hecho — 2026-12-07. Fases A (la API) y B (la app) el 3-dic, C (el PDF) el 4 y D
  (producción) del 4 al 7; revisada por el autor en producción. Cerró dentro del corte (lunes 7)
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *evaluar un perfil gerencial*, *definir
  quién administra usuarios, carta y precios*, sugirió cuatro reportes con filtros, gráficos,
  totales y PDF, y recomendó *complementar el historial consultable* y *medir tiempos entre estados*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Que la dueña del local consulte, desde la web y sin tocar la operación, **qué se vendió, cuánto,
qué se canceló y por qué, y cuánto tardan los pedidos**, con reportes que se filtran por fechas,
se ven con gráficos y totales y se descargan en PDF; y que el historial de pedidos pasados se
pueda buscar.

Todo lo necesario **ya está en la base**: el estado y la modalidad de cada pedido, la hora de cada
cambio con su autor (`historial_estado`), el precio con que se vendió cada línea y el motivo de
cada cancelación. No hacen falta tablas nuevas.

## 2. Alcance

**Incluye:**

- **Rol `administracion`, de solo consulta** (D-82): ve los reportes y el historial; no registra, no
  cambia estados, no agota productos y no se conecta al canal en vivo.
- **Cinco reportes** (API de solo lectura, consultas parametrizadas, filtro *desde–hasta* en días
  de Bolivia, hasta 92 días):

  | # | Reporte | Qué muestra |
  |---|---|---|
  | R1 | Pedidos por periodo, modalidad y estado | Cantidad por día; cruce modalidad (para comer aquí, para llevar, venta de bebidas) × estado; totales |
  | R2 | Productos más y menos pedidos | Unidades por producto en pedidos no cancelados (una pizza de dos mitades cuenta media para cada sabor); los 10 más y los 10 menos, **incluidos los que no se vendieron** |
  | R3 | Cancelaciones y motivos | Cantidad y porcentaje sobre los pedidos del periodo; motivos agrupados; lista con fecha, número, motivo y quién canceló |
  | R4 | Importes de pedidos entregados | Suma por día y por modalidad, cantidad y promedio por pedido. Rotulado: *importe registrado de pedidos entregados; no es un registro de cobros* |
  | R5 | Tiempos entre estados | Mediana y percentil 90 de registro → inicio, inicio → listo, listo → entrega y registro → entrega; cuántos pasaron los 15 minutos (RF-10) |

- **Historial consultable** (Administración y Recepción): pedidos de cualquier día con filtros (fechas,
  estado, modalidad, número o cliente), paginado; al abrir uno, sus líneas y su historial (quién,
  cuándo, motivo).
- **Pantalla de Administración** en la web: filtros, tarjetas con los totales, **gráficos de barras** y
  tablas, un reporte por pestaña.
- **PDF** de cada reporte: logotipo, título, filtros aplicados, gráfico, tabla, totales, *generado
  por* (el usuario de la sesión) y fecha y hora de impresión, con número de página.
- Keycloak: el rol en el realm (instalación local, con la cuenta `administracion.demo`) y un script
  versionado e idempotente que lo agrega en producción; la cuenta de la dueña la crea el autor.
- Pruebas (sección 5), OpenAPI, README, BRIEF y la tabla de casos.

**No incluye:**

- Caja, arqueo o registro de cobros (sigue fuera de alcance: el R4 dice explícitamente que no lo es).
- **Editar la carta o los precios desde la app.** Se define quién lo hace (sección 3) pero no se
  construye pantalla.
- Exportar a Excel, reportes programados o enviados por correo.
- Administración en el APK: el APK es de cocina; una cuenta de Administración que entra ahí va a la web, como
  ya pasa con Recepción.

## 3. Decisiones de diseño

- **D-82 · Perfil Administración de solo consulta.** El tribunal pidió evaluar un perfil gerencial. Se
  agrega como **tercer rol, de consulta**: los dos roles operativos (Recepción y Cocina) no
  cambian, y Administración no opera pedidos. El nombre lo eligió el autor (2-dic). **No es el rol
  «Administrador» que quedó fuera de alcance en D-13** (cuentas, carta y precios desde la app): eso
  sigue fuera; Administración consulta la información del negocio para decidir, y no configura el
  sistema. Con esto queda definido quién hace qué fuera de la operación:

  | Tarea | Quién | Cómo |
  |---|---|---|
  | Consultar reportes e historial | Administración (la dueña) | Pantalla de Administración |
  | Crear, desactivar cuentas y asignar rol | Soporte técnico (el autor) | Consola de Keycloak, a pedido de la dueña |
  | Cambiar la carta y los precios | Soporte técnico | Archivo versionado de la carta (como en las tarjetas 05 y 14), a pedido de la dueña; el precio viejo queda en los pedidos ya vendidos |
  | Disponibilidad del día | Cocina (pizzas, extras) y Recepción (bebidas) | RF-13, sin cambios |

- **Roles operativos y rol de consulta, separados en el código.** Hoy varias rutas permiten
  "cualquier rol del sistema". Se separa `ROLES_OPERATIVOS` (recepción, cocina) del rol de
  consulta, y **todas las rutas existentes y el canal en vivo pasan a exigir un rol operativo**:
  agregar `administracion` no le abre nada que no sea suyo. Las pruebas lo comprueban ruta por ruta.
- **D-85 · Los números los calcula la base; el PDF lo arma el navegador.** Las agregaciones son
  SQL parametrizado (con la hora de Bolivia, como el número del día), así los totales de pantalla
  y del PDF salen de la misma respuesta. El PDF se genera en la app con el paquete `pdf` y se
  **descarga** (sin abrir ventanas ni pedir nada a otros sitios: la CSP no cambia); la tipografía
  va dentro de la app. Los gráficos son barras dibujadas con los propios widgets, sin librería de
  gráficos.

## 4. Fases

| Fase | Qué | Criterio de cierre |
|---|---|---|
| A ✅ 3-dic | API: rol y separación de roles; rutas `/api/v1/reportes/*` e `/api/v1/historial`; OpenAPI | `npm test` y `npm run test:integracion` en verde, con los casos nuevos |
| B ✅ 3-dic | App: pantalla de Administración (filtros, totales, barras, tablas) e historial (Administración y Recepción) | `flutter analyze` sin problemas y `flutter test` en verde; revisión del autor en local |
| C ✅ 4-dic | PDF de los cinco reportes | El autor descarga y abre los cinco PDF en local *(lo hizo en producción, el 7-dic)* |
| D ✅ 4–7-dic | Producción, fuera del horario del local: API, rol en Keycloak (script), web; cuenta de la dueña y `administracion.demo` para el tribunal | Reportes con datos reales en producción; un 403 de Administración contra una ruta operativa |

**Corte:** si al terminar el lunes 7-dic la fase D no está hecha, la tarjeta 18 (comprobante) se
justifica en el documento en lugar de construirse. (Era el viernes 4; se movió el 4-dic, cuando
la entrega del documento quedó para el miércoles 9 y la defensa para el martes 15.)

## 5. Pruebas

- **Matriz de acceso:** Administración recibe 403 en todas las rutas operativas y el canal en vivo la
  rechaza; Recepción y Cocina reciben 403 en los reportes; sin token, 401.
- **Validación:** fechas inválidas, *desde* posterior a *hasta*, más de 92 días o filtros
  desconocidos → 400 con el formato de error de siempre.
- **Números exactos contra PostgreSQL real** (suite de la tarjeta 15): un juego de datos conocido
  (pedidos en varios días, mitades, extras, bebidas, cancelaciones, venta directa) y cada reporte
  devuelve los valores calculados a mano.
- **App:** pruebas de widget de la pantalla de Administración y del historial con una API falsa; el PDF
  se genera y trae título, filtros, *generado por* y la fecha.

## 6. Datos personales

Ningún reporte ni PDF muestra el nombre o el celular del cliente: la lista de cancelaciones
identifica cada pedido por su fecha y número. Esos datos aparecen solo en el historial, donde
Recepción ya los ve hoy al atender.

## 7. Commits previstos

`17-P` (este plan) · `17-1` (API) · `17-2` (app) · `17-3` (PDF) · `17-4` (producción: script del
rol) · `17-E` (cierre).

## 8. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado con un cambio: el perfil se llama Administración (antes, Gerencia) |
| 2026-12-04 | Contraste con el informe del tribunal, punto por punto | Calza; para ser literal, cada pestaña lleva como título el nombre que el tribunal dio a su reporte |
| 2026-12-04 | Fechas oficiales: documento a más tardar el 9-dic, defensa el 15-dic | El autor mueve el corte al lunes 7 |
| 2026-12-07 | Revisión del autor en producción | Aprobada. Un detalle de los atajos queda anotado para después de la defensa (apartado 9, *Lo que queda conocido*) |

## 9. Evidencia

**Fase A (3-dic, noche): la API.**

- **Los roles, separados.** `autenticacion.js` distingue `ROLES_OPERATIVOS` (recepción y cocina)
  del rol de consulta, `administracion`. Las nueve rutas de la operación y el canal en vivo
  exigen un rol operativo; antes aceptaban *cualquier rol del sistema*, y ahora ese conjunto
  incluye a Administración. El canal la rechaza con `ROL_SIN_PERMISO` y no la mete en ninguna
  sala. Quien marca un producto agotado se toma del primer rol **operativo** del token.
- **Siete rutas nuevas, de solo lectura** (`rutas/reportes.js`): `/reportes/pedidos`,
  `/productos`, `/cancelaciones`, `/importes` y `/tiempos` (Administración) e `/historial` e
  `/historial/{id}` (Administración y Recepción). Los filtros se validan antes de tocar la base
  (`reportes/filtros.js`): periodo obligatorio en días de Bolivia, hasta 92, y nada de claves
  desconocidas. Las consultas (`reportes/consultas.js` y `reportes/historial.js`) agrupan,
  cuentan, suman y sacan percentiles en SQL parametrizado: R1 y R4 en un solo recorrido con
  `GROUPING SETS`, R5 con `percentile_cont`. Qué cuenta cada uno en los bordes: **D-90**.
- **El contrato:** las siete rutas en `docs/api/openapi.yaml`, con sus esquemas.
- **Keycloak:** el rol y la cuenta `administracion.demo` en `realm-maxpizzapp.json` (para una
  base nueva), y el paso 6 de `docker/keycloak/endurecer.sh` que los crea en un realm que ya
  existe (va con la fase D, `17-4`).
- **Las pruebas.** `npm test`: **375 de 375** (eran 332; 43 nuevas en `test/reportes.test.js` y
  una en el canal). `npm run test:integracion`: **20 de 20** contra PostgreSQL 17.10 (eran 11;
  9 nuevas en `test-integracion/reportes.test.js`, con siete pedidos sembrados y sus horas, y
  dos fuera del periodo). Reportes en `docs/pruebas/reportes/api.txt` e `integracion.txt`.
  Casos CP-44 a CP-47 en `docs/pruebas/README.md`.
- **Las pruebas fallan cuando la regla se rompe.** Contar la mitad como pizza entera, contar como
  demora los 15 minutos justos, contar los cancelados como vendidos, abrir la cola a
  Administración y dejar entrar al canal a cualquier rol: cada cambio hizo fallar al menos una
  prueba (1, 1, 1, 2 y 1). Cada archivo se restauró y su huella SHA-256 coincidió con la
  original.

**Fase B (3-dic, noche): la app.**

- **El rol en la app.** `Usuario` reconoce `administracion`; si una cuenta tuviera dos roles, manda
  el operativo. Una cuenta de Administración va a su pantalla; en el APK de cocina, como
  Recepción, ve que trabaja en la web.
- **La pantalla de Administración** (`pantallas/administracion/`): una pestaña por reporte y una
  para el historial. La pestaña lleva un nombre corto, para que las seis entren en la barra; arriba
  del contenido va el **título del reporte con las palabras del tribunal**: *Pedidos por periodo,
  modalidad y estado*, *Productos más y menos solicitados*, *Cancelaciones y motivos* e *Importes
  de pedidos entregados*; el quinto, *Tiempos entre estados*, sale de su recomendación de medir
  los tiempos entre estados. El PDF usará los mismos (`Reporte` en `reportes/reportes.dart`). El periodo se elige con atajos (*Hoy*, *Ayer*, *Últimos 7 días*, *Este
  mes*, *Mes anterior*) o con *Otras fechas*, donde se escriben como día/mes/año; la app
  controla lo mismo que el servidor (que la fecha exista, que «desde» no pase a «hasta», hasta
  92 días) y no consulta si algo está mal. Cada pestaña consulta la primera vez que se abre y
  después solo cuando cambia el periodo. Cada reporte trae sus totales, sus gráficos y su
  tabla con los números de la API, sin calcular nada en la app (D-85). Los importes dicen
  arriba, antes que nada, que no son un registro de cobros. Un producto que no se vendió no se
  muestra entre los más solicitados (sí entre los menos); si no se vendió nada, lo dice.
- **Los gráficos**, dibujados con widgets: una sola serie por gráfico, en el rojo de las
  acciones; barras horizontales para comparar cosas con nombre y columnas por día. Barras
  finas (hasta 24 px), con la punta redondeada y la base recta; el número va en la punta de
  cada barra horizontal y, en las columnas, solo sobre la más alta; los demás, en el tooltip y
  siempre en la tabla de al lado.
- **El historial** (`pantallas/historial/`): filtros por periodo, estado, modalidad, número
  (solo cifras, del 1 al 9999) y parte del nombre del cliente (hasta 60 letras); de a 20, del
  más nuevo al más viejo, con *Anterior* y *Siguiente*; al tocar un pedido, sus líneas, el
  total, quién lo registró y cada cambio de estado con quién, cuándo y el motivo. Lo usan
  Administración (su pestaña) y Recepción, que lo abre con *Historial* desde la pestaña
  *Pedidos*, encima de todo: la venta a medio armar queda como estaba. El celular solo aparece
  si lo manda el servidor, es decir, para Recepción (D-31).
- **Por qué *Historial* no está en la barra de Recepción.** Ahí fue primero, y la prueba del
  RNF-04 lo frenó: a 1366 px, con un ícono más en la barra, las pestañas de Recepción se
  desplazaban 33 px de lado. En la pestaña *Pedidos*, junto a los activos, cabe y queda donde
  se lo busca: el pedido que no está entre los activos se busca en el historial.
- **Las pruebas.** `flutter analyze`, sin problemas. `flutter test`: **393 de 393** (eran 347).
  Nuevas: `reportes_test.dart` (fechas, periodo y atajos, la lectura de los cinco reportes y
  del historial, las direcciones que arma el cliente), `pantalla_administracion_test.dart`
  (con una fuente falsa con los números de la suite de integración: cada pestaña consulta al
  abrirse y con el periodo elegido, las fechas malas no llegan al servidor, el error se puede
  reintentar, el RNF-04 a 1366 y 768 px en las seis pestañas y el celular sin desbordes) e
  `historial_test.dart` (los filtros, las páginas, el detalle con el motivo, el celular solo si
  llega, el RNF-04 y el celular); y casos en `segun_rol_test.dart` y `cliente_api_test.dart`.
  Las pruebas de Recepción se arman ahora con el botón *Historial*, como en la app. Casos
  CP-48 y CP-49 en `docs/pruebas/README.md`.
- **Las pruebas fallan cuando la regla se rompe.** Aceptar 93 días, buscar sin el estado
  elegido, borrar la aclaración de los importes, dejar entrar a Administración al APK, cambiar el
  título de Productos y mostrar entre los más solicitados los que no se vendieron: cada cambio
  hizo fallar al menos una prueba. Cada archivo se restauró y su huella SHA-256 coincidió con la
  original.
- **En la instalación local** (3-dic, 23:50): reconstruida con el código nuevo. El paso 6 de
  `docker/keycloak/endurecer.sh` creó el rol y la cuenta `administracion.demo` en un Keycloak
  de verdad, y al repetirlo dijo «ya estaba» y no cambió nada. Con esa cuenta, por PKCE:
  `/sesion` con su rol, 200 en los cinco reportes y en el historial, y 403 `ROL_SIN_PERMISO` en
  `/pedidos` y `/productos`. (El script va en `17-4`, con la fase D.)

**Fase C (4-dic, madrugada): el PDF.**

- **Lo que se imprime es lo que se ve.** Cada reporte se describe una sola vez
  (`reportes/contenido_de_reporte.dart`): el título, el periodo y los filtros, el aviso, los
  totales y cada sección con sus barras, sus columnas por día y sus tablas con la fila de total,
  con los números de la API y sin calcular nada (D-85). La pantalla
  (`pantallas/administracion/contenido_en_pantalla.dart`) y el PDF (`reportes/pdf_de_reporte.dart`)
  dibujan esa misma descripción, así que no pueden mostrar números distintos. Al gráfico por día
  de Pedidos se le sumó su tabla con el total, en la pantalla y en el papel: en el papel no hay
  tooltip.
- **El PDF**, con el paquete `pdf` 3.13.1 (versión fijada): tamaño carta; arriba, el logotipo,
  *Max's Pizzas* y *Max Pizzapp · Reportes de Administración*; el **título** del reporte con las
  palabras del tribunal y, debajo, los **filtros aplicados** (el periodo y, en Productos, la
  categoría), **Generado por** (el nombre y el usuario de la sesión) y **Fecha y hora de
  impresión**. Después, el aviso de los importes, los **totales**, los **gráficos de barras** y las
  **tablas**, cada una con su total. Al pie de cada hoja, quién lo generó, cuándo y *Página n de
  m*; desde la segunda, una línea arriba recuerda de qué reporte y periodo es. Una tabla larga
  sigue en la hoja siguiente con su encabezado repetido, y el título de una sección no queda solo
  al pie de una hoja. El archivo se llama `max-pizzapp-<reporte>-<desde>-al-<hasta>.pdf`.
- **La letra va dentro de la app** (Roboto, con su licencia Apache 2.0, en
  `frontend/assets/fuentes/`): el PDF se ve igual en cualquier visor, con sus tildes y su «ñ».
  Roboto no tiene la flecha «→», así que los tramos de Tiempos se escriben con palabras (*Del
  registro al inicio de la preparación*…), en la pantalla y en el PDF.
- **La descarga** (`reportes/descarga_web.dart`): el navegador arma el archivo en la misma
  página y lo baja con un enlace; no abre ventanas ni pide nada a otro sitio, así que la política
  de contenido (CSP) no cambió. La importa solo `main.dart`, la web: el APK de cocina no tiene
  Administración. Cada pestaña de reporte lleva *Descargar PDF*; mientras se arma, el botón
  espera; si falla, la pantalla lo dice y se puede reintentar. El historial no es un reporte y no
  tiene PDF.
- **Las pruebas.** `flutter analyze`, sin problemas. `flutter test`: **408 de 408** (eran 393).
  Nuevas: `contenido_de_reporte_test.dart` (7: los títulos del tribunal, el periodo como primer
  filtro, las tablas con su total, la categoría, las cancelaciones sin datos del cliente, el aviso
  de los importes y las medianas), `pdf_de_reporte_test.dart` (5: lo que va debajo del título, el
  nombre del archivo, los cinco reportes armados con la letra adentro y **ningún carácter en
  blanco**, un periodo de 92 días en varias hojas y el archivo comprimido, como se descarga) y
  tres en `pantalla_administracion_test.dart` (cada pestaña descarga su reporte con quién y
  cuándo, y Productos con su categoría; el error se avisa y no descarga; donde no hay cómo
  descargar, no hay botón). El RNF-04 se prueba ahora con el botón en la pantalla. Caso CP-50
  en `docs/pruebas/README.md`.
- **Las pruebas fallan cuando la regla se rompe.** Quitar *Generado por* del encabezado, poner
  otro autor en el archivo, tomar la hora de impresión de otro reloj, callar el error, escribir
  una flecha que la letra no tiene, no llevar la categoría al PDF y quitar el total de la tabla
  por día: cada cambio hizo fallar al menos una prueba (1, 1, 1, 1, 1, 3 y 1). Cada archivo se
  restauró y su huella SHA-256 coincidió con la original.
- **Los cinco PDF, mirados.** Armados con los números de la suite de integración y leídos con
  `pdftotext`: los títulos, los filtros, *Generado por*, la fecha y hora y los mismos números de
  la pantalla; un Pedidos de 92 días salió en cuatro hojas. Al mirarlos se corrigieron dos
  cosas: con pocos días, las columnas por día eran bloques anchos (ahora son finas, como en la
  pantalla), y el título de una sección podía quedar solo al pie de una hoja.
- **En la instalación local** (4-dic, 01:10): la web reconstruida con el código nuevo. Con
  `administracion.demo`, *Descargar PDF* en Pedidos y en Tiempos armó en el navegador
  `max-pizzapp-pedidos-2026-11-28-al-2026-12-04.pdf` (85 787 bytes) y
  `max-pizzapp-tiempos-2026-11-28-al-2026-12-04.pdf` (84 686): de `%PDF-1.5` a `%%EOF`, con
  Roboto adentro y sin Helvetica, el logotipo y el autor, y la pantalla avisó «PDF descargado».
  La consola, sin errores: la política de contenido no bloqueó nada. Para no llenar la carpeta
  de descargas, el enlace se interceptó en la página y el archivo se leyó ahí; bajarlos y
  abrirlos es la revisión del autor.

**Fase D (4 al 7-dic): producción.**

- **La API** (vie 4-dic, ~01:50): `git pull` en el servidor, de `b66fd15` (8-oct) a `14f7968`
  (`17-4`), y el backend reconstruido. `/api/v1/reportes/pedidos` sin token responde 401: la ruta
  nueva está. `05_carta.sql` solo traía comentarios (tarjeta 20): la base no necesitó nada. El
  backend corre con Node **v24.23.0**.
- **Keycloak** (vie 4-dic, ~18:40): `scripts/endurecer-keycloak.sh` con la cuenta permanente de
  la consola. El paso 6 dejó el rol `administracion` y la cuenta `administracion.demo` con ese
  rol (dijo «ya estaba» en los dos), y el resumen final lo confirma: el rol entre los del realm,
  `administracion.demo` como única cuenta con él y el rol por defecto vacío. La cuenta recibió
  la contraseña de las cuentas de demostración, la misma que ya tiene el tribunal.
- **La web** (vie 4-dic, 18:42): `publicar-web.sh`, versión `20261204-184221` (0.5.0+5; 104 s de
  compilación). Desde afuera, el `main.dart.js` de producción es idéntico al compilado y trae
  *Descargar PDF*; la web y `/api/v1/salud` responden 200. Siguen en el servidor las dos
  versiones anteriores para volver atrás.
- **Administración solo consulta, en producción** (lun 7-dic, ~00:45). El autor corrió desde su PC
  una comprobación de solo lectura que entra como `administracion.demo` por el mismo flujo del
  navegador (PKCE contra `auth.maxpizzapp.tech`) y pide cuatro rutas:

  | Ruta | Esperado | Obtenido |
  |---|---|---|
  | `GET /reportes/pedidos?desde=2026-10-01&hasta=2026-12-04` | 200 | 200 |
  | `GET /historial?desde=2026-10-01&hasta=2026-12-04` | 200 | 200 |
  | `GET /pedidos` | 403 | 403 |
  | `GET /productos` | 403 | 403 |

  No creó ni cambió nada.
- **La revisión del autor en producción** (lun 7-dic): con `administracion.demo`, las seis
  pestañas con el periodo del 01/10 al 04/12/2026 (los pocos pedidos de prueba que tiene
  producción: el local adopta el sistema después de la defensa, D-89) y un PDF descargado y
  abierto; con `recepcion.demo`, el botón *Historial* en *Pedidos*. Todo bien.
- **La cuenta de la dueña:** creada por el autor en la consola, con el rol `administracion` y
  nada más, y una contraseña temporal que ella cambia al entrar. Su nombre no va al
  repositorio.

**Lo que queda conocido.** Cuando dos atajos dan el mismo periodo, el selector resalta el
primero de la lista, no el que se tocó: el día 1 de cada mes, *Este mes* es lo mismo que *Hoy*,
y el día 7, lo mismo que *Últimos 7 días*. Los números son los correctos, y la línea de abajo
(«Del 01/12/2026 al 07/12/2026 · 7 días») dice el periodo exacto; solo confunde el chip marcado.
Lo encontró el autor el 7-dic. El arreglo (que la pantalla recuerde el atajo tocado) queda para
después de la defensa.
