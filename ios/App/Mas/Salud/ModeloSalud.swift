import Foundation

/// Estado de Salud. Vive dentro de `Modelo` para que los datos sigan ahí al salir y volver a la pantalla.
/// Se carga al abrirla (no cada 15 s, porque cambia muy de vez en cuando) y después de cada cambio.
@Observable @MainActor
final class ModeloSalud {
    private(set) var mediciones: [Medicion] = []     // de la más antigua a la más nueva
    private(set) var etapas: [EtapaVacunas] = []
    private(set) var extras: [VacunaExtra] = []
    private(set) var examenes: [Examen] = []
    private(set) var citas: [Cita] = []              // por fecha
    private(set) var cargado = false
    private(set) var error: String?

    let repo: any RepositorioMichi

    init(repo: any RepositorioMichi) { self.repo = repo }

    func cargar(_ bebeId: String) async {
        do {
            async let m = repo.mediciones(bebeId: bebeId)
            async let v = repo.vacunas(bebeId: bebeId)
            async let x = repo.vacunasExtra(bebeId: bebeId)
            async let e = repo.examenes(bebeId: bebeId)
            async let c = repo.citas(bebeId: bebeId)
            let (med, vac, ext, exa, cit) = try await (m, v, x, e, c)
            mediciones = med.sorted { $0.fecha < $1.fecha }
            etapas = EtapaVacunas.agrupar(vac)
            extras = ext
            examenes = exa
            citas = cit.sorted { $0.fechaHora < $1.fechaHora }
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
        mediciones = []; etapas = []; extras = []; examenes = []; citas = []; cargado = false; error = nil
    }

    // MARK: Lo que viene

    /// Algo con fecha por delante (o atrasado): cita, vacunas del calendario, vacuna complementaria o examen.
    struct Pendiente: Identifiable {
        enum Origen { case cita(Cita), etapa(EtapaVacunas), extra(VacunaExtra), examen(Examen) }

        let origen: Origen
        let dia: String
        var hora = ""
        let titulo: String
        let detalle: String

        var id: String {
            switch origen {
            case .cita(let c): "cita-\(c.id)"
            case .etapa(let e): "etapa-\(e.meses)"
            case .extra(let v): "extra-\(v.id)"
            case .examen(let e): "examen-\(e.id)"
            }
        }

        var icono: String {
            switch origen {
            case .cita: "calendar"
            case .etapa, .extra: "syringe.fill"
            case .examen: "testtube.2"
            }
        }
    }

    /// De lo más próximo a lo más lejano; lo atrasado queda primero.
    func pendientes(zona: TimeZone, ahora: Date) -> [Pendiente] {
        // Una cita sigue aquí hasta 2 horas después de su hora.
        let deCitas = citas.filter { $0.fechaHora >= ahora.addingTimeInterval(-2 * 3600) }.map { c in
            let hora = Dia.hora(c.fechaHora, zona: zona)
            let lugar = (c.lugar ?? "").isEmpty ? "" : " · \(c.lugar ?? "")"
            return Pendiente(origen: .cita(c), dia: Dia.clave(c.fechaHora, zona: zona), hora: hora,
                             titulo: c.titulo, detalle: "A las \(hora)\(lugar)")
        }
        let delCalendario = etapas.first { !$0.completa }.map { e in
            Pendiente(origen: .etapa(e), dia: e.fecha, titulo: e.titulo,
                      detalle: e.pendientes.map(\.nombre).joined(separator: ", "))
        }
        let deExtras = extras.filter { !$0.puesta }.map { v in
            Pendiente(origen: .extra(v), dia: v.fecha, titulo: v.nombreConDosis, detalle: "Vacuna complementaria")
        }
        let deExamenes = examenes.filter { !$0.realizado }.map { e in
            Pendiente(origen: .examen(e), dia: e.fecha, titulo: e.nombre, detalle: "Examen")
        }
        let todos = deCitas + [delCalendario].compactMap { $0 } + deExtras + deExamenes
        return todos.sorted { ($0.dia, $0.hora) < ($1.dia, $1.hora) }
    }
}

extension VacunaExtra {
    var nombreConDosis: String { (dosis ?? "").isEmpty ? nombre : "\(nombre), \(dosis ?? "")" }
}
