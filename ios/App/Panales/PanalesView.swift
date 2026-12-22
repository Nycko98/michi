import SwiftUI

struct PanalesView: View {
    @Environment(Modelo.self) private var modelo
    @State private var editando: Panal?
    /// Tipo con que se abre el editor para anotar uno nuevo (nil = cerrado).
    @State private var nuevo: TipoPanal?
    
    var body: some View {
        NavigationStack {
            List {
                if let bebe = modelo.bebe {
                    Section { resumen } header: {
                        Encabezado(titulo: "Pañales", subtitulo: "Hoy · \(modelo.panalesDeHoy.count) \(modelo.panalesDeHoy.count == 1 ? "cambio" : "cambios")") {
                            BotonVidrio(icono: "plus", etiqueta: "Anotar con detalle") { nuevo = .caca }
                        }
                        .encabezadoLista()
                    }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    
                    Section { botonesRapidos }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    
                    Section("Hoy") {
                        if modelo.panalesDeHoy.isEmpty {
                            Text("Todavía no hay pañales hoy.").foregroundStyle(Color.michiTenue)
                        }
                        ForEach(modelo.panalesDeHoy) { panal in
                            FilaPanal(panal: panal, bebe: bebe)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    editando = panal
                                }
                                .swipeActions {
                                    Button(role: .destructive) { borrar(panal) } label: {
                                        Label("Borrar", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .refreshable { await modelo.recargar() }
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
            .sheet(item: $editando) { panal in
                EditorPanal(panal: panal).presentationDetents([.large])
            }
            .sheet(item: $nuevo) { tipo in
                EditorPanal(panal: nil, tipo: tipo).presentationDetents([.large])
            }
        }
    }
    
    // MARK: Partes
    
    private var resumen: some View {
        let hoy = modelo.panalesDeHoy
        
        return HStack(spacing: 10) {
            TarjetaDato(titulo: "Hoy", valor: "\(hoy.count)", detalle: "pañales")
            TarjetaDato(titulo: "Pipí", valor: "\(hoy.filter { $0.tipo != .caca }.count)", detalle: "con pipí")
            TarjetaDato(titulo: "Caca", valor: "\(hoy.filter(\.tieneCaca).count)", detalle: "con caca")
        }
        .padding(.vertical, 4)
    }
    
    private var botonesRapidos: some View {
        HStack(spacing: 8) {
            ForEach(TipoPanal.allCases) { tipo in
                Button {
                    // Pipí se anota al tiro; Caca y Ambos abren el detalle (color y consistencia).
                    if tipo == .pipi { anotar(tipo) } else { nuevo = tipo }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text(tipo.texto)
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(.michiPrimario)
            }
        }
        .padding(.bottom, 4)
    }
    
    // MARK: Acciones
    
    private func anotar(_ tipo: TipoPanal) {
        let panal = Panal(id: UUID().uuidString.lowercased(), cambiadoEn: .now, tipo: tipo,
                          consistencia: nil, color: nil, mucosidad: false, registradoPor: nil)
        Task {
            do {
                try await modelo.guardarPanal(panal)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                modelo.aviso = .init(texto: error.localizedDescription, esError: true)
            }
        }
    }
    
    private func borrar(_ panal: Panal) {
        Task {
            do { try await modelo.borrarPanal(panal) }
            catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true)}
        }
    }
}

private struct FilaPanal: View {
    let panal: Panal
    let bebe: Bebe
    
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(panal.color.map { Color(hex: $0.hex) } ?? Color.michiPrimario.opacity(0.35))
                .frame(width: 14, height: 14)
            Text(Dia.hora(panal.cambiadoEn, zona: bebe.zona))
                .font(.headline)
                .monospacedDigit()
            VStack(alignment: .leading, spacing: 2) {
                Text(panal.tipo.texto).font(.body.weight(.semibold))
                if let detalle {
                    Text(detalle).font(.caption).foregroundStyle(Color.michiTenue)
                }
            }
            if let alerta = panal.alerta {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(alerta.nivel == .atento ? Color.blue : (alerta.nivel == .consultar ? Color.orange : Color.red))
                    .accessibilityLabel(alerta.titulo)
            }
            Spacer()
            if let quien = bebe.nombreDe(panal.registradoPor) {
                Text(quien).font(.caption).foregroundStyle(Color.michiTenue)
            }
        }
    }
    
    private var detalle: String? {
        let partes = [panal.color?.texto, panal.consistencia?.texto, panal.mucosidad ? "con mucosidad" : nil]
            .compactMap { $0 }
        return partes.isEmpty ? nil : partes.joined(separator: " · ")
    }
}

#Preview {
    PanalesView().environment(Modelo.demo())
}
