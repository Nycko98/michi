import SwiftUI

/// Juegos: cronómetro, qué juego, lo de hoy, tiempo en pantalla y boca abajo de la semana.
struct JuegosView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var elegido: TipoActividad = .tummy
    @State private var todos = false
    @State private var ocupado = false
    @State private var exito = 0
    @State private var hoja: Hoja?

    private struct Hoja: Identifiable {
        let actividad: Actividad?
        var id: String { actividad?.id ?? "nueva" }
    }

    private var juegos: ModeloJuegos { modelo.juegos }
    private var tipo: TipoActividad { juegos.enCurso?.tipo ?? elegido }

    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let bebe = modelo.bebe { contenido(bebe) }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .refreshable { await cargar() }
        }
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0), value: juegos.enCurso?.inicio)
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0), value: todos)
        .sensoryFeedback(.selection, trigger: elegido)
        .sensoryFeedback(.success, trigger: exito)
        .task(id: modelo.bebe?.id) {
            while !Task.isCancelled {
                await cargar()
                try? await Task.sleep(for: .seconds(15))
            }
        }
        .sheet(item: $hoja) { EditorActividad(actividad: $0.actividad) }
    }

    @ViewBuilder
    private func contenido(_ bebe: Bebe) -> some View {
        let hoy = modelo.hoyClave
        let minutos = juegos.minutos(dia: hoy, zona: bebe.zona, ahora: modelo.ahora)
        let jugado = minutos.filter { $0.key != .pantalla }.values.reduce(0, +)
        let limite = bebe.limitePantalla ?? 0

        Encabezado(titulo: "Juegos", subtitulo: jugado == 0 ? "Hoy: todavía nada" : "Hoy: \(Dia.duracion(minutos: jugado))", dibujo: Dibujo.sonajero, mancha: Pastel.lila) {
            BotonVidrio(icono: "plus", etiqueta: "Agregar un juego que se les pasó") { hoja = Hoja(actividad: nil) }
        }
        if let error = juegos.error { Text(error).font(.footnote).foregroundStyle(.red) }

        cronometro(limite: limite, pantalla: minutos[.pantalla] ?? 0)
        tablero
        if juegos.cargado {
            listaHoy(juegos.delDia(hoy, zona: bebe.zona, ahora: modelo.ahora), bebe)
            TarjetaPantalla(minutos: minutos[.pantalla] ?? 0, limite: limite, cambiar: cambiarLimite)
            SemanaBocaAbajo(dias: (0..<7).reversed().map { i in
                let d = Dia.sumar(hoy, dias: -i)
                return SemanaBocaAbajo.Barra(id: d, nombre: i == 0 ? "Hoy" : SemanaBocaAbajo.nombres[Dia.diaSemana(d)],
                             minutos: juegos.minutos(dia: d, zona: bebe.zona, ahora: modelo.ahora)[.tummy] ?? 0)
            })
        }
    }

    // MARK: Partes

    private func cronometro(limite: Int, pantalla: Int) -> some View {
        let enCurso = juegos.enCurso
        return VStack(spacing: 6) {
            Label(tipo.texto, systemImage: tipo.icono).font(.headline)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(Self.reloj(enCurso.map { ctx.date.timeIntervalSince($0.inicio) } ?? 0))
                    .font(.system(size: 66, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            if let consejo = nota(enCurso, limite: limite, pantalla: pantalla) {
                Text(consejo).font(.subheadline.weight(.semibold)).opacity(0.9).multilineTextAlignment(.center)
            }
            Button { Task { await alternar() } } label: {
                Text(enCurso == nil ? "Empezar" : "Terminar")
                    .font(.title3.weight(.black))
                    .foregroundStyle(Color.michiNoche)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Color.michiLuna, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(EstiloPresion())
            .disabled(ocupado)
            .padding(.top, 8)
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color(hex: enCurso == nil ? 0x3A2030 : 0x177A63), in: .rect(cornerRadius: 28))
    }

    private func nota(_ enCurso: Actividad?, limite: Int, pantalla: Int) -> String? {
        switch tipo {
        case .tummy:
            return "Siempre despierta y con un adulto mirando. Si se cansa o llora, se termina."
        case .pantalla where limite > 0 && enCurso != nil:
            return pantalla >= limite ? "Límite de hoy cumplido" : "Quedan \(Dia.duracion(minutos: limite - pantalla)) del límite de hoy"
        default:
            return nil
        }
    }

    private var tablero: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(todos ? TipoActividad.allCases : Array(TipoActividad.allCases.prefix(6))) { t in
                    Button { elegido = t } label: {
                        VStack(spacing: 8) {
                            if Apariencia.compartida.esAcuarela {
                                DibujoAcuarela(t.dibujo, tamano: 46, mancha: t.pastel)
                            } else {
                                Image(systemName: t.icono).font(.title2).foregroundStyle(t.color).frame(height: 30)
                            }
                            Text(t.texto)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.michiTexto)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 92)
                        .fondoVidrio(en: .rect(cornerRadius: 20))
                        .overlay {
                            if t == tipo { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.michiPrimario, lineWidth: 3) }
                        }
                        .contentShape(.rect(cornerRadius: 20))
                    }
                    .buttonStyle(EstiloPresion())
                    .accessibilityAddTraits(t == tipo ? .isSelected : [])
                }
            }
            // Con uno en curso no se puede cambiar: primero se termina.
            .disabled(juegos.enCurso != nil)
            .opacity(juegos.enCurso == nil ? 1 : 0.6)

            Button { todos.toggle() } label: {
                Text(todos ? "Ver menos" : "Ver los \(TipoActividad.allCases.count) juegos")
                    .font(.headline)
                    .foregroundStyle(Color.michiPrimario)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color.michiPrimario.opacity(0.14), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(EstiloPresion())
        }
    }

    private func listaHoy(_ lista: [Actividad], _ bebe: Bebe) -> some View {
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hoy").font(.headline)
                if lista.isEmpty { Text("Sin juegos anotados hoy.").foregroundStyle(Color.michiTenue) }
                ForEach(lista) { a in
                    Button { hoja = Hoja(actividad: a) } label: {
                        FilaActividad(actividad: a, zona: bebe.zona, ahora: modelo.ahora, quien: bebe.nombreDe(a.registradoPor))
                    }
                    .buttonStyle(EstiloPresion())
                }
            }
            .foregroundStyle(Color.michiTexto)
        }
    }

    /// "4:05", o "1:02:09" pasada la hora.
    static func reloj(_ segundos: TimeInterval) -> String {
        let s = max(0, Int(segundos))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: Acciones

    private func cargar() async {
        guard let id = modelo.bebe?.id else { return }
        await juegos.cargar(id)
    }

    private func alternar() async {
        guard let id = modelo.bebe?.id, !ocupado else { return }
        ocupado = true
        defer { ocupado = false }
        do {
            if let a = juegos.enCurso {
                try await juegos.terminar(id)
                elegido = a.tipo
                modelo.aviso = .init(texto: "\(a.tipo.texto): \(Dia.duracion(minutos: Int((Date.now.timeIntervalSince(a.inicio) / 60).rounded())))")
            } else {
                try await juegos.empezar(id, elegido)
            }
            exito += 1
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }

    private func cambiarLimite(_ minutos: Int) {
        Task {
            do { try await modelo.cambiarLimitePantalla(minutos) }
            catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

extension TipoActividad {
    var color: Color {
        switch self {
        case .tummy: Color(hex: 0x3BAA7E)
        case .gimnasio: Color(hex: 0xD9662B)
        case .lectura: Color(hex: 0x3279BB)
        case .musica: Color(hex: 0x9A5FD0)
        case .bano: Color(hex: 0x2A9DB5)
        case .paseo: Color(hex: 0x4E9A3B)
        case .piel: Color(hex: 0xE5577E)
        case .gorjeos: Color(hex: 0xC98A12)
        case .estimulacion: Color(hex: 0x8B6FD6)
        case .pantalla: Color(hex: 0x6B7280)
        case .otro: Color(hex: 0xB8703A)
        }
    }
}

// MARK: - Piezas

private struct FilaActividad: View {
    let actividad: Actividad
    let zona: TimeZone
    let ahora: Date
    let quien: String?

    var body: some View {
        let fin = actividad.fin ?? ahora
        HStack(spacing: 12) {
            Image(systemName: actividad.tipo.icono)
                .foregroundStyle(actividad.tipo.color)
                .frame(width: 36, height: 36)
                .background(actividad.tipo.color.opacity(0.15), in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(actividad.tipo.texto).font(.body.weight(.bold))
                Text(detalle).font(.subheadline).foregroundStyle(Color.michiTenue)
            }
            Spacer()
            Text(actividad.fin == nil ? "En curso" : Dia.duracion(minutos: Int((fin.timeIntervalSince(actividad.inicio) / 60).rounded())))
                .font(.subheadline.weight(.bold))
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var detalle: String {
        let horas = "\(Dia.hora(actividad.inicio, zona: zona)) a \(actividad.fin.map { Dia.hora($0, zona: zona) } ?? "ahora")"
        let nota = (actividad.nota ?? "").isEmpty ? nil : actividad.nota
        return [horas, quien, nota].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Minutos de pantalla de hoy contra el límite diario de la familia.
private struct TarjetaPantalla: View {
    let minutos: Int
    let limite: Int
    let cambiar: (Int) -> Void

    private static let opciones = [0, 5, 10, 15, 20, 30, 45, 60, 90, 120]

    var body: some View {
        let pasada = limite > 0 && minutos >= limite
        let color: Color = pasada ? .red : .michiOk

        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Pantalla").font(.headline)
                    Spacer()
                    Text(limite == 0 ? "\(minutos) min hoy" : "\(minutos) de \(limite) min")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(color)
                }
                if limite > 0 {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.michiTenue.opacity(0.18))
                            Capsule().fill(color).frame(width: g.size.width * min(1, CGFloat(minutos) / CGFloat(limite)))
                        }
                    }
                    .frame(height: 12)
                }
                HStack {
                    Text("Límite al día").font(.body.weight(.semibold))
                    Spacer()
                    Menu {
                        ForEach(Self.opciones, id: \.self) { m in
                            Button { cambiar(m) } label: {
                                if m == limite { Label(texto(m), systemImage: "checkmark") } else { Text(texto(m)) }
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(texto(limite))
                            Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.michiPrimario)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Color.michiPrimario.opacity(0.14), in: .capsule)
                    }
                }
                Text("El límite cambia para toda la familia.").font(.footnote).foregroundStyle(Color.michiTenue)
            }
            .foregroundStyle(Color.michiTexto)
        }
    }

    private func texto(_ m: Int) -> String { m == 0 ? "Sin límite" : Dia.duracion(minutos: m) }
}

/// Minutos boca abajo en los últimos 7 días.
private struct SemanaBocaAbajo: View {
    struct Barra: Identifiable {
        let id: String
        let nombre: String
        let minutos: Int
    }

    let dias: [Barra]

    static let nombres = ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]

    var body: some View {
        let alto = 80 / CGFloat(max(10, dias.map(\.minutos).max() ?? 10))
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 12) {
                Text("Boca abajo, últimos 7 días").font(.headline)
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(dias) { d in
                        VStack(spacing: 4) {
                            Text("\(d.minutos)").font(.footnote.weight(.bold)).monospacedDigit()
                            RoundedRectangle(cornerRadius: 6)
                                .fill(d.minutos == 0 ? Color.michiTenue.opacity(0.18) : TipoActividad.tummy.color)
                                .frame(height: max(5, CGFloat(d.minutos) * alto))
                            Text(d.nombre).font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
                        }
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .bottom)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(d.nombre): \(d.minutos) minutos")
                    }
                }
                Text("en minutos").font(.footnote.weight(.semibold)).foregroundStyle(Color.michiTenue)
            }
            .foregroundStyle(Color.michiTexto)
        }
    }
}

