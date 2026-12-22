import SwiftUI

/// Pestaña Sueño: cronómetro mientras duerme, "despierta desde" cuando no, totales de hoy y la lista.
struct SuenoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var editando: Sueno?
    @State private var anotando = false
    @State private var ocupado = false
    @State private var exito = 0

    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    Section { tarjetaPrincipal(bebe) } header: {
                        Encabezado(titulo: "Sueño", subtitulo: "Hoy durmió \(Dia.duracion(minutos: modelo.suenoHoy.total))") {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar sueño") { anotando = true }
                        }
                        .encabezadoLista()
                    }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                    Section { totales }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                    Section("Hoy") {
                        if modelo.suenosDeHoy.isEmpty {
                            Text("Todavía no hay sueños hoy.").foregroundStyle(Color.michiTenue)
                        }
                        ForEach(modelo.suenosDeHoy) { s in
                            FilaSueno(sueno: s, bebe: bebe)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    // El que está en curso se termina con "Despertó"; los demás se editan.
                                    if !s.enCurso { editando = s }
                                }
                                .swipeActions {
                                    Button(role: .destructive) { borrar(s) } label: {
                                        Label("Borrar", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
                if let e = modelo.error {
                    Text(e).font(.footnote).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .refreshable { await modelo.recargar() }
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
            .sheet(item: $editando) { s in
                EditorSueno(sueno: s).presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $anotando) {
                EditorSueno(sueno: nil).presentationDetents([.medium, .large])
            }
            .sensoryFeedback(.success, trigger: exito)
        }
    }

    // MARK: Partes

    private func tarjetaPrincipal(_ bebe: Bebe) -> some View {
        let enCurso = modelo.suenoEnCurso
        let desde = enCurso?.inicio ?? modelo.ultimoSueno?.fin

        return VStack(spacing: 8) {
            Image(systemName: enCurso == nil ? "sun.max.fill" : "moon.stars.fill")
                .font(.title)
                .foregroundStyle(Color.michiLuna)
                .contentTransition(.symbolEffect(.replace))

            Text(enCurso == nil ? "\(bebe.nombre) está despierta" : "\(bebe.nombre) está durmiendo")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.9))

            // Se redibuja cada segundo; el resto de la pantalla no.
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(Self.cronometro(desde: desde, ahora: ctx.date))
                    .font(.system(size: 56, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            Text(subtitulo(enCurso: enCurso, zona: bebe.zona))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))

            Button { Task { await alternar() } } label: {
                Text(enCurso == nil ? "Se durmió" : "Despertó")
                    .font(.title3.weight(.black))
                    .foregroundStyle(Color.michiNoche)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color.michiLuna, in: .capsule)
            }
            .buttonStyle(EstiloPresion())
            .disabled(ocupado)
            .padding(.top, 6)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Color(hex: 0x3B2A6B), Color.michiNoche], startPoint: .top, endPoint: .bottom),
            in: .rect(cornerRadius: 28)
        )
        .shadow(color: Color.michiNoche.opacity(0.3), radius: 16, y: 8)
        .animation(reducirMovimiento ? .easeInOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0), value: enCurso?.id)
    }

    private var totales: some View {
        let hoy = modelo.suenoHoy
        let siestas = modelo.suenosDeHoy.filter { s in !(modelo.bebe.map { s.esNoche(zona: $0.zona) } ?? false) }.count

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
            TarjetaDato(titulo: "Dormida hoy", valor: Dia.duracion(minutos: hoy.total), detalle: "desde las 00:00")
            TarjetaDato(titulo: "Despierta hoy", valor: Dia.duracion(minutos: modelo.despiertaHoy), detalle: "lo que va del día")
            TarjetaDato(titulo: "Siestas", valor: Dia.duracion(minutos: hoy.siesta), detalle: siestas == 1 ? "1 siesta" : "\(siestas) siestas")
            TarjetaDato(titulo: "Noche", valor: Dia.duracion(minutos: hoy.noche), detalle: "de 19:00 a 6:00")
        }
        .padding(.vertical, 4)
    }

    private func subtitulo(enCurso: Sueno?, zona: TimeZone) -> String {
        if let enCurso { return "durmiendo desde las \(Dia.hora(enCurso.inicio, zona: zona))" }
        if let fin = modelo.ultimoSueno?.fin { return "despierta desde las \(Dia.hora(fin, zona: zona))" }
        return "Toca \"Se durmió\" cuando se duerma"
    }

    /// "1:24:08". Sin hora de inicio: "–:––".
    static func cronometro(desde: Date?, ahora: Date) -> String {
        guard let desde else { return "–:––" }
        let s = max(0, Int(ahora.timeIntervalSince(desde)))
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    // MARK: Acciones

    private func alternar() async {
        ocupado = true
        defer { ocupado = false }
        do {
            if modelo.suenoEnCurso == nil { try await modelo.seDurmio() } else { try await modelo.desperto() }
            exito += 1
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }

    private func borrar(_ s: Sueno) {
        Task {
            do { try await modelo.borrarSueno(s) }
            catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
        }
    }
}

private struct FilaSueno: View {
    let sueno: Sueno
    let bebe: Bebe

    private var noche: Bool { sueno.esNoche(zona: bebe.zona) }
    private var minutos: Int { Int(((sueno.fin ?? .now).timeIntervalSince(sueno.inicio)) / 60) }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: noche ? "moon.fill" : "cloud.sun.fill")
                .foregroundStyle(Color.michiSueno)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Dia.hora(sueno.inicio, zona: bebe.zona)) → \(sueno.fin.map { Dia.hora($0, zona: bebe.zona) } ?? "ahora")")
                    .font(.headline)
                    .monospacedDigit()
                Text([noche ? "Noche" : "Siesta", bebe.nombreDe(sueno.registradoPor)].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(Color.michiTenue)
            }
            Spacer()
            if sueno.enCurso {
                Text("Durmiendo").font(.caption.weight(.bold)).foregroundStyle(Color.michiSueno)
            } else {
                Text(Dia.duracion(minutos: minutos)).font(.subheadline.weight(.semibold))
            }
        }
    }
}

extension Color {
    /// Colores de sueño: fondo noche, botón luna y acento violeta.
    static let michiNoche = Color(hex: 0x2B2340)
    static let michiLuna = Color(hex: 0xFFD27A)
    static let michiSueno = Color(hex: 0x6B5BD2)
}

#Preview {
    SuenoView().environment(Modelo.demo())
}
