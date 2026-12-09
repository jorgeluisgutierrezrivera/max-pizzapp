# Max Pizzapp

> Trabajo Final · Diplomado en Desarrollo Web y Aplicaciones Móviles · UAJMS 2026\
> Módulo 4 — Integración y Despliegue de Soluciones\
> Autor: Jorge Luis Gutierrez Rivera · Tutor: M.Sc. Ing. Isaac Lange Aguilar

[![Pruebas](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/pruebas.yml/badge.svg?branch=main)](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/pruebas.yml)
[![Instalacion](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/instalacion.yml/badge.svg?branch=main)](https://github.com/jorgeluisgutierrezrivera/max-pizzapp/actions/workflows/instalacion.yml)

## Descripción

Sistema web de **gestión de pedidos con sincronización en tiempo real** del estado de
preparación, para el personal de **recepción y cocina** de la pizzería **Max's Pizzas**, en
su local central de la zona Villa Fátima de Tarija. La recepción toma el pedido y lo envía
a cocina; cocina lo ve llegar en vivo y avanza su estado, y cuando lo marca "listo",
recepción recibe el aviso y lo entrega.

**Sistema desplegado:** https://maxpizzapp.tech

## Alcance

Un flujo acotado y **desplegable**, priorizando profundidad sobre cantidad de módulos:

- **Recepción** crea el pedido a partir de la carta y lo envía a cocina.
- **Cocina**, con la app de Android o en la web, ve los pedidos entrantes en vivo y cambia su
  estado.
- Cuando el pedido está **listo**, recepción recibe el aviso y lo entrega.
- Si el canal en vivo se cae, las dos pantallas lo dicen con una banda en menos de 10 s y
  ofrecen **Recargar**, que vuelve a leer el estado desde la API. Mientras tanto se sigue
  trabajando: las acciones van por la API, no por el canal.

## Roles

| Rol | Qué hace |
|---|---|
| **Recepción** | Crea pedidos y ventas directas de bebidas, ve estados en vivo, agrega productos a un pedido ya enviado, cancela mientras el pedido está pendiente, entrega, marca una bebida agotada o disponible |
| **Cocina** | Ve pedidos entrantes en vivo, avanza el estado, marca "listo", marca una pizza o un extra agotado o disponible |

A un pedido ya enviado se le agrega según su estado:

| Estado | Bebidas | Pizzas |
|---|:-:|:-:|
| Pendiente | sí | sí |
| En preparación | sí | sí |
| Listo | sí | no |
| Entregado o cancelado | no | no |

**Un producto agotado** (RF-13) se marca desde el botón *Carta* de la barra: un interruptor
por producto. **Cada rol marca lo que maneja:** cocina, las pizzas y los extras (también en
el APK); recepción, las bebidas, que tiene en el mostrador. El panel muestra solo eso, y el
servidor rechaza lo del otro rol (403). En menos de 2 segundos el producto deja de ofrecerse
en la venta de recepción, sin recargar, y si lo marcó cocina, recepción ve un aviso. Los
pedidos que ya lo llevaban no cambian, y el servidor rechaza vender un agotado (409). Se
repone con otro toque.

**Si se acaba la masa**, cocina toca *Agotar todas*, al lado de *Pizzas* en el mismo panel, y
las marca de una vez, con confirmación: una sola consulta y un solo aviso. La venta de
recepción muestra *"No quedan pizzas: las repone cocina"* y deja de ofrecer *Agregar pizza*;
las bebidas se siguen vendiendo. *Reponer todas* las vuelve a ofrecer. El sistema no cuenta
existencias: eso es control de inventario, fuera de alcance.

El sistema tiene **dos roles que operan**, Recepción y Cocina, y un perfil **de solo
consulta**, **Administración** (D-82, tarjeta 17): la dueña ve
cinco reportes con filtros, gráficos, totales y PDF, y el historial de pedidos; no registra, no
cambia estados, no agota productos y no recibe la operación en vivo (la API le responde 403).
Recepción también consulta el historial, desde *Pedidos*. Las cuentas, la carta y los precios no
se editan desde la app: los lleva el soporte técnico, en la consola de Keycloak y en el archivo
versionado de la carta. Editarlos desde la app queda como trabajo futuro.

### Credenciales de prueba

| Rol | Usuario | Contraseña |
|---|---|---|
| Recepción | `recepcion.demo` | Se entrega a la coordinación por canal privado |
| Cocina | `cocina.demo` | Se entrega a la coordinación por canal privado |
| Administración (solo consulta) | `administracion.demo` | La misma de las otras dos |

Las contraseñas **no están en este repositorio**: se asignan en cada entorno desde su `.env`
(`KEYCLOAK_DEMO_PASSWORD`), como explica `docker/keycloak/README.md`.

## Stack tecnológico

Versiones tomadas del entorno de desarrollo real. Las imágenes se fijan por versión
(nunca `latest`) para que el entorno sea reproducible en desarrollo y en el servidor.

| Componente | Versión | Función | Cómo se fija |
|---|---|---|---|
| Node.js | 24.15.0 (LTS) | Ejecuta la API REST (Express) y el canal en vivo (Socket.IO) | imagen `node:24-alpine` |
| npm | 11.12.1 | Instala las librerías de la API | incluido en la imagen de Node |
| Flutter | 3.44.8 (stable) | La app web de recepción y cocina, y el APK de cocina | SDK local; se declara en `frontend/pubspec.yaml` |
| Dart | 3.12.2 | El lenguaje de la app | incluido en el SDK de Flutter |
| PostgreSQL | 17.11 | La base de datos, única fuente de verdad | imagen `postgres:17-alpine` |
| Keycloak | 26.7.4 | Identidad y roles (OIDC, con PKCE) | imagen `quay.io/keycloak/keycloak:26.7` |
| Caddy | 2.11.4 | HTTPS y proxy inverso en producción | imagen `caddy:2-alpine` |
| Docker Engine | 29.7.2 (desarrollo) · 29.8.1 (servidor) | Los contenedores | instalación del sistema |
| Docker Compose | v5.3.1 (desarrollo) · v5.5.1 (servidor) | Levanta el sistema completo desde un archivo | instalación del sistema |
| Sistema del servidor | Ubuntu 24.04.5 LTS | El servidor de producción | imagen del proveedor |

Las versiones exactas de PostgreSQL, Keycloak y Caddy se leyeron de los contenedores en
ejecución en el servidor.

Librerías del backend, fijadas sin rangos en `backend/package.json` y con
`package-lock.json`, que es lo que `npm ci` instala en el servidor:

| Librería | Versión | Para qué |
|---|---|---|
| Express | 5.2.1 | Servidor HTTP y rutas |
| pg | 8.23.0 | Acceso a PostgreSQL con consultas parametrizadas |
| jsonwebtoken | 9.0.3 | Verificación de la firma y de los datos del token |
| jwks-rsa | 4.1.0 | Lectura y caché de las claves públicas de Keycloak |
| socket.io | 4.8.3 | El canal en vivo: avisos de pedido nuevo, de lo agregado, de cambio de estado y de un producto o una categoría agotados |
| helmet | 8.3.0 | Las cabeceras de seguridad de cada respuesta de la API |
| express-rate-limit | 8.7.0 | El límite de peticiones por IP, con 429 |
| socket.io-client | 4.8.3 | Solo desarrollo: las pruebas del canal y la medición del aviso |

Paquetes de la app Flutter, fijados sin rangos en `frontend/pubspec.yaml` y con
`pubspec.lock`:

| Paquete | Versión | Para qué |
|---|---|---|
| http | 1.6.0 | Peticiones a la API y canje del token |
| crypto | 3.0.7 | SHA-256 del desafío PKCE |
| web | 1.1.1 | Acceso al navegador: redirección, dirección actual y `sessionStorage` |
| socket_io_client | 3.1.6 | El canal en vivo en la app: pedidos nuevos, lo agregado, los cambios de estado y lo agotado |
| flutter_appauth | 12.1.0 | Solo en el APK de cocina: abre Keycloak en el navegador del teléfono y trae el código con PKCE |
| audioplayers | 6.8.1 | Solo en el APK de cocina: el timbre de dos notas por el canal de alarma del teléfono |
| wakelock_plus | 1.8.1 | Solo en el APK de cocina: la pantalla no se apaga mientras la cola está abierta |
| flutter_lints | 6.0.0 | Reglas de análisis estático (solo desarrollo) |
| flutter_launcher_icons | 0.14.4 | Arma el ícono del APK desde el logo (solo desarrollo) |


## Seguridad

| Qué | Cómo |
|---|---|
| Acceso | Keycloak, con *Authorization Code* y PKCE. La app nunca ve la contraseña. Contraseñas de 12 caracteres o más, guardadas con **Argon2id**; tras 5 intentos fallidos, la cuenta se bloquea un tiempo |
| Sesión | Token de 60 minutos, solo en memoria. Un 401 que no se resuelve renovando devuelve al acceso |
| Rol | La API comprueba el token y el rol en cada ruta, salvo `/salud`. Una cuenta nueva nace **sin ningún rol** y recibe 403 en todo |
| Datos de entrada | La app valida para avisar y la API vuelve a validar todo, con un solo formato de error. Ningún dato hace responder 500. Las consultas van siempre parametrizadas |
| Abuso | 600 peticiones por minuto por IP; pasado eso, 429 |
| Navegador | HTTPS con HSTS, cabeceras de seguridad (Helmet en la API, Caddy en la app) y una política de contenido (CSP) sin scripts de terceros |
| Secretos | Solo en el `.env`, fuera del repositorio. La llave del APK, fuera también |

La configuración de seguridad de Keycloak la aplica `scripts/endurecer-keycloak.sh`
(`docker/keycloak/README.md`). Para comprobar desde afuera lo que no necesita una cuenta:

```bash
curl -sI https://maxpizzapp.tech/ | grep -iE "content-security|strict-transport|x-frame"
```

```bash
curl -s https://maxpizzapp.tech/api/v1/pedidos
```

El segundo responde 401 `TOKEN_AUSENTE`. Los 403 por rol, con las dos cuentas de prueba, los
comprueba `pruebas/api/probar_pedidos.py`.


## Pruebas

**El plan de pruebas, los reportes y la tabla de casos** están en
[`docs/pruebas/`](docs/pruebas/README.md). Para correr la suite de la API en un clon limpio,
sin base de datos, sin Keycloak y sin `.env`:

```bash
cd backend && npm ci && npm test
```

Su reporte queda en `docs/pruebas/reportes/api.txt` (`npm run test:reporte` lo vuelve a
escribir). Las dos suites con sus reportes: `bash scripts/correr-pruebas.sh`. Las sondas
contra un entorno real, con su reporte cada una: `python pruebas/correr_sondas.py`.

**Integración continua:** en cada `push` a `main`, GitHub Actions clona el repositorio desde
cero y corre las tres suites ([`.github/workflows/pruebas.yml`](.github/workflows/pruebas.yml)):
la de la API con ese mismo comando, la de la app con `flutter analyze` y `flutter test`, y la
de integración contra un PostgreSQL 17 que levanta para la corrida. La insignia del principio
muestra el último resultado, y cada corrida guarda los reportes de la API (texto y JUnit) y de
la integración como artefactos. También se corre a mano, desde la pestaña *Actions*.

**La suite de integración** (`backend/test-integracion/`) prueba contra un **PostgreSQL de
verdad** lo que la suite de la API solo puede simular: treinta ventas a la vez que reciben los
números 1 a 30, la venta que falla a mitad y no deja nada, el día de Bolivia, el precio
histórico, dos personas que tocan el mismo pedido a la vez, las restricciones del esquema y
los números de los cinco reportes de Administración contra un juego de datos conocido. Monta la API real con un pool de 10 conexiones, como en producción. Cada caso trabaja en su
propia base desechable, con las migraciones de `docker/postgres/init/` aplicadas, y la borra
al terminar; solo acepta un PostgreSQL de la misma máquina. Necesita Docker:

```bash
docker run --rm -d --name maxpizzapp-integracion -e POSTGRES_PASSWORD=integracion -p 5433:5432 postgres:17-alpine
cd backend && npm run test:integracion
docker stop maxpizzapp-integracion
```

Su reporte queda en `docs/pruebas/reportes/integracion.txt` (`npm run test:integracion:reporte`
lo vuelve a escribir). Si el puerto 5433 está ocupado, se usa otro en el `docker run` y se le
indica a la suite con `INTEGRACION_PG_PORT`.

Las del backend y la app corren sin el entorno levantado; las de `pruebas/`, contra
Keycloak y la API reales. Antes de la primera vez: `cd backend && npm ci` y
`cd frontend && flutter pub get`.

```bash
cd backend && npm test            # 375 pruebas: acceso (con el rol de solo consulta, 403 en toda la operación), carta, precio, pedidos, lo agregado, la disponibilidad (cada rol lo suyo, 403 con lo ajeno), canal en vivo (con su latido y el corte al vencer el token), seguridad (cabeceras, límite de peticiones, caracteres de control, cuerpos rechazados), los reportes y el historial (acceso, filtros y forma) y el contrato OpenAPI, sin base ni Keycloak reales
cd backend && npm run test:integracion   # 20 pruebas contra PostgreSQL 17 real: el número del día con ventas simultáneas, la venta atómica, el día de Bolivia, el precio histórico, las carreras sobre un mismo pedido, las restricciones del esquema y los números exactos de los cinco reportes y del historial (necesita el docker run de arriba)
cd frontend && flutter test       # 408 pruebas de la app: la venta, los pedidos, la cocina, la señal de demora, los reportes de Administración y su PDF, el historial, el panel Carta y lo agotado, el acceso en la web y en el APK, la sesión, el canal en vivo (cortes, rechazos y el aviso de canal caído), el aviso de sonido apagado, el timbre y la pantalla encendida del APK, el contraste de colores, la venta en tres pasos, los cuatro estados de cada vista y los anchos de 1366 y 768 px sin desplazamiento horizontal
python pruebas/correr_sondas.py                  # las seis sondas siguientes, cada una con su reporte en docs/pruebas/reportes/
python pruebas/identidad/probar_acceso_pkce.py   # inicio de sesión real con PKCE
python pruebas/api/probar_salud_y_token.py       # la API con tokens reales del realm
python pruebas/api/probar_carta.py               # la carta con token real y la base real
python pruebas/api/probar_pedidos.py             # pedidos: precios, número del día, venta directa, agregar, tres carreras y limpieza, en la base real
python pruebas/api/probar_disponibilidad.py      # agotar y reponer: cada rol lo suyo, el 403 con lo ajeno, no se vende un agotado y los pedidos enviados no cambian (RF-13)
python pruebas/api/probar_errores.py             # la matriz de 401, 403, 400, 413 y 415, y la contraseña equivocada
python pruebas/tiempo-real/medir_aviso.py       # cuánto tarda el aviso en vivo, en 30 repeticiones: la venta y lo agregado en cocina, el cambio de estado y lo agotado en recepción (RNF-01)
python pruebas/carga/medir_carga.py             # la carga del listado con k6, en Docker: 50 pedidos activos y 5 usuarios, el percentil 95 (RNF-01)
python pruebas/tiempo-real/medir_caida.py       # cuánto tarda una pantalla en notar que la red se colgó (RNF-05: menos de 10 s)
```

`medir_caida.py` corta la red "en silencio" con un tapón TCP entre el cliente y la API
local, así que solo corre en local. Contra el despliegue público, `MODO=saludo` lee el
latido que anuncia el servidor (un ping cada 4 s y 3 s de espera) sin necesidad de
contraseña.

Las pruebas de `pruebas/` aceptan `KEYCLOAK_URL` y `API_URL` para ejecutarse contra el
despliegue público. La tabla de casos está en [`docs/pruebas/README.md`](docs/pruebas/README.md),
y de ella sale el apartado 2.8 del documento monográfico.

## Metodología

Desarrollo con **Kanban**: flujo continuo de trabajo (tablero, límite de trabajo en
curso y entregas incrementales). No se usan sprints.

## Estructura del repositorio

```
max-pizzapp/
├── backend/      API Node/Express + Socket.IO
├── frontend/     App Flutter: la web (lib/main.dart) y el APK de cocina (lib/main_cocina.dart, android/)
├── docker/       Compose, Postgres (init SQL), Keycloak (realm), Caddy
├── pruebas/      Pruebas de extremo a extremo contra Keycloak y la API reales
├── scripts/      Instalar en un paso, publicar la app, compilar el APK, endurecer Keycloak, respaldar y ensayar la restauración, preparar las fotos y dibujar las bebidas
├── .github/      La integración continua: las tres suites y la instalación desde cero en cada push (GitHub Actions)
├── instalar.cmd  La instalación local en un paso, en Windows (doble clic)
└── docs/         Documentación técnica: BRIEF de desarrollo, planes de trabajo, el
                  contrato de la API (docs/api/openapi.yaml) y los documentos
                  entregados, en .pdf y .docx: el perfil del proyecto
                  (Gutierrez_E1_Completo_v2), los avances del E2 y el E3
                  (Gutierrez_Jorge_E2, Gutierrez_Jorge_E3), el documento del E4
                  (Gutierrez_Jorge_E4) y el documento final (Gutierrez_Jorge_Final)
```

## Dirección pública

| Qué | Dirección |
|---|---|
| Aplicación | **https://maxpizzapp.tech** |
| Identidad (Keycloak) | https://auth.maxpizzapp.tech |
| Salud de la API | https://maxpizzapp.tech/api/v1/salud |
| APK de cocina (Android) | https://github.com/jorgeluisgutierrezrivera/max-pizzapp/releases/latest/download/max-pizzapp-cocina.apk |
| Monitoreo (página de estado pública) | https://stats.uptimerobot.com/AvecPe8ITs |

Para entrar, las cuentas de prueba del apartado *Credenciales de prueba*.

**El monitoreo** es UptimeRobot: consulta la salud de la API cada 5 minutos desde el
23-sep-2026, y su página de estado muestra la disponibilidad de los últimos días. Mide el
RNF-05 (al menos 99 % de respuestas 200).

### Contrato de la API

El contrato completo está en [`docs/api/openapi.yaml`](docs/api/openapi.yaml) (OpenAPI 3.0):
cada ruta con su rol, sus parámetros, sus cuerpos y todos sus errores, en el formato único
`{ "error": { "codigo", "mensaje" } }`. Se puede ver pegándolo en
[editor.swagger.io](https://editor.swagger.io). Una prueba del backend (`contrato.test.js`)
comprueba que el contrato y el servidor tengan exactamente las mismas rutas, y que la única
pública sea `/salud`.

## El APK de cocina

Cocina puede trabajar en la web o con la app instalada en un teléfono o una tableta Android.
Es el mismo código que la web, con dos diferencias: **suena desde que se abre**, sin esperar
un toque, y **no deja apagar la pantalla** mientras la cola está abierta. Recepción sigue en
la web. No está en Google Play: se descarga del repositorio.

### Instalarlo

1. En el teléfono de cocina, abrir el enlace del APK de la tabla de arriba. Descarga
   `max-pizzapp-cocina.apk`, siempre la última versión publicada.
2. Abrir el archivo descargado. La primera vez, Android pide permiso para instalar apps
   desde el navegador: se da una vez. Si Play Protect avisa que no conoce la app, es porque
   no viene de Google Play: se elige *Instalar de todas formas*.
3. Si se quiere comprobar que el archivo es el publicado, su SHA-256 está en la descripción
   del Release.
4. Abrir **Max Pizzapp Cocina** y entrar con la cuenta de cocina. La página de acceso es la de
   Keycloak, en el navegador del teléfono: la app nunca ve la contraseña.

Probado contra producción en un Honor 50 con Android 13; se instala desde Android 7.

### En la cocina

- **El aviso suena por el volumen de las alarmas**, no por el de la música, y suena aunque
  el teléfono esté en silencio. Se regula en los ajustes de sonido del teléfono.
- **El teléfono tiene que estar cargando**: con la cola abierta, la pantalla no se apaga.
- La sesión no se guarda al cerrar la app, igual que en la web: al volver a abrirla se
  entra de nuevo. Si la sesión de Keycloak sigue abierta en el navegador del teléfono, entra
  sin pedir la contraseña.
- Una cuenta de recepción no opera en el APK: ve un aviso de que la app es para cocina.

### Compilar y publicar una versión nueva

El APK se firma con una **llave propia que no está en el repositorio**: vive al lado de él,
en `../llaves-android/` (`key.properties`, con la contraseña, y el `.jks`). Un teléfono solo
instala una versión encima de otra si las dos tienen la misma llave, así que **hay que
respaldarla**: sin ella no se puede actualizar el APK publicado.

```bash
bash scripts/compilar-apk.sh
```

El script se niega a compilar sin la llave. Compila el APK universal contra
`https://maxpizzapp.tech`, verifica que esté firmado con la llave propia y no con la de
depuración, y lo deja en `frontend/build/max-pizzapp-cocina.apk` con su SHA-256. Un
`flutter build apk` hecho a mano sin la llave sale firmado con la llave de depuración: sirve
para probar, no para publicar.

Para una versión nueva, antes de compilar se sube el número que va después del `+` en la
línea `version:` de `frontend/pubspec.yaml`: Android no instala encima una versión con el
mismo número o uno menor. Después se crea un **Release** en GitHub con el APK adjunto,
llamado exactamente `max-pizzapp-cocina.apk`, y su SHA-256 en la descripción. El enlace de
la tabla apunta siempre al último Release.

El APK no lleva secretos: el cliente de Keycloak es público (con PKCE) y la dirección del
servidor no es secreta.

## La carta

La carta vive en `docker/postgres/init/05_carta.sql` y se cambia sin tocar el esquema:

- **Las 15 pizzas son las del local**, con sus ingredientes y fotos, tomadas de su catálogo.
  Sus **precios los confirmó la dueña** el 25-sep.
- **Las seis bebidas son las del local**, con sus precios reales, desde el 7-oct (D-72).
- **Los cuatro extras son los del local**: choclo Bs 5, jamón Bs 8, peperoni Bs 10 y queso
  Bs 8, un solo precio para cualquier pizza. Se cargaron como provisionales y **la dueña los
  confirmó sin cambios** el 2-dic (tarjeta 20). El catálogo del local no los muestra.

El local vende **solo pizzas enteras**, de un sabor o de dos mitades. Una pizza de dos
mitades cuesta (precio A + precio B) / 2, al centavo. Dos estaciones, Tres estaciones y
Criolla española ya combinan varios sabores y se venden **solo enteras**: no pueden ser
mitad de otra (columna `producto.solo_entera`).

Las imágenes viven en `frontend/web/carta/`, y la base guarda solo el nombre del archivo,
nunca la imagen ni una dirección:

- **Las pizzas usan las fotos del local.** `scripts/preparar-fotos.py` las prepara a partir
  de una carpeta de originales: asigna cada archivo a su pizza por el nombre y la deja en
  WebP de 640 × 640 (unos 80 KB cada una). Los originales no se versionan.

  ```bash
  python scripts/preparar-fotos.py "ruta/a/la/carpeta/de/fotos"
  ```

- **Las bebidas tienen un dibujo genérico por tipo** (agua, jugo y soda), hecho por
  `scripts/dibujar-carta.py` con formas simples, sin marcas ni imágenes de terceros. Las
  bebidas son genéricas: la marca de la soda y el sabor del jugo se preguntan al entregar y no
  se registran (D-72).

## Identidad visual

La app lleva la identidad de **Max's Pizzas**, con su autorización: el logo «MP» en la
barra, en la pantalla de acceso y como ícono de la app, y su paleta.

- **Tema claro fijo:** fondo crema `#FBF6EE` con tarjetas blancas, para que luzcan las fotos
  de las pizzas. La app no sigue el modo claro u oscuro del dispositivo.
- **Rojo ladrillo `#C0392B`** en la barra superior, los botones y los íconos, y un
  **amarillo suave `#FFE58A`** en los precios y en lo que está elegido. Son los colores de
  la marca bajados de tono.
- **El negro, el amarillo `#FAF126` y el rojo `#F90304` puros quedan solo en el logo.**

Las pruebas miden el contraste de cada combinación de colores con la fórmula de WCAG, así
que un cambio de color que deje un texto ilegible no pasa. El logo vive en
`frontend/assets/marca/`, y los íconos de `frontend/web/` se generaron a partir de él.

**La página de inicio de sesión**, que es de Keycloak, lleva la misma identidad: el logo, los
colores, la foto de la portada y *Max Pizzapp* con *Pizzapp* en rojo, en la web y en el APK. Es
un tema que hereda del oficial y solo cambia los estilos; no toca cómo funciona el acceso
(`docker/keycloak/tema/`, ver `docker/keycloak/README.md`).

El **software** se llama Max Pizzapp; el **local**, Max's Pizzas.

## Variables de entorno

Todas se documentan en `.env.example`: se copia como `.env` y se completan los valores. El
`.env` **nunca** se versiona, y el de producción no es una copia del de desarrollo: sus
contraseñas se generan en el servidor y no salen de ahí.

| Variable | Obligatoria | Descripción |
|---|---|---|
| `POSTGRES_DB` | Sí | Nombre de la base de datos |
| `POSTGRES_USER` | Sí | Usuario de la base |
| `POSTGRES_PASSWORD` | Sí | Contraseña de la base |
| `POSTGRES_PORT` | No | Puerto del host si se publica la base en desarrollo (5433). Por omisión no se publica |
| `NODE_ENV` | No | `development` o `production`. La imagen de la API ya trae `production` |
| `API_PORT` | Solo en desarrollo | Puerto del host para la API (3001) |
| `LIMITE_PETICIONES_POR_MINUTO` | No | Cuántas peticiones por minuto acepta la API de una misma IP; pasado eso, 429. Por omisión, 600 |
| `KEYCLOAK_PORT` | Solo en desarrollo | Puerto del host para Keycloak (8082) |
| `KEYCLOAK_REALM` | Sí | El realm del sistema: `maxpizzapp` |
| `KEYCLOAK_CLIENT_ID` | No | La audiencia que la API exige en los tokens. Por omisión, `backend-api` |
| `KEYCLOAK_ADMIN` | Sí | Usuario administrador de la consola de Keycloak |
| `KEYCLOAK_ADMIN_PASSWORD` | Sí | Su contraseña |
| `KEYCLOAK_DEMO_PASSWORD` | Sí | Contraseña de las cuentas de prueba; la usan también las pruebas de `pruebas/` |
| `KEYCLOAK_INTERNAL_URL` | No | Keycloak por la red interna de Docker. Por omisión, `http://keycloak:8080` |
| `DOMINIO` | Sí, en producción | Dominio raíz, sin protocolo ni barra final: de él salen la dirección de la app, la de Keycloak y el emisor de los tokens |
| `CADDY_EMAIL` | Sí, en producción | Correo al que Let's Encrypt avisa si un certificado está por vencer |
| `WEB_DIR` | No | Carpeta del servidor con la app publicada. Por omisión, `/opt/maxpizzapp-web` |

No van en el `.env` las variables que Compose le pasa a la API, como el emisor de los
tokens (`KEYCLOAK_ISSUER`), porque se derivan de las anteriores. Tampoco hay secretos para
firmar tokens ni orígenes CORS: los tokens los firma Keycloak, y la app y la API comparten
origen.

## Requisitos previos

**Para instalar y probar el sistema en una computadora**, en un paso: solo **Docker**.

- En Windows, **Docker Desktop**: Windows 10 22H2 (compilación 19045) o Windows 11, con 8 GB
  de RAM y la virtualización habilitada, según los requisitos de Docker.
- En Windows, **antes de instalar Docker Desktop**, una sola vez y en una terminal de
  administrador: `wsl --install --no-distribution`, y reiniciar. Docker Desktop 4.94 propone
  instalarse por usuario, sin permisos de administrador, y así no activa la *Plataforma de
  máquina virtual* de Windows que necesita WSL 2 (pasó en la prueba de instalación del
  8-oct).
- En Linux o macOS, Docker con el plugin de Compose.

**Para desarrollar:**

- Git.
- Docker con el plugin de Compose (en Windows, Docker Desktop).
- Flutter 3.44.8 (stable), para compilar y probar la app.
- Node.js 24 LTS, para las pruebas del backend y la medición del aviso en vivo.
- Python 3, solo con su biblioteca estándar, para las pruebas de `pruebas/`. Los
  `scripts/` que preparan las imágenes de la carta usan además Pillow.

## Puesta en marcha en local

Hay dos caminos: la **instalación de prueba**, en un paso, para quien quiere usar el sistema
en su computadora, y el **entorno de desarrollo**, para quien va a cambiar el código.

### Instalación de prueba, en un paso

1. Bajar el código: en GitHub, *Code → Download ZIP*, y descomprimirlo. También sirve
   `git clone`.
2. Abrir Docker Desktop y esperar a que diga *Engine running*.
3. **En Windows, doble clic en `instalar.cmd`.** En Linux o macOS, desde la carpeta:

   ```bash
   bash scripts/instalar.sh
   ```

El instalador hace todo lo demás:

- crea el `.env` a partir de `.env.example`, con contraseñas al azar generadas en esa
  computadora, y nunca pisa uno que ya existe;
- compila la app **dentro de Docker** (`frontend/Dockerfile`), así que no hace falta Flutter;
- levanta la base, Keycloak, la API y la app, con el perfil `completo` de
  `docker/docker-compose.yml`;
- configura Keycloak con el mismo script de seguridad que producción
  (`docker/keycloak/endurecer.sh`) y asigna la contraseña de las cuentas de prueba;
- espera a que la API y la app respondan.

Al terminar, muestra la dirección, **`http://localhost:8090`**, las dos cuentas
(`recepcion.demo` y `cocina.demo`) y su contraseña, y abre el navegador. Todo se publica
solo para esa computadora (`127.0.0.1`): la app, el acceso y la API.

- **La primera vez tarda**, porque baja y prepara todo. Las siguientes, segundos.
- **Repetirlo no borra nada:** sirve también para volver a levantar el sistema después de
  apagar la computadora.
- **Para empezar de cero**, borrando los pedidos de esa instalación: `instalar.cmd desde-cero`
  (o `bash scripts/instalar.sh desde-cero`). El instalador lo propone solo si encuentra datos
  de una instalación anterior sin su `.env`.
- **Para detenerlo:** en Docker Desktop, *Containers → maxpizzapp → Stop*.

La integración continua hace esta misma instalación desde cero en cada `push`
(`.github/workflows/instalacion.yml`) y prueba el acceso con las dos cuentas y los 401, 403 y
400 a través de la app.

### Entorno de desarrollo

Todo se ejecuta desde la raíz del repositorio.

1. Clonar el repositorio y crear el `.env` a partir de `.env.example`, completando las
   contraseñas:

   ```bash
   git clone https://github.com/jorgeluisgutierrezrivera/max-pizzapp.git
   cd max-pizzapp
   cp .env.example .env
   ```

2. Levantar la base de datos, Keycloak y la API:

   ```bash
   docker compose --env-file .env -f docker/docker-compose.yml up -d
   docker compose --env-file .env -f docker/docker-compose.yml ps
   ```

   Keycloak tarda uno o dos minutos en quedar `healthy`. Su consola queda en
   `http://localhost:8082`.
3. Aplicar la configuración de seguridad de Keycloak (`bash scripts/endurecer-keycloak.sh`) y
   asignar las contraseñas de las cuentas de demostración, como explica
   `docker/keycloak/README.md`.
4. Comprobar el inicio de sesión de punta a punta:

   ```bash
   python pruebas/identidad/probar_acceso_pkce.py
   ```

En desarrollo los puertos del host son 5433 (base), 3001 (API) y 8082 (identidad), para
no chocar con otros servicios de la máquina. Se publican solo en `127.0.0.1`: los usa la
propia PC, no otros equipos de la red.

### La app Flutter en desarrollo

Con el entorno anterior levantado:

```bash
cd frontend
flutter run -d chrome --dart-define=KEYCLOAK_URL=http://localhost:8082
```

La app queda en `http://localhost:8090`. Su servidor de desarrollo reenvía `/api/` al
backend local (`frontend/web_dev_config.yaml`), así que para el navegador la app y la API
comparten origen, igual que en producción. El puerto 8090 es fijo: Keycloak lo tiene
declarado como origen permitido del cliente `frontend-web`.

### El APK de cocina en desarrollo

Es el mismo código, con su propia entrada (`lib/main_cocina.dart`): abre solo la pantalla
de cocina. Como en el teléfono no hay página de la que deducir la dirección del servidor,
llega al compilar con `ORIGEN`. Para probarlo en el emulador de Android contra el entorno
local, primero se le abren los puertos de la API y de Keycloak, así el emulador los ve en su
propio `localhost` y el emisor del token coincide con el que espera la API:

```bash
adb reverse tcp:3001 tcp:3001 && adb reverse tcp:8082 tcp:8082
cd frontend
flutter run -t lib/main_cocina.dart --dart-define=ORIGEN=http://localhost:3001 --dart-define=KEYCLOAK_URL=http://localhost:8082
```

El acceso se abre en el navegador del teléfono, no dentro de la app, y vuelve por
`tech.maxpizzapp.cocina:/callback`, que el cliente `frontend-web` del realm tiene declarada.
Solo la compilación de desarrollo acepta `http`.

A diferencia de la web, el APK **suena desde que se abre**, sin esperar un toque, y por el
canal de **alarma** del teléfono: se regula con el volumen de las alarmas, no con el de la
música. Mientras la cola está abierta, la pantalla no se apaga. Las dos notas se arman en el
código (`lib/pantallas/sonido_del_timbre.dart`), las mismas de la web; no hay archivos de
sonido.

El ícono sale del logo (`assets/marca/logo-mp.png`) y solo toca `android/`. Si cambia el
logo, se rehace con:

```bash
cd frontend && dart run flutter_launcher_icons
```

## Despliegue en el servidor

El despliegue es **un `docker compose` versionado**: con este repositorio, un archivo de
entorno y un servidor con Docker, se levanta igual en cualquier proveedor. El detalle
completo está en el apartado 2.9 del documento y en el Anexo B, *Manual de instalación y
despliegue*.

```
Internet ──HTTPS 443──▶ Caddy ─┬─ /              ▶ archivos estáticos
                               ├─ /api/*         ▶ API (backend:3000)
                               ├─ /socket.io/*   ▶ tiempo real (backend:3000)
                               └─ auth.<dominio> ▶ Keycloak (keycloak:8080) ──SQL──▶ PostgreSQL
```

Solo Caddy publica puertos (80 y 443). La base de datos y Keycloak se alcanzan únicamente
por la red interna de Docker.

### 1. Requisitos del servidor

- Linux con Docker y el plugin de Compose. El servidor actual usa Ubuntu 24.04 LTS, con
  Docker instalado mediante el script oficial: `curl -fsSL https://get.docker.com | sh`.
- **Puertos 80 y 443 libres.** Si otro servidor web los ocupa, Caddy no arranca. Se
  comprueba con `ss -tlnp | grep -E ':80 |:443 '`.
- **Cortafuegos del proveedor** abierto solo en TCP 22, TCP 80, TCP 443 y UDP 443. No se usa
  `ufw`, porque los puertos que publica Docker se saltan sus reglas.
- Al menos 2 GB de RAM. Keycloak es la pieza que más memoria usa.

### 2. DNS

Dos registros apuntando a la IP del servidor, **antes** del primer arranque. Si el dominio
no resuelve, Let's Encrypt rechaza la validación y se consumen intentos.

| Tipo | Nombre | Valor |
|---|---|---|
| A (y AAAA si hay IPv6) | `@` | IP del servidor |
| A (y AAAA si hay IPv6) | `auth` | IP del servidor |

No debe existir un registro CAA que excluya a Let's Encrypt.

### 3. Código y entorno

```bash
git clone https://github.com/jorgeluisgutierrezrivera/max-pizzapp.git /opt/maxpizzapp
cd /opt/maxpizzapp
```

El `.env` de producción se crea **en el servidor** y con permisos `600`. Las contraseñas se
generan ahí mismo:

```bash
umask 077
cat > .env <<EOF
POSTGRES_DB=maxpizzapp
POSTGRES_USER=maxpizzapp
POSTGRES_PASSWORD=$(openssl rand -hex 24)
NODE_ENV=production
KEYCLOAK_REALM=maxpizzapp
KEYCLOAK_CLIENT_ID=backend-api
KEYCLOAK_ADMIN=maxpizzapp-admin
KEYCLOAK_ADMIN_PASSWORD=$(openssl rand -hex 24)
KEYCLOAK_DEMO_PASSWORD=$(openssl rand -base64 18 | tr -dc 'A-Za-z0-9' | cut -c1-14)
KEYCLOAK_INTERNAL_URL=http://keycloak:8080
DOMINIO=maxpizzapp.tech
CADDY_EMAIL=correo-de-contacto@ejemplo.com
EOF
```

`DOMINIO` va sin protocolo ni barra final. De esa variable salen la dirección de la
aplicación, la de Keycloak y el emisor de los tokens. **Si cambia el dominio**, también hay
que cambiarlo en las URI de redirección de `docker/keycloak/realm-maxpizzapp.json`.

### 4. Validar y levantar

```bash
docker compose --env-file .env -f docker/docker-compose.prod.yml config --quiet
docker run --rm --env-file .env -v "$PWD/docker/caddy/Caddyfile:/etc/caddy/Caddyfile:ro" \
  caddy:2-alpine caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
docker compose --env-file .env -f docker/docker-compose.prod.yml up -d
docker compose --env-file .env -f docker/docker-compose.prod.yml ps
```

Los tres servicios tienen que quedar `Up`, y la base y Keycloak además `healthy`. Caddy
obtiene los certificados solo durante el primer arranque. Los certificados quedan en el
volumen `caddy_datos`, que **no se debe borrar**: Let's Encrypt limita cuántas veces se
puede pedir el mismo certificado por semana.

Después, la configuración de seguridad de Keycloak y las contraseñas de las cuentas de
demostración, como explica `docker/keycloak/README.md`:

```bash
bash scripts/endurecer-keycloak.sh
```

El script deja las direcciones de retorno exactas, la política de contraseñas con Argon2, los
eventos de acceso y el rol por defecto vacío, y protege la consola contra la fuerza bruta. Al
terminar, se reemplaza la cuenta temporal de administración por una permanente (mismo README).

### 5. Verificar desde fuera del servidor

Una prueba hecha dentro del servidor no demuestra que el sistema sea público. Desde otra
red:

```bash
curl -I https://maxpizzapp.tech/        # 200, certificado válido
curl -I http://maxpizzapp.tech/         # 308 hacia https://
curl -s https://auth.maxpizzapp.tech/realms/maxpizzapp/.well-known/openid-configuration
```

El campo `issuer` tiene que ser `https://auth.maxpizzapp.tech/realms/maxpizzapp`. Si
aparece una dirección interna, la API rechazará todos los tokens.

Ya en el servidor, se comprueba que solo haya puertos públicos 22, 80 y 443:

```bash
ss -tlnp | grep -E ':(80|443|5432|8080|9000|2019) '
```

Si aparece 5432 u 8080, algún servicio publicó un puerto que no debía.

El inicio de sesión de punta a punta se prueba ejecutando en el servidor
`KEYCLOAK_URL=https://auth.maxpizzapp.tech python3 pruebas/identidad/probar_acceso_pkce.py`.

### 6. Publicar la app

La app Flutter **no se compila en el servidor**, que tiene 1 vCPU y la compilación pide más
que todo el sistema en marcha. Se compila en la máquina de desarrollo y se publica con un
comando, desde la raíz del repositorio (Git Bash en Windows):

```bash
bash scripts/publicar-web.sh root@IP-DEL-SERVIDOR
```

El script compila en modo *release*, copia el build a una carpeta nueva del servidor,
`/opt/maxpizzapp-web/versiones/<fecha-hora>`, y recién cuando la copia terminó mueve el
enlace `actual` hacia ella. Caddy sirve siempre lo que apunta `actual`, así que el cambio es
instantáneo y nadie ve una versión a medias. Se conservan las tres últimas versiones.

Para **volver a la versión anterior**, en el servidor:

```bash
cd /opt/maxpizzapp-web && ls versiones
ln -sfn versiones/<version-anterior> actual.nuevo && mv -T actual.nuevo actual
```

El build **no se versiona**: se genera desde el código. Mientras no haya ninguna versión
publicada, Caddy sirve la página de cortesía del repositorio. Los archivos de la app se
envían con `Cache-Control: no-cache`, así que después de publicar el navegador revalida y
recibe la versión nueva sin que haga falta borrar la caché.

### 7. Actualizar

```bash
cd /opt/maxpizzapp
git pull
docker compose --env-file .env -f docker/docker-compose.prod.yml up -d --build
```

`--build` hace falta porque la imagen de la API se construye con el código del repositorio:
sin él, Compose reutiliza la imagen anterior y el código nuevo no llega al contenedor.

**Si el cambio trae una migración nueva** en `docker/postgres/init/`: los scripts de esa
carpeta solo corren al **crear** la base, así que en una base que ya existe hay que aplicar
cada archivo nuevo una vez, a mano, **en orden de número**. Antes, un respaldo de las dos
bases, como dice el paso 8. Y después, las migraciones:

```bash
for f in 02_porciones_y_carta 04_solo_enteras_y_extras 05_carta 06_pedido_cliente_y_cancelacion 07_numero_agregados_y_venta_directa 08_pizzas_solo_enteras 09_celular_con_5; do
  docker exec -i maxpizzapp-bd sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' \
    < docker/postgres/init/$f.sql || break
done
```

El orden importa: la `04` ajusta lo que agregó la `02`, la carta (`05`) usa lo que agrega
la `04`, la `06` suma lo que necesitan los pedidos, la `07` el número del día, lo que se
agrega a un pedido y la venta directa de bebidas, la `08` marca las pizzas que se venden
solo enteras, y la `09` admite los celulares que empiezan con 5 (D-56). Y van **antes** del
`up -d --build`:
la API nueva ya consulta las columnas que ellas agregan. No hay `03`: era una carta
ficticia que la real reemplazó. Volver a cargar la carta actualiza los productos por su
nombre sin duplicarlos, y no vuelve disponible uno que la base tenga marcado como agotado.
Antes de cargarla, la `05` les pone su nombre real a las tres bebidas ficticias que ya
aparecen en pedidos (D-73); en una base nueva o ya renombrada no hace nada.

La `06` exige que todo pedido tenga cliente. Si encontrara uno sin cliente, se detiene
**sin cambiar nada**: corre en una sola transacción. La `07` numera los pedidos que ya
existían, día por día y en orden de llegada, y a partir de ahí solo la venta directa puede
quedar sin cliente.

Las migraciones están escritas para que aplicarlas dos veces no cambie nada ni falle. No se
edita nunca una migración que ya se aplicó: el cambio siguiente va en un archivo nuevo. La
carta (`05`) no es una migración del esquema sino los datos de la carta: está hecha para
cambiarse y volver a cargarse, como cuando llegaron los precios y las bebidas reales.

Compose solo recrea los servicios cuya configuración cambió. Hay una excepción:
`--import-realm` **no sobrescribe** un realm que ya existe, así que un cambio en el archivo
del realm también hay que aplicarlo desde la consola de Keycloak.

Los contenedores se reinician con `restart: unless-stopped`: tras un reinicio completo del
servidor, el sistema vuelve solo.

### 8. Respaldar y restaurar

En el mismo PostgreSQL hay **dos bases**, y se respaldan las dos:

- `maxpizzapp`: la carta, los clientes, los pedidos, sus líneas y el historial de estados;
- `keycloak`: los usuarios, los roles, las contraseñas cifradas y las llaves que firman los
  tokens. Sin esta, una restauración devuelve los pedidos, pero nadie puede entrar.

**El respaldo diario es automático** ([`scripts/respaldar.sh`](scripts/respaldar.sh), tarjeta 19).
Cada madrugada, a las 04:00 de Bolivia, el servidor:

1. saca las dos bases con `pg_dump -Fc` (solo lee: el sistema sigue atendiendo);
2. **verifica cada archivo leyéndolo entero** con `pg_restore`, sin restaurarlo en ningún lado.
   No alcanza con `pg_restore --list`: ese solo lee el índice del principio y da por bueno un
   respaldo cortado a la mitad (se probó: el cortado pasa con `--list` y falla al leerlo
   entero);
3. recién verificados, los deja en `/opt/respaldos/` como `maxpizzapp-AAAA-MM-DD-HHMM.dump` y
   `keycloak-AAAA-MM-DD-HHMM.dump` (hora UTC). Solo los puede leer `root`;
4. rota: conserva todos los de los últimos 14 días y, hasta los 35, los del domingo. Si el
   respaldo del día falló, no borra nada;
5. deja una línea por corrida en `/opt/respaldos/respaldos.log`: `OK` con los tamaños, o
   `ERROR en:` y el paso que falló.

Se instala **una vez**, en el servidor:

```bash
cd /opt/maxpizzapp
bash scripts/respaldar.sh
install -m 644 scripts/maxpizzapp-respaldos.cron /etc/cron.d/maxpizzapp-respaldos
timedatectl | grep 'Time zone'
```

La corrida a mano crea la carpeta y comprueba que todo anda; la tarea de
[`scripts/maxpizzapp-respaldos.cron`](scripts/maxpizzapp-respaldos.cron) la repite a las 08:00
del servidor, que tiene que estar en UTC (eso dice `timedatectl`). Al día siguiente,
`tail -3 /opt/respaldos/respaldos.log` tiene que mostrar la línea `OK` de las 08:00. Antes de
una migración (paso 7) se corre `bash scripts/respaldar.sh` a mano, igual que la primera vez.

**Una copia fuera del servidor**: un respaldo que vive solo ahí se pierde con él. Desde la
computadora del responsable, en Git Bash, con el mismo acceso por llave SSH de siempre (D-87):

```bash
bash scripts/traer-respaldos.sh root@IP-DEL-SERVIDOR
```

Trae el último par a `~/respaldos-maxpizzapp` (o a la carpeta que se le pase como segundo
argumento, siempre fuera del repositorio) y compara la huella SHA-256 de cada archivo con la del
servidor. Hay que correrlo al menos una vez por semana: la copia de afuera depende de que esa
computadora se use. El de Keycloak contiene las llaves del sistema y las contraseñas cifradas:
no se comparte ni se sube a ningún lado.

**Restaurar: el ensayo completo.** Un respaldo sirve si de él vuelve a salir un sistema que
atiende. [`scripts/ensayar-restauracion.sh`](scripts/ensayar-restauracion.sh) lo comprueba **en
una máquina que no es producción** (nunca en el servidor), con Docker, Python 3 y los puertos
8183 y 3013 libres:

```bash
bash scripts/ensayar-restauracion.sh ~/respaldos-maxpizzapp/maxpizzapp-AAAA-MM-DD-HHMM.dump ~/respaldos-maxpizzapp/keycloak-AAAA-MM-DD-HHMM.dump
```

Pide la contraseña de las cuentas con que se va a entrar, sin mostrarla, y mide el tiempo:

1. levanta un PostgreSQL 17 vacío en un proyecto de Docker aparte
   ([`docker/docker-compose.ensayo.yml`](docker/docker-compose.ensayo.yml)), que no choca con
   ninguna instalación local;
2. restaura las dos bases con `pg_restore --no-owner --no-privileges --exit-on-error` y cuenta
   sus filas, para compararlas con las de producción;
3. levanta Keycloak y la API **sobre lo restaurado**: el realm, las cuentas y las llaves salen
   del respaldo, no del repositorio;
4. [`pruebas/restauracion/probar_restauracion.py`](pruebas/restauracion/probar_restauracion.py):
   Recepción **inicia sesión** con una cuenta del respaldo (pantalla de Keycloak, código y PKCE,
   como el navegador) y **registra un pedido**; Cocina inicia sesión, lo ve en su cola y lo
   empieza;
5. borra todo lo del ensayo, salga bien o mal (con `CONSERVAR=1`, lo deja en pie para mirarlo).

**Ensayos completos:**

| Fecha | Respaldo | Filas restauradas | Inicio de sesión y pedido | Tiempo |
|---|---|---|---|---|
| 07-12-2026, local | El de la instalación local, sacado con `respaldar.sh` (76 KB y 252 KB) | Las de la base local; Keycloak con 3 cuentas en `maxpizzapp` | `recepcion.demo` y `cocina.demo` entraron; pedido n.º 1 del día, 201; Cocina lo vio y lo empezó: 6 de 6 | 98 s de la base vacía al pedido en Cocina |
| 07-12-2026, producción | El de producción de las 20:47 UTC (16:47 en Bolivia), traído con `traer-respaldos.sh` con huellas iguales (76 KB y 252 KB) | 25 productos, 33 clientes, 628 pedidos, 1054 líneas y 1803 cambios de estado (pedidos y cambios, los mismos que producción en ese momento); Keycloak con 5 cuentas en `maxpizzapp` | `recepcion.demo` entró y registró el pedido n.º 1 del día (Carnívora, Bs 60), 201; `cocina.demo` lo vio y lo empezó: 6 de 6 | 90 s de la base vacía al pedido en Cocina |

**El primer ensayo, el 12 de octubre de 2026** (a mano, solo las bases y la API, sin inicio de
sesión ni pedido), con los respaldos de las 10:49 de ese día (72 KB y 259 KB):

| Comprobación | Resultado |
|---|---|
| `pg_restore` de las dos bases | Código 0: 1,6 s la del negocio y 4,4 s la de Keycloak |
| Filas, contra producción | Iguales: 25 productos, 29 clientes, 622 pedidos, 1028 líneas, 1781 cambios de estado y 4 usuarios |
| Integridad | 6 claves foráneas, 21 reglas `CHECK` y 5 claves primarias; ninguna línea ni cambio de estado sin su pedido; la secuencia de pedidos en 622, igual que el último pedido |
| Keycloak 26.7 sobre la base restaurada | El realm `maxpizzapp` respondió a los 41 s, con `recepcion.demo` (recepcion), `cocina.demo` (cocina) y la cuenta sin rol de las pruebas |
| Llaves de firma | Las mismas que publica producción: los tokens que firma producción valdrían en el sistema restaurado |
| La API contra la base restaurada | `GET /api/v1/salud` → `{"estado":"ok","baseDeDatos":"ok"}`; sin token, 401 |
| Limpieza | Ningún contenedor del ensayo quedó en pie |

Todo el ensayo, de la base vacía a la API respondiendo, tomó 71 segundos.

**Lo que no se ensayó:** restaurar sobre un servidor de producción nuevo, con su DNS y sus
certificados. El camino sería instalar el sistema con los pasos 1 a 4, detener `backend` y
`keycloak`, restaurar las dos bases con los mismos `pg_restore` como `$POSTGRES_USER`
(después de vaciarlas) y volver a levantar todo; el ensayo completo prueba que los dos archivos
alcanzan para eso.

## Licencia

Uso académico. Todos los derechos reservados por el autor. El nombre, el logo y las fotos
de Max's Pizzas se usan con autorización del local y no forman parte de esta licencia.
La letra de los PDF de los reportes, Roboto, va dentro de la app
([`frontend/assets/fuentes/`](frontend/assets/fuentes/)) con su propia licencia, Apache 2.0,
cuyo texto está al lado.
