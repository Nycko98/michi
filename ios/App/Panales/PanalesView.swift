import SwiftUI

/// Pañales: último cambio con botones para anotar, conteo del día, ‹ día ›, la lista y el gráfico de 7 días.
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
    /// Caca o Ambos recién anotado: abre la hoja para agregar color y consistencia.
    @State private var detallando: Panal?
    @State private var guardando = false

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    let porDia = modelo.panalesPorDia
                    let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: bebe.zona) : modelo.hoy
                    let dia = diaElegido ?? hoy
                    let esHoy = dia == hoy
                    let delDia = (porDia[dia] ?? []).sorted { $0.cambiadoEn > $1.cambiadoEn }
                    let etiqueta = Dia.etiquetaDia(dia, hoy: hoy)

                    Section {
                        VStack(spacing: 12) {
                            // Los botones anotan hoy, a la hora elegida (igual que en la web).
                            if esHoy { ultimoCambio(bebe) }
                            resumen(delDia)
                        }
                    } header: {
                        Encabezado(titulo: "Pañales", subtitulo: "\(etiqueta) · \(delDia.count) \(delDia.count == 1 ? "cambio" : "cambios")", dibujo: Dibujo.panal, mancha: Pastel.amarillo) {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar con detalle") { nuevo = .caca }
                        }
                        .encabezadoLista()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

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
                    .listRowBackground(Color.michiTarjeta)

                    Section {
                        GraficoPanales(porDia: porDia, hoy: hoy, elegido: dia) { diaElegido = $0 == hoy ? nil : $0 }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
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
                EditorPanal(panal: panal)
            }
            .sheet(item: $detallando) { panal in
                EditorPanal(panal: panal, recienAnotado: true)
            }
            .sheet(item: $nuevo, onDismiss: { horaManual = nil }) { tipo in
                EditorPanal(panal: nil, tipo: tipo, hora: horaManual ?? .now)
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

    private func ultimoCambio(_ bebe: Bebe) -> some View {
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Último cambio")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.michiTenue)
                    if let p = modelo.ultimoPanal {
                        Text("Hace \(Dia.hace(p.cambiadoEn, ahora: modelo.ahora))")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .foregroundStyle(Color.michiTexto)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(detalleUltimo(p, bebe))
                            .font(.subheadline)
                            .foregroundStyle(Color.michiTenue)
                    } else {
                        Text("Sin registros")
                            .font(.system(.title, design: .rounded).weight(.black))
                            .foregroundStyle(Color.michiTexto)
                    }
                }
                HStack(spacing: 10) {
                    ForEach(TipoPanal.allCases) { tipo in
                        Button { anotar(tipo) } label: { BotonPanal(tipo: tipo) }
                            .buttonStyle(EstiloPresion())
                            .accessibilityLabel("Anotar \(tipo.texto.lowercased())")
                    }
                }
                .disabled(guardando)
                horaDelCambio(zona: bebe.zona)
            }
        }
    }

    /// "Pipí · Papá, a las 19:50"
    private func detalleUltimo(_ p: Panal, _ bebe: Bebe) -> String {
        let quien = [p.tipo.texto, bebe.nombreDe(p.registradoPor)].compactMap { $0 }.joined(separator: " · ")
        return "\(quien), a las \(Dia.hora(p.cambiadoEn, zona: bebe.zona))"
    }

    private func horaDelCambio(zona: TimeZone) -> some View {
        HStack {
            Text("Hora del cambio")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.michiTexto)
            Spacer()
            if horaManual != nil {
                Button("Ahora") { horaManual = nil }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.michiPrimario)
                    .buttonStyle(.borderless)
            }
            DatePicker("Hora del cambio", selection: Binding(get: { horaManual ?? modelo.ahora }, set: { horaManual = $0 }),
                       in: ...modelo.ahora, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .environment(\.timeZone, zona)
        }
    }

    // MARK: Acciones

    /// Anota al tiro. Con caca, cuando ya quedó guardado, abre la hoja para agregar cómo era.
    private func anotar(_ tipo: TipoPanal) {
        guard !guardando else { return }
        guardando = true   // evita anotarlo dos veces con un doble toque
        let panal = Panal(id: UUID().uuidString.lowercased(), cambiadoEn: horaManual ?? .now, tipo: tipo,
                          consistencia: nil, color: nil, mucosidad: false, registradoPor: nil)
        horaManual = nil
        Task {
            defer { guardando = false }
            do {
                try await modelo.guardarPanal(panal)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                if panal.tieneCaca { detallando = modelo.panales.first { $0.id == panal.id } ?? panal }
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

/// Botón grande de color para anotar: gota azul, caca café o las dos.
private struct BotonPanal: View {
    let tipo: TipoPanal

    private var fondo: Color {
        switch tipo {
        case .pipi: Color(hex: 0xD5E9F8)
        case .caca: Color(hex: 0xF0DFCE)
        case .ambos: Color(hex: 0xFADCE5)
        }
    }

    private var tinta: Color {
        switch tipo {
        case .pipi: Color(hex: 0x1A5788)
        case .caca: Color(hex: 0x6E3E1C)
        case .ambos: Color(hex: 0xA3204A)
        }
    }

    var body: some View {
        if Apariencia.compartida.esAcuarela { acuarela } else { clasico }
    }

    /// Versión cute: tarjeta blanca con una mancha de color y la gotita o la caquita con carita.
    private var acuarela: some View {
        let par: (dibujo: Dibujo, pastel: Pastel) = switch tipo {
        case .pipi: (.gota, .cielo)
        case .caca: (.caca, .durazno)
        case .ambos: (.gotaAmarilla, .amarillo)
        }
        let dibujo = par.dibujo, pastel = par.pastel
        return VStack(spacing: 2) {
            DibujoAcuarela(dibujo, tamano: 58)
            Text(tipo.texto).font(.headline).foregroundStyle(Color.michiTexto)
        }
        .frame(maxWidth: .infinity, minHeight: 110)
        .background {
            Color.michiTarjeta
                .overlay(alignment: .topLeading) {
                    ManchaAcuarela(pastel: pastel, tamano: 150).offset(x: -24, y: -22).opacity(0.8)
                }
                .clipShape(.rect(cornerRadius: 22))
                .shadow(color: Color(hex: 0x96646E).opacity(0.10), radius: 10, y: 5)
        }
        .contentShape(.rect(cornerRadius: 22))
    }

    private var clasico: some View {
        VStack(spacing: 6) {
            HStack(spacing: 2) {
                if tipo != .caca {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.panalPipi)
                }
                if tipo != .pipi {
                    FormaCaca().fill(Color.panalCaca).frame(width: 36, height: 36)
                }
            }
            .frame(height: 36)
            Text(tipo.texto).font(.headline).foregroundStyle(tinta)
        }
        .frame(maxWidth: .infinity, minHeight: 96)
        .background(fondo, in: .rect(cornerRadius: 20))
        .contentShape(.rect(cornerRadius: 20))
    }
}

/// El dibujo del diseño, en una grilla de 24 × 24.
private struct FormaCaca: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x / 24 * r.width, y: r.minY + y / 24 * r.height)
        }
        var f = Path()
        f.move(to: p(12, 3))
        f.addCurve(to: p(13.7, 7.3), control1: p(14.2, 4), control2: p(14.8, 5.8))
        f.addCurve(to: p(15.8, 11.5), control1: p(16.3, 7.4), control2: p(17.3, 9.8))
        f.addCurve(to: p(20, 15.7), control1: p(18.5, 11.6), control2: p(20, 13.4))
        f.addCurve(to: p(15.8, 20), control1: p(20, 18), control2: p(18.3, 20))
        f.addLine(to: p(8.2, 20))
        f.addCurve(to: p(4, 15.7), control1: p(5.7, 20), control2: p(4, 18))
        f.addCurve(to: p(8.2, 11.5), control1: p(4, 13.4), control2: p(5.5, 11.6))
        f.addCurve(to: p(10.3, 7.3), control1: p(6.7, 9.8), control2: p(7.7, 7.4))
        f.addCurve(to: p(12, 3), control1: p(11.6, 6.2), control2: p(12.4, 5))
        f.closeSubpath()
        return f
    }
}

