# Migración de Michi a apps nativas (iOS + Android)

Guía de traspaso para seguir la migración en otra sesión (Claude Code en el Mac o en la nube).
Léela completa antes de tocar código. Estado al 5 de diciembre de 2026.

## Objetivo

- Reemplazar la web app (PWA en Vercel) por **apps nativas**: **SwiftUI** en iOS y **Kotlin + Jetpack Compose** en Android.
- La razón es aprovechar lo nativo: widgets, Siri/Atajos, Live Activities (cronómetro de sueño o juego en la pantalla bloqueada), push nativo, Face ID y modo offline.
- **El backend no se reescribe.** Las apps nativas consumen las mismas rutas `/api/*` de Next.js en Vercel, que llaman a Supabase. La web sigue funcionando en paralelo durante la migración.
- Primera versión: solo la familia (Nico y Fernanda, una bebé). Se instala por TestFlight y por la prueba interna de Google Play. Multi-familia y publicación en tiendas van después (ver el plan de lanzamiento en Claude Docs: "Michi — Plan de lanzamiento iOS y Android").
- Orden: **iOS primero** (ellos usan iPhone y Face ID), Android después, copiando la misma estructura.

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
| Juegos | `/api/datos/actividades` | GET, POST (`accion`: iniciar / terminar / guardar), DELETE. Tipos: tummy, gimnasio, lectura, musica, bano, paseo, piel, pantalla, otro |
| Salud | `/api/datos/mediciones`, `/api/datos/vacunas`, `/api/datos/citas` | GET, POST, DELETE |
| Hitos | `/api/datos/hitos` | GET, POST, DELETE |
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

## Estado actual de `ios/` (esqueleto, **todavía no compilado**)

Generado con **XcodeGen** (`ios/project.yml`). El `.xcodeproj` no se versiona: se genera.

- `Shared/` (lo usan la app y el widget):
  - `Modelos.swift`: `Bebe`, `Toma`, `Config` (baseURL, App Group, zona) y `Dia` (tomas de hoy, total, hora, "hace").
  - `Llavero.swift`: token en Keychain con grupo compartido `$(AppIdentifierPrefix)cl.nycko.michi.compartido`.
  - `API.swift`: cliente async/await con Bearer (login, logout, bebe, tomas, guardarToma, borrarToma).
  - `Instantanea.swift`: último estado en UserDefaults del App Group `group.cl.nycko.michi`; recarga los widgets.
  - `RegistrarTomaIntent.swift`: AppIntent "Registrar X ml", para los botones del widget y Siri.
- `App/`:
  - `MichiApp.swift`: `@main` y `Modelo` (`@Observable`: sesión, sondeo de 15 s, guardar y borrar optimistas).
  - `LoginView.swift`.
  - `TomasView.swift`: anillo de progreso hacia la meta, lista de hoy, editor con cantidades rápidas, stepper, hora y "aprox".
  - `AtajosMichi.swift`: frases de Siri.
  - Assets (el ícono está vacío).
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

## Decisiones de diseño para la app nativa (acordadas con Nico)

Guía visual: lienzo "Michi — Propuestas de UI", página **iOS · Liquid Glass** (15 pantallas). Reglas que mandan sobre las maquetas:

1. **Anillo de la meta = el de la web** (`lechitas/src/features/lechitas/anillo.tsx`).
   - Pista del color del borde (`#f3d3de` claro / `#46303b` oscuro).
   - Trazo grueso (8 % del ancho) con punta redondeada, que parte arriba.
   - Rosado `#e5577e` mientras falta; verde `#3baa7e` al cumplir la meta.
   - Al centro, tres líneas:
     - total grande + "ml" chico y tenue;
     - "Faltan X ml" o "Meta cumplida (+N ml)", en el color del anillo;
     - "Meta: 600 ml", tenue.
   - En iOS ya está hecho: `ios/App/Tema.swift → Anillo`. Se usa en Tomas y en Hoy; en el widget va una versión chica.
2. **Ícono y logo = los de la web** (`lechitas/src/app/icon.svg`): M blanca con corazón sobre fondo rosado. En modo oscuro: fondo `#1c1218` con la M rosada.
   - Ícono de la app: `AppIcon.appiconset`, con variante oscura.
   - Logo dentro de la app: `Logo.imageset`, usado en la pantalla de entrar.
   - En las maquetas, todo logo es este.
