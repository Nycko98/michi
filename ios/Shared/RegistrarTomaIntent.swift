import AppIntents
import WidgetKit

/// Registra una toma: lo usan los botones del widget y Siri / Atajos ("Registrar toma en Michi").
struct RegistrarTomaIntent: AppIntent {
    static var title: LocalizedStringResource = "Registrar toma"
    static var description = IntentDescription("Anota una toma de leche ahora.")

    @Parameter(title: "Mililitros", inclusiveRange: (1, 1000))
    var ml: Int

    init() {}
    init(ml: Int) { self.ml = ml }

    static var parameterSummary: some ParameterSummary {
        Summary("Registrar \(\.$ml) ml")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard Llavero.token != nil else {
            throw ErrorAPI.servidor("Primero entra a Michi en la app.")
        }
        var inst = Instantanea.leer()
        if inst == nil { inst = try await Instantanea.refrescar() }
        guard let bebe = inst?.bebe else { throw ErrorAPI.servidor("No encontré a la bebé.") }

        try await Repositorios.actual.guardarToma(bebeId: bebe.id, id: UUID().uuidString.lowercased(), en: .now, ml: ml, aprox: false, nueva: true)
        let ahora = try await Instantanea.refrescar()
        let total = ahora?.totalHoy ?? 0
        let faltan = ahora?.faltan ?? 0
        let resto = faltan > 0 ? "Faltan \(faltan) ml para \(bebe.metaMl)." : "¡Meta de \(bebe.metaMl) ml cumplida!"
        return .result(dialog: "Anoté \(ml) ml. Hoy van \(total) ml. \(resto)")
    }
}
