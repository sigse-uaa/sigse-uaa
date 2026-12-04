# SIGSE — Reporte técnico

## 1. Portada

**Universidad:** Universidad Autónoma de Aguascalientes (UAA)  
**Proyecto:** Sistema de Inspección y Gestión de Señalización (SIGSE)  
**Materia:** Programación de Dispositivos Móviles  
**Docente:** Ing. Irving Cardona Camacho  
**Fecha del reporte:** 4 de diciembre de 2026  
**Integrantes:** Alonso Herrera Benavides, Diana Ruth Gutiérrez Márquez y Edson Leonardo Sánchez Montalvo.

## 2. Introducción

La señalización ayuda a orientar la circulación y comunicar medidas de seguridad
en las instalaciones universitarias. SIGSE propone registrar inspecciones de
señales desde una aplicación y conservar su seguimiento en un servicio común.
La aplicación permite adjuntar evidencia, ubicación y observaciones; el operador atiende cada
reporte con cambios de estado e historial desde Android, web o escritorio Linux.

## 3. Planteamiento del problema

Una revisión que depende de reportes dispersos dificulta identificar la señal,
priorizar una atención y comprobar qué acciones se realizaron. SIGSE centraliza
el registro de hallazgos, su ubicación y evidencia, y permite consultar la
atención desde distintos clientes conectados a la misma API.

SIGSE organiza el registro y la atención de hallazgos en espacios universitarios. Los clientes
multiplataforma consultan una API común y conservan la trazabilidad de cada inspección mediante
evidencia, estado e historial.

## 4. Objetivo general

Construir una aplicación multiplataforma para registrar y gestionar
inspecciones de señalización, con autenticación, evidencia multimedia,
geolocalización y un flujo de atención trazable.

## 5. Objetivos específicos

- Capturar y consultar inspecciones con folio, descripción, prioridad,
  categoría y ubicación.
- Adjuntar fotografías desde cámara o galería y conservarlas como evidencias.
- Separar las capacidades de usuario general y operador.
- Aplicar las transiciones de estado y las reglas de finalización en servidor.
- Consultar historial y datos recientes desde Android, web y escritorio Linux.
- Documentar instalación, contrato de API, modelo de datos y pruebas.

Estos objetivos corresponden al alcance implementado y a las historias de trabajo registradas
en `docs/PLAN_TRABAJO.md`.

## 6. Justificación

Un registro digital relaciona el reporte con un folio, una ubicación, fotos y
una persona responsable. El historial hace visible el avance desde la creación
hasta la atención o cancelación. La solución ofrece una base para organizar
inspecciones, revisar su estado y dar seguimiento a las acciones de atención.

## 7. Requisitos funcionales y no funcionales

| Tipo | Requisito resumido | Evidencia de implementación |
| --- | --- | --- |
| Funcional | Iniciar sesión y aplicar permisos por rol | API de autenticación y middleware de autorización |
| Funcional | Crear, editar, consultar y cancelar inspecciones según permisos | Rutas de inspecciones y formularios Flutter |
| Funcional | Buscar y filtrar el listado por estado, prioridad y categoría | `GET /inspections` y pantalla de listado |
| Funcional | Adjuntar fotos, coordenadas e inclinación | Formulario móvil/web y API de evidencias |
| Funcional | Asignar, iniciar, finalizar y consultar historial | `PATCH /inspections/:id/status` |
| No funcional | Mantener una interfaz adaptable a Android, web y escritorio Linux | Flutter y navegación responsiva |
| No funcional | Proteger rutas y archivos con sesión autenticada | JWT y descarga de evidencia autenticada |
| No funcional | Validar datos y conservar integridad | Esquemas de API, reglas de dominio y MySQL |
| No funcional | Permitir consulta limitada sin conexión | Caché del listado y aviso de desconexión |

El detalle de requisitos está en `docs/PLAN_TRABAJO.md`; el contrato actual,
en `docs/API.md`.

## 8. Arquitectura del sistema