3. **Anotar una toma = la calculadora de la web** (teclado numérico + cantidades rápidas 30–130 + hora + aproximada). Nada de cantidades fijas tipo "Repetir 90 ml": Michi toma distinto cada vez.
4. **Colores** iguales a la web: `ios/App/Tema.swift` (michiPrimario, michiOk, michiFondo, michiTexto, michiTenue, michiBorde, michiSuave). Más adelante, los temas de la web (Lavanda, Menta, Cielo, Durazno, Grafito).
5. **Gráficos = los de la web, con Swift Charts** (maquetas "Tomas · gráficos" y "Gráficos: Sueño, Juegos y Crecimiento"):
   - Tomas, debajo de la calculadora:
     - **Hoy vs ayer**: leche acumulada por hora; hoy en línea rosada, ayer punteado y promedio de 7 días en gris, con la meta como línea verde (`comparacion.tsx`).
     - **Últimos días**: barras horizontales con la marca de la meta, verdes si se cumplió (`barras-dias.tsx`).
     - **Reportes**: Semana / Mes de vida (`reportes.tsx`).
   - Sueño: barras por día de noche más siestas.
   - Juegos: tummy time y pantalla por día, esta última con su límite.
   - Salud: curva de peso, talla y cabeza con bandas OMS (tablas reales, no ilustrativas).
6. **Inicio = "Hoy con Michi"** (propuesta 1, elegida por Nico): fecha y título, aviso para activar notificaciones, tarjeta rosada de leche con anillo y %, botón "Anotar toma", 4 tarjetas (último pañal, despierta hace, BioGaia, juegos), próximo evento y un adelanto de **"El día de Michi"**.
   - "El día de Michi" es la línea de tiempo del día con todos los registros (tomas, pañales, sueño, juegos, suplementos), filtros por tipo, navegación por días y compartir.
7. **Avisos dentro de la app arriba**, no abajo (como en la web), y con "Deshacer" después de guardar.

Pendiente en código iOS: pasar `EditorToma` a la calculadora (regla 3) y aplicar el fondo y los colores de `Tema.swift` a todas las vistas.

## Próximos pasos (en orden)

1. **Compilar el esqueleto** en Xcode y corregir errores (se escribió sin compilador). Probar el login contra producción con el usuario `nycko`.
2. **Widget** (`Widget/MichiWidget.swift` + `@main WidgetBundle`):
   - Small: total de hoy / meta y hace cuánto fue la última toma.
   - Medium: lo mismo más botones interactivos `Button(intent: RegistrarTomaIntent(ml: 60/90/120))`.
   - Accesorios para la pantalla bloqueada: circular con el progreso y rectangular con la última toma.
   - Timeline: leer `Instantanea`, intentar `Instantanea.refrescar()` y programar el siguiente refresco en unos 15 min.
3. **Face ID** al abrir la app (LocalAuthentication), activable en Ajustes.
4. **Push nativo**:
   - iOS: capability Push Notifications y registro APNs, que manda el token a una ruta nueva `/api/push/nativo`.
   - Backend: columna `plataforma` y token en las suscripciones, y envío APNs (clave .p8 en variables de Vercel) y FCM.
   - El cron no cambia.
5. **Resto de pestañas** en este orden, usando como guía visual la UI web de `src/features/lechitas/*.tsx`:
   - Pañales.
   - Sueño, con Live Activity del cronómetro.
   - Juegos (tummy time y pantalla, con límite y Live Activity).
   - Suplementos (BioGaia) en Tomas.
   - Salud.
   - Hitos.
   - Bolso.
   - Ajustes: meta, avisos, nombre, contraseña, sesiones y cerrar sesión.
   - Reportes y comparación de días (Swift Charts).
6. **Offline**: cola local de cambios (SwiftData) que se envía al recuperar la red.
7. **Android** (`android/`, Kotlin + Compose + Retrofit/Ktor + Glance para widgets + WorkManager), con la misma estructura.
8. TestFlight y prueba interna de Play para la familia.

## Convenciones

- Todo el texto de la UI va en español de Chile. Paleta rosada: primario `#e5577e`, ok `#3baa7e`.
- Los mensajes de error de la API vienen listos para mostrar en `{ error }`.
- No exponer `LECHITAS_SERVER_KEY` ni llamar a Supabase desde las apps.
- Commits con prefijo `Michi:`. Vercel despliega `main` automáticamente al hacer push.
