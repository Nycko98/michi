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
                case .cargando: PantallaCarga()
                case .sinDatos: PantallaSinDatos()
                case .sinSesion: LoginView()
                case .listo: RaizView()
                }
            }
            .environment(modelo)
            .tint(Color.michiPrimario)
            .scrollIndicators(.hidden)   // se hereda en todas las pantallas y hojas
            .task { await modelo.iniciar() }
        }
        .onChange(of: fase) { _, nueva in
            if nueva == .active { modelo.revisarDia(); Task { await modelo.recargar() } }
            if nueva == .background { modelo.guardarCopia(); WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}

/// Mientras llegan los datos y no hay nada guardado que mostrar. Es el fondo de Hoy, no la pantalla de entrada:
/// con la sesión iniciada no tiene que parecer que hay que entrar de nuevo.
private struct PantallaCarga: View {
    @State private var lenta = false

    var body: some View {
        ZStack {
            FondoMichi()
            // Si carga rápido, ni se alcanza a ver.
            if lenta { ProgressView().controlSize(.large).tint(.michiPrimario) }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            lenta = true
        }
    }
}

/// Hay sesión, pero no se pudo cargar nada (sin internet, por ejemplo). El sondeo sigue intentando solo.
private struct PantallaSinDatos: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        ZStack {
            FondoMichi()
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 44, weight: .semibold)).foregroundStyle(Color.michiPrimario)
                Text("No se pudo cargar").font(.title2.weight(.heavy)).foregroundStyle(Color.michiTexto)
                Text(modelo.error ?? "Revisa tu conexión.").foregroundStyle(Color.michiTenue)
                Button("Reintentar") { Task { await modelo.reintentar() } }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 8)
            }
            .multilineTextAlignment(.center)
            .padding(32)
        }
    }
}

/// Estado de la app: sesión, bebé y tomas. Sondea cada 15 s mientras está abierta (igual que la web).
@Observable @MainActor
final class Modelo {
    enum Estado { case cargando, sinSesion, sinDatos, listo }

    var estado: Estado = .cargando
    /// El bebé activo (lo que ve y edita toda la app). Es uno de `bebes`.
    var bebe: Bebe?
    /// Todos los bebés del usuario, para el selector. El activo es `bebe`.
    var bebes: [Bebe] = []
    /// Id del bebé por defecto, guardado solo en este iPhone (como el tema).
    var bebePorDefecto: String? { didSet { UserDefaults.standard.set(bebePorDefecto, forKey: "bebePorDefecto") } }
    var tomas: [Toma] = []
    var panales: [Panal] = []
    var suenos: [Sueno] = []
    var suplementos: [Suplemento] = []
    /// El día de hoy ("AAAA-MM-DD") en la zona de la bebé. Las vistas y los "de hoy" lo leen, así que cuando
    /// cambia a medianoche (lo revisa el sondeo cada 15 s y al volver a la app) todo se redibuja con el día nuevo.
    /// Sin esto, si los datos no cambian, SwiftUI no vuelve a dibujar y la app seguía mostrando el día anterior.
    private(set) var hoy: String = ""
    /// Cambia una vez por minuto. Ver `ahora`.
    private(set) var minuto = 0
    /// La hora actual para textos como "hace 5 min": la vista que la lee se redibuja sola cada minuto.
    var ahora: Date { _ = minuto; return .now }
    var error: String?
    /// Quién usa este iPhone (el id de uno de los `miembros`). Se pide al abrir Ajustes.
    private(set) var miId: String?
    /// true cuando ya llegó al menos una respuesta del servidor en esta sesión.
    private(set) var alDia = false
    
    struct Aviso: Identifiable {
        let id = UUID()
        let texto: String
        var esError = false
        var deshacer: (() async throws -> Void)?
    }
    
    var aviso: Aviso?
    
    private var sondeo: Task<Void, Never>?

    /// Guardados y borrados en camino, y cuántos cambios van. Sirven para no pisar con datos viejos
    /// del servidor algo que se anotó mientras llegaban.
    @ObservationIgnored private var enCamino = 0
    @ObservationIgnored private var cambios = 0

