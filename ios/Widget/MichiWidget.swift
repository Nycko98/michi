import AppIntents
import SwiftUI
import WidgetKit

@main
struct MichiWidgets: WidgetBundle {
    // Con `return` y no con un `if` suelto: así, en iOS 17 no desaparecen los demás widgets (error conocido de Apple).
    var body: some Widget {
        if #available(iOS 18.0, *) {
            return conControles
        } else {
            return sinControles
        }
    }

    @available(iOS 18.0, *)
    @WidgetBundleBuilder
    private var conControles: some Widget {
        TomasWidget()
        SuenoWidget()
        CronometroSuenoWidget()
        ControlSueno()
    }

    @WidgetBundleBuilder
    private var sinControles: some Widget {
        TomasWidget()
        SuenoWidget()
        CronometroSuenoWidget()
    }
}

struct EntradaTomas: TimelineEntry {
    let date: Date
    let inst: Instantanea?
}

struct ProveedorTomas: TimelineProvider {
    func placeholder(in context: Context) -> EntradaTomas { EntradaTomas(date: .now, inst: nil) }

    func getSnapshot(in context: Context, completion: @escaping (EntradaTomas) -> Void) {
        completion(EntradaTomas(date: .now, inst: Instantanea.leer()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaTomas>) -> Void) {
        Task {
            // Intenta traer datos frescos; si no hay red, usa lo último guardado por la app.
            let inst = (try? await Instantanea.refrescar(avisarWidget: false)) ?? Instantanea.leer()
            let entrada = EntradaTomas(date: .now, inst: inst)
            completion(Timeline(entries: [entrada], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }
}

struct TomasWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TomasWidget", provider: ProveedorTomas()) { e in
            VistaWidget(entrada: e)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Tomas de hoy")
        .description("Total del día, meta y última toma. En el mediano, anota una toma con un toque.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct VistaWidget: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: EntradaTomas

    var body: some View {
        if let i = entrada.inst {
            switch familia {
            case .accessoryCircular:
                Gauge(value: Double(min(i.totalHoy, i.bebe.metaMl)), in: 0...Double(max(1, i.bebe.metaMl))) {
                    Text("ml")
                } currentValueLabel: {
                    Text("\(i.totalHoy)")
                }
                .gaugeStyle(.accessoryCircularCapacity)
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Text("🍼 \(i.totalHoy) de \(i.bebe.metaMl) ml").font(.headline)
                    if let u = i.ultima { Text("Última hace \(Dia.hace(u.tomadaEn))") }
                }
            case .systemMedium:
                HStack {
                    Resumen(i: i)
                    Spacer()
                    VStack(spacing: 6) {
                        ForEach([60, 90, 120], id: \.self) { ml in
                            Button(intent: RegistrarTomaIntent(ml: ml)) {
                                Text("+\(ml)").font(.headline).frame(width: 64)
                            }
                            .tint(Color.accentColor)
                        }
                    }
                }
            default:
                Resumen(i: i)
            }
        } else {
            Text("Abre Michi para entrar").font(.footnote).multilineTextAlignment(.center)
        }
    }
}

private struct Resumen: View {
    let i: Instantanea

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(i.totalHoy) ml").font(.system(size: 30, weight: .black)).minimumScaleFactor(0.6)
            ProgressView(value: Double(min(i.totalHoy, i.bebe.metaMl)), total: Double(max(1, i.bebe.metaMl)))
                .tint(Color.accentColor)
            Text(i.faltan > 0 ? "Faltan \(i.faltan) ml" : "¡Meta cumplida!").font(.caption.weight(.semibold))
            if let u = i.ultima {
                Text("Última: hace \(Dia.hace(u.tomadaEn))").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}
