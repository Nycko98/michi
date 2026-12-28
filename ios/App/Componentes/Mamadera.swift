import SwiftUI

/// Elegir los ml con la mamadera: arrastrando la leche o con los botones.
struct MamaderaMl: View {
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Binding var ml: Int

    private let rapidos = [60, 90, 120, 150]
    private let columnas = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(ml)")
                        .font(.system(size: 68, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("ml").font(.title3.weight(.heavy)).foregroundStyle(Color.michiTenue)
                }
                LazyVGrid(columns: columnas, spacing: 8) {
                    Chip(texto: "−5", elegido: false) { poner(ml - 5) }
                        .accessibilityLabel("Quitar 5 ml")
                    Chip(texto: "+5", elegido: false) { poner(ml + 5) }
                        .accessibilityLabel("Sumar 5 ml")
                    ForEach(rapidos, id: \.self) { n in
                        Chip(texto: "\(n)", elegido: ml == n) { poner(n) }
                    }
                }
            }
            Mamadera(ml: $ml)
        }
        .foregroundStyle(Color.michiTexto)
        .sensoryFeedback(.selection, trigger: ml)
    }

    private func poner(_ n: Int) {
        withAnimation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.15)) {
            ml = max(0, n)
        }
    }
}

/// El dibujo. La leche sigue al dedo y la cantidad salta de 5 en 5.
private struct Mamadera: View {
    @Binding var ml: Int

    private struct Arrastre { let base: CGFloat; let nivel: CGFloat }

    /// Vive solo mientras el dedo está en la pantalla; al soltar, la leche se acomoda en la marca.
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.35, bounce: 0)))
    private var arrastre: Arrastre? = nil

    private let maximo: CGFloat = 180
    private let escala: CGFloat = 1.1   // puntos de alto por cada ml

    init(ml: Binding<Int>) {
        _ml = ml
    }

    private var nivel: CGFloat { arrastre?.nivel ?? min(CGFloat(ml), maximo) }

    var body: some View {
        ZStack(alignment: .bottom) {
            cuerpo
            tapa.frame(maxHeight: .infinity, alignment: .top)
            perilla.offset(x: 47, y: 15 - nivel * escala)
        }
        .frame(width: 150, height: 300)
        .contentShape(Rectangle())
        .highPriorityGesture(gesto)
        .onChange(of: arrastre?.nivel) { _, nuevo in
            guard let nuevo else { return }
            let redondo = Int((nuevo / 5).rounded()) * 5
            ml = min(Int(maximo), max(0, redondo))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mamadera")
        .accessibilityValue("\(ml) mililitros")
        .accessibilityAdjustableAction { direccion in
            switch direccion {
            case .increment: ml += 5
            case .decrement: ml = max(0, ml - 5)
            @unknown default: break
            }
        }
    }

    private var gesto: some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($arrastre) { dedo, estado, _ in
                let base = estado?.base ?? min(CGFloat(ml), maximo)
                var n = base - dedo.translation.height / escala
                if n > maximo { n = maximo + elastico(n - maximo, dimension: 20) }
                if n < 0 { n = 0 }
                estado = Arrastre(base: base, nivel: n)
            }
    }

    private var cuerpo: some View {
        let forma = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return forma
            .fill(Color(hex: 0xFBE4EB))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color(hex: 0xFFFDF3))
                    .overlay(alignment: .top) { Color(hex: 0xF3DDB3).frame(height: 3) }
                    .frame(height: nivel * escala)
            }
            .overlay(alignment: .bottomLeading) { marcas }
            .clipShape(forma)
            .overlay { forma.strokeBorder(Color.michiPrimario.opacity(0.5), lineWidth: 3) }
            .frame(width: 110, height: 214)
    }

    private var marcas: some View {
        ZStack(alignment: .bottomLeading) {
            ForEach([30, 60, 90, 120, 150], id: \.self) { n in
                HStack(spacing: 5) {
                    Capsule().frame(width: 22, height: 2.5)
                    Text("\(n)").font(.system(size: 13, weight: .bold, design: .rounded))
                }
                .frame(height: 16)
                .offset(y: 8 - CGFloat(n) * escala)
            }
        }
        .foregroundStyle(Color(hex: 0x7A4A60))
    }

    private var tapa: some View {
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 4,
                                   bottomTrailingRadius: 4, topTrailingRadius: 18)
                .fill(Color(hex: 0xEDB887))
                .frame(width: 38, height: 48)
            RoundedRectangle(cornerRadius: 9)
                .fill(Color.michiPrimario)
                .frame(width: 80, height: 34)
        }
    }

    private var perilla: some View {
        Image(systemName: "chevron.up.chevron.down")
            .font(.footnote.weight(.black))
            .foregroundStyle(.white)
            .frame(width: 54, height: 30)
            .background(Color.michiPrimario, in: .capsule)
            .scaleEffect(arrastre == nil ? 1 : 1.12)
    }
}

#Preview {
    @Previewable @State var ml = 90
    ZStack {
        FondoMichi()
        MamaderaMl(ml: $ml).padding()
    }
}
