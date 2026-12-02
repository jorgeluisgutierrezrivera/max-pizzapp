# Plan 20 — Los precios reales de los extras

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 20 — Los precios reales de los extras
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Aprobado — 2026-12-02. **Espera la lista de precios de la dueña**
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *validar los precios de los extras*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Que los extras tengan **los precios que cobra el local**, como ya pasó con las pizzas (tarjeta 05)
y las bebidas (tarjeta 14). Hoy son los únicos precios provisionales de la carta.

## 2. Alcance

**Incluye:**

- Una migración nueva (`10_extras_reales.sql`) que actualiza nombre y precio de cada extra según
  la lista de la dueña, idempotente (solo cambia si el valor viejo existe), igual que las de las
  tarjetas 05 y 14. Si la dueña agrega o quita extras, se crean o se marcan no disponibles; no se
  borra ninguno (los pedidos viejos los nombran).
- Los pedidos ya vendidos **conservan su precio** (D-27): el cambio vale para las ventas nuevas.
- Producción fuera del horario del local; el autor lo ve en una venta de la PC sin confirmarla.
- README, sondas y tabla de casos si nombran un precio de extra.

**No incluye:** cambios en la API, en la app ni en el APK (leen la carta de la API).

## 3. La lista (la completa el autor con la dueña)

| Extra hoy | Precio provisional | Nombre real | Precio real (Bs) |
|---|---|---|---|
| Extra choclo | 5,00 | | |
| Extra jamón | 8,00 | | |
| Extra peperoni | 10,00 | | |
| Extra queso | 8,00 | | |
| *(otro que use el local)* | — | | |

## 4. Commits previstos

`20-P` (este plan) · `20-1` (migración) · `20-E` (cierre).

## 5. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
