import SwiftUI
import UIKit

/// Colores de la app según el tema elegido en Ajustes. Son `var` y leen `Apariencia`:
/// así, al cambiar de tema, SwiftUI redibuja solo las vistas que los usan.
extension Color {
    static var michiPrimario: Color { Apariencia.compartida.tema.paleta.primario }
    static var michiFondo: Color { Apariencia.compartida.tema.paleta.fondo }
    static var michiTexto: Color { Apariencia.compartida.tema.paleta.texto }
    static var michiTenue: Color { Apariencia.compartida.tema.paleta.tenue }
    static var michiBorde: Color { Apariencia.compartida.tema.paleta.borde }
    static var michiSuave: Color { Apariencia.compartida.tema.paleta.suave }
    static let michiOk = Color(hex: 0x3BAA7E)
    /// Fondo sólido de las tarjetas de contenido (el vidrio queda solo para el chrome: barra, hojas, controles).
    static var michiTarjeta: Color {
        Apariencia.compartida.esAcuarela ? Color(claro: 0xFFFFFF, oscuro: 0x2A2538) : Color(claro: 0xFFFFFF, oscuro: 0x201A20)
    }

    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    init(claro: UInt32, oscuro: UInt32) {
        self.init(UIColor { rasgos in
            let hex = rasgos.userInterfaceStyle == .dark ? oscuro : claro
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

// MARK: - Apariencia

/// Tema de color y modo claro u oscuro. Se guardan solo en este iPhone, igual que en la web.
@Observable
final class Apariencia {
    static let compartida = Apariencia()

    var tema: TemaMichi { didSet { UserDefaults.standard.set(tema.rawValue, forKey: "tema") } }
    var modo: ModoMichi { didSet { UserDefaults.standard.set(modo.rawValue, forKey: "modo") } }
    /// Con qué se abre el editor de tomas: true = calculadora, false = mamadera.
    var anotarConTeclado: Bool { didSet { UserDefaults.standard.set(anotarConTeclado, forKey: "anotarConTeclado") } }

    private init() {
        // La versión cute (Acuarela) queda puesta una vez para todos; después se puede cambiar en Ajustes.
        if !UserDefaults.standard.bool(forKey: "acuarelaPuesta") {
            UserDefaults.standard.set(true, forKey: "acuarelaPuesta")
            UserDefaults.standard.set(TemaMichi.acuarela.rawValue, forKey: "tema")
        }
        tema = UserDefaults.standard.string(forKey: "tema").flatMap(TemaMichi.init(rawValue:)) ?? .acuarela
        modo = UserDefaults.standard.string(forKey: "modo").flatMap(ModoMichi.init(rawValue:)) ?? .automatico
        anotarConTeclado = UserDefaults.standard.bool(forKey: "anotarConTeclado")
    }
}

enum ModoMichi: String, CaseIterable, Identifiable {
    case automatico, claro, oscuro

    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .automatico: "Automático"
        case .claro: "Claro"
        case .oscuro: "Oscuro"
        }
    }

    /// nil = el del iPhone.
    var esquema: ColorScheme? {
        switch self {
        case .automatico: nil
        case .claro: .light
        case .oscuro: .dark
        }
    }
}

/// Los temas de la web (globals.css) más "Rosa bebé" (solo app por ahora), cada uno con su versión oscura.
enum TemaMichi: String, CaseIterable, Identifiable {
    case acuarela, rosado, rosabebe, lavanda, menta, cielo, durazno, grafito

    struct Paleta {
        let primario, fondo, texto, tenue, borde, suave: Color
        /// Las otras dos manchas de `FondoMichi`; nil = el color del tema, más suave.
        var mancha2: Color?
        var mancha3: Color?
    }

    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .rosabebe: "Rosa bebé"
        case .acuarela: "Acuarela"
        default: rawValue.capitalized
        }
    }
    var paleta: Paleta { Self.paletas[self]! }

