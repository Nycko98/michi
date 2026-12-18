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
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
                if let e = error ?? modelo.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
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
                EditorToma(toma: e.toma).presentationDetents([.large])
            }
        }
    }

    private func borrar(_ t: Toma) {
        Task {
            do { try await modelo.borrar(t) } catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

private struct Resumen: View {
    let bebe: Bebe
    let total: Int
    let ultima: Toma?

    var body: some View {
        VStack(spacing: 10) {
            Anillo(total: total, meta: bebe.metaMl)
            if let ultima {
                Text("Última: \(Dia.hora(ultima.tomadaEn, zona: bebe.zona)) · \(ultima.ml) ml · hace \(Dia.hace(ultima.tomadaEn))")
                    .font(.footnote).foregroundStyle(Color.michiTenue)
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
