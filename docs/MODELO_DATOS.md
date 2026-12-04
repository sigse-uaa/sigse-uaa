# Modelo de datos — SIGSE

Motor: **MySQL 8** · InnoDB · `utf8mb4_unicode_ci` · fechas en UTC.

---

## 1. Diagrama entidad-relación

```mermaid
erDiagram
  USERS ||--o{ INSPECTIONS : "crea"
  USERS |o--o{ INSPECTIONS : "atiende (assigned_to)"
  USERS ||--o{ EVIDENCES : "sube"
  USERS ||--o{ INSPECTION_HISTORY : "modifica"
  CATEGORIES ||--o{ INSPECTIONS : "clasifica"
  INSPECTIONS ||--o{ EVIDENCES : "tiene"
  INSPECTIONS ||--o{ INSPECTION_HISTORY : "registra"

  USERS {
    BIGINT id PK
    VARCHAR name
    VARCHAR email UK
    VARCHAR password_hash
    ENUM role "usuario | operador"
    BOOLEAN is_active
    TIMESTAMP created_at
    TIMESTAMP updated_at
  }

  CATEGORIES {
    INT id PK
    VARCHAR name UK
    VARCHAR description
    VARCHAR color
    VARCHAR icon
    BOOLEAN is_active
    TIMESTAMP created_at
    TIMESTAMP updated_at
  }

  INSPECTIONS {
    BIGINT id PK
    VARCHAR folio UK
    VARCHAR title
    TEXT description
    INT category_id FK
    BIGINT created_by FK
    BIGINT assigned_to FK "nullable"
    ENUM status
    ENUM priority
    VARCHAR building
    VARCHAR area
    VARCHAR reference
    DECIMAL latitude
    DECIMAL longitude
    DECIMAL tilt_degrees
    TEXT review_result "nullable"
    ENUM final_condition "nullable"
    TIMESTAMP assigned_at
    TIMESTAMP started_at
    TIMESTAMP finished_at
    TIMESTAMP cancelled_at
    TIMESTAMP created_at
    TIMESTAMP updated_at
  }

  EVIDENCES {
    BIGINT id PK
    BIGINT inspection_id FK
    BIGINT uploaded_by FK
    ENUM type "foto | documento"
    VARCHAR file_path
    VARCHAR original_name
    VARCHAR mime_type
    INT size_bytes
    VARCHAR description
    TIMESTAMP created_at
  }

  INSPECTION_HISTORY {
    BIGINT id PK
    BIGINT inspection_id FK
    BIGINT changed_by FK
    VARCHAR action
    ENUM previous_status "nullable"
    ENUM new_status "nullable"
    TEXT comment
    TIMESTAMP created_at
  }
```

---

## 2. Diccionario de tablas

### 2.1 `users`

| Columna | Tipo | Restricciones | Descripción |
| --- | --- | --- | --- |
| `id` | BIGINT UNSIGNED | PK, AUTO_INCREMENT | Identificador |
| `name` | VARCHAR(120) | NOT NULL | Nombre completo |
| `email` | VARCHAR(150) | NOT NULL, UNIQUE | Correo de la cuenta. La API valida su formato y lo normaliza a minúsculas. |
| `password_hash` | VARCHAR(255) | NOT NULL | bcrypt (nunca texto plano) |
| `role` | ENUM | NOT NULL, default `usuario` | `usuario` o `operador` |
| `is_active` | BOOLEAN | NOT NULL, default 1 | Baja lógica |
| `created_at` | TIMESTAMP | default CURRENT_TIMESTAMP | Alta |
| `updated_at` | TIMESTAMP | ON UPDATE | Última modificación |

### 2.2 `categories`

| Columna | Tipo | Restricciones | Descripción |
| --- | --- | --- | --- |
| `id` | INT UNSIGNED | PK, AUTO_INCREMENT | Identificador |
| `name` | VARCHAR(100) | NOT NULL, UNIQUE | Nombre de la categoría |
| `description` | VARCHAR(255) | NULL | Descripción |
| `color` | CHAR(7) | NULL | Color hex para UI (`#RRGGBB`) |
| `icon` | VARCHAR(50) | NULL | Nombre de icono Material |
| `is_active` | BOOLEAN | NOT NULL, default 1 | Disponible para nuevas inspecciones |
| `created_at`, `updated_at` | TIMESTAMP | | Auditoría |

Categorías iniciales (seed): `Evacuación`, `Rutas de circulación`, `Equipo contra incendio`,
`Seguridad` e `Informativa`.

### 2.3 `inspections` (registro principal)

