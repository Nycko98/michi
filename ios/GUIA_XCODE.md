# Guía de Xcode para Michi (iOS)

Paso a paso para compilar y seguir desarrollando la app nativa de Michi en el Mac, con la explicación de cada concepto.
El contexto general de la migración (backend, rutas, próximos pasos) está en [`../MIGRACION_NATIVA.md`](../MIGRACION_NATIVA.md).

---

## 1. Preparar el Mac (una sola vez)

1. **Xcode** desde la App Store (más de 10 GB). Ábrelo una vez, acepta la licencia y deja que instale sus componentes y la plataforma iOS.
2. **Herramientas de línea de comandos:** `xcode-select --install`
3. **Homebrew** (gestor de paquetes del Mac): instrucciones en https://brew.sh
4. **XcodeGen:** `brew install xcodegen`
5. **Tu cuenta de Apple en Xcode:** Xcode → Settings → Accounts → `+` → Apple ID.

> **Qué es cada cosa.**
> - **Xcode:** editor, compilador, simulador y herramienta para subir a la App Store, todo en uno.
> - **Command Line Tools:** `git`, `swift` y compañía para la Terminal.
> - **Homebrew:** instala programas desde la Terminal (como `pnpm`, pero para el sistema).

---

## 2. Abrir el proyecto

```bash
cd ~/Documents/michi
git pull
cd ios
xcodegen
open Michi.xcodeproj
```

> **Por qué XcodeGen.** El proyecto se describe en `project.yml`: targets, carpetas, permisos y bundle IDs. `xcodegen` lee esa receta y genera `Michi.xcodeproj`, que es lo que Xcode abre.
> - El `.xcodeproj` **no se sube a git** (está en `.gitignore`): es un archivo enorme que solo Xcode entiende y que genera conflictos.
> - **Regla:** cada vez que agregues, muevas o borres archivos `.swift`, o cambies `project.yml`, vuelve a correr `xcodegen`. Si solo editas código dentro de archivos que ya existen, no hace falta.
> - Abre siempre `Michi.xcodeproj` (el proyecto), **no** un `.swift` suelto. Con un archivo suelto no aparece el botón ▶︎ ni se puede compilar.

---

## 3. Conocer la pantalla de Xcode

| Zona | Qué es |
| --- | --- |
| **Izquierda (Navigator)** | Árbol de archivos: `App/` (la app), `Shared/` (lo que usan la app y el widget), `Widget/`. Arriba tiene pestañas para buscar, ver errores (⚠️) y más. |
| **Centro (Editor)** | El código. Con ⌥⌘↩ aparece el **Canvas** de SwiftUI, una vista previa en vivo. |
| **Derecha (Inspector)** | Propiedades del archivo o de la vista seleccionada. |
| **Barra superior** | ▶︎ (Run, ⌘R), ■ (Stop) y el selector **scheme › destino**, por ejemplo `Michi › iPhone 16`. |
| **Abajo (Debug area)** | Consola con los `print`, logs y errores en ejecución. Se muestra u oculta con ⇧⌘Y. |

> **Glosario**
> - **Target:** algo que se compila por separado. Michi tiene dos: `Michi` (la app) y `MichiWidget` (la extensión del widget). El widget va **dentro** de la app.
> - **Scheme:** qué target corre ▶︎ y con qué configuración. Normalmente `Michi`.
> - **Destino:** dónde corre: un simulador (un iPhone virtual en el Mac) o tu iPhone por cable.
> - **Bundle ID:** el "nombre de paquete" único de la app: `cl.nycko.michi` y `cl.nycko.michi.widget`.
> - **App Group** (`group.cl.nycko.michi`): un cajón compartido donde la app guarda el último estado para que el widget lo lea.
> - **Keychain group:** el lugar seguro donde se guarda el token de sesión, compartido entre la app y el widget.

---

## 4. Firmar la app (Signing)

Apple solo deja instalar apps firmadas por una cuenta de desarrollador.

1. En el Navigator, clic en el ícono azul **Michi** (arriba de todo).
2. En **TARGETS**, elige `Michi` → pestaña **Signing & Capabilities** → marca *Automatically manage signing* → en **Team** elige tu Apple ID ("Personal Team").
3. Repite lo mismo con el target `MichiWidget`.
4. Si Xcode dice que el bundle ID no está disponible, cambia el prefijo `cl.nycko` por otro único (por ejemplo `cl.nicolasfigueroa`). Cámbialo también en `project.yml` (`bundleIdPrefix`, `PRODUCT_BUNDLE_IDENTIFIER`, App Group y keychain group) y vuelve a correr `xcodegen`.

> **Cuenta gratis vs. pagada**
> - **Gratis (Personal Team):** sirve para probar en tu propio iPhone, pero la app **dura 7 días** y después hay que volver a instalarla con ▶︎. Algunas capacidades (App Groups, Keychain Sharing) pueden dar problemas con esta cuenta. Si pasa, anota el error y se ajusta.
> - **Apple Developer Program (USD 99 al año):** necesario para TestFlight, compartir con Fernanda y publicar en la App Store.

