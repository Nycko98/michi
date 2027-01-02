import SwiftUI

/// Inicio: "Hoy con Michi". Resumen del día con la leche, accesos rápidos y el adelanto del día.
struct HoyView: View {
    @Environment(Modelo.self) private var modelo
    @State private var anotando = false
    @State private var suplementoAbierto: Suplemento?
    @State private var nuevoBebe = false
    var abrirCuenta: () -> Void = {}
    var abrirJuegos: () -> Void = {}
    var abrirSalud: () -> Void = {}
    
    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(spacing: 14) {
                    encabezado
                    selectorBebes
                    if let bebe = modelo.bebe {
                        tarjetaLeche(bebe)
                    }
                    botonAnotar
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        tarjetaPanal
                        tarjetaSueno
                        tarjetaSuplemento
                        tarjetaJuegos
                    }
                    // Va debajo de los botones: así, cuando llega del servidor, no los corre justo al tocarlos.
                    if let p = proximo { tarjetaProximo(p) }
                    adelantoDia
                }
                .animation(.spring(duration: 0.3, bounce: 0), value: proximo?.id)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .refreshable {
                await modelo.recargar()
                if let id = modelo.bebe?.id { await modelo.salud.cargar(id) }
            }
        }
        // Cada vez que se vuelve a Hoy: los juegos no vienen en la actualización de cada 15 s.
        .task(id: modelo.bebe?.id) {
            if let id = modelo.bebe?.id { await modelo.juegos.cargar(id) }
        }
        .sheet(isPresented: $anotando) {
            EditorToma(toma: nil)
        }
        .sheet(item: $suplementoAbierto) { s in
            HojaSuplemento(suplementoId: s.id).presentationDetents([.medium])
        }
        .sheet(isPresented: $nuevoBebe) { HojaNuevoBebe() }
    }
    
    // MARK: Partes de la pantalla
    
    private var encabezado: some View {
        Encabezado(titulo: nombre.map { "Hoy con \($0)" } ?? "Hoy", subtitulo: fechaHoy, dibujo: Dibujo.bebe, mancha: Pastel.tema) {
            
            BotonVidrio(icono: "person.crop.circle", etiqueta: "Cuenta y ajustes", color: .michiTexto) {
                abrirCuenta()
            }
        }
    }
    
    /// Selector de bebés estilo historias: aparece cuando hay más de uno.
    @ViewBuilder private var selectorBebes: some View {
        if modelo.bebes.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(modelo.bebes) { b in
                        let activo = b.id == modelo.bebe?.id
                        Button { Task { await modelo.cambiarBebe(b) } } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    Circle().fill(Color.michiSuave)
                                    Text(inicial(b.nombre)).font(.title3.weight(.semibold)).foregroundStyle(Color.michiPrimario)
                                }
                                .frame(width: 54, height: 54)
                                .overlay { Circle().strokeBorder(activo ? Color.michiPrimario : .clear, lineWidth: 2.5) }
                                Text(b.nombre).font(.caption2).lineLimit(1)
                                    .foregroundStyle(activo ? Color.michiTexto : Color.michiTenue)
                                    .frame(maxWidth: 62)
                            }
                        }
                        .buttonStyle(EstiloPresion())
                    }
                    Button { nuevoBebe = true } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle().strokeBorder(Color.michiBorde, style: StrokeStyle(lineWidth: 2, dash: [4]))
                                Image(systemName: "plus").font(.title3.weight(.semibold)).foregroundStyle(Color.michiTenue)
                            }
                            .frame(width: 54, height: 54)
                            Text("Agregar").font(.caption2).foregroundStyle(Color.michiTenue)
                        }
                    }
                    .buttonStyle(EstiloPresion())
                }
                .padding(.horizontal, 2)
            }
        }
    }

    private func inicial(_ nombre: String) -> String {
        String(nombre.trimmingCharacters(in: .whitespaces).first.map(String.init)?.uppercased() ?? "·")
    }

    @ViewBuilder
    private func tarjetaLeche(_ bebe: Bebe) -> some View {
        if Apariencia.compartida.esAcuarela {
            tarjetaLecheAcuarela(bebe)
        } else {
            tarjetaLecheClasica(bebe)
        }
    }

    /// Versión cute: fondo rosado claro con una mancha de acuarela, anillo pastel y texto en tinta.
    private func tarjetaLecheAcuarela(_ bebe: Bebe) -> some View {
        let meta = bebe.metaMl
        let total = modelo.totalHoy
        let cumplida = total >= meta
        let pastel: Pastel = cumplida ? .menta : .tema
        let acento = pastel.tinta

        return HStack(spacing: 16) {
            AnilloPorcentaje(progreso: Double(total) / Double(max(meta, 1)),
                             color: pastel.fuerte, grosor: 11,
                             pista: Color.white.opacity(0.9), colorTexto: Color.michiTexto)
            VStack(alignment: .leading, spacing: 2) {
                Text("Leche de hoy")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(acento)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(total)")
                        .font(.michiRedonda(38))
                        .monospacedDigit()
                    Text("de \(meta) ml").font(.callout.weight(.bold)).foregroundStyle(acento)
                }
                Text(cumplida ? (total > meta ? "Meta cumplida · +\(total - meta) ml" : "Meta cumplida")
                              : "Faltan \(meta - total) ml")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(acento)
                Text(lineaUltima).font(.footnote.weight(.bold)).foregroundStyle(acento)
                if let proxima = modelo.textoProximaLeche {
                    Label(proxima, systemImage: "clock.fill")
                        .font(.footnote.weight(.heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.7), in: .capsule)
                        .padding(.top, 6)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.michiTexto)
        .padding(18)
        .background {
            pastel.fondo
                .overlay(alignment: .topTrailing) {
                    ManchaAcuarela(pastel: pastel, tamano: 260).offset(x: 60, y: -60)
                }
                .clipShape(.rect(cornerRadius: 28))
        }
    }

    private func tarjetaLecheClasica(_ bebe: Bebe) -> some View {
        let meta = bebe.metaMl
        let total = modelo.totalHoy
        let cumplida = total >= meta
        
        return HStack(spacing: 16) {
            AnilloPorcentaje(progreso: Double(total) / Double(max(meta, 1)))
            VStack(alignment: .leading, spacing: 2) {
                Text("Leche de hoy")
                    .font(.subheadline.weight(.bold))
                    .opacity(0.9)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(total)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("de \(meta) ml").font(.callout.weight(.bold))
                }
                Text(cumplida ? (total > meta ? "Meta cumplida · +\(total - meta) ml" : "Meta cumplida")
                              : "Faltan \(meta - total) ml")
                    .font(.footnote.weight(.heavy)).opacity(0.95)
                Text(lineaUltima).font(.footnote.weight(.bold))
                if let proxima = modelo.textoProximaLeche {
                    Label(proxima, systemImage: "clock.fill")
                        .font(.footnote.weight(.heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.22), in: .capsule)
                        .padding(.top, 6)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(cumplida ? Color.michiOk : Color.michiPrimario, in: .rect(cornerRadius: 28))
        .shadow(color: Color.michiPrimario.opacity(0.3), radius: 16, y: 8)
    }
    
    @ViewBuilder
    private var botonAnotar: some View {
        if Apariencia.compartida.esAcuarela {
            Button { anotando = true } label: {
                Label("Anotar toma", systemImage: "plus")
                    .font(.headline.weight(.heavy))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(EstiloPincelada(pastel: .tema, suave: true))
        } else {
            Button { anotando = true } label: {
                Label("Anotar toma", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .foregroundStyle(Color.michiPrimario)
            .fondoSolido(en: Capsule())
        }
    }
    
    private var proximo: ModeloSalud.Pendiente? {
        modelo.salud.proximo(hoy: modelo.hoyClave, zona: zona, ahora: modelo.ahora)
    }

    /// El control, examen o vacuna que viene. Lleva a Salud.
    private func tarjetaProximo(_ p: ModeloSalud.Pendiente) -> some View {
        let dias = Dia.diasEntre(modelo.hoyClave, p.dia)
        let cuando = Dia.enDias(dias)
        let titulo: String = dias < 0 ? "Pendiente desde \(cuando)" : cuando.prefix(1).uppercased() + String(cuando.dropFirst())
        return Button(action: abrirSalud) {
            HStack(spacing: 14) {
                HojitaCalendario(dia: p.dia)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Pastel.menta.tinta)
                    Text(p.titulo).font(.michiRedonda(20, relativa: .headline)).foregroundStyle(Color.michiTexto)
                    Text(p.detalle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Pastel.menta.tinta)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                DibujoAcuarela(.osito, tamano: 48)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Pastel.menta.fondo
                    .overlay(alignment: .topTrailing) {
                        ManchaAcuarela(pastel: .menta, tamano: 240).offset(x: 70, y: -70)
                    }
                    .clipShape(.rect(cornerRadius: 24))
            }
            .contentShape(.rect(cornerRadius: 24))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(EstiloPresion())
        .accessibilityHint("Abre Salud")
    }

    /// "El día de Michi": lo último del día, con tomas, pañales y sueños juntos (más adelante, juegos).
    private var adelantoDia: some View {
        let eventos = eventosDeHoy
        return TarjetaVidrio {
            VStack(alignment: .leading, spacing: 10) {
                Text(nombre.map { "El día de \($0)" } ?? "El día").font(.headline)
                if eventos.isEmpty {
                    Text("Todavía no hay registros hoy.")
                        .foregroundStyle(Color.michiTenue)
                }
                // Todo el día, en una caja de alto fijo que se desliza por dentro:
                // la tarjeta mide siempre lo mismo, haya 2 o 20 registros.
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(eventos) { e in
                            HStack(spacing: 10) {
                                Text(Dia.hora(e.hora, zona: zona))
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                Circle().fill(e.color).frame(width: 10, height: 10)
                                Text(e.texto).font(.subheadline.weight(.semibold))
                                Spacer()
                                if let quien = e.quien {
                                    Text(quien).font(.caption).foregroundStyle(Color.michiTenue)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                .frame(height: 170)
                .scrollIndicators(.hidden)   // sin barrita: el desvanecido de abajo ya avisa que hay más
                .scrollBounceBehavior(.basedOnSize)
                // Se desvanece arriba y abajo para que se note que hay más al deslizar.
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.06),
                        .init(color: .black, location: 0.9),
                        .init(color: .clear, location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: eventos.map(\.id))
    }

    /// Un registro del día. El id lleva el tipo delante porque una toma y un pañal podrían tener el mismo id.
    private struct EventoDia: Identifiable {
        let id: String
        let hora: Date
        let texto: String
        let color: Color
        let quien: String?
    }

    private var eventosDeHoy: [EventoDia] {
        guard let b = modelo.bebe else { return [] }
        let tomas = modelo.deHoy.map { t in
            EventoDia(id: "t-\(t.id)", hora: t.tomadaEn, texto: "Toma \(t.aprox ? "~" : "")\(t.ml) ml",
                      color: .michiPrimario, quien: b.nombreDe(t.registradoPor))
        }
        let panales = modelo.panalesDeHoy.map { p in
            EventoDia(id: "p-\(p.id)", hora: p.cambiadoEn, texto: "Pañal · \(p.tipo.texto.lowercased())",
                      color: p.color.map { Color(hex: $0.hex) } ?? Color(hex: 0xD9A400), quien: b.nombreDe(p.registradoPor))
        }
        let suenos = modelo.suenosDeHoy.map { s in
            let tipo = s.esNoche(zona: b.zona) ? "Noche" : "Siesta"
            let texto: String
            if let fin = s.fin {
                texto = "\(tipo) · \(Dia.duracion(minutos: Int(fin.timeIntervalSince(s.inicio) / 60)))"
            } else {
                texto = "\(tipo) · durmiendo"
            }
            return EventoDia(id: "s-\(s.id)", hora: s.inicio, texto: texto, color: .michiSueno, quien: b.nombreDe(s.registradoPor))
        }
        // Juegos: se suman aquí cuando esté la pestaña.
        return (tomas + panales + suenos).sorted { $0.hora > $1.hora }
    }
    
    /// "Duerme hace" o "Despierta hace", se actualiza cada minuto.
    private var tarjetaSueno: some View {
        TimelineView(.everyMinute) { ctx in
            if let s = modelo.suenoEnCurso {
                TarjetaDato(titulo: "Duerme hace", valor: Dia.hace(s.inicio, ahora: ctx.date),
                            detalle: "desde las \(Dia.hora(s.inicio, zona: zona))", oscura: true, dibujo: Dibujo.luna)
            } else if let fin = modelo.ultimoSueno?.fin {
                TarjetaDato(titulo: "Despierta hace", valor: Dia.hace(fin, ahora: ctx.date),
                            detalle: modelo.siesta.map { "\($0.deNoche ? "Sueño" : "Siesta") \($0.horas(zona: zona))" }
                                ?? "Hoy durmió \(Dia.duracion(minutos: modelo.suenoHoy.total))", oscura: true, dibujo: Dibujo.sol)
            } else {
                TarjetaDato(titulo: "Sueño", valor: "–", detalle: "Sin registros", oscura: true, dibujo: Dibujo.nube)
            }
        }
    }

    @ViewBuilder
    private var tarjetaPanal: some View {
        if let panal = modelo.ultimoPanal {
            TarjetaDato(
                titulo: "Último pañal",
                valor: "hace \(Dia.hace(panal.cambiadoEn, ahora: modelo.ahora))",
                detalle: [panal.tipo.texto, modelo.bebe?.nombreDe(panal.registradoPor)]
                    .compactMap { $0 }
                    .joined(separator: " · "),
                dibujo: Dibujo.panal
            )
        } else {
            TarjetaDato(titulo: "Último pañal", valor: "-", detalle: "Sin registros", dibujo: Dibujo.panal)
        }
    }
    
    @ViewBuilder
    private var tarjetaSuplemento: some View {
        if let s = modelo.suplementosActivos.first {
            Button { suplementoAbierto = s } label: {
                TarjetaDato(
                    titulo: s.nombre,
                    valor: s.dado ? "Dado" : "Pendiente",
                    detalle: detalleSuplemento(s),
                    destacado: !s.dado,
                    dibujo: Dibujo.gota
                )
            }
            .buttonStyle(EstiloPresion())
        } else {
            TarjetaDato(titulo: "Suplemento", valor: "–", detalle: modelo.alDia ? "Sin suplementos" : "Actualizando…", dibujo: Dibujo.gota)
        }
    }

    private var tarjetaJuegos: some View {
        let minutos = modelo.juegos.minutos(dia: modelo.hoyClave, zona: zona, ahora: modelo.ahora)
            .filter { $0.key != .pantalla }.values.reduce(0, +)
        return Button(action: abrirJuegos) {
            if let a = modelo.juegos.enCurso {
                TarjetaDato(titulo: "Jugando ahora", valor: a.tipo.texto, detalle: "desde las \(Dia.hora(a.inicio, zona: zona))", destacado: true, dibujo: a.tipo.dibujo)
            } else {
                TarjetaDato(titulo: "Juegos hoy", valor: modelo.juegos.cargado ? Dia.duracion(minutos: minutos) : "–", detalle: "toca para empezar", dibujo: Dibujo.tortuga)
            }
        }
        .buttonStyle(EstiloPresion())
    }

    private func detalleSuplemento(_ s: Suplemento) -> String {
        if let en = s.dadoEn {
            return [s.dadoPor, Dia.hora(en, zona: zona)].compactMap { $0 }.joined(separator: " · ")
        }
        return s.toca(zona: zona, ahora: modelo.ahora) ? "Ya toca" : "Toca \(s.horaAviso.prefix(5))–\(s.horaLimite.prefix(5))"
    }
    
    // MARK: Datos calculados
    
    private var nombre: String? { modelo.bebe?.nombre }
    private var zona: TimeZone {modelo.bebe?.zona ?? Config.zona}
    
    private var lineaUltima: String {
        guard let ultima = modelo.deHoy.first else { return "Aún no hay tomas hoy" }
        return "Última hace \(Dia.hace(ultima.tomadaEn, ahora: modelo.ahora)) · \(ultima.ml) ml"
    }
    
    private var fechaHoy: String {
        _ = modelo.hoy   // cambia a medianoche
        let texto = CacheFechas.compartida.formato("EEEE d 'de' MMMM", zona: zona).string(from: .now)
        return texto.prefix(1).uppercased() + texto.dropFirst()
    }
}

#Preview {
    HoyView().environment(Modelo.demo())
}
