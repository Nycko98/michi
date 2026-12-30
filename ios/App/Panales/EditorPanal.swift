import SwiftUI

/// Alto del contenido de la hoja, para que el detente se ajuste (pipí y caca miden distinto).
private struct AltoPanal: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct EditorPanal: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    
    let panal: Panal?
    /// Se abre justo después de anotar Caca o Ambos con los botones: el pañal ya está guardado
    /// y aquí solo se agrega cómo era, si quieren.
    let recienAnotado: Bool
    
    @State private var tipo: TipoPanal
    @State private var color: ColorCaca?
    @State private var consistencia: Consistencia?
    @State private var mucosidad: Bool
    @State private var hora: Date
    @State private var guardando = false
    @State private var alto: CGFloat = 560
    
    /// `hora`: la hora elegida en Pañales antes de tocar Caca o Ambos (por defecto, ahora).
    init(panal: Panal?, tipo: TipoPanal = .caca, hora: Date = .now, recienAnotado: Bool = false) {
        self.panal = panal
        self.recienAnotado = recienAnotado
        _tipo = State(initialValue: panal?.tipo ?? tipo)
        _color = State(initialValue: panal?.color)
        _consistencia = State(initialValue: panal?.consistencia)
        _mucosidad = State(initialValue: panal?.mucosidad ?? false)
        _hora = State(initialValue: panal?.cambiadoEn ?? hora)
    }
    
    private var editando: Bool { panal != nil }
    private var conCaca: Bool { tipo != .pipi }
    private var titulo: String {
        guard recienAnotado, let panal else { return editando ? "Editar pañal" : "Nuevo pañal" }
        let que = panal.tipo == .ambos ? "Caca y pipí" : "Caca"
        return "\(que), \(Dia.hora(panal.cambiadoEn, zona: modelo.bebe?.zona ?? Config.zona))"
    }
    
    private var diarreas: Int {
        let otras = modelo.panalesDeHoy.filter { $0.id != panal?.id && $0.tieneCaca && $0.consistencia == .liquida}.count
        return otras + (conCaca && consistencia == .liquida ? 1 : 0)
    }
    
    private var alerta: AlertaCaca? {
        guard conCaca else { return nil }
        return Panal.evaluar(consistencia: consistencia, color: color, mucosidad: mucosidad, diarreasHoy: diarreas)
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if recienAnotado {
                        Text("Ya quedó anotado. Agrega cómo era, si quieres.")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.michiTenue)
                    } else {
                        Picker("Tipo", selection: $tipo) {
                            ForEach(TipoPanal.allCases) { Text($0.texto).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    
                    if conCaca {
                        seccion("Color") {
                            ForEach(ColorCaca.allCases) { c in
                                Chip(texto: c.texto, punto: Color(hex: c.hex), elegido: color == c) {
                                    color = (color == c) ? nil : c
                                }
                            }
                        }
                        seccion("Consistencia") {
                            ForEach(Consistencia.allCases) { c in
                                Chip(texto: c.texto, elegido: consistencia == c) {
                                    consistencia = (consistencia == c) ? nil : c
                                }
                            }
                        }
                        Toggle("Con mucosidad", isOn: $mucosidad)
                            .font(.headline)
                            .tint(.michiPrimario)
                    }
                    
                    if let alerta {
                        TarjetaAlerta(alerta: alerta)
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                    
                    if !recienAnotado {
                        DatePicker("Hora", selection: $hora, in: ...modelo.ahora,
                                   displayedComponents: editando ? [.date, .hourAndMinute] : [.hourAndMinute])
                        .environment(\.timeZone, modelo.bebe?.zona ?? Config.zona)
                        .font(.headline)
                    }
                    
                }
                .padding()
                .animation(.spring(duration: 0.3, bounce: 0), value: conCaca)
                .animation(.spring(duration: 0.3, bounce: 0), value: alerta)
                .background { GeometryReader { geo in Color.clear.preference(key: AltoPanal.self, value: geo.size.height) } }
            }
            .background(FondoMichi())
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    Button { Task { await guardar() } } label: {
                        Text(recienAnotado ? "Listo" : editando ? "Guardar cambios" : "Anotar pañal")
                            .font(.title3.weight(.black))
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .botonPrincipal()
                    .disabled(guardando)
                }
                .padding(.horizontal)
                .padding(.top, 6)
                .background(FondoMichi().ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                // Recién anotado no hay nada que cancelar: basta con "Listo" o bajar la hoja.
                if !recienAnotado {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                }
                if let panal, !recienAnotado {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .destructive) { Task { await borrar(panal) } } label: {
                            Image(systemName: "trash")
                        }
                        .tint(.red)
                    }
                }
            }
        }
        .presentationDetents([.height(alto), .large])
        .presentationDragIndicator(.visible)
        .onPreferenceChange(AltoPanal.self) { alto = min(max($0 + 160, 400), 820) }
    }
    
    private func seccion<Contenido: View>(_ titulo: String, @ViewBuilder contenido: () -> Contenido) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titulo).font(.headline)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                contenido()
            }
        }
    }
    
    // MARK: Acciones
    
    private func guardar() async {
        // Tocó "Listo" sin agregar nada: ya estaba guardado.
        if recienAnotado, color == nil, consistencia == nil, !mucosidad { cerrar(); return }
        guardando = true
        defer { guardando = false }
        let listo = Panal(
            id: panal?.id ?? UUID().uuidString.lowercased(),
            cambiadoEn: hora,
            tipo: tipo,
            consistencia: conCaca ? consistencia : nil,
            color: conCaca ? color : nil,
            mucosidad: conCaca && mucosidad,
            registradoPor: panal?.registradoPor
        )
        
        do {
            try await modelo.guardarPanal(listo, silencioso: recienAnotado)
            UINotificationFeedbackGenerator().notificationOccurred(alerta?.nivel == .urgente ? .warning : .success)
            cerrar()
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }
    
    private func borrar(_ panal: Panal) async {
        do {
            try await modelo.borrarPanal(panal)
            cerrar()
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }
}

struct TarjetaAlerta: View {
    let alerta: AlertaCaca
    
    private var color: Color {
        switch alerta.nivel {
        case .urgente:
                .red
        case .consultar:
                .orange
        case .atento:
                .blue
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(color)
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                Text(alerta.titulo).font(.headline)
                Text(alerta.texto).font(.subheadline)
                Text("Orientativo: no reemplaza al pediatra.")
                    .font(.caption)
                    .foregroundStyle(Color.michiTenue)
            }
        }
        .foregroundStyle(Color.michiTexto)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.12), in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(color.opacity(0.35)) }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Nuevo") {
    EditorPanal(panal: nil).environment(Modelo.demo())
}

#Preview("Editar") {
    let modelo = Modelo.demo()
    return EditorPanal(panal: modelo.panales.last).environment(modelo)
}
