# Base de datos de Michi

Esquema de las tablas `lechitas_*` en Supabase (proyecto "proyectos", schema `public`), sacado de la base el 30 dic 2026. Son 24 tablas.

Reglas que sigue todo el esquema:
- Todo lo del bebé cuelga de `bebe_id` (nada fijo a Michi).
- Ids UUID y fechas con zona horaria (`timestamptz`); la zona del bebé está en `bebes.zona_horaria`.
- Las apps no tocan las tablas directo: pasan por funciones `SECURITY DEFINER` (`lechitas_*`) que piden la clave del servidor. Nunca la service_role en las apps.
- `PK` clave primaria, `FK` clave foránea. Cada línea entre tablas se lee "una a muchas".

Los diagramas se ven en GitHub (Mermaid).

## 1. Cuentas, familia y acceso

Quién entra y a qué bebé. El login es propio (no Supabase Auth): usuario y contraseña, passkeys con Face ID y sesiones con token. `miembros` une usuarios con bebés (hoy, Nico y Fernanda con Michi).

```mermaid
erDiagram
  bebes ||--o{ miembros : "bebe_id"
  usuarios ||--o{ miembros : "usuario_id"
  usuarios ||--o{ sesiones : "usuario_id"
  usuarios ||--o{ passkeys : "usuario_id"
  usuarios ||--o{ desafios : "usuario_id"
  bebes ||--o{ altas : "bebe_id"
  usuarios {
    uuid id PK
    text usuario
    text nombre
    text password_hash
    text webauthn_id
    timestamptz created_at
  }
  bebes {
    uuid id PK
    text nombre
    date nacimiento
    int meta_ml
    text zona_horaria
    timestamptz created_at
    numeric aviso_tomas_horas
    int aviso_turno
    int limite_pantalla
    int resumen_hora
  }
  miembros {
    uuid bebe_id PK,FK
    uuid usuario_id PK,FK
  }
  sesiones {
    uuid id PK
    uuid usuario_id FK
    text token_hash
    text metodo
    text dispositivo
    text ip
    timestamptz created_at
    timestamptz ultimo_uso
    timestamptz expira
  }
  passkeys {
    text id PK
    uuid usuario_id FK
    text public_key
    bigint contador
    text_arr transports
    text nombre
    timestamptz created_at
    timestamptz ultimo_uso
  }
  desafios {
    uuid id PK
    text challenge
    text tipo
    uuid usuario_id FK
    timestamptz expira
  }
  intentos {
    text usuario PK
    int fallos
    timestamptz bloqueado_hasta
    timestamptz updated_at
  }
  altas {
    text token_hash PK
    uuid bebe_id FK
    text nombre
    timestamptz expira
    timestamptz usado_en
  }
```

## 2. Registro del día

Lo que se anota a diario. `registrado_por` es quien lo anotó; `hecho_por` o `hecho_por_nombre` es quien lo hizo (solo uno de los dos, o ninguno si fue quien anotó).

```mermaid
erDiagram
  bebes ||--o{ tomas : "bebe_id"
  usuarios ||--o{ tomas : "registrado_por"
  usuarios ||--o{ tomas : "hecho_por"
  bebes ||--o{ panales : "bebe_id"
  usuarios ||--o{ panales : "registrado_por"
  usuarios ||--o{ panales : "hecho_por"
  bebes ||--o{ suenos : "bebe_id"
  usuarios ||--o{ suenos : "registrado_por"
  usuarios ||--o{ suenos : "hecho_por"
  bebes ||--o{ actividades : "bebe_id"
  usuarios ||--o{ actividades : "registrado_por"
  bebes ||--o{ suplementos : "bebe_id"
  suplementos ||--o{ dosis : "suplemento_id"
  usuarios ||--o{ dosis : "dado_por"
  tomas {
    uuid id PK
    uuid bebe_id FK
    timestamptz tomada_en
    int ml
    bool aprox
    uuid registrado_por FK
    timestamptz created_at
    timestamptz updated_at
    uuid hecho_por FK
    text hecho_por_nombre
  }
  panales {
    uuid id PK
    uuid bebe_id FK
    timestamptz cambiado_en
    text tipo
    uuid registrado_por FK
    timestamptz created_at
    text consistencia
    text color
    bool mucosidad
    uuid hecho_por FK
    text hecho_por_nombre
  }
  suenos {
    uuid id PK
    uuid bebe_id FK
    timestamptz inicio
    timestamptz fin
    uuid registrado_por FK
    timestamptz created_at
    uuid hecho_por FK
    text hecho_por_nombre
  }
  actividades {
    uuid id PK
    uuid bebe_id FK
    text tipo
    timestamptz inicio
    timestamptz fin
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  suplementos {
    uuid id PK
    uuid bebe_id FK
    text nombre
    text dosis
    time hora_aviso
    time hora_limite
    bool activo
    timestamptz created_at
  }
  dosis {
    uuid suplemento_id PK,FK
    date dia PK
    timestamptz dado_en
    uuid dado_por FK
  }
```

## 3. Salud, hitos y diario

Crecimiento, vacunas (las del calendario por `codigo`, las complementarias aparte), exámenes, citas, hitos, diario y bolso.

