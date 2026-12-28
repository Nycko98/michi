import Foundation
import WidgetKit

/// Último estado conocido (bebé + tomas recientes), guardado en el App Group
/// para que el widget lo muestre al tiro aunque no haya red.
struct Instantanea: Codable {
    var bebe: Bebe
    var tomas: [Toma]
    var actualizada: Date

    private static let clave = "instantanea"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: Config.appGroup) }

    static func leer() -> Instantanea? {
        guard let d = defaults?.data(forKey: clave) else { return nil }
        return try? JSONDecoder().decode(Instantanea.self, from: d)
    }

    static func guardar(bebe: Bebe, tomas: [Toma], avisarWidget: Bool = true) {
        // Solo los últimos 2 días: es lo que el widget necesita.
        let corte = Date.now.addingTimeInterval(-2 * 86_400)
        let i = Instantanea(bebe: bebe, tomas: tomas.filter { $0.tomadaEn > corte }, actualizada: .now)
        if let d = try? JSONEncoder().encode(i) { defaults?.set(d, forKey: clave) }
        if avisarWidget { WidgetCenter.shared.reloadAllTimelines() }
    }

    static func borrar() {
        defaults?.removeObject(forKey: clave)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Trae datos frescos del servidor y actualiza la instantánea.
    /// El widget pasa `avisarWidget: false`: ya se está dibujando, y avisarse a sí mismo lo recargaría de nuevo.
    @discardableResult
    static func refrescar(avisarWidget: Bool = true) async throws -> Instantanea? {
        guard Llavero.token != nil, let bebe = try await Repositorios.actual.bebe() else { return nil }
        let tomas = try await Repositorios.actual.tomas(bebeId: bebe.id)
        guardar(bebe: bebe, tomas: tomas, avisarWidget: avisarWidget)
        return leer()
    }

    var deHoy: [Toma] { Dia.tomasDeHoy(tomas, zona: bebe.zona) }
    var totalHoy: Int { Dia.total(deHoy) }
    var faltan: Int { max(0, bebe.metaMl - totalHoy) }
    var ultima: Toma? { tomas.max { $0.tomadaEn < $1.tomadaEn } }
}
