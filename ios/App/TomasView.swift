import SwiftUI

struct TomasView: View {
    @Environment(Modelo.self) private var modelo
    @State private var editando: Edicion?
    @State private var error: String?

    struct Edicion: Identifiable {
        var id: String { toma?.id ?? "nueva" }
        var toma: Toma?
    }

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    Section { Resumen(bebe: bebe, total: modelo.totalHoy, ultima: modelo.tomas.max { $0.tomadaEn < $1.tomadaEn }) }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                    Section("Hoy") {
                        if modelo.deHoy.isEmpty {
                            Text("Sin tomas todavía.").foregroundStyle(.secondary)
                        }
                        ForEach(modelo.deHoy) { t in
                            Button { editando = Edicion(toma: t) } label: { Fila(toma: t, bebe: bebe) }
                                .tint(.primary)
                                .swipeActions {
                                    Button(role: .destructive) { borrar(t) } label: { Label("Borrar", systemImage: "trash") }
                                }
                        }
                    }
                }
                if let e = error ?? modelo.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            }
            .navigationTitle("Tomas")
            .refreshable { await modelo.recargar() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Cerrar sesión", role: .destructive) { Task { await modelo.salir() } }
                    } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editando = Edicion(toma: nil) } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                }
            }
            .sheet(item: $editando) { e in
                EditorToma(toma: e.toma).presentationDetents([.medium, .large])
            }
        }
    }

    private func borrar(_ t: Toma) {
        Task {
            do { try await modelo.borrar(t) } catch { self.error = error.localizedDescription }
        }
    }
}

private struct Resumen: View {
    let bebe: Bebe
    let total: Int
    let ultima: Toma?

    var body: some View {
        let progreso = min(1, Double(total) / Double(max(1, bebe.metaMl)))
        let faltan = max(0, bebe.metaMl - total)
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.accentColor.opacity(0.15), lineWidth: 16)
                Circle().trim(from: 0, to: progreso)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(total)").font(.system(size: 44, weight: .black)).monospacedDigit()
                    Text("de \(bebe.metaMl) ml").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(width: 170, height: 170)
            Text(faltan > 0 ? "Faltan \(faltan) ml" : "¡Meta cumplida! 🎉").font(.headline)
            if let ultima {
                Text("Última: \(Dia.hora(ultima.tomadaEn, zona: bebe.zona)) · \(ultima.ml) ml · hace \(Dia.hace(ultima.tomadaEn))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}

private struct Fila: View {
    let toma: Toma
    let bebe: Bebe

    var body: some View {
        HStack {
            Text(Dia.hora(toma.tomadaEn, zona: bebe.zona)).font(.headline).monospacedDigit()
            Text("\(toma.aprox ? "~" : "")\(toma.ml) ml").font(.body.weight(.semibold))
            Spacer()
            if let quien = bebe.nombreDe(toma.registradoPor) {
                Text(quien).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Agregar o editar una toma: cantidades rápidas, ajuste fino y hora.
struct EditorToma: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let toma: Toma?
    @State private var ml: Int
    @State private var hora: Date
    @State private var aprox: Bool
    @State private var guardando = false
    @State private var error: String?

    private let rapidas = [30, 60, 90, 120, 150]

    init(toma: Toma?) {
        self.toma = toma
        _ml = State(initialValue: toma?.ml ?? 90)
        _hora = State(initialValue: toma?.tomadaEn ?? .now)
        _aprox = State(initialValue: toma?.aprox ?? false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("\(ml) ml").font(.system(size: 48, weight: .black)).monospacedDigit().frame(maxWidth: .infinity)
                    HStack {
                        ForEach(rapidas, id: \.self) { v in
                            Button("\(v)") { ml = v }
                                .buttonStyle(.bordered)
                                .tint(ml == v ? .accentColor : .secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Stepper("Ajustar de a 5 ml", value: $ml, in: 5...1000, step: 5)
                }
                Section {
                    DatePicker("Hora", selection: $hora, in: ...Date.now)
                        .environment(\.timeZone, modelo.bebe?.zona ?? Config.zona)
                    Toggle("Cantidad aproximada", isOn: $aprox)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(toma == nil ? "Nueva toma" : "Editar toma")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { Task { await guardar() } }.bold().disabled(guardando)
                }
            }
        }
    }

    private func guardar() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.guardar(id: toma?.id, en: hora, ml: ml, aprox: aprox)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
