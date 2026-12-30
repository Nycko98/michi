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
                // Ya duerme: solo muestra el tiempo. El widget solo sirve para INICIAR el sueño; el despertar se anota en la app.
                durmiendo(nombre, inicio)
            } else {
                Button(intent: SeDurmioWidgetIntent()) { iniciar(nombre) }.buttonStyle(.plain)
            }
        } else {
            Text("Abre Michi para entrar").font(.footnote).multilineTextAlignment(.center)
        }
    }

    /// Despierta: el botón para anotar que se durmió. Todo el widget es el botón.
    @ViewBuilder
    private func iniciar(_ nombre: String) -> some View {
        switch familia {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "moon.fill").font(.title3)
                    Text("Dormir").font(.system(size: 10, weight: .bold)).minimumScaleFactor(0.7)
                }
                .padding(4)
            }
            .contentShape(.circle)
            .accessibilityLabel("\(nombre) se durmió")
        case .accessoryRectangular:
            VStack(spacing: 2) {
                Label("Se durmió", systemImage: "moon.fill").font(.headline)
                Text("Toca para iniciar").font(.caption)
            }
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .contentShape(.rect)
        default:
            VStack(spacing: 6) {
                Label("Iniciar sueño", systemImage: "moon.stars.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColorSueno.luna)
                Text(nombre)
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(.white)
                Spacer(minLength: 0)
                Text("Se durmió")
                    .font(.headline)
                    .foregroundStyle(ColorSueno.noche)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(ColorSueno.luna, in: .capsule)
            }
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .contentShape(.rect)
        }
    }

    /// Ya duerme: solo información, sin acción.
    @ViewBuilder
    private func durmiendo(_ nombre: String, _ inicio: Date) -> some View {
        switch familia {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "moon.zzz.fill").font(.caption)
                    Reloj(inicio: inicio).font(.system(size: 11, weight: .bold)).minimumScaleFactor(0.6)
                }
                .padding(3)
            }
            .accessibilityLabel("\(nombre) duerme")
        case .accessoryRectangular:
            VStack(spacing: 1) {
                Label("\(nombre) duerme", systemImage: "moon.zzz.fill").font(.headline)
                Reloj(inicio: inicio).font(.caption)
            }
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
        default:
            VStack(spacing: 2) {
                Label("Duerme", systemImage: "moon.stars.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColorSueno.luna)
                Reloj(inicio: inicio)
                    .font(.system(.title, design: .rounded).weight(.heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("desde las \(Dia.hora(inicio, zona: Config.zona))")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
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
