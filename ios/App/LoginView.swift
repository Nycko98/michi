import LocalAuthentication
import Security
import SwiftUI

/// Entrada, solo cuando no hay sesión en este iPhone: con Face ID si quedó activado, o con usuario y contraseña.
struct LoginView: View {
    private enum Campo { case usuario, password }

    @Environment(Modelo.self) private var modelo
    @FocusState private var campo: Campo?
    @State private var usuario = ""
    @State private var password = ""
    @State private var cargando = false
    @State private var error: String?
    /// Para volver a entrar con la cara la próxima vez.
    @State private var recordar = true
    /// Eligió escribir la contraseña aunque tenga Face ID activado.
    @State private var aMano = false
    @State private var hayBiometria = AccesoRapido.disponible

    private var acceso: AccesoRapido { .compartido }
    private var conFaceID: Bool { acceso.guardado && hayBiometria && !aMano }

    var body: some View {
        // Con el teclado abierto el formulario sube, así que el dibujo se aclara para no estorbar.
        PantallaEntrada(dibujo: campo == nil ? 1 : 0.12) {
            if !conFaceID { formulario }
            if let error {
                Text(error)
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if conFaceID {
                Button { Task { await entrarConFaceID() } } label: {
                    BotonEntrada {
                        if cargando {
                            ProgressView().tint(Color(hex: 0x3A2030))
                        } else {
                            Label("Entrar con \(AccesoRapido.nombre)", systemImage: AccesoRapido.icono)
                        }
                    }
                }
                .buttonStyle(EstiloPresion())
                .disabled(cargando)
                Button("Usar mi contraseña") { aMano = true }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(cargando)
            } else {
                Button { Task { await entrar() } } label: {
                    BotonEntrada {
                        if cargando { ProgressView().tint(Color(hex: 0x3A2030)) } else { Text("Entrar") }
                    }
                }
                .buttonStyle(EstiloPresion())
                .disabled(incompleto)
                .opacity(incompleto && !cargando ? 0.6 : 1)
            }
        }
    }

    private var formulario: some View {
        VStack(spacing: 8) {
            TextField("Usuario", text: $usuario)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($campo, equals: .usuario)
                .submitLabel(.next)
                .onSubmit { campo = .password }
                .modifier(CampoEntrada())
            SecureField("Contraseña", text: $password)
                .textContentType(.password)
                .focused($campo, equals: .password)
                .submitLabel(.go)
                .onSubmit { Task { await entrar() } }
                .modifier(CampoEntrada())
            if hayBiometria {
                Toggle("Entrar con \(AccesoRapido.nombre) la próxima vez", isOn: $recordar)
                    .font(.subheadline.weight(.bold))
                    .tint(Apariencia.compartida.esAcuarela ? Color.michiPrimario : .white.opacity(0.45))
                    .padding(.vertical, 4)
            }
        }
    }

    private var incompleto: Bool { cargando || usuario.isEmpty || password.isEmpty }

    private func entrar() async {
        guard !incompleto else { return }
        campo = nil
        error = nil
        cargando = true
        defer { cargando = false }
        let quien = usuario.trimmingCharacters(in: .whitespaces)
        do {
            try await modelo.entrar(usuario: quien, password: password)
            if recordar && hayBiometria { acceso.guardar(usuario: quien, password: password) } else { acceso.borrar() }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func entrarConFaceID() async {
        guard !cargando else { return }
        error = nil
        cargando = true
        defer { cargando = false }
        do {
            guard let datos = try await acceso.leer() else { return }   // canceló: no hay nada que avisar
            usuario = datos.usuario
            try await modelo.entrar(usuario: datos.usuario, password: datos.password)
        } catch {
            self.error = error.localizedDescription
            // Por ejemplo, si cambió la contraseña: que pueda escribir la nueva.
            if error is ErrorAPI { aMano = true }
        }
    }
}

// MARK: - Piezas

/// Fondo del color del tema con la M y el corazón, el nombre y abajo lo que haga falta para entrar.
private struct PantallaEntrada<Contenido: View>: View {
    var dibujo: Double = 1
    @ViewBuilder var contenido: Contenido

    var body: some View {
        if Apariencia.compartida.esAcuarela { acuarela } else { clasica }
    }

    /// Versión cute: fondo crema, Michi dormida en su nube bajo la luna, y el nombre centrado.
    private var acuarela: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 0)
            Text("Michi")
                .font(.michiRedonda(52))
                .accessibilityAddTraits(.isHeader)
            Text("Todo sobre Michi, en familia.")
                .font(.headline)
                .foregroundStyle(Color.michiTenue)
                .padding(.bottom, 14)
            contenido
        }
        .foregroundStyle(Color.michiTexto)
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                Color.michiFondo
                FondoEntradaAcuarela().opacity(dibujo).padding(.top, 40)
            }
            .ignoresSafeArea()
        }
        .animation(.easeInOut(duration: 0.25), value: dibujo)
    }

    private var clasica: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer(minLength: 0)
            Text("Michi")
                .font(.system(size: 42, weight: .black, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text("Todo sobre Michi, en familia.")
                .font(.headline)
                .padding(.bottom, 8)
            contenido
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { FondoEntrada().opacity(dibujo).background(Color.michiPrimario).ignoresSafeArea() }
        .animation(.easeInOut(duration: 0.25), value: dibujo)
    }
}

