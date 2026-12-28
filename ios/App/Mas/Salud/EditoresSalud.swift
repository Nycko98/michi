import SwiftUI

// Las hojas de Salud: cita, control de crecimiento, vacuna complementaria, examen y etapa del calendario.

/// El marco común: formulario con Cancelar, Guardar, error y Borrar con confirmación.
private struct HojaEditor<Campos: View>: View {
    @Environment(\.dismiss) private var cerrar
    let titulo: String
    let valido: Bool
    let guardar: () async throws -> Void
    var borrar: (() async throws -> Void)?
    @ViewBuilder var campos: Campos

    @State private var ocupado = false
    @State private var error: String?
    @State private var confirmarBorrar = false

    init(titulo: String, valido: Bool, guardar: @escaping () async throws -> Void,
         borrar: (() async throws -> Void)?, @ViewBuilder campos: () -> Campos) {
        self.titulo = titulo; self.valido = valido; self.guardar = guardar; self.borrar = borrar; self.campos = campos()
    }

    var body: some View {
        NavigationStack {
            Form {
                campos
                if let error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
                if borrar != nil {
                    Section { Button("Borrar", role: .destructive) { confirmarBorrar = true }.disabled(ocupado) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { hacer(guardar) }.disabled(!valido || ocupado)
                }
            }
            .confirmationDialog("¿Borrar este registro?", isPresented: $confirmarBorrar, titleVisibility: .visible) {
                Button("Borrar", role: .destructive) { if let borrar { hacer(borrar) } }
            } message: {
                Text("Se borra para toda la familia. No se puede deshacer.")
            }
        }
    }

    private func hacer(_ accion: @escaping () async throws -> Void) {
        ocupado = true
        error = nil
        Task {
            defer { ocupado = false }
            do {
                try await accion()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                cerrar()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Chips para llenar un nombre con un toque.
private struct Sugerencias: View {
    let opciones: [String]
    @Binding var texto: String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(opciones, id: \.self) { o in
                    Button { texto = o } label: {
                        Text(o)
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .foregroundStyle(texto == o ? .white : Color.michiTexto)
                            .background(texto == o ? Color.michiPrimario : Color.michiPrimario.opacity(0.12), in: .capsule)
                    }
                    .buttonStyle(EstiloPresion())
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// Elige un día y lo guarda como "AAAA-MM-DD". Trabaja en UTC para que el día no se corra por la zona horaria.
private struct CampoDia: View {
    let titulo: String
    @Binding var dia: String
    var desde: String?
    var hasta: String?

    var body: some View {
        let rango = (desde.map(Dia.fecha) ?? .distantPast)...(hasta.map(Dia.fecha) ?? .distantFuture)
        DatePicker(titulo, selection: Binding(get: { Dia.fecha(dia) }, set: { dia = Dia.clave($0, zona: Dia.zonaUTC) }),
                   in: rango, displayedComponents: .date)
            .environment(\.timeZone, Dia.zonaUTC)
    }
}

private extension Modelo {
    /// El día de hoy de la bebé, "AAAA-MM-DD".
    var hoyClave: String { hoy.isEmpty ? Dia.clave(.now, zona: bebe?.zona ?? Config.zona) : hoy }

    /// Hace el cambio de Salud y trae los datos nuevos.
    func cambiarSalud(_ aviso: String, _ accion: (any RepositorioMichi, String) async throws -> Void) async throws {
        guard let id = bebe?.id else { return }
        try await accion(salud.repo, id)
        self.aviso = Aviso(texto: aviso)
        await salud.cargar(id)
    }
}

private func limpio(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

// MARK: - Cita

struct EditorCita: View {
    @Environment(Modelo.self) private var modelo
    let cita: Cita?
    @State private var titulo: String
    @State private var en: Date
    @State private var lugar: String
    @State private var nota: String

    init(cita: Cita?) {
        self.cita = cita
        _titulo = State(initialValue: cita?.titulo ?? "")
        _en = State(initialValue: cita?.fechaHora ?? Self.manana())
        _lugar = State(initialValue: cita?.lugar ?? "")
        _nota = State(initialValue: cita?.nota ?? "")
    }

    /// Mañana a las 10:00, solo como punto de partida.
    private static func manana() -> Date {
        let cal = Dia.calendario(Config.zona)
        let d = cal.date(byAdding: .day, value: 1, to: .now) ?? .now
        return cal.date(bySettingHour: 10, minute: 0, second: 0, of: d) ?? d
    }

    /// nil si es nuevo: no hay nada que borrar.
    private var borrado: (() async throws -> Void)? {
        guard let id = cita?.id else { return nil }
        return {
            try await modelo.cambiarSalud("Cita borrada") { repo, bebe in
                try await repo.borrarDeSalud(.citas, bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: cita == nil ? "Control o cita" : "Editar cita", valido: !limpio(titulo).isEmpty, guardar: {
            try await modelo.cambiarSalud("Cita guardada") { repo, bebe in
                try await repo.guardarCita(bebeId: bebe, id: cita?.id, en: en, titulo: String(limpio(titulo).prefix(80)),
                                           lugar: limpio(lugar), nota: limpio(nota))
            }
        }, borrar: borrado) {
            Section {
                TextField("¿Qué es? (ej. Pediatra)", text: $titulo)
                Sugerencias(opciones: Cita.sugeridas, texto: $titulo)
            }
            Section {
                DatePicker("Día y hora", selection: $en)
                    .environment(\.timeZone, modelo.bebe?.zona ?? Config.zona)
                TextField("Lugar (opcional)", text: $lugar)
            }
            Section("Notas") {
                TextField("Preguntas para el pediatra, indicaciones…", text: $nota, axis: .vertical).lineLimit(3...8)
            }
        }
    }
}

// MARK: - Crecimiento

struct EditorMedicion: View {
    @Environment(Modelo.self) private var modelo
    let medicion: Medicion?
    @State private var dia: String
    @State private var peso: String
    @State private var talla: String
    @State private var cabeza: String
    @State private var nota: String

    init(medicion: Medicion?) {
        self.medicion = medicion
        _dia = State(initialValue: medicion?.fecha ?? Dia.clave(.now, zona: Config.zona))
        _peso = State(initialValue: medicion?.pesoG.map { Self.texto(Double($0) / 1000) } ?? "")
        _talla = State(initialValue: medicion?.tallaCm.map(Self.texto) ?? "")
        _cabeza = State(initialValue: medicion?.cabezaCm.map(Self.texto) ?? "")
        _nota = State(initialValue: medicion?.nota ?? "")
    }

    /// 5.8 → "5,8"
    private static func texto(_ v: Double) -> String {
        String(v).replacingOccurrences(of: ".0", with: "", options: [.anchored, .backwards]).replacingOccurrences(of: ".", with: ",")
    }

    private static func numero(_ s: String) -> Double? { Double(limpio(s).replacingOccurrences(of: ",", with: ".")) }

    /// Qué está mal, en los mismos rangos que acepta el servidor. nil = todo bien.
    private var problema: String? {
        func mal(_ s: String, _ rango: ClosedRange<Double>) -> Bool {
            !limpio(s).isEmpty && !(Self.numero(s).map(rango.contains) ?? false)
        }
        if mal(peso, 0.5...30) { return "Revisa el peso: va en kilos, por ejemplo 5,8." }
        if mal(talla, 30...130) { return "Revisa la talla: va en centímetros, por ejemplo 60." }
        if mal(cabeza, 20...60) { return "Revisa la cabeza: va en centímetros, por ejemplo 39,5." }
        return nil
    }

    private var valido: Bool { problema == nil && !(limpio(peso) + limpio(talla) + limpio(cabeza)).isEmpty }

    /// nil si es nuevo: no hay nada que borrar.
    private var borrado: (() async throws -> Void)? {
        guard let id = medicion?.id else { return nil }
        return {
            try await modelo.cambiarSalud("Control borrado") { repo, bebe in
                try await repo.borrarDeSalud(.mediciones, bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: medicion == nil ? "Anotar crecimiento" : "Editar crecimiento", valido: valido, guardar: {
            try await modelo.cambiarSalud("Control guardado") { repo, bebe in
                try await repo.guardarMedicion(bebeId: bebe, id: medicion?.id, fecha: dia,
                                               pesoG: Self.numero(peso).map { Int(($0 * 1000).rounded()) },
                                               tallaCm: Self.numero(talla), cabezaCm: Self.numero(cabeza), nota: limpio(nota))
            }
        }, borrar: borrado) {
            Section {
                CampoDia(titulo: "Fecha", dia: $dia, desde: modelo.bebe?.nacimiento, hasta: modelo.hoyClave)
            } footer: {
                if let n = modelo.bebe?.nacimiento { Text("Tenía \(Dia.edad(nacimiento: n, en: dia)).") }
            }
            Section {
                campo("Peso", "5,8", "kg", $peso)
                campo("Talla", "60", "cm", $talla)
                campo("Cabeza", "39,5", "cm", $cabeza)
            } footer: {
                if let problema { Text(problema).foregroundStyle(.red) } else { Text("Basta con uno de los tres.") }
            }
            Section("Nota") {
                TextField("Indicaciones del control…", text: $nota, axis: .vertical).lineLimit(2...6)
            }
        }
    }

    private func campo(_ titulo: String, _ ejemplo: String, _ unidad: String, _ texto: Binding<String>) -> some View {
        HStack {
            Text(titulo)
            TextField(ejemplo, text: texto)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .accessibilityLabel("\(titulo) en \(unidad)")
            Text(unidad).foregroundStyle(Color.michiTenue)
        }
    }
}

// MARK: - Vacuna complementaria

struct EditorVacunaExtra: View {
    @Environment(Modelo.self) private var modelo
    let vacuna: VacunaExtra?
    @State private var nombre: String
    @State private var dosis: String
    @State private var puesta: Bool
    @State private var dia: String
    @State private var nota: String

    init(vacuna: VacunaExtra?) {
        self.vacuna = vacuna
        _nombre = State(initialValue: vacuna?.nombre ?? "")
        _dosis = State(initialValue: vacuna?.dosis ?? "")
        _puesta = State(initialValue: vacuna?.puesta ?? true)
        _dia = State(initialValue: vacuna?.fecha ?? Dia.clave(.now, zona: Config.zona))
        _nota = State(initialValue: vacuna?.nota ?? "")
    }

    /// nil si es nuevo: no hay nada que borrar.
    private var borrado: (() async throws -> Void)? {
        guard let id = vacuna?.id else { return nil }
        return {
            try await modelo.cambiarSalud("Vacuna borrada") { repo, bebe in
                try await repo.borrarDeSalud(.vacunasExtra, bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: vacuna == nil ? "Vacuna complementaria" : "Editar vacuna", valido: !limpio(nombre).isEmpty, guardar: {
            try await modelo.cambiarSalud(puesta ? "Vacuna registrada" : "Vacuna programada") { repo, bebe in
                try await repo.guardarVacunaExtra(bebeId: bebe, id: vacuna?.id, nombre: String(limpio(nombre).prefix(60)),
                                                  dosis: limpio(dosis), fecha: dia, puesta: puesta, nota: limpio(nota))
            }
        }, borrar: borrado) {
            Section {
                TextField("Vacuna (ej. Rotavirus)", text: $nombre)
                Sugerencias(opciones: VacunaExtra.sugeridas, texto: $nombre)
                TextField("Dosis (ej. 1ª dosis)", text: $dosis)
            }
            Section {
                EstadoYDia(si: "Ya se la pusieron", hecho: $puesta, dia: $dia, hoy: modelo.hoyClave)
            }
            Section("Notas") {
                TextField("Lugar, lote, reacción…", text: $nota, axis: .vertical).lineLimit(2...6)
            }
        }
    }
}

// MARK: - Examen

struct EditorExamen: View {
    @Environment(Modelo.self) private var modelo
    let examen: Examen?
    @State private var nombre: String
    @State private var realizado: Bool
    @State private var dia: String
    @State private var resultado: String
    @State private var nota: String

    init(examen: Examen?) {
        self.examen = examen
        _nombre = State(initialValue: examen?.nombre ?? "")
        _realizado = State(initialValue: examen?.realizado ?? true)
        _dia = State(initialValue: examen?.fecha ?? Dia.clave(.now, zona: Config.zona))
        _resultado = State(initialValue: examen?.resultado ?? "")
        _nota = State(initialValue: examen?.nota ?? "")
    }

    /// nil si es nuevo: no hay nada que borrar.
    private var borrado: (() async throws -> Void)? {
        guard let id = examen?.id else { return nil }
        return {
            try await modelo.cambiarSalud("Examen borrado") { repo, bebe in
                try await repo.borrarDeSalud(.examenes, bebeId: bebe, id: id)
            }
        }
    }

    var body: some View {
        HojaEditor(titulo: examen == nil ? "Nuevo examen" : "Editar examen", valido: !limpio(nombre).isEmpty, guardar: {
            try await modelo.cambiarSalud(realizado ? "Examen registrado" : "Examen programado") { repo, bebe in
                try await repo.guardarExamen(bebeId: bebe, id: examen?.id, nombre: String(limpio(nombre).prefix(80)), fecha: dia,
                                             realizado: realizado, resultado: limpio(resultado), nota: limpio(nota))
            }
        }, borrar: borrado) {
            Section {
                TextField("Examen (ej. Ecografía de caderas)", text: $nombre)
                Sugerencias(opciones: Examen.sugeridos, texto: $nombre)
            }
            Section {
                EstadoYDia(si: "Ya se hizo", hecho: $realizado, dia: $dia, hoy: modelo.hoyClave)
            }
            if realizado {
                Section("Resultado") {
                    TextField("Normal, valores, lo que dijo el doctor…", text: $resultado, axis: .vertical).lineLimit(3...10)
                }
            }
            Section("Notas") {
                TextField(realizado ? "Lugar, quién lo pidió…" : "Ayuno, orden médica, lugar…", text: $nota, axis: .vertical).lineLimit(2...6)
            }
        }
    }
}

/// "Ya se hizo" (hasta hoy) o "Programar" (cualquier día), con su fecha.
private struct EstadoYDia: View {
    let si: String
    @Binding var hecho: Bool
    @Binding var dia: String
    let hoy: String

    var body: some View {
        Picker("Estado", selection: $hecho) {
            Text(si).tag(true)
            Text("Programar").tag(false)
        }
        .pickerStyle(.segmented)
        .onChange(of: hecho) { _, ya in if ya, dia > hoy { dia = hoy } }
        CampoDia(titulo: hecho ? "Fecha" : "Para el", dia: $dia, hasta: hecho ? hoy : nil)
    }
}

// MARK: - Etapa del calendario

/// Las vacunas de una edad: se marcan de a una o todas juntas, con la fecha en que se las pusieron.
struct HojaEtapa: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let meses: Int
    @State private var dia = ""
    @State private var ocupado = false
    @State private var error: String?
    @State private var desmarcar: Vacuna?

    var body: some View {
        NavigationStack {
            Form {
                if let etapa = modelo.salud.etapas.first(where: { $0.meses == meses }) {
                    Section {
                        ForEach(etapa.vacunas) { v in fila(v) }
                    } footer: {
                        Text("Sugeridas para el \(Dia.etiquetaLarga(etapa.fecha).lowercased()).")
                    }
                    if !etapa.completa {
                        Section {
                            CampoDia(titulo: "Se las pusieron el", dia: $dia, desde: modelo.bebe?.nacimiento, hasta: modelo.hoyClave)
                            Button("Marcar todas") { marcar(etapa.pendientes.map(\.codigo), dia, aviso: "\(etapa.titulo): listas") }
                                .fontWeight(.bold)
                                .foregroundStyle(Color.michiPrimario)
                                .disabled(ocupado)
                        } footer: {
                            Text("Elige la fecha antes de marcar.")
                        }
                    }
                    if let error {
                        Section { Text(error).font(.footnote).foregroundStyle(.red) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .navigationTitle(meses == 0 ? "Al nacer" : "\(meses) \(meses == 1 ? "mes" : "meses")")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
            .onAppear {
                // La fecha sugerida, o hoy si todavía no llega.
                let sugerida = modelo.salud.etapas.first { $0.meses == meses }?.fecha ?? ""
                dia = sugerida.isEmpty ? modelo.hoyClave : min(sugerida, modelo.hoyClave)
            }
            .confirmationDialog("¿Desmarcar \(desmarcar?.nombre ?? "")?",
                                isPresented: Binding(get: { desmarcar != nil }, set: { if !$0 { desmarcar = nil } }),
                                titleVisibility: .visible, presenting: desmarcar) { v in
                Button("Desmarcar", role: .destructive) { marcar([v.codigo], nil, aviso: "\(v.nombre): pendiente") }
            } message: { _ in
                Text("Quedará como pendiente y se borrará la fecha en que se la pusieron.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func fila(_ v: Vacuna) -> some View {
        Button {
            if v.puestaEn == nil { marcar([v.codigo], dia, aviso: "\(v.nombre): lista") } else { desmarcar = v }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: v.puestaEn == nil ? "circle" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(v.puestaEn == nil ? Color.michiTenue : Color.michiOk)
                VStack(alignment: .leading, spacing: 2) {
                    Text(v.nombre).font(.body.weight(.bold)).foregroundStyle(Color.michiTexto)
                    Text([v.detalle, v.puestaEn.map { "puesta el \(Dia.etiquetaCorta($0))" }].compactMap { $0 }.filter { !$0.isEmpty }
                        .joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Color.michiTenue)
                }
            }
            .multilineTextAlignment(.leading)
        }
        .disabled(ocupado)
        .accessibilityAddTraits(v.puestaEn == nil ? [] : .isSelected)
    }

    private func marcar(_ codigos: [String], _ fecha: String?, aviso: String) {
        ocupado = true
        error = nil
        Task {
            defer { ocupado = false }
            do {
                try await modelo.cambiarSalud(aviso) { try await $0.marcarVacunas(bebeId: $1, codigos: codigos, fecha: fecha) }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
