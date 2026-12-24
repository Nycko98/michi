import SwiftUI

// "Todos los días" y "Reportes" de Tomas (barras-dias.tsx y reportes.tsx de la web).

/// Una fila con el total de un día y su barra: verde si cumplió la meta, con la marca de la meta.
struct FilaDia: View {
    let etiqueta: String
    let ml: Int
    let tomas: Int
    let meta: Int
    let escala: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(etiqueta).font(.subheadline.weight(.semibold)).foregroundStyle(Color.michiTexto)
                Spacer()
                Text("\(ml) ml").font(.subheadline.weight(.heavy)).monospacedDigit().foregroundStyle(Color.michiTexto)
                Text("· \(tomas) \(tomas == 1 ? "toma" : "tomas")").font(.caption).foregroundStyle(Color.michiTenue)
            }
            GeometryReader { g in
                let ancho = g.size.width
                let fraccion = min(1, Double(ml) / Double(max(1, escala)))
                let marca = min(1, Double(meta) / Double(max(1, escala)))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.michiBorde.opacity(0.7))
                    Capsule().fill(ml >= meta ? Color.michiOk : Color.michiPrimario)
                        .frame(width: max(8, ancho * fraccion))
                    Rectangle().fill(Color.michiOk).frame(width: 2).offset(x: ancho * marca - 1)
                }
            }
            .frame(height: 10)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(etiqueta): \(ml) ml en \(tomas) tomas\(ml >= meta ? ", meta cumplida" : "")")
    }
}

/// Todos los días registrados, del más nuevo al más viejo. Tocar uno lo abre en Tomas.
struct TodosLosDiasView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let elegir: (String) -> Void

    var body: some View {
        List {
            if let b = modelo.bebe {
                let porDia = Dia.porDia(modelo.tomas, zona: b.zona)
                let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: b.zona) : modelo.hoy
                let dias = porDia.keys.sorted(by: >)
                let escala = max(b.metaMl, porDia.values.map { Dia.total($0) }.max() ?? 0)
                Section {
                    ForEach(dias, id: \.self) { d in
                        Button {
                            elegir(d)
                            cerrar()
                        } label: {
                            FilaDia(etiqueta: Dia.etiquetaDia(d, hoy: hoy), ml: Dia.total(porDia[d] ?? []),
                                    tomas: porDia[d]?.count ?? 0, meta: b.metaMl, escala: escala)
                        }
                    }
                } footer: {
                    Text("\(dias.count) \(dias.count == 1 ? "día registrado" : "días registrados"). La línea verde es la meta de \(b.metaMl) ml.")
                }
                .listRowBackground(Rectangle().fill(.ultraThinMaterial))
            }
        }
        .scrollContentBackground(.hidden)
        .background(FondoMichi())
        .navigationTitle("Todos los días")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/// Reportes por semana o por mes de vida, con los números del periodo, sus barras y "Compartir".
struct ReportesView: View {
    @Environment(Modelo.self) private var modelo
    @State private var modo: Modo = .semana
    @State private var offset = 0

    enum Modo: String, CaseIterable { case semana = "Semana", mes = "Mes de vida" }

