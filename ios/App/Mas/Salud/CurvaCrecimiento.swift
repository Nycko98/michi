import Charts
import SwiftUI

/// Peso, talla o cabeza a lo largo de los meses, con el último valor y cuánto cambió.
struct CurvaCrecimiento: View {
    let mediciones: [Medicion]      // de la más antigua a la más nueva
    let nacimiento: String?
    @State private var medida: Medida = .peso

    enum Medida: String, CaseIterable, Identifiable {
        case peso = "Peso", talla = "Talla", cabeza = "Cabeza"
        var id: String { rawValue }

        func valor(_ m: Medicion) -> Double? {
            switch self {
            case .peso: m.pesoG.map(Double.init)
            case .talla: m.tallaCm
            case .cabeza: m.cabezaCm
            }
        }

        func texto(_ v: Double) -> String { self == .peso ? Medicion.kilos(v) : Medicion.cm(v) }

        func diferencia(_ d: Double) -> String {
            let signo = d > 0 ? "+" : ""
            return self == .peso ? "\(signo)\(Int(d)) g" : "\(signo)\(Medicion.cm(d))"
        }
    }

    private struct Punto: Identifiable {
        let id: String
        let fecha: String
        let mes: Double     // meses desde el nacimiento
        let valor: Double
    }

    private var puntos: [Punto] {
        let inicio = nacimiento ?? mediciones.first?.fecha ?? ""
        return mediciones.compactMap { m in
            medida.valor(m).map { Punto(id: m.id, fecha: m.fecha, mes: Double(Dia.diasEntre(inicio, m.fecha)) / 30.44, valor: $0) }
        }
    }

    var body: some View {
        let lista = puntos

        VStack(alignment: .leading, spacing: 12) {
            Picker("Medida", selection: $medida) {
                ForEach(Medida.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if let ultimo = lista.last {
                HStack(alignment: .firstTextBaseline) {
                    Text(medida.texto(ultimo.valor))
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(Color.michiTexto)
                        .contentTransition(.numericText())
                    Spacer()
                    if lista.count > 1 {
                        let previo = lista[lista.count - 2]
                        Text("\(medida.diferencia(ultimo.valor - previo.valor)) desde el \(Dia.etiquetaCorta(previo.fecha))")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(ultimo.valor >= previo.valor ? Color.michiOk : Color.red)
                            .multilineTextAlignment(.trailing)
                    }
                }
                grafico(lista)
            } else {
                Text("Sin datos de esta medida.").foregroundStyle(Color.michiTenue)
            }
        }
        .padding(.vertical, 6)
        .animation(.spring(duration: 0.35, bounce: 0), value: medida)
        .sensoryFeedback(.selection, trigger: medida)
    }

    private func grafico(_ puntos: [Punto]) -> some View {
        let valores = puntos.map(\.valor)
        let menor = valores.min() ?? 0, mayor = valores.max() ?? 1
        let aire = (mayor > menor ? mayor - menor : max(mayor * 0.1, 1)) * 0.25
        let base = menor - aire
        let ultimoMes = max(1, (puntos.last?.mes ?? 1).rounded(.up))
        let paso = max(1, (ultimoMes / 4).rounded(.up))

        return Chart(puntos) { p in
            AreaMark(x: .value("Edad", p.mes), yStart: .value("Base", base), yEnd: .value("Valor", p.valor))
                .foregroundStyle(Color.michiPrimario.opacity(0.14))
            LineMark(x: .value("Edad", p.mes), y: .value("Valor", p.valor))
                .foregroundStyle(Color.michiPrimario)
                .lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            PointMark(x: .value("Edad", p.mes), y: .value("Valor", p.valor))
                .foregroundStyle(Color.michiPrimario)
                .symbolSize(60)
        }
        .chartYScale(domain: base...(mayor + aire))
        .chartXScale(domain: 0...max(ultimoMes, puntos.last?.mes ?? 0))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: Array(stride(from: 0, through: ultimoMes, by: paso))) { v in
                AxisGridLine()
                AxisValueLabel { Text(etiqueta(Int(v.as(Double.self) ?? 0))) }
            }
        }
        .frame(height: 140)
        .accessibilityLabel("Curva de \(medida.rawValue.lowercased())")
    }

    private func etiqueta(_ mes: Int) -> String {
        guard nacimiento != nil else { return "" }
        return mes == 0 ? "Nació" : "\(mes) \(mes == 1 ? "mes" : "m")"
    }
}

struct FilaMedicion: View {
    let medicion: Medicion
    let anterior: Medicion?
    let nacimiento: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(Dia.etiquetaCorta(medicion.fecha))
                .font(.subheadline.weight(.bold))
                .frame(width: 58, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(medicion.resumen).font(.subheadline.weight(.bold))
                if let nacimiento {
                    Text(Dia.edad(nacimiento: nacimiento, en: medicion.fecha)).font(.caption).foregroundStyle(Color.michiTenue)
                }
            }
            Spacer(minLength: 0)
            if let peso = medicion.pesoG, let antes = anterior?.pesoG {
                Text("\(peso >= antes ? "+" : "")\(peso - antes) g")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(peso >= antes ? Color.michiOk : Color.red)
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Color.michiTexto)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension Medicion {
    private static let chile = Locale(identifier: "es_CL")

    /// "5,80 kg"
    static func kilos(_ gramos: Double) -> String {
        "\((gramos / 1000).formatted(.number.precision(.fractionLength(2...3)).locale(chile))) kg"
    }

    /// "39,5 cm"
    static func cm(_ v: Double) -> String {
        "\(v.formatted(.number.precision(.fractionLength(0...1)).locale(chile))) cm"
    }

    /// "5,80 kg · 60 cm · cabeza 39,5 cm"
    var resumen: String {
        [pesoG.map { Self.kilos(Double($0)) }, tallaCm.map(Self.cm), cabezaCm.map { "cabeza \(Self.cm($0))" }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}
