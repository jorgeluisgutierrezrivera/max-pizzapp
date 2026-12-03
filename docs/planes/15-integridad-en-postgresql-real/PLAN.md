# Plan 15 — Integridad y concurrencia en PostgreSQL real

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 15 — Integridad y concurrencia en PostgreSQL real
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** ✅ **Hecho** — cerrada el 2026-12-02, el día en que se abrió: 11 de 11 en local y
  en la integración continua
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *verificar las restricciones y
  transacciones de PostgreSQL, la numeración diaria, los precios históricos y la concurrencia*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Demostrar **contra un PostgreSQL de verdad** lo que hoy solo está escrito en el esquema y en el
código: que dos ventas a la vez no repiten ni saltan el número del día, que una venta que falla no
deja nada a medias ni gasta un número, que un pedido conserva el precio con el que se vendió y que
dos personas que tocan el mismo pedido a la vez no lo dejan en un estado imposible.

**Por qué hace falta:** las 332 pruebas de la API usan una **base simulada** (comprueban que las
consultas van parametrizadas y en el orden correcto de la transacción, pero no las ejecuta
PostgreSQL). Las sondas sí usan la base real, pero de a una petición: ninguna prueba hoy dispara
dos ventas **en el mismo instante**.

**Lo que ya existe y se pone a prueba (no se cambia):**

| Regla | Dónde vive |
|---|---|
| Número del día sin huecos ni repetidos | `pg_advisory_xact_lock` + `max()+1` (`pedidos/crear.js`) y `UNIQUE (dia, numero_del_dia)` (`07_…sql`) |
| La venta es atómica | `BEGIN … COMMIT / ROLLBACK` (`pedidos/crear.js`) |
| Cambios de estado sin carreras | `SELECT … FOR UPDATE` (`pedidos/estados.js`, `pedidos/agregar.js`) |
| Precio histórico | `detalle_pedido.precio_unitario` y `pedido.total` guardados al vender |
| Reglas de dominio | los `CHECK` y `UNIQUE` de `01_schema.sql` a `09_…sql` |

## 2. Alcance

**Incluye:**

- Una **suite de integración** nueva (`backend/test-integracion/`), con su comando
  `npm run test:integracion`. Cada corrida crea una base **desechable**, le aplica las migraciones
  de `docker/postgres/init/` en orden (de la 01 en adelante: la 00 crea la base de Keycloak) y la
  borra al final. Monta la **aplicación real** (`crearApp`) con un `pg.Pool` real y el emisor de
  tokens local de las pruebas (`test/soporte/emisor.js`).
- Los casos de la sección 4.
- El trabajo de **integración continua**: un trabajo nuevo en `pruebas.yml` con un servicio
  `postgres:17-alpine` (la misma versión de producción) que corre la suite en cada push.
- Su reporte versionado (`docs/pruebas/reportes/integracion.txt`) y sus filas en la tabla de
  casos (`docs/pruebas/README.md`, CP-32 en adelante).
- README: cómo correrla en local (`docker run` de un PostgreSQL efímero en el puerto 5433).

**No incluye:**

- Cambios en el código de la API ni en el esquema. Si una prueba falla, se para, se registra el
  error y se decide aparte (sería un hallazgo, no un ajuste de la prueba).
- Producción: nada de esta tarjeta toca el servidor.
- Reemplazar la suite actual: las 332 pruebas siguen igual y siguen sin necesitar base.

## 3. Decisiones de diseño

- **D-83 · La concurrencia se prueba por HTTP contra la app real.** Las ventas simultáneas se
  disparan con `Promise.all` contra el servidor Express levantado en un puerto local, cada una con
  su conexión del pool. Así se prueba lo mismo que pasa en el local: varias peticiones que llegan
  juntas y compiten por el bloqueo.
- **El fallo a mitad de la venta se provoca en la base, no en el código:** la base desechable
  recibe un disparador de prueba que lanza un error al insertar una línea con una observación
  marcada. El disparador existe solo en esa base; el esquema de producción no cambia.

## 4. Casos

| # | Caso | Resultado esperado |
|---|---|---|
| 1 | 30 ventas de Recepción lanzadas a la vez | 30 pedidos con los números 1 a 30, sin repetidos ni huecos; el orden de los números es el de `creado_en` |
| 2 | Una venta falla a mitad (disparador) y después llega otra | La que falla responde error y no deja pedido, líneas ni cliente; la siguiente recibe el número que la fallida no gastó |
| 3 | Insertar a mano un número del día repetido | PostgreSQL lo rechaza (`23505`, `pedido_numero_del_dia_unico`) |
| 4 | Pedidos de ayer y venta de hoy (hora de Bolivia) | La numeración de hoy empieza en 1 |
| 5 | Vender, cambiar el precio del producto en la carta, leer el pedido | Línea y total con el precio viejo; una venta nueva usa el precio nuevo |
| 6 | Dos *Empezar* simultáneos de Cocina sobre el mismo pedido | Uno gana (200) y el otro recibe 409; el historial tiene un solo paso |
| 7 | *Cancelar* de Recepción y *Empezar* de Cocina a la vez | Gana uno; el pedido queda cancelado **o** en preparación, nunca los dos ni ninguno; historial coherente |
| 8 | *Agregar* una pizza y *Listo* a la vez | O la pizza entra antes de *Listo*, o se rechaza porque ya está listo (solo bebidas); total = suma de líneas |
| 9 | Restricciones de dominio insertando directo en la base: cantidad 0, precio negativo, motivo sin cancelación, cancelación sin motivo, mitad igual a la pizza | Cada una rechazada por su `CHECK` (`23514`) |
| 10 | Venta directa de bebidas | Nace entregada, sin cliente ni número, y no consume número del día |

