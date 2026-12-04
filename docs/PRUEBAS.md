# Plan de pruebas — SIGSE

> Basado en la sección 9 del PDF. Cada prueba debe dejar **evidencia** (captura, video corto o
> log) y registrarse en la tabla correspondiente. Responsable global: todo el equipo; cada
> prueba tiene un dueño de ejecución y otro de verificación.

---

## 1. Preparación

### 1.1 Entornos

| Entorno | Uso |
| --- | --- |
| Local | Desarrollo diario (MySQL Docker + API local + Flutter) |
| Desplegado | Pruebas 9.1–9.3 con web + Android |
| Dispositivo físico | Cámara, GPS, acelerómetro, permisos |

### 1.2 Datos

- Reiniciar base con `docker compose down -v && docker compose up -d db`.
- Usuarios demo: operador y usuario (ver `README.md`).
- Crear al menos 3 inspecciones en estados distintos para probar filtros.
- No usar datos personales reales.

### 1.3 Herramientas

- `curl` / Postman / Bruno para API.
- Chrome DevTools para red y offline.
- `adb logcat` para Android.
- Capturas con nombre `prueba-9.X-paso-N-fecha.png`.

---

## 2. Pruebas obligatorias del PDF

### Estado de evidencia para el cierre

| Prueba | Evidencia disponible | Estado verificable |
| --- | --- | --- |
| 9.1 Comunicación entre dispositivos | Captura Android y registro de ejecución local en esta sección | Validada localmente; queda pendiente repetir con APK oficial y API pública. |
| 9.2 Persistencia | No hay fecha, resultado ni archivo de evidencia registrado | Pendiente de confirmar con el ejecutor. |
| 9.3 Conexión / offline | Cinco capturas web locales del 2026-12-02 | Evidencia disponible; falta completar fecha, estado y revisión en el registro. |
| 9.4 Recursos móviles | La matriz siguiente describe los casos, pero no hay capturas ni video registrados | Pendiente de ejecución en Android físico y web pública. |
| 9.5 Validaciones y reglas | Resultados HTTP y pruebas automatizadas descritos en esta sección | Ejecutada localmente el 2026-12-03; no representa una prueba de producción. |

Este índice distingue evidencia existente de ejecución pendiente. No implica que
las filas sin firma hayan sido verificadas por otro integrante.

### 9.1 Comunicación entre dispositivos

| Paso | Acción | Resultado esperado | Evidencia |
| --- | --- | --- | --- |
| 1 | Iniciar sesión en dispositivo A (web) | Entra al dashboard | Captura |
| 2 | Iniciar sesión en dispositivo B (Android) con otro usuario | Entra al dashboard | Captura |
| 3 | Crear inspección en A con foto y ubicación | Se guarda con folio y estado `pendiente` | Captura + JSON |
| 4 | Consultar desde B (operador) | La inspección aparece con datos reales | Captura |
| 5 | Asignar e iniciar desde B | Pasa por `asignada`, queda `en_proceso` y registra ambos cambios | Captura |
| 6 | Recargar en A | A ve el estado actualizado | Captura |
| 7 | Finalizar desde B con resultado y condición | A ve `finalizada` e historial | Video |

**Dueño:** Diana (D5) · **Verifica:** Alonso · **Fecha:** 2026-12-03 · **Estado:** ✅ Validada en entorno local

**Firma de quien ejecuta:** Diana Ruth Gutiérrez Márquez · **Firma de quien verifica:** Alonso Herrera Benavides

**Comprobación previa del 2026-12-03.** Dos sesiones HTTP del seed (usuario y
operador) compartieron una inspección en MySQL. El usuario la creó; el operador
la asignó, inició y finalizó. El usuario consultó el historial y recibió HTTP
`200` con `pendiente → asignada → en_proceso → finalizada`.

