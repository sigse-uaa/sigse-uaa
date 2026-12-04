# SIGSE — Reporte técnico

**Versión de trabajo para revisión del equipo · 4 de diciembre de 2026**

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
| Funcional | Filtrar, buscar y paginar el listado | `GET /inspections` y pantalla de listado |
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

El diagrama, los campos, índices y restricciones están en
`docs/MODELO_DATOS.md`. El esquema ejecutable se encuentra en
`database/schema.sql` y los datos de desarrollo en `database/seed.sql`.

## 11. API REST

La API usa JSON para autenticación, usuarios, categorías e inspecciones, y
`multipart/form-data` para subir evidencia. Las rutas protegidas reciben un
JWT Bearer. Los errores usan códigos HTTP y códigos de dominio como
`FORBIDDEN`, `INVALID_TRANSITION` y `FINALIZATION_REQUIRED_FIELDS`.

La transición a `finalizada` exige `reviewResult` con al menos 10 caracteres
después de recortar espacios y una condición de `buena`, `regular`, `mala` o
`reemplazada`. El detalle del contrato y ejemplos están en `docs/API.md`.

## 12. Diseño de interfaces

La interfaz está implementada con Flutter y Material 3, con temas claro y
oscuro y navegación que se adapta al ancho disponible. Sus pantallas incluyen
inicio de sesión, listado y filtros, formulario de inspección, detalle con
ubicación e historial y panel de operador.

La galería de capturas de la prueba offline está en
`docs/PRUEBAS.md` (sección 9.3). Faltan capturas aprobadas de todas las pantallas
para completar la documentación visual del producto.

## 13. Manejo de estado

Los proveedores de estado de la aplicación separan sesión, preferencias,
listado y operaciones de inspección. La UI presenta estados de carga, error y
resultado. El cliente autenticado centraliza token, peticiones JSON y subida o
descarga de archivos. La implementación se puede consultar en `app/lib/` y su
organización se explica en `docs/ARQUITECTURA.md`.

## 14. Recursos móviles

La app integra selección de imágenes, cámara y galería, ubicación del
dispositivo y lectura del acelerómetro. Las coordenadas y el ángulo se envían
con la inspección; las fotos se adjuntan como evidencias. La documentación de
dependencias y compilación está en `README.md` y `app/pubspec.yaml`.

El APK oficial del Release v1.0.0 se probó contra la API de producción. La matriz 9.4 conserva
los casos que requieren evidencia individual de cámara, galería, ubicación, permisos, acelerómetro,
gestos y animaciones; su registro está en `docs/PRUEBAS.md`.

## 15. Persistencia local

La app conserva sesión y preferencias mediante almacenamiento local, y el
listado puede mostrar los datos guardados cuando no hay conexión. Las
operaciones que requieren servidor muestran el error de red. La persistencia
principal de inspecciones y estados se realiza en MySQL; una caché local no
sustituye esa fuente.

La matriz 9.3 tiene cinco capturas de una ejecución local en Chrome del 2 de
diciembre de 2026. La fecha y firma de revisión todavía no están consignadas en
el encabezado de esa prueba.

## 16. Comunicación entre dispositivos

Android, web y escritorio Linux consultan la misma API autenticada. En la prueba local del 3 de
diciembre se comprobó el flujo `pendiente → asignada → en_proceso → finalizada` y su historial.
También se probó el APK oficial del Release v1.0.0 contra la API de producción. Los folios,
resultados y alcance están en la sección 9.1 de `docs/PRUEBAS.md`.

## 17. Organización del trabajo en GitHub

El repositorio usa issues, ramas temáticas y pull requests hacia `main`; la
guía establece revisión de otro integrante y CI antes de integrar. El cierre
documental consultado incluye PR #39 integrado en `7de8bfc`, además del PR #40
de despliegue en su historial. El estado de administrador del docente, las
cuatro columnas del tablero y la revisión cruzada de este reporte requieren
confirmación directa del equipo.

La convención completa está en `docs/GIT_WORKFLOW.md`. La revisión cruzada del reporte, el ensayo
de defensa y la confirmación de los requisitos del tablero forman parte del cierre del equipo.

## 18. Pruebas realizadas

El repositorio registra pruebas del backend, Flutter, API y matriz manual.
Los resultados detallados y su alcance están en `docs/PRUEBAS.md`.

