import SwiftUI

/// Pestaña Sueño: de noche completa mientras duerme y con sol cuando está despierta.
/// Cronómetro, botón con su hora, sus 24 horas, totales, la lista de hoy y los últimos 7 días.
struct SuenoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var editando: Sueno?
    @State private var anotando = false
    @State private var ocupado = false
    @State private var exito = 0
    /// Hora en que se durmió o despertó; nil = ahora. Vuelve a "ahora" después de anotar.
    @State private var horaManual: Date?

    private var dormida: Bool { modelo.suenoEnCurso != nil }

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    Section { principal(bebe) } header: {
                        Encabezado(titulo: "Sueño", subtitulo: "Hoy durmió \(Dia.duracion(minutos: modelo.suenoHoy.total))") {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar sueño", color: dormida ? .michiLuna : .michiPrimario) { anotando = true }
                        }
                        .encabezadoLista()
                    }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                    Section {
                        VStack(spacing: 12) {
                            Barra24Horas(suenos: modelo.suenosDeHoy, zona: bebe.zona, ahora: modelo.ahora)
                            totales
                        }
                    }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                    Section("Hoy") {
                        if modelo.suenosDeHoy.isEmpty {
                            Text("Todavía no hay sueños hoy.").foregroundStyle(Color.michiTenue)
                        }
                        ForEach(modelo.suenosDeHoy) { s in
                            FilaSueno(sueno: s, bebe: bebe)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    // El que está en curso se termina con "Despertó"; los demás se editan.
                                    if !s.enCurso { editando = s }
                                }
                                .swipeActions {
                                    Button(role: .destructive) { borrar(s) } label: {
                                        Label("Borrar", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listRowBackground(Color.michiTarjeta)

                    Section { GraficoSueno(suenos: modelo.suenos, zona: bebe.zona, ahora: modelo.ahora) }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                if let e = modelo.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background {
                ZStack {
                    FondoMichi()
                    if dormida { FondoNoche().transition(.opacity) }
                }
                .animation(.easeInOut(duration: 0.4), value: dormida)
            }
            .refreshable { await modelo.recargar() }
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
            .sheet(item: $editando) { s in
                EditorSueno(sueno: s)
            }
            .sheet(isPresented: $anotando) {
                EditorSueno(sueno: nil)
            }
            .sensoryFeedback(.success, trigger: exito)
        }
    }

    // MARK: Partes

    /// Ahora mismo es de noche (igual criterio que el resto de la app: 19:00 a 5:59).
    private func esNoche(_ zona: TimeZone) -> Bool {
        let h = Dia.calendario(zona).component(.hour, from: modelo.ahora)
        return h >= 19 || h < 6
    }

    private func principal(_ bebe: Bebe) -> some View {
        let enCurso = modelo.suenoEnCurso
        let desde = enCurso?.inicio ?? modelo.ultimoSueno?.fin

        return VStack(spacing: 14) {
            VStack(spacing: 2) {
                ZStack {
                    if Apariencia.compartida.esAcuarela {
                        EscenaSuenoAcuarela(noche: esNoche(bebe.zona), durmiendo: dormida).transition(.opacity)
                    } else if esNoche(bebe.zona) {
                        DibujoLuna(durmiendo: dormida).transition(.opacity)
                    } else {
                        DibujoSol(durmiendo: dormida).transition(.opacity)
                    }
                }
                .frame(width: Apariencia.compartida.esAcuarela ? 260 : 200, height: Apariencia.compartida.esAcuarela ? 200 : 158)
                .accessibilityHidden(true)

                Text(frase(bebe, desde: desde))
                    .font(.headline)
                    .foregroundStyle(Color.michiTenue)

                // Se redibuja cada segundo; el resto de la pantalla no.
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(Self.cronometro(desde: desde, ahora: ctx.date))
                        .font(.michiRedonda(58))
                        .monospacedDigit()
                        .foregroundStyle(Color.michiTexto)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }

            if Apariencia.compartida.esAcuarela {
                Button { Task { await alternar() } } label: {
                    Text(dormida ? "Despertó" : "Se durmió")
                        .font(.title3.weight(.black))
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(EstiloPincelada(pastel: dormida ? .amarillo : .lila))
                .disabled(ocupado)
            } else {
                Button { Task { await alternar() } } label: {
                    Text(dormida ? "Despertó" : "Se durmió")
                        .font(.title3.weight(.black))
                        .foregroundStyle(dormida ? Color.michiNoche : .white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(dormida ? Color.michiLuna : Color.michiPrimario, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(EstiloPresion())
                .disabled(ocupado)
            }

            horaDelCambio(zona: bebe.zona)
            if let siesta = modelo.siesta {
                TarjetaSiesta(siesta: siesta, zona: bebe.zona, ahora: modelo.ahora)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0), value: dormida)
    }

    private func horaDelCambio(zona: TimeZone) -> some View {
        let titulo = dormida ? "Hora en que despertó" : "Hora en que se durmió"
        return HStack {
            Text(titulo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.michiTexto)
            Spacer()
            if horaManual != nil {
                Button("Ahora") { horaManual = nil }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(dormida ? Color.michiLuna : Color.michiPrimario)
                    .buttonStyle(.borderless)
            }
            DatePicker(titulo, selection: Binding(get: { horaManual ?? modelo.ahora }, set: { horaManual = horaPasada($0) }),
                       displayedComponents: .hourAndMinute)
                .labelsHidden()
                .environment(\.timeZone, zona)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 7)
        .fondoVidrio(en: .rect(cornerRadius: 24))
    }

    /// Solo se elige la hora, no el día. Si queda en el futuro y fue hace menos de 12 horas,
    /// es de ayer (a las 00:10, "23:50" es anoche). Si no, se deja en ahora.
    private func horaPasada(_ elegida: Date) -> Date {
        let ahora = Date.now
        guard elegida > ahora else { return elegida }
        let ayer = elegida.addingTimeInterval(-86_400)
        return ahora.timeIntervalSince(ayer) <= 12 * 3600 ? ayer : ahora
    }

    private func frase(_ bebe: Bebe, desde: Date?) -> String {
        guard let desde else { return "Toca \"Se durmió\" cuando se duerma" }
        let hora = Dia.hora(desde, zona: bebe.zona)
        return dormida ? "\(bebe.nombre) duerme desde las \(hora)" : "\(bebe.nombre) está despierta desde las \(hora)"
    }

    private var totales: some View {
        let hoy = modelo.suenoHoy
        let siestas = modelo.suenosDeHoy.filter { s in !(modelo.bebe.map { s.esNoche(zona: $0.zona) } ?? false) }.count

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            TarjetaDato(titulo: "Dormida hoy", valor: Dia.duracion(minutos: hoy.total), detalle: "desde las 00:00")
            TarjetaDato(titulo: "Despierta hoy", valor: Dia.duracion(minutos: modelo.despiertaHoy), detalle: "lo que va del día")
            TarjetaDato(titulo: "Siestas", valor: Dia.duracion(minutos: hoy.siesta), detalle: siestas == 1 ? "1 siesta" : "\(siestas) siestas")
            TarjetaDato(titulo: "Noche", valor: Dia.duracion(minutos: hoy.noche), detalle: "de 19:00 a 6:00")
        }
        .padding(.vertical, 4)
    }

    /// "1:24:08". Sin hora de inicio: "–:––".
    static func cronometro(desde: Date?, ahora: Date) -> String {
        guard let desde else { return "–:––" }
        let s = max(0, Int(ahora.timeIntervalSince(desde)))
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    // MARK: Acciones

    private func alternar() async {
        ocupado = true
        defer { ocupado = false }
        do {
            let en = horaManual ?? .now
            if modelo.suenoEnCurso == nil { try await modelo.seDurmio(en: en) } else { try await modelo.desperto(en: en) }
            horaManual = nil
            exito += 1
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }

    private func borrar(_ s: Sueno) {
        Task {
            do { try await modelo.borrarSueno(s) }
            catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

/// Cuándo podría tener sueño otra vez.
private struct TarjetaSiesta: View {
    let siesta: SiestaSugerida
    let zona: TimeZone
    let ahora: Date

    var body: some View {
        TarjetaVidrio {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: siesta.deNoche ? "moon.fill" : "zzz")
                    .foregroundStyle(siesta.deNoche ? Color.suenoNoche : Color.suenoSiesta)
                    .frame(width: 36, height: 36)
                    .background((siesta.deNoche ? Color.suenoNoche : Color.suenoSiesta).opacity(0.18), in: .circle)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(siesta.deNoche ? "Próximo sueño" : "Próxima siesta").font(.subheadline.weight(.bold))
                        Spacer()
                        Text(cuando).font(.subheadline.weight(.bold)).foregroundStyle(Color.michiTenue)
                    }
                    Text(siesta.horas(zona: zona))
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .monospacedDigit()
                    Text("\(siesta.conSusDatos ? "Según sus últimos 7 días y su edad" : "Según su edad"). Es una guía: mandan sus señales, como bostezar o refregarse los ojos.")
                        .font(.footnote)
                        .foregroundStyle(Color.michiTenue)
                }
            }
            .foregroundStyle(Color.michiTexto)
        }
        .accessibilityElement(children: .combine)
    }

    private var cuando: String {
        if ahora < siesta.desde { return "en \(Dia.hace(ahora, ahora: siesta.desde))" }
        return ahora <= siesta.hasta ? "buen momento" : "ya pasó la hora"
    }
}

/// Sus 24 horas: cada sueño de hoy en su lugar del día, violeta la noche y amarillo las siestas.
private struct Barra24Horas: View {
    let suenos: [Sueno]
    let zona: TimeZone
    let ahora: Date

    var body: some View {
        let inicio = Dia.calendario(zona).startOfDay(for: ahora)

        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 8) {
                Text("Sus 24 horas").font(.headline).foregroundStyle(Color.michiTexto)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Color.michiTenue.opacity(0.18)
                        ForEach(suenos) { s in
                            let a = parte(s.inicio, desde: inicio)
                            let b = parte(s.fin ?? ahora, desde: inicio)
                            RoundedRectangle(cornerRadius: 7)
                                .fill(s.esNoche(zona: zona) ? Color.suenoNoche : Color.suenoSiesta)
                                .frame(width: max(4, (b - a) * g.size.width))
                                .offset(x: a * g.size.width)
                        }
                    }
                }
                .frame(height: 42)
                .clipShape(.rect(cornerRadius: 13))
                HStack {
                    Text("0 h"); Spacer(); Text("6 h"); Spacer(); Text("12 h"); Spacer(); Text("18 h"); Spacer(); Text("24 h")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.michiTenue)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sus 24 horas: \(suenos.count) \(suenos.count == 1 ? "sueño" : "sueños") hoy")
    }

    /// Qué parte del día va a esa hora: 0 es la medianoche de hoy y 1 la de mañana.
    private func parte(_ d: Date, desde inicio: Date) -> CGFloat {
        min(1, max(0, d.timeIntervalSince(inicio) / 86_400))
    }
}

/// Horas dormidas en los últimos 7 días: siestas arriba y noche abajo.
private struct GraficoSueno: View {
    let suenos: [Sueno]
    let zona: TimeZone
    let ahora: Date

    private struct Barra: Identifiable {
        let id: Int         // días atrás: 6 … 0
        let nombre: String
        let siesta: Int     // minutos
        let noche: Int
    }

    private static let nombres = ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]

    private var barras: [Barra] {
        let cal = Dia.calendario(zona)
        let hoy = cal.startOfDay(for: ahora)
        return (0..<7).reversed().map { i in
            let dia = cal.date(byAdding: .day, value: -i, to: hoy) ?? hoy
            // Los días pasados se miden completos, hasta su último segundo.
            let corte = i == 0 ? ahora : (cal.date(byAdding: .day, value: 1, to: dia) ?? ahora).addingTimeInterval(-1)
            let m = Dia.minutosSueno(suenos, zona: zona, ahora: corte)
            return Barra(id: i, nombre: i == 0 ? "Hoy" : Self.nombres[Dia.diaSemana(Dia.clave(dia, zona: zona))],
                         siesta: m.siesta, noche: m.noche)
        }
    }

    var body: some View {
        let dias = barras
        let alto = 88 / CGFloat(max(60, dias.map { $0.siesta + $0.noche }.max() ?? 60))

        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 12) {
                Text("Últimos 7 días").font(.headline)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(dias) { b in columna(b, alto: alto) }
                }
                HStack(spacing: 14) {
                    leyenda(.suenoSiesta, "Siestas")
                    leyenda(.suenoNoche, "Noche")
                    Text("en horas").font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
                }
            }
            .foregroundStyle(Color.michiTexto)
        }
    }

    private func columna(_ b: Barra, alto: CGFloat) -> some View {
        VStack(spacing: 4) {
            Text("\(Int((Double(b.siesta + b.noche) / 60).rounded()))").font(.footnote.weight(.bold)).monospacedDigit()
            if b.siesta > 0 {
                RoundedRectangle(cornerRadius: 6).fill(Color.suenoSiesta).frame(height: CGFloat(b.siesta) * alto)
            }
            if b.noche > 0 {
                RoundedRectangle(cornerRadius: 6).fill(Color.suenoNoche).frame(height: CGFloat(b.noche) * alto)
            }
            Text(b.nombre).font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
        }
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(b.nombre): \(Dia.duracion(minutos: b.siesta + b.noche)), \(Dia.duracion(minutos: b.siesta)) de siestas")
    }

    private func leyenda(_ color: Color, _ texto: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 11, height: 11)
            Text(texto).font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
        }
    }
}