**Ejecución en dispositivos del 2026-12-03.** Se completó el paso 2 en un Android
físico conectado por USB. La app de prueba inició sesión como
`Operador Demo 1` y mostró el dashboard con el seed de la API local.
Para instalarla en paralelo se usó una copia temporal con un identificador
separado, el plugin de Kotlin aplicado y la compilación del códec nativo HEIC
omitida. La web y la copia de Android usaron la API local de la computadora de
Diana. Esta evidencia acredita la comunicación en el entorno local. Queda por
repetir la prueba con el APK oficial `SIGSE.apk` contra la API de producción.
[Captura del paso 2 en Android](evidencia/prueba-9.1-paso-2-android-2026-12-03.png).

Las capturas revisadas después muestran el folio `SIG-2026-00010` en la web
y en Android, con los mismos datos, foto adjunta e historial de creación y
evidencia. En la web figura como `pendiente` y en ambas vistas solo aparece
la acción «Cancelar». Esto confirma la consulta del mismo registro en ambos
dispositivos. Las capturas originales quedan fuera del repositorio porque
incluyen una foto personal y coordenadas. Después, desde el Panel de Android,
se asignó, inició y finalizó ese mismo folio. Se verificó en la API la
secuencia `pendiente → asignada → en_proceso → finalizada`.

**Videos revisados.** Una segunda ejecución usó el folio `SIG-2026-00012`
con los dispositivos en orden inverso al de la tabla. La cuenta general lo
creó desde Android con foto y ubicación, y el operador lo atendió desde la
PC. El primer video muestra la creación en Android y la consulta en la PC.
En el segundo, alrededor de 1:32, se ve la finalización en el historial de
la PC. Hacia 1:48 se ve el mismo folio como `Finalizada` en Android. La API
también devolvió `finalizada` para el folio.

Los originales se conservan en la carpeta local de evidencias. El video de
creación dura 2:14 y el del cambio de estado, 1:51. Se omiten del repositorio
porque el material muestra coordenadas y la contraseña de la cuenta demo.
Si la revisión exige el orden de la tabla, queda pendiente el video del flujo
que finaliza desde Android y se comprueba en la web.

### 9.2 Persistencia

| Paso | Acción | Resultado esperado |
| --- | --- | --- |
| 1 | Registrar inspección | `201` y fila en MySQL |
| 2 | Reiniciar API (`Ctrl+C` + `npm run dev`) | Servicio vuelve a levantar |
| 3 | Reiniciar MySQL (`docker compose restart db`) | Contenedor saludable |
| 4 | Consultar la inspección | Sigue existiendo con los mismos datos |
| 5 | Verificar evidencia | Archivo sigue en `/uploads` |

**Dueño:** Edson (E4) · **Verifica:** Diana · **Fecha:** ____ · **Estado:** ⬜

### 9.3 Conexión / offline

| Paso | Acción | Resultado esperado |
| --- | --- | --- |
| 1 | Abrir la app con red y cargar el listado | Datos desde API y caché actualizada |
| 2 | Activar modo avión / DevTools Offline | La app **no se cierra** |
| 3 | Navegar al listado | Muestra caché con aviso “Sin conexión” |
| 4 | Intentar crear/editar | Mensaje claro; no se pierde el formulario |
| 5 | Restaurar conexión y refrescar | Datos actualizados, aviso desaparece |

**Dueño:** Diana (D3) · **Verifica:** Edson · **Fecha:** ____ · **Estado:** ⬜

Con el seed cargado, combina una búsqueda con estado, prioridad y categoría.
Con una cuenta de operador, comprueba también «Creadas por mí» y «Asignadas a
mí». Para el paso 5, usa el gesto de recarga o «Actualizar inspecciones».
Guarda una captura de cada paso como `prueba-9.3-paso-N-fecha.png`.

Ejecución local en Chrome con la API y el seed de MySQL, 2 de diciembre de 2026.

1. [Listado cargado con red](evidencia/prueba-9.3-paso-1-2026-12-02.png).
2. [Aplicación abierta después de activar DevTools Offline](evidencia/prueba-9.3-paso-2-2026-12-02.png).
3. [Listado con caché y aviso al volver a la pestaña](evidencia/prueba-9.3-paso-3-2026-12-02.png).
4. [Intento de crear con aviso de conexión](evidencia/prueba-9.3-paso-4-2026-12-02.png).
5. [Listado actualizado con la conexión restaurada](evidencia/prueba-9.3-paso-5-2026-12-02.png).

