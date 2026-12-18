import SwiftUI
import WidgetKit

@main
struct MichiApp: App {
    @State private var modelo = Modelo()
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            Group {
                switch modelo.estado {
                case .cargando: ProgressView()
                case .sinSesion: LoginView()
                case .listo: RaizView()
                }
            }
            .environment(modelo)
            .tint(Color.accentColor)
            .task { await modelo.iniciar() }
        }
        .onChange(of: fase) { _, nueva in
            if nueva == .active { Task { await modelo.recargar() } }
            if nueva == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}

/// Estado de la app: sesión, bebé y tomas. Sondea cada 15 s mientras está abierta (igual que la web).
@Observable @MainActor
final class Modelo {
    enum Estado { case cargando, sinSesion, listo }

    var estado: Estado = .cargando
    var bebe: Bebe?
    var tomas: [Toma] = []
    var error: String?
    
    struct Aviso: Identifiable {
        let id = UUID()
        let texto: String
        var esError = false
        var deshacer: (() async throws -> Void)?
    }
    
    var aviso: Aviso?
    
    private var sondeo: Task<Void, Never>?
    private let repo: any RepositorioMichi
    
    init(repo: any RepositorioMichi = Repositorios.actual) {
        self.repo = repo
    }

    func iniciar() async {
        if let i = Instantanea.leer(), Llavero.token != nil {
            bebe = i.bebe; tomas = i.tomas; estado = .listo
        }
        guard Llavero.token != nil else { estado = .sinSesion; return }
        await recargar()
        sondear()
    }

    func entrar(usuario: String, password: String) async throws {
        try await repo.login(usuario: usuario, password: password)
        estado = .cargando
        await recargar()
        sondear()
    }

    func salir() async {
        sondeo?.cancel()
        await repo.logout()
        Instantanea.borrar()
        bebe = nil; tomas = []; estado = .sinSesion
    }

    func recargar() async {
        guard Llavero.token != nil else { estado = .sinSesion; return }
        do {
            guard let b = try await repo.bebe() else {
                error = "Tu usuario no tiene una bebé asociada."; estado = .listo; return
            }
            let t = try await repo.tomas(bebeId: b.id)
            bebe = b; tomas = t; error = nil; estado = .listo
            Instantanea.guardar(bebe: b, tomas: t)
        } catch ErrorAPI.sesionExpirada {
            Llavero.borrar(); Instantanea.borrar(); estado = .sinSesion
        } catch {
            self.error = error.localizedDescription
            if bebe != nil { estado = .listo } else if estado == .cargando { estado = .sinSesion }
        }
    }

    private func sondear() {
        sondeo?.cancel()
        sondeo = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                await self?.recargar()
            }
        }
    }

    // MARK: Tomas

    var deHoy: [Toma] { bebe.map { Dia.tomasDeHoy(tomas, zona: $0.zona) } ?? [] }
    var totalHoy: Int { Dia.total(deHoy) }

    func guardar(id: String?, en: Date, ml: Int, aprox: Bool, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        let nueva = id == nil
        let tid = id ?? UUID().uuidString.lowercased()
        // Optimista: se ve al tiro, y se corrige con la respuesta del servidor.
        let previa = tomas
        tomas.removeAll { $0.id == tid }
        tomas.append(Toma(id: tid, tomadaEn: en, ml: ml, aprox: aprox, registradoPor: nil))
        do {
            let t = try await repo.guardarToma(bebeId: b.id, id: tid, en: en, ml: ml, aprox: aprox, nueva: nueva)
            tomas.removeAll { $0.id == tid }
            tomas.append(t)
            Instantanea.guardar(bebe: b, tomas: tomas)
            
            if !silencioso {
                if let antes = previa.first(where: { $0.id == tid }) {
                    aviso = Aviso(texto: "Toma de las \(Dia.hora(antes.tomadaEn, zona: b.zona)) editada") { [weak self] in
                        try await self?.restaurar(antes)
                    }
                } else {
                    aviso = Aviso(texto: "Toma de \(ml) ml guardada · van \(totalHoy) ml") { [weak self] in
                        try await self?.borrar(t, silencioso: true)
                    }
                }
            }
        } catch {
            tomas = previa
            throw error
        }
    }

    func borrar(_ t: Toma, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        let previa = tomas
        tomas.removeAll { $0.id == t.id }
        do {
            try await repo.borrarToma(bebeId: b.id, id: t.id)
            Instantanea.guardar(bebe: b, tomas: tomas)
            if !silencioso {
                aviso = Aviso(texto: "Borrada: \(Dia.hora(t.tomadaEn, zona: b.zona)), \(t.ml) ml") { [weak self] in
                    try await self?.restaurar(t)
                }
            }
        } catch {
            tomas = previa
            throw error
        }
    }
    
    func restaurar(_ t: Toma) async throws {
        try await guardar(id: t.id, en: t.tomadaEn, ml: t.ml, aprox: t.aprox, silencioso: true)
    }
}
