# Plan 18 — El comprobante del pedido (RF-12)

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 18 — El comprobante del pedido (RF-12)
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Postergada — 2026-12-07 (D-91). Aprobada el 2-dic, sujeta al corte de la tarjeta
  17. La 17 cerró dentro del corte (lunes 7), pero el autor decidió dar esos días al documento y
  a la 19. No se construyó: RF-12 queda como trabajo futuro y este plan, listo para retomarla
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *completar o justificar RF-12*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Cumplir RF-12 tal como está escrito: *CA-12.1 presenta productos, cantidades, total y número;
CA-12.2 si no existe, informa «Pedido no encontrado»*.

## 2. Alcance

**Incluye:**

- En Recepción, un botón **Comprobante** en cada pedido de *Pedidos*, en el historial (tarjeta 17)
  y al confirmar una venta (también la venta de bebidas, que no tiene número: dice *Venta de
  bebidas*).
- El comprobante en pantalla y en **PDF descargable** (el mismo armado de la tarjeta 17):
  logotipo y nombre del local, número del día, fecha y hora, cliente y modalidad, cada línea con
  cantidad, producto (sabores de cada mitad y sus extras), precio unitario y subtotal, total y
  estado. Al pie: *Comprobante interno del pedido; no es factura*.
- `GET /api/v1/pedidos/:id` para Recepción (si no existe ya con esa forma), con 404
  `PEDIDO_NO_ENCONTRADO` → «Pedido no encontrado» (CA-12.2).
- Pruebas: API (200, 404, 403 de Cocina y de Administración), widget y contenido del PDF.

**No incluye:**

- **Factura fiscal** ni conexión con Impuestos Nacionales: el comprobante es interno.
- Impresora térmica o envío por WhatsApp: se descarga el PDF y se imprime o comparte desde ahí.
- Cocina: no ve comprobantes (no cobra ni atiende al cliente).

## 3. Decisiones de diseño

- **D-86 · El comprobante es un documento interno, no una factura.** Muestra lo que el sistema
  registró del pedido; el cobro y la facturación siguen fuera del sistema, como se aclara en el
  1.2 y en el 2.3.4.

## 4. Fases

| Fase | Qué | Criterio de cierre |
|---|---|---|
| A | API y app (pantalla + PDF) con sus pruebas | Suites en verde; el autor descarga un comprobante en local |
| B | Producción, fuera del horario del local | El autor descarga el comprobante de un pedido real |

## 5. Commits previstos

`18-P` (este plan) · `18-1` (código y pruebas) · `18-E` (cierre).

## 6. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado con un cambio: el perfil se llama Administración (antes, Gerencia) |
