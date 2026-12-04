# Plan 16 — La señal de demora (RF-10)

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 16 — La señal de demora (RF-10)
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** ✅ **Hecho** — cerrada el 2026-12-03: la fase A el 2-dic y la fase B, en
  producción, el 3-dic, con la web y el APK 0.5.0 probados por el autor
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *completar o justificar RF-10*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Completar RF-10. Hoy la tarjeta de cocina ya muestra *hace N min* y se redibuja sola (CA-10.1),
pero falta **CA-10.2: al superar 15 minutos, el pedido activo muestra «Demorado»**.

## 2. Alcance

**Incluye:**

- **Cocina** (web y APK): en la cola, el pedido pendiente o en preparación que pasa los 15 minutos
  desde que se registró muestra la etiqueta **Demorado**: texto e ícono, no solo color (RNF-03). El
  orden de la cola no cambia: sigue siendo por llegada.
- **Recepción**: en *Pedidos*, la misma etiqueta en los pedidos pendientes o en preparación, para
  que el mostrador vea la demora antes de que pregunte el cliente (es el problema del 1.2).
- Las pruebas de widget de las dos pantallas con un reloj controlado: 14:59 sin etiqueta, 15:01 con
  etiqueta, listo o entregado nunca.
- Producción: la web publicada y el **APK 0.5.0** en un Release nuevo (el enlace estable
  `latest/download` sigue funcionando).

**No incluye:**

- Sonido ni alerta emergente por demora: la cocina ya tiene el timbre de pedido nuevo y un segundo
  sonido confundiría.
- Configurar el umbral desde la app: queda fijo en 15 minutos.
- Cambios en la API o en la base: el cálculo usa `creado_en`, que el pedido ya trae.

## 3. Decisiones de diseño

- **D-84 · 15 minutos, contados desde el registro.** Es el criterio CA-10.2 y coincide con el
  tiempo de preparación que estimó la dueña (12 a 15 minutos, 1.2). Se cuenta desde `creado_en`
  porque la demora que siente el cliente empieza al pedir, no cuando cocina empieza.
- **El reloj es el del dispositivo**, como el *hace N min* que ya existe. Un reloj desfasado
  correría la etiqueta lo mismo que corre los minutos; se anota como límite.

## 4. Fases

| Fase | Qué | Criterio de cierre |
|---|---|---|
| A ✅ 2-dic | Etiqueta en Cocina y Recepción + pruebas | `flutter analyze` sin problemas y `flutter test` en verde |
| B ✅ 3-dic | Producción fuera del horario del local | Web publicada (versión nueva en `version.json`), APK 0.5.0 en su Release con SHA-256, el autor lo ve en la PC y en el teléfono |

## 5. Commits previstos

`16-P` (este plan) · `16-1` (código y pruebas) · `16-2` (versión 0.5.0) · `16-E` (cierre).

## 6. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
| 2026-12-02 | La sección 2 cita RNF-03 para «texto e ícono, no solo color»; el criterio que lo pide es CA-10.2 (*«demorado», además del color*). RNF-03 trata los pasos de la venta y los cuatro estados de cada vista | Se corrige la cita en el código y en la evidencia; el alcance no cambia |

## 7. Evidencia

**Fase A (2-dic, noche).**

- **El código.** `Pedido.demorado(ahora)` en `lib/pedidos/pedido.dart`: verdadero si el pedido
  sigue en cocina (pendiente o en preparación) y lleva **más** de `esperaRazonable`, 15 minutos,
  desde `creadoEn`. La etiqueta es un solo widget, `EtiquetaDemorado`
  (`lib/pantallas/etiqueta_demorado.dart`): «Demorado» con un reloj de arena, letra blanca sobre
  el rojo de error del tema. En la cola de cocina va primera entre las etiquetas de la tarjeta;
  en *Pedidos* de recepción, junto a *hace N min*. Las dos pantallas ya se redibujaban cada 30 s
  por *hace N min*: la etiqueta aparece con ese mismo redibujo, a lo sumo 30 s después de los 15
  minutos. El orden de la cola no cambió. La API y la base, tampoco.
