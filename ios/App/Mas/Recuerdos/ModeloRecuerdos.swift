import Foundation

/// Estado de Hitos y diario. Como en Salud: se carga al abrir la pantalla y después de cada cambio.
@Observable @MainActor
final class ModeloRecuerdos {
    private(set) var hitos: [Hito] = []              // del más nuevo al más antiguo
    private(set) var diario: [EntradaDiario] = []    // igual
    private(set) var cargado = false
    private(set) var error: String?

    let repo: any RepositorioMichi

    init(repo: any RepositorioMichi) { self.repo = repo }

    func cargar(_ bebeId: String) async {
        do {
            async let h = repo.hitos(bebeId: bebeId)
            async let d = repo.diario(bebeId: bebeId)
            let (nuevosHitos, nuevoDiario) = try await (h, d)
            hitos = nuevosHitos.sorted { $0.fecha > $1.fecha }
            diario = nuevoDiario.sorted { ($0.fecha, $0.hora ?? "") > ($1.fecha, $1.hora ?? "") }
            error = nil
            cargado = true
        } catch is CancellationError {
            // Salió de la pantalla mientras cargaba.
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    func vaciar() {
        hitos = []; diario = []; cargado = false; error = nil
    }
}
