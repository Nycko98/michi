//
//  RepositorioDePrueba.swift
//  Michi
//
//  Created by Nicolás Figueroa Tapia on 16-12-26.
//

import Foundation

/// Repositorio falso para los #Preview: no toca la red y responde al tiro.
final class RepositorioDePrueba: RepositorioMichi {
    static let bebe = Bebe(
        id: "bebe-prueba", nombre: "Michi", metaMl: 600, zonaHoraria: "America/Santiago",
        miembros: [Miembro(id: "u1", nombre: "Nico"), Miembro(id: "u2", nombre: "Fernanda")]
    )

    var guardadas: [Toma]

    init() {
        let ahora = Date.now
        guardadas = [
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-100 * 60), ml: 90, aprox: false, registradoPor: "u2"),
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-4 * 3600), ml: 120, aprox: false, registradoPor: "u1"),
            Toma(id: UUID().uuidString.lowercased(), tomadaEn: ahora.addingTimeInterval(-7 * 3600), ml: 100, aprox: true, registradoPor: "u2"),
        ]
    }

    func login(usuario: String, password: String) async throws {}
    func logout() async {}
    func bebe() async throws -> Bebe? { Self.bebe }
    func tomas(bebeId: String) async throws -> [Toma] { guardadas }

    func guardarToma(bebeId: String, id: String, en: Date, ml: Int, aprox: Bool, nueva: Bool) async throws -> Toma {
        let toma = Toma(id: id, tomadaEn: en, ml: ml, aprox: aprox, registradoPor: "u1")
        guardadas.removeAll { $0.id == id }
        guardadas.append(toma)
        return toma
    }

    func borrarToma(bebeId: String, id: String) async throws {
        guardadas.removeAll { $0.id == id }
    }
}

extension Modelo {
    /// Un Modelo ya cargado con datos de prueba, listo para usar en los #Preview.
    static func demo() -> Modelo {
        let repo = RepositorioDePrueba()
        let modelo = Modelo(repo: repo)
        modelo.bebe = RepositorioDePrueba.bebe
        modelo.tomas = repo.guardadas
        modelo.estado = .listo
        return modelo
    }
}
