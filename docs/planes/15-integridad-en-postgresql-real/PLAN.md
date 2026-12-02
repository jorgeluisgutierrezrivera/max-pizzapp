# Plan 15 — Integridad y concurrencia en PostgreSQL real

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 15 — Integridad y concurrencia en PostgreSQL real
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Aprobado — 2026-12-02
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

`15-P` (este plan) · `15-1` (suite y casos) · `15-2` (CI, reporte, tabla de casos, README) ·
`15-E` (cierre: evidencia en este archivo).

## 8. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
