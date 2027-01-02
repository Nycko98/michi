import SwiftUI

/// Resumen del día: lo que hiciste tú, los totales, sus 24 horas y cómo se repartieron.
struct ResumenView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    /// nil = hoy (así a medianoche pasa solo al día nuevo).
    @State private var diaElegido: String?
    /// Lo ya traído, por día: al volver a un día aparece al tiro mientras se actualiza.
    @State private var resumenes: [String: ResumenDia] = [:]
    @State private var error: String?

    private var hoy: String { modelo.hoyClave }
    private var dia: String { diaElegido ?? hoy }
    private var esHoy: Bool { dia == hoy }

    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Encabezado(titulo: "Resumen del día", subtitulo: Dia.etiquetaLarga(dia), dibujo: Dibujo.sol, mancha: Pastel.amarillo) { EmptyView() }
                    SelectorDia(etiqueta: Dia.etiquetaDia(dia, hoy: hoy), esHoy: esHoy) { n in
                        let d = Dia.sumar(dia, dias: n)
                        diaElegido = d >= hoy ? nil : d
                    }
                    if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                    if let r = resumenes[dia], let bebe = modelo.bebe {
                        contenido(r, bebe)
                    } else if error == nil {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .refreshable { await cargar(dia) }
        }
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: dia)
        .sensoryFeedback(.selection, trigger: dia)
        .task(id: version) { await cargar(dia) }
    }

    /// Cambia con el día y también cuando llega algo nuevo que anotó el otro.
    private var version: String {
        "\(modelo.bebe?.id ?? "")|\(dia)|\(modelo.tomas.count)|\(modelo.panales.count)|\(modelo.suenos.count)|\(modelo.suenoEnCurso?.id ?? "")"
    }

    private func cargar(_ dia: String) async {
        await modelo.cargarMiId()
        do {
            if let r = try await modelo.resumen(dia: dia) { resumenes[dia] = r }
            error = nil
        } catch is CancellationError {
            // Cambió de día antes de que llegara.
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: Contenido

    @ViewBuilder
    private func contenido(_ r: ResumenDia, _ bebe: Bebe) -> some View {
        if let yo = r.miembros.first(where: { $0.id == modelo.miId }) {
            TarjetaMiDia(yo: yo, nombreBebe: bebe.nombre, esHoy: esHoy)
        }
        totales(r)
        TarjetaVeinticuatro(tomas: modelo.tomasPorDia[dia] ?? [], panales: modelo.panalesPorDia[dia] ?? [],
                            suenos: modelo.suenos, dia: dia, zona: bebe.zona, ahora: modelo.ahora)
        TarjetaReparto(miembros: r.miembros, yo: modelo.miId)
        extras(r, bebe)
    }

    private func totales(_ r: ResumenDia) -> some View {
        let juegos = (r.juegos ?? []).filter { $0.actividad != .pantalla }.reduce(0) { $0 + $1.minutos }
        let sueno = Int(r.sueno.min.rounded())

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            TarjetaDato(titulo: "Leche", valor: "\(r.tomas.ml) ml",
                        detalle: "\(r.tomas.n) \(r.tomas.n == 1 ? "toma" : "tomas"), meta \(r.metaMl)", destacado: r.tomas.ml >= r.metaMl)
            TarjetaDato(titulo: "Pañales", valor: "\(r.panales.n)", detalle: "\(r.panales.caca) con caca")
            TarjetaDato(titulo: "Sueño", valor: sueno == 0 ? "–" : Dia.duracion(minutos: sueno),
                        detalle: "\(r.sueno.n) \(r.sueno.n == 1 ? "vez" : "veces")")
            TarjetaDato(titulo: "Juegos", valor: juegos == 0 ? "–" : Dia.duracion(minutos: juegos),
                        detalle: juegos == 0 ? "sin registros" : "en el día")
        }
    }

    /// Suplementos, juegos e hitos: solo aparecen si ese día hubo.
    @ViewBuilder
    private func extras(_ r: ResumenDia, _ bebe: Bebe) -> some View {
        if let dosis = r.suplementos, !dosis.isEmpty {
            tarjeta("Suplementos") {
                ForEach(dosis) { d in
                    linea(d.dado ? "checkmark.circle.fill" : "circle", d.dado ? Color.michiOk : Color.michiTenue,
                          d.nombre, detalle(d, bebe))
                }
            }
        }
        if let juegos = r.juegos, !juegos.isEmpty {
            tarjeta("Juegos") {
                ForEach(juegos) { j in
                    linea(j.actividad.icono, .michiPrimario, j.actividad.texto, Dia.duracion(minutos: j.minutos))
                }
            }
        }
        if let hitos = r.hitos, !hitos.isEmpty {
            tarjeta("Hitos") {
                ForEach(hitos, id: \.self) { h in linea("star.fill", .michiPrimario, h, "") }
            }
        }
    }

    private func detalle(_ d: ResumenDia.Dosis, _ bebe: Bebe) -> String {
        guard d.dado else { return esHoy ? "todavía no se marca" : "no se marcó" }
        let hora: String? = d.en.map { "a las \(Dia.hora($0, zona: bebe.zona))" }
        return [hora, bebe.nombreDe(d.por)].compactMap { $0 }.joined(separator: " · ")
    }

    private func tarjeta<C: View>(_ titulo: String, @ViewBuilder _ filas: () -> C) -> some View {
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 10) {
                Text(titulo).font(.headline).foregroundStyle(Color.michiTexto)
                filas()
            }
        }
    }

    private func linea(_ icono: String, _ color: Color, _ texto: String, _ detalle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icono).foregroundStyle(color).frame(width: 24)
            Text(texto).font(.body.weight(.semibold)).foregroundStyle(Color.michiTexto)
            Spacer()
            Text(detalle).font(.subheadline).foregroundStyle(Color.michiTenue)
        }
        .accessibilityElement(children: .combine)
    }
}

