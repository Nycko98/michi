# Migración de Michi a apps nativas (iOS + Android)

Guía de traspaso para seguir la migración en otra sesión (Claude Code en el Mac o en la nube).
Léela completa antes de tocar código. Estado al 28 de diciembre de 2026.

## Objetivo

- Reemplazar la web app (PWA en Vercel) por **apps nativas**: **SwiftUI** en iOS y **Kotlin + Jetpack Compose** en Android.
- La razón es aprovechar lo nativo: widgets, Siri/Atajos, Live Activities (cronómetro de sueño o juego en la pantalla bloqueada), push nativo, Face ID y modo offline.
- **El backend no se reescribe.** Las apps nativas consumen las mismas rutas `/api/*` de Next.js en Vercel, que llaman a Supabase. La web sigue funcionando en paralelo durante la migración.
- Meta final: **publicar en la App Store y venderla a otras familias**. Hoy la usan solo Nico y Fernanda.
- **Primera versión (v1): solo iOS y solo la familia**, por TestFlight. Ver "Reglas y alcance de la v1" más abajo.
- **Android va después**, solo si otras familias pagan y se quedan. Se hará en Kotlin + Compose copiando la misma estructura.

## Reglas y alcance de la v1 (acordado con Nico el 15 dic 2026)

Fuente: documento "Michi iOS: contexto para Claude". Estas reglas mandan sobre el resto de esta guía.

### Cómo trabajamos
- Al principio Claude guiaba y Nico escribía el código. Desde el 28 dic, Claude aplica los cambios en la carpeta del Mac y Nico compila, prueba y hace el commit.
- Claude no puede compilar: todo cambio se da por bueno solo cuando Nico lo corre en Xcode.
- **Antes de cambiar el esquema de la base o el login**, Claude muestra la propuesta y espera el visto bueno de Nico.
- **El rediseño de tablas para varias familias viene después de la v1.** No empezarlo antes.

### Las 4 reglas (para no rehacer la app cuando cambien las tablas)
1. **Aislar los datos.** Las vistas y el `Modelo` hablan con un protocolo (p. ej. `RepositorioTomas`), nunca directo con la API concreta ni con Supabase.
   - Estado al 16 dic: ✅ cumplida.
2. **Nada de la bebé fijo en el código.** Siempre un `bebeId`; el nombre y la meta (hoy 600 ml) vienen de los datos.
   - Estado: ✅ (16 dic).
3. **UUID y fechas con zona horaria.** UUID generados en el cliente, fechas ISO 8601 UTC, el día según `zona_horaria`.
   - Estado: ✅.
4. **Nunca la service_role key en la app.**
   - Estado: ✅. La app no tiene ninguna clave de Supabase: solo habla con Vercel con su token Bearer.

### Alcance de la v1
- Iniciar sesión, registrar una toma, ver el total del día y sincronizar entre dos teléfonos.
- Ya hecho: login, tomas, total, sondeo de 15 s, widget, pestañas y la pantalla Hoy.
- La pestaña se sigue llamando **Tomas** (decisión de Nico).
- Todo lo demás era **v1.1 o posterior**. Al 28 dic ya están hechas todas las pantallas y Face ID; faltan push nativo y anotar sin conexión.
- Hitos: **solo texto**, sin fotos ni videos.

### Después de la v1 (en este orden)
1. Rediseñar las tablas para varias familias: familias, miembros, invitaciones y bebés, con RLS por familia.
2. Mover Michi a un proyecto Supabase propio, separado de las otras apps.
3. Abrir el registro de usuarios y definir cómo se recupera una cuenta.
4. Borrar la cuenta desde la app (Apple lo exige), exportar datos y consentimiento de los padres.
5. Activar Supabase Pro y probar un mes con 10 a 20 familias por TestFlight.
6. Agregar el cobro y publicar en la App Store.
7. Android, si la gente paga y se queda.

## Estructura del repo

