import Foundation

/// Juegos y actividades, con los mismos códigos del servidor.
enum TipoActividad: String, Codable, CaseIterable, Identifiable {
    case tummy, gimnasio, lectura, musica, bano, paseo, piel, gorjeos, estimulacion, pantalla, otro

    var id: String { rawValue }

    var texto: String {
        switch self {
        case .tummy: "Boca abajo"
        case .gimnasio: "Gimnasio"
        case .lectura: "Lectura"
        case .musica: "Música"
        case .bano: "Baño"
        case .paseo: "Paseo"
        case .piel: "Piel a piel"
        case .gorjeos: "Gorjeos"
        case .estimulacion: "Estimulación"
        case .pantalla: "Pantalla"
        case .otro: "Otro juego"
        }
    }

    var icono: String {
        switch self {
        case .tummy: "tortoise.fill"
        case .gimnasio: "figure.play"
        case .lectura: "book.fill"
        case .musica: "music.note"
        case .bano: "bathtub.fill"
        case .paseo: "tree.fill"
        case .piel: "heart.fill"
        case .gorjeos: "bubble.left.fill"
        case .estimulacion: "sparkles"
        case .pantalla: "tv.fill"
        case .otro: "puzzlepiece.fill"
        }
    }
}

/// Un juego con su cronómetro. `fin` nil = en curso.
struct Actividad: Decodable, Identifiable, Hashable {
    let id: String
    let codigo: String
    let inicio: Date
    var fin: Date?
    let nota: String?
    let registradoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, inicio, fin, nota
        case codigo = "tipo"
        case registradoPor = "registrado_por"
    }

    /// Si el servidor suma un tipo nuevo, aquí se ve como "Otro juego" en vez de fallar toda la lista.
    var tipo: TipoActividad { TipoActividad(rawValue: codigo) ?? .otro }
}

protocol RepositorioActividades {
    func actividades(bebeId: String) async throws -> [Actividad]
    func iniciarActividad(bebeId: String, tipo: TipoActividad, en: Date) async throws
    func terminarActividad(bebeId: String, en: Date) async throws
    func guardarActividad(bebeId: String, id: String?, tipo: TipoActividad, inicio: Date, fin: Date?, nota: String) async throws
    func borrarActividad(bebeId: String, id: String) async throws
    /// Minutos al día; 0 = sin límite.
    func guardarLimitePantalla(bebeId: String, minutos: Int) async throws
}

extension API: RepositorioActividades {
    func actividades(bebeId: String) async throws -> [Actividad] {
        try decoder.decode([Actividad].self, from: try await pedir("/api/datos/actividades?bebe=\(bebeId)"))
    }

    func iniciarActividad(bebeId: String, tipo: TipoActividad, en: Date) async throws {
        _ = try await pedir("/api/datos/actividades", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "accion": "iniciar", "tipo": tipo.rawValue, "en": iso.string(from: en),
        ])
    }

    func terminarActividad(bebeId: String, en: Date) async throws {
        _ = try await pedir("/api/datos/actividades", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "accion": "terminar", "en": iso.string(from: en),
        ])
    }

    func guardarActividad(bebeId: String, id: String?, tipo: TipoActividad, inicio: Date, fin: Date?, nota: String) async throws {
        _ = try await pedir("/api/datos/actividades", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "accion": "guardar", "id": id, "tipo": tipo.rawValue, "inicio": iso.string(from: inicio),
            "fin": fin.map { iso.string(from: $0) as Any } ?? NSNull(), "nota": nota,
        ])
    }

    func borrarActividad(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/actividades?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }

    func guardarLimitePantalla(bebeId: String, minutos: Int) async throws {
        _ = try await pedir("/api/datos/bebe", metodo: "PATCH", cuerpo: ["bebeId": bebeId, "limitePantalla": minutos])
    }
}
