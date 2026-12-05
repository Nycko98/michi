import SwiftUI

struct LoginView: View {
    @Environment(Modelo.self) private var modelo
    @State private var usuario = ""
    @State private var password = ""
    @State private var cargando = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "heart.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color.accentColor)
            Text("Michi").font(.largeTitle.weight(.black))
            VStack(spacing: 12) {
                TextField("Usuario", text: $usuario)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Contraseña", text: $password)
                    .textContentType(.password)
                    .onSubmit { Task { await entrar() } }
            }
            .textFieldStyle(.roundedBorder)
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
            }
            Button {
                Task { await entrar() }
            } label: {
                Group {
                    if cargando { ProgressView() } else { Text("Entrar").bold() }
                }
                .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.borderedProminent)
            .disabled(cargando || usuario.isEmpty || password.isEmpty)
            Spacer()
            Spacer()
        }
        .padding(32)
    }

    private func entrar() async {
        cargando = true
        defer { cargando = false }
        do {
            try await modelo.entrar(usuario: usuario.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
