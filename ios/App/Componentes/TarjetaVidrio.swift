import SwiftUI

/// Tarjeta de vidrio: fondo translúcido con desenfoque, borde suave y esquinas redondeadas
struct TarjetaVidrio<Contenido: View>: View {
    var relleno: CGFloat = 16
    @ViewBuilder var contenido: Contenido
    
    var body: some View {
        contenido
            .padding(relleno)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(.white.opacity(0.6), lineWidth: 1)
            }
            .shadow(color: Color.michiPrimario.opacity(0.08), radius: 12, y: 6)
    }
}

#Preview {
    ZStack {
        FondoMichi()
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 4) {
                Text("Último pañal").font(.subheadline).foregroundStyle(Color.michiTenue)
                Text("hace 55 min").font(.title2.bold())
            }
        }
        .padding()
    }
}
