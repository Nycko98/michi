import AppIntents

/// Frases de Siri y acciones de la app Atajos.
struct AtajosMichi: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RegistrarTomaIntent(),
            phrases: [
                "Registrar toma en \(.applicationName)",
                "Anotar leche en \(.applicationName)",
            ],
            shortTitle: "Registrar toma",
            systemImageName: "drop.fill"
        )
    }
}
