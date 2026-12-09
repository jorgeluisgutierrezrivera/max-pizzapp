# Plan 19 — Respaldos automáticos y restauración completa

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 19 — Respaldos automáticos y restauración completa
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Hecho — 2026-12-09. Fases A y C el 7-dic; B instalada en el servidor el 7 y
  cerrada con sus dos corridas automáticas (8 y 9-dic). Versión liviana (D-91)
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

| Fase | Qué | Criterio de cierre | Estado |
|---|---|---|---|
| A | Scripts (`respaldar.sh`, copia, ensayo) probados en local | Un respaldo y una restauración completa en local, con pedido creado | ✅ 7-dic |
| B | Servidor: el autor instala la tarea programada | Dos corridas automáticas en el registro, archivos verificados | ✅ 9-dic |
| C | Ensayo con el respaldo real de producción en la laptop | Inicio de sesión + pedido creado + tiempo medido; todo borrado al final | ✅ 7-dic |

## 5. Commits previstos

`19-P` (este plan) · `19-1` (scripts, el Compose del ensayo, la prueba de restauración, el README
paso 8 y los casos CP-51 a CP-55 con la fase A) · `19-2` (README y tabla de casos con las fases B
y C) · `19-E` (cierre).

## 6. Revisiones

| Fecha | Qué | Resultado |
|---|---|---|
| 2026-12-02 | Plan propuesto | — |
| 2026-12-02 | Revisión del autor, junto con los planes 15 a 20 | Aprobado |
| 2026-12-07 | D-91: la 19 va en **versión liviana**, primero el documento | La copia fuera del servidor es `traer-respaldos.sh`, que se corre a mano al menos una vez por semana, **sin** programarla en el Programador de tareas de Windows; el límite se declara |
| 2026-12-07 | La verificación, al construirla | El plan decía `pg_restore --list`; se cambió a **leer el archivo entero** (`pg_restore -f /dev/null`), porque `--list` solo lee el índice y dio por bueno un respaldo cortado a la mitad (CP-51) |
| 2026-12-07 | El ensayo, al construirlo | Levanta base, Keycloak y API, **sin la web**: la web no sale de los respaldos (la publica `publicar-web.sh` desde el repositorio) y el inicio de sesión pasa por la página de Keycloak, la misma que ve el navegador. Compose propio (`docker-compose.ensayo.yml`) sin `container_name`, para no chocar con una instalación local |
| 2026-12-09 | Cierre | Las dos corridas automáticas, en el registro del servidor (CP-54). Tarjeta cerrada |

## 7. Evidencia

### Fase A — en local, 7-dic

- **`respaldar.sh`** contra la base de la instalación local (`MSYS_NO_PATHCONV=1` en Git Bash; en
  el servidor no hace falta): dos archivos verificados, 76 KB y 252 KB, y la línea
  `OK … borrados=4 conservados=7` en el registro. La rotación, con archivos falsos de 5, ~20 y ~40
  días: borró el miércoles de hace 20 días y el domingo de hace 40 (dos pares); conservó el de
  hace 5, el domingo de hace 20 y un archivo con otro nombre. Con un contenedor que no existe:
  `ERROR en: pg_dump de maxpizzapp`, código 1 y ningún `.parcial`. Un respaldo cortado a los
  40 000 bytes: `pg_restore --list` respondió 0 y la lectura entera, 1 (*could not read from
  input file: end of file*).
- **`ensayar-restauracion.sh`** con esos dos respaldos: base vacía → dos bases restauradas
  (17 s) → Keycloak y API sanos (71 s) → `recepcion.demo` y `cocina.demo` entraron por la
  página de Keycloak con PKCE, pedido n.º 1 del día (201), Cocina lo vio en su cola y lo empezó
  (200): **6 de 6 en 98 s**. Después no quedó ningún contenedor, volumen ni red del ensayo, y la
  instalación local siguió en pie.
- **El camino de falla del ensayo:** con una contraseña equivocada, la prueba se detuvo en
  *el acceso no se completo: credenciales rechazadas*, el script terminó con código 1 y borró
  el ensayo igual (ningún contenedor quedó en pie).

### Fase B — el servidor, 7-dic

- 16:47: `git pull` (de `14f7968` a `19e73f6`); los seis respaldos hechos a mano antes de la
  tarjeta (25-sep a 12-oct) se apartaron en `/opt/respaldos/manuales/`, fuera del alcance de la
  rotación; primera corrida a mano: `OK maxpizzapp-2026-12-07-2047.dump=76K
  keycloak-2026-12-07-2047.dump=252K borrados=0 conservados=2`. Tarea instalada en
  `/etc/cron.d/maxpizzapp-respaldos`; zona horaria `Etc/UTC`; cron `active`. Producción en ese
  momento: 628 pedidos y 1803 cambios de estado.
- **Las dos corridas automáticas** (el autor, en el servidor, mié 9-dic): `respaldos.log` tiene
  `OK maxpizzapp-2026-12-08-0800.dump=76K keycloak-2026-12-08-0800.dump=252K borrados=0
  conservados=4` y `OK maxpizzapp-2026-12-09-0800.dump=76K keycloak-2026-12-09-0800.dump=252K
  borrados=0 conservados=6`, a las 08:00:04 UTC (04:00 de Bolivia). En `/opt/respaldos`, los
  seis `.dump` (las corridas del 7, el 8 y el 9), con permisos `-rw-------` de root. Nada se
  borró: la rotación empieza a actuar a los 14 días. Los cuatro contenedores, sanos.

### Fase C — el ensayo con el respaldo de producción, 7-dic

- 16:49: `traer-respaldos.sh` trajo el par `2026-12-07-2047` a la laptop del autor
  (`~/respaldos-maxpizzapp`, fuera del repositorio); la huella SHA-256 de cada archivo, igual a
  la del servidor.
- `ensayar-restauracion.sh` con ese par: filas restauradas 25 productos, 33 clientes,
  **628 pedidos**, 1054 líneas y **1803 cambios de estado** (pedidos y cambios, los mismos que
  tenía producción en ese momento); Keycloak con el realm `maxpizzapp` y sus 5 cuentas. Keycloak y
  la API sanos a los 65 s. `recepcion.demo` entró por la página de Keycloak con PKCE (9,0 s), vio
  15 pizzas y registró el pedido n.º 1 del día (Carnívora, Bs 60; 201); `cocina.demo` lo vio en su
  cola y lo empezó (200): **6 de 6 en 90 s** de la base vacía al pedido en Cocina. Al terminar no
  quedó ningún contenedor, volumen ni red del ensayo.

