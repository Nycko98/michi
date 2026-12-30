import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Widget

/// Anotar que se durmió o despertó sin abrir la app: en la pantalla bloqueada o en la de inicio.
struct SuenoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: EstadoSueno.widget, provider: ProveedorSueno()) { e in
            VistaSueno(entrada: e)
                .containerBackground(for: .widget) { ColorSueno.noche }
        }
        .configurationDisplayName("Sueño")
        .description("Anota cuando se duerme y cuando despierta, con un toque.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .systemSmall])
    }
}

struct EntradaSueno: TimelineEntry {
    let date: Date
    /// nil = no hay sesión.
    let nombre: String?
    let estado: EstadoSueno
}

struct ProveedorSueno: TimelineProvider {
    func placeholder(in context: Context) -> EntradaSueno {
        EntradaSueno(date: .now, nombre: "Michi", estado: EstadoSueno())
    }

    func getSnapshot(in context: Context, completion: @escaping (EntradaSueno) -> Void) {
        completion(entrada(EstadoSueno.leer()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaSueno>) -> Void) {
        Task {
            // Cada 15 min se entera de lo que anotó el otro teléfono. El reloj avanza solo.
            let estado = await EstadoSueno.refrescar()
            completion(Timeline(entries: [entrada(estado)], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }

    private func entrada(_ estado: EstadoSueno) -> EntradaSueno {
        EntradaSueno(date: .now, nombre: Llavero.token == nil ? nil : Instantanea.leer()?.bebe.nombre, estado: estado)
    }
}

private struct VistaSueno: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: EntradaSueno

    var body: some View {
        if let nombre = entrada.nombre {
            if let inicio = entrada.estado.inicio {
                Button(intent: DespertoIntent()) { contenido(nombre, inicio) }.buttonStyle(.plain)
            } else {
                Button(intent: SeDurmioIntent()) { contenido(nombre, nil) }.buttonStyle(.plain)
            }
        } else {
            Text("Abre Michi para entrar").font(.footnote).multilineTextAlignment(.center)
        }
    }

    /// Todo el widget es el botón: en la pantalla bloqueada es chico y de noche se toca medio dormido.
    @ViewBuilder
    private func contenido(_ nombre: String, _ inicio: Date?) -> some View {
        switch familia {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: inicio == nil ? "moon.fill" : "sun.max.fill").font(.title3)
                    Text(inicio == nil ? "Dormir" : "Despertó").font(.system(size: 10, weight: .bold)).minimumScaleFactor(0.7)
                }
                .padding(4)
            }
            .contentShape(.circle)
            .accessibilityLabel(inicio == nil ? "\(nombre) se durmió" : "\(nombre) despertó")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: inicio == nil ? "moon.fill" : "sun.max.fill").font(.title2)
                VStack(alignment: .leading, spacing: 0) {
                    Text(inicio == nil ? "Se durmió" : "Despertó").font(.headline)
                    detalle(inicio).font(.caption)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        default:
            VStack(alignment: .leading, spacing: 0) {
                Label(inicio == nil ? "Despierta" : "Duerme", systemImage: inicio == nil ? "sun.max.fill" : "moon.stars.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColorSueno.luna)
                detalle(inicio)
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 2)
                Spacer(minLength: 0)
                Text(inicio == nil ? "Se durmió" : "Despertó")
                    .font(.headline)
                    .foregroundStyle(ColorSueno.noche)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(ColorSueno.luna, in: .capsule)
            }
            .contentShape(.rect)
        }
    }

    /// Dormida: el reloj. Despierta: desde qué hora.
    @ViewBuilder
    private func detalle(_ inicio: Date?) -> some View {
        if let inicio {
            Reloj(inicio: inicio)
        } else if let desperto = entrada.estado.desperto {
            Text("desde las \(Dia.hora(desperto, zona: Config.zona))")
        } else {
            Text("Toca para anotar")
        }
    }
}

// MARK: - Control

/// Para el Centro de control, los botones de abajo de la pantalla bloqueada y el botón de acción.
@available(iOS 18.0, *)
struct ControlSueno: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: EstadoSueno.control, provider: ProveedorControl()) { dormida in
            ControlWidgetToggle("Sueño", isOn: dormida, action: AlternarSuenoIntent()) { si in
                Label(si ? "Durmiendo" : "Despierta", systemImage: si ? "moon.zzz.fill" : "moon")
            }
            .tint(.indigo)
        }
        .displayName("Sueño de la bebé")
        .description("Anota cuando se duerme y cuando despierta.")
    }
}

@available(iOS 18.0, *)
struct ProveedorControl: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool { await EstadoSueno.refrescar().inicio != nil }
}
