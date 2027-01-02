import SwiftUI

/// Hitos en una línea de tiempo y diario con lo que funcionó. El botón flotante agrega en la pestaña abierta.
struct RecuerdosView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var vista: Vista = .hitos
    @State private var tema: TemaDiario?
    @State private var hoja: Hoja?

    enum Vista: Hashable { case hitos, diario }

    enum Hoja: Identifiable {
        case hito(Hito?, titulo: String), entrada(EntradaDiario?)

        var id: String {
            switch self {
            case .hito(let h, let titulo): "hito-\(h?.id ?? "nuevo")-\(titulo)"
            case .entrada(let e): "entrada-\(e?.id ?? "nueva")"
            }
        }
    }

    private var recuerdos: ModeloRecuerdos { modelo.recuerdos }

    var body: some View {
        ZStack {
            FondoMichi()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Encabezado(titulo: "Hitos y diario", subtitulo: "Todo lo que quieren recordar", dibujo: Dibujo.libroEstrella, mancha: Pastel.lila) { EmptyView() }

                    Picker("Vista", selection: $vista) {
                        Text("Hitos").tag(Vista.hitos)
                        Text("Diario").tag(Vista.diario)
                    }
                    .pickerStyle(.segmented)

                    if let error = recuerdos.error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }

                    if !recuerdos.cargado {
                        if recuerdos.error == nil { ProgressView().frame(maxWidth: .infinity).padding(40) }
                    } else if vista == .hitos {
                        listaHitos
                    } else {
                        listaDiario
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 92)   // para que el botón flotante no tape lo último
            }
            .refreshable { await cargar() }
        }
        .overlay(alignment: .bottomTrailing) { botonFlotante }
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: vista)
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0), value: tema)
        .sensoryFeedback(.selection, trigger: vista)
        .task(id: modelo.bebe?.id) { await cargar() }
        .sheet(item: $hoja) { h in
            switch h {
            case .hito(let hito, let titulo): EditorHito(hito: hito, titulo: titulo)
            case .entrada(let e): EditorDiario(entrada: e)
            }
        }
    }

    private var botonFlotante: some View {
        Button { hoja = vista == .hitos ? .hito(nil, titulo: "") : .entrada(nil) } label: {
            Label(vista == .hitos ? "Hito" : "Escribir", systemImage: "plus")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(minHeight: 56)
                .background(Color.michiPrimario, in: .capsule)
                .contentShape(.capsule)
                .shadow(color: Color.michiPrimario.opacity(0.35), radius: 12, y: 6)
        }
        .buttonStyle(EstiloPresion())
        .padding(16)
        .accessibilityLabel(vista == .hitos ? "Anotar un hito" : "Escribir en el diario")
    }

    // MARK: Hitos

    @ViewBuilder
    private var listaHitos: some View {
        let nacimiento = modelo.bebe?.nacimiento
        if let nuevo = recuerdos.hitos.first {
            Button { hoja = .hito(nuevo, titulo: "") } label: { TarjetaHitoNuevo(hito: nuevo, nacimiento: nacimiento) }
                .buttonStyle(EstiloPresion())
        } else {
            TarjetaVidrio { Text("Todavía no hay hitos. Anota el primero.").foregroundStyle(Color.michiTenue) }
        }

        let ideas = Hito.sugeridos(meses: nacimiento.map { Dia.meses(nacimiento: $0, en: modelo.hoyClave) } ?? 0, ya: recuerdos.hitos)
        if !ideas.isEmpty {
            TarjetaVidrio {
                VStack(alignment: .leading, spacing: 10) {
                    Text("¿Ya pasó alguno?").font(.headline).foregroundStyle(Color.michiTexto)
                    Flujo {
                        ForEach(ideas, id: \.self) { i in
                            ChipTexto(texto: i) { hoja = .hito(nil, titulo: i) }
                        }
                    }
                }
            }
        }

        VStack(spacing: 0) {
            ForEach(recuerdos.hitos.dropFirst()) { h in
                Button { hoja = .hito(h, titulo: "") } label: {
                    FilaHito(hito: h, nacimiento: nacimiento, ultimo: h.id == recuerdos.hitos.last?.id)
                }
                .buttonStyle(EstiloPresion())
            }
        }
    }

    // MARK: Diario

    @ViewBuilder
    private var listaDiario: some View {
        let usados = TemaDiario.allCases.filter { t in recuerdos.diario.contains { $0.temas.contains(t) } }
        let entradas = recuerdos.diario.filter { e in tema.map { e.temas.contains($0) } ?? true }

        if !usados.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ChipTexto(texto: "Todo", elegido: tema == nil) { tema = nil }
                    ForEach(usados) { t in
                        ChipTexto(texto: t.texto, elegido: tema == t) { tema = t }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        if entradas.isEmpty {
            TarjetaVidrio {
                Text(tema == nil ? "Anota lo que pasó y, sobre todo, lo que funcionó. Así la próxima vez lo tienen a mano."
                                 : "No hay entradas con ese tema.")
                    .foregroundStyle(Color.michiTenue)
            }
        }
        ForEach(entradas) { e in
            Button { hoja = .entrada(e) } label: {
                TarjetaDiario(entrada: e, hoy: modelo.hoyClave, quien: modelo.bebe?.nombreDe(e.registradoPor))
            }
            .buttonStyle(EstiloPresion())
        }
    }

    private func cargar() async {
        guard let id = modelo.bebe?.id else { return }
        await recuerdos.cargar(id)
        // Si borraron la última entrada de ese tema, el filtro ya no se podría quitar.
        if let t = tema, !recuerdos.diario.contains(where: { $0.temas.contains(t) }) { tema = nil }
    }
}