```
michi/
├── lechitas/          ← web + backend (Next.js 16, TS, Tailwind v4). Desplegado en https://lechitas.vercel.app
│   ├── src/domain/toma.ts              ← lógica pura: tipos, zona horaria, reportes, pañales, sueño, juegos… (FUENTE DE VERDAD de las reglas)
│   ├── src/application/ports.ts        ← interfaces de repositorio (lista de todas las operaciones)
│   ├── src/application/use-lechitas.ts ← hook con el estado de la app (sondeo 15 s, optimistic updates)
│   ├── src/infrastructure/http-lechitas.ts ← cliente HTTP: TODAS las rutas, cuerpos y formas de respuesta (Fila*)
│   ├── src/server/                     ← solo servidor: db.ts (rpc), sesion.ts (auth), push.ts, validar.ts
│   ├── src/app/api/                    ← route handlers (backend)
│   ├── src/features/lechitas/          ← UI web por pestaña (referencia visual para las pantallas nativas)
│   └── supabase/migrations/            ← resúmenes de migraciones (el cuerpo real está aplicado en Supabase)
├── ios/               ← app nativa iOS (EN CONSTRUCCIÓN, ver abajo)
└── MIGRACION_NATIVA.md
```

Arquitectura web: hexagonal (domain / application / infrastructure / server / features). En nativo se mantiene la misma idea: **Modelos + reglas del día** (dominio), **API** (adaptador HTTP), **Modelo observable** (estado) y **Vistas**.

## Cómo funciona el backend (lo que las apps deben respetar)

- **Supabase** (proyecto "proyectos", `soanylkildlcqgqrgfph`): todas las tablas `lechitas_*` tienen RLS sin políticas. **Nunca** se accede directo desde el cliente. Todo pasa por funciones `SECURITY DEFINER` `public.lechitas_*(p_clave, …)`, que solo llama el servidor de Vercel con `LECHITAS_SERVER_KEY`. Las apps nativas **solo hablan con Vercel**.
- **Auth propia**: usuario y contraseña (bcrypt, bloqueo de 15 min tras 5 intentos) más passkeys WebAuthn en la web. Sesiones de 90 días.
  - Web: cookie httpOnly `lechitas_sesion`.
  - **Nativo (ya implementado y desplegado)**: `POST /api/auth/login` con `{ usuario, password, cliente: "nativo" }` devuelve `{ ok, token }`. Desde ahí se manda `Authorization: Bearer <token>` en cada request (`src/server/sesion.ts → tokenBearer`). El token es hex de 64 caracteres y se guarda en Keychain (iOS) o EncryptedSharedPreferences/Keystore (Android).
  - User-Agent `MichiApp-iOS/…` o `MichiApp-Android/…`: la lista de sesiones muestra "App iPhone" / "App Android".
  - 401 en cualquier ruta de datos = sesión expirada, hay que volver al login.
  - `POST /api/auth/logout` con Bearer cierra esa sesión.
- **Bebé**: `GET /api/datos/bebe` devuelve `{ id, nombre, nacimiento, meta_ml, zona_horaria, aviso_tomas_horas, aviso_turno, limite_pantalla, miembros:[{id,nombre}] }`. Todas las demás rutas reciben `?bebe=<id>` (GET/DELETE) o `bebeId` en el cuerpo (POST).
- **Zona horaria**: todo "día" se calcula en `America/Santiago` (campo `zona_horaria`). Ver `diaDe`, `horaDe` e `instanteDe` en `toma.ts`. Las fechas viajan en ISO 8601 UTC.
- **IDs**: el cliente genera el UUID (en minúsculas) al crear tomas, pañales, etc., para permitir el optimistic update.
- **Sincronización**: no hay realtime. La web sondea cada 15 s. En nativo se hace igual con la app abierta, más un refresco al volver a primer plano.
- **Avisos push**: hoy son Web Push (VAPID, `public/sw.js`, tabla de suscripciones). Un pg_cron `michi-avisos` cada 5 min hace POST a `/api/cron/avisos`, que arma los avisos en SQL (`lechitas_avisos_pendientes`): BioGaia 19–20 h, X horas sin toma, salud, límite de pantalla. Los avisos de "¿te toca?" (turnos) se mandan al registrar tomas o pañales. **Para nativo falta**: guardar tokens APNs/FCM y enviar por APNs/FCM desde `src/server/push.ts` (`enviar()`), según la plataforma de cada suscripción.

