import Foundation

struct Suplemento: Codable, Identifiable, Hashable {
    let id: String
    let nombre: String
    let dosis: String
    let activo: Bool
    let horaAviso: String
    let horaLimite: String
    var dadoEn: Date?
    var dadoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, nombre, dosis, activo
        case horaAviso = "hora_aviso"
        case horaLimite = "hora_limite"
        case dadoEn = "dado_en"
        case dadoPor = "dado_por"
    }

    var dado: Bool { dadoEn != nil }

    var horario: String { "entre las \(horaAviso.prefix(5)) y las \(horaLimite.prefix(5))" }

    func toca(zona: TimeZone, ahora: Date = .now) -> Bool {
        !dado && Dia.hora(ahora, zona: zona) >= String(horaAviso.prefix(5))
    }
}