    private func empezarCambio() { enCamino += 1; cambios += 1 }
    private func terminarCambio() { enCamino -= 1; cambios += 1 }

    /// Asigna solo si es distinto: así SwiftUI no redibuja cuando el servidor responde lo mismo.
    private func poner<T: Equatable>(_ campo: ReferenceWritableKeyPath<Modelo, T>, _ nuevo: T) {
        if self[keyPath: campo] != nuevo { self[keyPath: campo] = nuevo }
    }

    /// Los días ya agrupados: solo se rehacen cuando cambian las tomas o los pañales.
    @ObservationIgnored private var cacheTomas: (origen: [Toma], zona: String, dias: [String: [Toma]])?
    @ObservationIgnored private var cachePanales: (origen: [Panal], zona: String, dias: [String: [Panal]])?
    @ObservationIgnored private var ultimaCopia: CopiaLocal?

    let repo: any RepositorioMichi
    let salud: ModeloSalud
    let recuerdos: ModeloRecuerdos
    let juegos: ModeloJuegos
    let bolso: ModeloBolso
    
    init(repo: any RepositorioMichi = Repositorios.actual) {
        self.repo = repo
        bebePorDefecto = UserDefaults.standard.string(forKey: "bebePorDefecto")
        salud = ModeloSalud(repo: repo)
        recuerdos = ModeloRecuerdos(repo: repo)
        juegos = ModeloJuegos(repo: repo)
        bolso = ModeloBolso(repo: repo)
    }

