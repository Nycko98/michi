# Lechitas — Roadmap

Ideas acordadas el 3 dic 2026, ordenadas por prioridad.

## ✅ Hecho (3 dic 2026)

- Notificaciones push (Web Push, claves VAPID derivadas de `LECHITAS_SERVER_KEY`; `pg_cron` cada 5 min → `/api/cron/avisos`).
- BioGaia: aviso 19:00, recordatorio 20:00 si nadie lo marcó, botón **Dado** con quién y a qué hora, aviso al otro.
- Aviso si pasan X h sin tomas (3 h por defecto, configurable) y aviso cuando el otro anota.
- Botón **Repetir última toma**.

## Detalle de lo hecho

### 1. Notificaciones push
- Web Push con service worker + claves VAPID; suscripciones guardadas en Supabase (por usuario y dispositivo).
- iPhone: solo funciona con la app **agregada a la pantalla de inicio** (iOS 16.4+). Android: desde Chrome.
- Pantalla para activar el permiso y probar con "Enviar notificación de prueba".
- Recordatorios por hora: `pg_cron` en Supabase cada 5 min → endpoint protegido en Vercel
  (el cron de Vercel en plan Hobby es solo diario).

### 2. Suplementos y medicamentos diarios (BioGaia)
- Configurar: nombre, dosis indicada por el pediatra (texto libre), hora del recordatorio.
- Notificación diaria a ambos: "Hora del BioGaia de Michi".
- Marcar **"dado"** con un toque (desde la app o la notificación); guarda quién y a qué hora.
- Evitar doble dosis: al marcarlo, aviso al otro ("Fernanda ya le dio el BioGaia a las 9:10") y no vuelve a sonar ese día.
- Segundo recordatorio si a cierta hora nadie lo marcó.
- Historial en calendario de días con/sin dosis.
- Sirve para cualquier otro medicamento o vitamina futura, cada uno con su horario.
- Pendiente: confirmar la hora habitual del BioGaia.

### 3. Avisos de tomas
- "Ya van X h desde la última toma" (intervalo configurable).
- "Fernanda anotó 90 ml · van 420 de 600" cuando el otro anota.
- Opcional: resumen nocturno (21:00) con cuánto falta para la meta.

### 4. Repetir la última toma
- Botón que anota los mismos ml con la hora actual.

## ✅ Hecho (3 dic 2026, tarde)

- Pestañas Tomas / Pañales / Hitos.
- Pañales: pipí, caca o ambos con un toque, conteo de hoy y de los últimos 7 días.
- Hitos (solo texto): línea de tiempo con la edad de Michi, sugerencias según su edad. Primer hito: primera carcajada (1 dic 2026).

## ✅ Hecho (3 dic 2026, noche)

- Detalle de cacas (consistencia, color, mucosidad) con alertas y aviso a la familia.
- Pestaña Salud: crecimiento (peso, talla, cabeza + gráfico), vacunas PNI Chile 2026 con fechas sugeridas, controles y citas.
- Avisos: citas el día anterior (19:00) y 2 h antes; vacunas 3 días antes y el día.

## ✅ Hecho (4 dic 2026)

- Pestaña Sueño: botón Se durmió / Despertó con contador, totales del día (siestas y noche), edición manual y últimos 7 días.

## ✅ Hecho (5 dic 2026)

- Lista del bolso (/bolso): cosas para llevar al salir, compartida, con quién marcó y botón para reiniciar.

- Comparación de tomas por hora (hoy vs ayer vs promedio semanal); el resumen no cuenta el día en curso.
- Aviso de turnos: al llevar 3 más tomas o pañales, avisa al que lleva menos.
- Pestaña Juegos: tummy time y otras actividades con cronómetro, totales del día y tummy time de 7 días.
- Tiempo en pantalla en Juegos: total del día, 7 días y límite diario opcional con aviso push al cumplirlo.
- Temas de color (Rosado, Lavanda, Menta, Cielo, Durazno, Grafito) y modo claro/oscuro/automático en Ajustes, por dispositivo.
- Resumen del día: vista (ícono de portapapeles) y aviso diario a la hora elegida con totales y quién anotó qué.
- Vacunas complementarias en Salud: registrar puestas o programarlas, con aviso 3 días antes y el mismo día.
- Exámenes en Salud: realizados con resultado o programados (con aviso), también en Próximamente.
- Diario: entradas por día con tema, qué pasó y qué funcionó (ícono de libro en el encabezado, /diario).

## Siguiente

### 5. Pañales
- Pipí / caca con un toque, conteo diario.

### 6. Hitos de Michi
- Registro: primera carcajada, se da vuelta, primer diente, primeras palabras, hitos propios.
- Fecha, nota y opcionalmente **foto o video corto** (Supabase Storage, 1 GB en plan gratis). Pendiente: confirmar si incluir fotos/videos.
- Línea de tiempo con la edad de Michi en cada hito.
- Sugerencias de hitos típicos según la edad.
- Pendiente: fecha de la primera carcajada para registrarla como primer hito.

### 7. Peso y talla
- Registro con fecha + gráfico de curva de crecimiento.

### 8. Vacunas y controles
- Calendario PNI Chile, lo puesto y lo que viene, con recordatorios.

### 9. Exportar a PDF
- Reporte semanal / mensual para llevar al control.

### 10. Más adelante
- Sueño (siestas y noche).
- Notas y medicamentos puntuales (cólicos, vómitos, etc.).
- Modo offline con sincronización posterior.
- Aviso al salir de casa para revisar el bolso (ubicación): pendiente, se verá más adelante.
