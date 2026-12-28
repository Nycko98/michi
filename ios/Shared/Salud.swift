import Foundation

// Salud: crecimiento, vacunas, exámenes y citas. Espejo de lechitas/src/domain/toma.ts y sus rutas /api/datos.
// Los días van como texto "AAAA-MM-DD", igual que en el servidor.

struct Medicion: Decodable, Identifiable, Hashable {
    let id: String
    let fecha: String
    let pesoG: Int?
    let tallaCm: Double?
    let cabezaCm: Double?
    let nota: String?

    enum CodingKeys: String, CodingKey {
        case id, fecha, nota
        case pesoG = "peso_g"
        case tallaCm = "talla_cm"
        case cabezaCm = "cabeza_cm"
    }

    init(id: String, fecha: String, pesoG: Int?, tallaCm: Double?, cabezaCm: Double?, nota: String?) {
        self.id = id; self.fecha = fecha; self.pesoG = pesoG
        self.tallaCm = tallaCm; self.cabezaCm = cabezaCm; self.nota = nota
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // El servidor puede mandar los decimales como número o como texto.
        func numero(_ k: CodingKeys) -> Double? {
            if let n = try? c.decodeIfPresent(Double.self, forKey: k) { return n }
            if let t = try? c.decodeIfPresent(String.self, forKey: k) { return Double(t) }
            return nil
        }
        id = try c.decode(String.self, forKey: .id)
        fecha = try c.decode(String.self, forKey: .fecha)
        pesoG = numero(.pesoG).map { Int($0.rounded()) }
        tallaCm = numero(.tallaCm)
        cabezaCm = numero(.cabezaCm)
        nota = try c.decodeIfPresent(String.self, forKey: .nota)
    }
}

/// Una vacuna del calendario oficial (PNI). `puestaEn` nil = pendiente.
struct Vacuna: Decodable, Identifiable, Hashable {
    var id: String { codigo }
    let codigo: String
    let meses: Int
    let nombre: String
    let detalle: String?
    let fechaSugerida: String
    let puestaEn: String?

    enum CodingKeys: String, CodingKey {
        case codigo, meses, nombre, detalle
        case fechaSugerida = "fecha_sugerida"
        case puestaEn = "puesta_en"
    }
}

/// Vacuna fuera del calendario. `puesta` false = programada para `fecha`.
struct VacunaExtra: Decodable, Identifiable, Hashable {
    let id: String
    let nombre: String
    let dosis: String?
    let fecha: String
    let puesta: Bool
    let nota: String?

    static let sugeridas = ["Meningococo B", "Rotavirus", "Influenza", "Varicela", "Hepatitis A", "COVID-19", "Nirsevimab (VRS)"]
}

/// Examen médico. `realizado` false = programado para `fecha`.
struct Examen: Decodable, Identifiable, Hashable {
    let id: String
    let nombre: String
    let fecha: String
    let realizado: Bool
    let resultado: String?
    let nota: String?

    static let sugeridos = ["Ecografía de caderas", "Radiografía de pelvis", "Hemograma", "Examen de orina",
                            "Screening auditivo", "Ecografía cerebral", "Ferritina"]
}

struct Cita: Decodable, Identifiable, Hashable {
    let id: String
    let fechaHora: Date
    let titulo: String
    let lugar: String?
    let nota: String?

    enum CodingKeys: String, CodingKey {
        case id, titulo, lugar, nota
        case fechaHora = "fecha_hora"
    }

    static let sugeridas = ["Control niño sano", "Pediatra", "Vacunatorio", "Enfermera", "Nutricionista"]
}

/// Las vacunas del calendario que tocan a la misma edad.
struct EtapaVacunas: Identifiable, Hashable {
    var id: Int { meses }
    let meses: Int
    let vacunas: [Vacuna]

    var fecha: String { vacunas.first?.fechaSugerida ?? "" }
    var pendientes: [Vacuna] { vacunas.filter { $0.puestaEn == nil } }
    var completa: Bool { pendientes.isEmpty }
    var nombre: String { meses == 0 ? "Al nacer" : "\(meses) \(meses == 1 ? "mes" : "meses")" }
    var titulo: String { meses == 0 ? "Vacunas al nacer" : "Vacunas de los \(nombre)" }

    static func agrupar(_ vacunas: [Vacuna]) -> [EtapaVacunas] {
        Dictionary(grouping: vacunas, by: \.meses)
            .map { EtapaVacunas(meses: $0.key, vacunas: $0.value) }
            .sorted { $0.meses < $1.meses }
    }
}

extension Dia {
    static let zonaUTC = TimeZone(identifier: "UTC")!