extension Modelo {
    func resumen(dia: String) async throws -> ResumenDia? {
        guard let id = bebe?.id else { return nil }
        return try await repo.resumen(bebeId: id, dia: dia)
    }
}

// MARK: - Tarjetas

/// Lo que hizo quien está mirando, en frases.
private struct TarjetaMiDia: View {
    let yo: ResumenDia.Persona
    let nombreBebe: String
    let esHoy: Bool

    private struct Frase: Identifiable {
        let icono: String
        let texto: String
        var id: String { texto }
    }

    private var frases: [Frase] {
        func plural(_ n: Int, _ uno: String, _ varios: String) -> String { "\(n) \(n == 1 ? uno : varios)" }
        var f: [Frase] = []
        if yo.tomas > 0 { f.append(Frase(icono: "waterbottle.fill", texto: "Le diste \(plural(yo.tomas, "toma", "tomas")), \(yo.ml) ml")) }
        if yo.panales > 0 {
            let cacas = yo.cacas ?? 0
            f.append(Frase(icono: "face.smiling", texto: "Cambiaste \(plural(yo.panales, "pañal", "pañales"))\(cacas > 0 ? ", \(cacas) con caca" : "")"))
        }
        if yo.suenos > 0 { f.append(Frase(icono: "moon.fill", texto: "La hiciste dormir \(plural(yo.suenos, "vez", "veces"))")) }
        for a in yo.actividades ?? [] {
            f.append(Frase(icono: a.actividad.icono, texto: "\(a.actividad.texto), \(Dia.duracion(minutos: a.minutos))"))
        }
        if let s = yo.suplementos, !s.isEmpty { f.append(Frase(icono: "drop.fill", texto: "Le diste \(s.joined(separator: ", "))")) }
        for h in yo.hitos ?? [] { f.append(Frase(icono: "star.fill", texto: "Anotaste: \(h)")) }
        return f
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(esHoy ? "Tu día" : "Lo que hiciste") con \(nombreBebe), \(yo.nombre)")
                .font(.system(.title2, design: .rounded).weight(.black))
            if frases.isEmpty {
                Text(esHoy ? "Todavía no anotas nada hoy." : "Ese día no anotaste nada.").font(.body.weight(.semibold))
            }
            ForEach(frases) { f in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: f.icono).frame(width: 24)
                    Text(f.texto).font(.body.weight(.bold))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19)
        .background(Color.michiPrimario, in: .rect(cornerRadius: 28))
    }
}

/// Leche, pañales y sueño del día en una misma línea de tiempo.
private struct TarjetaVeinticuatro: View {
    let tomas: [Toma]
    let panales: [Panal]
    let suenos: [Sueno]
    let dia: String
    let zona: TimeZone
    let ahora: Date

    private struct Marca: Identifiable {
        let id: String
        let desde: CGFloat      // 0 = medianoche, 1 = la siguiente
        let ancho: CGFloat
        let color: Color
    }

