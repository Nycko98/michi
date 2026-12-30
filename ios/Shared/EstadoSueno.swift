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

    static func anotarDurmio() async throws {
        try await anotar("iniciar") { $0.inicio != nil }
    }

    static func anotarDesperto() async throws {
        try await anotar("terminar") { $0.inicio == nil }
    }

    /// Si falla porque el otro teléfono ya lo había anotado, no es un error: se muestra lo que quedó.
    private static func anotar(_ accion: String, yaEstaba: (EstadoSueno) -> Bool) async throws {
        guard Llavero.token != nil, let bebe = Instantanea.leer()?.bebe else {
            EstadoSueno().guardar()
            await CronometroSueno.terminar()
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
        await CronometroSueno.sincronizar(inicio: estado.inicio, nombre: bebe.nombre)
    }
}

// Son `LiveActivityIntent` para que iOS los ejecute en la app: es lo que permite prender el cronómetro sin abrirla.

/// "Se durmió", desde el widget de sueño.
struct SeDurmioIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Se durmió"
    static var description = IntentDescription("Anota que se durmió ahora.")

    init() {}

    func perform() async throws -> some IntentResult {
        try await EstadoSueno.anotarDurmio()
        return .result()
    }
}

/// "Despertó", desde el cronómetro y el widget de sueño.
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
