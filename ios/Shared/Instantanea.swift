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

/// Lo último que se vio en la app (tomas, pañales y sueños), guardado en el teléfono para que al abrirla
/// aparezca todo de inmediato mientras responde el servidor.
/// Los suplementos no van a propósito: un "Pendiente" viejo podría hacer que se dé la dosis dos veces.
struct CopiaLocal: Codable, Equatable {
    var bebeId: String
    var tomas: [Toma]
    var panales: [Panal]
    var suenos: [Sueno]

    /// Escribe y borra de a uno y fuera del hilo principal, para no trabar la pantalla.
    private static let cola = DispatchQueue(label: "cl.nycko.michi.copia", qos: .utility)
    private static var archivo: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("copia.json")
    }

    static func leer() -> CopiaLocal? {
        guard let u = archivo, let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(CopiaLocal.self, from: d)
    }

    func guardar() {
        Self.cola.async {
            guard let u = Self.archivo, let d = try? JSONEncoder().encode(self) else { return }
            try? d.write(to: u, options: [.atomic, .completeFileProtection])
        }
    }

    static func borrar() {
        cola.async { if let u = archivo { try? FileManager.default.removeItem(at: u) } }
    }
}