    var body: some View {
        let cal = Dia.calendario(zona)
        // El mediodía UTC cae en el mismo día en Chile; de ahí se busca su medianoche.
        let inicio = cal.startOfDay(for: Dia.fecha(dia))

        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sus 24 horas").font(.headline).foregroundStyle(Color.michiTexto)
                carril("Leche", tomas.map { puntual($0.id, $0.tomadaEn, inicio, .michiPrimario) })
                carril("Pañales", panales.map { puntual($0.id, $0.cambiadoEn, inicio, Color(hex: 0xC98A12)) })
                carril("Sueño", suenos.compactMap { bloque($0, inicio) })
                HStack {
                    Text("0 h"); Spacer(); Text("12 h"); Spacer(); Text("24 h")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.michiTenue)
                .padding(.leading, 70)
                .accessibilityHidden(true)
            }
        }
    }

    private func carril(_ nombre: String, _ marcas: [Marca]) -> some View {
        HStack(spacing: 8) {
            Text(nombre)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.michiTexto)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 62, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Color.michiTenue.opacity(0.18)
                    ForEach(marcas) { m in
                        let ancho = max(6, m.ancho * g.size.width)
                        RoundedRectangle(cornerRadius: 5)
                            .fill(m.color)
                            .frame(width: ancho, height: 20)
                            .offset(x: min(m.desde * g.size.width, g.size.width - ancho))
                    }
                }
            }
            .frame(height: 28)
            .clipShape(.rect(cornerRadius: 9))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nombre): \(marcas.count)")
    }

    private func parte(_ d: Date, _ inicio: Date) -> CGFloat { min(1, max(0, d.timeIntervalSince(inicio) / 86_400)) }

    private func puntual(_ id: String, _ d: Date, _ inicio: Date, _ color: Color) -> Marca {
        Marca(id: id, desde: parte(d, inicio), ancho: 0, color: color)
    }

    /// La parte del sueño que cae en este día; nil si no lo toca.
    private func bloque(_ s: Sueno, _ inicio: Date) -> Marca? {
        let a = parte(s.inicio, inicio), b = parte(s.fin ?? ahora, inicio)
        guard b > a else { return nil }
        return Marca(id: s.id, desde: a, ancho: b - a, color: s.esNoche(zona: zona) ? .suenoNoche : .suenoSiesta)
    }
}

/// Cuánto hizo cada uno. Quien mira va primero.
private struct TarjetaReparto: View {
    let miembros: [ResumenDia.Persona]
    let yo: String?

    private static let colores = [Color(hex: 0x2F7FB8), Color(hex: 0xE08A2E), Color(hex: 0x3BAA7E), Color(hex: 0x8B6FD6)]

    private var personas: [ResumenDia.Persona] {
        miembros.filter { $0.id == yo } + miembros.filter { $0.id != yo }
    }

    var body: some View {
        if miembros.count > 1 {
            TarjetaVidrio {
                VStack(alignment: .leading, spacing: 14) {
                    Text(miembros.count == 2 ? "Entre los dos" : "Entre todos").font(.headline)
                    barra("Tomas", personas.map(\.tomas))
                    barra("Pañales", personas.map(\.panales))
                    barra("Sueños", personas.map(\.suenos))
                    if personas.contains(where: { $0.juegos > 0 }) { barra("Juegos", personas.map(\.juegos)) }
                }
                .foregroundStyle(Color.michiTexto)
            }
        }
    }

    private func barra(_ nombre: String, _ n: [Int]) -> some View {
        let total = n.reduce(0, +)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("\(personas[0].nombre) \(n[0])")
                Spacer()
                Text(nombre).foregroundStyle(Color.michiTenue)
                Spacer()
                Text(personas.indices.dropFirst().map { "\(personas[$0].nombre) \(n[$0])" }.joined(separator: " · "))
            }
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            GeometryReader { g in
                let libre = g.size.width - 3 * CGFloat(max(0, n.filter { $0 > 0 }.count - 1))
                HStack(spacing: 3) {
                    if total == 0 {
                        Capsule().fill(Color.michiTenue.opacity(0.18))
                    }
                    ForEach(n.indices.filter { n[$0] > 0 }, id: \.self) { i in
                        Capsule()
                            .fill(i == 0 ? Color.michiPrimario : Self.colores[(i - 1) % Self.colores.count])
                            .frame(width: libre * CGFloat(n[i]) / CGFloat(total))
                    }
                }
            }
            .frame(height: 13)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ResumenView().environment(Modelo.demo())
}