// MARK: - Editor

/// Agregar uno que se les pasó o corregir horas.
struct EditorActividad: View {
    @Environment(Modelo.self) private var modelo
    let actividad: Actividad?
    @State private var tipo: TipoActividad
    @State private var inicio: Date
    @State private var fin: Date
    @State private var nota: String

    init(actividad: Actividad?) {
        self.actividad = actividad
        _tipo = State(initialValue: actividad?.tipo ?? .tummy)
        _inicio = State(initialValue: actividad?.inicio ?? .now.addingTimeInterval(-600))
        _fin = State(initialValue: actividad?.fin ?? .now)
        _nota = State(initialValue: actividad?.nota ?? "")
    }

    /// Una en curso se corrige sin ponerle fin: para eso está "Terminar".
    private var enCurso: Bool { actividad != nil && actividad?.fin == nil }

    private var problema: String? {
        if enCurso { return nil }
        if fin <= inicio { return "Debe terminar después de empezar." }
        if fin.timeIntervalSince(inicio) > 6 * 3600 { return "No puede durar más de 6 horas." }
        return nil
    }

    private var borrado: (() async throws -> Void)? {
        guard let id = actividad?.id, let bebe = modelo.bebe?.id else { return nil }
        return {
            try await modelo.juegos.cambiar(bebe) { try await modelo.juegos.repo.borrarActividad(bebeId: bebe, id: id) }
            modelo.aviso = .init(texto: "Juego borrado")
        }
    }

