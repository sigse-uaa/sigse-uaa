# SIGSE — Reporte técnico

**Versión de trabajo para revisión del equipo · 3 de diciembre de 2026**

## 1. Portada

**Universidad:** Universidad Autónoma de Aguascalientes (UAA)  
**Proyecto:** Sistema de Inspección y Gestión de Señalización (SIGSE)  
**Materia:** programacion de dispositivos moviles· **Docente:** Irving Cardona Camacho · **Fecha de entrega:** 3/12/26 
**Integrantes:** 
- Alonso Herrera Benavidez
- Diana Ruth Gutiérrez Márquez 
- Edson Leonardo Sánchez Montalvo.

## 2. Introducción

La señalización ayuda a orientar la circulación y comunicar medidas de seguridad
en las instalaciones universitarias. SIGSE propone registrar inspecciones de
señales desde una aplicación y conservar su seguimiento en un servicio común.
La aplicación permite adjuntar evidencia, ubicación y observaciones; el operador
atiende cada reporte con cambios de estado e historial.

## 3. Planteamiento del problema

Una revisión que depende de reportes dispersos dificulta identificar la señal,
priorizar una atención y comprobar qué acciones se realizaron. SIGSE centraliza
el registro de hallazgos, su ubicación y evidencia, y permite consultar la
atención desde distintos clientes conectados a la misma API.

El alcance académico no demuestra por sí solo que se hayan inspeccionado todas
las instalaciones de la UAA ni mide una reducción de incidentes. Para sostener
esas conclusiones se necesitaría una operación institucional y mediciones fuera
del alcance de las pruebas documentadas.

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
- Consultar historial y datos recientes desde web y Android.
- Documentar instalación, contrato de API, modelo de datos y pruebas.

Estos objetivos resumen las funciones implementadas y las historias de trabajo
registradas en `docs/PLAN_TRABAJO.md`; no son métricas de impacto institucional.

## 6. Justificación

Un registro digital relaciona el reporte con un folio, una ubicación, fotos y
una persona responsable. El historial hace visible el avance desde la creación
hasta la atención o cancelación. La solución ofrece una base para organizar
inspecciones y revisar su estado; su adopción, cobertura y efecto en seguridad
requieren validación con personal de la universidad.

## 7. Requisitos funcionales y no funcionales

| Tipo | Requisito resumido | Evidencia de implementación |
| --- | --- | --- |
| Funcional | Iniciar sesión y aplicar permisos por rol | API de autenticación y middleware de autorización |
| Funcional | Crear, editar, consultar y cancelar inspecciones según permisos | Rutas de inspecciones y formularios Flutter |
| Funcional | Filtrar, buscar y paginar el listado | `GET /inspections` y pantalla de listado |
| Funcional | Adjuntar fotos, coordenadas e inclinación | Formulario móvil/web y API de evidencias |
| Funcional | Asignar, iniciar, finalizar y consultar historial | `PATCH /inspections/:id/status` |
| No funcional | Mantener una interfaz adaptable a web y Android | Flutter y navegación responsiva |
| No funcional | Proteger rutas y archivos con sesión autenticada | JWT y descarga de evidencia autenticada |
| No funcional | Validar datos y conservar integridad | Esquemas de API, reglas de dominio y MySQL |
| No funcional | Permitir consulta limitada sin conexión | Caché del listado y aviso de desconexión |

El detalle de requisitos está en `docs/PLAN_TRABAJO.md`; el contrato actual,
en `docs/API.md`.

## 8. Arquitectura del sistema

SIGSE usa clientes Flutter para Android y web, una API REST en Node.js con
Express y una base MySQL. La API valida la sesión, el rol, los datos y las
transiciones antes de persistir cambios. Los archivos de evidencia se guardan
en el servicio y se sirven mediante rutas autenticadas.

```mermaid
flowchart LR
  A[Flutter Android] -->|HTTPS / JSON| C[API REST Express]
  B[Flutter Web] -->|HTTPS / JSON| C
  C -->|consultas parametrizadas| D[(MySQL)]
  C -->|archivos autenticados| E[(Almacenamiento de evidencias)]
```

El despliegue previsto usa Docker Compose de producción y Caddy para servir la
web y la API con HTTPS. El repositorio documenta ese procedimiento en
`README.md` y `docker-compose.prod.yml`. La URL real de producción no está
registrada aquí; la guía conserva `<DOMINIO>` como marcador.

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

La prueba manual de estos recursos en Android físico y contra el servicio
público **está pendiente**. La matriz 9.4 y las limitaciones del entorno se
registran en `docs/PRUEBAS.md`; no se atribuyen resultados a una ejecución que
no ocurrió.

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

Los clientes consultan la misma API autenticada, por lo que pueden observar la
misma inspección y sus cambios después de recargar. En la ejecución local
registrada el 3 de diciembre de 2026 se comprobó el flujo
`pendiente → asignada → en_proceso → finalizada` y el historial.

El documento de pruebas también describe ejecuciones Android/PC con folios de
demostración. La comprobación con el APK oficial y la API de producción sigue
pendiente. El alcance detallado y la captura disponible están en la sección
9.1 de `docs/PRUEBAS.md`.

## 17. Organización del trabajo en GitHub