### 9.4 Recursos móviles

| Recurso | Acción | Resultado esperado | Plataforma |
| --- | --- | --- | --- |
| Cámara | Tomar foto en el formulario | Miniatura y subida correcta | Android |
| Galería | Elegir imagen existente | Se adjunta y sube | Android/Web |
| Geolocalización | Obtener ubicación | Lat/lng y precisión visibles | Android/Web |
| Permisos | Denegar cámara/ubicación | Mensaje explicativo y opción de reintentar | Android |
| Ubicación | Abrir una inspección con y sin coordenadas | El detalle muestra latitud y longitud o indica que faltan | Android/Web |
| Fotos del detalle | Abrir una foto real y ampliar con dos dedos. Abrir una inspección del seed con una foto inexistente | La foto real carga con la sesión activa y admite zoom. La foto inexistente muestra «Foto no disponible» | Android/Web |
| Acelerómetro | Medir inclinación de la señal | Ángulo mostrado y guardado (`tilt_degrees`) | Android |
| Gestos | Pull-to-refresh, swipe, long-press | Acciones funcionan sin errores | Android |
| Animaciones | Abrir detalle / cambiar estado | Transición Hero del título al abrir el detalle y transiciones fluidas al cambiar estado | Todas |

Para D4, abrir desde el listado una inspección del seed y otra creada desde la app. Verificar los datos y el orden del historial. Al solicitar una inspección ajena con una cuenta general, comprobar el mensaje de 403. Para un ID inexistente, comprobar el mensaje de 404. En ambos casos, la flecha superior debe volver al listado.

En Chrome, adjuntar un archivo HEIC desde el formulario y guardar la inspección. Abrirla desde el listado, tocar la miniatura y comprobar que la foto se puede ampliar.

Para A4, con una cuenta de operador abrir la pestaña **Panel**, entrar a una inspección pendiente y asignarla, iniciarla y finalizarla. En cada paso el estado cambia con una animación y el historial agrega el movimiento. Deslizar a la izquierda una tarjeta del panel pide confirmación y la cancela.

**Dueño:** Alonso (A5) · **Verifica:** Edson · **Fecha:** ____ · **Estado:** ⬜

**Registro de A5 (2026-12-03).** No se ejecutó esta matriz. En el entorno de
revisión estaban disponibles macOS y Chrome, pero no un Android físico. Flutter
intentó buscar por red un iPhone registrado, pero la conexión inalámbrica falló
y el teléfono no apareció como dispositivo disponible. El README y la guía de
despliegue aún usan `<DOMINIO>` como marcador; tampoco se encontró una URL pública
verificable ni un APK oficial referenciado en el repositorio. Por ello no se pudieron
probar la web desplegada ni la app Android contra la API de producción. No se
crearon capturas simuladas ni se registraron resultados como aprobados. Esta es
una limitación del entorno; no demuestra un defecto de la app. Para cerrar A5
hace falta conectar un Android físico e indicar o habilitar la URL y el APK
oficiales. Al completar cada fila, guardar evidencia como
`docs/evidencia/prueba-9.4-paso-N-fecha.png` y agregar ejecutor, verificador y
fecha real.

### 9.5 Validaciones y reglas

Ejecución automatizada del **2026-12-03**, sobre `3bda992`. Las solicitudes
HTTP se hicieron con `curl` contra el backend local y MySQL 8.4 con
`schema.sql` y `seed.sql`, en un contenedor separado.

