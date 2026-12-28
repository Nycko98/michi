import SwiftUI

struct TecladoMl: View {
    @Binding var valor: String
    /// Al abrir, el primer número reemplaza lo que había (si no, 90 y "1" daría 901).
    @State private var reemplaza = true
    
    private let rapidos = [30, 60, 90, 100, 120, 130]
    private let teclas = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "⌫"]
    
    var body: some View {
        VStack(spacing: 10) {
            pantalla
            cantidadesRepetidas
            teclado
        }
        .foregroundStyle(Color.michiTexto)
        .sensoryFeedback(.selection, trigger: valor)
    }
    
    // MARK: Partes
    
    private var pantalla: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(valor.isEmpty ? "0" : valor)
                .font(.system(size: 44, weight: .black, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Spacer()
            Text("ml")
                .font(.headline.weight(.heavy))
                .foregroundStyle(Color.michiTenue)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .fondoVidrio(en: .rect(cornerRadius: 18))
    }
    
    private var cantidadesRepetidas: some View {
        HStack(spacing: 6) {
            ForEach(rapidos, id: \.self) { n in
                Button { poner(String(n)) } label: {
                    Text("\(n)")
                        .font(.subheadline.weight(.heavy))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .fondoVidrio(en: .capsule)
                }
                .buttonStyle(EstiloTecla(forma: Capsule()))
            }
        }
    }
    
    private var teclado: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(teclas, id: \.self) { tecla in
                Button { tocar(tecla) } label: {
                    Group {
                        if tecla == "⌫" {
                            Image(systemName: "delete.left")
                        } else {
                            Text(tecla)
                        }
                    }
                    .font(.title2.weight(.heavy))
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .fondoVidrio(en: .rect(cornerRadius: 16))
                }
                .buttonStyle(EstiloTecla(forma: RoundedRectangle(cornerRadius: 16)))
                .accessibilityLabel(tecla == "⌫" ? "Borrar" : tecla == "C" ? "Limpiar" : tecla)
            }
        }
    }
    
    // MARK: Lógica
    
    private func tocar(_ tecla: String) {
        switch tecla {
        case "C": poner("")
        case "⌫": poner(String(valor.dropLast()))
        default: poner(reemplaza ? tecla : valor + tecla)
        }
        reemplaza = false
    }
    
    private func poner(_ nuevo: String) {
        let sinCeros = nuevo.drop { $0 == "0" }
        withAnimation(.spring(duration: 0.25, bounce: 0)) {
            valor = String(sinCeros.prefix(4))
        }
    }
}

/// Tecla de la calculadora: todo el recuadro responde al toque (no solo el número),
/// y mientras lo presionas se tiñe de rosado y se achica un poco, al instante (apple-design §1).
private struct EstiloTecla<S: Shape>: ButtonStyle {
    let forma: S

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                forma.fill(Color.michiPrimario.opacity(configuration.isPressed ? 0.22 : 0))
                    .allowsHitTesting(false)
            }
            .contentShape(forma)   // el área del toque es el recuadro entero
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.15, bounce: 0), value: configuration.isPressed)
    }
}

#Preview {
    @Previewable @State var valor = "90"
    ZStack {
        FondoMichi()
        TecladoMl(valor: $valor).padding()
    }
}
