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
