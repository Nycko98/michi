import LocalAuthentication
import SwiftUI

/// Entrada con usuario y contraseña, cuando no hay sesión en este iPhone.
struct LoginView: View {
    private enum Campo { case usuario, password }

    @Environment(Modelo.self) private var modelo
    @FocusState private var campo: Campo?
    @State private var usuario = ""
    @State private var password = ""
    @State private var cargando = false
    @State private var error: String?

    var body: some View {
        // Con el teclado abierto el formulario sube, así que el dibujo se aclara para no estorbar.
        PantallaEntrada(dibujo: campo == nil ? 1 : 0.12) {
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
            }
            if let error {
                Text(error)
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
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

    private var incompleto: Bool { cargando || usuario.isEmpty || password.isEmpty }

    private func entrar() async {
        guard !incompleto else { return }
        campo = nil
        error = nil
        cargando = true
        defer { cargando = false }
        do {
            try await modelo.entrar(usuario: usuario.trimmingCharacters(in: .whitespaces), password: password)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// Lo que se ve con la sesión abierta pero la app bloqueada.
private struct PantallaCandado: View {
    var body: some View {
        PantallaEntrada {
            Button { Task { await Candado.compartido.pedir() } } label: {
                BotonEntrada { Label("Entrar con \(Candado.nombre)", systemImage: Candado.icono) }
            }
            .buttonStyle(EstiloPresion())
        }
    }
}

// MARK: - Piezas

/// Fondo del color del tema con la M y el corazón, el nombre y abajo lo que haga falta para entrar.
private struct PantallaEntrada<Contenido: View>: View {
    var dibujo: Double = 1
    @ViewBuilder var contenido: Contenido

    var body: some View {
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
            .background(.white, in: .rect(cornerRadius: 22))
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
            .environment(\.colorScheme, .light)   // el fondo es siempre claro
    }
}

// MARK: - Candado

/// Pide Face ID (o Touch ID, o el código del iPhone) al abrir la app. Es solo de este iPhone:
/// no cambia la sesión ni el servidor. Viene apagado y se activa en Ajustes.
@Observable @MainActor
final class Candado {
    static let compartido = Candado()

    /// Tiempo fuera de la app que se perdona sin volver a pedirlo.
    private static let gracia: TimeInterval = 60

    private(set) var activado = UserDefaults.standard.bool(forKey: "candado")
    /// Al abrir la app, tapa el contenido hasta que exista la ventana del candado.
    var tapar: Bool { corresponde && !preparado }

    private var preparado = false
    @ObservationIgnored private var ventana: UIWindow?
    @ObservationIgnored private var salida: Date?
    @ObservationIgnored private var pidiendo = false
    /// Cancelar Face ID también cuenta como "volver a la app". Sin esto, se pediría de nuevo sin parar.
    @ObservationIgnored private var vieneDeFondo = true

    private init() {}

    private static let biometria: LABiometryType = {
        let c = LAContext()
        _ = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return c.biometryType
    }()

    static var nombre: String {
        switch biometria {
        case .faceID: "Face ID"
        case .touchID: "Touch ID"
        default: "el código"
        }
    }

    static var icono: String {
        switch biometria {
        case .faceID: "faceid"
        case .touchID: "touchid"
        default: "lock.fill"
        }
    }

    private var corresponde: Bool { activado && Llavero.token != nil }

    // MARK: Momentos de la app

    func alAbrir() {
        // Sin sesión o sin candado no hay nada que tapar (tampoco después de entrar con usuario).
        guard tapar else { preparado = true; return }
        mostrar()
        if UIApplication.shared.applicationState == .active { alVolver() }
    }

    /// Se bloquea al salir, así el contenido tampoco se ve en el selector de apps.
    func alFondo() {
        vieneDeFondo = true
        guard corresponde, ventana == nil else { return }
        salida = .now
        mostrar()
    }

    func alVolver() {
        if tapar { mostrar() }
        guard ventana != nil, vieneDeFondo else { return }
        vieneDeFondo = false
        if let salida, Date.now.timeIntervalSince(salida) < Self.gracia {
            ocultar()
        } else {
            Task { await pedir() }
        }
    }

    // MARK: Acciones

    func pedir() async {
        guard ventana != nil else { return }
        if await comprobar("Abrir Michi") { ocultar() }
    }

    /// Prenderlo o apagarlo también pide comprobar quién es.
    func cambiar(_ nuevo: Bool) async {
        guard nuevo != activado, await comprobar(nuevo ? "Activar el bloqueo de Michi" : "Quitar el bloqueo de Michi") else { return }
        preparado = true
        activado = nuevo
        UserDefaults.standard.set(nuevo, forKey: "candado")
    }

    private func comprobar(_ motivo: String) async -> Bool {
        guard !pidiendo else { return false }
        pidiendo = true
        defer { pidiendo = false }
        let c = LAContext()
        // Un iPhone sin código no tiene cómo comprobar nada.
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return true }
        return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: motivo)) ?? false
    }

    // MARK: Ventana

    /// Va en una ventana propia porque una capa normal quedaría debajo de las hojas abiertas.
    private func mostrar() {
        guard ventana == nil,
              let escena = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        escena.windows.forEach { $0.endEditing(true) }
        let v = UIWindow(windowScene: escena)
        v.windowLevel = .alert + 1
        v.rootViewController = UIHostingController(rootView: PantallaCandado())
        v.isHidden = false
        ventana = v
        preparado = true
    }

    private func ocultar() {
        guard let v = ventana else { return }
        ventana = nil
        salida = nil
        UIView.animate(withDuration: 0.25) { v.alpha = 0 } completion: { _ in v.isHidden = true }
    }
}

#Preview("Entrada") {
    LoginView().environment(Modelo.demo())
}

#Preview("Candado") {
    PantallaCandado()
}
