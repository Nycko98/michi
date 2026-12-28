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
