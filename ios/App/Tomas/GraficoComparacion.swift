import Charts
import SwiftUI

/// "A esta hora": leche acumulada del día contra ayer y el promedio de los 7 días anteriores (comparacion.tsx).
struct GraficoComparacion: View {
    let c: Comparacion
    let esHoy: Bool
    let meta: Int

    private struct Punto: Identifiable {
        let serie: String
        let hora: Double
        let ml: Int
        var id: String { "\(serie)-\(hora)" }
    }

    private var puntos: [Punto] {
        // La curva de hoy llega solo hasta ahora; ayer y el promedio, el día completo.
        let limite = esHoy ? c.corte / 30 : 48
        var p = c.curvaHoy.prefix(limite + 1).enumerated().map { Punto(serie: "Hoy", hora: Double($0.offset) / 2, ml: $0.element) }
        if let a = c.curvaAyer { p += a.enumerated().map { Punto(serie: "Ayer", hora: Double($0.offset) / 2, ml: $0.element) } }
        if let pr = c.curvaPromedio { p += pr.enumerated().map { Punto(serie: "Promedio", hora: Double($0.offset) / 2, ml: $0.element) } }
        return p
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            resumen
            if c.ayer == nil && c.promedio == nil {
                Text("Todavía no hay días anteriores para comparar.")
                    .font(.subheadline)
                    .foregroundStyle(Color.michiTenue)
            } else {
                grafico
            }
        }
        .padding(.vertical, 6)
    }

    private var resumen: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(esHoy ? "A esta hora (\(hhmm(c.corte)))" : "Total del día")
                .font(.headline)
                .foregroundStyle(Color.michiTexto)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(c.hoy)").font(.system(.title2, design: .rounded).weight(.black)).monospacedDigit()
                Text("ml \(esHoy ? "hoy" : "ese día")").font(.subheadline.weight(.semibold)).foregroundStyle(Color.michiTenue)
            }
            if let ayer = c.ayer {
                linea(esHoy ? "vs ayer" : "vs día anterior", valor: ayer)
            }
            if let prom = c.promedio {
                linea("vs promedio de \(c.diasPromedio) \(c.diasPromedio == 1 ? "día" : "días")", valor: prom)
            }
        }
    }

    private func linea(_ texto: String, valor: Int) -> some View {
        let d = c.hoy - valor
        return HStack(spacing: 4) {
            Text("\(texto) \(valor) ml").foregroundStyle(Color.michiTexto)
            Text(d == 0 ? "igual" : (d > 0 ? "+\(d) ml" : "\(d) ml"))
                .fontWeight(.heavy)
                .foregroundStyle(d == 0 ? Color.michiTenue : (d > 0 ? Pastel.menta.tinta : Color.michiPrimario))
        }
        .font(.subheadline)
        .monospacedDigit()
    }

    private var grafico: some View {
        Chart {
            ForEach(puntos) { p in
                LineMark(x: .value("Hora", p.hora), y: .value("ml", p.ml))
                    .foregroundStyle(by: .value("Serie", p.serie))
                    .lineStyle(StrokeStyle(lineWidth: p.serie == "Hoy" ? 3 : 2,
                                           lineCap: .round, dash: p.serie == "Ayer" ? [4, 3] : []))
            }
            RuleMark(y: .value("Meta", meta))
                .foregroundStyle(Pastel.menta.fuerte)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("Meta \(meta) ml").font(.caption2.weight(.semibold)).foregroundStyle(Pastel.menta.tinta)
                }
            if esHoy {
                RuleMark(x: .value("Ahora", Double(c.corte) / 60))
                    .foregroundStyle(Color.michiTenue.opacity(0.35))
            }
        }
        .chartForegroundStyleScale(["Hoy": Color.michiPrimario, "Ayer": Color.michiTenue, "Promedio": Color.gray.opacity(0.7)])
        .chartXScale(domain: 0...24)
        .chartXAxis {
            AxisMarks(values: [0.0, 6, 12, 18, 24]) { v in
                AxisGridLine()
                AxisValueLabel { Text("\(Int(v.as(Double.self) ?? 0)) h") }
            }
        }
        .chartLegend(position: .bottom, alignment: .leading)
        .frame(height: 220)
        .accessibilityLabel("Leche acumulada durante el día, comparada con ayer y el promedio")
    }

    private func hhmm(_ min: Int) -> String { String(format: "%d:%02d", min / 60, min % 60) }
}
