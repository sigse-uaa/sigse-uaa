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
| Desplegado | Pruebas 9.1–9.4 con web + Android |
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
| 9.1 Comunicación entre dispositivos | Capturas y videos del flujo web ↔ Android con la API local | Validada el 2026-12-03 y firmada. |
| 9.2 Persistencia | Reinicio del servidor (2026-12-02) y de la API y MySQL (2026-12-03) en producción | Validada; falta la firma de quien verifica. |
| 9.3 Conexión / offline | Cinco capturas web locales del 2026-12-02 | Validada en Chrome con la API local. |
| 9.4 Recursos móviles | Matriz por recurso con el APK oficial en Android físico y la web pública (2026-12-03) | Ejecutada; falta confirmar la fluidez de las animaciones y las firmas. |
| 9.5 Validaciones y reglas | 12 casos de validación y 14 transiciones (T1–T14) con sus códigos HTTP | Ejecutada localmente el 2026-12-03 y firmada. |

El detalle, la evidencia y el alcance de cada prueba están en su sección.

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
Diana. Esta evidencia acredita la comunicación en el entorno local. El APK oficial `SIGSE.apk`
con la API de producción se probó después en la [prueba 9.4](#94-recursos-móviles).
[Captura del paso 2 en Android](evidencia/prueba-9.1-paso-2-android-2026-12-03.png).

Las capturas revisadas muestran el folio `SIG-2026-00010` en web y Android con los mismos datos,
la foto adjunta y el historial. Desde el Panel de Android se asignó, inició y finalizó ese folio;
la API confirmó `pendiente → asignada → en_proceso → finalizada`. Las capturas originales se
conservan localmente porque incluyen una foto personal y coordenadas.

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

**Dueño:** Edson (E4) · **Verifica:** Diana · **Fecha:** 2026-12-02 y 2026-12-03 · **Estado:** ✅ Validada en producción

**Firma de quien ejecuta:** Edson Leonardo Sánchez Montalvo · **Firma de quien verifica:** pendiente

Se ejecutó en el servidor de producción (https://sigse-uaa.duckdns.org) con cuentas de prueba
temporales, en lugar de `npm run dev` y el compose local. La API y MySQL corren con
`docker-compose.prod.yml`; los datos viven en el volumen `mysql_data` y las fotos en `uploads`.

1. **Reinicio completo del servidor (2026-12-02).** Se registró un usuario, se creó una
   inspección y se le subió una foto. Después se ejecutó `reboot` en el servidor. Al volver, los
   contenedores arrancaron solos, `GET /api/health/db` respondió `database: connected` y la
   inspección y la foto seguían disponibles (descarga `200` con token y `401` sin token).
2. **Reinicio de la API y de MySQL (2026-12-03).** Con una inspección finalizada desde la app
   (formulario con foto, asignación, inicio y finalización), se ejecutó
   `docker compose -f docker-compose.prod.yml restart api db`. Después del reinicio la inspección
   conservó sus datos y su estado, el historial seguía completo y la foto descargada tenía el
   mismo SHA-256 que antes del reinicio.

Al terminar se borraron solo los datos de las cuentas de prueba (inspecciones, fotos y cuentas).
No se tomaron capturas: la comprobación se hizo con peticiones a la API de producción.

### 9.3 Conexión / offline

| Paso | Acción | Resultado esperado |
| --- | --- | --- |
| 1 | Abrir la app con red y cargar el listado | Datos desde API y caché actualizada |
| 2 | Activar modo avión / DevTools Offline | La app **no se cierra** |
| 3 | Navegar al listado | Muestra caché con aviso “Sin conexión” |
| 4 | Intentar crear/editar | Mensaje claro; no se pierde el formulario |
| 5 | Restaurar conexión y refrescar | Datos actualizados, aviso desaparece |

**Dueño:** Diana (D3) · **Verifica:** Edson · **Fecha:** 2026-12-02 · **Estado:** ✅ Validada en Chrome con la API local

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

El 3 de diciembre A5 pasó de Alonso a Diana Ruth para ejecutar la prueba en un
Android físico. Usar el [APK oficial v1.0.0](https://github.com/sigse-uaa/sigse-uaa/releases/tag/v1.0.0)
y la [web pública](https://sigse-uaa.duckdns.org/), ambos con la API de producción.

Registrar una fila por plataforma ejecutada. Anotar la fecha, el modelo y la
versión de Android, o el navegador y su versión. Adjuntar una captura o video
por fila y, cuando corresponda, el folio de la inspección de prueba.

| Recurso | Plataforma | Comprobación | Resultado | Fecha y dispositivo | Evidencia / Issue |
| --- | --- | --- | --- | --- | --- |
| Cámara | Android | Tomar una foto en el formulario, ver la miniatura, guardar y abrir la foto desde el detalle. | Pasó. La foto tomada apareció en el formulario y abrió desde el detalle. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00004`. El detalle mostró la foto y el historial registró «Evidencia agregada». |
| Galería | Android | Elegir una imagen, ver la miniatura, guardar y confirmar que la imagen abre desde el detalle. | Pasó. La imagen seleccionada apareció en el formulario y abrió desde el detalle. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00005` · Historial «Evidencia agregada» y visor abierto. |
| Galería | Web | Elegir una imagen, guardar y confirmar que la imagen abre desde el detalle. | Pasó. La imagen apareció en el formulario y cargó en el detalle guardado. | 2026-12-03 · Samsung SM-S931B, Chrome 158.0.8127.92 | `SIG-2026-00006` · [Imagen cargada](evidencia/prueba-9.4-galeria-web-2026-12-03.png) |
| Geolocalización | Android | Obtener latitud, longitud y precisión. Guardar y verificar las coordenadas al reabrir el folio. | Pasó. El formulario mostró coordenadas y precisión. El detalle volvió a mostrar latitud y longitud después de guardar. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00005` · Comprobación por ADB sin adjuntar las coordenadas. |
| Geolocalización | Web | Permitir ubicación, obtener latitud, longitud y precisión, y verificar las coordenadas guardadas. | Pasó. El navegador obtuvo coordenadas y precisión. El detalle mostró ambas coordenadas después de guardar. | 2026-12-03 · Samsung SM-S931B, Chrome 158.0.8127.92 | `SIG-2026-00006` · Verificación visual sin adjuntar las coordenadas. |
| Permisos | Android | Denegar cámara y ubicación por separado, comprobar el mensaje en cada caso, habilitar el permiso y reintentar. | Pasó. Ambos permisos mostraron un aviso al denegarlos. Tras aceptarlos, la cámara abrió y la ubicación se obtuvo. | 2026-12-03 · Samsung SM-S931B, Android 17 | [Aviso de cámara](evidencia/prueba-9.4-permiso-camara-android-2026-12-03.png) · Aviso de ubicación comprobado por ADB. |
| Mapa | Android y web | El mapa se retiró del alcance el 27 de noviembre. | No aplica | — | — |
| Acelerómetro | Android | Medir la inclinación, capturar el ángulo, guardar y comprobar `tiltDegrees` al consultar el folio. | Pasó. Se capturaron 89.02° y el detalle mostró el mismo valor al reabrir la inspección. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00004` · [Medición en el formulario](evidencia/prueba-9.4-inclinacion-android-2026-12-03.png) |
| Gestos | Android | Actualizar tirando del listado, deslizar una tarjeta en el Panel de operador y mantener presionada una miniatura para ampliarla. | Pasó. Tirar del listado activó la actualización, mantener presionada la miniatura abrió el visor y deslizar en el Panel pidió confirmación. Al confirmar, el folio de prueba quedó cancelado. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00004` · [Actualización](evidencia/prueba-9.4-actualizar-android-2026-12-03.png) · [Confirmación al deslizar](evidencia/prueba-9.4-deslizar-android-2026-12-03.png) |
| Animaciones | Android | Abrir el detalle y cambiar el estado como operador. Verificar que las transiciones sean fluidas. | Abrió el detalle y pasó de en proceso a finalizada sin errores. El historial registró la transición. La captura acredita el estado final observado. | 2026-12-03 · Samsung SM-S931B, Android 17 | `SIG-2026-00006` · [Estado finalizado](evidencia/prueba-9.4-finalizacion-android-2026-12-03.png) |
| Animaciones | Web | Abrir el detalle y cambiar el estado como operador. Verificar que las transiciones sean fluidas. | Abrió el detalle y pasó de pendiente a asignada y luego a en proceso sin errores. La captura acredita el estado final observado. | 2026-12-03 · Samsung SM-S931B, Chrome 158.0.8127.92 | `SIG-2026-00006` · [Estado en proceso](evidencia/prueba-9.4-estado-web-2026-12-03.png) |

**Comprobación del despliegue (2026-12-03, Windows).** Se verificó que el Release
v1.0.0 incluye `SIGSE.apk`, que la web y `main.dart.js` responden HTTP `200` y que
`GET /api/health/db` responde HTTP `200` con `database: connected`. Estas consultas
comprueban disponibilidad. Los flujos del formulario siguen pendientes.

**Instalación y arranque en Android físico.** En un Samsung SM-S931B con Android
17, se reemplazó la instalación principal porque sus firmas eran incompatibles
con las del Release. Se instaló `SIGSE.apk` v1.0.0, se comprobó que el SHA-256
del APK instalado coincide con el publicado y se confirmó el arranque en primer
plano mediante ADB. La copia D5 permanece instalada. Se inició sesión con una
cuenta general y se abrió el formulario de nueva inspección en el APK oficial.

Para cada fallo, registrar un Issue con plataforma, versión, pasos, resultado
esperado, resultado observado y evidencia. Si la app se cierra o el fallo impide
el flujo principal, corregirlo y repetir la prueba antes de la entrega.

**Ejecuta:** Diana Ruth Gutiérrez Márquez · **Verifica:** Edson Leonardo Sánchez Montalvo

**Firma de quien ejecuta:** pendiente · **Firma de quien verifica:** pendiente

Durante los flujos ejecutados no se observaron cierres de la app ni bloqueos
del flujo principal. Las capturas de estado documentan el resultado de las
transiciones en producción. Como referencia complementaria, los videos locales
de la [prueba 9.1](#91-comunicación-entre-dispositivos) duran 2:14 (creación) y
1:51 (cambio de estado). Corresponden al entorno local. Queda pendiente la
verificación visual de la fluidez en el APK oficial y la web pública.

#### Comprobaciones complementarias de D4 y A4

| Recurso | Acción | Resultado esperado | Plataforma |
| --- | --- | --- | --- |
| Ubicación | Abrir una inspección con y sin coordenadas | El detalle muestra latitud y longitud o indica que faltan | Android/Web |
| Fotos del detalle | Abrir una foto real y ampliar con dos dedos. Abrir una inspección del seed con una foto inexistente | La foto real carga con la sesión activa y admite zoom. La foto inexistente muestra «Foto no disponible» | Android/Web |

Para D4, abrir desde el listado una inspección del seed y otra creada desde la app. Verificar los datos y el orden del historial. Al solicitar una inspección ajena con una cuenta general, comprobar el mensaje de 403. Para un ID inexistente, comprobar el mensaje de 404. En ambos casos, la flecha superior debe volver al listado.

En Chrome, adjuntar un archivo HEIC desde el formulario y guardar la inspección. Abrirla desde el listado, tocar la miniatura y comprobar que la foto se puede ampliar.

Para A4, con una cuenta de operador abrir la pestaña **Panel**, entrar a una inspección pendiente y asignarla, iniciarla y finalizarla. En cada paso el estado cambia con una animación y el historial agrega el movimiento. Deslizar a la izquierda una tarjeta del panel pide confirmación y la cancela.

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
| Detalle | datos, ubicación, evidencias, historial, permisos |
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
| Linux escritorio | Release v1.0.0 | Edson | Disponible; registrar ejecución manual si se requiere |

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