/// Dibujo de entrada de la versión cute: mancha rosada, luna y Michi dormida en su nube.
private struct FondoEntradaAcuarela: View {
    var body: some View {
        ZStack {
            ManchaAcuarela(pastel: .rosa, tamano: 330).opacity(0.7)
            Image(Dibujo.luna.imagen).resizable().scaledToFit()
                .frame(width: 110, height: 110)
                .offset(x: 105, y: -95)
            Image(Dibujo.nubeBebe.imagen).resizable().scaledToFit()
                .frame(width: 290, height: 290)
                .offset(y: 20)
        }
        .frame(height: 380)
        .accessibilityHidden(true)
    }
}

/// Círculos, corazón y M. Está dibujado para un ancho de 390 y se escala al del iPhone.
struct FondoEntrada: View {
    var body: some View {
        Canvas { c, lienzo in
            c.scaleBy(x: lienzo.width / 390, y: lienzo.width / 390)
            for (radio, fuerza) in [(CGFloat(240), 0.08), (CGFloat(160), 0.1)] {
                c.fill(Path(ellipseIn: CGRect(x: 195 - radio, y: 200 - radio, width: radio * 2, height: radio * 2)),
                       with: .color(.white.opacity(fuerza)))
            }
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

            var corazon = Path()
            corazon.move(to: p(195, 92))
            corazon.addCurve(to: p(137, 105), control1: p(180, 61), control2: p(137, 72))
            corazon.addCurve(to: p(195, 170), control1: p(137, 130), control2: p(173, 152))
            corazon.addCurve(to: p(253, 105), control1: p(217, 152), control2: p(253, 130))
            corazon.addCurve(to: p(195, 92), control1: p(253, 72), control2: p(210, 61))
            corazon.closeSubpath()
            c.fill(corazon, with: .color(.white.opacity(0.9)))

            var m = Path()
            m.addLines([p(120, 300), p(120, 214), p(195, 281), p(270, 214), p(270, 300)])
            c.stroke(m, with: .color(.white), style: StrokeStyle(lineWidth: 38, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

private struct BotonEntrada<Contenido: View>: View {
    @ViewBuilder var contenido: Contenido

    var body: some View {
        contenido
            .font(.title3.weight(.heavy))
            .foregroundStyle(Color(hex: 0x3A2030))
            .frame(maxWidth: .infinity, minHeight: 60)
            .background {
                if Apariencia.compartida.esAcuarela {
                    Image(Pastel.rosa.pincel).resizable()
                } else {
                    RoundedRectangle(cornerRadius: 22).fill(.white)
                }
            }
            .contentShape(.rect(cornerRadius: 22))
    }
}

private struct CampoEntrada: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.body.weight(.semibold))
            .foregroundStyle(Color(hex: 0x3A2030))
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(.white.opacity(0.94), in: .rect(cornerRadius: 16))
            .overlay {
                if Apariencia.compartida.esAcuarela {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0x4A3540).opacity(0.12), lineWidth: 1.5)
                }
            }
            .environment(\.colorScheme, .light)   // el fondo es siempre claro
    }
}

// MARK: - Entrar con Face ID

/// Guarda el usuario y la contraseña en el llavero de este iPhone, detrás de Face ID (o Touch ID),
/// para volver a entrar cuando se cierra la sesión. No se pide al abrir la app: con la sesión iniciada se entra directo.
/// iOS solo los entrega si reconoce la cara, no salen a iCloud ni a los respaldos, y si cambian las caras registradas se pierden.
@Observable @MainActor
final class AccesoRapido {
    static let compartido = AccesoRapido()

    private struct Datos: Codable { let usuario, password: String }

    private static let bandera = "accesoRapido"

    private(set) var guardado = UserDefaults.standard.bool(forKey: AccesoRapido.bandera)

    private init() {}

    // MARK: Qué tiene este iPhone

    static var disponible: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    private static let biometria: LABiometryType = {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return c.biometryType
    }()

    static var nombre: String { biometria == .touchID ? "Touch ID" : "Face ID" }
    static var icono: String { biometria == .touchID ? "touchid" : "faceid" }

    // MARK: Llavero

    private static func base() -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "cl.nycko.michi.acceso",
         kSecAttrAccount as String: "entrada"]
    }

    func guardar(usuario: String, password: String) {
        borrar()
        guard let control = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, nil),
              let datos = try? JSONEncoder().encode(Datos(usuario: usuario, password: password)) else { return }
        var q = Self.base()
        q[kSecValueData as String] = datos
        q[kSecAttrAccessControl as String] = control
        marcar(SecItemAdd(q as CFDictionary, nil) == errSecSuccess)
    }

    func borrar() {
        SecItemDelete(Self.base() as CFDictionary)
        marcar(false)
    }

    /// Pide la cara y entrega los datos. nil = canceló o no la reconoció.
    func leer() async throws -> (usuario: String, password: String)? {
        let c = LAContext()
        c.localizedFallbackTitle = ""   // sin "Ingresar contraseña": para eso está el botón de la pantalla
        guard (try? await c.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Entrar a Michi")) == true else { return nil }
        var q = Self.base()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        q[kSecUseAuthenticationContext as String] = c   // ya reconoció la cara: no la pide otra vez
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
              let datos = try? JSONDecoder().decode(Datos.self, from: data) else {
            borrar()
            throw ErrorAPI.servidor("\(Self.nombre) cambió en este iPhone. Entra con tu contraseña para activarlo de nuevo.")
        }
        return (datos.usuario, datos.password)
    }

    private func marcar(_ valor: Bool) {
        guardado = valor
        UserDefaults.standard.set(valor, forKey: Self.bandera)
    }
}

#Preview("Entrada") {
    LoginView().environment(Modelo.demo())
}