    var body: some View {
        HojaEditor(titulo: actividad == nil ? "Agregar juego" : "Editar juego", valido: problema == nil, guardar: {
            guard let bebe = modelo.bebe?.id else { return }
            try await modelo.juegos.cambiar(bebe) {
                try await modelo.juegos.repo.guardarActividad(bebeId: bebe, id: actividad?.id, tipo: tipo, inicio: inicio,
                                                              fin: enCurso ? nil : fin, nota: String(limpio(nota).prefix(300)))
            }
            modelo.aviso = .init(texto: "Juego guardado")
        }, borrar: borrado) {
            Section {
                Picker("Juego", selection: $tipo) {
                    ForEach(TipoActividad.allCases) { t in Label(t.texto, systemImage: t.icono).tag(t) }
                }
            }
            Section {
                DatePicker("Empezó", selection: $inicio, in: ...modelo.ahora)
                if !enCurso { DatePicker("Terminó", selection: $fin, in: ...modelo.ahora) }
            } footer: {
                if let problema { Text(problema).foregroundStyle(.red) }
            }
            .environment(\.timeZone, modelo.bebe?.zona ?? Config.zona)
            Section("Nota") {
                TextField("Levantó la cabeza, se rio…", text: $nota, axis: .vertical).lineLimit(2...5)
            }
        }
    }
}

#Preview {
    JuegosView().environment(Modelo.demo())
}
