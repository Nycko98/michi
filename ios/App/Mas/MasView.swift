import SwiftUI

enum SeccionMas: String, CaseIterable, Identifiable {
    case salud, juegos, hitos, resumen, bolso, ajustes

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .salud: "Salud"
        case .juegos: "Juegos"
        case .hitos: "Hitos y diario"
        case .resumen: "Resumen del día"
        case .bolso: "Bolso"
        case .ajustes: "Ajustes"
        }
    }

    var detalle: String {
        switch self {
        case .salud: "Citas, vacunas y crecimiento"
        case .juegos: "Boca abajo, lectura, paseo"
        case .hitos: "Primeras veces y lo que funcionó"
        case .resumen: "Leche, pañales y sueño juntos"
        case .bolso: "Lo que hay que llevar"
        case .ajustes: "Meta, familia, suplementos y cuenta"
        }
    }

    var icono: String {
        switch self {
        case .salud: "heart.fill"
        case .juegos: "puzzlepiece.fill"
        case .hitos: "star.fill"
        case .resumen: "chart.bar.fill"
        case .bolso: "bag.fill"
        case .ajustes: "gearshape.fill"
        }
    }

    /// true cuando la pantalla ya existe. Las demás salen apagadas.
    var lista: Bool { [.ajustes, .salud, .hitos, .resumen].contains(self) }
}

/// La hoja que se levanta al tocar Más.
struct HojaMas: View {
    @Environment(Modelo.self) private var modelo
    let elegir: (SeccionMas) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(modelo.bebe?.nombre ?? "Más")
                    .font(.system(.title, design: .rounded).weight(.heavy))
                    .foregroundStyle(Color.michiTexto)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(SeccionMas.allCases) { seccion in
                        Button { elegir(seccion) } label: {
                            FilaMas(seccion: seccion)
                        }
                        .buttonStyle(EstiloPresion())
                        .disabled(!seccion.lista)

                        if seccion != SeccionMas.allCases.last { Divider() }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(520), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground { FondoMichi() }
    }
}

private struct FilaMas: View {
    let seccion: SeccionMas

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: seccion.icono)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.michiPrimario)
                .frame(width: 40, height: 40)
                .background(Color.michiPrimario.opacity(0.12), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(seccion.titulo)
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.michiTexto)
                Text(seccion.lista ? seccion.detalle : "Muy pronto")
                    .font(.subheadline)
                    .foregroundStyle(Color.michiTenue)
            }
            Spacer()
            if seccion.lista {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.michiTenue)
            }
        }
        .frame(minHeight: 62)
        .contentShape(Rectangle())
        .opacity(seccion.lista ? 1 : 0.5)
    }
}

/// Lo que muestra la pestaña Más según la sección elegida.
struct ContenidoMas: View {
    let seccion: SeccionMas

    var body: some View {
        switch seccion {
        case .ajustes:
            NavigationStack { AjustesView() }
        case .salud:
            SaludView()
        case .hitos:
            RecuerdosView()
        case .resumen:
            ResumenView()
        default:
            PantallaPendiente(titulo: seccion.titulo, icono: seccion.icono)
        }
    }
}

#Preview("Hoja") {
    Color.clear.sheet(isPresented: .constant(true)) {
        HojaMas { _ in }.environment(Modelo.demo())
    }
}
