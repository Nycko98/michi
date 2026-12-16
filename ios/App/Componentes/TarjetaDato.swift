import SwiftUI

/// Tarjeta chica de Hoy: título, valor grande y detalle. Puede ser oscura (sueño) o destacar el valor.
struct TarjetaDato: View {
    let titulo: String
    let valor: String
    let detalle: String
    var oscura = false
    var destacado = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(oscura ? .white.opacity(0.8) : Color.michiTenue)
            Text(valor)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(destacado ? Color.michiPrimario : (oscura ? .white : Color.michiTexto))
            Text(detalle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(oscura ? .white.opacity(0.9) : Color.michiTexto)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if oscura {
                RoundedRectangle(cornerRadius: 22).fill(Color(hex: 0x2B2340))
            } else {
                RoundedRectangle(cornerRadius: 22).fill(.ultraThinMaterial)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(.white.opacity(oscura ? 0 : 0.6))
        }
    }
}

#Preview {
    ZStack {
        FondoMichi()
        HStack {
            TarjetaDato(titulo: "Último pañal", valor: "hace 55 min", detalle: "Pipí · Mamá")
            TarjetaDato(titulo: "Despierta hace", valor: "1 h 12 min", detalle: "Durmió 9 h 40", oscura: true)
        }
        .padding()
    }
}