El repositorio usa issues, ramas temáticas y pull requests hacia `main`; la
guía establece revisión de otro integrante y CI antes de integrar. El cierre
documental consultado incluye PR #39 integrado en `7de8bfc`, además del PR #40
de despliegue en su historial. El estado de administrador del docente, las
cuatro columnas del tablero y la revisión cruzada de este reporte requieren
confirmación directa del equipo.

La convención completa está en `docs/GIT_WORKFLOW.md`. No se afirma aquí que
las verificaciones organizativas pendientes ya se hayan realizado.

## 18. Pruebas realizadas

El repositorio registra pruebas del backend, Flutter, API y matriz manual.
Los resultados detallados y su alcance están en `docs/PRUEBAS.md`.

| Prueba | Resultado documentado | Alcance / pendiente |
| --- | --- | --- |
| 9.1 Comunicación | Flujo local registrado y evidencia parcial | Repetir con APK oficial y API pública |
| 9.2 Persistencia | Sin registro firmado en la matriz | Confirmar ejecución y adjuntar evidencia |
| 9.3 Offline | Cinco capturas locales de Chrome, 2026-12-02 | Confirmar firma y estado de revisión |
| 9.4 Recursos móviles | No ejecutada en este cierre | Requiere Android físico, APK y URL pública |
| 9.5 Validación/API | 51 pruebas backend, 34 Flutter seleccionadas y 14 transiciones reportadas | Evidencia local del 2026-12-03; no equivale a CI ni producción |

En este cierre, un checkout limpio inicializó MySQL 8.4 con un volumen de prueba
aislado. `npm ci` terminó sin vulnerabilidades reportadas y `npm test` pasó 51
pruebas, sin omisiones; la API también respondió a las dos rutas de salud y al
login del seed. El reporte de PR #39 indica además 34 pruebas Flutter
seleccionadas en una copia temporal que omitió la compilación del códec HEIC
nativo en Windows. No se presenta ese resultado como un `flutter test` completo
en este entorno. El arranque completo de Flutter y la validación por una persona
ajena al equipo quedan pendientes.

## 19. Resultados obtenidos

El repositorio contiene una app Flutter, una API REST, un esquema MySQL, datos
de desarrollo y guías de despliegue y pruebas. La matriz 9.5 reporta
validaciones de entradas, permisos y transiciones; la sección 9.1 registra un
flujo de inspección compartido en entorno local. Estos resultados prueban
comportamientos concretos en los entornos descritos, no el rendimiento o la
cobertura del servicio en producción.

La URL pública, el APK oficial y los resultados completos de 9.2 y 9.4 deben
añadirse antes de presentar el proyecto como validado de extremo a extremo.

## 20. Problemas y soluciones

- **Compilación HEIC en Windows:** la prueba documentada usó una copia temporal
  que omitió el códec nativo; la evidencia de esa ejecución queda acotada a ese
  entorno.
- **Despliegue sin URL registrada:** las instrucciones aún contienen
  `<DOMINIO>`. Se requiere agregar la dirección asignada y probar salud de API,
  web y APK.
- **Evidencia incompleta de recursos móviles:** no hay registro 9.4 aprobado.
  Se requiere ejecutar la matriz en dispositivos y guardar capturas reales.
- **Cierre académico:** faltan confirmar revisión del reporte, ensayo con todos
  los integrantes y algunos datos administrativos de portada.

No se abrió un Issue de defecto por estas limitaciones de evidencia; no se
observó un fallo funcional en la app al intentar la prueba 9.4.

## 21. Conclusiones

SIGSE integra registro de inspecciones, evidencias y ubicación con una API que
aplica permisos y reglas de transición. El historial y la consulta desde varios
clientes dan trazabilidad al proceso. La documentación recoge pruebas locales
y un flujo de atención, mientras que la validación final aún depende de
ejecutar la matriz de recursos en el entorno desplegado, revisar 9.2 y completar
el ensayo del equipo.

Como trabajo futuro se propone ejecutar las pruebas faltantes, publicar la URL
y el APK de demostración, obtener revisión cruzada y valorar el sistema con
usuarios de la universidad.

## 22. Bibliografía

- Dart Team. (s. f.). *Flutter documentation*. https://docs.flutter.dev/
- Express. (s. f.). *Express documentation*. https://expressjs.com/
- Oracle. (2026). *MySQL 8.4 Reference Manual*. https://dev.mysql.com/doc/refman/8.4/en/
- OpenJS Foundation. (s. f.). *Node.js documentation*. https://nodejs.org/docs/latest/api/
- SIGSE. (2026). *Documentación técnica del proyecto*: `docs/API.md`,
  `docs/ARQUITECTURA.md`, `docs/MODELO_DATOS.md`, `docs/PLAN_TRABAJO.md` y
  `docs/PRUEBAS.md`.

## Revisión y cierre editorial

- [ ] Completar materia, docente, fecha y requisitos formales del PDF del curso.
- [ ] Adjuntar capturas aprobadas de UI, URL pública y datos finales de despliegue.
- [ ] Confirmar evidencias 9.2–9.4 y las firmas de ejecutor/verificador.
- [ ] Revisión del reporte por los otros dos integrantes.
- [ ] Revisar formato de citas APA 7 con las fuentes requeridas por la materia.
