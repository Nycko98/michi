import SwiftUI

/// Alto del contenido, para que la hoja se ajuste y no deje espacio vacío abajo.
private struct AltoSueno: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Anotar un sueño que ya pasó (se olvidaron de tocar el botón) o editar uno terminado.
struct EditorSueno: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar

    let sueno: Sueno?

    @State private var inicio: Date
    @State private var fin: Date
    @State private var guardando = false
    @State private var error: String?
    @State private var alto: CGFloat = 420

    init(sueno: Sueno?) {
        self.sueno = sueno
        let ahora = Date.now
        _inicio = State(initialValue: sueno?.inicio ?? ahora.addingTimeInterval(-3600))
        _fin = State(initialValue: sueno?.fin ?? ahora)
    }

    private var minutos: Int { Int(fin.timeIntervalSince(inicio) / 60) }
    private var valido: Bool { minutos > 0 && minutos <= 18 * 60 }
    private var zona: TimeZone { modelo.bebe?.zona ?? Config.zona }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    TarjetaVidrio {
                        VStack(spacing: 10) {
                            DatePicker("Se durmió", selection: $inicio, in: ...modelo.ahora)
                            Divider()
                            DatePicker("Despertó", selection: $fin, in: ...modelo.ahora)
                        }
                        .environment(\.timeZone, zona)
                    }

                    TarjetaVidrio {
                        VStack(spacing: 2) {
                            Text("Durmió").font(.subheadline.weight(.semibold)).foregroundStyle(Color.michiTenue)
                            Text(minutos > 0 ? Dia.duracion(minutos: minutos) : "–")
                                .font(.system(size: 34, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                        .frame(maxWidth: .infinity)
                        .animation(.spring(duration: 0.25, bounce: 0), value: minutos)
                    }

                    if minutos <= 0 {
                        Text("La hora en que despertó debe ser después de la que se durmió.")
                            .font(.footnote).foregroundStyle(Color.michiTenue)
                    } else if minutos > 18 * 60 {
                        Text("Un sueño no puede durar más de 18 horas.")
                            .font(.footnote).foregroundStyle(Color.michiTenue)
                    }

                    if let error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding()
                .background { GeometryReader { geo in Color.clear.preference(key: AltoSueno.self, value: geo.size.height) } }
            }
            .background(FondoMichi())
            .navigationTitle(sueno == nil ? "Anotar sueño" : "Editar sueño")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    Button { Task { await guardar() } } label: {
                        Text("Guardar")
                            .font(.title3.weight(.black))
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .botonPrincipal()
                    .disabled(!valido || guardando)
                }
                .padding(.horizontal)
                .padding(.top, 6)
                .background(FondoMichi().ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                if let sueno {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .destructive) { Task { await borrar(sueno) } } label: {
                            Image(systemName: "trash")
                        }
                        .tint(.red)
                    }
                }
            }
        }
        .presentationDetents([.height(alto), .large])
        .presentationDragIndicator(.visible)
        .onPreferenceChange(AltoSueno.self) { alto = min(max($0 + 160, 380), 800) }
    }

    // MARK: Acciones

    private func guardar() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.guardarSueno(id: sueno?.id, inicio: inicio, fin: fin)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func borrar(_ s: Sueno) async {
        do {
            try await modelo.borrarSueno(s)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

#Preview("Nuevo") {
    EditorSueno(sueno: nil).environment(Modelo.demo())
}