/// Luna durmiendo, en un lienzo de 200 × 158.
/// Versión cute: Michi en acuarela con la luna o el sol. Dormida va en su nube; despierta, con los ojos abiertos.
/// El sol y la luna siguen la regla de la app: hora del día (sol/luna) + estado (dormida/despierta).
private struct EscenaSuenoAcuarela: View {
    let noche: Bool
    let durmiendo: Bool

    var body: some View {
        ZStack {
            ManchaAcuarela(pastel: noche ? .lila : .amarillo, tamano: 220)
                .opacity(noche ? 0.45 : 0.8)
            Image(astro).resizable().scaledToFit()
                .frame(width: 96, height: 96)
                .offset(x: 80, y: -56)
            if durmiendo {
                Image(Dibujo.nubeBebe.imagen).resizable().scaledToFit()
                    .frame(width: 210, height: 210)
                    .offset(y: 14)
            } else {
                Image(Dibujo.bebe.imagen).resizable().scaledToFit()
                    .frame(width: 140, height: 140)
                    .offset(y: 18)
            }
        }
    }

    private var astro: String {
        switch (noche, durmiendo) {
        case (true, true): Dibujo.luna.imagen
        case (true, false): Dibujo.lunaDespierta.imagen
        case (false, true): Dibujo.solDormido.imagen
        case (false, false): Dibujo.sol.imagen
        }
    }
}

