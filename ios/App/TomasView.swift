import SwiftUI

/// Tomas: anillo del día, selector Tomas | Comparar, flechas para cambiar de día e Historial
/// (todos los días y reportes). Lo de todos los días a la vista; lo que se mira de vez en cuando, un nivel más adentro.
struct TomasView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var editando: Edicion?
    @State private var error: String?
    /// nil = hoy. Guardamos nil (y no la fecha de hoy) para que a medianoche pase solo al día nuevo.
    @State private var diaElegido: String?
    @State private var vista: Vista = .tomas

    enum Vista: Hashable { case tomas, comparar }

    struct Edicion: Identifiable {
        var id: String { toma?.id ?? "nueva" }
        var toma: Toma?
    }

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    let porDia = Dia.porDia(modelo.tomas, zona: bebe.zona)
                    let hoy = Dia.clave(.now, zona: bebe.zona)
                    let dia = diaElegido ?? hoy
                    let esHoy = dia == hoy
                    let delDia = Array((porDia[dia] ?? []).reversed())
                    let etiqueta = Dia.etiquetaDia(dia, hoy: hoy)

                    Section {
                        Resumen(bebe: bebe, total: Dia.total(delDia), ultima: esHoy ? delDia.first : nil)
                    } header: {
                        Encabezado(titulo: "Tomas", subtitulo: "\(etiqueta) · \(delDia.count) \(delDia.count == 1 ? "toma" : "tomas")") {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar toma") { editando = Edicion(toma: nil) }
                        }
                        .encabezadoLista()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    // Cambiar de día y elegir qué ver.
                    Section {
                        VStack(spacing: 12) {
                            HStack {
                                Button { cambiarDia(-1, desde: dia, hoy: hoy) } label: {
                                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                                }
                                .accessibilityLabel("Día anterior")
                                Spacer()
                                Text(etiqueta)
                                    .font(.headline)
                                    .foregroundStyle(Color.michiTexto)
                                    .contentTransition(.opacity)
                                Spacer()
                                Button { cambiarDia(1, desde: dia, hoy: hoy) } label: {
                                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                                }
                                .disabled(esHoy)
                                .accessibilityLabel("Día siguiente")
                            }
                            .buttonStyle(EstiloPresion())
                            .font(.headline)
                            .foregroundStyle(Color.michiPrimario)
                            .fondoVidrio(en: Capsule())

                            Picker("Vista", selection: $vista) {
                                Text("Tomas").tag(Vista.tomas)
                                Text("Comparar").tag(Vista.comparar)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    if vista == .tomas {
                        Section {
                            if delDia.isEmpty {
                                Text(esHoy ? "Sin tomas todavía." : "Ese día no hay tomas anotadas.")
                                    .foregroundStyle(Color.michiTenue)
                            }
                            ForEach(delDia) { t in
                                Button { editando = Edicion(toma: t) } label: { Fila(toma: t, bebe: bebe) }
                                    .tint(.primary)
                                    .swipeActions {
                                        Button(role: .destructive) { borrar(t) } label: { Label("Borrar", systemImage: "trash") }
                                    }
                            }
                        }
                        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                    } else {
                        Section {
                            GraficoComparacion(
                                c: Comparacion.del(dia, porDia: porDia, zona: bebe.zona,
                                                   corte: esHoy ? Dia.minutoDelDia(.now, zona: bebe.zona) : 1440),
                                esHoy: esHoy, meta: bebe.metaMl)
                        }
                        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                    }

                    Section("Historial") {
                        NavigationLink {
                            TodosLosDiasView { diaElegido = $0 == hoy ? nil : $0 }
                        } label: {
                            Label("Todos los días", systemImage: "chart.bar.fill")
                        }
                        NavigationLink {
                            ReportesView()
                        } label: {
                            Label("Reportes semanal y mensual", systemImage: "doc.text.fill")
                        }
                    }
                    .foregroundStyle(Color.michiTexto)
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
                if let e = error ?? modelo.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .refreshable { await modelo.recargar() }
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
            .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: vista)
            .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: diaElegido)
            .sensoryFeedback(.selection, trigger: diaElegido)
            .sensoryFeedback(.selection, trigger: vista)
            .sheet(item: $editando) { e in
                EditorToma(toma: e.toma).presentationDetents([.large])
            }
        }
    }

    private func cambiarDia(_ n: Int, desde dia: String, hoy: String) {
        let nuevo = Dia.sumar(dia, dias: n)
        diaElegido = nuevo >= hoy ? nil : nuevo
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
        HStack(spacing: 12) {
            // Mamadera, como la luna en Sueño. Cuando la app sirva para lactancia materna,
            // las tomas de pecho llevarán otro ícono (ver MIGRACION_NATIVA.md → Pendientes de diseño).
            Image(systemName: "waterbottle.fill")
                .foregroundStyle(Color.michiPrimario)
                .frame(width: 22)
            Text(Dia.hora(toma.tomadaEn, zona: bebe.zona)).font(.headline).monospacedDigit()
            Text("\(toma.aprox ? "~" : "")\(toma.ml) ml").font(.body.weight(.semibold))
            Spacer()
            if let quien = bebe.nombreDe(toma.registradoPor) {
                Text(quien).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    TomasView().environment(Modelo.demo())
}