### Rutas de datos

Las formas exactas están en `src/infrastructure/http-lechitas.ts`: tipos `Fila*` y cuerpos de cada `enviar(...)`.

| Pestaña | Ruta | Métodos |
| --- | --- | --- |
| Tomas | `/api/datos/tomas` | GET, POST (`{bebeId,id,tomadaEn,ml,aprox,nueva}`), DELETE |
| Tomas | `/api/datos/suplementos` | GET, POST (dar dosis / `accion:"deshacer"`), PUT (editar), DELETE |
| Pañales | `/api/datos/panales` | GET, POST, DELETE |
| Sueño | `/api/datos/suenos` | GET, POST (`accion`: iniciar / terminar / guardar), DELETE |
| Juegos | `/api/datos/actividades` | GET, POST (`accion`: iniciar / terminar / guardar), DELETE. Tipos: tummy, gimnasio, lectura, musica, bano, paseo, piel, gorjeos, estimulacion, pantalla, otro |
| Salud | `/api/datos/mediciones`, `/api/datos/citas`, `/api/datos/vacunas-extra`, `/api/datos/examenes` | GET, POST, DELETE |
| Salud | `/api/datos/vacunas` | GET, POST (`{bebeId,codigos,fecha}`; `fecha: null` desmarca) |
| Hitos | `/api/datos/hitos` | GET, POST, DELETE |
| Diario | `/api/datos/diario` | GET, POST, DELETE |
| Resumen | `/api/datos/resumen?bebe=&dia=` | GET |
| Bolso | `/api/datos/bolso` | GET, POST (`accion`: marcar / desmarcar / agregar / renombrar / borrar / reiniciar) |
| Ajustes | `/api/datos/bebe` | PATCH (`metaMl`, `avisoHoras`, `avisoTurno`, `limitePantalla`) |
| Ajustes | `/api/datos/nombre`, `/api/auth/password`, `/api/auth/sesiones`, `/api/auth/yo` | — |

Reglas de negocio que hay que portar desde `src/domain/toma.ts`:
- Meta diaria de leche (600 ml).
- Reportes que excluyen el día en curso.
- Comparación de hoy contra ayer y contra el promedio semanal por hora (`compararDia`).
- Evaluación del color y la consistencia de la caca (`evaluarCaca`).
- Edad en hitos (`edadEn`).
- Etapas de vacunas (`etapasVacunas`).
- Minutos de sueño y de juegos cortados a medianoche.
- Cronómetro.

## Estado actual de `ios/` (compila y corre en el simulador y en el iPhone de Nico)

Generado con **XcodeGen** (`ios/project.yml`). El `.xcodeproj` no se versiona: se genera.

- `Shared/` (lo usan la app y el widget):
  - `Modelos.swift`: `Bebe`, `Toma`, `Config`, `Dia` y `CacheFechas` (calendarios y formatos reutilizados: crear un `DateFormatter` por fila es caro).
  - `Estadisticas.swift`: días, comparación y reportes de tomas. `Panal.swift`, `Sueno.swift` (también `SiestaSugerida`), `Suplemento.swift`.
  - `Salud.swift`, `Recuerdos.swift` (hitos y diario), `Resumen.swift`, `Actividad.swift` (juegos), `Bolso.swift`: cada uno trae sus modelos, su protocolo de repositorio y su extensión de `API`.
  - `Repositorios.swift`: junta todos los protocolos en `RepositorioMichi`. `API.swift`: cliente con Bearer.
  - `Instantanea.swift`: lo que lee el widget (App Group), y `CopiaLocal`, lo último visto en la app para que al abrir aparezca de inmediato. **Los suplementos no se guardan a propósito**: un "Pendiente" viejo podría causar una dosis doble.
  - `Llavero.swift` y `RegistrarTomaIntent.swift` (botones del widget y Siri).