| Columna | Tipo | Restricciones | Descripción |
| --- | --- | --- | --- |
| `id` | BIGINT UNSIGNED | PK, AUTO_INCREMENT | Identificador |
| `folio` | VARCHAR(24) | NULL, UNIQUE | Se genera con el año UTC y el ID dentro de la transacción de creación. Ejemplo: `SIG-2026-00001`. |
| `title` | VARCHAR(150) | NOT NULL | Resumen del hallazgo |
| `description` | TEXT | NOT NULL | Observaciones del usuario |
| `category_id` | INT UNSIGNED | FK `categories.id`, NOT NULL | Clasificación |
| `created_by` | BIGINT UNSIGNED | FK `users.id`, NOT NULL | Usuario que reporta |
| `assigned_to` | BIGINT UNSIGNED | FK `users.id`, NULL | Operador asignado |
| `status` | ENUM | NOT NULL, default `pendiente` | Estado actual |
| `priority` | ENUM | NOT NULL, default `media` | `baja`, `media`, `alta` |
| `building` | VARCHAR(120) | NULL | Edificio |
| `area` | VARCHAR(120) | NULL | Área/zona |
| `reference` | VARCHAR(255) | NULL | Referencia textual |
| `latitude` | DECIMAL(10,7) | NULL, CHECK | −90 a 90 |
| `longitude` | DECIMAL(10,7) | NULL, CHECK | −180 a 180 |
| `tilt_degrees` | DECIMAL(5,2) | NULL | Inclinación medida con acelerómetro |
| `review_result` | TEXT | NULL | Resultado de la revisión (obligatorio al finalizar) |
| `final_condition` | ENUM | NULL | `buena`, `regular`, `mala`, `reemplazada` |
| `assigned_at` | TIMESTAMP | NULL | Hito de asignación |
| `started_at` | TIMESTAMP | NULL | Inicio de atención |
| `finished_at` | TIMESTAMP | NULL | Finalización |
| `cancelled_at` | TIMESTAMP | NULL | Cancelación |
| `created_at`, `updated_at` | TIMESTAMP | | Auditoría |

**Restricciones clave:**

```sql
CONSTRAINT chk_finalizacion CHECK (
  status <> 'finalizada'
  OR (review_result IS NOT NULL AND final_condition IS NOT NULL)
)
```

MySQL exige que ambos campos estén presentes. El backend también exige un
resultado de al menos 10 caracteres después de recortar los extremos y una
condición del catálogo.

### 2.4 `evidences`

| Columna | Tipo | Restricciones | Descripción |
| --- | --- | --- | --- |
| `id` | BIGINT UNSIGNED | PK, AUTO_INCREMENT | Identificador |
| `inspection_id` | BIGINT UNSIGNED | FK, ON DELETE CASCADE | Inspección |
| `uploaded_by` | BIGINT UNSIGNED | FK `users.id` | Autor de la carga |
| `type` | ENUM | `foto` / `documento` | Tipo |
| `file_path` | VARCHAR(500) | NOT NULL | Ruta relativa `/uploads/...` |
| `original_name` | VARCHAR(255) | NOT NULL | Nombre original |
| `mime_type` | VARCHAR(100) | NOT NULL | MIME validado |
| `size_bytes` | INT UNSIGNED | NOT NULL | Tamaño |
| `description` | VARCHAR(255) | NULL | Nota |
| `created_at` | TIMESTAMP | | Alta |

### 2.5 `inspection_history`

| Columna | Tipo | Restricciones | Descripción |
| --- | --- | --- | --- |
| `id` | BIGINT UNSIGNED | PK, AUTO_INCREMENT | Identificador |
| `inspection_id` | BIGINT UNSIGNED | FK, ON DELETE CASCADE | Inspección |
| `changed_by` | BIGINT UNSIGNED | FK `users.id` | Actor |
| `action` | VARCHAR(40) | NOT NULL | `creacion`, `actualizacion`, `asignacion`, `cambio_estado`, `evidencia`, `cancelacion`, `finalizacion` |
| `previous_status` | ENUM | NULL | Estado anterior |
| `new_status` | ENUM | NULL | Estado nuevo |
| `comment` | TEXT | NULL | Motivo/nota |
| `created_at` | TIMESTAMP | | Fecha |

La aplicación solo agrega filas a `inspection_history`. Las lee en orden
ascendente de ID. El esquema conserva el borrado en cascada si se elimina
la inspección directamente en MySQL.

---

## 3. Estados y transiciones

| Estado | Significado | Quién entra |
| --- | --- | --- |
| `pendiente` | Reportada, sin responsable | Usuario al crear |
| `asignada` | Operador asignado, aún sin iniciar | Operador |
| `en_proceso` | Atención iniciada | Operador |
| `finalizada` | Cerrada con resultado y condición | Operador (regla) |
| `cancelada` | Descartada | Dueño (si pendiente) u operador |

```text
pendiente  → asignada   → en_proceso → finalizada
    │            │            │
    └────────────┴────────────┴──→ cancelada
```

| Transición | Rol permitido | Condiciones |
| --- | --- | --- |
| `pendiente → asignada` | operador | `assigned_to` válido (operador activo) |
| `asignada → en_proceso` | operador | Debe existir asignado |
| `en_proceso → finalizada` | operador | `review_result` ≥ 10 caracteres y `final_condition` válida |
| `pendiente → cancelada` | dueño u operador | Sin restricciones adicionales |
| `asignada → cancelada` | operador | — |
| `en_proceso → cancelada` | operador | — |
| Transición fuera de la tabla | operador | `422 INVALID_TRANSITION` |

