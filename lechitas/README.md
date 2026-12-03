# Lechitas

Registro de tomas de leche de Michi, compartido en familia y sincronizado en tiempo real.

**Stack:** Next.js 16 · TypeScript · Tailwind CSS v4 · componentes shadcn/ui (Radix) · Supabase (Auth por link al correo, Postgres con RLS, Realtime) · Vercel.

## Arquitectura (hexagonal)

```
src/
  domain/          Reglas puras: Toma, Bebe, días en zona horaria, reportes
  application/     Puerto (LechitasRepositorio) + hooks de casos de uso
  infrastructure/  Adaptador Supabase del puerto
  features/        UI de Lechitas
  components/ui/   Componentes shadcn
```

El día se corta según la zona horaria del bebé (`America/Santiago`), no UTC.

## Base de datos

Proyecto Supabase compartido **proyectos**: cada app usa tablas con su prefijo (`lechitas_*`).
Esquema completo en `supabase/migrations/`.

- `lechitas_bebes`: nombre, nacimiento, meta diaria (ml)
- `lechitas_cuidadores`: quién puede ver/anotar
- `lechitas_invitaciones`: correos invitados; se convierten en cuidadores al iniciar sesión
- `lechitas_tomas`: hora, ml, aproximada, quién la anotó

## Desarrollo

```bash
cp .env.local.example .env.local   # completa la publishable key
pnpm install
pnpm dev
```
