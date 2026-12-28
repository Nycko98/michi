import SwiftUI

/// Fondo de la app: color base + manchas de color suaves, como en los mockup.
/// Las manchas son degradados y no círculos con `blur`: se ven casi igual y cuestan mucho menos de dibujar,
/// sobre todo porque el vidrio va encima y vuelve a desenfocar.
struct FondoMichi: View {
    var body: some View {
        let paleta = Apariencia.compartida.tema.paleta
        let suave = paleta.primario.opacity(0.4)

        paleta.fondo
            .overlay {
                ZStack {
                    Mancha(color: paleta.primario, fuerza: 0.28, radio: 385)
                        .offset(x: -120, y: -300)
                    Mancha(color: paleta.mancha2 ?? suave, fuerza: 0.42, radio: 365)
                        .offset(x: 150, y: -120)
                    Mancha(color: paleta.mancha3 ?? suave, fuerza: 0.42, radio: 420)
                        .offset(x: 80, y: 320)
                }
            }
            .clipped()
            .ignoresSafeArea()
    }
}

/// El fondo de Sueño mientras la bebé duerme.
struct FondoNoche: View {
    var body: some View {
        Color(hex: 0x17143A)
            .overlay {
                ZStack {
                    Mancha(color: Color(hex: 0x6854CD), fuerza: 0.34, radio: 385)
                        .offset(x: -120, y: -300)
                    Mancha(color: Color(hex: 0x3C3282), fuerza: 0.4, radio: 365)
                        .offset(x: 150, y: -120)
                    Mancha(color: Color(hex: 0x2B235A), fuerza: 0.6, radio: 420)
                        .offset(x: 80, y: 320)
                }
            }
            .clipped()
            .ignoresSafeArea()
    }
}

/// Un círculo que se desvanece hacia el borde con la misma curva que deja un desenfoque.
private struct Mancha: View {
    let color: Color
    let fuerza: Double
    let radio: CGFloat

    private static let curva = [1, 0.94, 0.78, 0.56, 0.33, 0.16, 0.06, 0.02, 0]

    var body: some View {
        let paradas = Self.curva.enumerated().map { i, v in
            Gradient.Stop(color: color.opacity(fuerza * v), location: CGFloat(i) / 8)
        }
        RadialGradient(stops: paradas, center: .center, startRadius: 0, endRadius: radio)
            .frame(width: radio * 2, height: radio * 2)
    }
}

#Preview { FondoMichi() }
