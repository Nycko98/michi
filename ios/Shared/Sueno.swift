import Foundation

struct Sueno: Codable, Identifiable, Hashable {
    let id: String
    var inicio: Date
    var fin: Date?
    let registradoPor: String?
    
    enum CodingKeys: String, CodingKey {
        case id, inicio, fin
        case registradoPor = "registrado_por"
    }
    
    var enCurso: Bool { fin == nil }
    
    func esNoche(zona: TimeZone) -> Bool {
        let h = Dia.calendario(zona).component(.hour, from: inicio)
        return h >= 19 || h < 6
    }
}

extension Dia {
    static func minutosSueno(_ suenos: [Sueno], zona: TimeZone, ahora: Date = .now) -> (total: Int, siesta: Int, noche: Int) {
        let cal = calendario(zona)
        let desde = cal.startOfDay(for: ahora)
        let hasta = cal.date(byAdding: .day, value: 1, to: desde)!
        var siesta = 0.0, noche = 0.0
        
        for s in suenos {
            let a = max(s.inicio, desde)
            let b = min(s.fin ?? ahora, hasta)
            guard b > a else { continue }
            let minutos = b.timeIntervalSince(a) / 60
            if s.esNoche(zona: zona) { noche += minutos } else { siesta += minutos }
        }
        return (Int((siesta + noche).rounded()), Int(siesta.rounded()), Int(noche.rounded()))
    }
    
    static func duracion(minutos: Int) -> String {
        let m = max(0, minutos), h = m / 60, r = m % 60
        if h == 0 { return "\(r) min" }
        return r == 0 ? "\(h) h" : "\(h) h \(r) min"
    }
}

/// Entre qué horas podría tener sueño otra vez, según cuánto suele aguantar despierta.
/// Parte del rango habitual a su edad y lo ajusta con sus propias siestas de los últimos 7 días.
/// Es una orientación, no una regla: cada guagua es distinta y cambia de un día a otro.
struct SiestaSugerida: Equatable {
    let desde: Date
    let hasta: Date
    /// true cuando se ajustó con sus registros; false = solo el rango de su edad.
    let conSusDatos: Bool
    /// true si cae en horario de noche (19:00 a 6:00): ya no sería una siesta.
    let deNoche: Bool

    /// Minutos despierta habituales por meses cumplidos.
    /// Fuente: Cleveland Clinic, "Wake Windows by Age" (health.clevelandclinic.org/wake-windows-by-age).
    /// La tabla no cubre de los 4 a los 5 meses: ahí se mantiene el rango de los 3 a 4.
    static func rango(meses: Int) -> ClosedRange<Double>? {
        switch meses {
        case 0: 30...60
        case 1...2: 60...120
        case 3...4: 75...150
        case 5...6: 120...240
        case 7...9: 150...270
        case 10...12: 180...360
        default: nil
        }
    }

    static func calcular(suenos: [Sueno], nacimiento: String?, zona: TimeZone, ahora: Date) -> SiestaSugerida? {
        guard let nacimiento,
              let habitual = rango(meses: Dia.meses(nacimiento: nacimiento, en: Dia.clave(ahora, zona: zona))),
              let desperto = suenos.compactMap(\.fin).max(), desperto <= ahora else { return nil }
        // Si lleva muchísimo más de lo habitual, lo más probable es que falte anotar un sueño.
        let limite = habitual.upperBound * 1.5
        guard ahora.timeIntervalSince(desperto) / 60 < limite else { return nil }

        // Cuánto estuvo despierta antes de cada siesta de la última semana.
        let orden = suenos.sorted { $0.inicio < $1.inicio }
        let semana = ahora.addingTimeInterval(-7 * 86_400)
        let ratos = zip(orden, orden.dropFirst()).compactMap { previo, siesta -> Double? in
            guard let fin = previo.fin, siesta.inicio > semana, !siesta.esNoche(zona: zona) else { return nil }
            let minutos = siesta.inicio.timeIntervalSince(fin) / 60
            return minutos >= 20 && minutos < limite ? minutos : nil
        }.sorted()

        let conSusDatos = ratos.count >= 5
        let medio = (habitual.lowerBound + habitual.upperBound) / 2
        // La mediana aguanta mejor un día raro que el promedio.
        let suele = conSusDatos ? min(habitual.upperBound, max(habitual.lowerBound, ratos[ratos.count / 2])) : medio
        let a = desperto.addingTimeInterval(max(habitual.lowerBound, suele - 15) * 60)
        let b = desperto.addingTimeInterval(min(habitual.upperBound, suele + 15) * 60)
        let hora = Dia.calendario(zona).component(.hour, from: a)
        return SiestaSugerida(desde: a, hasta: b, conSusDatos: conSusDatos, deNoche: hora >= 19 || hora < 6)
    }

    /// "14:10 a 14:40"
    func horas(zona: TimeZone) -> String { "\(Dia.hora(desde, zona: zona)) a \(Dia.hora(hasta, zona: zona))" }
}