## 5. Fases

| Fase | Qué | Criterio de cierre |
|---|---|---|
| A | Soporte: base desechable, migraciones, app con pool real | Corre un caso trivial (salud contra la base) en local |
| B | Casos 1 a 10 | Todos en verde en local, 5 corridas seguidas sin fallos intermitentes |
| C | CI + reporte + tabla de casos + README | Trabajo *Integración (PostgreSQL)* en verde en GitHub |

## 6. Riesgos

- **Pruebas intermitentes** por tiempos: se evitan esperas fijas; las aserciones miran el
  resultado final en la base, no el orden de llegada de las respuestas.
- **Puerto 5433 ocupado** en la máquina del autor: el puerto sale de una variable de entorno.

## 7. Commits previstos

`15-P` (este plan, `095bd0a`) · `15-1` (suite y casos, `2323ece`) · `15-2` (CI, reporte, tabla
de casos, README, `814468a`) · `15-E` (cierre: evidencia en este archivo).

## 8. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
| 2026-12-02 | Al construirla: un caso 0 (la API contra la base, el criterio de la fase A); el caso 9 con ocho restricciones en vez de cinco (se suman el motivo en blanco, el número del día 0 y el pedido pendiente sin cliente); y la comprobación de que la suite falla si se quita el bloqueo (sección 9) | Dentro del alcance: no cambia el código de la API ni el esquema |
| 2026-12-02 | La corrida de la CI sobre `814468a`, con los tres trabajos en verde | Cerrada |

## 9. Evidencia

| Fase | Resultado | Estado |
|---|---|---|
| A — soporte | El caso 0 en verde: `GET /salud` responde `ok` contra la base real, con la carta cargada | ✅ 2-dic |
| B — casos 1 a 10 | 11 de 11 en verde, en **cinco corridas seguidas** y en la del reporte | ✅ 2-dic |
| C — CI, reporte, tabla, README | El trabajo *Integracion (PostgreSQL)* en verde en GitHub, con el reporte, la tabla (CP-32 a CP-41) y el README | ✅ 2-dic |

**El entorno, 2-dic, en local:** PostgreSQL 17.10 (`postgres:17-alpine`, la imagen de
producción) en un contenedor efímero en el puerto 5433; Node 24.22.1; Windows 11. Cada caso
clona una plantilla con las migraciones 01, 02, 04, 05, 06, 07, 08 y 09, y la borra al
terminar. La suite tarda unos 15 s. La de la API, sin cambios: 332 de 332.

**Fases A y B.** Los once casos, en verde en cinco corridas seguidas: ningún fallo
intermitente. Las carreras de los casos 7 y 8 se reparten distinto en cada corrida (en el 7,
de 6 a 9 cancelados de 10), lo que muestra que de verdad compiten; el resultado final, en
cambio, siempre es coherente. El reporte, [`integracion.txt`](../../pruebas/reportes/integracion.txt).

**La suite falla cuando debe.** Una prueba de concurrencia que siempre pasa podría no estar
probando nada. Se quitó cada mecanismo, uno a la vez, y se volvió a correr:

- **Sin el `pg_advisory_xact_lock`** de `pedidos/crear.js`, de 30 ventas simultáneas **solo
  4 se guardaron**; las otras 26 respondieron 500, frenadas por la restricción
  `pedido_numero_del_dia_unico` (`23505`). La restricción impidió los números repetidos, pero
  sin el bloqueo 26 clientes se habrían quedado sin pedido.
- **Sin el `FOR UPDATE`** de `pedidos/estados.js`, dos *Empezar* simultáneos respondieron
  **200 y 200**.

Los dos archivos se restauraron y su huella SHA-256 se comparó con la original: idénticas.

**Fase C, en GitHub.** Con el push de `15-2`, la corrida
[47005782933](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/runs/47005782933)
de *Pruebas* (sobre `814468a`) dejó en verde sus tres trabajos: *API (npm test)*, *App (flutter
test)* y el nuevo, ***Integracion (PostgreSQL)***. Este último levantó `postgres:17-alpine` como
servicio, corrió la suite y su reporte, y guardó el artefacto `reporte-integracion`, en 27 s, en
una máquina limpia de Ubuntu 24.04. La corrida de `2323ece`, el commit anterior, también quedó
en verde: ese commit todavía no tenía el trabajo nuevo, y la suite de la API no cambió.

**Ningún hallazgo:** los diez casos del plan pasaron sin tocar el código de la API ni el
esquema.
