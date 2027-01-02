import SwiftUI

/// La lista del bolso. Los dos pueden ir marcando a la vez, así que se actualiza cada 10 s mientras está abierta.
@Observable @MainActor
final class ModeloBolso {
    private(set) var items: [ItemBolso] = []
    private(set) var cargado = false
    private(set) var error: String?

    private let repo: any RepositorioMichi
    /// Como en Juegos: una respuesta pedida antes del último cambio propio se descarta.
    @ObservationIgnored private var cambios = 0
    @ObservationIgnored private var enCamino = 0

    init(repo: any RepositorioMichi) { self.repo = repo }

    func cargar(_ bebeId: String) async {
        let alPartir = cambios
        do {
            let nuevos = try await repo.bolso(bebeId: bebeId)
            guard alPartir == cambios, enCamino == 0 else { return }
            if nuevos != items { items = nuevos }
            if error != nil { error = nil }
            if !cargado { cargado = true }
        } catch is CancellationError {
            // Salió de la pantalla mientras cargaba.
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
    }

    func vaciar() { items = []; cargado = false; error = nil; cambios += 1 }

    /// Se ve al tiro y después se guarda. Al final trae la lista real, haya funcionado o no.
    func hacer(_ bebeId: String, _ accion: AccionBolso, id: String? = nil, texto: String? = nil) async throws {
        cambios += 1
        enCamino += 1
        switch accion {
        case .marcar, .desmarcar:
            if let i = items.firstIndex(where: { $0.id == id }) { items[i].marcado = accion == .marcar; items[i].marcadoPor = nil }
        case .renombrar:
            if let i = items.firstIndex(where: { $0.id == id }), let texto { items[i].texto = texto }
        case .borrar:
            items.removeAll { $0.id == id }
        case .reiniciar:
            for i in items.indices { items[i].marcado = false; items[i].marcadoPor = nil }
        case .agregar:
            break   // su id lo pone el servidor
        }
        do {
            try await repo.accionBolso(bebeId: bebeId, accion, id: id, texto: texto)
            enCamino -= 1; cambios += 1
            await cargar(bebeId)
        } catch {
            enCamino -= 1; cambios += 1
            await cargar(bebeId)
            throw error
        }
    }
}

struct BolsoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var nuevo = ""
    @State private var editando = false
    @State private var renombrando: ItemBolso?
    @State private var nombre = ""
    @State private var toques = 0

