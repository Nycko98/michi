# Lechitas

Registro de tomas de leche de Michi, compartido en familia y sincronizado en tiempo real.

**Stack:** Next.js 16 · TypeScript · Tailwind CSS v4 · componentes shadcn/ui (Radix) · Supabase Postgres · SimpleWebAuthn · Vercel.

## Arquitectura (hexagonal)

```
src/
  domain/          Reglas puras: Toma, Bebe, días en zona horaria, reportes
  application/     Puerto (LechitasRepositorio) + hooks de casos de uso
  infrastructure/  Adaptador HTTP de los puertos (cliente)
  server/          Sesión, WebAuthn y acceso a Postgres (solo servidor)
  app/api/         Route handlers: auth y datos
  features/        UI de Lechitas
  components/ui/   Componentes shadcn
```

## Login (igual que MisPagos)

- **Usuario + contraseña** (bcrypt en Postgres). 5 intentos fallidos bloquean 15 minutos.
- **Face ID / passkeys** con WebAuthn: se activan después de entrar o al crear la cuenta.
- **Sesiones** de 90 días renovables, en cookie `httpOnly`. Se ven y se cierran desde Ajustes.
- **Sin registro público**: las cuentas se crean con un link de alta de un solo uso (`/alta?t=…`),
  generado con `select lechitas_alta_crear('<clave>', 'Nombre')`.

Todas las tablas tienen RLS sin políticas. El servidor llama funciones `lechitas_*` que exigen
`LECHITAS_SERVER_KEY` (en Postgres solo se guarda su hash).

El día se corta según la zona horaria del bebé (`America/Santiago`), no UTC.

## Notificaciones

- Web Push con `public/sw.js`. En iPhone solo funcionan con la app agregada a la pantalla de inicio.
- Claves VAPID derivadas de `LECHITAS_SERVER_KEY` (HKDF), sin secreto extra.
- `pg_cron` en Supabase llama cada 5 min a `POST /api/cron/avisos` (header `x-cron-secret` = `CRON_SECRET`).
  Ahí se envían: suplementos diarios (aviso y recordatorio) y "van X h desde la última toma".
- Al anotar una toma o marcar un suplemento se avisa al resto de la familia.

## Base de datos

Proyecto Supabase compartido **proyectos**: cada app usa tablas con su prefijo (`lechitas_*`).
Esquema completo en `supabase/migrations/`.

- `lechitas_bebes`: nombre, nacimiento, meta diaria (ml)
- `lechitas_usuarios`, `lechitas_miembros`: cuentas y a qué bebé tienen acceso
- `lechitas_passkeys`, `lechitas_sesiones`, `lechitas_intentos`, `lechitas_desafios`, `lechitas_altas`: login
- `lechitas_tomas`: hora, ml, aproximada, quién la anotó

## Desarrollo

```bash
cp .env.local.example .env.local   # completa las claves
pnpm install
pnpm dev
```