- `App/`:
  - `MichiApp.swift`: `@main` y `Modelo`: sesión, sondeo de 15 s, guardado optimista. Dos cuidados:
    - Solo asigna lo que cambió (`poner`), para no redibujar. Los textos "hace X" usan `modelo.ahora`, que avanza cada minuto; no usar `.now` en las vistas.
    - Todo guardado llama a `empezarCambio()` y `terminarCambio()`: así una respuesta vieja del sondeo no pisa lo recién anotado.
  - `RaizView.swift`: las 5 pestañas. **Más levanta una hoja** (`HojaMas`) y lo elegido se abre en esa pestaña. `InterceptorMas` toma una foto de la pantalla para dejarla detrás de la hoja.
  - `LoginView.swift`: entrada, y `AccesoRapido`: usuario y contraseña en el llavero, detrás de Face ID, para volver a entrar si se cerró la sesión. **No se pide Face ID al abrir la app** (decisión de Nico, 29 dic): con la sesión iniciada se entra directo.
  - `Tema.swift`: `Apariencia` con los 6 temas y el modo claro u oscuro, por dispositivo.
  - `Hoy/`, `TomasView.swift` y `Tomas/`, `Panales/`, `Sueno/`, `Suplementos/`.
  - `Mas/`: `Salud/`, `Recuerdos/`, `Resumen/`, `Juegos/`, `Bolso/` y `AjustesView`. Cada sección tiene su propio modelo, que se carga al abrirla y no en el sondeo general.
  - `Componentes/`: `FondoMichi` (degradados, sin `blur`), `Mamadera`, `TecladoMl`, `HojaEditor` (marco común de formularios, `CampoDia`, `Flujo`), `SelectorDia`, `AvisoArriba` y tarjetas.
- `Widget/MichiWidget.swift`: widget pequeño, mediano (con botones +60/+90/+120 que usan `RegistrarTomaIntent`) y de pantalla bloqueada. Lee `Instantanea` y refresca cada ~15 min.

Bundle IDs: `cl.nycko.michi` (app) y `cl.nycko.michi.widget`. iOS 17+. Solo vertical.

## Cómo abrirlo en el Mac

Guía completa paso a paso (con explicaciones, errores comunes y flujo de trabajo): [`ios/GUIA_XCODE.md`](ios/GUIA_XCODE.md).

1. Xcode 16 o más nuevo (App Store). Después: `xcode-select --install`.
2. `brew install xcodegen`
3. `git clone https://github.com/Nycko98/michi && cd michi/ios && xcodegen` (genera `Michi.xcodeproj`)
4. `open Michi.xcodeproj` → en cada target, Signing & Capabilities → elegir el Team (Apple ID personal sirve para probar en el propio iPhone; para TestFlight hace falta el Apple Developer Program, USD 99/año). Si cambias el prefijo del bundle, cámbialo también en `project.yml`, App Group y keychain group.
5. Conectar el iPhone, elegirlo como destino y ejecutar (⌘R). La primera vez: en el iPhone, Ajustes → General → VPN y gestión de dispositivos → confiar en el desarrollador.
6. Para trabajar con Claude Code en el Mac: `cd michi && claude`, y pedirle que lea este archivo.

Después de cambiar `project.yml` o de agregar o mover archivos, hay que volver a correr `xcodegen`.

Notas del 16 dic:
- Para correr en el iPhone se usa el esquema **Michi**, no MichiWidget. MichiWidget es solo para depurar el widget.
- El iPhone de Nico tiene iOS 27.3 y Xcode es 26.6: conviene actualizar a Xcode 27 antes de TestFlight.

## Decisiones de diseño para la app nativa (acordadas con Nico)

