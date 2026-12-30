import SwiftUI

struct HojaSuplemento: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar

    let suplementoId: String

    @State private var ocupado = false
    @State private var exito = 0
    @State private var error: String?

    private var suplemento: Suplemento? { modelo.suplementos.first { $0.id == suplementoId } }
    private var zona: TimeZone { modelo.bebe?.zona ?? Config.zona }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let s = suplemento {
                    encabezado(s)
                    estado(s)
                    if let error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding()
            .background(FondoMichi())
            .navigationTitle("Suplemento")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if let s = suplemento {
                    boton(s)
                        .padding(.horizontal)
                        .padding(.top, 6)
                        .background(FondoMichi().ignoresSafeArea(edges: .bottom))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { cerrar() }
                }
            }
            .sensoryFeedback(.success, trigger: exito)
        }
    }

    // MARK: Partes

    private func encabezado(_ s: Suplemento) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "drop.fill")
                .font(.title2)
                .foregroundStyle(Color.michiPrimario)
                .frame(width: 48, height: 48)
                .background(Color.michiPrimario.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(s.dosis.isEmpty ? s.nombre : "\(s.nombre) · \(s.dosis)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.michiTexto)
                Text("Una vez al día, \(s.horario)")
                    .font(.subheadline)
                    .foregroundStyle(Color.michiTenue)
            }
        }
    }

    private func estado(_ s: Suplemento) -> some View {
        TarjetaVidrio {
            if let en = s.dadoEn {
                Label("Se lo dio \(s.dadoPor ?? "alguien") a las \(Dia.hora(en, zona: zona))", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.michiOk)
            } else if s.toca(zona: zona) {
                Label("Ya toca: hoy todavía no se lo dan.", systemImage: "clock.badge.exclamationmark")
                    .foregroundStyle(.orange)
            } else {
                Label("Todavía no toca. El aviso llega a las \(s.horaAviso.prefix(5)).", systemImage: "clock")
                    .foregroundStyle(Color.michiTexto)
            }
        }
        .font(.subheadline.weight(.semibold))
        .animation(.spring(duration: 0.3, bounce: 0), value: s.dado)
    }

    @ViewBuilder
    private func boton(_ s: Suplemento) -> some View {
        if s.dado {
            Button("Deshacer dosis", role: .destructive) { Task { await deshacer(s) } }
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .disabled(ocupado)
        } else {
            Button { Task { await dar(s) } } label: {
                Text("Dar dosis ahora")
                    .font(.title3.weight(.black))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .botonPrincipal()
            .disabled(ocupado)
        }
    }

    // MARK: Acciones

    private func dar(_ s: Suplemento) async {
        ocupado = true
        defer { ocupado = false }
        do {
            try await modelo.darDosis(s)
            exito += 1
            cerrar()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func deshacer(_ s: Suplemento) async {
        ocupado = true
        defer { ocupado = false }
        do {
            try await modelo.deshacerDosis(s)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

#Preview {
    let modelo = Modelo.demo()
    HojaSuplemento(suplementoId: modelo.suplementos.first?.id ?? "")
        .environment(modelo)
}
