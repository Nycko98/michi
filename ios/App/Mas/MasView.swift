import SwiftUI

struct MasView: View {
    @Environment(Modelo.self) private var modelo

    private struct Pronto { let icono: String; let titulo: String; let detalle: String }
    private let pronto = [
        Pronto(icono: "star.fill", titulo: "Juegos", detalle: "Tummy time y pantalla"),
        Pronto(icono: "heart.fill", titulo: "Salud", detalle: "Citas, vacunas y crecimiento"),
        Pronto(icono: "rosette", titulo: "Hitos", detalle: "Primeras veces"),
        Pronto(icono: "book.fill", titulo: "Diario", detalle: "Qué pasó y qué funcionó"),
        Pronto(icono: "bag.fill", titulo: "Bolso", detalle: "Lo que hay que llevar"),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        AjustesView()
                    } label: {
                        FilaMas(icono: "gearshape.fill", titulo: "Ajustes", detalle: "Meta, familia, suplementos y cuenta")
                    }
                } header: {
                    Encabezado(titulo: "Más", subtitulo: modelo.bebe.map { "Todo lo de \($0.nombre)" }) { EmptyView() }
                        .encabezadoLista()
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))

                Section("Muy pronto") {
                    ForEach(pronto, id: \.titulo) { p in
                        FilaMas(icono: p.icono, titulo: p.titulo, detalle: p.detalle)
                            .opacity(0.5)
                    }
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))
            }
            .scrollContentBackground(.hidden)
            .background(FondoMichi())
            .toolbar(.hidden, for: .navigationBar)
            .listSectionSpacing(.compact)
            .margenesComoHoy()
        }
    }
}

private struct FilaMas: View {
    let icono: String
    let titulo: String
    let detalle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icono)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.michiPrimario)
                .frame(width: 36, height: 36)
                .background(Color.michiPrimario.opacity(0.12), in: .rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).font(.body.weight(.semibold)).foregroundStyle(Color.michiTexto)
                Text(detalle).font(.caption).foregroundStyle(Color.michiTenue)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    MasView().environment(Modelo.demo())
}
