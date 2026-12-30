import AppIntents
import Foundation
import WidgetKit

/// Si duerme o no, guardado en el App Group para el widget y el control de sueño.
/// Lo escriben la app, los botones y el propio widget cuando pregunta al servidor.
struct EstadoSueno: Codable, Equatable {
    /// Desde cuándo duerme; nil = despierta.
    var inicio: Date?
    /// Cuándo despertó la última vez.
    var desperto: Date?

    static let widget = "SuenoWidget"
    static let control = "ControlSueno"
    private static let clave = "estadoSueno"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: Config.appGroup) }

    init(inicio: Date? = nil, desperto: Date? = nil) {
        self.inicio = inicio
        self.desperto = desperto
    }

    init(_ suenos: [Sueno]) {
        inicio = suenos.first(where: \.enCurso)?.inicio
        desperto = suenos.compactMap(\.fin).max()
    }

    static func leer() -> EstadoSueno {
        guard let d = defaults?.data(forKey: clave) else { return EstadoSueno() }
        return (try? JSONDecoder().decode(EstadoSueno.self, from: d)) ?? EstadoSueno()
    }

    /// El widget pasa `avisar: false`: ya se está dibujando, y avisarse a sí mismo lo recargaría de nuevo.
    func guardar(avisar: Bool = true) {
        guard self != Self.leer(), let d = try? JSONEncoder().encode(self) else { return }
        Self.defaults?.set(d, forKey: Self.clave)
        guard avisar else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: Self.widget)
        if #available(iOS 18.0, *) { ControlCenter.shared.reloadControls(ofKind: Self.control) }
    }

    /// Pregunta al servidor. Si no hay sesión o internet, queda lo último que se supo.
    static func refrescar() async -> EstadoSueno {
        guard Llavero.token != nil, let bebe = Instantanea.leer()?.bebe,
              let suenos = try? await Repositorios.actual.suenos(bebeId: bebe.id) else { return leer() }
        let e = EstadoSueno(suenos)
        e.guardar(avisar: false)
        return e
    }

    // MARK: Anotar desde fuera de la app

    /// Solo anota (sin tocar el cronómetro): lo usa el widget, porque un widget normal no puede iniciar una
    /// Live Activity y, si lo intenta, iOS abre la app en vez de ejecutar el botón.
    static func registrarDurmio() async throws { try await registrar("iniciar") { $0.inicio != nil } }

    /// Anota y además prende o apaga el cronómetro. Lo usan el botón del propio cronómetro y el control (iOS 18),
    /// que sí pueden iniciar la Live Activity desde la pantalla bloqueada sin abrir la app.
    static func anotarDurmio() async throws {
        let e = try await registrar("iniciar") { $0.inicio != nil }
        await CronometroSueno.sincronizar(inicio: e.inicio, nombre: Instantanea.leer()?.bebe.nombre ?? "")
    }

    static func anotarDesperto() async throws {
        let e = try await registrar("terminar") { $0.inicio == nil }
        await CronometroSueno.sincronizar(inicio: e.inicio, nombre: Instantanea.leer()?.bebe.nombre ?? "")
    }

    /// Anota en el servidor y guarda el estado (eso recarga el widget y el control). No toca la Live Activity.
    /// Si falla porque el otro teléfono ya lo había anotado, no es un error: se muestra lo que quedó.
    @discardableResult
    private static func registrar(_ accion: String, yaEstaba: (EstadoSueno) -> Bool) async throws -> EstadoSueno {
        guard Llavero.token != nil, let bebe = Instantanea.leer()?.bebe else {
            EstadoSueno().guardar()
            throw ErrorAPI.servidor("Primero entra a Michi en la app.")
        }
        let estado: EstadoSueno
        do {
            let s = try await Repositorios.actual.marcarSueno(bebeId: bebe.id, accion: accion, en: .now)
            estado = s.enCurso ? EstadoSueno(inicio: s.inicio, desperto: leer().desperto) : EstadoSueno(desperto: s.fin)
        } catch {
            estado = EstadoSueno(try await Repositorios.actual.suenos(bebeId: bebe.id))
            guard yaEstaba(estado) else { throw error }
        }
        estado.guardar()
        return estado
    }
}

// Botones del WIDGET: AppIntent normal que SOLO anota, sin iniciar la Live Activity. Así corre en el proceso
// del widget y no abre la app (un widget normal no puede iniciar una Live Activity; si lo intenta, iOS abre la app).

struct SeDurmioWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Se durmió"
    static var description = IntentDescription("Anota que se durmió ahora.")
    static var openAppWhenRun = false

    init() {}

    func perform() async throws -> some IntentResult {
        try await EstadoSueno.registrarDurmio()
        return .result()
    }
}

/// "Despertó" desde el propio cronómetro (Live Activity): es `LiveActivityIntent` para poder apagar el cronómetro.
struct DespertoIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Despertó"
    static var description = IntentDescription("Anota que despertó ahora.")

    init() {}

    func perform() async throws -> some IntentResult {
        try await EstadoSueno.anotarDesperto()
        return .result()
    }
}

/// El control de sueño (Centro de control, botones de la pantalla bloqueada y botón de acción). iOS le pasa el valor nuevo.
@available(iOS 18.0, *)
struct AlternarSuenoIntent: SetValueIntent, LiveActivityIntent {
    static var title: LocalizedStringResource = "Cambiar sueño"
    static var isDiscoverable = false

    @Parameter(title: "Durmiendo")
    var value: Bool

    init() {}

    func perform() async throws -> some IntentResult {
        if value { try await EstadoSueno.anotarDurmio() } else { try await EstadoSueno.anotarDesperto() }
        return .result()
    }
}