    var body: some View {
        List {
            if let b = modelo.bebe {
                let porDia = Dia.porDia(modelo.tomas, zona: b.zona)
                let hoy = modelo.hoy.isEmpty ? Dia.clave(.now, zona: b.zona) : modelo.hoy
                let periodo = (modo == .mes && b.nacimiento != nil)
                    ? Periodo.mesDeVida(hoy: hoy, nacimiento: b.nacimiento!, offset: offset)
                    : Periodo.semana(hoy: hoy, offset: offset)
                let r = Reporte.de(periodo, porDia: porDia, meta: b.metaMl, hasta: hoy)
                let pasados = periodo.dias.filter { $0 < hoy }.reversed()
                let escala = max(b.metaMl, pasados.map { Dia.total(porDia[$0] ?? []) }.max() ?? 0)

                Section {
                    Picker("Periodo", selection: $modo) {
                        ForEach(Modo.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(b.nacimiento == nil)
                    .onChange(of: modo) { offset = 0 }

                    HStack {
                        Button { offset -= 1 } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Periodo anterior")
                        Spacer()
                        Text(periodo.titulo)
                            .font(.subheadline.weight(.bold))
                            .multilineTextAlignment(.center)
                        Spacer()
                        Button { offset = min(0, offset + 1) } label: { Image(systemName: "chevron.right") }
                            .disabled(offset >= 0)
                            .accessibilityLabel("Periodo siguiente")
                    }
                    .buttonStyle(.borderless)
                    .font(.headline)
                    .foregroundStyle(Color.michiPrimario)
                }
                .listRowBackground(Color.clear)

                if r.diasConRegistro > 0 {
                    Section {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                            TarjetaDato(titulo: "Promedio", valor: "\(r.promedio) ml", detalle: "por día")
                            TarjetaDato(titulo: "Con meta", valor: "\(r.diasConMeta) de \(r.diasConRegistro)", detalle: "días con \(b.metaMl) ml", destacado: true)
                            TarjetaDato(titulo: "Total", valor: "\(r.total.formatted(.number.locale(Locale(identifier: "es_CL")))) ml", detalle: "del periodo")
                            TarjetaDato(titulo: "Tomas", valor: "\(r.tomas)", detalle: "\(r.mlPorToma) ml c/u en promedio")
                            if let mx = r.max {
                                TarjetaDato(titulo: "Día más alto", valor: "\(mx.ml) ml", detalle: Dia.etiquetaCorta(mx.dia))
                            }
                            if let mn = r.min {
                                TarjetaDato(titulo: "Día más bajo", valor: "\(mn.ml) ml", detalle: Dia.etiquetaCorta(mn.dia))
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    Section {
                        ForEach(Array(pasados), id: \.self) { d in
                            FilaDia(etiqueta: Dia.etiquetaDia(d, hoy: hoy), ml: Dia.total(porDia[d] ?? []),
                                    tomas: porDia[d]?.count ?? 0, meta: b.metaMl, escala: escala)
                        }
                    } footer: {
                        if periodo.dias.contains(hoy) { Text("No incluye hoy, porque el día aún no termina.") }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))

                    Section {
                        ShareLink(item: texto(periodo, r, porDia: porDia, hoy: hoy, bebe: b)) {
                            Label("Compartir reporte", systemImage: "square.and.arrow.up")
                                .foregroundStyle(Color.michiPrimario)
                        }
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                } else {
                    Section {
                        Text("Sin tomas anotadas en este periodo.").foregroundStyle(Color.michiTenue)
                    }
                    .listRowBackground(Rectangle().fill(.ultraThinMaterial))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(FondoMichi())
        .navigationTitle("Reportes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .animation(.spring(duration: 0.3, bounce: 0), value: offset)
        .sensoryFeedback(.selection, trigger: offset)
    }

    /// El mismo texto que copia la web, para mandarlo por WhatsApp o guardarlo.
    private func texto(_ p: Periodo, _ r: Reporte, porDia: [String: [Toma]], hoy: String, bebe: Bebe) -> String {
        var lineas = ["Tomas de \(bebe.nombre) — \(p.titulo)"]
        lineas.append(r.diasConRegistro > 0
            ? "Promedio diario: \(r.promedio) ml · Días con meta (\(bebe.metaMl) ml): \(r.diasConMeta) de \(r.diasConRegistro) · Total: \(r.total) ml · Tomas: \(r.tomas) (\(r.mlPorToma) ml promedio)"
            : "Sin tomas anotadas.")
        for d in p.dias where d < hoy {
            if let t = porDia[d], !t.isEmpty {
                lineas.append("\(Dia.etiquetaCorta(d)): \(Dia.total(t)) ml (\(t.count) tomas)")
            }
        }
        return lineas.joined(separator: "\n")
    }
}
