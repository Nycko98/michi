import ActivityKit
import Foundation

/// Datos del cronómetro de sueño en la pantalla bloqueada y la Dynamic Island.
struct AtributosSueno: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let inicio: Date
    }

    let nombre: String
}

/// Prende, corrige y apaga el cronómetro. Sin avisos del servidor (APNs), solo se entera de lo que anotó
/// el otro teléfono cuando se abre la app: por eso se sincroniza cada vez que llegan datos.
enum CronometroSueno {
    /// iOS corta estos cronómetros a las 8 horas.
    private static let maximo: TimeInterval = 8 * 3600

    static func sincronizar(inicio: Date?, nombre: String) async {
        guard let inicio, Date.now.timeIntervalSince(inicio) < maximo else { await terminar(); return }
        let contenido = ActivityContent(state: AtributosSueno.ContentState(inicio: inicio), staleDate: inicio.addingTimeInterval(maximo))

        let abiertas = Activity<AtributosSueno>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
        if let actual = abiertas.first {
            // El servidor puede redondear la hora: menos de un segundo es el mismo sueño.
            if abs(actual.content.state.inicio.timeIntervalSince(inicio)) >= 1 { await actual.update(contenido) }
            for sobra in abiertas.dropFirst() { await sobra.end(nil, dismissalPolicy: .immediate) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        // Solo se puede con la app en pantalla o desde uno de los botones de `EstadoSueno`; si falla, se intenta al abrirla.
        _ = try? Activity.request(attributes: AtributosSueno(nombre: nombre), content: contenido, pushType: nil)
    }

    static func terminar() async {
        for a in Activity<AtributosSueno>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
}
