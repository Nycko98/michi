import SwiftUI

// MARK: - Versión cute (tema Acuarela)
// Dibujos de bebé pintados en acuarela (Assets.xcassets/Acuarela), colores pasteles por sección,
// títulos en Fredoka y botones como pinceladas con texto oscuro. Los dibujos solo aparecen con el
// tema Acuarela: con los otros temas la app se ve como antes.

extension Apariencia {
    /// true con el tema Acuarela (la versión cute).
    var esAcuarela: Bool { tema == .acuarela }
}

extension Color {
    /// Tinta de la versión cute: el texto oscuro que va sobre los pasteles (también en modo oscuro).
    static let michiTinta = Color(hex: 0x4A3540)
}

extension Font {
    /// Letra redonda de los títulos y números grandes. Con otro tema, la redondeada del sistema.
    static func michiRedonda(_ tamano: CGFloat, relativa: Font.TextStyle = .title) -> Font {
        if Apariencia.compartida.esAcuarela {
            return .custom("Fredoka-SemiBold", size: tamano, relativeTo: relativa)
        }
        return .system(size: tamano, weight: .heavy, design: .rounded)
    }
}

/// Un color pastel de la versión cute, con su mancha y su pincelada.
enum Pastel: String {
    case rosa, amarillo, lila, menta, cielo, durazno

    var color: Color {
        switch self {
        case .rosa: Color(hex: 0xF2A2B6)
        case .amarillo: Color(hex: 0xF6D98C)
        case .lila: Color(hex: 0xC8B6EA)
        case .menta: Color(hex: 0xA9D9BD)
        case .cielo: Color(hex: 0xA7CCEB)
        case .durazno: Color(hex: 0xF7C4A2)
        }
    }

    /// Fondo claro de las tarjetas grandes de cada sección.
    var fondo: Color {
        switch self {
        case .rosa: Color(claro: 0xFDEBEF, oscuro: 0x3A2631)
        case .amarillo: Color(claro: 0xFFF3D6, oscuro: 0x3A3222)
        case .lila: Color(claro: 0xF1EAFB, oscuro: 0x2F2944)
        case .menta: Color(claro: 0xE6F4EC, oscuro: 0x22362C)
        case .cielo: Color(claro: 0xE6F0FA, oscuro: 0x22303F)
        case .durazno: Color(claro: 0xFDEDE2, oscuro: 0x3A2A22)
        }
    }

    var mancha: String {
        switch self {
        case .amarillo: "mancha-amarilla"
        default: "mancha-\(rawValue)"
        }
    }

    var pincel: String {
        switch self {
        case .durazno: "pincel-amarillo"
        default: "pincel-\(rawValue)"
        }
    }
}

/// Los dibujos en acuarela (imágenes en Assets.xcassets/Acuarela).
enum Dibujo: String {
    case bebe, bebeDormida = "bebe-dormida", mamadera, panal, luna, lunaDespierta = "luna-despierta"
    case sol, solDormido = "sol-dormido", nube, nubeBebe = "nube-bebe", osito, sonajero
    case libroEstrella = "libro-estrella", bolso, movil, tortuga, patito, libro, nota, coche, gimnasio
    case gota, caca, gotaAmarilla = "gota-amarilla", corazon, corazonMenta = "corazon-menta", estrella, grafico

    var imagen: String { "dibujo-\(rawValue)" }
}

/// Un dibujo, opcionalmente sobre una mancha de acuarela.
struct DibujoAcuarela: View {
    let dibujo: Dibujo
    var tamano: CGFloat = 44
    var mancha: Pastel?

    init(_ dibujo: Dibujo, tamano: CGFloat = 44, mancha: Pastel? = nil) {
        self.dibujo = dibujo
        self.tamano = tamano
        self.mancha = mancha
    }

    var body: some View {
        ZStack {
            if let mancha {
                Image(mancha.mancha).resizable().scaledToFit()
                    .frame(width: tamano * 1.15, height: tamano * 1.15)
            }
            Image(dibujo.imagen).resizable().scaledToFit()
                .frame(width: mancha == nil ? tamano : tamano * 0.82, height: mancha == nil ? tamano : tamano * 0.82)
        }
        .frame(width: tamano, height: tamano)
        .accessibilityHidden(true)
    }
}

/// Mancha grande de fondo para las tarjetas destacadas.
struct ManchaAcuarela: View {
    let pastel: Pastel
    var tamano: CGFloat = 240

    var body: some View {
        Image(pastel.mancha).resizable().scaledToFit()
            .frame(width: tamano, height: tamano)
            .accessibilityHidden(true)
    }
}

/// Botón como pincelada: fondo pintado en pastel y texto en tinta oscura, para que se lea bien.
struct EstiloPincelada: ButtonStyle {
    var pastel: Pastel = .rosa
    /// Más transparente, para botones secundarios (Anotar toma en Hoy).
    var suave = false
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.michiTinta)
            .background {
                Image(pastel.pincel).resizable()
                    .opacity(suave ? 0.6 : 1)
            }
            .contentShape(.capsule)
            .opacity(activo ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

extension TipoActividad {
    var dibujo: Dibujo {
        switch self {
        case .tummy: .tortuga
        case .gimnasio: .gimnasio
        case .lectura: .libro
        case .musica: .nota
        case .bano: .patito
        case .paseo: .coche
        case .piel: .corazon
        case .gorjeos: .bebe
        case .estimulacion: .sonajero
        case .pantalla: .estrella
        case .otro: .sonajero
        }
    }

    var pastel: Pastel {
        switch self {
        case .tummy, .gimnasio: .menta
        case .lectura: .cielo
        case .musica, .estimulacion: .lila
        case .bano, .pantalla: .amarillo
        case .paseo, .piel, .gorjeos, .otro: .rosa
        }
    }
}

extension SeccionMas {
    var dibujo: Dibujo {
        switch self {
        case .salud: .osito
        case .juegos: .tortuga
        case .hitos: .libroEstrella
        case .resumen: .sol
        case .bolso: .bolso
        case .ajustes: .movil
        }
    }

    var pastel: Pastel {
        switch self {
        case .salud, .juegos: .menta
        case .hitos: .lila
        case .resumen: .amarillo
        case .bolso: .rosa
        case .ajustes: .cielo
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack { DibujoAcuarela(.bebe, tamano: 80, mancha: .rosa); DibujoAcuarela(.osito, tamano: 60) }
        Button {} label: { Text("Anotar 90 ml").font(.title3.weight(.black)).frame(maxWidth: .infinity, minHeight: 52) }
            .buttonStyle(EstiloPincelada())
    }
    .padding()
}
