import SwiftUI

struct AjustesView: View {
    private let apariencia = Apariencia.compartida
    @Environment(Modelo.self) private var modelo
    @State private var meta = 600
    @State private var guardando = false
    @State private var confirmarSalida = false
    @State private var editandoSuplemento: Suplemento?
    @State private var nuevoSuplemento = false
    @State private var nuevoBebe = false

    var body: some View {
        List {
            seccionBebes
            if let bebe = modelo.bebe {
                Section {
                    Stepper(value: $meta, in: 100...3000, step: 10) {
                        HStack {
                            Text("Meta diaria")
                            Spacer()
                            Text("\(meta) ml")
                                .monospacedDigit()
                                .foregroundStyle(Color.michiTenue)
                                .contentTransition(.numericText())
                        }
                    }
                    if meta != bebe.metaMl {
                        Button("Guardar meta de \(meta) ml") { Task { await guardarMeta() } }
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.michiPrimario)
                            .disabled(guardando)
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 14) {
                        Encabezado(titulo: "Ajustes", subtitulo: "Meta y suplementos cambian para toda la familia", dibujo: .movil, mancha: .cielo) { EmptyView() }
                        Text(bebe.nombre)
                    }
                    .encabezadoLista()
                } footer: {
                    Text("La usan Hoy, Tomas y el widget.")
                }
                .listRowBackground(Color.michiTarjeta)

                Section {
                    if modelo.suplementos.isEmpty {
                        Text("No hay suplementos.").foregroundStyle(Color.michiTenue)
                    }
                    ForEach(modelo.suplementos) { s in
                        Button { editandoSuplemento = s } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.dosis.isEmpty ? s.nombre : "\(s.nombre) · \(s.dosis)")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color.michiTexto)
                                    Text(s.activo ? "Aviso \(s.horario)" : "Pausado")
                                        .font(.caption)
                                        .foregroundStyle(Color.michiTenue)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    Button { nuevoSuplemento = true } label: {
                        Label("Agregar suplemento", systemImage: "plus")
                            .foregroundStyle(Color.michiPrimario)
                    }
                } header: {
                    Text("Suplementos")
                }
                .listRowBackground(Color.michiTarjeta)
            }

