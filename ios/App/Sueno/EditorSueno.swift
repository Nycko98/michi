import SwiftUI

/// Anotar un sueño que ya pasó (se olvidaron de tocar el botón) o editar uno terminado.
struct EditorSueno: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar

    let sueno: Sueno?

    @State private var inicio: Date
    @State private var fin: Date
    @State private var guardando = false
    @State private var error: String?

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
            Form {
                Section {
                    DatePicker("Se durmió", selection: $inicio, in: ...modelo.ahora)
                    DatePicker("Despertó", selection: $fin, in: ...modelo.ahora)
                }
                .environment(\.timeZone, zona)

                Section {
                    VStack(spacing: 2) {
                        Text("Durmió").font(.subheadline.weight(.semibold)).foregroundStyle(Color.michiTenue)
                        Text(minutos > 0 ? Dia.duracion(minutos: minutos) : "–")
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity)
                    .animation(.spring(duration: 0.25, bounce: 0), value: minutos)
                } footer: {
                    if minutos <= 0 {
                        Text("La hora en que despertó debe ser después de la que se durmió.")
                    } else if minutos > 18 * 60 {
                        Text("Un sueño no puede durar más de 18 horas.")
                    }
                }

                if let error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }

                if let sueno {
                    Section {
                        Button("Borrar sueño", role: .destructive) { Task { await borrar(sueno) } }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .navigationTitle(sueno == nil ? "Anotar sueño" : "Editar sueño")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { Task { await guardar() } }
                        .disabled(!valido || guardando)
                }
            }
        }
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