```mermaid
erDiagram
  bebes ||--o{ mediciones : "bebe_id"
  bebes ||--o{ vacunas : "bebe_id"
  bebes ||--o{ vacunas_extra : "bebe_id"
  bebes ||--o{ examenes : "bebe_id"
  bebes ||--o{ citas : "bebe_id"
  bebes ||--o{ hitos : "bebe_id"
  bebes ||--o{ diario : "bebe_id"
  bebes ||--o{ bolso : "bebe_id"
  mediciones {
    uuid id PK
    uuid bebe_id FK
    date fecha
    int peso_g
    numeric talla_cm
    numeric cabeza_cm
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  vacunas {
    uuid bebe_id PK,FK
    text codigo PK
    date puesta_en
    text nota
    uuid registrado_por FK
  }
  vacunas_extra {
    uuid id PK
    uuid bebe_id FK
    text nombre
    text dosis
    date fecha
    bool puesta
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  examenes {
    uuid id PK
    uuid bebe_id FK
    text nombre
    date fecha
    bool realizado
    text resultado
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  citas {
    uuid id PK
    uuid bebe_id FK
    timestamptz fecha_hora
    text titulo
    text lugar
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  hitos {
    uuid id PK
    uuid bebe_id FK
    date fecha
    text titulo
    text nota
    uuid registrado_por FK
    timestamptz created_at
  }
  diario {
    uuid id PK
    uuid bebe_id FK
    date fecha
    time hora
    text_arr etiquetas
    text que_paso
    text que_funciono
    uuid registrado_por FK
    timestamptz created_at
  }
  bolso {
    uuid id PK
    uuid bebe_id FK
    text texto
    int orden
    bool marcado
    uuid marcado_por FK
    timestamptz marcado_en
    timestamptz created_at
  }
```

## 4. Avisos

Suscripciones web push por usuario y las claves de avisos ya enviados (para no repetir; se borran a los 3 días). Los avisos los arma `lechitas_avisos_pendientes`, que pg_cron llama cada 5 minutos.

```mermaid
erDiagram
  usuarios ||--o{ push : "usuario_id"
  push {
    text endpoint PK
    uuid usuario_id FK
    text p256dh
    text auth
    text dispositivo
    timestamptz created_at
  }
  avisos_enviados {
    text clave PK
    timestamptz enviado_en
  }
```

## Tablas y para qué sirven

| Tabla | Para qué |
| --- | --- |
| `lechitas_actividades` | Juegos y actividades (tipo, inicio, fin) |
| `lechitas_altas` | Invitaciones de un solo uso para sumar a alguien a un bebé |
| `lechitas_avisos_enviados` | Claves de avisos ya enviados |
| `lechitas_bebes` | Cada bebé y su configuración (meta, zona horaria, avisos, límite de pantalla, hora del resumen) |
| `lechitas_bolso` | Lista del bolso con marcado |
| `lechitas_citas` | Controles y horas médicas |
| `lechitas_desafios` | Desafíos temporales para registrar o usar una passkey |
| `lechitas_diario` | Diario (qué pasó, qué funcionó, etiquetas) |
| `lechitas_dosis` | Dosis dada por día de cada suplemento |
| `lechitas_examenes` | Exámenes pedidos o realizados |
| `lechitas_hitos` | Hitos (solo texto) |
| `lechitas_intentos` | Intentos fallidos de entrar y bloqueo temporal |
| `lechitas_mediciones` | Peso, talla y perímetro de cabeza |
| `lechitas_miembros` | Qué usuarios ven qué bebés |
| `lechitas_panales` | Pañales (pipí/caca, consistencia, color, mucosidad) |
| `lechitas_passkeys` | Llaves de Face ID / Touch ID |
| `lechitas_push` | Suscripciones de avisos web push |
| `lechitas_sesiones` | Sesiones abiertas por dispositivo (token cifrado, método, expiración) |
| `lechitas_suenos` | Sueños (inicio, fin; sin fin = durmiendo) |
| `lechitas_suplementos` | Suplementos como BioGaia (dosis, hora de aviso y límite) |
| `lechitas_tomas` | Tomas de leche (ml, aprox, hora) |
| `lechitas_usuarios` | Cuentas (usuario, nombre, contraseña cifrada) |
| `lechitas_vacunas` | Vacunas del calendario puestas (por código) |
| `lechitas_vacunas_extra` | Vacunas complementarias |

## Migrar a otro Postgres

El esquema completo, tal como está en la base, queda en `lechitas/supabase/esquema_completo.sql`: tablas, claves, índices, RLS, las 97 funciones, el trigger, los permisos y el cron (comentado). No lleva datos ni secretos. Se probó restaurándolo en un Postgres 16 vacío: crea las 26 tablas y las 97 funciones sin errores.

Pasos:
1. En la base nueva, crear los roles `anon`, `authenticated` y `service_role` (o quitar sus grants del archivo) y correr `esquema_completo.sql`.
2. Copiar los datos desde Supabase con `pg_dump --data-only --schema=public --schema=private` usando la cadena de conexión del proyecto. **Incluye `private.lechitas_config`**: ahí está lo que valida la clave del servidor; sin eso la API no puede entrar.
3. Programar el aviso cada 5 minutos: con `pg_cron` y `pg_net` (bloque al final del archivo, poniendo el `CRON_SECRET`), o con el Cron de Vercel u otro programador que haga POST a `/api/cron/avisos`.
4. Cambiar la conexión en las variables de Vercel. Las apps no cambian: le hablan a la API, no a la base.

Si cambias el esquema en Supabase, vuelve a generar este archivo para que no quede atrás.
