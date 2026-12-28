import SwiftUI

/// Pañales: conteo del día, botones rápidos con su hora, ‹ día ›, la lista y los últimos 7 días (panales.tsx de la web).
struct PanalesView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var editando: Panal?
    /// Tipo con que se abre el editor para anotar uno nuevo (nil = cerrado).
    @State private var nuevo: TipoPanal?
    /// nil = hoy (así a medianoche pasa solo al día nuevo).
    @State private var diaElegido: String?
    /// Hora para los botones rápidos; nil = ahora. Vuelve a "ahora" después de anotar.
    @State private var horaManual: Date?

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    let porDia = Dictionary(grouping: modelo.panales) { Dia.clave($0.cambiadoEn, zona: bebe.zona) }
                    let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: bebe.zona) : modelo.hoy
                    let dia = diaElegido ?? hoy
                    let esHoy = dia == hoy
                    let delDia = (porDia[dia] ?? []).sorted { $0.cambiadoEn > $1.cambiadoEn }
                    let etiqueta = Dia.etiquetaDia(dia, hoy: hoy)

                    Section { resumen(delDia) } header: {
                        Encabezado(titulo: "Pañales", subtitulo: "\(etiqueta) · \(delDia.count) \(delDia.count == 1 ? "cambio" : "cambios")") {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar con detalle") { nuevo = .caca }
                        }
                        .encabezadoLista()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    // Los botones rápidos anotan hoy, a la hora elegida (igual que en la web).
                    if esHoy {
                        Section { botonesRapidos(zona: bebe.zona) }
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    }

                    Section {
                        SelectorDia(etiqueta: etiqueta, esHoy: esHoy) { n in
                            let d = Dia.sumar(dia, dias: n)
                            diaElegido = d >= hoy ? nil : d
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    Section {
                        if delDia.isEmpty {
                            Text(esHoy ? "Todavía no hay pañales hoy." : "Ese día no hay pañales anotados.")
                                .foregroundStyle(Color.michiTenue)
                        }
                        ForEach(delDia) { panal in
                            FilaPanal(panal: panal, bebe: bebe)
                                .contentShape(Rectangle())
                                .onTapGesture { editando = panal }
                                .swipeActions {
                                    Button(role: .destructive) { borrar(panal) } label: {
                                        Label("Borrar", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))

                    Section("Últimos 7 días") {
                        ForEach(0..<7, id: \.self) { i in
                            let d = Dia.sumar(hoy, dias: -i)
                            Button { diaElegido = i == 0 ? nil : d } label: {
                                FilaUltimoDia(etiqueta: Dia.etiquetaDia(d, hoy: hoy), panales: porDia[d] ?? [], elegido: d == dia)
                            }
                        }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .refreshable { await modelo.recargar() }
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
            .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: diaElegido)
            .sensoryFeedback(.selection, trigger: diaElegido)
            .sheet(item: $editando) { panal in
                EditorPanal(panal: panal).presentationDetents([.large])
            }
            .sheet(item: $nuevo, onDismiss: { horaManual = nil }) { tipo in
                EditorPanal(panal: nil, tipo: tipo, hora: horaManual ?? .now).presentationDetents([.large])
            }
        }
    }

    // MARK: Partes

    private func resumen(_ delDia: [Panal]) -> some View {
        HStack(spacing: 10) {
            TarjetaDato(titulo: "Pañales", valor: "\(delDia.count)", detalle: "en el día")
            TarjetaDato(titulo: "Pipí", valor: "\(delDia.filter { $0.tipo != .caca }.count)", detalle: "con pipí")
            TarjetaDato(titulo: "Caca", valor: "\(delDia.filter(\.tieneCaca).count)", detalle: "con caca")
        }
        .padding(.vertical, 4)
    }

    private func botonesRapidos(zona: TimeZone) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(TipoPanal.allCases) { tipo in
                    Button {
                        // Pipí se anota al tiro; Caca y Ambos abren el detalle (color y consistencia).
                        if tipo == .pipi { anotar(tipo) } else { nuevo = tipo }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            Text(tipo.texto)
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(.michiPrimario)
                }
            }
            HStack {
                Label("Hora", systemImage: "clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.michiTexto)
                Spacer()
                if horaManual != nil {
                    Button("Ahora") { horaManual = nil }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.michiPrimario)
                        .buttonStyle(.borderless)
                }
                DatePicker("Hora", selection: Binding(get: { horaManual ?? modelo.ahora }, set: { horaManual = $0 }),
                           in: ...modelo.ahora, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .environment(\.timeZone, zona)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .fondoVidrio(en: Capsule())
        }
        .padding(.bottom, 4)
    }

    // MARK: Acciones

    private func anotar(_ tipo: TipoPanal) {
        let panal = Panal(id: UUID().uuidString.lowercased(), cambiadoEn: horaManual ?? .now, tipo: tipo,
                          consistencia: nil, color: nil, mucosidad: false, registradoPor: nil)
        horaManual = nil
        Task {
            do {
                try await modelo.guardarPanal(panal)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                modelo.aviso = .init(texto: error.localizedDescription, esError: true)
            }
        }
    }

    private func borrar(_ panal: Panal) {
        Task {
            do { try await modelo.borrarPanal(panal) }
            catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

/// Una fila de "Últimos 7 días": total, con pipí y con caca (como la tabla de la web).
private struct FilaUltimoDia: View {
    let etiqueta: String
    let panales: [Panal]
    let elegido: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(etiqueta)
                .font(.subheadline.weight(elegido ? .heavy : .semibold))
                .foregroundStyle(elegido ? Color.michiPrimario : Color.michiTexto)
                .frame(width: 96, alignment: .leading)
            Text("\(panales.count) \(panales.count == 1 ? "pañal" : "pañales")")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Color.michiTexto)
            Spacer()
            Text("💧 \(panales.filter { $0.tipo != .caca }.count)")
            Text("💩 \(panales.filter(\.tieneCaca).count)")
        }
        .font(.subheadline)
        .monospacedDigit()
        .foregroundStyle(Color.michiTexto)
        .accessibilityElement(children: .combine)
    }
}

private struct FilaPanal: View {
    let panal: Panal
    let bebe: Bebe
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(panal.color.map { Color(hex: $0.hex) } ?? Color.michiPrimario.opacity(0.35))
                .frame(width: 14, height: 14)
            Text(Dia.hora(panal.cambiadoEn, zona: bebe.zona))
                .font(.headline)
                .monospacedDigit()
            VStack(alignment: .leading, spacing: 2) {
                Text(panal.tipo.texto).font(.body.weight(.semibold))
                if let detalle {
                    Text(detalle).font(.caption).foregroundStyle(Color.michiTenue)
                }
            }
            if let alerta = panal.alerta {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(alerta.nivel == .atento ? Color.blue : (alerta.nivel == .consultar ? Color.orange : Color.red))
                    .accessibilityLabel(alerta.titulo)
            }
            Spacer()
            if let quien = bebe.nombreDe(panal.registradoPor) {
                Text(quien).font(.caption).foregroundStyle(Color.michiTenue)
            }
        }
    }
    
    private var detalle: String? {
        let partes = [panal.color?.texto, panal.consistencia?.texto, panal.mucosidad ? "con mucosidad" : nil]
            .compactMap { $0 }
        return partes.isEmpty ? nil : partes.joined(separator: " · ")
    }
}

#Preview {
    PanalesView().environment(Modelo.demo())
}
