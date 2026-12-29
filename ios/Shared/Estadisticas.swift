import Foundation

/// Días, comparación y reportes de las tomas. Espejo de lechitas/src/domain/toma.ts
/// (diaDe, agruparPorDia, compararDia, semanaDe, mesDeVida, reporte).
/// Un día se guarda como texto "AAAA-MM-DD" en la zona horaria del bebé, igual que en la web.
extension Dia {
    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    /// "2026-12-23": el día de ese instante en la zona del bebé.
    static func clave(_ d: Date, zona: TimeZone) -> String {
        let c = calendario(zona).dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Mediodía UTC de ese día: sirve para sumar días y para las etiquetas sin líos de horario.
    static func fecha(_ clave: String) -> Date {
        let p = clave.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return .now }
        return utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? .now
    }

    static func sumar(_ clave: String, dias n: Int) -> String {
        let d = utc.date(byAdding: .day, value: n, to: fecha(clave)) ?? fecha(clave)
        return Self.clave(d, zona: utc.timeZone)
    }

    /// 0 = lunes … 6 = domingo.
    static func diaSemana(_ clave: String) -> Int { (utc.component(.weekday, from: fecha(clave)) + 5) % 7 }

    /// Las tomas agrupadas por día, cada día ordenado de la más temprana a la más tarde.
    static func porDia(_ tomas: [Toma], zona: TimeZone) -> [String: [Toma]] {
        Dictionary(grouping: tomas) { clave($0.tomadaEn, zona: zona) }
            .mapValues { $0.sorted { $0.tomadaEn < $1.tomadaEn } }
    }

    private static func formato(_ f: String) -> DateFormatter {
        CacheFechas.compartida.formato(f, zona: utc.timeZone)
    }

    /// "23 dic"
    static func etiquetaCorta(_ clave: String) -> String {
        formato("d MMM").string(from: fecha(clave)).replacingOccurrences(of: ".", with: "")
    }