| Caso | Entrada | Resultado esperado | Resultado y evidencia |
| --- | --- | --- | --- |
| V1 Formulario vacío | Sin título ni descripción | Errores en UI, sin enviar | Pasó. El widget mostró los dos errores y contó 0 POST. Un POST directo con `{}` devolvió `422 VALIDATION_ERROR`. |
| V2 Correo inválido | `abc` | Error de validación | Pasó. `POST /auth/register` devolvió `422 VALIDATION_ERROR`. |
| V3 Contraseña débil | `123` | Error de validación | Pasó. `POST /auth/register` devolvió `422 VALIDATION_ERROR`. |
| V4 Rol indebido | Usuario general intenta asignar una pendiente propia | `403` | Pasó. `PATCH /inspections/:id/status` devolvió `403 FORBIDDEN`. |
| V5 Ver inspección ajena | Usuario general pide el detalle de una inspección creada por el operador | `403` | Pasó. `GET /inspections/:id` devolvió `403 FORBIDDEN`. |
| V6 Transición inválida | `pendiente → finalizada` | `422` | Pasó. `422 INVALID_TRANSITION` (T3). |
| V7 Finalización sin resultado | `en_proceso → finalizada` sin `reviewResult` | `422` con mensaje | Pasó. `422 FINALIZATION_REQUIRED_FIELDS` (T6). |
| V8 Condición inválida | `finalCondition: "excelente"` | `422` | Pasó. `422 VALIDATION_ERROR`. |
| V9 Archivo grande | PNG mayor de 8 388 608 bytes | `413` | Pasó. `413 FILE_TOO_LARGE`. |
| V10 Tipo no permitido | Archivo de texto inocuo con extensión `.exe` | `415` | Pasó. `415 UNSUPPORTED_FILE_TYPE`. |
| V11 Token vencido | JWT firmado y expirado | `401` y regreso al login | Pasó. La API devolvió `401 INVALID_TOKEN` y el test de widget verificó por separado el regreso al login y la eliminación del token. |
| V12 API caída | Detener el backend de prueba | La UI avisa y conserva el formulario | Pasó. `curl` devolvió código 7 tras detener el servidor. El widget simuló la conexión rechazada y comprobó que muestra el aviso y conserva el borrador. |

Comprobación adicional de A4. El test de widget verificó que «Finalizar»
permanece deshabilitado mientras falta la condición o el resultado es
demasiado corto, y se habilita al cumplir ambos requisitos.

