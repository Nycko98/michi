import SwiftUI

/// Cápsula de vidrio con ‹ día › para moverse entre días (Tomas y Pañales). La flecha › se apaga en hoy.
struct SelectorDia: View {
    let etiqueta: String
    let esHoy: Bool
    let mover: (Int) -> Void

    var body: some View {
        HStack {
            Button { mover(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Día anterior")
            Spacer()
            Text(etiqueta)
                .font(.headline)
                .foregroundStyle(Color.michiTexto)
                .contentTransition(.opacity)
            Spacer()
            Button { mover(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .disabled(esHoy)
            .accessibilityLabel("Día siguiente")
        }
        .buttonStyle(EstiloPresion())
        .font(.headline)
        .foregroundStyle(Color.michiPrimario)
        .fondoVidrio(en: Capsule())
    }
}
