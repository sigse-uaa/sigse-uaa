# SIGSE · Sistema de Inspección y Gestión de Señalización

Sistema multiplataforma para registrar, dar seguimiento y cerrar inspecciones de señalización,
rutas de circulación y elementos de seguridad en espacios universitarios.

Proyecto final de **Programación de Dispositivos Móviles** — Ingeniería en Sistemas
Computacionales, Centro de Ciencias Básicas, Universidad Autónoma de Aguascalientes.

> **Estado actual: versión 1.0.0 entregada y desplegada.** La app Flutter (Android, web y
> Linux) y la API Express con MySQL 8.4 cubren registro e inicio de sesión, roles, inspecciones con
> foto, ubicación e inclinación, listado con filtros y caché sin conexión, detalle con historial,
> panel del operador y perfil.

| Para probar | Enlace |
| --- | --- |
| Versión web | <https://sigse-uaa.duckdns.org> |
| APK Android y versión Linux | [Release v1.0.0](https://github.com/sigse-uaa/sigse-uaa/releases/tag/v1.0.0) (`SIGSE.apk` y `SIGSE-linux-x64.tar.gz`) |
| Estado de la API | <https://sigse-uaa.duckdns.org/api/health> |

Las tres versiones usan la API de producción. Cualquier persona puede crear una cuenta de usuario
general desde la app; las cuentas de operador se crean en el servidor
([§4.6](#46-despliegue-en-producción), paso 5). Para Linux, descomprime el `.tar.gz` y ejecuta
`SIGSE-linux/sigse`.

| Campo | Valor |
| --- | --- |
| Sistema elegido | N.º 9 — Inspección de señalización |
| Docente | Ing. Irving Cardona Camacho |
| Periodo | Agosto–Diciembre 2026 |
| Equipo | Edson Leonardo Sánchez Montalvo · Diana Ruth Gutiérrez Márquez · Alonso Herrera Benavides |

> **Regla de negocio principal:** una inspección **no puede finalizarse** si no se registran
> el **resultado de la revisión** y la **condición final de la señalización**.

---

## 1. Documentación

| Documento | Contenido |
| --- | --- |
| [`docs/PLAN_TRABAJO.md`](docs/PLAN_TRABAJO.md) | Alcance, calendario, reparto equitativo (35/33/34 de 102 puntos), backlog por sprint, DoD y riesgos |
| [`docs/GIT_WORKFLOW.md`](docs/GIT_WORKFLOW.md) | Ramas, commits, PRs, revisiones, protecciones y Projects |
| [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md) | Componentes, capas, offline, recursos móviles y despliegue |
| [`docs/MODELO_DATOS.md`](docs/MODELO_DATOS.md) | ER, diccionario de datos, estados, permisos e índices |
| [`docs/API.md`](docs/API.md) | Contrato REST: endpoints, payloads, errores y ejemplos |
| [`docs/PRUEBAS.md`](docs/PRUEBAS.md) | Pruebas obligatorias 9.1–9.5 y matriz de estados |
| [`docs/REPORTE_TECNICO.md`](docs/REPORTE_TECNICO.md) | Estructura del reporte, guion de demo y preguntas de defensa |
| [`docs/requisitos/`](docs/requisitos/) | PDF original y requisitos convertidos a Markdown |
| [`CONTRIBUIR.md`](CONTRIBUIR.md) | Reglas mínimas para contribuir |

Fuentes originales: [`docs/requisitos/Programacion_Movil_Proyecto_Final.pdf`](docs/requisitos/Programacion_Movil_Proyecto_Final.pdf)
y [`docs/requisitos/sistema-09-inspeccion-senalizacion.md`](docs/requisitos/sistema-09-inspeccion-senalizacion.md).

---

## 2. Reparto equitativo

| Integrante | Puntos | Rol principal | Módulos |
| --- | ---: | --- | --- |
| **Edson Leonardo Sánchez Montalvo** | 35 | Líder técnico / integración | repo, GitHub, CI, core Flutter, registro/login/JWT (API), auth UI, builds, despliegue, reporte |
| **Diana Ruth Gutiérrez Márquez** | 34 | Datos y backend de identidad | modelo de datos, seed, usuarios/categorías (API), listado/detalle Flutter, caché, perfil, prueba 9.4 |
| **Alonso Herrera Benavides** | 33 | Núcleo operativo y recursos móviles | esqueleto del backend, inspecciones/evidencias/historial/estados, formulario, panel operador, cámara/geo/sensor |

El detalle de tareas, dependencias y criterios de aceptación está en
[`docs/PLAN_TRABAJO.md`](docs/PLAN_TRABAJO.md#4-división-equitativa-del-trabajo).

---

## 3. Stack

| Componente | Tecnología |
| --- | --- |
| Cliente | Flutter + Dart, Material 3, Provider + ChangeNotifier |
| Backend | Node.js 22 + Express (CommonJS), JWT, bcryptjs, Zod, Multer |
| Base de datos | MySQL 8 (InnoDB, UTF-8, FKs y CHECK) |
| Persistencia local | `shared_preferences` (sesión, preferencias y caché JSON) |
| Recursos móviles | `image_picker`, `permission_handler`, `geolocator`, `sensors_plus` |

Cualquier cambio a estas decisiones se registra en `docs/PLAN_TRABAJO.md` y, si es estructural,
en `docs/ARQUITECTURA.md`.

---

## 4. Estructura del repositorio

```text
.
├── app/                      # app Flutter (Android, web y Linux)
│   ├── lib/core/             # infraestructura compartida
│   │   ├── config/           # AppConfig (API_BASE_URL, timeout)
│   │   ├── models/           # User
│   │   ├── navigation/       # AppRoutes
│   │   ├── network/          # ApiClient y ApiException
│   │   ├── storage/          # LocalStorage (shared_preferences)
│   │   ├── theme/            # tema Material 3
│   │   └── widgets/          # EmptyState, ErrorView, LoadingView
│   ├── lib/features/         # auth, home, inspections, profile y shell responsivo
│   ├── test/                 # pruebas unitarias y de widgets
│   ├── android/              # plataforma Android
│   ├── web/                  # plataforma web
│   └── linux/                # plataforma Linux
├── backend/                  # API Node.js + Express (auth, inspecciones, evidencias) y pruebas
├── database/                 # schema.sql y seed.sql
├── docs/                     # requisitos, plan, arquitectura, API, pruebas, reporte
├── .github/                  # plantillas de Issues/PR y CI de Flutter y Node.js
├── docker-compose.yml        # MySQL local reproducible
├── docker-compose.prod.yml   # producción: MySQL, API y Caddy
└── Caddyfile                 # HTTPS y rutas de la web y la API en producción
```

Plataformas generadas: **Android, web y Linux**. iOS no está incluido porque el PDF no lo exige;
si se necesita, se puede agregar después con macOS + Xcode o un servicio de CI con macOS.

### 4.1 Ejecutar la app

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

También se puede ejecutar con `flutter run -d linux` o en un dispositivo Android conectado.

La URL de la API se configura sin tocar el código:

```bash
# Web o escritorio
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/api

# Emulador Android: localhost del host es 10.0.2.2
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:3000/api

# Dispositivo físico: usa la IP LAN de tu computadora
flutter run -d <device-id> --dart-define=API_BASE_URL=http://192.168.1.50:3000/api
```

En debug/profile Android se permite HTTP local; en release usa HTTPS.

#### Crear y editar inspecciones (A2)

Con el backend y MySQL en ejecución, inicia sesión con una cuenta del seed y
abre **Inspecciones**. Selecciona **Nueva inspección**, captura los datos y guarda.
La app confirma el folio y el estado que devuelve el servidor. Usa el botón
**Editar** de una inspección que tu rol y el estado permitan modificar.

La prueba de integración de Flutter crea, edita y cancela una inspección en la
API indicada. Ejecútala desde `app` con una base de pruebas cargada con el seed.

```bash
flutter test --dart-define=A2_TEST_API_URL=http://localhost:3000/api test/features/inspections/inspection_form_integration_test.dart
```

#### Fotos, ubicación e inclinación (A3)

- En Android usa **Tomar foto** o **Elegir imagen**. En Chrome usa **Elegir
  imagen**. Mantén presionada la miniatura para ampliarla. El formulario acepta
  JPG, PNG, WebP y HEIC hasta 8 MiB, con una descripción opcional de hasta
  255 caracteres.
- Guarda la inspección para adjuntar la foto. Si la subida falla después de
  guardar, usa **Reintentar subida** para adjuntarla a la misma inspección.
- Pulsa **Usar mi ubicación** y comprueba las coordenadas y la precisión en
  metros. En web abre la app desde localhost o HTTPS. Para probar la
  recuperación, deniega el permiso, habilítalo en los ajustes y reintenta.
- En Android abre **Medir inclinación**, apoya el dorso del teléfono sobre la
  señal, con el borde superior hacia arriba y la pantalla hacia afuera, y
  mantenlo quieto. Una señal vertical marca 0°. Pulsa **Capturar** para guardar
  el valor en el formulario. Si el acelerómetro no está disponible, escribe
  el ángulo manualmente.

La prueba de integración anterior también verifica que MySQL conserve las
coordenadas y la inclinación, y que la foto asociada se descargue con token.

Dependencias de A3. `image_picker` abre la cámara o el selector de imágenes.
`permission_handler` gestiona el permiso de cámara y los ajustes de Android.
`geolocator` obtiene la posición y su precisión, y `sensors_plus` proporciona
el acelerómetro. `mime` identifica los formatos por contenido.
`imcodec_native` e `imcodec` generan la vista previa de HEIC con un
decodificador nativo en Android y WebAssembly en Chrome. Se sube el archivo
original. La primera compilación nativa del decodificador requiere CMake y
descarga y compila sus códecs.

##### Compilar A3 para Android desde Windows

Instala Android SDK Platform 37 desde el SDK Manager. El proyecto compila
contra esa versión porque la usa `permission_handler_android`. Ten disponibles
también el NDK de Android, CMake y Ninja.

Si CMake se detiene con `nmake.exe` no encontrado, verifica que PowerShell
encuentre Ninja y selecciona ese generador en la misma terminal desde la que
vas a ejecutar Flutter. Si `Get-Command ninja` falla, instala Ninja, agrégalo
al `PATH` y abre PowerShell de nuevo.

```powershell
Get-Command ninja -ErrorAction Stop
$env:CMAKE_GENERATOR = 'Ninja'
flutter devices
flutter run -d <ID_DEL_DISPOSITIVO> --dart-define=API_BASE_URL=http://<IP_LAN_DEL_BACKEND>:3000/api
```

Ejecuta Flutter desde `app` y sustituye los marcadores por el ID que devuelva
`flutter devices` y la IP de la computadora que ejecuta el backend. Si CMake
sigue usando NMake por una compilación previa, ejecuta `flutter clean` y
`flutter pub get` desde `app` antes de volver a iniciar la app.

### 4.2 Base compartida ya disponible

Edson mantiene `app/lib/core/`. Diana y Alonso pueden consumirla desde sus módulos:

- `ApiClient`: GET/POST/PATCH/DELETE, token Bearer, timeout, JSON y `multipart/form-data`.
  Para las fotos de evidencia, `downloadFile(filePath)` devuelve los bytes (con el token) y
  `origin` da el servidor sin `/api`.
- `ApiException`: mensajes amigables y lectura del formato de error del contrato.
- `LocalStorage`: lectura/escritura JSON con `shared_preferences`.
- `AppConfig`, `AppRoutes` y `User`: configuración, rutas y modelo base.
- `AppShell`: navegación responsiva con `NavigationBar` (< 720 px) o `NavigationRail`.
- `EmptyState`, `ErrorView` y `LoadingView`: estados reutilizables de UI.
- `provider` ya está en `pubspec.yaml` para los `ChangeNotifier` de cada módulo.

Ejemplo mínimo:

```dart
final api = ApiClient();
final response = await api.post('/auth/login', body: {'email': email, 'password': password});
api.setToken(response['token'] as String);
final user = User.fromJson(response['user'] as Map<String, dynamic>);
final storage = await LocalStorage.create();
await storage.writeJson(StorageKeys.user, user.toJson());

// Mostrar una foto de evidencia: filePath viene de la API ("/uploads/<uuid>.jpg").
final bytes = await api.downloadFile(evidence.filePath);
final image = Image.memory(bytes, fit: BoxFit.cover);
```

Los cambios en `core/` entran por PR. La convención de carpetas de cada módulo está en
[`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md#21-capas).

### 4.3 Levantar MySQL para desarrollo

Abre una terminal en la raíz del repositorio, donde están `docker-compose.yml` y `.env.example`.
En Windows, abre Docker Desktop y espera a que arranque. Comprueba que Compose esté disponible
con `docker compose version`.

**1. Prepara las variables locales.** Si todavía no tienes un archivo `.env`, crea una copia del
ejemplo:

```powershell
Copy-Item .env.example .env
```

En Bash, el equivalente es `cp .env.example .env`. Si ya tienes un `.env`, ábrelo y comprueba que
incluya las siguientes variables. Git ignora el archivo local.

| Variable | Para qué se usa |
| --- | --- |
| `DB_HOST` | Host de MySQL para la API. En local, `127.0.0.1`; dentro de la red de Compose, `db`. |
| `DB_PORT` | Puerto de MySQL. Compose lo publica solo en `127.0.0.1` (por defecto `3306`). |
| `DB_NAME` | Nombre de la base de datos. Usa `sigse` para seguir los ejemplos. |
| `DB_USER` | Usuario de MySQL con el que se conecta el backend. |
| `DB_PASSWORD` | Contraseña de ese usuario. |
| `DB_ROOT_PASSWORD` | Contraseña de la cuenta `root` de MySQL (solo la usa Compose). |
| `NODE_ENV` | `development` en local; `production` en el servidor. |
| `PORT` | Puerto HTTP de la API Express (por defecto `3000`). |
| `JWT_SECRET` | Secreto para firmar los tokens (mínimo 32 caracteres). |
| `JWT_EXPIRES_IN` | Vigencia del token (por defecto `8h`). |
| `CORS_ORIGIN` | Orígenes web permitidos, separados por comas. Opcional en desarrollo. |
| `UPLOAD_DIR` | Carpeta de evidencias. Opcional; por defecto `backend/uploads`. |
| `TEST_MYSQL_PORT`, `TEST_MYSQL_PASSWORD` | Opcionales: activan las pruebas de integración contra MySQL (ver §4.4). |

> **Si tu `.env` es anterior al 23 de noviembre** y usa `SQL_DB`, `SQL_USER`, etc., renombra
> esas claves **conservando sus valores** (no copies la plantilla encima: perderías tus
> contraseñas y tu `JWT_SECRET`, y MySQL rechazaría la conexión con `ER_ACCESS_DENIED_ERROR`):
>
> | Antes | Ahora |
> | --- | --- |
> | `SQL_DB=sigse` | `DB_NAME=sigse` |
> | `SQL_USER=...` | `DB_USER=...` |
> | `SQL_PASSWORD=...` | `DB_PASSWORD=...` |
> | `SQL_PASSWORD_ROOT=...` | `DB_ROOT_PASSWORD=...` |
> | `SQL_PORT=127.0.0.1:3306` | `DB_HOST=127.0.0.1` y `DB_PORT=3306` (solo el número) |
>
> Tus datos se conservan: el volumen de MySQL no cambió. El seed nuevo (acentos y coordenadas)
> solo se carga en una base vacía; si quieres verlo, reinicia la base como indica el paso 4,
> sabiendo que eso **borra** tus datos locales.

**2. Inicia el servicio.**

```bash
docker compose config --quiet
docker compose up -d db
docker compose logs -f db
```

En el primer arranque con un volumen vacío, MySQL crea la base indicada en `DB_NAME` y ejecuta
`database/schema.sql` antes de `database/seed.sql`. Compose monta ambos archivos en
`/docker-entrypoint-initdb.d` con los prefijos `01` y `02`, respectivamente. La inicialización
puede tardar unos segundos. Espera a que los logs indiquen que terminó y que MySQL está listo
para conexiones. Pulsa **Ctrl+C** para dejar de ver los logs. El servicio sigue en ejecución.

**3. Comprueba que cargaron las tablas y los datos.** Sustituye `TU_USUARIO_SQL` por el valor
de `DB_USER`. Cuando MySQL pida la contraseña, escribe la configurada en `DB_PASSWORD`.

```bash
docker compose exec db mysql --default-character-set=utf8mb4 -u TU_USUARIO_SQL -p sigse
```

Dentro de MySQL, ejecuta:

```sql
SHOW TABLES;
SELECT id, name FROM categories ORDER BY id;
SELECT role, COUNT(*) AS total FROM users GROUP BY role;
```

Deben aparecer cinco tablas, cinco categorías, dos operadores y un usuario general. Escribe
`exit` para volver a la terminal. Las cuentas para entrar a SIGSE están en
[Cuentas de prueba de SIGSE](#cuentas-de-prueba-de-sigse).

**4. Reinicia la base solo cuando quieras descartar sus datos.** Para detener el servicio y
conservar lo guardado, usa `docker compose stop db`. Si cambiaste el esquema o el seed y
quieres volver a cargarlos desde cero, ejecuta desde la raíz del repo:

```bash
docker compose down -v && docker compose up -d db
```

En Windows PowerShell 5.1, usa:

```powershell
docker compose down -v
if ($LASTEXITCODE -eq 0) { docker compose up -d db }
```

**`down -v` borra los volúmenes del proyecto y con ellos los datos locales de MySQL.**
Al arrancar otra vez, MySQL crea un volumen vacío y vuelve a cargar ambos SQL.

Si el arranque falla, revisa `docker compose logs --tail=100 db`. Si Docker indica que el
puerto 3306 está ocupado o que el nombre del contenedor ya existe, ejecuta `docker ps -a`
para identificar el otro contenedor antes de intervenir.

### 4.4 Ejecutar la API Express

Con Node.js 22 (22.9 o posterior), prepara el `.env` de la raíz y levanta MySQL como se indica
en la sección anterior. Luego, desde la raíz del repositorio, ejecuta:

```bash
cd backend
npm ci
npm run dev
```

Abre `http://localhost:3000/api/health` para comprobar Express. Después abre
`http://localhost:3000/api/health/db` para comprobar MySQL. La segunda ruta ejecuta
`SELECT 1` y devuelve `503` si MySQL no responde.

La API se conecta con `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` y `DB_PASSWORD` del `.env`.

**Pruebas (`npm test`).** La mayoría usa repositorios en memoria y no necesita MySQL. La suite
de inspecciones (`test/inspections.integration.test.js`) sí corre contra MySQL 8.4 y **se salta
(sin fallar)** si no defines `TEST_MYSQL_PORT`: en el resumen aparece como `skipped`. Para
correrla en local con la base de Compose:

```bash
TEST_MYSQL_PORT=3306 TEST_MYSQL_PASSWORD='RPassword' npm test
```

En PowerShell:

```powershell
$env:TEST_MYSQL_PORT='3306'; $env:TEST_MYSQL_PASSWORD='RPassword'; npm test
```

`3306` y `RPassword` son los valores de `.env.example`; cámbialos por los de `DB_PORT` y
`DB_ROOT_PASSWORD` de tu `.env`. Las comillas simples evitan que la terminal interprete
caracteres especiales de la contraseña.

La suite crea un esquema temporal con `root`, carga `schema.sql` y `seed.sql` y lo borra al
terminar. En GitHub Actions siempre se ejecuta.

**Verificación de arranque del cierre (2026-12-03):** en un checkout limpio se
copió `.env.example`, se inició MySQL 8.4 con un volumen aislado, y se comprobó
el seed (3 usuarios y 5 categorías). Se ejecutó `npm ci`, las 51 pruebas del
backend pasaron sin omisiones, y la API respondió correctamente en
`/api/health`, `/api/health/db` y al login demo. Se usó el puerto 3307 y un
nombre de contenedor temporal porque el 3306 ya estaba ocupado; no se modificó
la base existente. Esta comprobación no cubre el arranque de Flutter ni sustituye
la prueba A5 con Android y servicios públicos.

Para iniciar sesión, la API firma tokens JWT con `JWT_SECRET` (mínimo 32 caracteres) y
`JWT_EXPIRES_IN` (por defecto `8h`). **Si falta `JWT_SECRET`, o si `JWT_EXPIRES_IN` no es
válido, el servidor no arranca.** Si ya tienes un `.env`, copia desde `.env.example` las líneas
`NODE_ENV=development`, `JWT_SECRET` y `JWT_EXPIRES_IN`. El secreto de ejemplo solo funciona con
`NODE_ENV=development` o `test`; en cualquier servidor genera uno propio.
Con el seed cargado puedes probar el login con las cuentas de la sección
[Cuentas de prueba de SIGSE](#cuentas-de-prueba-de-sigse):

```bash
curl -s -X POST http://localhost:3000/api/auth/login -H 'Content-Type: application/json' \
  -d '{"email":"operador1@example.com","password":"SigseDemo2026!"}'
```

Para construir y ejecutar la API en Docker, usa estos comandos desde la raíz con el servicio
`db` ya iniciado. `sigse-uaa_default` es la red que crea Compose cuando el proyecto se llama
`sigse-uaa`. Si usas otro nombre de proyecto, cambia el nombre de red.

```bash
docker build -t sigse-api ./backend
docker run --rm --network sigse-uaa_default --env-file .env -e DB_HOST=db -e DB_PORT=3306 -e PORT=3000 -p 127.0.0.1:3000:3000 -v sigse-api-uploads:/app/uploads sigse-api
```

### 4.5 Probar las inspecciones y sus evidencias

Inicia sesión con `POST /api/auth/login` y usa el token de la respuesta en el encabezado
`Authorization: Bearer <jwt>`. Las rutas de inspecciones permiten registrar, consultar,
editar, asignar, iniciar, finalizar y cancelar según el rol. El contrato incluye ejemplos de
peticiones y respuestas en [Inspecciones](docs/API.md#7-inspecciones).

Para subir una evidencia, envía `multipart/form-data` con un archivo en `file` (máximo 8 MB).
El archivo se guarda en `backend/uploads` por defecto y su descarga requiere el mismo token.
En Docker el comando anterior conserva los archivos con el volumen `sigse-api-uploads`.

### 4.6 Despliegue en producción

**Producción desde el 2 de diciembre de 2026:** la web y la API están disponibles en
[https://sigse-uaa.duckdns.org](https://sigse-uaa.duckdns.org); la API usa la ruta `/api`.
El endpoint [`/api/health`](https://sigse-uaa.duckdns.org/api/health) confirma que el servicio
responde. El [Release v1.0.0](https://github.com/sigse-uaa/sigse-uaa/releases/tag/v1.0.0) publica
`SIGSE.apk` para Android y `SIGSE-linux-x64.tar.gz` para Linux; los tres clientes usan la API de
producción. Los pasos siguientes permiten repetir el despliegue en otro servidor: sustituye
`<DOMINIO>` y `<IP>` por los valores de ese entorno.

Un solo servidor Ubuntu 24.04 con Docker. `docker-compose.prod.yml` levanta MySQL, la API y
Caddy. Caddy sirve la web y la API en el mismo dominio y obtiene el certificado HTTPS
automáticamente. MySQL no publica puertos; solo se abren 22, 80 y 443. Los datos y las
evidencias viven en los volúmenes `mysql_data` y `uploads`, que sobreviven a reinicios.

El dominio debe apuntar a la IP del servidor (por ejemplo, un subdominio gratuito de
DuckDNS). En los comandos, sustituye `<DOMINIO>` y `<IP>` por los valores reales.

**1. Preparar el servidor** (por SSH, como `root`):

```bash
curl -fsSL https://get.docker.com | sh
ufw allow OpenSSH && ufw allow 80/tcp && ufw allow 443/tcp && ufw --force enable
git clone https://github.com/sigse-uaa/sigse-uaa.git /opt/sigse
mkdir -p /opt/sigse/app/build/web
cd /opt/sigse
```

**2. Crear el `.env` de producción** con secretos generados en el servidor. No se copia el
de desarrollo. Se crea **una sola vez**: MySQL guarda las contraseñas al crear su volumen y un
`.env` nuevo ya no coincidiría; por eso `noclobber` impide sobrescribirlo:

```bash
(umask 077; set -o noclobber; cat > .env <<EOF
DOMAIN=<DOMINIO>
DB_NAME=sigse
DB_USER=sigse
DB_PASSWORD=$(openssl rand -hex 24)
DB_ROOT_PASSWORD=$(openssl rand -hex 24)
JWT_SECRET=$(openssl rand -base64 48 | tr -d '\n/+=')
JWT_EXPIRES_IN=8h
EOF
)
```

El compose fija `NODE_ENV=production`, `DB_HOST=db`, `UPLOAD_DIR` y
`CORS_ORIGIN=https://<DOMINIO>`.

**3. Compilar la web y subirla** (desde `app/` en la computadora de desarrollo):

```bash
flutter build web --release --dart-define=API_BASE_URL=https://<DOMINIO>/api
rsync -a --delete build/web/ root@<IP>:/opt/sigse/app/build/web/
```

**4. Levantar los servicios** (en el servidor, desde `/opt/sigse`):

```bash
docker compose -f docker-compose.prod.yml up -d --build
docker compose -f docker-compose.prod.yml ps
```

La primera vez, MySQL carga solo `database/schema.sql`. El `seed.sql` de demostración no se
carga, porque sus contraseñas son públicas.

**5. Crear el primer operador y las categorías.** Sustituye nombre, correo y contraseña; la
contraseña no queda en el historial porque `read -s` no la muestra, y llega a la API por la
entrada estándar, no en la línea de comandos. Si aparece `ERROR`, la API aún no estaba lista:
no sigas con el `INSERT`:

```bash
read -s -p 'Contraseña del operador (mínimo 8): ' OP_PASS; echo
C='docker compose -f docker-compose.prod.yml'
HASH=$(printf %s "$OP_PASS" | $C exec -T api node -e "let p='';process.stdin.on('data',d=>p+=d).on('end',()=>console.log(require('bcryptjs').hashSync(p,12)))")
unset OP_PASS
[ -n "$HASH" ] || echo 'ERROR: no se generó el hash'
$C exec -T db sh -c 'mysql --default-character-set=utf8mb4 -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' <<SQL
INSERT INTO users (name, email, password_hash, role)
VALUES ('Nombre del operador', 'correo@dominio', '$HASH', 'operador');
INSERT INTO categories (name, description, color, icon) VALUES
  ('Evacuación', 'Salidas de emergencia, señalización y puntos de reunión.', '#2E7D32', 'exit_to_app'),
  ('Rutas de circulación', 'Pasillos, escaleras y accesos peatonales.', '#1565C0', 'directions_walk'),
  ('Equipo contra incendio', 'Extintores, mangueras y gabinetes contra incendio.', '#C62828', 'fire_extinguisher'),
  ('Seguridad', 'Riesgos en instalaciones y medidas de protección.', '#EF6C00', 'shield'),
  ('Informativa', 'Avisos, directorios y señalización de orientación.', '#546E7A', 'info');
SQL
```

Los usuarios generales se registran desde la app.

**6. Verificar:** `https://<DOMINIO>/api/health/db` debe responder `"database":"connected"`, y
`https://<DOMINIO>` abre la web.

**APK y escritorio** apuntando al servidor (desde `app/`):

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<DOMINIO>/api
flutter build linux --release --dart-define=API_BASE_URL=https://<DOMINIO>/api
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`, firmado con la llave de
depuración: se instala a mano en cualquier Android, pero no sirve para Play Store. La primera
compilación en una carpeta tarda ~20 min porque compila el códec HEIC de `imcodec_native`
para 4 arquitecturas; las siguientes lo reutilizan.

Requiere la plataforma Android 37 (la pide `permission_handler_android`). Google la publica
como `android-37.0` y Gradle la busca como `android-37`; si falla con
`Failed to find target with hash string 'android-37'`, se registra una copia local: copiar
`~/Android/Sdk/platforms/android-37.0` como `android-37` y, en la copia, cambiar `37.0` por
`37` en `source.properties` (`AndroidVersion.ApiLevel`) y en `package.xml` (`path` y
`api-level`).

**Actualizar** después de integrar cambios: en el servidor, `git pull` y
`docker compose -f docker-compose.prod.yml up -d --build`. Si cambió la app, repite el paso 3.
Si cambió el `Caddyfile`, agrega `docker compose -f docker-compose.prod.yml up -d --force-recreate caddy`:
`git pull` lo reemplaza por un archivo nuevo y el contenedor seguiría leyendo el anterior.
Los cambios de `database/schema.sql` **no** se aplican solos (MySQL solo lo lee con el volumen
vacío): hay que aplicarlos a mano con un `ALTER TABLE` por `exec -T db mysql`.

**Prueba 9.2 (persistencia):** registra una inspección con foto y ejecuta
`docker compose -f docker-compose.prod.yml down`, luego `up -d` (o `reboot`). La inspección y
su foto siguen disponibles. No uses `down -v`: borra los volúmenes con los datos.

---

## 5. Flujo de trabajo

- `main` está **protegida** con un Ruleset: nadie hace push directo.
- Cada tarea vive en un **Issue** y en el tablero de **GitHub Projects** (4 columnas).
- Se trabaja en ramas `feature/...`, `fix/...`, `docs/...`, `test/...` o `chore/...`.
- Todo entra por **Pull Request** con al menos **una revisión** de otro integrante y CI en verde.
- Commits con [Conventional Commits](https://www.conventionalcommits.org/) y referencia al Issue.
- El docente debe tener rol **Admin** en el repositorio.

Comandos y configuración paso a paso: [`docs/GIT_WORKFLOW.md`](docs/GIT_WORKFLOW.md).

---

## 6. Primeros pasos para un integrante

1. Leer `docs/PLAN_TRABAJO.md` y `docs/GIT_WORKFLOW.md`.
2. Clonar el repositorio, crear `.env` desde `.env.example` y levantar MySQL (§4.3).
3. Ejecutar la API (§4.4) y la app (§4.1).
4. Tomar el Issue asignado en el tablero de Projects y trabajar en una rama corta.

---

## 7. Seguridad y buenas prácticas

- Mantener fuera de Git el `.env` local, los tokens, las contraseñas reales, las llaves privadas y los archivos de `uploads/`.
- Permisos y reglas de negocio se validan **en el backend**, no solo en la UI.
- Contraseñas con bcrypt; sesiones con JWT de expiración corta.
- Validar y sanitizar toda entrada con Zod; consultas parametrizadas con `mysql2`.
- CORS restringido por variable de entorno en producción.

### Cuentas de prueba de SIGSE

El seed de desarrollo crea estas cuentas para probar el inicio de sesión en SIGSE con el backend conectado a la base local. No existen en producción, donde no se carga el seed.

| Rol | Correo |
| --- | --- |
| Operador | `operador1@example.com` |
| Operador | `operador2@example.com` |
| Usuario general | `usuario@example.com` |

La contraseña compartida de las tres cuentas es `SigseDemo2026!`. Estas credenciales ficticias son exclusivas de desarrollo y pruebas.

---

## 8. Créditos

Proyecto académico sin fines comerciales. Universidad Autónoma de Aguascalientes, 2026.
