import SwiftUI

struct TecladoMl: View {
    @Binding var valor: String
    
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
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 18))
    }
    
    private var cantidadesRepetidas: some View {
        HStack(spacing: 6) {
            ForEach(rapidos, id: \.self) { n in
                Button { poner(String(n)) } label: {
                    Text("\(n)")
                        .font(.subheadline.weight(.heavy))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(.ultraThinMaterial, in: .capsule)
                }
                .buttonStyle(.plain)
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
                    .background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tecla == "⌫" ? "Borrar" : tecla == "C" ? "Limpiar" : tecla)
            }
        }
    }
    
    // MARK: Lógica
    
    private func tocar(_ tecla: String) {
        switch tecla {
        case "C": poner("")
        case "⌫": poner(String(valor.dropLast()))
        default: poner(valor + tecla)
        
        }
    }
    
    private func poner(_ nuevo: String) {
        let sinCeros = nuevo.drop { $0 == "0" }
        withAnimation(.snappy) {
            valor = String(sinCeros.prefix(4))
        }
    }
}

#Preview {
    @Previewable @State var valor = "90"
    ZStack {
        FondoMichi()
        TecladoMl(valor: $valor).padding()
    }
}
