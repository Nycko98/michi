import SwiftUI

/// Salud: lo próximo, crecimiento, vacunas, exámenes y citas.
struct SaludView: View {
    @Environment(Modelo.self) private var modelo
    @State private var hoja: Hoja?

    enum Hoja: Identifiable {
        case cita(Cita?), medicion(Medicion?), extra(VacunaExtra?), examen(Examen?), etapa(Int)

        var id: String {
            switch self {
            case .cita(let c): "cita-\(c?.id ?? "nueva")"
            case .medicion(let m): "medicion-\(m?.id ?? "nueva")"
            case .extra(let v): "extra-\(v?.id ?? "nueva")"
            case .examen(let e): "examen-\(e?.id ?? "nuevo")"
            case .etapa(let meses): "etapa-\(meses)"
            }
        }
    }

    private var salud: ModeloSalud { modelo.salud }

    var body: some View {
        List {
            if let bebe = modelo.bebe {
                let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: bebe.zona) : modelo.hoy
                let pendientes = salud.pendientes(zona: bebe.zona, ahora: modelo.ahora)

                Section {
                    if let proximo = pendientes.first {
                        Button { abrir(proximo) } label: { TarjetaProximo(pendiente: proximo, hoy: hoy) }
                            .buttonStyle(EstiloPresion())
                    } else {
                        TarjetaVidrio {
                            Text(salud.cargado ? "Nada pendiente por ahora." : salud.error == nil ? "Cargando…" : "No se pudo cargar.")
                                .foregroundStyle(Color.michiTenue)
                        }
                    }
                } header: {
                    Encabezado(titulo: "Salud", subtitulo: bebe.nacimiento.map { Dia.edad(nacimiento: $0, en: hoy) }) {
                        BotonVidrio(icono: "plus", etiqueta: "Agendar control o cita") { hoja = .cita(nil) }
                    }
                    .encabezadoLista()
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if let error = salud.error {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }

                if salud.cargado {
                    if pendientes.count > 1 {
                        Section("Después") {
                            ForEach(pendientes.dropFirst()) { p in
                                Button { abrir(p) } label: {
                                    FilaSalud(icono: p.icono, titulo: p.titulo,
                                              detalle: "\(Dia.etiquetaLarga(p.dia)), \(Dia.enDias(Dia.diasEntre(hoy, p.dia))) · \(p.detalle)")
                                }
                            }
                        }
                        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                    }

                    seccionCrecimiento(bebe)
                    seccionCalendario(hoy: hoy)
                    seccionExtras(hoy: hoy)
                    seccionExamenes(hoy: hoy)
                    seccionCitas(bebe)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(FondoMichi())
        .listSectionSpacing(.compact)
        .margenesComoHoy()
        .task(id: modelo.bebe?.id) { await cargar() }
        .refreshable { await cargar() }
        .sheet(item: $hoja) { h in
            switch h {
            case .cita(let c): EditorCita(cita: c)
            case .medicion(let m): EditorMedicion(medicion: m)
            case .extra(let v): EditorVacunaExtra(vacuna: v)
            case .examen(let e): EditorExamen(examen: e)
            case .etapa(let meses): HojaEtapa(meses: meses)
            }
        }
    }

    // MARK: Secciones

    private func seccionCrecimiento(_ bebe: Bebe) -> some View {
        Section {
            if salud.mediciones.isEmpty {
                Text("Anota el peso y la talla de cada control para ver su curva.").foregroundStyle(Color.michiTenue)
            } else {
                CurvaCrecimiento(mediciones: salud.mediciones, nacimiento: bebe.nacimiento)
                ForEach(Array(salud.mediciones.enumerated().reversed()), id: \.element.id) { i, m in
                    Button { hoja = .medicion(m) } label: {
                        FilaMedicion(medicion: m, anterior: i > 0 ? salud.mediciones[i - 1] : nil, nacimiento: bebe.nacimiento)
                    }
                }
            }
        } header: {
            TituloConBoton(titulo: "Crecimiento", boton: "Anotar") { hoja = .medicion(nil) }
        }
        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
    }

    private func seccionCalendario(hoy: String) -> some View {
        Section {
            ForEach(salud.etapas) { e in
                let n = e.pendientes.count
                let atrasada = !e.completa && e.fecha < hoy
                Button { hoja = .etapa(e.meses) } label: {
                    FilaSalud(icono: "syringe.fill", hecho: e.completa, titulo: e.nombre,
                              detalle: e.completa ? "Completas"
                                  : "\(Dia.etiquetaLarga(e.fecha)) · \(n) \(n == 1 ? "pendiente" : "pendientes")\(atrasada ? " · ¿ya se las pusieron?" : "")")
                }
            }
        } header: {
            Text("Vacunas del calendario")
        } footer: {
            Text("Calendario oficial de Chile 2026. Confirma las fechas en su vacunatorio.")
        }
        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
    }

    private func seccionExtras(hoy: String) -> some View {
        Section {
            if salud.extras.isEmpty { Text("Sin vacunas fuera del calendario.").foregroundStyle(Color.michiTenue) }
            ForEach(salud.extras) { v in
                Button { hoja = .extra(v) } label: {
                    FilaSalud(icono: "syringe.fill", hecho: v.puesta, titulo: v.nombreConDosis,
                              detalle: cuando(v.fecha, hecho: v.puesta, "Puesta", "Programada", hoy: hoy))
                }
            }
        } header: {
            TituloConBoton(titulo: "Vacunas complementarias", boton: "Agregar") { hoja = .extra(nil) }
        }
        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
    }

    private func seccionExamenes(hoy: String) -> some View {
        Section {
            if salud.examenes.isEmpty { Text("Sin exámenes anotados.").foregroundStyle(Color.michiTenue) }
            ForEach(salud.examenes) { e in
                let resultado = (e.resultado ?? "").isEmpty ? "" : "\nResultado: \(e.resultado ?? "")"
                Button { hoja = .examen(e) } label: {
                    FilaSalud(icono: "testtube.2", hecho: e.realizado, titulo: e.nombre,
                              detalle: cuando(e.fecha, hecho: e.realizado, "Realizado", "Programado", hoy: hoy) + resultado)
                }
            }
        } header: {
            TituloConBoton(titulo: "Exámenes", boton: "Agregar") { hoja = .examen(nil) }
        }
        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
    }

    private func seccionCitas(_ bebe: Bebe) -> some View {
        Section {
            if salud.citas.isEmpty { Text("Sin citas anotadas.").foregroundStyle(Color.michiTenue) }
            ForEach(salud.citas.reversed()) { c in
                let lugar = (c.lugar ?? "").isEmpty ? "" : " · \(c.lugar ?? "")"
                Button { hoja = .cita(c) } label: {
                    FilaSalud(icono: "calendar", hecho: c.fechaHora < modelo.ahora, titulo: c.titulo,
                              detalle: "\(Dia.etiquetaLarga(Dia.clave(c.fechaHora, zona: bebe.zona))), \(Dia.hora(c.fechaHora, zona: bebe.zona))\(lugar)")
                }
            }
        } header: {
            TituloConBoton(titulo: "Controles y citas", boton: "Agendar") { hoja = .cita(nil) }
        }
        .listRowBackground(Rectangle().fill(.ultraThinMaterial))
    }

    // MARK: Ayudas

    private func cuando(_ fecha: String, hecho: Bool, _ si: String, _ no: String, hoy: String) -> String {
        hecho ? "\(si): \(Dia.etiquetaLarga(fecha).lowercased())"
              : "\(no): \(Dia.etiquetaLarga(fecha).lowercased()), \(Dia.enDias(Dia.diasEntre(hoy, fecha)))"
    }

    private func abrir(_ p: ModeloSalud.Pendiente) {
        switch p.origen {
        case .cita(let c): hoja = .cita(c)
        case .etapa(let e): hoja = .etapa(e.meses)
        case .extra(let v): hoja = .extra(v)
        case .examen(let e): hoja = .examen(e)
        }
    }

    private func cargar() async {
        guard let id = modelo.bebe?.id else { return }
        await salud.cargar(id)
    }
}

// MARK: - Piezas

/// Tarjeta del color del tema con la hojita de calendario.
private struct TarjetaProximo: View {
    let pendiente: ModeloSalud.Pendiente
    let hoy: String

    var body: some View {
        let dias = Dia.diasEntre(hoy, pendiente.dia)

        HStack(spacing: 15) {
            HojitaCalendario(dia: pendiente.dia)

            VStack(alignment: .leading, spacing: 2) {
                Text(dias < 0 ? "Pendiente desde \(Dia.enDias(dias))" : "Lo próximo, \(Dia.enDias(dias))")
                    .font(.subheadline.weight(.bold))
                    .opacity(0.9)
                Text(pendiente.titulo).font(.title3.weight(.heavy))
                Text(pendiente.detalle).font(.subheadline.weight(.semibold)).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .padding(18)
        .background(Color.michiPrimario, in: .rect(cornerRadius: 28))
        .contentShape(.rect(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }
}

/// El día y el mes, como una hoja de calendario. También la usa Hoy.
struct HojitaCalendario: View {
    let dia: String

    var body: some View {
        VStack(spacing: 0) {
            Text(CacheFechas.compartida.formato("MMMM", zona: Dia.zonaUTC).string(from: Dia.fecha(dia)))
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
                .background(Color(hex: 0x3A2030))
            Text("\(Int(dia.suffix(2)) ?? 0)")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: 0x3A2030))
                .padding(.vertical, 5)
        }
        .frame(width: 70)
        .background(.white)
        .clipShape(.rect(cornerRadius: 18))
    }
}

private struct FilaSalud: View {
    let icono: String
    var hecho = false
    let titulo: String
    let detalle: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: hecho ? "checkmark" : icono)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(hecho ? Color.michiOk : Color.michiPrimario)
                .frame(width: 36, height: 36)
                .background((hecho ? Color.michiOk : Color.michiPrimario).opacity(0.14), in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).font(.body.weight(.bold)).foregroundStyle(Color.michiTexto)
                Text(detalle).font(.subheadline).foregroundStyle(Color.michiTenue)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct TituloConBoton: View {
    let titulo: String
    let boton: String
    let accion: () -> Void

    var body: some View {
        HStack {
            Text(titulo)
            Spacer()
            Button(boton, action: accion)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.michiPrimario)
                .textCase(nil)
                .accessibilityLabel("\(boton): \(titulo)")
        }
    }
}

#Preview {
    SaludView().environment(Modelo.demo())
}
