import SwiftUI

/// Alto del contenido de la hoja, para que el detente se ajuste (mamadera y calculadora miden distinto).
private struct AltoToma: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct EditorToma: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    
    let toma: Toma?
    
    @State private var valor: String
    @State private var hora: Date
    @State private var aprox: Bool
    @State private var guardando = false
    @State private var conTeclado = false
    @State private var error: String?
    @State private var alto: CGFloat = 540
    
    init(toma: Toma?) {
        self.toma = toma
        _valor = State(initialValue: toma.map { String($0.ml) } ?? "90")
        _hora = State(initialValue: toma?.tomadaEn ?? .now)
        _aprox = State(initialValue: toma?.aprox ?? false)
        _conTeclado = State(initialValue: Apariencia.compartida.anotarConTeclado)
    }
    
    private var ml: Int { Int(valor) ?? 0 }
    /// La mamadera trabaja con un número y el teclado con texto: los dos cambian el mismo `valor`.
    private var mlElegido: Binding<Int> {
        Binding(get: { ml }, set: { valor = $0 == 0 ? "" : String($0) })
    }
    private var editando: Bool { toma != nil }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if conTeclado {
                        TecladoMl(valor: $valor)
                    } else {
                        MamaderaMl(ml: mlElegido)
                    }
                    
                    HStack(spacing: 12) {
                        DatePicker("Hora", selection: $hora, in: ...modelo.ahora, displayedComponents: editando ? [.date, .hourAndMinute] : [.hourAndMinute])
                            .environment(\.timeZone, modelo.bebe?.zona ?? Config.zona)
                        Toggle("~ Aprox", isOn: $aprox)
                            .toggleStyle(.button)
                            .tint(.michiPrimario)
                    }
                    .font(.subheadline.weight(.semibold))
                    
                    if let error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding()
                .background { GeometryReader { geo in Color.clear.preference(key: AltoToma.self, value: geo.size.height) } }
            }
            .background(FondoMichi())
            .navigationTitle(editando ? "Editar toma": "Nueva toma")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    Button { Task { await guardar() } } label: {
                        Text(editando ? "Guardar cambios" : ml == 0 ? "Anotar toma" : "Anotar \(ml) ml")
                            .font(.title3.weight(.black))
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .botonPrincipal()
                    .disabled(ml == 0 || guardando)

                    if let toma {
                        Button("Borrar toma", role: .destructive) {
                            Task { await borrar(toma) }
                        }
                        .font(.headline)
                        .padding(.vertical, 2)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 6)
                .background(FondoMichi().ignoresSafeArea(edges: .bottom))
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        cerrar()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(conTeclado ? "Mamadera" : "Teclado") {
                        withAnimation(.easeInOut(duration: 0.2)) { conTeclado.toggle() }
                    }
                }
            }
        }
        .presentationDetents([.height(alto), .large])
        .presentationDragIndicator(.visible)
        .onPreferenceChange(AltoToma.self) { alto = min(max($0 + 160, 380), 800) }
    }
    
    // MARK: Acciones
    
    private func guardar() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.guardar(id: toma?.id, en: hora, ml: ml, aprox: aprox)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    private func borrar(_ toma: Toma) async {
        do {
            try await modelo.borrar(toma)
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

#Preview("Nueva") {
    EditorToma(toma: nil).environment(Modelo.demo())
}

#Preview("Editar") {
    let modelo = Modelo.demo()
    EditorToma(toma: modelo.tomas.first).environment(modelo)
}