private struct DibujoLuna: View {
    var durmiendo = true
    var body: some View {
        Canvas { c, _ in
            c.fill(circulo(100, 80, 76), with: .color(.white.opacity(0.05)))
            c.fill(circulo(100, 80, 56), with: .color(.white.opacity(0.07)))
            c.fill(circulo(92.3, 83, 44).subtracting(circulo(111.5, 70.5, 37.6)), with: .color(.michiLuna))
            let tinta = Color(hex: 0x7A5510)
            if durmiendo {
                var cara = Path()
                cara.move(to: CGPoint(x: 76, y: 77))
                cara.addCurve(to: CGPoint(x: 86, y: 77), control1: CGPoint(x: 79, y: 81), control2: CGPoint(x: 84, y: 81))
                cara.move(to: CGPoint(x: 82, y: 92))
                cara.addCurve(to: CGPoint(x: 91, y: 91), control1: CGPoint(x: 86, y: 94), control2: CGPoint(x: 89, y: 93))
                c.stroke(cara, with: .color(tinta), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                var z = c.resolve(Text("zzz").font(.system(size: 17, weight: .heavy)))
                z.shading = .color(Color(hex: 0xF4F0FF))
                c.draw(z, at: CGPoint(x: 140, y: 42))
            } else {
                // despierta: ojos abiertos y una sonrisa
                c.fill(circulo(79, 78, 2.4), with: .color(tinta))
                c.fill(circulo(88, 76, 2.4), with: .color(tinta))
                var boca = Path()
                boca.move(to: CGPoint(x: 79, y: 88))
                boca.addCurve(to: CGPoint(x: 90, y: 86), control1: CGPoint(x: 83, y: 92), control2: CGPoint(x: 87, y: 90))
                c.stroke(boca, with: .color(tinta), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            let estrellas: [(CGFloat, CGFloat, CGFloat)] = [(140, 44, 3), (156, 70, 2.2), (38, 48, 2.2), (24, 94, 2.8), (172, 108, 2.8)]
            for (x, y, r) in estrellas {
                c.fill(circulo(x, y, r), with: .color(Color(hex: 0xF4F0FF)))
            }
        }
    }
}

/// Sol despierto, en un lienzo de 200 × 158.
private struct DibujoSol: View {
    var durmiendo = false
    var body: some View {
        Canvas { c, _ in
            c.fill(circulo(100, 80, 76), with: .color(Color(hex: 0xFFE9B8)))
            var rayos = Path()
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4
                rayos.move(to: CGPoint(x: 100 + cos(a) * 51, y: 80 + sin(a) * 51))
                rayos.addLine(to: CGPoint(x: 100 + cos(a) * 62, y: 80 + sin(a) * 62))
            }
            c.stroke(rayos, with: .color(Color(hex: 0xF0AF28)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            c.fill(circulo(100, 80, 39), with: .color(Color(hex: 0xFFCB4D)))
            let tinta = Color(hex: 0x7A5510)
            var cara = Path()
            if durmiendo {
                // ojos dormidos y boquita
                cara.move(to: CGPoint(x: 84, y: 76)); cara.addCurve(to: CGPoint(x: 94, y: 76), control1: CGPoint(x: 87, y: 80), control2: CGPoint(x: 91, y: 80))
                cara.move(to: CGPoint(x: 106, y: 76)); cara.addCurve(to: CGPoint(x: 116, y: 76), control1: CGPoint(x: 109, y: 80), control2: CGPoint(x: 113, y: 80))
                cara.move(to: CGPoint(x: 96, y: 90)); cara.addCurve(to: CGPoint(x: 104, y: 90), control1: CGPoint(x: 99, y: 93), control2: CGPoint(x: 101, y: 93))
            } else {
                cara.move(to: CGPoint(x: 88, y: 74)); cara.addLine(to: CGPoint(x: 88, y: 78))
                cara.move(to: CGPoint(x: 112, y: 74)); cara.addLine(to: CGPoint(x: 112, y: 78))
                cara.move(to: CGPoint(x: 89, y: 88))
                cara.addCurve(to: CGPoint(x: 111, y: 88), control1: CGPoint(x: 95, y: 95), control2: CGPoint(x: 105, y: 95))
            }
            c.stroke(cara, with: .color(tinta), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            if durmiendo {
                var z = c.resolve(Text("zzz").font(.system(size: 16, weight: .heavy)))
                z.shading = .color(tinta)
                c.draw(z, at: CGPoint(x: 150, y: 44))
            }
        }
    }
}

private func circulo(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

private struct FilaSueno: View {
    let sueno: Sueno
    let bebe: Bebe

    private var noche: Bool { sueno.esNoche(zona: bebe.zona) }
    private var minutos: Int { Int(((sueno.fin ?? .now).timeIntervalSince(sueno.inicio)) / 60) }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: noche ? "moon.fill" : "cloud.sun.fill")
                .foregroundStyle(noche ? Color.suenoNoche : Color.suenoSiesta)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Dia.hora(sueno.inicio, zona: bebe.zona)) → \(sueno.fin.map { Dia.hora($0, zona: bebe.zona) } ?? "ahora")")
                    .font(.headline)
                    .monospacedDigit()
                Text([noche ? "Noche" : "Siesta", bebe.nombreDe(sueno.registradoPor)].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(Color.michiTenue)
            }
            Spacer()
            if sueno.enCurso {
                Text("Durmiendo").font(.subheadline.weight(.semibold))
            } else {
                Text(Dia.duracion(minutos: minutos)).font(.subheadline.weight(.semibold))
            }
        }
    }
}

extension Color {
    /// Colores de sueño: fondo noche, botón luna y acento violeta.
    static let michiNoche = Color(hex: 0x2B2340)
    static let michiLuna = Color(hex: 0xFFD27A)
    static let michiSueno = Color(hex: 0x6B5BD2)
    /// En la barra de 24 horas, la lista y el gráfico.
    static let suenoNoche = Color(hex: 0x8C7CE8)
    static let suenoSiesta = Color(hex: 0xFFC55C)
}

#Preview {
    SuenoView().environment(Modelo.demo())
}
