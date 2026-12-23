import SwiftUI

/// Crear (suplemento nil) o editar un suplemento: nombre, dosis, dos avisos y pausar.
struct EditorSuplemento: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar

    let suplemento: Suplemento?

    @State private var nombre: String
    @State private var dosis: String
    @State private var aviso: Date
    @State private var limite: Date
    @State private var activo: Bool
    @State private var guardando = false
    @State private var error: String?
    @State private var confirmarBorrar = false

    init(suplemento: Suplemento?) {
        self.suplemento = suplemento
        _nombre = State(initialValue: suplemento?.nombre ?? "")
        _dosis = State(initialValue: suplemento?.dosis ?? "")
        _aviso = State(initialValue: Self.fecha(suplemento?.horaAviso ?? "09:00"))
        _limite = State(initialValue: Self.fecha(suplemento?.horaLimite ?? "10:00"))
        _activo = State(initialValue: suplemento?.activo ?? true)
    }

    private var nombreLimpio: String { nombre.trimmingCharacters(in: .whitespaces) }
    private var horasOk: Bool { Self.texto(limite) > Self.texto(aviso) }
    private var valido: Bool { !nombreLimpio.isEmpty && nombreLimpio.count <= 40 && horasOk }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nombre (ej. BioGaia)", text: $nombre)
                    TextField("Dosis (ej. 5 gotas)", text: $dosis)
                }

                Section {
                    DatePicker("Primer aviso", selection: $aviso, displayedComponents: .hourAndMinute)
                    DatePicker("Segundo aviso", selection: $limite, displayedComponents: .hourAndMinute)
                    Toggle("Activo", isOn: $activo)
                        .tint(.michiPrimario)
                } header: {
                    Text("Avisos")
                } footer: {
                    if !horasOk {
                        Text("El segundo aviso debe ser después del primero.").foregroundStyle(.red)
                    } else {
                        Text("Desde el primer aviso, en Hoy aparece \"Ya toca\". Si al segundo nadie lo ha dado, avisa de nuevo. Pausado: no avisa ni aparece en Hoy.")
                    }
                }

                if let error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }

                if suplemento != nil {
                    Section {
                        Button("Borrar suplemento", role: .destructive) { confirmarBorrar = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .navigationTitle(suplemento == nil ? "Nuevo suplemento" : "Editar suplemento")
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
            .confirmationDialog("¿Borrar \(suplemento?.nombre ?? "")?", isPresented: $confirmarBorrar, titleVisibility: .visible) {
                Button("Borrar", role: .destructive) { Task { await borrar() } }
            } message: {
                Text("Se borra también su historial de dosis. No se puede deshacer.")
            }
        }
    }

    // MARK: Horas "HH:MM" ↔ Date

    /// Solo importan la hora y los minutos; el día da lo mismo.
    private static func fecha(_ hhmm: String) -> Date {
        let partes = hhmm.prefix(5).split(separator: ":").compactMap { Int($0) }
        guard partes.count == 2 else { return .now }
        return Calendar.current.date(bySettingHour: partes[0], minute: partes[1], second: 0, of: .now) ?? .now
    }

    private static func texto(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    // MARK: Acciones

    private func guardar() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.guardarSuplemento(
                id: suplemento?.id, nombre: nombreLimpio,
                dosis: dosis.trimmingCharacters(in: .whitespaces),
                horaAviso: Self.texto(aviso), horaLimite: Self.texto(limite), activo: activo)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func borrar() async {
        guard let suplemento else { return }
        do {
            try await modelo.borrarSuplemento(suplemento)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

#Preview("Nuevo") {
    EditorSuplemento(suplemento: nil).environment(Modelo.demo())
}
