import SwiftUI

/// Encabezado de cada pestaña, igual al de Hoy: línea chica arriba, título grande y una acción a la derecha.
/// Reemplaza la barra de navegación para aprovechar el espacio de arriba.
struct Encabezado<Accion: View>: View {
    let titulo: String
    var subtitulo: String?
    /// Dibujo de la versión cute, a la derecha del título (solo con el tema Acuarela).
    var dibujo: Dibujo?
    var mancha: Pastel
    var accion: Accion

    // Inicializador explícito: con el sintetizado, Xcode no siempre encontraba la versión con dibujo.
    init(titulo: String, subtitulo: String? = nil, dibujo: Dibujo? = nil, mancha: Pastel? = nil,
         @ViewBuilder accion: () -> Accion) {
        self.titulo = titulo
        self.subtitulo = subtitulo
        self.dibujo = dibujo
        self.mancha = mancha ?? Pastel.tema
        self.accion = accion()
    }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitulo {
                    Text(subtitulo)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.michiTenue)
                }
                Text(titulo)
                    .font(.michiRedonda(32))
                    .foregroundStyle(Color.michiTexto)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            if let dibujo, Apariencia.compartida.esAcuarela {
                DibujoAcuarela(dibujo, tamano: 64, mancha: mancha)
                    .padding(.bottom, -4)
            }
            accion
        }
        .padding(.top, 8)
    }
}

/// Botón redondo de vidrio de 44 pt (⊕ de Tomas, Pañales y Sueño).
struct BotonVidrio: View {
    let icono: String
    let etiqueta: String
    var color: Color = .michiPrimario
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .fondoVidrio(en: Circle())
        }
        .buttonStyle(EstiloPresion())
        .accessibilityLabel(etiqueta)
    }
}

extension View {
    /// El encabezado va como "header" de la primera sección de la List: así no lo recorta la esquina
    /// redondeada de la celda y sube con el scroll igual que en Hoy.
    func encabezadoLista() -> some View {
        textCase(nil)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 14, trailing: 0))
    }

    /// Márgenes de la List iguales a los de Hoy (16 pt a los lados, sin espacio extra arriba).
    func margenesComoHoy() -> some View {
        contentMargins(.horizontal, 16, for: .scrollContent)
            .contentMargins(.top, 0, for: .scrollContent)
    }
}

#Preview {
    ZStack {
        FondoMichi()
        Encabezado(titulo: "Tomas", subtitulo: "Hoy · 7 tomas") {
            BotonVidrio(icono: "plus", etiqueta: "Anotar toma") {}
        }
        .padding()
    }
}
