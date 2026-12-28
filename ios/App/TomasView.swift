import SwiftUI

/// Tomas: resumen del día, repetir la última toma, selector Tomas | Comparar, flechas para cambiar de día e Historial
/// (todos los días y reportes). Lo de todos los días a la vista; lo que se mira de vez en cuando, un nivel más adentro.
struct TomasView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var editando: Edicion?
    @State private var error: String?
    /// nil = hoy. Guardamos nil (y no la fecha de hoy) para que a medianoche pase solo al día nuevo.
    @State private var diaElegido: String?
    @State private var vista: Vista = .tomas
    @State private var repitiendo = false
    @State private var repetidas = 0

    enum Vista: Hashable { case tomas, comparar }

    struct Edicion: Identifiable {
        var id: String { toma?.id ?? "nueva" }
        var toma: Toma?
    }

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    let porDia = modelo.tomasPorDia
                    let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: bebe.zona) : modelo.hoy
                    let dia = diaElegido ?? hoy
                    let esHoy = dia == hoy
                    let delDia = Array((porDia[dia] ?? []).reversed())
                    let etiqueta = Dia.etiquetaDia(dia, hoy: hoy)

                    Section {
                        VStack(spacing: 12) {
                            Resumen(total: Dia.total(delDia), meta: bebe.metaMl)
                            // Solo hoy: repite la cantidad de la última toma con la hora de ahora.
                            if esHoy, let ultima = delDia.first {
                                botonRepetir(ultima.ml)
                            }
                        }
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
                            SelectorDia(etiqueta: etiqueta, esHoy: esHoy) { cambiarDia($0, desde: dia, hoy: hoy) }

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
                                                   corte: esHoy ? Dia.minutoDelDia(modelo.ahora, zona: bebe.zona) : 1440),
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
            .sensoryFeedback(.success, trigger: repetidas)
            .sheet(item: $editando) { e in
                EditorToma(toma: e.toma).presentationDetents([.height(620), .large])
            }
        }
    }

    private func cambiarDia(_ n: Int, desde dia: String, hoy: String) {
        let nuevo = Dia.sumar(dia, dias: n)
        diaElegido = nuevo >= hoy ? nil : nuevo
    }

    private func botonRepetir(_ ml: Int) -> some View {
        Button { repetir(ml) } label: {
            Text("Repetir \(ml) ml ahora")
                .font(.headline)
                .foregroundStyle(Color.michiPrimario)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Color.michiPrimario.opacity(0.15), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(EstiloPresion())
        .disabled(repitiendo)
    }

    /// Anota otra toma igual a la última. El aviso de arriba trae Deshacer.
    private func repetir(_ ml: Int) {
        guard !repitiendo else { return }
        repitiendo = true   // evita anotarla dos veces con un doble toque
        Task {
            defer { repitiendo = false }
            do {
                try await modelo.guardar(id: nil, en: .now, ml: ml, aprox: false)
                repetidas += 1
            } catch {
                modelo.aviso = .init(texto: error.localizedDescription, esError: true)
            }
        }
    }

    private func borrar(_ t: Toma) {
        Task {
            do { try await modelo.borrar(t) } catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

/// Tarjeta del día: anillo con el porcentaje a la izquierda y los números a la derecha.
private struct Resumen: View {
    let total: Int
    let meta: Int

    var body: some View {
        let cumplida = total >= meta
        let color: Color = cumplida ? .michiOk : .michiPrimario

        TarjetaVidrio {
            HStack(spacing: 18) {
                AnilloPorcentaje(progreso: Double(total) / Double(max(meta, 1)), color: color,
                                 grosor: 14, lado: 116, colorTexto: .michiTexto)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(total)")
                            .font(.system(size: 42, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("ml").font(.headline.weight(.heavy)).foregroundStyle(Color.michiTenue)
                    }
                    Text(estado(cumplida))
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(color)
                    Text("Meta: \(meta) ml").font(.subheadline).foregroundStyle(Color.michiTenue)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.michiTexto)
        }
        .animation(.spring(duration: 0.35, bounce: 0), value: total)
        .accessibilityElement(children: .combine)
    }

    private func estado(_ cumplida: Bool) -> String {
        if !cumplida { return "Faltan \(meta - total) ml" }
        return total > meta ? "Meta cumplida (+\(total - meta) ml)" : "Meta cumplida"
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
