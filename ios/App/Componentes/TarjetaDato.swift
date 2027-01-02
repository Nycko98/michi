import SwiftUI

/// Tarjeta chica de Hoy: título, valor grande y detalle. Puede ser oscura (sueño) o destacar el valor.
struct TarjetaDato: View {
    let titulo: String
    let valor: String
    let detalle: String
    var oscura = false
    var destacado = false
    /// Dibujo de la versión cute, arriba a la derecha (solo con el tema Acuarela).
    var dibujo: Dibujo? = nil

    private var acuarela: Bool { Apariencia.compartida.esAcuarela }
    /// En la versión cute todas las tarjetas chicas son claras, con su dibujo.
    private var oscura_: Bool { oscura && !acuarela }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(oscura_ ? .white.opacity(0.8) : Color.michiTenue)
                .padding(.trailing, acuarela && dibujo != nil ? 34 : 0)
            Text(valor)
                .font(acuarela ? Font.michiRedonda(22, relativa: .title3) : Font.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(destacado ? Color.michiPrimario : (oscura_ ? .white : Color.michiTexto))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(detalle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(oscura_ ? .white.opacity(0.9) : (acuarela ? Color.michiTenue : Color.michiTexto))
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if acuarela, let dibujo {
                DibujoAcuarela(dibujo, tamano: 38).padding(7)
            }
        }
        .background {
            if oscura_ {
                RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0x2B2340))
            } else {
                Color.clear.fondoSolido(en: .rect(cornerRadius: acuarela ? 22 : 16))
            }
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
