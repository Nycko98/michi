import Foundation

/// Resumen de un día: totales y lo que hizo cada uno. Lo calcula el servidor (/api/datos/resumen),
/// así coincide con la web también cuando uno anotó algo que hizo el otro.
struct ResumenDia: Decodable {
    struct Tomas: Decodable { let n: Int; let ml: Int }
    struct Panales: Decodable { let n: Int; let caca: Int }
    struct Suenos: Decodable { let n: Int; let min: Double }
    struct Juego: Decodable, Identifiable {
        let tipo: String
        let min: Double
        var id: String { tipo }
        var actividad: TipoActividad { TipoActividad(rawValue: tipo) ?? .otro }
        var minutos: Int { Int(min.rounded()) }
    }
    struct Dosis: Decodable, Identifiable {
        let nombre: String
        let dado: Bool
        let por: String?
        let en: Date?
        var id: String { nombre }
    }
    struct Persona: Decodable, Identifiable {
        let id: String
        let nombre: String
        let tomas: Int
        let ml: Int
        let panales: Int
        let cacas: Int?
        let suenos: Int
        let suenoMin: Double?
        let juegos: Int
        let actividades: [Juego]?
        let suplementos: [String]?
        let hitos: [String]?

        enum CodingKeys: String, CodingKey {
            case id, nombre, tomas, ml, panales, cacas, suenos, juegos, actividades, suplementos, hitos
            case suenoMin = "sueno_min"
        }
    }

    let metaMl: Int
    let tomas: Tomas
    let panales: Panales
    let sueno: Suenos
    let juegos: [Juego]?
    let suplementos: [Dosis]?
    let hitos: [String]?
    let miembros: [Persona]

    enum CodingKeys: String, CodingKey {
        case tomas, panales, sueno, juegos, suplementos, hitos, miembros
        case metaMl = "meta_ml"
    }
}

protocol RepositorioResumen {
    /// `dia` = "AAAA-MM-DD".
    func resumen(bebeId: String, dia: String) async throws -> ResumenDia
}

extension API: RepositorioResumen {
    func resumen(bebeId: String, dia: String) async throws -> ResumenDia {
        try decoder.decode(ResumenDia.self, from: try await pedir("/api/datos/resumen?bebe=\(bebeId)&dia=\(dia)"))
    }
}