    private static let paletas: [TemaMichi: Paleta] = [
        // Versión cute: fondo crema, tinta café oscura y pasteles. El primario es un rosado más firme
        // para que el texto blanco siga leyéndose donde se usa; los botones grandes van como pinceladas.
        .acuarela: Paleta(primario: Color(claro: 0xC2577D, oscuro: 0xE58FA8), fondo: Color(claro: 0xFFF8F1, oscuro: 0x1F1B2B),
                          texto: Color(claro: 0x4A3540, oscuro: 0xFBF3EA), tenue: Color(claro: 0x80697A, oscuro: 0xCFC2D0),
                          borde: Color(claro: 0xF1E4DE, oscuro: 0x3A3246), suave: Color(claro: 0xFDEBEF, oscuro: 0x3A2A36)),
        .rosado: Paleta(primario: Color(hex: 0xE5577E), fondo: Color(claro: 0xFFF7F9, oscuro: 0x1C1218),
                        texto: Color(claro: 0x3A2030, oscuro: 0xFBEFF3), tenue: Color(claro: 0x86647A, oscuro: 0xC4A9B6),
                        borde: Color(claro: 0xEADFE3, oscuro: 0x3C3138), suave: Color(claro: 0xFCE7EE, oscuro: 0x33202B),
                        mancha2: Color(hex: 0xFFD9C7), mancha3: Color(hex: 0xE8D2FF)),
        // Rosa bebé: el #FFC5D3 que pidió Nico vive en `suave`; el acento va un poco más firme para que el texto blanco se lea.
        .rosabebe: Paleta(primario: Color(claro: 0xE87BA8, oscuro: 0xEC94B6), fondo: Color(claro: 0xFFF6F9, oscuro: 0x1C1318),
                          texto: Color(claro: 0x42232F, oscuro: 0xFBEFF4), tenue: Color(claro: 0x926979, oscuro: 0xCBAABA),
                          borde: Color(claro: 0xF7D4DF, oscuro: 0x3E2F39), suave: Color(claro: 0xFFC5D3, oscuro: 0x3A2430)),
        .lavanda: Paleta(primario: Color(hex: 0x8B6FD6), fondo: Color(claro: 0xF8F6FF, oscuro: 0x17141F),
                         texto: Color(claro: 0x2A2140, oscuro: 0xF1EDFB), tenue: Color(claro: 0x73669A, oscuro: 0xB9AED6),
                         borde: Color(claro: 0xDDD5F5, oscuro: 0x3C3352), suave: Color(claro: 0xECE7FB, oscuro: 0x2C2440)),
        .menta: Paleta(primario: Color(hex: 0x24907F), fondo: Color(claro: 0xF3FBF9, oscuro: 0x111A18),
                       texto: Color(claro: 0x12332E, oscuro: 0xE8F6F3), tenue: Color(claro: 0x5A7D77, oscuro: 0xA3C4BE),
                       borde: Color(claro: 0xC9E8E1, oscuro: 0x2F4540), suave: Color(claro: 0xDCF2ED, oscuro: 0x22332F)),
        .cielo: Paleta(primario: Color(hex: 0x3279BB), fondo: Color(claro: 0xF4F9FE, oscuro: 0x10161D),
                       texto: Color(claro: 0x14283B, oscuro: 0xE9F2FB), tenue: Color(claro: 0x5F7891, oscuro: 0xA6BCD1),
                       borde: Color(claro: 0xCFE2F3, oscuro: 0x2C3B4A), suave: Color(claro: 0xE0EEF9, oscuro: 0x1F2C38)),
        .durazno: Paleta(primario: Color(hex: 0xD96C3F), fondo: Color(claro: 0xFFF8F3, oscuro: 0x1D1511),
                         texto: Color(claro: 0x3D2316, oscuro: 0xFBEEE7), tenue: Color(claro: 0x8A6656, oscuro: 0xCFB1A3),
                         borde: Color(claro: 0xF3D6C6, oscuro: 0x4A362C), suave: Color(claro: 0xFBE7DC, oscuro: 0x352720)),
        // En oscuro la web usa un gris casi blanco con texto negro; aquí los botones llevan texto blanco, así que va más oscuro.
        .grafito: Paleta(primario: Color(claro: 0x4B5563, oscuro: 0x7A8494), fondo: Color(claro: 0xF6F6F7, oscuro: 0x141517),
                         texto: Color(claro: 0x24272C, oscuro: 0xECEEF1), tenue: Color(claro: 0x6B7280, oscuro: 0xA7ADB7),
                         borde: Color(claro: 0xDCDEE2, oscuro: 0x363A40), suave: Color(claro: 0xE8E9EB, oscuro: 0x272A2E)),
    ]
}

