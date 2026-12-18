import SwiftUI

struct AvisoArriba: View {
    @Environment(Modelo.self) private var modelo
    
    var body: some View {
        ZStack {
            if let aviso = modelo.aviso {
                tarjeta(aviso)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: aviso.id) {
                        try? await Task.sleep(for: .seconds(5))
                        if modelo.aviso?.id == aviso.id { cerrar() }
                    }
            }
        }
        .padding(.horizontal, 12)
        .animation(.spring(duration: 0.35), value: modelo.aviso?.id)
    }
    
    private func tarjeta(_ aviso: Modelo.Aviso) -> some View {
        HStack(spacing: 10) {
            Image(systemName: aviso.esError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(aviso.esError ? Color.red : Color.michiOk)
            
            Text(aviso.texto)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.michiTexto)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            if let deshacer = aviso.deshacer {
                Button("Deshacer") {
                    cerrar()
                    Task {
                        do { try await deshacer() }
                        catch { modelo.aviso = .init(texto: error.localizedDescription, esError: true) }
                    }
                }
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Color.michiPrimario)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.michiPrimario.opacity(0.12), in: .capsule)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .gesture(
            DragGesture(minimumDistance: 10).onChanged { gesto in
                if gesto.translation.height < -10 { cerrar() }
            }
        )
        .accessibilityElement(children: .contain)
    }
    
    private func cerrar() {
        modelo.aviso = nil
    }
}

#Preview {
    let modelo = Modelo.demo()
    modelo.aviso = .init(texto: "Toma de 85 ml guardada · van 395 ml") {}
    return ZStack(alignment: .top) {
        FondoMichi()
        AvisoArriba()
    }
    .environment(modelo)
}