            Section {
                Picker(selection: Binding(get: { apariencia.anotarConTeclado },
                                          set: { apariencia.anotarConTeclado = $0 })) {
                    Text("Mamadera").tag(false)
                    Text("Calculadora").tag(true)
                } label: {
                    Label("Abrir con", systemImage: "square.and.pencil")
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Al anotar una toma")
            } footer: {
                Text("Con cuál se abre primero. En el momento igual puedes cambiar con el botón de arriba.")
            }
            .listRowBackground(Color.michiTarjeta)

            seccionApariencia

            Section {
                if let bebe = modelo.bebe {
                    ForEach(bebe.miembros, id: \.id) { m in
                        HStack {
                            Label(m.nombre, systemImage: "person.fill").foregroundStyle(Color.michiTexto)
                            Spacer()
                            if let yo = modelo.miId {
                                Text(m.id == yo ? "Este iPhone" : "En la familia")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.michiTenue)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if AccesoRapido.compartido.guardado {
                    // Aquí solo se puede apagar: para activarlo hace falta la contraseña, así que se hace al entrar.
                    Toggle(isOn: Binding(get: { AccesoRapido.compartido.guardado },
                                         set: { if !$0 { AccesoRapido.compartido.borrar() } })) {
                        Label("Iniciar sesión con \(AccesoRapido.nombre)", systemImage: AccesoRapido.icono)
                            .foregroundStyle(Color.michiTexto)
                    }
                    .tint(.michiPrimario)
                }
                Button("Cerrar sesión", role: .destructive) { confirmarSalida = true }
                Text("Michi \(version)").font(.footnote).foregroundStyle(Color.michiTenue)
            } header: {
                Text("Familia y cuenta")
            } footer: {
                if AccesoRapido.compartido.guardado {
                    Text("\(AccesoRapido.nombre) se usa solo si cierras la sesión, no cada vez que abres Michi.")
                } else if AccesoRapido.disponible {
                    Text("Para iniciar sesión con \(AccesoRapido.nombre), actívalo la próxima vez que entres con tu contraseña.")
                }
            }
            .listRowBackground(Color.michiTarjeta)
        }
        .scrollContentBackground(.hidden)
        .background(FondoMichi())
        .toolbar(.hidden, for: .navigationBar)
        .margenesComoHoy()
        .task { await modelo.cargarMiId() }
        .sensoryFeedback(.selection, trigger: apariencia.tema)
        .onAppear { meta = modelo.bebe?.metaMl ?? 600 }
        .sensoryFeedback(.selection, trigger: meta)
        .animation(.spring(duration: 0.3, bounce: 0), value: meta != modelo.bebe?.metaMl)
        .sheet(item: $editandoSuplemento) { s in
            EditorSuplemento(suplemento: s)
        }
        .sheet(isPresented: $nuevoSuplemento) {
            EditorSuplemento(suplemento: nil)
        }
        .sheet(isPresented: $nuevoBebe) { HojaNuevoBebe() }
        .confirmationDialog("¿Cerrar sesión en este iPhone?", isPresented: $confirmarSalida, titleVisibility: .visible) {
            Button("Cerrar sesión", role: .destructive) { Task { await modelo.salir() } }
        } message: {
            Text("Los datos quedan guardados. Para volver, entras con \(AccesoRapido.compartido.guardado ? AccesoRapido.nombre : "tu usuario y contraseña").")
        }
    }

    @ViewBuilder private var seccionBebes: some View {
        Section {
            ForEach(modelo.bebes) { b in
                Button { Task { await modelo.cambiarBebe(b) } } label: {
                    HStack {
                        Text(b.nombre).foregroundStyle(Color.michiTexto)
                        Spacer()
                        if b.id == modelo.bebe?.id {
                            Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(Color.michiPrimario)
                        }
                    }
                    .contentShape(Rectangle())
                }
            }
            Button { nuevoBebe = true } label: {
                Label("Agregar bebé", systemImage: "plus.circle.fill").foregroundStyle(Color.michiPrimario)
            }
        } header: {
            Text("Bebés")
        } footer: {
            Text("El bebé marcado es con el que abre la app en este iPhone.")
        }
        .listRowBackground(Color.michiTarjeta)
    }

    private var seccionApariencia: some View {
        Section {
            HStack(spacing: 0) {
                ForEach(TemaMichi.allCases) { t in
                    Button { apariencia.tema = t } label: {
                        ZStack {
                            if t == .acuarela {
                                Circle().fill(Pastel.rosa.fondo).frame(width: 38, height: 38)
                                DibujoAcuarela(.bebe, tamano: 34)
                            } else {
                                Circle().fill(t.paleta.primario).frame(width: 38, height: 38)
                            }
                            if apariencia.tema == t {
                                Circle().strokeBorder(Color.michiTexto, lineWidth: 2).frame(width: 46, height: 46)
                                Image(systemName: "checkmark").font(.subheadline.weight(.black)).foregroundStyle(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(EstiloPresion())
                    .accessibilityLabel(t.nombre)
                    .accessibilityAddTraits(apariencia.tema == t ? .isSelected : [])
                }
            }
            Picker("Modo", selection: Binding(get: { apariencia.modo }, set: { apariencia.modo = $0 })) {
                ForEach(ModoMichi.allCases) { Text($0.nombre).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Apariencia")
        } footer: {
            Text("Solo en este iPhone. Sueño siempre se ve de noche mientras duerme.")
        }
        .listRowBackground(Color.michiTarjeta)
        .listRowSeparator(.hidden)
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
    }

    private func guardarMeta() async {
        guardando = true
        defer { guardando = false }
        do {
            try await modelo.cambiarMeta(meta)
        } catch {
            modelo.aviso = .init(texto: error.localizedDescription, esError: true)
        }
    }
}

#Preview {
    NavigationStack { AjustesView() }.environment(Modelo.demo())
}

/// Crear un bebé nuevo. La acción principal va fija abajo (regla de diseño).
struct HojaNuevoBebe: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    @State private var conFecha = false
    @State private var fecha = Date()
    @State private var guardando = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Nombre del bebé", text: $nombre)
                        .textInputAutocapitalization(.words)
                        .padding()
                        .fondoSolido(en: .rect(cornerRadius: 14))
                    Toggle("Fecha de nacimiento", isOn: $conFecha.animation())
                    if conFecha {
                        DatePicker("Nacimiento", selection: $fecha, in: ...Date(), displayedComponents: .date)
                            .datePickerStyle(.graphical)
                    }
                    if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                }
                .padding()
            }
            .navigationTitle("Nuevo bebé")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task { await crear() }
                } label: {
                    Text(guardando ? "Creando\u{2026}" : "Crear bebé").frame(maxWidth: .infinity)
                }
                .botonPrincipal()
                .disabled(nombre.trimmingCharacters(in: .whitespaces).isEmpty || guardando)
                .padding()
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func crear() async {
        guardando = true; error = nil
        do {
            let iso = conFecha ? Self.fmt.string(from: fecha) : nil
            try await modelo.crearBebe(nombre: nombre, nacimiento: iso)
            cerrar()
        } catch {
            self.error = "No se pudo crear. Intenta de nuevo."
        }
        guardando = false
    }

    static let fmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()
}