/// Últimos 7 días en barras: con pipí arriba, con caca abajo. Tocar un día lo abre en la lista.
private struct GraficoPanales: View {
    let porDia: [String: [Panal]]
    let hoy: String
    let elegido: String
    let elegir: (String) -> Void

    private struct Barra: Identifiable {
        let id: String      // el día, "AAAA-MM-DD"
        let nombre: String
        let total: Int
        let pipi: Int
        let caca: Int
    }

    private static let nombres = ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]

    private var barras: [Barra] {
        (0..<7).reversed().map { i in
            let d = Dia.sumar(hoy, dias: -i)
            let lista = porDia[d] ?? []
            return Barra(id: d, nombre: i == 0 ? "Hoy" : Self.nombres[Dia.diaSemana(d)], total: lista.count,
                         pipi: lista.filter { $0.tipo != .caca }.count, caca: lista.filter(\.tieneCaca).count)
        }
    }

    var body: some View {
        let dias = barras
        // Un pañal con las dos cosas cuenta en ambos colores, por eso la escala usa la suma.
        let alto = 88 / CGFloat(max(1, dias.map { $0.pipi + $0.caca }.max() ?? 1))

        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 12) {
                Text("Últimos 7 días").font(.headline)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(dias) { b in
                        Button { elegir(b.id) } label: { columna(b, alto: alto) }
                            .buttonStyle(EstiloPresion())
                            .accessibilityLabel("\(Dia.etiquetaDia(b.id, hoy: hoy)): \(b.total) pañales, \(b.pipi) con pipí, \(b.caca) con caca")
                            .accessibilityAddTraits(b.id == elegido ? .isSelected : [])
                    }
                }
                HStack(spacing: 14) {
                    leyenda(.panalPipi, "Con pipí")
                    leyenda(.panalCaca, "Con caca")
                }
            }
            .foregroundStyle(Color.michiTexto)
        }
    }

    private func columna(_ b: Barra, alto: CGFloat) -> some View {
        VStack(spacing: 4) {
            Text("\(b.total)").font(.footnote.weight(.bold)).monospacedDigit()
            if b.pipi > 0 {
                RoundedRectangle(cornerRadius: 6).fill(Color.panalPipi).frame(height: CGFloat(b.pipi) * alto)
            }
            if b.caca > 0 {
                RoundedRectangle(cornerRadius: 6).fill(Color.panalCaca).frame(height: CGFloat(b.caca) * alto)
            }
            Text(b.nombre)
                .font(.footnote.weight(b.id == elegido ? .heavy : .semibold))
                .foregroundStyle(b.id == elegido ? Color.michiPrimario : Color.michiTenue)
        }
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .bottom)
        .contentShape(Rectangle())
    }

    private func leyenda(_ color: Color, _ texto: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 11, height: 11)
            Text(texto).font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
        }
    }
}

private extension Color {
    static let panalPipi = Color(hex: 0x4A9FD8)
    static let panalCaca = Color(hex: 0xA2683C)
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
