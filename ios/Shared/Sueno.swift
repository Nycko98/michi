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
