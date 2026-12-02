# Plan 19 — Respaldos automáticos y restauración completa

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 19 — Respaldos automáticos y restauración completa
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Aprobado — 2026-12-02
- **Entrada al tablero:** 2026-12-02. El tribunal pidió *automatizar respaldos de negocio y
  Keycloak* y *completar la prueba de restauración con inicio de sesión y creación de pedidos*
- **Autor:** Jorge Luis Gutierrez Rivera — UAJMS

---

## 1. Objetivo

Que los respaldos de **las dos bases** (la del negocio y la de Keycloak) se hagan solos todos los
días, se verifiquen, roten y tengan una copia fuera del servidor; y que la restauración quede
probada **de punta a punta**: el sistema entero levantado sobre un respaldo, con una persona que
entra con su cuenta y registra un pedido.

**Lo que hay hoy:** el README (paso 8) respalda las dos bases **a mano** (D-81) y el ensayo del
12-oct restauró las dos en contenedores aislados (mismas filas, mismas llaves de firma, la API
respondiendo), pero **no probó el inicio de sesión ni la creación de un pedido**.

## 2. Alcance

**Incluye:**

- `scripts/respaldar.sh` (en el servidor): `pg_dump -Fc` de las dos bases con fecha y hora, cada
  archivo verificado con `pg_restore --list`, rotación (los últimos 14 días y uno por semana del
  último mes) y una línea por corrida en un registro. Si algo falla, el registro lo dice y el
  script termina con error.
- La **tarea programada** que lo corre todos los días a las 04:00 de Bolivia (fuera del horario
  del local), con su instalación documentada.
- **Copia fuera del servidor** (D-87): un script para la laptop del autor que trae los respaldos
  nuevos por SSH, programado en el Programador de tareas de Windows.
- `scripts/ensayar-restauracion` : levanta **el sistema completo** (base, Keycloak, API y web) en
  una máquina que no es producción, a partir de los dos respaldos, con un nombre de proyecto
  propio para no tocar ninguna otra instalación.
- **El ensayo completo**, hecho y medido: inicio de sesión con una cuenta real del respaldo,
  registro de un pedido, Cocina que lo ve llegar, y el tiempo total. Después se borra todo (el
  respaldo tiene datos reales de clientes y no sale de la laptop del autor).
- README paso 8 reescrito (automático + restauración completa) y su resultado en la tabla de casos.

**No incluye:**

- Respaldos en la nube de un tercero (Drive, S3): pediría credenciales nuevas guardadas en el
  servidor; queda como mejora.
- Alta disponibilidad o un segundo servidor.

## 3. Decisiones de diseño

- **D-87 · La copia sale del servidor hacia la laptop del autor.** Es la única máquina que ya tiene
  acceso por SSH: no hace falta guardar credenciales nuevas en el servidor. El límite (la copia
  externa depende de que la laptop se encienda) se declara en el 2.9.4.
- **El ensayo no se hace en producción ni contra ella**: se usa la copia en la laptop, con el
  proyecto de Docker aparte y puertos propios.

## 4. Fases

| Fase | Qué | Criterio de cierre |
|---|---|---|
| A | Scripts (`respaldar.sh`, copia, ensayo) probados en local | Un respaldo y una restauración completa en local, con pedido creado |
| B | Servidor: el autor instala la tarea programada | Dos corridas automáticas en el registro, archivos verificados |
| C | Ensayo con el respaldo real de producción en la laptop | Inicio de sesión + pedido creado + tiempo medido; todo borrado al final |

## 5. Commits previstos

`19-P` (este plan) · `19-1` (scripts) · `19-2` (README y tabla de casos con el resultado del
ensayo) · `19-E` (cierre).

## 6. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