| Prueba | Resultado documentado | Alcance / pendiente |
| --- | --- | --- |
| 9.1 Comunicación | Flujo local y prueba del APK oficial con la API pública | Resultados y alcance en `docs/PRUEBAS.md` |
| 9.2 Persistencia | Sin registro firmado en la matriz | Confirmar ejecución y adjuntar evidencia |
| 9.3 Offline | Cinco capturas locales de Chrome, 2026-12-02 | Confirmar firma y estado de revisión |
| 9.4 Recursos móviles | APK oficial y URL pública disponibles; APK probado | Completar evidencias individuales de la matriz de recursos |
| 9.5 Validación/API | 51 pruebas backend, 34 Flutter seleccionadas y 14 transiciones reportadas | Evidencia local del 2026-12-03; no equivale a CI ni producción |

Un checkout limpio inicializó MySQL 8.4 en un volumen aislado. `npm ci` terminó sin vulnerabilidades
reportadas y las 51 pruebas del backend pasaron; la API respondió en `/api/health`,
`/api/health/db` y al login del seed. PR #39 registra además 34 pruebas Flutter seleccionadas en
una copia temporal de Windows que omitió compilar el códec HEIC nativo. El APK oficial se probó
contra la API de producción. El alcance de las ejecuciones automatizadas y manuales está detallado
en `docs/PRUEBAS.md`.

## 19. Resultados obtenidos

SIGSE integra una app Flutter para Android, web y escritorio Linux, una API REST y MySQL. El sistema
está desplegado en [sigse-uaa.duckdns.org](https://sigse-uaa.duckdns.org) y el Release v1.0.0
incluye el APK y la versión Linux, conectados a la API de producción. Las pruebas registran 51
casos backend, 34 pruebas Flutter seleccionadas, 14 transiciones y comunicación entre clientes.
La matriz 9.4 conserva el seguimiento de evidencias específicas por recurso.

## 20. Problemas y soluciones

- **SDK 37 de Android:** `permission_handler_android` requiere Android SDK Platform 37. Se fijó
  `compileSdk = 37` y se documentó la configuración de SDK y Ninja para compilar en Windows
  (`c6c0c8a`).
- **Acentos en producción:** algunas cadenas se guardaron con codificación incorrecta. Se
  corrigieron los registros afectados, se normalizaron las cadenas del seed y se alineó el esquema
  con `utf8mb4_unicode_ci`; las cargas SQL usan `--default-character-set=utf8mb4` (`91eb20f`).
- **Códec HEIC en Windows:** CMake podía seleccionar NMake cuando `nmake.exe` no estaba instalado.
  Se documentaron CMake, NDK, Ninja y la selección del generador; PR #39 registró 34 pruebas en una
  copia temporal sin compilar el códec.
- **Actualización de configuración y web en Caddy:** después de cambios de despliegue seguían
  apareciendo rutas o archivos anteriores. Se ajustó el manejador `/api*` y se añadió
  `Cache-Control: no-cache` para que el navegador revalide los archivos tras el redespliegue
  (`f67a170`).

El despliegue y los clientes publicados están disponibles. El cierre académico se enfoca en
completar evidencias y firmas de las pruebas 9.2–9.4, la revisión cruzada y el ensayo de defensa.

## 21. Conclusiones

SIGSE entrega un sistema multiplataforma para registrar, consultar y atender inspecciones. Los
clientes Android, web y Linux comparten la API de producción; las reglas de permisos y transición,
las evidencias y el historial dan seguimiento a cada caso. El Release v1.0.0 publica el APK y la
versión de escritorio, y las pruebas registran resultados backend, multiplataforma y de
comunicación entre clientes.

El cierre académico contempla completar el registro firmado de las pruebas 9.2–9.4, la revisión
cruzada del reporte y el ensayo de defensa con el equipo.

## 22. Bibliografía

- Dart Team. (s. f.). *Flutter documentation*. https://docs.flutter.dev/
- Express. (s. f.). *Express documentation*. https://expressjs.com/
- Oracle. (2026). *MySQL 8.4 Reference Manual*. https://dev.mysql.com/doc/refman/8.4/en/
- OpenJS Foundation. (s. f.). *Node.js documentation*. https://nodejs.org/docs/latest/api/
- SIGSE. (2026). *Documentación técnica del proyecto*: `docs/API.md`,
  `docs/ARQUITECTURA.md`, `docs/MODELO_DATOS.md`, `docs/PLAN_TRABAJO.md` y
  `docs/PRUEBAS.md`.

## Revisión y cierre editorial

- [ ] Confirmar los datos de portada y los requisitos formales del PDF del curso.
- [x] Incluir URL pública, APK Android y build Linux publicados en Release v1.0.0.
- [ ] Adjuntar capturas UI seleccionadas para el reporte.
- [ ] Confirmar evidencias 9.2–9.4 y las firmas de ejecutor/verificador.
- [ ] Revisión del reporte por los otros dos integrantes.
- [ ] Revisar formato de citas APA 7 con las fuentes requeridas por la materia.
