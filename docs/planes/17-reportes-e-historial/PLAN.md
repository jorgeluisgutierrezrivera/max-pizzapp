# Plan 17 — Reportes e historial, con el perfil Administración

> Plan de trabajo de la tarjeta. Se aprueba **antes** de escribir código; al cerrarla, este
> mismo archivo guarda la evidencia de las pruebas y los commits que la cerraron.

- **Tarjeta:** 17 — Reportes e historial, con el perfil Administración
- **Incremento:** revisión del tribunal (diciembre)
- **Estado:** Aprobado — 2026-12-02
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
| A | API: rol y separación de roles; rutas `/api/v1/reportes/*` e `/api/v1/historial`; OpenAPI | `npm test` y `npm run test:integracion` en verde, con los casos nuevos |
| B | App: pantalla de Administración (filtros, totales, barras, tablas) e historial (Administración y Recepción) | `flutter analyze` sin problemas y `flutter test` en verde; revisión del autor en local |
| C | PDF de los cinco reportes | El autor descarga y abre los cinco PDF en local |
| D | Producción, fuera del horario del local: API, rol en Keycloak (script), web; cuenta de la dueña y `administracion.demo` para el tribunal | Reportes con datos reales en producción; un 403 de Administración contra una ruta operativa |

**Corte:** si al terminar el viernes 4-dic la fase D no está hecha, la tarjeta 18 (comprobante) se
justifica en el documento en lugar de construirse.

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
