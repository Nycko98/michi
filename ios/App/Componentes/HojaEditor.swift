import SwiftUI

// Piezas comunes de los formularios de Más (Salud, Hitos y diario).

/// El marco común: formulario con Cancelar, Guardar, error y Borrar con confirmación.
struct HojaEditor<Campos: View>: View {
    @Environment(\.dismiss) private var cerrar
    let titulo: String
    let valido: Bool
    let guardar: () async throws -> Void
    var borrar: (() async throws -> Void)?
    @ViewBuilder var campos: Campos

    @State private var ocupado = false
    @State private var error: String?
    @State private var confirmarBorrar = false

    init(titulo: String, valido: Bool, guardar: @escaping () async throws -> Void,
         borrar: (() async throws -> Void)?, @ViewBuilder campos: () -> Campos) {
        self.titulo = titulo; self.valido = valido; self.guardar = guardar; self.borrar = borrar; self.campos = campos()
    }

    var body: some View {
        NavigationStack {
            Form {
                campos
                if let error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
                if borrar != nil {
                    Section { Button("Borrar", role: .destructive) { confirmarBorrar = true }.disabled(ocupado) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button { hacer(guardar) } label: {
                    Text("Guardar")
                        .font(.title3.weight(.black))
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .botonPrincipal()
                .disabled(!valido || ocupado)
                .padding(.horizontal)
                .padding(.top, 6)
                .background(FondoMichi().ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
            }
            .confirmationDialog("¿Borrar este registro?", isPresented: $confirmarBorrar, titleVisibility: .visible) {
                Button("Borrar", role: .destructive) { if let borrar { hacer(borrar) } }
            } message: {
                Text("Se borra para toda la familia. No se puede deshacer.")
            }
        }
    }

    private func hacer(_ accion: @escaping () async throws -> Void) {
        ocupado = true
        error = nil
        Task {
            defer { ocupado = false }
            do {
                try await accion()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                cerrar()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Chips para llenar un nombre con un toque.
struct Sugerencias: View {
    let opciones: [String]
    @Binding var texto: String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(opciones, id: \.self) { o in
                    Button { texto = o } label: {
                        Text(o)
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .foregroundStyle(texto == o ? .white : Color.michiTexto)
                            .background(texto == o ? Color.michiPrimario : Color.michiPrimario.opacity(0.12), in: .capsule)
                    }
                    .buttonStyle(EstiloPresion())
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// Elige un día y lo guarda como "AAAA-MM-DD". Trabaja en UTC para que el día no se corra por la zona horaria.
struct CampoDia: View {
    let titulo: String
    @Binding var dia: String
    var desde: String?
    var hasta: String?

    var body: some View {
        let rango = (desde.map(Dia.fecha) ?? .distantPast)...(hasta.map(Dia.fecha) ?? .distantFuture)
        DatePicker(titulo, selection: Binding(get: { Dia.fecha(dia) }, set: { dia = Dia.clave($0, zona: Dia.zonaUTC) }),
                   in: rango, displayedComponents: .date)
            .environment(\.timeZone, Dia.zonaUTC)
    }
}

/// Pone las vistas una al lado de la otra y baja de línea cuando no caben.
struct Flujo: Layout {
    var espacio: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ancho = proposal.width ?? .infinity
        let r = acomodar(subviews, ancho: ancho)
        return CGSize(width: ancho.isFinite ? ancho : r.ancho, height: r.alto)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (vista, p) in zip(subviews, acomodar(subviews, ancho: bounds.width).puntos) {
            vista.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }

    private func acomodar(_ vistas: Subviews, ancho: CGFloat) -> (puntos: [CGPoint], ancho: CGFloat, alto: CGFloat) {
        var puntos: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, fila: CGFloat = 0, maximo: CGFloat = 0
        for v in vistas {
            let t = v.sizeThatFits(.unspecified)
            if x > 0, x + t.width > ancho { x = 0; y += fila + espacio; fila = 0 }
            puntos.append(CGPoint(x: x, y: y))
            x += t.width + espacio
            fila = max(fila, t.height)
            maximo = max(maximo, x - espacio)
        }
        return (puntos, maximo, y + fila)
    }
}

/// Chip que mide lo que mide su texto (el `Chip` normal ocupa todo el ancho de su columna).
struct ChipTexto: View {
    let texto: String
    var elegido = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Text(texto)
                .font(.subheadline.weight(.bold))
                .padding(.horizontal, 13)
                .frame(minHeight: 40)
                .foregroundStyle(elegido ? .white : Color.michiTexto)
                .background(elegido ? Color.michiPrimario : Color.michiPrimario.opacity(0.12), in: .capsule)
        }
        .buttonStyle(EstiloPresion())
        .accessibilityAddTraits(elegido ? .isSelected : [])
    }
}

func limpio(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

extension Modelo {
    /// El día de hoy de la bebé, "AAAA-MM-DD".
    var hoyClave: String { hoy.isEmpty ? Dia.clave(.now, zona: bebe?.zona ?? Config.zona) : hoy }
}