---

## 5. Correr la app

### En el simulador (lo más rápido para probar)
1. En el selector de destino elige un iPhone, por ejemplo *iPhone 16*.
2. Presiona ▶︎ (⌘R). Se abre el simulador con la app.
3. Entra con tu usuario y contraseña de Michi: el login es contra producción.

### En tu iPhone
1. Conéctalo por cable y desbloquéalo. Si pregunta "¿Confiar en este computador?", acepta.
2. En el iPhone: **Ajustes → Privacidad y seguridad → Modo desarrollador → activar** (se reinicia).
3. En Xcode, elige tu iPhone como destino y presiona ▶︎.
4. La primera vez: **Ajustes → General → VPN y gestión de dispositivos →** tu Apple ID **→ Confiar**.

### Probar el widget
1. Con la app instalada, mantén presionada la pantalla de inicio → `+` → busca **Michi** → elige el tamaño pequeño o mediano.
2. El mediano tiene botones **+60 / +90 / +120** que anotan una toma sin abrir la app.
3. Para depurarlo, cambia el scheme a `MichiWidget` y presiona ▶︎. Xcode te pregunta en qué app hospedarlo.

### Probar Siri / Atajos
Di *"Registrar toma en Michi"*, o búscalo en la app **Atajos**.

---

## 6. Cuando algo falla

| Síntoma | Qué hacer |
| --- | --- |
| No aparece ▶︎ o el selector de destino | Abriste un `.swift` suelto. Cierra y abre `Michi.xcodeproj`. |
| "No such module" o archivos que no aparecen | Corre `xcodegen` de nuevo y vuelve a abrir el proyecto. |
| Errores rojos al compilar | Pestaña ⚠️ del Navigator, o la vista *Report navigator* (⌘9). Copia el mensaje completo para corregirlo. |
| "Signing for … requires a development team" | Falta elegir el Team en **los dos** targets (paso 4). |
| "Untrusted Developer" en el iPhone | Confía en el desarrollador (paso 5 del iPhone). |
| La app compila pero se cae | Revisa la consola de abajo (⇧⌘Y): ahí sale el motivo. |
| Todo raro y sin explicación | **Product → Clean Build Folder** (⇧⌘K) y ▶︎ de nuevo. |

---

## 7. Flujo de trabajo del día a día

1. `git pull` para traer lo último.
2. ¿Hay archivos nuevos o cambió `project.yml`? → `xcodegen`.
3. Edita en Xcode y prueba con ▶︎.
   - Para vistas de SwiftUI, el Canvas (⌥⌘↩) muestra los cambios sin compilar toda la app.
4. Commit con el prefijo `Michi:` y `git push`.

> **Tip:** para trabajar con Claude en el Mac, desde la carpeta `michi` corre `claude` y pídele que lea `MIGRACION_NATIVA.md` y esta guía. Así puede compilar con `xcodebuild`, ver los errores y corregirlos sin que copies nada.

---

## 8. Cómo está armado el código (para orientarse)

```
ios/
├── project.yml              ← receta del proyecto (XcodeGen)
├── App/                     ← solo la app
│   ├── MichiApp.swift       ← @main y Modelo (estado: sesión, bebé, tomas; sondeo cada 15 s)
│   ├── LoginView.swift      ← usuario y contraseña
│   ├── TomasView.swift      ← anillo de la meta, lista de hoy, editor de toma
│   └── AtajosMichi.swift    ← frases de Siri
├── Shared/                  ← app + widget
│   ├── Modelos.swift        ← Bebe, Toma, Config y Dia (cálculos del día en hora de Chile)
│   ├── API.swift            ← llamadas a https://lechitas.vercel.app/api con token Bearer
│   ├── Llavero.swift        ← token en el Keychain
│   ├── Instantanea.swift    ← último estado en el App Group (lo lee el widget)
│   └── RegistrarTomaIntent.swift ← "Registrar X ml" (botones del widget y Siri)
└── Widget/
    └── MichiWidget.swift    ← widget pequeño, mediano y de pantalla bloqueada
```

> **Equivalencias con lo que ya conoces (web)**
> - `View` de SwiftUI ≈ componente de React.
> - `@State` ≈ `useState`.
> - `@Observable` + `.environment()` ≈ un context con su estado.
> - `.task { }` ≈ `useEffect` que corre al aparecer la vista.
> - `async/await` funciona igual que en TypeScript.
> - `Codable` ≈ el mapeo de JSON a tipos (como las `Fila*` de `http-lechitas.ts`).

---

## 9. Más adelante: TestFlight y App Store

1. Inscribirse en el Apple Developer Program (USD 99 al año).
2. En App Store Connect, crear la app con el bundle ID `cl.nycko.michi`.
3. En Xcode: destino *Any iOS Device* → **Product → Archive** → **Distribute App** → *TestFlight*.
4. En App Store Connect → TestFlight, invitar a Fernanda (prueba interna).

Los requisitos de las tiendas, los costos y las fases están en el doc "Michi — Plan de lanzamiento iOS y Android".
