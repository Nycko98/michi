import Foundation
import Observation

/// Juegos con su cronómetro. Se actualiza cada 15 s mientras la pantalla está abierta, por si el otro empieza uno.
@Observable @MainActor
final class ModeloJuegos {
    private(set) var actividades: [Actividad] = []
    private(set) var cargado = false
    private(set) var error: String?

    let repo: any RepositorioMichi
    /// Sube con cada cambio propio: una respuesta pedida antes de ese cambio ya viene vieja y se descarta.
    @ObservationIgnored private var cambios = 0

    init(repo: any RepositorioMichi) { self.repo = repo }

    var enCurso: Actividad? { actividades.first { $0.fin == nil } }

    func cargar(_ bebeId: String) async {
        let alPartir = cambios
        do {
            let nuevas = try await repo.actividades(bebeId: bebeId)
            guard alPartir == cambios else { return }
            if nuevas != actividades { actividades = nuevas }
            if error != nil { error = nil }
            if !cargado { cargado = true }
        } catch is CancellationError {
            // Salió de la pantalla mientras cargaba.
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    func vaciar() { actividades = []; cargado = false; error = nil; cambios += 1 }

    /// Muestra el cambio al tiro, lo guarda y trae los datos nuevos. Si falla, vuelve a como estaba.
    func cambiar(_ bebeId: String, optimista: ([Actividad]) -> [Actividad] = { $0 },
                 _ accion: () async throws -> Void) async throws {
        let previa = actividades
        cambios += 1
        actividades = optimista(previa)
        do {
            try await accion()
            cambios += 1
            await cargar(bebeId)
        } catch {
            cambios += 1
            actividades = previa
            await cargar(bebeId)
            throw error
        }
    }

    func empezar(_ bebeId: String, _ tipo: TipoActividad) async throws {
        let en = Date.now
        let provisoria = Actividad(id: UUID().uuidString.lowercased(), codigo: tipo.rawValue, inicio: en, fin: nil, nota: nil, registradoPor: nil)
        try await cambiar(bebeId, optimista: { $0 + [provisoria] }) {
            try await repo.iniciarActividad(bebeId: bebeId, tipo: tipo, en: en)
        }
    }

    func terminar(_ bebeId: String) async throws {
        let en = Date.now
        try await cambiar(bebeId, optimista: { lista in
            lista.map { a in
                var a = a
                if a.fin == nil { a.fin = en }
                return a
            }
        }) {
            try await repo.terminarActividad(bebeId: bebeId, en: en)
        }
    }

    // MARK: Cuentas

    /// Minutos por tipo dentro de un día (corta en la medianoche).
    func minutos(dia: String, zona: TimeZone, ahora: Date) -> [TipoActividad: Int] {
        let (desde, hasta) = Self.limites(dia, zona)
        var suma: [TipoActividad: Double] = [:]
        for a in actividades {
            let ini = max(a.inicio, desde), fin = min(a.fin ?? ahora, hasta)
            if fin > ini { suma[a.tipo, default: 0] += fin.timeIntervalSince(ini) / 60 }
        }
        return suma.mapValues { Int($0.rounded()) }
    }

    /// Las que tocan ese día, de la más reciente a la más antigua.
    func delDia(_ dia: String, zona: TimeZone, ahora: Date) -> [Actividad] {
        let (desde, hasta) = Self.limites(dia, zona)
        return actividades.filter { $0.inicio < hasta && ($0.fin ?? ahora) > desde }.sorted { $0.inicio > $1.inicio }
    }

    private static func limites(_ dia: String, _ zona: TimeZone) -> (Date, Date) {
        let cal = Dia.calendario(zona)
        let desde = cal.startOfDay(for: Dia.fecha(dia))
        return (desde, cal.date(byAdding: .day, value: 1, to: desde) ?? desde.addingTimeInterval(86_400))
    }
}
