# Plan 16 — La señal de demora (RF-10)

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 16 — La señal de demora (RF-10)
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Aprobado — 2026-12-02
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
| A | Etiqueta en Cocina y Recepción + pruebas | `flutter analyze` sin problemas y `flutter test` en verde |
| B | Producción fuera del horario del local | Web publicada (versión nueva en `version.json`), APK 0.5.0 en su Release con SHA-256, el autor lo ve en la PC y en el teléfono |

## 5. Commits previstos

`16-P` (este plan) · `16-1` (código y pruebas) · `16-2` (versión 0.5.0) · `16-E` (cierre).

## 6. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