**Evidencia automatizada.** `npm test` con MySQL pasó **51 pruebas** sin
omisiones. Se ejecutó completo el bloque Bash de [los ejemplos con curl](API.md#9-ejemplos-con-curl)
con una copia nueva del seed. Pasó el login, listado, creación, subida PNG y
finalización. Pasaron **34 pruebas Flutter** de app, validadores, formulario,
sesión y acciones de inspección. Se ejecutaron en una copia temporal donde
se omitió la compilación del códec nativo de HEIC en Windows. Las comprobaciones
de widgets de V1, V11 y V12 usaron respuestas simuladas.

**Dueño:** Diana (D5) · **Verifica:** Alonso · **Fecha de ejecución automatizada:** 2026-12-03

**Firma de quien ejecuta:** Diana Ruth Gutiérrez Márquez · **Firma de quien verifica:** Alonso Herrera Benavides

---

## 3. Matriz de transiciones (API)

Las **14 transiciones** pasaron el 2026-12-03 en el mismo entorno HTTP de 9.5.
Los casos de finalización inválida por estado enviaron un resultado y una
condición válidos para comprobar específicamente el rechazo de la transición.

| # | Estado inicial | Acción | Rol | Esperado | HTTP y dato observado |
| --- | --- | --- | --- | --- | --- |
| T1 | `pendiente` | asignar a operador | operador | `200` → `asignada` | `200 asignada` |
| T2 | `pendiente` | iniciar | operador | `422` | `422 INVALID_TRANSITION` |
| T3 | `pendiente` | finalizar | operador | `422` | `422 INVALID_TRANSITION` |
| T4 | `asignada` | iniciar | operador | `200` → `en_proceso` | `200 en_proceso` |
| T5 | `asignada` | finalizar | operador | `422` | `422 INVALID_TRANSITION` |
| T6 | `en_proceso` | finalizar sin resultado | operador | `422` | `422 FINALIZATION_REQUIRED_FIELDS` |
| T7 | `en_proceso` | finalizar sin condición | operador | `422` | `422 FINALIZATION_REQUIRED_FIELDS` |
| T8 | `en_proceso` | finalizar con ambos | operador | `200` → `finalizada` | `200 finalizada` |
| T9 | `pendiente` | cancelar | dueño | `200` → `cancelada` | `200 cancelada` |
| T10 | `asignada` | cancelar | dueño | `403` | `403 FORBIDDEN` |
| T11 | `asignada` | cancelar | operador | `200` → `cancelada` | `200 cancelada` |
| T12 | `finalizada` | cualquier cambio (se probó cancelar) | operador | `422` | `422 INVALID_TRANSITION` |
| T13 | `cancelada` | cualquier cambio (se probó asignar) | operador | `422` | `422 INVALID_TRANSITION` |
| T14 | `pendiente` | asignar a usuario general | operador | `422` | `422 INVALID_ASSIGNEE` |

---

## 4. Pruebas automatizadas

### Backend

```bash
cd backend
npm test
```

Cobertura mínima esperada:

- `GET /api/health` → 200.
- Validadores de auth (correo, contraseña).
- Regla de finalización (servicio).
- Transiciones válidas/inválidas (servicio).
- Permisos por rol (middleware).
- A1: creación con folio e historial, permisos de listado y edición, transiciones concurrentes,
  finalización, subida/descarga/borrado y conteos. El CI levanta MySQL 8.4 para esta suite.
  En local, configúrala con `TEST_MYSQL_PORT` y `TEST_MYSQL_PASSWORD` apuntando a una
  instancia de pruebas en `127.0.0.1`. La suite crea un esquema temporal y carga el SQL del repo.

### Flutter

```bash
cd app
flutter test
```

Cobertura mínima esperada:

- Validadores de formularios.
- Serialización/deserialización de modelos.
- `ApiException` → mensaje amigable.
- Widget smoke test del login.

### Análisis estático

```bash
cd app && flutter analyze
```

El backend no tiene linter; su verificación es `npm test`.

---

## 5. Pruebas manuales por pantalla

| Pantalla | Casos mínimos |
| --- | --- |
| Login | credenciales válidas, inválidas, campos vacíos, sin red |
| Registro | correo duplicado, contraseña débil, éxito |
| Inicio | carga de conteos, rol usuario vs operador, sin red |
| Listado | paginación, búsqueda, filtros, vacío, error, caché |
| Detalle | datos, mapa, evidencias, historial, permisos |
| Formulario | validaciones, cámara, galería, GPS, acelerómetro, edición |
| Panel operador | asignar, iniciar, finalizar (regla), cancelar |
| Perfil | cambiar nombre, tema, cerrar sesión, limpiar caché |

Para D6, abrir **Perfil** con una cuenta de prueba y comprobar el nombre,
correo y rol. Intentar guardar un nombre de dos caracteres y verificar el
mensaje junto al campo. Guardar un nombre válido y volver a **Inicio** para
comprobar el saludo actualizado en la misma sesión. Elegir **Oscuro**,
cerrar y volver a abrir la app, y comprobar que conserva el tema. Al cerrar
sesión desde **Perfil**, debe aparecer el login con el tema elegido.

---

## 6. Pruebas multiplataforma

| Plataforma | Versión | Responsable | Estado |
| --- | --- | --- | --- |
| Android físico | ____ | Alonso | ⬜ |
| Android emulador | ____ | Diana | ⬜ |
| Web Chrome | ____ | Edson | ⬜ |
| Web Firefox/Edge | ____ | Edson | ⬜ |
| Linux escritorio | ____ | Edson | ⬜ |

---

## 7. Gestión de defectos

1. Detectar → crear Issue con plantilla de bug.
2. Etiquetar `bug` + `area:*` y fijar el campo Priority del tablero.
3. Asignar a responsable del módulo.
4. Corregir en rama `fix/...` + PR.
5. Añadir prueba de regresión.
6. Verificar y cerrar.

**Plantilla mínima:** pasos para reproducir, resultado esperado, resultado actual, evidencia,
entorno (dispositivo/SO/versión), severidad.

---

## 8. Evidencia final

- Carpeta `docs/evidencias/` (capturas) o enlace a video.
- Matriz 9.1–9.5 completa con fechas y firmas.
- Resultados de `npm test` y `flutter test` (captura).
- Checklist de despliegue firmado.
- Enlace a Issues/PRs de bugs encontrados.
