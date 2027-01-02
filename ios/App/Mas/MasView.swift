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
}

/// Alto del contenido, para ajustar la hoja al menú (6 filas) y no dejar espacio vacío.
private struct AltoMas: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// La hoja que se levanta al tocar Más.
struct HojaMas: View {
    @Environment(Modelo.self) private var modelo
    let elegir: (SeccionMas) -> Void
    @State private var alto: CGFloat = 480

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    if Apariencia.compartida.esAcuarela {
                        DibujoAcuarela(.bebe, tamano: 64, mancha: Pastel.tema)
                    }
                    Text(modelo.bebe?.nombre ?? "Más")
                        .font(.michiRedonda(30))
                        .foregroundStyle(Color.michiTexto)
                        .accessibilityAddTraits(.isHeader)
                }

                VStack(spacing: 0) {
                    ForEach(SeccionMas.allCases) { seccion in
                        Button { elegir(seccion) } label: {
                            FilaMas(seccion: seccion)
                        }
                        .buttonStyle(EstiloPresion())

                        if seccion != SeccionMas.allCases.last { Divider() }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 8)
            .background { GeometryReader { geo in Color.clear.preference(key: AltoMas.self, value: geo.size.height) } }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(alto), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground { FondoMichi() }
        .onPreferenceChange(AltoMas.self) { alto = min(max($0 + 16, 280), 760) }
    }
}

private struct FilaMas: View {
    let seccion: SeccionMas

    var body: some View {
        HStack(spacing: 12) {
            if Apariencia.compartida.esAcuarela {
                DibujoAcuarela(seccion.dibujo, tamano: 48, mancha: seccion.pastel)
            } else {
                Image(systemName: seccion.icono)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.michiPrimario)
                    .frame(width: 40, height: 40)
                    .background(Color.michiPrimario.opacity(0.12), in: .rect(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(seccion.titulo)
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.michiTexto)
                Text(seccion.detalle)
                    .font(.subheadline)
                    .foregroundStyle(Color.michiTenue)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.michiTenue)
        }
        .frame(minHeight: 62)
        .contentShape(Rectangle())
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
        case .juegos:
            JuegosView()
        case .bolso:
            BolsoView()
        }
    }
}

#Preview("Hoja") {
    Color.clear.sheet(isPresented: .constant(true)) {
        HojaMas { _ in }.environment(Modelo.demo())
    }
}