SIGSE ofrece clientes Flutter para Android, web y escritorio Linux, conectados a una API REST en
Node.js con Express y una base MySQL. La API valida sesión, permisos, datos y transiciones antes
de guardar cambios. Las evidencias se almacenan en el servidor y se consultan mediante rutas
autenticadas.

```mermaid
flowchart LR
  A[Flutter Android] -->|HTTPS / JSON| C[API REST Express]
  B[Flutter Web] -->|HTTPS / JSON| C
  L[Flutter Linux] -->|HTTPS / JSON| C
  C -->|consultas parametrizadas| D[(MySQL)]
  C -->|archivos autenticados| E[(Almacenamiento de evidencias)]
```

La producción está desplegada con Docker Compose y Caddy en
[https://sigse-uaa.duckdns.org](https://sigse-uaa.duckdns.org), con HTTPS para la web y la API.
El [Release v1.0.0](https://github.com/sigse-uaa/sigse-uaa/releases/tag/v1.0.0) ofrece el APK
Android y el paquete de escritorio Linux; los tres clientes usan la API de producción. El
procedimiento para repetir el despliegue en otro servidor está en `README.md` y
`docker-compose.prod.yml`.

## 9. Diagrama de componentes

```mermaid
flowchart TB
  subgraph Cliente[Cliente Flutter]
    UI[Presentación y navegación]
    Estado[Estado con Provider]
    HTTP[Cliente autenticado]
    UI --> Estado --> HTTP
  end
  HTTP --> Rutas[Express: rutas y middleware]
  Rutas --> Dominio[Servicios y reglas de negocio]
  Dominio --> Repo[Repositorios MySQL]
  Dominio --> Evidencias[Servicio de archivos]
  Repo --> DB[(MySQL)]
```

Las capas y responsabilidades se describen con más detalle en
`docs/ARQUITECTURA.md`.

## 10. Modelo entidad-relación

El modelo central incluye `users`, `categories`, `inspections`, `evidences` e
`inspection_history`. Una inspección pertenece a un creador, puede tener una
categoría y un operador asignado, y se relaciona con evidencias e historial.
Las claves foráneas conservan la integridad referencial; los cambios de estado
agregan entradas al historial.

```mermaid
erDiagram
  USERS ||--o{ INSPECTIONS : "crea"
  USERS |o--o{ INSPECTIONS : "atiende (assigned_to)"
  USERS ||--o{ EVIDENCES : "sube"
  USERS ||--o{ INSPECTION_HISTORY : "modifica"
  CATEGORIES ||--o{ INSPECTIONS : "clasifica"
  INSPECTIONS ||--o{ EVIDENCES : "tiene"
  INSPECTIONS ||--o{ INSPECTION_HISTORY : "registra"
```

Se eligió un modelo relacional porque cada inspección depende de otras entidades (quién la creó,
quién la atiende, su categoría) y porque las reglas se pueden reforzar en la propia base: además
de las claves foráneas, un `CHECK` impide guardar una inspección `finalizada` sin
`review_result` y `final_condition`, aunque alguien escribiera directamente en MySQL. Las
evidencias y el historial se borran en cascada con su inspección.

Los campos, índices y restricciones completos están en `docs/MODELO_DATOS.md`. El esquema ejecutable se encuentra en
`database/schema.sql` y los datos de desarrollo en `database/seed.sql`.

## 11. API REST

La API usa JSON para autenticación, usuarios, categorías e inspecciones, y
`multipart/form-data` para subir evidencia. Las rutas protegidas reciben un
JWT Bearer. Los errores usan códigos HTTP y códigos de dominio como
`FORBIDDEN`, `INVALID_TRANSITION` y `FINALIZATION_REQUIRED_FIELDS`.

La transición a `finalizada` exige `reviewResult` con al menos 10 caracteres
después de recortar espacios y una condición de `buena`, `regular`, `mala` o
`reemplazada`. El detalle del contrato y ejemplos están en `docs/API.md`.

El backend está en capas: las **rutas** declaran cada endpoint y sus middlewares, los
**validadores** (Zod) revisan el cuerpo y los parámetros, los **controladores** traducen la
petición, los **servicios** aplican permisos, transiciones y la regla de finalización, y los
**repositorios** son los únicos que ejecutan SQL (siempre con consultas parametrizadas). Así una
regla de negocio vive en un solo lugar y no depende de que la app oculte un botón: el rol se lee de
la base de datos en cada petición, no del token. Las transiciones permitidas son
`pendiente → asignada → en_proceso → finalizada`, con `cancelada` como salida desde los tres
primeros estados; un usuario general solo puede cancelar sus propias inspecciones pendientes.

## 12. Diseño de interfaces

La interfaz está implementada con Flutter y Material 3, con temas claro y
oscuro y navegación que se adapta al ancho disponible. Sus pantallas incluyen
inicio de sesión, listado y filtros, formulario de inspección, detalle con
ubicación e historial y panel de operador.

| Pantalla | Uso |
| --- | --- |
| Inicio de sesión y registro | Acceso con correo y contraseña; el registro crea siempre un usuario general |
| Inicio | Saludo y conteos de inspecciones por estado y prioridad |
| Listado | Búsqueda, filtros por estado, prioridad y categoría, y aviso «Sin conexión» con la caché |
| Detalle | Datos, ubicación, inclinación, fotos con zoom, historial y acciones según el rol |
| Formulario | Crear o editar con cámara/galería, ubicación e inclinación |
| Panel del operador | Todas las inspecciones; asignar, iniciar, finalizar o cancelar (deslizar para cancelar) |
| Perfil | Editar el nombre, elegir tema claro u oscuro y cerrar sesión |

La navegación usa una barra inferior en pantallas angostas (menos de 720 px) y un riel lateral en
pantallas anchas, para que la misma app funcione en un teléfono, un navegador y el escritorio.
Los estados de carga, vacío y error usan widgets comunes para que todas las pantallas respondan
igual.

<p align="center">
<img src="../evidencia/prueba-9.1-paso-2-android-2026-12-03.png" width="150" alt="Inicio del operador en Android">
<img src="../evidencia/prueba-9.4-inclinacion-android-2026-12-03.png" width="150" alt="Formulario con la inclinación medida">
<img src="../evidencia/prueba-9.4-finalizacion-android-2026-12-03.png" width="150" alt="Detalle de una inspección finalizada">
<img src="../evidencia/prueba-9.4-actualizar-android-2026-12-03.png" width="150" alt="Listado con filtros en Android">
</p>

*Figura 1. Android: inicio del operador, formulario con la inclinación medida, detalle de una
inspección finalizada y listado con filtros.*

<p align="center">
<img src="../evidencia/prueba-9.3-paso-1-2026-12-02.png" width="300" alt="Listado en la web">
<img src="../evidencia/prueba-9.3-paso-3-2026-12-02.png" width="300" alt="Listado sin conexión con la caché">
</p>

*Figura 2. Web: listado con filtros y el mismo listado sin conexión, servido desde la caché.*

## 13. Manejo de estado

Se usó **Provider con `ChangeNotifier`**, la opción recomendada en la documentación de Flutter
para apps de este tamaño: es simple, no agrega generación de código y cada integrante la puede
explicar. Cada módulo de `app/lib/features/` se divide en `data/` (repositorios que llaman a la
API), `state/` (los `ChangeNotifier`) y `presentation/` (pantallas).

- `AuthProvider` guarda la sesión: inicia y cierra sesión, restaura el token al abrir la app y, si
  la API responde `401`, cierra la sesión una sola vez (ignora respuestas tardías de una sesión
  anterior).
- `InspectionsProvider` maneja el listado: filtros, estados de carga, vacío, error y sin conexión,
  y la caché local.
- `InspectionFormState` maneja el formulario: campos, foto, ubicación e inclinación, y los errores
  que devuelve el servidor por campo.

`ApiClient` centraliza el token, las peticiones JSON, la subida de fotos y la descarga de
evidencias con autenticación, y convierte cualquier error en un `ApiException` con un mensaje
legible. El detalle está en `docs/ARQUITECTURA.md`.

## 14. Recursos móviles

| Recurso | Paquete | Uso en SIGSE | En web y escritorio |
| --- | --- | --- | --- |
| Cámara y galería | `image_picker` | Foto de la señal en el formulario | Selección de archivo |
| Permisos | `permission_handler`, `geolocator` | Pedir cámara y ubicación; si se niegan, explicar y abrir los ajustes | El navegador pide el permiso |
| Geolocalización | `geolocator` | Latitud, longitud y precisión de la señal | Ubicación del navegador |
| Acelerómetro | `sensors_plus` | Medir la inclinación de la señal (`tiltDegrees`) | Captura manual del ángulo |
| Gestos | Flutter | Deslizar para actualizar, deslizar una tarjeta para cancelar, mantener presionada una foto para ampliarla | Igual |
| Animaciones | Flutter | `Hero` al abrir el detalle y `AnimatedSwitcher` en el estado | Igual |

La inclinación se usa como un nivel: con el teléfono apoyado en la señal, una señal vertical marca
0°, lo que ayuda a reportar señales caídas o torcidas. Las fotos se suben después de guardar la
inspección; si la subida falla, el formulario permite reintentarla sin crear otra inspección.

La prueba 9.4 se ejecutó con el APK oficial del Release v1.0.0 en un Android físico y con la web
pública. Cámara, galería, ubicación, permisos, acelerómetro y gestos pasaron, y los cambios de
estado con animación funcionaron sin errores; queda por confirmar a simple vista la fluidez de las
animaciones en el APK oficial. El registro está en `docs/PRUEBAS.md`.

## 15. Persistencia local

La app conserva sesión y preferencias mediante almacenamiento local, y el
listado puede mostrar los datos guardados cuando no hay conexión. Las
operaciones que requieren servidor muestran el error de red. La persistencia
principal de inspecciones y estados se realiza en MySQL; una caché local no
sustituye esa fuente.

La caché se guarda con `shared_preferences` porque funciona igual en Android, web y Linux. La
clave incluye el id del usuario (`inspections_cache_<id>`) para que otra cuenta en el mismo
equipo no vea datos ajenos, y se borra al cerrar sesión. La prueba 9.3 (2 de diciembre de 2026,
cinco capturas en Chrome) comprobó que la app no se cierra sin red, muestra la caché con el aviso
«Sin conexión» y se actualiza al volver la conexión.

## 16. Comunicación entre dispositivos

Android, web y escritorio Linux consultan la misma API autenticada. En la prueba local del 3 de
diciembre se comprobó el flujo `pendiente → asignada → en_proceso → finalizada` y su historial.
Después, en la prueba 9.4, el APK oficial del Release v1.0.0 y la web pública atendieron las
mismas inspecciones contra la API de producción. Los folios y la evidencia están en `docs/PRUEBAS.md`.
No se usan WebSockets: cada cliente vuelve a consultar al servidor al recargar o al volver de una
pantalla, que es lo que pide el PDF.

## 17. Organización del trabajo en GitHub

El repositorio está en la organización `sigse-uaa` y el docente tiene acceso de administrador.
Cada tarea del plan es un Issue con responsable, tipo, área y milestone por sprint, y se sigue en un
tablero de GitHub Projects de cuatro columnas. `main` está protegida: nadie hace push directo y
todo entra por pull request desde una rama `feature/`, `fix/` o `docs/`, revisado por otro
integrante y con la CI en verde (pruebas de Flutter y del backend contra MySQL). Los commits
siguen Conventional Commits. La convención completa está en `docs/GIT_WORKFLOW.md`.

## 18. Pruebas realizadas

El repositorio registra pruebas del backend, Flutter, API y matriz manual.
Los resultados detallados y su alcance están en `docs/PRUEBAS.md`.

| Prueba | Resultado documentado | Estado |
| --- | --- | --- |
| 9.1 Comunicación | Web y Android con la misma inspección; capturas y videos | Validada (2026-12-03) |
| 9.2 Persistencia | Reinicio del servidor y de la API y MySQL en producción sin pérdida de datos ni fotos | Validada (2026-12-02 y 2026-12-03) |
| 9.3 Offline | Cinco capturas en Chrome: aviso sin red, caché y actualización | Validada (2026-12-02) |
| 9.4 Recursos móviles | APK oficial en Android físico y web pública | Ejecutada (2026-12-03); falta confirmar la fluidez de las animaciones y las firmas |
| 9.5 Validación/API | 12 casos de validación y 14 transiciones con sus códigos HTTP | Validada (2026-12-03) |

Además hay pruebas automáticas que corren en GitHub Actions en cada pull request: 51 pruebas del
backend contra una base MySQL 8.4 real y 103 pruebas de la app Flutter (unitarias y de widgets),
que cubren la lógica delicada: sesión, permisos por rol, transiciones, regla de finalización,
caché y casos de carrera (respuestas tardías, salir de la pantalla durante un guardado). El
detalle de cada ejecución manual está en `docs/PRUEBAS.md`.

## 19. Resultados obtenidos

SIGSE integra una app Flutter para Android, web y escritorio Linux, una API REST y MySQL. El sistema
está desplegado en [sigse-uaa.duckdns.org](https://sigse-uaa.duckdns.org) y el Release v1.0.0
incluye el APK y la versión Linux, conectados a la API de producción. Las pruebas obligatorias
9.1, 9.2, 9.3 y 9.5 están validadas y la 9.4 está ejecutada; la CI ejecuta 51 pruebas del backend y
103 de Flutter.

## 20. Problemas y soluciones

- **SDK 37 de Android:** `permission_handler_android` requiere Android SDK Platform 37. Se fijó
  `compileSdk = 37` y se documentó la configuración de SDK y Ninja para compilar en Windows
  (`c6c0c8a`).
- **Acentos en producción:** las categorías y el nombre del operador se insertaron con el cliente
  `mysql` del contenedor, que sin terminal usa `latin1`, y quedaron con doble codificación
  («EvacuaciÃ³n»). El esquema ya era `utf8mb4_unicode_ci`. Se repararon esos registros con un
  `UPDATE` acotado y el README indica usar `mysql --default-character-set=utf8mb4`.
- **Códec HEIC en Windows:** CMake podía seleccionar NMake cuando `nmake.exe` no estaba instalado.
  Se documentaron CMake, NDK, Ninja y la selección del generador; PR #39 registró 34 pruebas en una
  copia temporal sin compilar el códec.
- **Actualización de configuración y web en Caddy:** después de cambios de despliegue seguían
  apareciendo rutas o archivos anteriores. Se ajustó el manejador `/api*` y se añadió
  `Cache-Control: no-cache` para que el navegador revalide los archivos tras el redespliegue
  (`f67a170`).

## 21. Conclusiones

SIGSE entrega un sistema multiplataforma para registrar, consultar y atender inspecciones. Los
clientes Android, web y Linux comparten la API de producción; las reglas de permisos y transición,
las evidencias y el historial dan seguimiento a cada caso. El Release v1.0.0 publica el APK y la
versión de escritorio, y las pruebas registran resultados backend, multiplataforma y de
comunicación entre clientes.

## 22. Bibliografía

- Dart Team. (s. f.). *Flutter documentation*. https://docs.flutter.dev/
- Express. (s. f.). *Express documentation*. https://expressjs.com/
- Oracle. (2026). *MySQL 8.4 Reference Manual*. https://dev.mysql.com/doc/refman/8.4/en/
- OpenJS Foundation. (s. f.). *Node.js documentation*. https://nodejs.org/docs/latest/api/
- SIGSE. (2026). *Documentación técnica del proyecto*: `docs/API.md`,
  `docs/ARQUITECTURA.md`, `docs/MODELO_DATOS.md`, `docs/PLAN_TRABAJO.md` y
  `docs/PRUEBAS.md`.
