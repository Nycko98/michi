import SwiftUI

struct Chip: View {
    let texto: String
    var punto: Color? = nil
    let elegido: Bool
    let accion: () -> Void
    
    var body: some View {
        Button(action: accion) {
            HStack(spacing: 6) {
                if let punto {
                    Circle()
                        .fill(punto)
                        .frame(width: 12, height: 12)
                        .overlay { Circle().strokeBorder(.black.opacity(0.15)) }
                }
                Text(texto)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(elegido ? (Apariencia.compartida.esAcuarela ? Color.michiTinta : .white) : Color.michiTexto)
            .background(elegido ? AnyShapeStyle(Apariencia.compartida.esAcuarela ? Color(hex: 0xF6C2CF) : Color.michiPrimario)
                                : AnyShapeStyle(.ultraThinMaterial), in: .capsule)
        }
        .buttonStyle(EstiloPresion())
        .accessibilityAddTraits(elegido ? .isSelected : [])
    }
}

#Preview {
    HStack {
        Chip(texto: "Amarilla", punto: Color(hex: 0xE0B23A), elegido: true) {}
        Chip(texto: "Verde", punto: Color(hex: 0x6F8F3A), elegido: false) {}
    }
    .padding()
}