    /// "Viernes 8 de enero"
    static func etiquetaLarga(_ clave: String) -> String {
        let t = CacheFechas.compartida.formato("EEEE d 'de' MMMM", zona: zonaUTC).string(from: fecha(clave))
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    /// Días de `a` hasta `b`; negativo si `b` ya pasó.
    static func diasEntre(_ a: String, _ b: String) -> Int {
        Int((fecha(b).timeIntervalSince(fecha(a)) / 86_400).rounded())
    }

    /// "hoy", "mañana", "en 6 días", "ayer", "hace 3 días"
    static func enDias(_ n: Int) -> String {
        switch n {
        case 0: "hoy"
        case 1: "mañana"
        case -1: "ayer"
        case 2...: "en \(n) días"
        default: "hace \(-n) días"
        }
    }

    /// "3 meses y 14 días" entre el nacimiento y una fecha.
    static func edad(nacimiento: String, en clave: String) -> String {
        let n = nacimiento.split(separator: "-").compactMap { Int($0) }
        let f = clave.split(separator: "-").compactMap { Int($0) }
        guard n.count == 3, f.count == 3 else { return "" }
        var meses = (f[0] - n[0]) * 12 + (f[1] - n[1])
        var dias = f[2] - n[2]
        if dias < 0 {
            meses -= 1
            // Los días que tuvo el mes anterior.
            let primero = String(format: "%04d-%02d-01", f[0], f[1])
            dias += Int(sumar(primero, dias: -1).suffix(2)) ?? 30
        }
        if meses < 0 { return "antes de nacer" }
        let partes = [meses == 0 ? nil : "\(meses) \(meses == 1 ? "mes" : "meses")",
                      dias == 0 ? nil : "\(dias) \(dias == 1 ? "día" : "días")"].compactMap { $0 }
        return partes.isEmpty ? "el día que nació" : partes.joined(separator: " y ")
    }
}

// MARK: - Repositorio

/// Lo que se borra por id en Salud. El texto es el nombre de la ruta.
enum TipoSalud: String {
    case citas, mediciones, examenes
    case vacunasExtra = "vacunas-extra"
}

protocol RepositorioSalud {
    func mediciones(bebeId: String) async throws -> [Medicion]
    func vacunas(bebeId: String) async throws -> [Vacuna]
    func vacunasExtra(bebeId: String) async throws -> [VacunaExtra]
    func examenes(bebeId: String) async throws -> [Examen]
    func citas(bebeId: String) async throws -> [Cita]

    func guardarMedicion(bebeId: String, id: String?, fecha: String, pesoG: Int?, tallaCm: Double?, cabezaCm: Double?, nota: String) async throws
    /// `fecha` nil = desmarcar.
    func marcarVacunas(bebeId: String, codigos: [String], fecha: String?) async throws
    func guardarVacunaExtra(bebeId: String, id: String?, nombre: String, dosis: String, fecha: String, puesta: Bool, nota: String) async throws
    func guardarExamen(bebeId: String, id: String?, nombre: String, fecha: String, realizado: Bool, resultado: String, nota: String) async throws
    func guardarCita(bebeId: String, id: String?, en: Date, titulo: String, lugar: String, nota: String) async throws
    func borrarDeSalud(_ tipo: TipoSalud, bebeId: String, id: String) async throws
}

extension API: RepositorioSalud {
    func mediciones(bebeId: String) async throws -> [Medicion] {
        try decoder.decode([Medicion].self, from: try await pedir("/api/datos/mediciones?bebe=\(bebeId)"))
    }

    func vacunas(bebeId: String) async throws -> [Vacuna] {
        try decoder.decode([Vacuna].self, from: try await pedir("/api/datos/vacunas?bebe=\(bebeId)"))
    }

    func vacunasExtra(bebeId: String) async throws -> [VacunaExtra] {
        try decoder.decode([VacunaExtra].self, from: try await pedir("/api/datos/vacunas-extra?bebe=\(bebeId)"))
    }

    func examenes(bebeId: String) async throws -> [Examen] {
        try decoder.decode([Examen].self, from: try await pedir("/api/datos/examenes?bebe=\(bebeId)"))
    }

    func citas(bebeId: String) async throws -> [Cita] {
        try decoder.decode([Cita].self, from: try await pedir("/api/datos/citas?bebe=\(bebeId)"))
    }

    func guardarMedicion(bebeId: String, id: String?, fecha: String, pesoG: Int?, tallaCm: Double?, cabezaCm: Double?, nota: String) async throws {
        _ = try await pedir("/api/datos/mediciones", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "fecha": fecha, "pesoG": pesoG, "tallaCm": tallaCm, "cabezaCm": cabezaCm, "nota": nota,
        ])
    }

    func marcarVacunas(bebeId: String, codigos: [String], fecha: String?) async throws {
        // null explícito: el servidor lo exige para desmarcar.
        _ = try await pedir("/api/datos/vacunas", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "codigos": codigos, "fecha": fecha.map { $0 as Any } ?? NSNull(),
        ])
    }

    func guardarVacunaExtra(bebeId: String, id: String?, nombre: String, dosis: String, fecha: String, puesta: Bool, nota: String) async throws {
        _ = try await pedir("/api/datos/vacunas-extra", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "nombre": nombre, "dosis": dosis, "fecha": fecha, "puesta": puesta, "nota": nota,
        ])
    }

    func guardarExamen(bebeId: String, id: String?, nombre: String, fecha: String, realizado: Bool, resultado: String, nota: String) async throws {
        _ = try await pedir("/api/datos/examenes", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "nombre": nombre, "fecha": fecha, "realizado": realizado, "resultado": resultado, "nota": nota,
        ])
    }

    func guardarCita(bebeId: String, id: String?, en: Date, titulo: String, lugar: String, nota: String) async throws {
        _ = try await pedir("/api/datos/citas", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "fechaHora": iso.string(from: en), "titulo": titulo, "lugar": lugar, "nota": nota,
        ])
    }

    func borrarDeSalud(_ tipo: TipoSalud, bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/\(tipo.rawValue)?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }
}
