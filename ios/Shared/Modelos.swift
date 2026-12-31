import Foundation

/// Constantes compartidas entre la app y el widget.
enum Config {
    static let baseURL = URL(string: "https://lechitas.vercel.app")!
    static let appGroup = "group.cl.nycko.michi"
    static let zona = TimeZone(identifier: "America/Santiago")!
    static let userAgent = "MichiApp-iOS/0.1"
}

struct Miembro: Codable, Hashable {
    let id: String
    let nombre: String
}

struct Bebe: Codable, Hashable, Identifiable {
    let id: String
    let nombre: String
    var metaMl: Int
    let zonaHoraria: String
    let miembros: [Miembro]
    /// "AAAA-MM-DD" o nil. Lo usa el reporte por mes de vida.
    var nacimiento: String? = nil
    /// Minutos de pantalla al día; 0 o nil = sin límite.
    var limitePantalla: Int? = nil
    /// Horas sin tomar para avisar (se configura en la web); 0 o nil = apagado.
    var avisoTomasHoras: Double? = nil

    enum CodingKeys: String, CodingKey {
        case id, nombre, miembros, nacimiento
        case metaMl = "meta_ml"
        case limitePantalla = "limite_pantalla"
        case avisoTomasHoras = "aviso_tomas_horas"
        case zonaHoraria = "zona_horaria"
    }

    init(id: String, nombre: String, metaMl: Int, zonaHoraria: String, miembros: [Miembro], nacimiento: String? = nil) {
        self.id = id; self.nombre = nombre; self.metaMl = metaMl; self.zonaHoraria = zonaHoraria; self.miembros = miembros
        self.nacimiento = nacimiento
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        nombre = try c.decode(String.self, forKey: .nombre)
        metaMl = try c.decode(Int.self, forKey: .metaMl)
        zonaHoraria = (try? c.decode(String.self, forKey: .zonaHoraria)) ?? "America/Santiago"
        miembros = (try? c.decodeIfPresent([Miembro].self, forKey: .miembros)) ?? []
        nacimiento = (try? c.decodeIfPresent(String.self, forKey: .nacimiento)) ?? nil
        limitePantalla = (try? c.decodeIfPresent(Int.self, forKey: .limitePantalla)) ?? nil
        avisoTomasHoras = (try? c.decodeIfPresent(Double.self, forKey: .avisoTomasHoras)) ?? nil
    }

    var zona: TimeZone { TimeZone(identifier: zonaHoraria) ?? Config.zona }
    func nombreDe(_ usuarioId: String?) -> String? { miembros.first { $0.id == usuarioId }?.nombre }
}

struct Toma: Codable, Identifiable, Hashable {
    let id: String
    var tomadaEn: Date
    var ml: Int
    var aprox: Bool
    var registradoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, ml, aprox
        case tomadaEn = "tomada_en"
        case registradoPor = "registrado_por"
    }
}

/// Calendarios y formatos de fecha ya armados. Crearlos es caro y se usan en cada fila,
/// así que se hacen una vez por zona horaria. El candado es porque también los usa el widget y la red.
final class CacheFechas: @unchecked Sendable {
    static let compartida = CacheFechas()

    private let candado = NSLock()
    private var calendarios: [String: Calendar] = [:]
    private var formatos: [String: DateFormatter] = [:]

    func calendario(_ zona: TimeZone) -> Calendar {
        candado.lock()
        defer { candado.unlock() }
        if let c = calendarios[zona.identifier] { return c }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zona
        calendarios[zona.identifier] = c
        return c
    }

    func formato(_ patron: String, zona: TimeZone) -> DateFormatter {
        candado.lock()
        defer { candado.unlock() }
        let clave = "\(zona.identifier)|\(patron)"
        if let f = formatos[clave] { return f }
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_CL")
        f.timeZone = zona
        f.dateFormat = patron
        formatos[clave] = f
        return f
    }
}

/// Cálculos del día (en la zona horaria del bebé), espejo de src/domain/toma.ts.
enum Dia {
    static func calendario(_ zona: TimeZone) -> Calendar {
        CacheFechas.compartida.calendario(zona)
    }

    static func tomasDeHoy(_ tomas: [Toma], zona: TimeZone, ahora: Date = .now) -> [Toma] {
        let cal = calendario(zona)
        return tomas.filter { cal.isDate($0.tomadaEn, inSameDayAs: ahora) }.sorted { $0.tomadaEn > $1.tomadaEn }
    }

    static func total(_ tomas: [Toma]) -> Int { tomas.reduce(0) { $0 + $1.ml } }

    static func hora(_ d: Date, zona: TimeZone) -> String {
        CacheFechas.compartida.formato("HH:mm", zona: zona).string(from: d)
    }

    /// "2 h 15 min", "45 min".
    static func hace(_ d: Date, ahora: Date = .now) -> String {
        let min = max(0, Int(ahora.timeIntervalSince(d) / 60))
        if min < 60 { return "\(min) min" }
        let h = min / 60, m = min % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
}
