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
                        if vista == .tomas {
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
                        } else {
                            GraficoComparacion(
                                c: Comparacion.del(dia, porDia: porDia, zona: bebe.zona,
                                                   corte: esHoy ? Dia.minutoDelDia(modelo.ahora, zona: bebe.zona) : 1440),
                                esHoy: esHoy, meta: bebe.metaMl)
                        }
                    } header: {
                        // Todo lo de arriba va en el encabezado y no en filas: la lista recorta las esquinas de sus filas,
                        // y se comía los bordes del selector Tomas | Comparar.
                        VStack(spacing: 12) {
                            Encabezado(titulo: "Tomas", subtitulo: "\(etiqueta) · \(delDia.count) \(delDia.count == 1 ? "toma" : "tomas")", dibujo: Dibujo.mamadera, mancha: Pastel.tema) {
                                BotonVidrio(icono: "plus", etiqueta: "Anotar toma") { editando = Edicion(toma: nil) }
                            }
                            Resumen(total: Dia.total(delDia), meta: bebe.metaMl, repetir: esHoy ? delDia.first?.ml : nil,
                                    proxima: esHoy ? modelo.textoProximaLeche : nil,
                                    ocupado: repitiendo, alRepetir: repetir)
                            SelectorDia(etiqueta: etiqueta, esHoy: esHoy) { cambiarDia($0, desde: dia, hoy: hoy) }
                            Picker("Vista", selection: $vista) {
                                Text("Tomas").tag(Vista.tomas)
                                Text("Comparar").tag(Vista.comparar)
                            }
                            .pickerStyle(.segmented)
                        }
                        .encabezadoLista()
                    }
                    .listRowBackground(Color.michiTarjeta)

                    if vista == .tomas {
                        Section {
                            GraficoTomas(porDia: porDia, zona: bebe.zona, ahora: modelo.ahora, meta: bebe.metaMl) { d in
                                diaElegido = d == hoy ? nil : d
                            }
                        }
                        .listRowBackground(Color.michiTarjeta)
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
                    .listRowBackground(Color.michiTarjeta)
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
                EditorToma(toma: e.toma)
            }
        }
    }

    private func cambiarDia(_ n: Int, desde dia: String, hoy: String) {
        let nuevo = Dia.sumar(dia, dias: n)
        diaElegido = nuevo >= hoy ? nil : nuevo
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

/// La tarjeta del día, en el pastel del tema: la mamadera se llena con lo que va tomando. Menta al cumplir la meta.
private struct Resumen: View {
    let total: Int
    let meta: Int
    /// Cuántos ml ofrecer en "Repetir"; nil = sin botón (otro día, o todavía no hay tomas).
    let repetir: Int?
    /// Cuándo le tocaría la próxima; nil = no se muestra.
    let proxima: String?
    let ocupado: Bool
    let alRepetir: (Int) -> Void

    private var cumplida: Bool { total >= meta }
    /// Pastel del tema, o menta al cumplir la meta.
    private var pastel: Pastel { cumplida ? .menta : .tema }
    private var progreso: Double { Double(total) / Double(max(meta, 1)) }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 20) {
                MamaderaDelDia(progreso: progreso)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(total)")
                            .font(.michiRedonda(54))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("ml").font(.title3.weight(.heavy)).foregroundStyle(pastel.tinta)
                    }
                    Text(verbatim: "\(Int((progreso * 100).rounded())) % de \(meta) ml")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(pastel.tinta)
                    Text(estado)
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(pastel.tinta)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.7), in: .capsule)
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if let proxima {
                Label(proxima, systemImage: "clock.fill")
                    .font(.headline)
                    .foregroundStyle(pastel.tinta)
                    .frame(maxWidth: .infinity)
            }

            if let repetir {
                Button { alRepetir(repetir) } label: {
                    Label("Repetir \(repetir) ml ahora", systemImage: "arrow.counterclockwise")
                        .font(.headline.weight(.heavy))
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(EstiloPincelada(pastel: pastel))
                .disabled(ocupado)
            }
        }
        .foregroundStyle(Color.michiTexto)
        .padding(18)
        .background {
            pastel.fondo
                .overlay(alignment: .topTrailing) {
                    ManchaAcuarela(pastel: pastel, tamano: 280).offset(x: 70, y: -70)
                }
                // Sin esto, la mancha tapaba el botón + de arriba y se comía el toque.
                .allowsHitTesting(false)
        }
        .clipShape(.rect(cornerRadius: 28))
        .animation(.spring(duration: 0.45, bounce: 0.1), value: total)
    }

    private var estado: String {
        if !cumplida { return "Faltan \(meta - total) ml" }
        return total > meta ? "Meta cumplida (+\(total - meta))" : "Meta cumplida"
    }
}