// MARK: - Piezas

/// El hito más nuevo, en grande y con una estrella de fondo.
private struct TarjetaHitoNuevo: View {
    let hito: Hito
    let nacimiento: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("El más nuevo · \(nacimiento.map { Dia.edad(nacimiento: $0, en: hito.fecha) } ?? Dia.etiquetaLarga(hito.fecha))")
                .font(.subheadline.weight(.bold))
                .opacity(0.9)
            Text(hito.titulo).font(.system(size: 28, weight: .black, design: .rounded))
            if let nota = hito.nota, !nota.isEmpty { Text(nota).font(.body.weight(.semibold)) }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(alignment: .topTrailing) {
            Image(systemName: "star.fill")
                .font(.system(size: 130))
                .foregroundStyle(.white.opacity(0.17))
                .offset(x: 30, y: -30)
                .accessibilityHidden(true)
        }
        .background(Color.michiPrimario)
        .clipShape(.rect(cornerRadius: 28))
        .contentShape(.rect(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }
}

/// Un punto en la línea de tiempo con su tarjeta.
private struct FilaHito: View {
    let hito: Hito
    let nacimiento: String?
    let ultimo: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Circle()
                .fill(Color.michiPrimario)
                .frame(width: 15, height: 15)
                .padding(.top, 22)
            TarjetaVidrio {
                VStack(alignment: .leading, spacing: 4) {
                    Text(hito.titulo).font(.headline).foregroundStyle(Color.michiTexto)
                    Text([Dia.etiquetaLarga(hito.fecha), nacimiento.map { Dia.edad(nacimiento: $0, en: hito.fecha) }]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Color.michiTenue)
                    if let nota = hito.nota, !nota.isEmpty { Text(nota).foregroundStyle(Color.michiTexto) }
                }
                .multilineTextAlignment(.leading)
            }
            .padding(.bottom, 12)
        }
        // La línea va detrás del punto y se corta en el último.
        .background(alignment: .topLeading) {
            GeometryReader { g in
                Capsule()
                    .fill(Color.michiPrimario.opacity(0.35))
                    .frame(width: 3, height: ultimo ? 29 : g.size.height)
                    .offset(x: 6)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct TarjetaDiario: View {
    let entrada: EntradaDiario
    let hoy: String
    let quien: String?

    var body: some View {
        TarjetaVidrio {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(entrada.temas.isEmpty ? "Diario" : entrada.temas.map(\.texto).joined(separator: " · "))
                        .font(.headline)
                        .foregroundStyle(Color.michiTexto)
                    Spacer()
                    Text([Dia.etiquetaDia(entrada.fecha, hoy: hoy), entrada.hora.map { String($0.prefix(5)) }]
                        .compactMap { $0 }.joined(separator: ", "))
                        .font(.subheadline)
                        .foregroundStyle(Color.michiTenue)
                }
                if let ok = entrada.queFunciono, !ok.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lo que funcionó").font(.subheadline.weight(.bold)).foregroundStyle(Color.michiOk)
                        Text(ok).font(.title3.weight(.heavy)).foregroundStyle(Color.michiTexto)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color.michiOk.opacity(0.15), in: .rect(cornerRadius: 18))
                }
                Text(entrada.quePaso).foregroundStyle(Color.michiTexto)
                if let quien { Text("Anotó \(quien)").font(.caption).foregroundStyle(Color.michiTenue) }
            }
            .multilineTextAlignment(.leading)
        }
        .contentShape(.rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    RecuerdosView().environment(Modelo.demo())
}
