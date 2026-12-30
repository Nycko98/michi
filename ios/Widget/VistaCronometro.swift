import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Los colores de Sueño: los de la app no llegan al widget.
enum ColorSueno {
    static let luna = Color(red: 1, green: 0.824, blue: 0.478)
    static let noche = Color(red: 0.09, green: 0.078, blue: 0.227)
}

private let luna = ColorSueno.luna
private let noche = ColorSueno.noche

/// El cronómetro de sueño: pantalla bloqueada y Dynamic Island.
struct CronometroSuenoWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AtributosSueno.self) { contexto in
            HStack(spacing: 14) {
                Image(systemName: "moon.stars.fill").font(.title).foregroundStyle(luna)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(contexto.attributes.nombre) duerme")
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.85)
                    Reloj(inicio: contexto.state.inicio)
                        .font(.system(size: 36, weight: .black, design: .rounded))
                    Text("desde las \(Dia.hora(contexto.state.inicio, zona: Config.zona))")
                        .font(.caption)
                        .opacity(0.75)
                }
                Spacer(minLength: 0)
                BotonDesperto()
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(noche)
            .activitySystemActionForegroundColor(luna)
        } dynamicIsland: { contexto in
            DynamicIsland {
                // La isla abierta mide 160 puntos de alto como máximo: lo que sobra se corta. Por eso va a lo ancho.
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "moon.stars.fill").font(.title2).foregroundStyle(luna).padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("desde \(Dia.hora(contexto.state.inicio, zona: Config.zona))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                        .padding(.top, 4)
                        .padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(contexto.attributes.nombre) duerme")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1)
                            Reloj(inicio: contexto.state.inicio)
                                .font(.system(size: 34, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                        BotonDesperto().fixedSize()
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
            } compactLeading: {
                Image(systemName: "moon.fill").foregroundStyle(luna)
            } compactTrailing: {
                // Sin ancho fijo, el reloj ocupa toda la isla.
                Reloj(inicio: contexto.state.inicio)
                    .font(.caption.weight(.bold))
                    .multilineTextAlignment(.trailing)
                    .frame(width: 54)
                    .foregroundStyle(luna)
            } minimal: {
                Image(systemName: "moon.fill").foregroundStyle(luna)
            }
            .keylineTint(luna)
        }
    }
}

/// Avanza solo, sin que la app tenga que actualizarlo.
struct Reloj: View {
    let inicio: Date

    var body: some View {
        Text(timerInterval: inicio...inicio.addingTimeInterval(24 * 3600), countsDown: false).monospacedDigit()
    }
}

private struct BotonDesperto: View {
    var body: some View {
        Button(intent: DespertoIntent()) {
            Text("Despertó")
                .font(.headline)
                .foregroundStyle(noche)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(luna, in: .capsule)
        }
        .buttonStyle(.plain)
    }
}
