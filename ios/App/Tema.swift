import SwiftUI
import UIKit

/// Colores de la web (globals.css, tema Rosado), con su versión oscura.
extension Color {
    static let michiPrimario = Color(hex: 0xE5577E)
    static let michiOk = Color(hex: 0x3BAA7E)
    static let michiFondo = Color(claro: 0xFFF7F9, oscuro: 0x1C1218)
    static let michiTexto = Color(claro: 0x3A2030, oscuro: 0xFBEFF3)
    static let michiTenue = Color(claro: 0x86647A, oscuro: 0xC4A9B6)
    static let michiBorde = Color(claro: 0xF3D3DE, oscuro: 0x46303B)
    static let michiSuave = Color(claro: 0xFCE7EE, oscuro: 0x33202B)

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

/// El anillo de la meta, igual que en la web (anillo.tsx): pista del color del borde, trazo de 8 % del ancho,
/// punta redondeada, empieza arriba, verde al cumplir la meta. Al centro: total grande, estado y meta.
struct Anillo: View {
    let total: Int
    let meta: Int

    var body: some View {
        let ok = total >= meta
        let color: Color = ok ? .michiOk : .michiPrimario
        let progreso = min(1, Double(total) / Double(max(1, meta)))
        ZStack {
            Circle().inset(by: 10).stroke(Color.michiBorde, lineWidth: 20)
            Circle().inset(by: 10)
                .trim(from: 0, to: progreso)
                .stroke(color, style: StrokeStyle(lineWidth: 20, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.5), value: progreso)
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(total)").font(.system(size: 52, weight: .black, design: .rounded)).monospacedDigit()
                    Text("ml").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(Color.michiTenue)
                }
                Text(ok ? (total > meta ? "Meta cumplida (+\(total - meta) ml)" : "Meta cumplida") : "Faltan \(meta - total) ml")
                    .font(.system(.headline, design: .rounded).weight(.heavy))
                    .foregroundStyle(color)
                Text("Meta: \(meta) ml").font(.subheadline).foregroundStyle(Color.michiTenue)
            }
        }
        .frame(width: 250, height: 250)
        .accessibilityElement(children: .combine)
    }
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
    /// Fondo de vidrio: Liquid Glass en iOS 26 o más nuevo, material en iOS 17–18,
    /// y sólido si el iPhone tiene "Reducir transparencia" (§14 Accesibilidad).
    func fondoVidrio<S: Shape>(_ material: Material = .ultraThinMaterial, en forma: S) -> some View {
        modifier(FondoVidrio(material: material, forma: forma))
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