/// Mamadera chica que se llena según cuánto va de la meta.
private struct MamaderaDelDia: View {
    let progreso: Double
    private let alto: CGFloat = 92

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: 20, style: .continuous)
        VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: 11, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 11)
                .fill(Color(hex: 0xF4C79C))
                .frame(width: 22, height: 22)
            RoundedRectangle(cornerRadius: 6).fill(.white).frame(width: 50, height: 17)
            forma
                .fill(.white.opacity(0.25))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color(hex: 0xFFFDF3))
                        .overlay(alignment: .top) { Color(hex: 0xF3DDB3).frame(height: 3) }
                        .frame(height: alto * min(1, max(0, progreso)))
                }
                .overlay(alignment: .trailing) {
                    // Marcas de 25, 50 y 75 %.
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach(0..<3, id: \.self) { _ in
                            Spacer(minLength: 0)
                            Capsule().fill(Color(hex: 0x7A4A60).opacity(0.35)).frame(width: 14, height: 2.5)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.trailing, 6)
                }
                .clipShape(forma)
                .overlay { forma.strokeBorder(.white, lineWidth: 3) }
                .frame(width: 70, height: alto)
                .padding(.top, 2)
        }
        .accessibilityHidden(true)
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
                .font(.subheadline)
                .foregroundStyle(Color.michiPrimario)
                .frame(width: 36, height: 36)
                .background(Color.michiPrimario.opacity(0.14), in: .circle)
            Text(Dia.hora(toma.tomadaEn, zona: bebe.zona)).font(.headline).monospacedDigit()
            Text("\(toma.aprox ? "~" : "")\(toma.ml) ml")
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(Color.michiTexto)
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

/// Mililitros de leche en los últimos 7 días. Tocar un día lo abre en la lista.
private struct GraficoTomas: View {
    let porDia: [String: [Toma]]
    let zona: TimeZone
    let ahora: Date
    let meta: Int
    var alTocar: (String) -> Void

    private struct Barra: Identifiable {
        let id: Int
        let clave: String
        let nombre: String
        let ml: Int
    }

    private static let nombres = ["Lu", "Ma", "Mi", "Ju", "Vi", "S\u{e1}", "Do"]

    private var barras: [Barra] {
        let cal = Dia.calendario(zona)
        let hoy = cal.startOfDay(for: ahora)
        return (0..<7).reversed().map { i in
            let dia = cal.date(byAdding: .day, value: -i, to: hoy) ?? hoy
            let clave = Dia.clave(dia, zona: zona)
            let ml = Dia.total(porDia[clave] ?? [])
            return Barra(id: i, clave: clave, nombre: i == 0 ? "Hoy" : Self.nombres[Dia.diaSemana(clave)], ml: ml)
        }
    }

    var body: some View {
        let dias = barras
        let tope = max(meta, dias.map { $0.ml }.max() ?? meta, 1)
        let alto = 96 / CGFloat(tope)
        VStack(alignment: .leading, spacing: 12) {
            Text("\u{da}ltimos 7 d\u{ed}as").font(.michiRedonda(19, relativa: .headline))
            HStack(alignment: .bottom, spacing: 7) {
                ForEach(dias) { b in
                    Button { alTocar(b.clave) } label: { columna(b, alto: alto) }
                        .buttonStyle(.plain)
                }
            }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3).fill(Pastel.tema.fuerte).frame(width: 11, height: 11)
                Text("ml por d\u{ed}a").font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
                RoundedRectangle(cornerRadius: 3).fill(Pastel.menta.fuerte).frame(width: 11, height: 11).padding(.leading, 6)
                Text("meta \(meta) ml").font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
            }
        }
        .foregroundStyle(Color.michiTexto)
    }

    private func columna(_ b: Barra, alto: CGFloat) -> some View {
        VStack(spacing: 4) {
            Text("\(b.ml)").font(.footnote.weight(.bold)).monospacedDigit()
                .opacity(b.ml == 0 ? 0.4 : 1)
            // Barra pintada como pincelada: pastel del tema, menta si cumplió la meta.
            Image((b.ml >= meta ? Pastel.menta : Pastel.tema).pincel)
                .resizable()
                .frame(height: CGFloat(b.ml) * alto)
                .clipShape(.rect(cornerRadius: 8))
                .opacity(b.ml == 0 ? 0 : 1)
            Text(b.nombre).font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
        }
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .bottom)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(b.nombre): \(b.ml) mililitros")
    }
}