- **Las pruebas.** `flutter analyze`: sin problemas. `flutter test`: **347 de 347** (eran 338),
  en [`docs/pruebas/reportes/app.txt`](../../pruebas/reportes/app.txt). Las 9 nuevas: en cocina,
  14:59 y 15:01 pendiente y en preparación, la etiqueta que aparece sola al pasar 30 s sin
  volver a leer la cola, el orden por llegada y el celular de 360 px; en recepción, la regla por
  estado (listo, entregado y cancelado nunca; a los 15:00 justos, todavía no), 14:59 y 15:01 con
  un listo de 40 minutos, la que aparece sola y se va al pasar a listo, y el celular; y el
  contraste de la etiqueta, 6,5 a 1. Casos CP-42 y CP-43 en
  [`docs/pruebas/README.md`](../../pruebas/README.md).
- **Las pruebas fallan cuando la regla se rompe.** Con «llegar a 15» en vez de «superar 15»,
  falló 1; sin mirar el estado, 3; con el umbral en 16 minutos, 7. El archivo se restauró y su
  SHA-256 coincidió con el original.
- **Cómo se ve.** Una captura de las tarjetas dibujadas con las fuentes reales: cocina con un
  pedido de 16 minutos (con la etiqueta) y uno en preparación de 14 (sin ella); recepción con
  uno de 16 (con ella) y un listo de 25 (sin ella); y una tarjeta a 360 px. Va en
  `documento/evidencias/2026-12-02-demorado-tarjetas.png`, fuera del repositorio, como las
  demás capturas.

**En GitHub:** `ef7f703` (el código) y `04e5d52` (la versión 0.5.0+5), el 3-dic a las 00:07. La
corrida 47032841819 de *Pruebas* sobre `04e5d52`, en verde: *App* en 88 s, *API* en 28 s e
*Integracion (PostgreSQL)* en 29 s; *Instalacion*, también en verde, y lo mismo sobre `ef7f703`.

**Fase B (3-dic, desde las 17:37, antes del horario del local).**

- **La web:** `publicar-web.sh`, versión `20261203-173736` (141 s de compilación). Desde afuera,
  `version.json` dice 0.5.0+5 y el `main.dart.js` de producción es idéntico al compilado y trae
  «Demorado». La salud de la API, 200. El servidor conserva las versiones anteriores para
  volver atrás. **La API y la base no cambiaron:** no hizo falta actualizar el servidor.
- **El APK 0.5.0+5:** `compilar-apk.sh`, 54 465 047 bytes en 369 s, *versionName* 0.5.0 y
  *versionCode* 5, firmado con la misma llave que las versiones anteriores (certificado
  `3c:32:be:ac…ba:06:b0:1a`), SHA-256
  `6e2bee57d25459682d51704c8a26b3a26c64cf2d1a489bb696dd12b1b4e1e609`.
- **El *Release* `apk-cocina-0.5.0`:** publicado por el autor a las 21:37. Según la API pública
  de GitHub, es el *latest* y su tag apunta a `04e5d52`. El archivo `max-pizzapp-cocina.apk`
  pesa 54 465 047 bytes y su *digest* es `sha256:6e2bee57…e609`, igual al compilado. El enlace
  estable `releases/latest/download/max-pizzapp-cocina.apk` redirige a `apk-cocina-0.5.0` y
  entrega esos mismos 54 465 047 bytes.
- **La prueba del autor, contra producción.** Desde recepción, en Chrome, registró a las 21:41
  un pedido ficticio, el número 1 del día, *Para comer aquí*: dos pizzas y una soda. Lo dejó
  pendiente y esperó con las dos pantallas abiertas: *Pedidos* en la PC y la cola del APK
  0.5.0 en el teléfono. Pasados los 15 minutos, las dos tarjetas mostraron «Demorado», con el
  reloj de arena; el teléfono marcaba las 21:57. Las dos decían todavía *hace 15 min*: los
  minutos se cuentan enteros, así que un pedido de 15 minutos y medio dice 15 y ya pasó el
  umbral (D-84). Las capturas, `2026-12-03-demorado-recepcion-pc.png` y
  `2026-12-03-demorado-cocina-apk.png`, van en `documento/evidencias/`, fuera del repositorio.
- **Y después.** A los 31 minutos, todavía pendiente, seguía marcado. A las 22:13 el autor lo
  canceló desde recepción con el motivo «Prueba de la tarjeta 16». *Pedidos* quedó en 0, y el
  teléfono lo sacó de la cola en vivo, con el aviso de que recepción lo canceló. Capturas
  `2026-12-03-demorado-31min-cancelar-pc.png`, `2026-12-03-cancelado-recepcion-pc.png` y
  `2026-12-03-cancelado-cocina-apk.png`.

**El cierre:** `16-E`, este plan, el índice de planes y los casos CP-42 y CP-43 en ✅.