**El diseño vigente es el lienzo "Michi, rediseño para iPhone"**, página **Versión final** (24 dic): https://claude.ai/artifact/QZqWg31HBLK1AYXTRy8iz6. La página **Android** es la misma propuesta con Material 3.

Las reglas siguientes son del 16 dic. Donde el rediseño cambió algo, está marcado:

1. **Anillo de la meta = el de la web** (`lechitas/src/features/lechitas/anillo.tsx`).
   - Pista del color del borde (`#f3d3de` claro / `#46303b` oscuro).
   - Trazo grueso (8 % del ancho) con punta redondeada, que parte arriba.
   - Rosado `#e5577e` mientras falta; verde `#3baa7e` al cumplir la meta.
   - Al centro, tres líneas:
     - total grande + "ml" chico y tenue;
     - "Faltan X ml" o "Meta cumplida (+N ml)", en el color del anillo;
     - "Meta: 600 ml", tenue.
   - **Cambió (28 dic):** Hoy usa un anillo chico con el porcentaje (`AnilloPorcentaje`) y Tomas una mamadera que se llena. El anillo grande ya no está en iOS.
2. **Ícono y logo = los de la web** (`lechitas/src/app/icon.svg`): M blanca con corazón sobre fondo rosado. En modo oscuro: fondo `#1c1218` con la M rosada.
   - Ícono de la app: `AppIcon.appiconset`, con variante oscura.
   - Logo dentro de la app: `Logo.imageset`, usado en la pantalla de entrar.
   - En las maquetas, todo logo es este.
3. **Anotar una toma = la calculadora de la web** (teclado numérico + cantidades rápidas 30–130 + hora + aproximada). Nada de cantidades fijas tipo "Repetir 90 ml": Michi toma distinto cada vez.
   - **Cambió (24 y 28 dic):** se anota primero con la mamadera (arrastrar la leche) y el teclado queda como alternativa. Tomas trae "Repetir X ml ahora", con la cantidad de la última toma.
4. **Colores** iguales a la web: `ios/App/Tema.swift` (michiPrimario, michiOk, michiFondo, michiTexto, michiTenue, michiBorde, michiSuave). Los otros temas de la web ya están en Ajustes.
5. **Gráficos = los de la web, con Swift Charts** (maquetas "Tomas · gráficos" y "Gráficos: Sueño, Juegos y Crecimiento"):
   - Tomas, debajo de la calculadora:
     - **Hoy vs ayer**: leche acumulada por hora; hoy en línea rosada, ayer punteado y promedio de 7 días en gris, con la meta como línea verde (`comparacion.tsx`).
     - **Últimos días**: barras horizontales con la marca de la meta, verdes si se cumplió (`barras-dias.tsx`).
     - **Reportes**: Semana / Mes de vida (`reportes.tsx`).
   - Sueño: barras por día de noche más siestas.
   - Juegos: tummy time y pantalla por día, esta última con su límite.
   - Salud: curva de peso, talla y cabeza. **Faltan las bandas OMS** (tablas reales, no ilustrativas).
6. **Inicio = "Hoy con Michi"** (propuesta 1, elegida por Nico): fecha y título, aviso para activar notificaciones, tarjeta rosada de leche con anillo y %, botón "Anotar toma", 4 tarjetas (último pañal, despierta hace, BioGaia, juegos), próximo evento y un adelanto de **"El día de Michi"**.
   - "El día de Michi" es la línea de tiempo del día con todos los registros (tomas, pañales, sueño, juegos, suplementos), filtros por tipo, navegación por días y compartir.
7. **Avisos dentro de la app arriba**, no abajo (como en la web), y con "Deshacer" después de guardar.

## Próximos pasos (en orden)