    func iniciar() async {
        if let i = Instantanea.leer(), Llavero.token != nil {
            bebe = i.bebe; bebes = [i.bebe]; tomas = i.tomas
            if let c = CopiaLocal.leer(), c.bebeId == i.bebe.id {
                // Los últimos 2 días salen de la instantánea, que el widget pudo actualizar después.
                let corte = i.actualizada.addingTimeInterval(-2 * 86_400)
                tomas = c.tomas.filter { $0.tomadaEn <= corte } + i.tomas
                panales = c.panales
                suenos = c.suenos
            }
            estado = .listo
            revisarDia()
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
        await CronometroSueno.terminar()
        await repo.logout()
        EstadoSueno().guardar()
        cambios += 1   // si venía una respuesta en camino, se descarta: ya no hay sesión
        Instantanea.borrar(); CopiaLocal.borrar(); ultimaCopia = nil; alDia = false; miId = nil
        bebe = nil; bebes = []; tomas = []; panales = []; suenos = []; suplementos = []; salud.vaciar(); recuerdos.vaciar(); juegos.vaciar(); bolso.vaciar(); estado = .sinSesion
    }

    /// Cambia el bebé activo, lo recuerda como predeterminado y recarga sus datos.
    func cambiarBebe(_ nuevo: Bebe) async {
        guard nuevo.id != bebe?.id else { return }
        bebePorDefecto = nuevo.id
        cambios += 1   // descarta respuestas en camino del bebé anterior
        poner(\.bebe, nuevo)
        tomas = []; panales = []; suenos = []; suplementos = []
        salud.vaciar(); recuerdos.vaciar(); juegos.vaciar(); bolso.vaciar()
        cacheTomas = nil; cachePanales = nil; ultimaCopia = nil
        Instantanea.borrar(); CopiaLocal.borrar()
        estado = .cargando
        await recargar(forzar: true)
    }

    /// Crea un bebé nuevo, lo agrega a la lista y lo deja activo.
    func crearBebe(nombre: String, nacimiento: String?) async throws {
        let b = try await repo.crearBebe(nombre: nombre, nacimiento: nacimiento, zona: TimeZone.current.identifier)
        poner(\.bebes, bebes + [b])
        await cambiarBebe(b)
    }

    /// La lista de bebés. Si la web aún no tiene /api/datos/bebes, usa el endpoint antiguo de un bebé.
    private func cargarBebes() async throws -> [Bebe] {
        do {
            return try await repo.bebes()
        } catch ErrorAPI.sesionExpirada {
            throw ErrorAPI.sesionExpirada
        } catch {
            return try await repo.bebe().map { [$0] } ?? []
        }
    }

    /// `forzar` usa los datos del servidor aunque haya un cambio en camino (para recuperarse de un error).
    func recargar(forzar: Bool = false) async {
        guard Llavero.token != nil else { estado = .sinSesion; return }
        let cambiosAlPartir = cambios
        do {
            let lista = try await cargarBebes()
            guard let b = lista.first(where: { $0.id == bebePorDefecto }) ?? lista.first else {
                error = "Tu usuario no tiene una bebé asociada."; estado = .listo; return
            }
            async let t = repo.tomas(bebeId: b.id)
            async let p = repo.panales(bebeId: b.id)
            async let s = repo.suenos(bebeId: b.id)
            async let su = repo.suplementos(bebeId: b.id)
            let (tomasNuevas, panalesNuevos, suenosNuevos, suplementosNuevos) = try await (t, p, s, su)
            poner(\.error, nil)
            // Anotaron algo mientras llegaba esto: ya está viejo, la próxima vuelta trae lo nuevo.
            guard forzar || (enCamino == 0 && cambios == cambiosAlPartir) else { return }
            let cambioLeche = bebe != b || tomas != tomasNuevas
            poner(\.bebes, lista)
            poner(\.bebe, b)
            poner(\.tomas, tomasNuevas)
            poner(\.panales, panalesNuevos)
            poner(\.suenos, suenosNuevos)
            poner(\.suplementos, suplementosNuevos)
            revisarDia()
            poner(\.estado, .listo)
            // El widget solo se recarga si cambió algo que él muestra.
            if cambioLeche { Instantanea.guardar(bebe: b, tomas: tomasNuevas) }
            if !alDia { alDia = true }
            guardarCopia()
            // Para "Lo próximo" de Hoy. Va aparte: no tiene que demorar ni botar lo demás.
            Task { await salud.cargarSiHaceFalta(b.id) }
        } catch ErrorAPI.sesionExpirada {
            Llavero.borrar(); Instantanea.borrar(); CopiaLocal.borrar(); ultimaCopia = nil; estado = .sinSesion
            EstadoSueno().guardar()
            await CronometroSueno.terminar()
        } catch {
            poner(\.error, error.localizedDescription)
            if bebe != nil { poner(\.estado, .listo) } else if estado == .cargando { estado = .sinDatos }
        }
    }

    func reintentar() async {
        estado = .cargando
        await recargar()
    }

    /// Guarda en el teléfono lo que se ve, para que al abrir la app aparezca al tiro. Solo escribe si cambió algo.
    func guardarCopia() {
        guard alDia, let b = bebe else { return }
        let c = CopiaLocal(bebeId: b.id, tomas: tomas, panales: panales, suenos: suenos)
        guard c != ultimaCopia else { return }
        ultimaCopia = c
        c.guardar()
    }

    /// Cambia `hoy` solo si de verdad cambió el día (así no redibuja de más).
    func revisarDia() {
        let m = Int(Date.now.timeIntervalSince1970 / 60)
        if m != minuto { minuto = m }
        guard let b = bebe else { return }
        let d = Dia.clave(.now, zona: b.zona)
        if d != hoy { hoy = d }
    }

    private func sondear() {
        sondeo?.cancel()
        sondeo = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                self?.revisarDia()          // aunque no haya internet, el día cambia igual
                await self?.recargar()
            }
        }
    }

    // MARK: Tomas

    /// Todas las tomas agrupadas por día ("AAAA-MM-DD").
    var tomasPorDia: [String: [Toma]] {
        guard let b = bebe else { return [:] }
        if let c = cacheTomas, c.zona == b.zonaHoraria, c.origen == tomas { return c.dias }
        let dias = Dia.porDia(tomas, zona: b.zona)
        cacheTomas = (tomas, b.zonaHoraria, dias)
        return dias
    }

    var deHoy: [Toma] { _ = hoy; return bebe.map { Dia.tomasDeHoy(tomas, zona: $0.zona) } ?? [] }
    var totalHoy: Int { Dia.total(deHoy) }

    /// "Próxima: 12:50 a 13:40". nil si no hay con qué calcularla.
    var textoProximaLeche: String? {
        guard let b = bebe else { return nil }
        return ProximaLeche.calcular(tomas: tomas, avisoHoras: b.avisoTomasHoras, zona: b.zona, ahora: ahora)?.texto(zona: b.zona, ahora: ahora)
    }

    func guardar(id: String?, en: Date, ml: Int, aprox: Bool, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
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
        empezarCambio(); defer { terminarCambio() }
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
    
    // MARK: Pañales
    
    /// Todos los pañales agrupados por día ("AAAA-MM-DD").
    var panalesPorDia: [String: [Panal]] {
        guard let b = bebe else { return [:] }
        if let c = cachePanales, c.zona == b.zonaHoraria, c.origen == panales { return c.dias }
        let dias = Dictionary(grouping: panales) { Dia.clave($0.cambiadoEn, zona: b.zona) }
        cachePanales = (panales, b.zonaHoraria, dias)
        return dias
    }

    var panalesDeHoy: [Panal] {
        _ = hoy   // depende del día: se recalcula a medianoche
        guard let b = bebe else { return [] }
        let cal = Dia.calendario(b.zona)
        return panales
            .filter { cal.isDate($0.cambiadoEn, inSameDayAs: .now) }
            .sorted { $0.cambiadoEn > $1.cambiadoEn }
    }
    
    var ultimoPanal: Panal? { panales.max { $0.cambiadoEn < $1.cambiadoEn } }
    
    var diarreasDeHoy: Int {
        panalesDeHoy.filter { $0.tieneCaca && $0.consistencia == .liquida }.count
    }
    
    func guardarPanal(_ panal: Panal, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = panales
        let antes = previa.first { $0.id == panal.id }
        panales.removeAll { $0.id == panal.id }
        panales.append(panal)
        
        do {
            let real = try await repo.guardarPanal(bebeId: b.id, panal: panal, nueva: antes == nil && !silencioso)
            panales.removeAll { $0.id == real.id }
            panales.append(real)
            
            if !silencioso {
                if let antes {
                    aviso = Aviso(texto: "Pañal de las \(Dia.hora(antes.cambiadoEn, zona: b.zona)) editado") { [weak self] in
                        try await self?.guardarPanal(antes, silencioso: true)
                    }
                } else {
                    aviso = Aviso(texto: "Pañal anotado · \(panal.tipo.texto)") { [weak self] in
                        try await self?.borrarPanal(real, silencioso: true)
                    }
                }
            }
        } catch {
            panales = previa
            throw error
        }
    }
    
    func borrarPanal(_ panal: Panal, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = panales
        panales.removeAll { $0.id == panal.id }
        
        do {
            try await repo.borrarPanal(bebeId: b.id, id: panal.id)
            if !silencioso {
                aviso = Aviso(texto: "Pañal de las \(Dia.hora(panal.cambiadoEn, zona: b.zona)) borrado") { [weak self] in
                    try await self?.guardarPanal(panal, silencioso: true)
                }
            }
        } catch {
            panales = previa
            throw error
        }
    }
    
    // MARK: Sueño

    var suenoEnCurso: Sueno? { suenos.first(where: \.enCurso) }
    var ultimoSueno: Sueno? { suenos.filter { !$0.enCurso }.max { ($0.fin ?? .now) < ($1.fin ?? .now) } }
    var suenoHoy: (total: Int, siesta: Int, noche: Int) {
        _ = hoy   // depende del día: se recalcula a medianoche
        return bebe.map { Dia.minutosSueno(suenos, zona: $0.zona, ahora: ahora) } ?? (0, 0, 0)
    }

    /// Sueños que tocan el día de hoy (también el de anoche que terminó hoy), del más reciente al más antiguo.
    var suenosDeHoy: [Sueno] {
        _ = hoy   // depende del día: se recalcula a medianoche
        guard let b = bebe else { return [] }
        let desde = Dia.calendario(b.zona).startOfDay(for: .now)
        return suenos.filter { ($0.fin ?? .now) > desde }.sorted { $0.inicio > $1.inicio }
    }

    /// Minutos despierta hoy: lo que va del día menos lo dormido.
    var despiertaHoy: Int {
        _ = hoy   // depende del día: se recalcula a medianoche
        guard let b = bebe else { return 0 }
        let desde = Dia.calendario(b.zona).startOfDay(for: .now)
        return max(0, Int(ahora.timeIntervalSince(desde) / 60) - suenoHoy.total)
    }

    /// Cuándo podría tener sueño otra vez. nil mientras duerme o si no hay datos para calcularlo.
    var siesta: SiestaSugerida? {
        guard let b = bebe, suenoEnCurso == nil else { return nil }
        return SiestaSugerida.calcular(suenos: suenos, nacimiento: b.nacimiento, zona: b.zona, ahora: ahora)
    }

    func seDurmio(en: Date = .now) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        // Optimista: la pantalla cambia al tiro, y se corrige con la respuesta del servidor.
        let previa = suenos
        let provisorio = Sueno(id: UUID().uuidString.lowercased(), inicio: en, fin: nil, registradoPor: nil)
        suenos.append(provisorio)
        do {
            let s = try await repo.marcarSueno(bebeId: b.id, accion: "iniciar", en: en)
            suenos.removeAll { $0.id == provisorio.id || $0.id == s.id }
            suenos.append(s)
            aviso = Aviso(texto: "\(b.nombre) se durmió · \(Dia.hora(s.inicio, zona: b.zona))") { [weak self] in
                try await self?.borrarSueno(s, silencioso: true)
            }
        } catch {
            suenos = previa
            // Puede que el otro teléfono ya lo haya anotado: traemos lo último antes de mostrar el error.
            await recargar(forzar: true)
            throw error
        }
    }

    func desperto(en: Date = .now) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = suenos
        if let i = suenos.firstIndex(where: \.enCurso) { suenos[i].fin = en }
        do {
            let s = try await repo.marcarSueno(bebeId: b.id, accion: "terminar", en: en)
            suenos.removeAll { $0.id == s.id }
            suenos.append(s)
            let minutos = Int((s.fin ?? .now).timeIntervalSince(s.inicio) / 60)
            aviso = Aviso(texto: "\(b.nombre) despertó · durmió \(Dia.duracion(minutos: minutos))") { [weak self] in
                // Deshacer = volver a dejarlo abierto.
                try await self?.guardarSueno(id: s.id, inicio: s.inicio, fin: nil, silencioso: true)
            }
        } catch {
            suenos = previa
            await recargar(forzar: true)
            throw error
        }
    }

    func guardarSueno(id: String?, inicio: Date, fin: Date?, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let antes = suenos.first { $0.id == id }
        let s = try await repo.guardarSueno(bebeId: b.id, id: id, inicio: inicio, fin: fin)
        suenos.removeAll { $0.id == s.id }
        suenos.append(s)
        guard !silencioso else { return }
        if let antes {
            aviso = Aviso(texto: "Sueño de las \(Dia.hora(antes.inicio, zona: b.zona)) editado") { [weak self] in
                try await self?.guardarSueno(id: antes.id, inicio: antes.inicio, fin: antes.fin, silencioso: true)
            }
        } else {
            aviso = Aviso(texto: "Sueño anotado · \(Dia.duracion(minutos: Int((s.fin ?? .now).timeIntervalSince(s.inicio) / 60)))") { [weak self] in
                try await self?.borrarSueno(s, silencioso: true)
            }
        }
    }

    func borrarSueno(_ s: Sueno, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = suenos
        suenos.removeAll { $0.id == s.id }
        do {
            try await repo.borrarSueno(bebeId: b.id, id: s.id)
            if !silencioso {
                aviso = Aviso(texto: "Sueño de las \(Dia.hora(s.inicio, zona: b.zona)) borrado") { [weak self] in
                    // El servidor le da un id nuevo; a la vista le da lo mismo.
                    try await self?.guardarSueno(id: nil, inicio: s.inicio, fin: s.fin, silencioso: true)
                }
            }
        } catch {
            suenos = previa
            throw error
        }
    }
    
    // MARK: Suplementos

    var suplementosActivos: [Suplemento] { suplementos.filter(\.activo) }

    func darDosis(_ s: Suplemento) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = suplementos
        cambiarDosis(s.id, en: .now)
        do {
            try await repo.darDosis(bebeId: b.id, id: s.id)
            aviso = Aviso(texto: "\(s.nombre) dado · \(Dia.hora(.now, zona: b.zona))") { [weak self] in
                try await self?.deshacerDosis(s, silencioso: true)
            }
            await refrescarSuplementos()
        } catch {
            suplementos = previa
            await recargar(forzar: true)
            throw error
        }
    }

    func deshacerDosis(_ s: Suplemento, silencioso: Bool = false) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = suplementos
        cambiarDosis(s.id, en: nil)
        do {
            try await repo.deshacerDosis(bebeId: b.id, id: s.id)
            if !silencioso { aviso = Aviso(texto: "Dosis de \(s.nombre) deshecha") }
            await refrescarSuplementos()
        } catch {
            suplementos = previa
            throw error
        }
    }

    func guardarSuplemento(id: String?, nombre: String, dosis: String,
                           horaAviso: String, horaLimite: String, activo: Bool) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        try await repo.guardarSuplemento(bebeId: b.id, id: id, nombre: nombre, dosis: dosis,
                                         horaAviso: horaAviso, horaLimite: horaLimite, activo: activo)
        await refrescarSuplementos()
        aviso = Aviso(texto: id == nil ? "\(nombre) agregado" : "\(nombre) guardado")
    }

    func borrarSuplemento(_ s: Suplemento) async throws {
        guard let b = bebe else { return }
        empezarCambio(); defer { terminarCambio() }
        let previa = suplementos
        suplementos.removeAll { $0.id == s.id }    // se va de la lista al tiro
        do {
            try await repo.borrarSuplemento(bebeId: b.id, id: s.id)
            aviso = Aviso(texto: "\(s.nombre) borrado")
        } catch {
            suplementos = previa
            throw error
        }
    }

    private func cambiarDosis(_ id: String, en fecha: Date?) {
        guard let i = suplementos.firstIndex(where: { $0.id == id }) else { return }
        suplementos[i].dadoEn = fecha
        suplementos[i].dadoPor = nil
    }

    private func refrescarSuplementos() async {
        guard let b = bebe, let nuevos = try? await repo.suplementos(bebeId: b.id) else { return }
        suplementos = nuevos
    }
    
    // MARK: Ajustes

    /// Si falla no importa: solo sirve para marcar "Este iPhone" en la familia.
    func cargarMiId() async {
        guard miId == nil, Llavero.token != nil, let yo = try? await repo.yo() else { return }
        miId = yo.id
    }

    /// Límite diario de pantalla, para toda la familia. 0 = sin límite.
    func cambiarLimitePantalla(_ minutos: Int, silencioso: Bool = false) async throws {
        guard var b = bebe, minutos != (b.limitePantalla ?? 0) else { return }
        empezarCambio(); defer { terminarCambio() }
        let antes = b.limitePantalla ?? 0
        b.limitePantalla = minutos
        bebe = b
        do {
            try await repo.guardarLimitePantalla(bebeId: b.id, minutos: minutos)
            if !silencioso {
                aviso = Aviso(texto: minutos == 0 ? "Sin límite de pantalla" : "Límite de pantalla: \(Dia.duracion(minutos: minutos))") { [weak self] in
                    try await self?.cambiarLimitePantalla(antes, silencioso: true)
                }
            }
        } catch {
            b.limitePantalla = antes
            bebe = b
            throw error
        }
    }

    func cambiarMeta(_ ml: Int, silencioso: Bool = false) async throws {
        guard var b = bebe, ml != b.metaMl else { return }
        empezarCambio(); defer { terminarCambio() }
        let antes = b.metaMl
        b.metaMl = ml
        bebe = b
        do {
            try await repo.guardarMeta(bebeId: b.id, metaMl: ml)
            Instantanea.guardar(bebe: b, tomas: tomas) 
            if !silencioso {
                aviso = Aviso(texto: "Meta diaria: \(ml) ml") { [weak self] in
                    try await self?.cambiarMeta(antes, silencioso: true)
                }
            }
        } catch {
            b.metaMl = antes
            bebe = b
            throw error
        }
    }
}
