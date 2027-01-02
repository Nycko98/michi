import SwiftUI

// MARK: - Versión cute (tema Acuarela)
// Dibujos de bebé pintados en acuarela (Assets.xcassets/Acuarela), colores pasteles por sección,
// títulos en Fredoka y botones como pinceladas con texto oscuro. Es el diseño de la app con todos los
// temas: el tema solo cambia el color principal (`Pastel.tema`: leche, botones, chips).

extension Apariencia {
    /// La versión cute vale para todos los temas. Queda como propiedad para que las vistas que todavía
    /// tienen el diseño anterior como respaldo sigan compilando; siempre es true.
    var esAcuarela: Bool { true }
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
    case rosa, amarillo, lila, menta, cielo, durazno, gris

    /// El pastel del tema elegido en Ajustes: es el color principal de la app.
    static var tema: Pastel {
        switch Apariencia.compartida.tema {
        case .rosado, .rosabebe: .rosa
        case .lavanda: .lila
        case .menta: .menta
        case .cielo: .cielo
        case .durazno: .durazno
        case .grafito: .gris
        }
    }

    var color: Color {
        switch self {
        case .rosa: Color(hex: 0xF2A2B6)
        case .amarillo: Color(hex: 0xF6D98C)
        case .lila: Color(hex: 0xC8B6EA)
        case .menta: Color(hex: 0xA9D9BD)
        case .cielo: Color(hex: 0xA7CCEB)
        case .durazno: Color(hex: 0xF7C4A2)
        case .gris: Color(hex: 0xC9CDD4)
        }
    }

    /// Un poco más firme que `color`: anillos y barras de gráficos.
    var fuerte: Color {
        switch self {
        case .rosa: Color(hex: 0xE88DA7)
        case .amarillo: Color(hex: 0xE8C25C)
        case .lila: Color(hex: 0xA993DE)
        case .menta: Color(hex: 0x82CBA2)
        case .cielo: Color(hex: 0x7FB2DE)
        case .durazno: Color(hex: 0xEDA27A)
        case .gris: Color(hex: 0xA3A9B3)
        }
    }

    /// Relleno de lo elegido (chips).
    var claro: Color {
        switch self {
        case .rosa: Color(hex: 0xF6C2CF)
        case .amarillo: Color(hex: 0xF9E6B0)
        case .lila: Color(hex: 0xDCD0F3)
        case .menta: Color(hex: 0xC8E8D5)
        case .cielo: Color(hex: 0xC9DFF3)
        case .durazno: Color(hex: 0xFAD8C2)
        case .gris: Color(hex: 0xDADDE2)
        }
    }

    /// Texto sobre el fondo claro de la sección (se lee bien, con el tono del pastel).
    var tinta: Color {
        switch self {
        case .rosa: Color(claro: 0x8A4A63, oscuro: 0xF4B8C8)
        case .amarillo: Color(claro: 0x7A6030, oscuro: 0xF3DC9C)
        case .lila: Color(claro: 0x5E4A8C, oscuro: 0xD2C4F2)
        case .menta: Color(claro: 0x3F7D5C, oscuro: 0xB8E3CA)
        case .cielo: Color(claro: 0x3B5F86, oscuro: 0xB9D6F0)
        case .durazno: Color(claro: 0x8A5232, oscuro: 0xF6C9AC)
        case .gris: Color(claro: 0x4B5563, oscuro: 0xD4D8DE)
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
        case .gris: Color(claro: 0xF0F1F3, oscuro: 0x2A2C31)
        }
    }

    var mancha: String {
        switch self {
        case .amarillo: "mancha-amarilla"
        default: "mancha-\(rawValue)"
        }
    }

    var pincel: String { "pincel-\(rawValue)" }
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
    var pastel: Pastel = .tema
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
        case .bolso: .tema
        case .ajustes: .cielo
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack { DibujoAcuarela(.bebe, tamano: 80, mancha: Pastel.rosa); DibujoAcuarela(.osito, tamano: 60) }
        Button {} label: { Text("Anotar 90 ml").font(.title3.weight(.black)).frame(maxWidth: .infinity, minHeight: 52) }
            .buttonStyle(EstiloPincelada())
    }
    .padding()
}