    private var bolso: ModeloBolso { modelo.bolso }
    private var listos: Int { bolso.items.filter(\.marcado).count }
    private var total: Int { bolso.items.count }

    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Encabezado(titulo: "Bolso", subtitulo: subtitulo, dibujo: Dibujo.bolso, mancha: Pastel.tema) { EmptyView() }
                    if let error = bolso.error { Text(error).font(.footnote).foregroundStyle(.red) }
                    if bolso.cargado {
                        resumen
                        if !bolso.items.isEmpty { lista }
                        agregar
                        if !bolso.items.isEmpty { botonEditar }
                    } else if bolso.error == nil {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await cargar() }
        }
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.1), value: listos)
        .animation(.easeInOut(duration: 0.2), value: editando)
        .sensoryFeedback(.selection, trigger: toques)
        .task(id: modelo.bebe?.id) {
            while !Task.isCancelled {
                await cargar()
                try? await Task.sleep(for: .seconds(10))
            }
        }
        .alert("Cambiar nombre", isPresented: Binding(get: { renombrando != nil }, set: { if !$0 { renombrando = nil } }), presenting: renombrando) { item in
            TextField("Nombre", text: $nombre)
            Button("Cancelar", role: .cancel) {}
            Button("Guardar") {
                let t = String(limpio(nombre).prefix(60))
                if !t.isEmpty, t != item.texto { hacer(.renombrar, id: item.id, texto: t) }
            }
        }
    }

    private var subtitulo: String {
        guard bolso.cargado, total > 0 else { return "Para salir tranquilos" }
        let faltan = total - listos
        return faltan == 0 ? "Listos para salir" : "\(faltan == 1 ? "Falta 1 cosa" : "Faltan \(faltan) cosas")"
    }

    // MARK: Partes

    private var resumen: some View {
        TarjetaVidrio {
            HStack(spacing: 18) {
                DibujoBolso(progreso: total == 0 ? 0 : Double(listos) / Double(total))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(listos)")
                            .font(.system(size: 42, weight: .black, design: .rounded))
                            .contentTransition(.numericText())
                        Text("de \(total)").font(.title3.weight(.heavy)).foregroundStyle(Color.michiTenue)
                    }
                    Button("Vaciar el bolso", action: vaciar)
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.michiPrimario)
                        .frame(minHeight: 44)
                        .disabled(listos == 0)
                        .opacity(listos == 0 ? 0.4 : 1)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.michiTexto)
        }
    }

    private var lista: some View {
        TarjetaVidrio(relleno: 0) {
            VStack(spacing: 0) {
                ForEach(bolso.items) { item in
                    fila(item)
                    if item.id != bolso.items.last?.id { Divider().padding(.leading, 16) }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func fila(_ item: ItemBolso) -> some View {
        HStack(spacing: 12) {
            Button {
                if editando {
                    nombre = item.texto
                    renombrando = item
                } else {
                    toques += 1
                    hacer(item.marcado ? .desmarcar : .marcar, id: item.id)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: editando ? "pencil" : item.marcado ? "checkmark.square.fill" : "square")
                        .font(.title2)
                        .foregroundStyle(item.marcado || editando ? Color.michiPrimario : Color.michiTenue)
                        .frame(width: 28)
                    Text(item.texto)
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.michiTexto)
                        .opacity(item.marcado && !editando ? 0.6 : 1)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if let persona = quien(item) { Text(persona).font(.caption).foregroundStyle(Color.michiTenue) }
                }
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(EstiloPresion())
            .accessibilityHint(editando ? "Cambia el nombre" : "")
            .accessibilityAddTraits(item.marcado ? .isSelected : [])

            if editando {
                Button("Quitar") { quitar(item) }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.red)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Quitar \(item.texto)")
            }
        }
        .padding(.horizontal, 16)
    }

    private func quien(_ item: ItemBolso) -> String? {
        guard item.marcado, !editando, let p = item.marcadoPor else { return nil }
        // Puede venir el nombre o el id; un id sin nombre no se muestra.
        return modelo.bebe?.nombreDe(p) ?? (p.count == 36 ? nil : p)
    }

    private var agregar: some View {
        HStack(spacing: 10) {
            TextField("Agregar algo al bolso", text: $nuevo)
                .font(.body.weight(.semibold))
                .submitLabel(.done)
                .onSubmit(sumar)
                .padding(.horizontal, 16)
                .frame(minHeight: 50)
                .fondoVidrio(en: .rect(cornerRadius: 18))
            Button(action: sumar) {
                Image(systemName: "plus")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 50, height: 50)
                    .background(Color.michiPrimario, in: .circle)
            }
            .buttonStyle(EstiloPresion())
            .disabled(limpio(nuevo).isEmpty)
            .opacity(limpio(nuevo).isEmpty ? 0.5 : 1)
            .accessibilityLabel("Agregar")
        }
    }

    private var botonEditar: some View {
        Button { editando.toggle() } label: {
            Text(editando ? "Listo" : "Editar la lista")
                .font(.headline)
                .foregroundStyle(Color.michiPrimario)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Color.michiPrimario.opacity(0.14), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(EstiloPresion())
    }

    // MARK: Acciones

    private func cargar() async {
        guard let id = modelo.bebe?.id else { return }
        await bolso.cargar(id)
    }

    private func hacer(_ accion: AccionBolso, id: String? = nil, texto: String? = nil, luego: (() -> Void)? = nil) {
        guard let bebe = modelo.bebe?.id else { return }
        Task {
            do {
                try await bolso.hacer(bebe, accion, id: id, texto: texto)
                luego?()
            } catch {
                modelo.aviso = .init(texto: error.localizedDescription, esError: true)
            }
        }
    }

    private func sumar() {
        let t = String(limpio(nuevo).prefix(60))
        guard !t.isEmpty else { return }
        nuevo = ""
        hacer(.agregar, texto: t)
    }

    private func quitar(_ item: ItemBolso) {
        guard let bebe = modelo.bebe?.id else { return }
        let lista = self.bolso
        hacer(.borrar, id: item.id) {
            modelo.aviso = .init(texto: "\(item.texto) ya no está en la lista") {
                try await lista.hacer(bebe, .agregar, texto: item.texto)
            }
        }
    }

    private func vaciar() {
        guard let bebe = modelo.bebe?.id else { return }
        let lista = self.bolso
        let marcados = lista.items.filter(\.marcado).map(\.id)
        hacer(.reiniciar) {
            modelo.aviso = .init(texto: "Bolso vacío para la próxima salida") {
                for id in marcados { try await lista.hacer(bebe, .marcar, id: id) }
            }
        }
    }
}

// MARK: - Dibujo

/// El bolso se llena a medida que marcan cosas. Dibujado en 96 × 100.
private struct DibujoBolso: View {
    let progreso: Double
    private let alto: CGFloat = 92

    var body: some View {
        ZStack {
            Manilla().stroke(Color.michiPrimario, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            Cuerpo()
                .fill(Color.michiPrimario.opacity(0.2))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.michiPrimario)
                        // El cuerpo va de 34 a 97 en la grilla de 100.
                        .frame(height: progreso == 0 ? 0 : alto * (0.03 + 0.63 * progreso))
                }
                .clipShape(Cuerpo())
        }
        .frame(width: 88, height: alto)
        .accessibilityHidden(true)
    }

    private struct Cuerpo: Shape {
        func path(in r: CGRect) -> Path {
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x / 96 * r.width, y: r.minY + y / 100 * r.height) }
            var f = Path()
            f.move(to: p(14, 34))
            f.addLine(to: p(82, 34))
            f.addLine(to: p(90, 86))
            f.addQuadCurve(to: p(80, 97), control: p(91.5, 97))
            f.addLine(to: p(16, 97))
            f.addQuadCurve(to: p(6, 86), control: p(4.5, 97))
            f.closeSubpath()
            return f
        }
    }

    private struct Manilla: Shape {
        func path(in r: CGRect) -> Path {
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x / 96 * r.width, y: r.minY + y / 100 * r.height) }
            var f = Path()
            f.move(to: p(30, 36))
            f.addLine(to: p(30, 24))
            f.addCurve(to: p(66, 24), control1: p(30, 0), control2: p(66, 0))
            f.addLine(to: p(66, 36))
            return f
        }
    }
}

#Preview {
    BolsoView().environment(Modelo.demo())
}