    /// "Hoy", "Ayer" o "Lun 21 dic".
    static func etiquetaDia(_ clave: String, hoy: String) -> String {
        if clave == hoy { return "Hoy" }
        if clave == sumar(hoy, dias: -1) { return "Ayer" }
        let t = formato("EEE d MMM").string(from: fecha(clave)).replacingOccurrences(of: ".", with: "")
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    static func minutoDelDia(_ d: Date, zona: TimeZone) -> Int {
        let c = calendario(zona).dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

}

/// "A esta hora": un día contra el anterior y contra el promedio de los 7 días previos con registro.
struct Comparacion {
    let corte: Int             // minuto del día usado para comparar
    let hoy: Int
    let ayer: Int?
    let promedio: Int?
    let diasPromedio: Int
    let curvaHoy: [Int]        // ml acumulados cada 30 min: 49 puntos (0:00 … 24:00)
    let curvaAyer: [Int]?
    let curvaPromedio: [Int]?

    static func del(_ dia: String, porDia: [String: [Toma]], zona: TimeZone, corte: Int) -> Comparacion {
        let pasos = (0...48).map { $0 * 30 }
        // El minuto de cada toma se calcula una sola vez por día, no en cada punto de la curva.
        func minutos(_ d: String) -> [(minuto: Int, ml: Int)] {
            (porDia[d] ?? []).map { (Dia.minutoDelDia($0.tomadaEn, zona: zona), $0.ml) }
        }
        /// ml tomados en el día hasta cierto minuto (0–1440).
        func hasta(_ t: [(minuto: Int, ml: Int)], _ minuto: Int) -> Int {
            t.reduce(0) { $0 + ($1.minuto <= minuto ? $1.ml : 0) }
        }
        func curva(_ t: [(minuto: Int, ml: Int)]) -> [Int] { pasos.map { hasta(t, $0) } }

        let delDia = minutos(dia)
        let ayerClave = Dia.sumar(dia, dias: -1)
        let deAyer = minutos(ayerClave)
        let tieneAyer = !deAyer.isEmpty
        let previos = (1...7).map { minutos(Dia.sumar(dia, dias: -$0)) }.filter { !$0.isEmpty }
        let curvasPrevias = previos.map(curva)
        let promedioCurva: [Int]? = curvasPrevias.isEmpty ? nil : pasos.indices.map { i in
            Int((Double(curvasPrevias.reduce(0) { $0 + $1[i] }) / Double(curvasPrevias.count)).rounded())
        }
        let promedio: Int? = previos.isEmpty ? nil : Int((Double(previos.reduce(0) {
            $0 + hasta($1, corte)
        }) / Double(previos.count)).rounded())
        return Comparacion(
            corte: corte,
            hoy: hasta(delDia, corte),
            ayer: tieneAyer ? hasta(deAyer, corte) : nil,
            promedio: promedio,
            diasPromedio: previos.count,
            curvaHoy: curva(delDia),
            curvaAyer: tieneAyer ? curva(deAyer) : nil,
            curvaPromedio: promedioCurva
        )
    }
}

/// Entre qué horas podría querer la próxima leche, según cuánto suele esperar después de una toma a esa misma hora.
/// Es una orientación: si pide antes, manda ella.
///
/// Probado con sus tomas de diciembre: acierta cerca del 60 % de las veces (con 10 min de margen) con rangos de 1 hora.
/// Cortar el rango en las horas del aviso lo bajaba a 30 %, porque de noche espera 5 o 6 horas: por eso el aviso
/// solo se usa cuando todavía no hay tomas suficientes con qué comparar.
struct ProximaLeche: Equatable {
    let desde: Date
    let hasta: Date

    static func calcular(tomas: [Toma], avisoHoras: Double?, zona: TimeZone, ahora: Date) -> ProximaLeche? {
        let corte = ahora.addingTimeInterval(-15 * 86_400)
        let orden = tomas.filter { $0.tomadaEn > corte && $0.tomadaEn <= ahora }.map(\.tomadaEn).sorted()
        guard let ultima = orden.last else { return nil }

        // Si volvió a tomar antes de 75 min, es la misma comida en dos partes.
        var comidas: [(inicio: Date, fin: Date)] = []
        for t in orden {
            if let previa = comidas.last, t.timeIntervalSince(previa.fin) < 75 * 60 {
                comidas[comidas.count - 1].fin = t
            } else {
                comidas.append((t, t))
            }
        }

        // Cuánto esperó cada vez que terminó de tomar a una hora parecida (hora y media antes o después).
        let minuto = Dia.minutoDelDia(ultima, zona: zona)
        let esperas = zip(comidas, comidas.dropFirst()).compactMap { comida, siguiente -> Double? in
            let d = abs(Dia.minutoDelDia(comida.fin, zona: zona) - minuto)
            let espera = siguiente.inicio.timeIntervalSince(comida.fin) / 60
            // Más de 8 horas: lo más probable es que falte anotar una toma.
            return min(d, 1440 - d) <= 90 && espera <= 480 ? espera : nil
        }.sorted()

        var a: Double, b: Double
        if esperas.count >= 4 {
            // La mitad del medio: deja fuera las esperas más raras, las muy cortas y las muy largas.
            (a, b) = (cuantil(esperas, 0.25), cuantil(esperas, 0.75))
            if b - a < 30 {
                let medio = (a + b) / 2
                (a, b) = (medio - 15, medio + 15)
            } else if b - a > 90 {
                a = max(a, cuantil(esperas, 0.5) - 45)
                b = a + 90
            }
        } else if let h = avisoHoras, h > 0 {
            (a, b) = (max(30, h * 60 - 45), h * 60)
        } else {
            return nil
        }

        let p = ProximaLeche(desde: redondear(ultima.addingTimeInterval(a * 60)), hasta: redondear(ultima.addingTimeInterval(b * 60)))
        // Muy pasada la hora, lo más probable es que falte anotar una toma.
        return ahora.timeIntervalSince(p.hasta) < 3 * 3600 ? p : nil
    }

    func texto(zona: TimeZone, ahora: Date) -> String {
        let a = Dia.hora(desde, zona: zona), b = Dia.hora(hasta, zona: zona)
        if ahora < desde { return "Próxima: \(a) a \(b)" }
        if ahora <= hasta { return "Le toca ahora, hasta las \(b)" }
        return "Ya le tocaría (\(a) a \(b))"
    }

    /// `v` viene ordenado y con al menos un valor.
    private static func cuantil(_ v: [Double], _ p: Double) -> Double {
        let i = p * Double(v.count - 1), n = Int(i)
        return v[n] + (v[min(n + 1, v.count - 1)] - v[n]) * (i - Double(n))
    }

    /// A los 5 minutos más cercanos: más exacto daría una falsa precisión.
    private static func redondear(_ d: Date) -> Date {
        Date(timeIntervalSince1970: (d.timeIntervalSince1970 / 300).rounded() * 300)
    }
}

/// Un periodo de días para los reportes: una semana (lunes a domingo) o un mes de vida.
struct Periodo {
    let dias: [String]
    let titulo: String

    static func semana(hoy: String, offset: Int) -> Periodo {
        let lunes = Dia.sumar(hoy, dias: -Dia.diaSemana(hoy) + 7 * offset)
        let dias = (0..<7).map { Dia.sumar(lunes, dias: $0) }
        return Periodo(dias: dias, titulo: "Semana del \(Dia.etiquetaCorta(dias[0])) al \(Dia.etiquetaCorta(dias[6]))")
    }

    /// Del día de nacimiento de un mes al día anterior del mes siguiente.
    static func mesDeVida(hoy: String, nacimiento: String, offset: Int) -> Periodo {
        let n0 = nacimiento.split(separator: "-").compactMap { Int($0) }
        let h = hoy.split(separator: "-").compactMap { Int($0) }
        guard n0.count == 3, h.count == 3 else { return semana(hoy: hoy, offset: offset) }
        var n = (h[0] - n0[0]) * 12 + (h[1] - n0[1]) - (h[2] < n0[2] ? 1 : 0) + offset
        if n < 0 { n = 0 }
        let inicio = fechaMes(n0[0], mesIdx: n0[1] - 1 + n, dia: n0[2])
        let fin = Dia.sumar(fechaMes(n0[0], mesIdx: n0[1] + n, dia: n0[2]), dias: -1)
        var dias: [String] = []
        var d = inicio
        while d <= fin { dias.append(d); d = Dia.sumar(d, dias: 1) }
        return Periodo(dias: dias, titulo: "Mes \(n + 1) de vida (\(Dia.etiquetaCorta(inicio)) – \(Dia.etiquetaCorta(fin)))")
    }

    /// El día `dia` del mes (año, mes desde 0; puede pasarse de 11), o el último si ese mes es más corto.
    private static func fechaMes(_ y: Int, mesIdx: Int, dia: Int) -> String {
        let total = y * 12 + mesIdx
        let anio = total / 12, mes = total % 12 + 1
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let primero = cal.date(from: DateComponents(year: anio, month: mes, day: 1, hour: 12)) ?? .now
        let ultimo = cal.range(of: .day, in: .month, for: primero)?.count ?? 28
        return String(format: "%04d-%02d-%02d", anio, mes, min(dia, ultimo))
    }
}

/// Resumen de un periodo. No cuenta `hasta` ni los días posteriores (el día en curso está incompleto).
struct Reporte {
    let diasConRegistro: Int
    let promedio: Int
    let diasConMeta: Int
    let total: Int
    let tomas: Int
    let mlPorToma: Int
    let max: (dia: String, ml: Int)?
    let min: (dia: String, ml: Int)?

    static func de(_ periodo: Periodo, porDia: [String: [Toma]], meta: Int, hasta: String?) -> Reporte {
        let con = periodo.dias.filter { d in (hasta.map { d < $0 } ?? true) && !(porDia[d] ?? []).isEmpty }
        let tots = con.map { (dia: $0, ml: Dia.total(porDia[$0] ?? [])) }
        let total = tots.reduce(0) { $0 + $1.ml }
        let tomas = con.reduce(0) { $0 + (porDia[$1]?.count ?? 0) }
        return Reporte(
            diasConRegistro: con.count,
            promedio: con.isEmpty ? 0 : Int((Double(total) / Double(con.count)).rounded()),
            diasConMeta: tots.filter { $0.ml >= meta }.count,
            total: total,
            tomas: tomas,
            mlPorToma: tomas == 0 ? 0 : Int((Double(total) / Double(tomas)).rounded()),
            max: tots.max { $0.ml < $1.ml },
            min: tots.min { $0.ml < $1.ml }
        )
    }
}