// MARK: - Sensación nativa (skill apple-design)

/// Botón que responde en cuanto lo tocas: se achica un poco mientras está presionado (§1 Respuesta).
struct EstiloPresion: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
    }
}

/// Rubber-band: cuanto más pasas el límite, menos te sigue (§9 Límites suaves).
func elastico(_ exceso: CGFloat, dimension: CGFloat, constante: CGFloat = 0.55) -> CGFloat {
    (exceso * dimension * constante) / (dimension + constante * abs(exceso))
}

extension View {
    /// Acción principal de una hoja (Anotar/Guardar): Liquid Glass teñido en iOS 26, prominente sólido en iOS 17–18.
    @ViewBuilder
    func botonPrincipal() -> some View {
        if Apariencia.compartida.esAcuarela {
            buttonStyle(EstiloPincelada(pastel: .rosa))
        } else {
            if #available(iOS 26, *) {
                buttonStyle(.glassProminent).tint(.michiPrimario)
            } else {
                buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 18)).tint(.michiPrimario)
            }
        }
    }

    /// Acción destructiva secundaria (Borrar): vidrio claro teñido de rojo en iOS 26, bordeado rojo en iOS 17–18.
    @ViewBuilder
    func botonBorrar() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glass).tint(.red)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 18)).tint(.red)
        }
    }

    /// Fondo sólido con borde finito, para las tarjetas y filas de contenido.
    func fondoSolido<S: InsettableShape>(en forma: S) -> some View {
        modifier(FondoSolido(forma: forma))
    }

    /// Fondo de vidrio: Liquid Glass en iOS 26 o más nuevo, material en iOS 17–18,
    /// y sólido si el iPhone tiene "Reducir transparencia" (§14 Accesibilidad).
    func fondoVidrio<S: Shape>(_ material: Material = .ultraThinMaterial, en forma: S) -> some View {
        modifier(FondoVidrio(material: material, forma: forma))
    }
}

/// Tarjeta sólida: con borde finito, o con sombra suave y sin borde en la versión cute.
private struct FondoSolido<S: InsettableShape>: ViewModifier {
    let forma: S

    @ViewBuilder
    func body(content: Content) -> some View {
        if Apariencia.compartida.esAcuarela {
            // La sombra va en la forma del fondo, no en el contenido (si no, el texto también tendría sombra).
            content
                .background {
                    forma.fill(Color.michiTarjeta)
                        .shadow(color: Color(hex: 0x96646E).opacity(0.10), radius: 10, y: 5)
                }
        } else {
            content
                .background(Color.michiTarjeta, in: forma)
                .overlay { forma.strokeBorder(Color.michiBorde, lineWidth: 1) }
        }
    }
}

private struct FondoVidrio<S: Shape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var sinTransparencia
    let material: Material
    let forma: S

    @ViewBuilder
    func body(content: Content) -> some View {
        if sinTransparencia {
            content.background(Color(.secondarySystemGroupedBackground), in: forma)
        } else {
            if #available(iOS 26, *) {
                // Liquid Glass de verdad, el mismo material de la barra de pestañas.
                content.glassEffect(.regular, in: forma)
            } else {
                content.background(material, in: forma)
            }
        }
    }
}
