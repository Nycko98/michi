import Foundation

enum TipoPanal: String, Codable, CaseIterable, Identifiable {
    case pipi, caca, ambos
    
    var id: String { rawValue }
    
    var texto: String {
        switch self {
        case .pipi: "Pipí"
        case .caca: "Caca"
        case .ambos: "Ambos"
        }
    }
}

enum Consistencia: String, Codable, CaseIterable, Identifiable {
    case liquida, blanda, pastosa, dura
    
    var id: String { rawValue }
    
    var texto: String {
        switch self {
        case .liquida: "Líquida / diarrea"
        case .blanda: "Blanda"
        case .pastosa: "Pastosa"
        case .dura: "Dura / bolitas"
        }
    }
}

enum ColorCaca: String, Codable, CaseIterable, Identifiable {
    case amarilla, verde, cafe, negra, roja, blanca
    
    var id: String { rawValue }
    
    var texto: String {
        switch self {
        case .amarilla: "Amarilla / mostaza"
        case .verde: "Verde"
        case .cafe: "Café"
        case .negra: "Negra"
        case .roja: "Roja / con sangre"
        case .blanca: "Blanca, gris o pálida"
        }
    }
    
    var hex: UInt32 {
        switch self {
        case .amarilla: 0xE0B23A
        case .verde: 0x6F8F3A
        case .cafe: 0x8A5A32
        case .negra: 0x1F1A17
        case .roja: 0xC62828
        case .blanca: 0xE8E4DC
        }
    }
}

struct Panal: Codable, Identifiable, Hashable {
    let id: String
    var cambiadoEn: Date
    var tipo: TipoPanal
    var consistencia: Consistencia?
    var color: ColorCaca?
    var mucosidad: Bool
    var registradoPor: String?
    
    var tieneCaca: Bool { tipo != .pipi }
    
    enum CodingKeys: String, CodingKey {
        case id, tipo, consistencia, color, mucosidad
        case cambiadoEn = "cambiado_en"
        case registradoPor = "registrado_por"
    }
}

struct AlertaCaca: Equatable {
    enum Nivel { case urgente, consultar, atento }
    
    let nivel: Nivel
    let titulo: String
    let texto: String
}

extension Panal {
    static func evaluar(consistencia: Consistencia?, color: ColorCaca?, mucosidad: Bool, diarreasHoy: Int = 0) -> AlertaCaca? {
        switch color {
        case .blanca:
            return AlertaCaca(nivel: .urgente, titulo: "Caca blanca, gris o muy pálida", texto: "Es una señal de alerta: puede indicar un problema del hígado o de la bilis. Consulta hoy mismo con el pediatra o en un servicio de urgencia.")
            
        case .roja:
            return AlertaCaca(nivel: .urgente, titulo: "Caca roja o con sangre",
                              texto: "Puede ser sangre. Consulta hoy con el pediatra; si hay bastante sangre, tiene fiebre o está decaída, ve a urgencia. (Algunos remedios, como la amoxicilina, también pueden teñirla de rojo.)")
        case .negra:
            return AlertaCaca(nivel: .urgente, titulo: "Caca negra",
                              texto: "Pasados los primeros días de vida puede ser sangre digerida. Consulta hoy con el pediatra.")
        default:
            break
        }
        
        if consistencia == .liquida {
            let muchas = diarreasHoy >= 3
            return AlertaCaca(nivel: muchas ? .urgente : .consultar,
                              titulo: muchas ? "Diarrea: ya van \(diarreasHoy) hoy" : "Diarrea",
                              texto: "En guaguas pequeñas la diarrea puede deshidratar. Consulta hoy si se repite, tiene fiebre, vomita, moja menos pañales, tiene la boca seca, llora sin lágrimas o está decaída.")
        }
        
        if mucosidad {
            return AlertaCaca(nivel: .atento, titulo: "Caca con mucosidad",
                              texto: "Suele no ser grave. Si se repite, o viene con sangre, fiebre o diarrea, coméntalo con el pediatra.")
        }
        
        return nil
    }
    
    var alerta: AlertaCaca? {
        tieneCaca ? Panal.evaluar(consistencia: consistencia, color: color, mucosidad: mucosidad) : nil
    }
}
