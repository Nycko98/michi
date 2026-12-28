import SwiftUI

private extension Modelo {
    /// Hace el cambio en Hitos o diario y trae los datos nuevos.
    func cambiarRecuerdos(_ aviso: String, _ accion: (any RepositorioMichi, String) async throws -> Void) async throws {
        guard let id = bebe?.id else { return }
        try await accion(recuerdos.repo, id)
        self.aviso = Aviso(texto: aviso)
        await recuerdos.cargar(id)
    }
}

struct EditorHito: View {
    @Environment(Modelo.self) private var modelo
    let hito: Hito?
    @State private var titulo: String
    @State private var dia: String
    @State private var nota: String

    /// `titulo`: el sugerido que tocaron, cuando es uno nuevo.
    init(hito: Hito?, titulo: String = "") {
        self.hito = hito
        _titulo = State(initialValue: hito?.titulo ?? titulo)
        _dia = State(initialValue: hito?.fecha ?? Dia.clave(.now, zona: Config.zona))
        _nota = State(initialValue: hito?.nota ?? "")
    }

    private var borrado: (() async throws -> Void)? {
        guard let id = hito?.id else { return nil }
        return {
            try await modelo.cambiarRecuerdos("Hito borrado") { repo, bebe in
                try await repo.borrarHito(bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: hito == nil ? "Nuevo hito" : "Editar hito", valido: !limpio(titulo).isEmpty, guardar: {
            try await modelo.cambiarRecuerdos("Hito guardado") { repo, bebe in
                try await repo.guardarHito(bebeId: bebe, id: hito?.id, fecha: dia,
                                           titulo: String(limpio(titulo).prefix(80)), nota: String(limpio(nota).prefix(1000)))
            }
        }, borrar: borrado) {
            Section("¿Qué pasó?") {
                TextField("Ej.: Primera carcajada", text: $titulo)
            }
            Section {
                CampoDia(titulo: "Fecha", dia: $dia, desde: modelo.bebe?.nacimiento, hasta: modelo.hoyClave)
            } footer: {
                if let n = modelo.bebe?.nacimiento { Text("Tenía \(Dia.edad(nacimiento: n, en: dia)).") }
            }
            Section("Nota") {
                TextField("Cómo fue, dónde estaban, qué la hizo reír…", text: $nota, axis: .vertical).lineLimit(3...10)
            }
        }
    }
}

struct EditorDiario: View {
    @Environment(Modelo.self) private var modelo
    let entrada: EntradaDiario?
    @State private var dia: String
    @State private var conHora: Bool
    @State private var hora: Date
    @State private var temas: Set<TemaDiario>
    @State private var quePaso: String
    @State private var queFunciono: String

    init(entrada: EntradaDiario?) {
        self.entrada = entrada
        _dia = State(initialValue: entrada?.fecha ?? Dia.clave(.now, zona: Config.zona))
        _conHora = State(initialValue: entrada == nil || entrada?.hora != nil)
        _hora = State(initialValue: Self.fecha(entrada?.hora))
        _temas = State(initialValue: Set(entrada?.temas ?? []))
        _quePaso = State(initialValue: entrada?.quePaso ?? "")
        _queFunciono = State(initialValue: entrada?.queFunciono ?? "")
    }

    /// "15:20" → hoy a esa hora (solo importan la hora y los minutos). nil = ahora.
    private static func fecha(_ hhmm: String?) -> Date {
        let p = (hhmm ?? "").split(separator: ":").compactMap { Int($0) }
        guard p.count >= 2 else { return .now }
        return Dia.calendario(Config.zona).date(bySettingHour: p[0], minute: p[1], second: 0, of: .now) ?? .now
    }

    private var borrado: (() async throws -> Void)? {
        guard let id = entrada?.id else { return nil }
        return {
            try await modelo.cambiarRecuerdos("Entrada borrada") { repo, bebe in
                try await repo.borrarDiario(bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: entrada == nil ? "Escribir en el diario" : "Editar entrada", valido: !limpio(quePaso).isEmpty, guardar: {
            let etiquetas = TemaDiario.allCases.filter(temas.contains).map(\.rawValue)
            try await modelo.cambiarRecuerdos(entrada == nil ? "Guardado en el diario" : "Entrada actualizada") { repo, bebe in
                try await repo.guardarDiario(bebeId: bebe, id: entrada?.id, fecha: dia,
                                             hora: conHora ? Dia.hora(hora, zona: Config.zona) : nil, etiquetas: etiquetas,
                                             quePaso: String(limpio(quePaso).prefix(1500)),
                                             queFunciono: String(limpio(queFunciono).prefix(1500)))
            }
        }, borrar: borrado) {
            Section("¿Qué pasó?") {
                TextField("Tuvo un llanto que no paraba por unos 40 min…", text: $quePaso, axis: .vertical).lineLimit(3...12)
            }
            Section("¿Qué funcionó?") {
                TextField("Se durmió una siesta y después tomó lechita", text: $queFunciono, axis: .vertical).lineLimit(3...12)
            }
            Section {
                Flujo {
                    ForEach(TemaDiario.allCases) { t in
                        ChipTexto(texto: t.texto, elegido: temas.contains(t)) {
                            if temas.contains(t) { temas.remove(t) } else if temas.count < 6 { temas.insert(t) }
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("Tema")
            } footer: {
                Text("Hasta 6. Sirven para encontrarlo después.")
            }
            Section {
                CampoDia(titulo: "Día", dia: $dia, desde: modelo.bebe?.nacimiento, hasta: modelo.hoyClave)
                Toggle("Con hora", isOn: $conHora).tint(.michiPrimario)
                if conHora {
                    DatePicker("Hora", selection: $hora, displayedComponents: .hourAndMinute)
                        .environment(\.timeZone, Config.zona)
                }
            }
        }
    }
}
