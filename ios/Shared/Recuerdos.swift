import Foundation

// Hitos y diario. Espejo de lechitas/src/domain/toma.ts y sus rutas /api/datos/hitos y /api/datos/diario.

struct Hito: Decodable, Identifiable, Hashable {
    let id: String
    let fecha: String       // "AAAA-MM-DD"
    let titulo: String
    let nota: String?
    let registradoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, fecha, titulo, nota
        case registradoPor = "registrado_por"
    }

    /// Hitos típicos y entre qué meses suelen pasar. Los mismos de la web.
    private static let tipicos: [(desde: Int, hasta: Int, titulo: String)] = [
        (0, 3, "Primera sonrisa"), (0, 4, "Sigue objetos con la mirada"), (1, 4, "Primeros gorjeos"),
        (1, 4, "Levanta la cabeza boca abajo"), (2, 5, "Primera carcajada"), (2, 5, "Descubre sus manos"),
        (3, 7, "Se da vuelta sola"), (3, 7, "Agarra un juguete"), (4, 8, "Reconoce su nombre"),
        (4, 9, "Se sienta con apoyo"), (5, 8, "Primera papilla"), (5, 12, "Primer diente"),
        (6, 10, "Se sienta sola"), (6, 11, "Gatea"), (6, 11, "Balbucea ma-ma / pa-pa"),
        (8, 13, "Se para con apoyo"), (8, 13, "Aplaude"), (8, 14, "Dice chao con la mano"),
        (9, 16, "Primera palabra"), (9, 18, "Primeros pasos"),
    ]

    /// Hasta 6 hitos típicos para su edad que todavía no están anotados.
    static func sugeridos(meses: Int, ya: [Hito]) -> [String] {
        let anotados = Set(ya.map { $0.titulo.lowercased() })
        let deSuEdad = tipicos.filter { meses >= $0.desde - 1 && meses <= $0.hasta && !anotados.contains($0.titulo.lowercased()) }
        return deSuEdad.prefix(6).map(\.titulo)
    }
}

/// Una entrada del diario: qué pasó y, sobre todo, qué funcionó.
struct EntradaDiario: Decodable, Identifiable, Hashable {
    let id: String
    let fecha: String
    let hora: String?       // "HH:MM"
    let etiquetas: [String]?
    let quePaso: String
    let queFunciono: String?
    let registradoPor: String?

    enum CodingKeys: String, CodingKey {
        case id, fecha, hora, etiquetas
        case quePaso = "que_paso"
        case queFunciono = "que_funciono"
        case registradoPor = "registrado_por"
    }

    var temas: [TemaDiario] { TemaDiario.allCases.filter { (etiquetas ?? []).contains($0.rawValue) } }
}

enum TemaDiario: String, CaseIterable, Identifiable {
    case llanto, colicos, gases, sueno, alimentacion, piel, fiebre, animo, otro

    var id: String { rawValue }

    var texto: String {
        switch self {
        case .llanto: "Llanto"
        case .colicos: "Cólicos"
        case .gases: "Gases"
        case .sueno: "Sueño"
        case .alimentacion: "Alimentación"
        case .piel: "Piel"
        case .fiebre: "Fiebre"
        case .animo: "Ánimo"
        case .otro: "Otro"
        }
    }
}

extension Dia {
    /// Meses cumplidos en una fecha.
    static func meses(nacimiento: String, en clave: String) -> Int {
        let n = nacimiento.split(separator: "-").compactMap { Int($0) }
        let f = clave.split(separator: "-").compactMap { Int($0) }
        guard n.count == 3, f.count == 3 else { return 0 }
        return (f[0] - n[0]) * 12 + (f[1] - n[1]) - (f[2] < n[2] ? 1 : 0)
    }
}

protocol RepositorioRecuerdos {
    func hitos(bebeId: String) async throws -> [Hito]
    func guardarHito(bebeId: String, id: String?, fecha: String, titulo: String, nota: String) async throws
    func borrarHito(bebeId: String, id: String) async throws
    func diario(bebeId: String) async throws -> [EntradaDiario]
    func guardarDiario(bebeId: String, id: String?, fecha: String, hora: String?, etiquetas: [String],
                       quePaso: String, queFunciono: String) async throws
    func borrarDiario(bebeId: String, id: String) async throws
}

extension API: RepositorioRecuerdos {
    func hitos(bebeId: String) async throws -> [Hito] {
        try decoder.decode([Hito].self, from: try await pedir("/api/datos/hitos?bebe=\(bebeId)"))
    }

    func guardarHito(bebeId: String, id: String?, fecha: String, titulo: String, nota: String) async throws {
        _ = try await pedir("/api/datos/hitos", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "fecha": fecha, "titulo": titulo, "nota": nota,
        ])
    }

    func borrarHito(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/hitos?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }

    func diario(bebeId: String) async throws -> [EntradaDiario] {
        try decoder.decode([EntradaDiario].self, from: try await pedir("/api/datos/diario?bebe=\(bebeId)"))
    }

    func guardarDiario(bebeId: String, id: String?, fecha: String, hora: String?, etiquetas: [String],
                       quePaso: String, queFunciono: String) async throws {
        _ = try await pedir("/api/datos/diario", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "fecha": fecha, "hora": hora, "etiquetas": etiquetas,
            "quePaso": quePaso, "queFunciono": queFunciono,
        ])
    }

    func borrarDiario(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/diario?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }
}
