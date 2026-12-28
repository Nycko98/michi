import Foundation

/// Una cosa de la lista del bolso.
struct ItemBolso: Decodable, Identifiable, Hashable {
    let id: String
    var texto: String
    var marcado: Bool
    var marcadoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, texto, marcado
        case marcadoPor = "marcado_por"
    }
}

enum AccionBolso: String {
    case marcar, desmarcar, agregar, renombrar, borrar, reiniciar
}

protocol RepositorioBolso {
    func bolso(bebeId: String) async throws -> [ItemBolso]
    func accionBolso(bebeId: String, _ accion: AccionBolso, id: String?, texto: String?) async throws
}

extension API: RepositorioBolso {
    func bolso(bebeId: String) async throws -> [ItemBolso] {
        try decoder.decode([ItemBolso].self, from: try await pedir("/api/datos/bolso?bebe=\(bebeId)"))
    }

    func accionBolso(bebeId: String, _ accion: AccionBolso, id: String?, texto: String?) async throws {
        _ = try await pedir("/api/datos/bolso", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "accion": accion.rawValue, "id": id, "texto": texto,
        ])
    }
}