La API valida permisos antes de la transición. Un usuario general que intente
cambiar una inspección ajena, o realizar una acción distinta de cancelar una
pendiente propia, recibe `403 FORBIDDEN`. Cada transición válida actualiza la
fecha del hito y el estado, y agrega una fila al historial en la misma transacción.

---

## 4. Roles y permisos

| Acción | Usuario | Operador | Notas |
| --- | :---: | :---: | --- |
| Registrarse / login | ✅ | ✅ | Registro siempre crea `usuario` |
| Ver sus inspecciones | ✅ | ✅ | Filtro por `created_by` |
| Ver todas las inspecciones | ❌ | ✅ | — |
| Crear inspección | ✅ | ✅ | Queda como dueño |
| Editar inspección | ✅ solo si `pendiente` y es dueño | ✅ en estados no terminales | Campos acotados |
| Cancelar | ✅ solo si `pendiente` y es dueño | ✅ en estados no terminales | — |
| Asignar / iniciar / finalizar | ❌ | ✅ | Regla de negocio |
| Subir evidencia | ✅ dueño | ✅ | No en canceladas |
| Administrar categorías | ❌ | ✅ | Baja lógica |
| Ver o editar su perfil | ✅ | ✅ | La API permite editar el nombre y cambiar la contraseña |
| Listar usuarios activos | ❌ | ✅ | Filtros por rol, nombre o correo |
| Crear operadores | ❌ | ✅ | Evita escalada de privilegios |
| Ver historial | ✅ dueño | ✅ | — |

Los permisos se comprueban en el backend; ocultar botones en Flutter es solo UX.

---

## 5. Índices y rendimiento

```sql
-- Nombres reales de database/schema.sql. Los fk_* son los índices que respaldan cada llave foránea.
UNIQUE uq_users_email (email)
UNIQUE uq_categories_name (name)
UNIQUE uq_inspections_folio (folio)
INDEX idx_inspections_status (status)
INDEX idx_inspections_created_at (created_at)
INDEX fk_inspections_category (category_id)
INDEX fk_inspections_created_by (created_by)
INDEX fk_inspections_assigned_to (assigned_to)
INDEX idx_history_inspection (inspection_id, created_at)
INDEX fk_history_users (changed_by)
INDEX fk_evidences_inspection (inspection_id)
INDEX fk_evidences_users (uploaded_by)
```

- Listados paginados (`LIMIT/OFFSET`). Por defecto, orden descendente por
  `created_at` y por ID para desempatar. También se puede ordenar por fecha de
  modificación o prioridad.
- Búsqueda con `LIKE` sobre `title`, `folio`, `description`, `building`, `reference`.
- Para volúmenes grandes, migrar búsqueda a `FULLTEXT`; no es necesario para la demo.

---

## 6. Datos de ejemplo (seed)

- 5 categorías temáticas.
- 3 usuarios: `operador1` (id 1), `operador2` (id 2) y `usuario` (id 3, usuario general).
- 6 inspecciones en todos los estados, con edificio, área y coordenadas aproximadas dentro de
  Ciudad Universitaria (ficticias, para probar la ubicación en el detalle).
- Evidencias de ejemplo con rutas placeholder (los archivos reales se suben en la demo).
- Historial coherente con cada estado.

Credenciales demo en `README.md`. **Cambiarlas antes de publicar.**

---

## 7. Reglas de integridad adicionales

- `email` único y normalizado a minúsculas.
- No se puede asignar a un usuario inactivo ni a un `usuario` general.
- La API rechaza las ediciones a inspecciones `finalizada` o `cancelada`.
- `DELETE /categories/:id` desactiva la categoría (`is_active = 0`), tenga o no
  inspecciones. El historial conserva su referencia.
- La API carece de una ruta para borrar usuarios. `users.is_active` admite la baja
  lógica y las claves foráneas protegen los usuarios referenciados.
- Las evidencias se pueden agregar en cualquier estado salvo `cancelada` (también en `finalizada`,
  para adjuntar la foto del resultado). El backend responde `422 INSPECTION_CANCELLED`.
- `final_condition` es un catálogo cerrado; el backend rechaza otros valores.
- `tilt_degrees` se guarda entre −90 y 90; valor informativo, no bloquea la creación.

---

## 8. Consultas de verificación

```sql
-- Debe fallar: finalizar sin resultado/condición
UPDATE inspections SET status = 'finalizada' WHERE id = 1;

-- Debe funcionar: finalizar con ambos campos
UPDATE inspections
SET status = 'finalizada',
    review_result = 'Señal reemplazada y verificada',
    final_condition = 'reemplazada',
    finished_at = NOW()
WHERE id = 1;

-- Historial de una inspección
SELECT action, previous_status, new_status, comment, created_at
FROM inspection_history WHERE inspection_id = 1 ORDER BY created_at;

-- Conteo por estado
SELECT status, COUNT(*) FROM inspections GROUP BY status;
```