### v1 (alcance corto)
1. ✅ **Regla 1** (16 dic): `Shared/Repositorios.swift` con `RepositorioSesion`, `RepositorioBebe` y `RepositorioTomas`; `Repositorios.actual` es el único lugar que conoce a `API`. El `Modelo` lo recibe por su `init`; el widget y el intent lo usan. Previews con `RepositorioDePrueba` y `Modelo.demo()`.
2. ✅ **Regla 2** (16 dic): `HoyView` sin respaldos fijos.
3. Sincronización: ✅ probada en el iPhone de Nico contra la web (16 dic): anotar, widget +60 y ver tomas de la web en menos de 15 s. Falta instalar en el iPhone de Fernanda y probar entre los dos.
4. TestFlight para la familia (necesita el Apple Developer Program, USD 99 al año).

### v1.1 y después (antes de abrir a otras familias, ver "Después de la v1")
- ✅ (18 dic) `EditorToma` con la calculadora (`Componentes/TecladoMl`, `Tomas/EditorToma`), fondo de Michi en Tomas y aviso arriba con "Deshacer" (`Componentes/AvisoArriba`, `Modelo.aviso`, `restaurar`).
- ✅ (22–23 dic) Pañales (editor con alertas), Sueño (cronómetro, editor manual, tarjeta en Hoy), BioGaia (tarjeta en Hoy y hoja con Deshacer), Más → Ajustes (meta diaria, familia, suplementos: crear, editar, pausar y borrar; cerrar sesión). Encabezado como Hoy en todas las pestañas (`Componentes/Encabezado`) y tarjetas con Liquid Glass (`fondoVidrio` usa `.glassEffect()` en iOS 26).
- ✅ (28 dic) Rediseño completo: Más como hoja, mamadera, Tomas, Pañales, Sueño de noche, Ajustes con temas, entrada nueva y Face ID opcional, Salud, Hitos y diario, Resumen del día, Juegos y Bolso.
- ✅ (28 dic) Fluidez: fondo sin `blur`, menos redibujos, fechas reutilizadas, copia local al abrir.
- ✅ (28 dic) Siesta sugerida: rango por edad de Cleveland Clinic, ajustado con las siestas de los últimos 7 días. Para otras familias falta considerar la edad corregida de prematuros.
- ✅ (28 dic) Live Activity del sueño (`Shared/CronometroSueno.swift`, `Widget/VistaCronometro.swift`) con botón "Despertó". Sin APNs no se entera de lo que anota el otro teléfono hasta que se abre la app, y iOS la corta a las 8 horas.
- ✅ (29 dic) Lo próximo de Salud y la próxima leche (`ProximaLeche`, en `Estadisticas.swift`) en Hoy; la próxima leche también en Tomas.
- ✅ (29 dic) Widget de sueño (`Widget/SuenoWidget.swift`, `Shared/EstadoSueno.swift`): pantalla bloqueada e inicio, y desde iOS 18 también un control para el Centro de control y el botón de acción.
- Falta: bandas OMS en Salud.
- Push nativo (APNs): ruta `/api/push/nativo` y columna `plataforma` en las suscripciones. Es un cambio de esquema: proponer antes.
- Anotar sin conexión, con una cola local. Hoy sin internet solo se puede mirar.
- Antes de abrir a otras familias (~1000 usuarios a la vez): que el sondeo traiga solo hoy y ayer (el historial completo, solo en Reportes), pasar a Realtime de Supabase, índices por bebé y fecha, y una prueba de carga.
- Android: después de validar con familias que pagan.

## Pendientes de diseño

- **Lactancia materna (cuando la app se abra a otras familias):** hoy toda toma es de mamadera y en las listas lleva el ícono `waterbottle.fill` (iOS). Para familias que dan pecho, las tomas de pecho llevarán otro ícono (y probablemente lado izquierdo/derecho y duración en vez de ml). Es un cambio de datos: proponer antes.

## Convenciones

- Todo el texto de la UI va en español de Chile. Paleta rosada: primario `#e5577e`, ok `#3baa7e`.
- Los mensajes de error de la API vienen listos para mostrar en `{ error }`.
- No exponer `LECHITAS_SERVER_KEY` ni llamar a Supabase desde las apps.
- Commits con prefijo `Michi:` (los de Nico desde el Mac pueden ir con `iOS:`). Vercel despliega `main` automáticamente al hacer push.
