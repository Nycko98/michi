import SwiftUI

struct AjustesView: View {
    @Environment(Modelo.self) private var modelo
    @State private var meta = 600
    @State private var guardando = false
    @State private var confirmarSalida = false
    @State private var editandoSuplemento: Suplemento?
    @State private var nuevoSuplemento = false

    var body: some View {
        List {
            if let bebe = modelo.bebe {
                Section {
                    Stepper(value: $meta, in: 100...3000, step: 10) {
                        HStack {
                            Text("Meta diaria")
                            Spacer()
                            Text("\(meta) ml")
                                .monospacedDigit()
                                .foregroundStyle(Color.michiTenue)
                                .contentTransition(.numericText())
                        }
                    }
                    if meta != bebe.metaMl {
                        Button("Guardar meta de \(meta) ml") { Task { await guardarMeta() } }
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.michiPrimario)
                            .disabled(guardando)
                    }
                } header: {
                    Text(bebe.nombre)
                } footer: {
                    Text("La usan el anillo, Hoy y el widget. Cambia para toda la familia.")
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))

                Section("Familia") {
                    ForEach(bebe.miembros, id: \.id) { m in
                        Label(m.nombre, systemImage: "person.fill")
                            .foregroundStyle(Color.michiTexto)
                    }
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))

                Section {
                    if modelo.suplementos.isEmpty {
                        Text("No hay suplementos.").foregroundStyle(Color.michiTenue)
                    }
                    ForEach(modelo.suplementos) { s in
                        Button { editandoSuplemento = s } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.dosis.isEmpty ? s.nombre : "\(s.nombre) · \(s.dosis)")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color.michiTexto)
                                    Text(s.activo ? "Aviso \(s.horario)" : "Pausado")
                                        .font(.caption)
                                        .foregroundStyle(Color.michiTenue)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    Button { nuevoSuplemento = true } label: {
                        Label("Agregar suplemento", systemImage: "plus")
                            .foregroundStyle(Color.michiPrimario)
                    }
                } header: {
                    Text("Suplementos")
                } footer: {
                    Text("Cambia para toda la familia.")
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))
            }

            Section {
                Button("Cerrar sesión", role: .destructive) { confirmarSalida = true }
            } footer: {
                Text("Michi \(version)")
            }
            .listRowBackground(Rectangle().fill(.ultraThinMaterial))
        }
        .scrollContentBackground(.hidden)
        .background(FondoMichi())
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear { meta = modelo.bebe?.metaMl ?? 600 }
        .sensoryFeedback(.selection, trigger: meta)
        .animation(.spring(duration: 0.3, bounce: 0), value: meta != modelo.bebe?.metaMl)
        .sheet(item: $editandoSuplemento) { s in
            EditorSuplemento(suplemento: s)
        }
        .sheet(isPresented: $nuevoSuplemento) {
            EditorSuplemento(suplemento: nil)
        }
        .confirmationDialog("¿Cerrar sesión en este iPhone?", isPresented: $confirmarSalida, titleVisibility: .visible) {
            Button("Cerrar sesión", role: .destructive) { Task { await modelo.salir() } }
        } message: {
            Text("Los datos quedan guardados. Para volver, entras con tu usuario y contraseña.")
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
    }

    private func guardarMeta() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.cambiarMeta(meta)
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }
}

#Preview {
    NavigationStack { AjustesView() }.environment(Modelo.demo())
}
