import Foundation

enum ErrorAPI: LocalizedError {
    case sesionExpirada
    case servidor(String)

    var errorDescription: String? {
        switch self {
        case .sesionExpirada: return "Tu sesión expiró. Vuelve a entrar."
        case .servidor(let m): return m
        }
    }
}

/// Cliente del backend en Vercel (las mismas rutas /api que usa la web), con token Bearer.
struct API {
    static let compartida = API()

    private let sesion: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c)
    }()

    let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    // Se usan en cada fecha que llega del servidor: se crean una sola vez.
    private static let isoConFraccion: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoSimple = ISO8601DateFormatter()

    var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let s = try dec.singleValueContainer().decode(String.self)
            if let f = Self.isoConFraccion.date(from: s) ?? Self.isoSimple.date(from: s) { return f }
            throw DecodingError.dataCorruptedError(in: try dec.singleValueContainer(), debugDescription: "Fecha inválida: \(s)")
        }
        return d
    }

    func pedir(_ ruta: String, metodo: String = "GET", cuerpo: [String: Any?]? = nil) async throws -> Data {
        var req = URLRequest(url: URL(string: ruta, relativeTo: Config.baseURL)!)
        req.httpMethod = metodo
        req.setValue(Config.userAgent, forHTTPHeaderField: "User-Agent")
        if let t = Llavero.token { req.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        if let cuerpo {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: cuerpo.compactMapValues { $0 })
        }
        let (data, resp) = try await sesion.data(for: req)
        let codigo = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if codigo == 401, ruta != "/api/auth/login" { throw ErrorAPI.sesionExpirada }
        guard (200..<300).contains(codigo) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw ErrorAPI.servidor(msg ?? "Algo falló. Intenta de nuevo.")
        }
        return data
    }

    // MARK: Sesión

    func login(usuario: String, password: String) async throws {
        let data = try await pedir("/api/auth/login", metodo: "POST",
                                   cuerpo: ["usuario": usuario, "password": password, "cliente": "nativo"])
        guard let token = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["token"] as? String else {
            throw ErrorAPI.servidor("No se recibió la sesión.")
        }
        Llavero.guardar(token)
    }

    func logout() async {
        _ = try? await pedir("/api/auth/logout", metodo: "POST", cuerpo: [:])
        Llavero.borrar()
    }

    func yo() async throws -> Yo {
        try decoder.decode(Yo.self, from: try await pedir("/api/auth/yo"))
    }

    // MARK: Datos

    func bebe() async throws -> Bebe? {
        let data = try await pedir("/api/datos/bebe")
        if String(data: data, encoding: .utf8) == "null" { return nil }
        return try decoder.decode(Bebe.self, from: data)
    }

    func bebes() async throws -> [Bebe] {
        try decoder.decode([Bebe].self, from: try await pedir("/api/datos/bebes"))
    }

    @discardableResult
    func crearBebe(nombre: String, nacimiento: String?, zona: String?) async throws -> Bebe {
        let data = try await pedir("/api/datos/bebes", metodo: "POST", cuerpo: [
            "nombre": nombre, "nacimiento": nacimiento, "zona": zona,
        ])
        return try decoder.decode(Bebe.self, from: data)
    }

    func tomas(bebeId: String) async throws -> [Toma] {
        try decoder.decode([Toma].self, from: try await pedir("/api/datos/tomas?bebe=\(bebeId)"))
    }

    @discardableResult
    func guardarToma(bebeId: String, id: String, en: Date, ml: Int, aprox: Bool = false, nueva: Bool) async throws -> Toma {
        let data = try await pedir("/api/datos/tomas", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "tomadaEn": iso.string(from: en), "ml": ml, "aprox": aprox, "nueva": nueva,
        ])
        return try decoder.decode(Toma.self, from: data)
    }

    func borrarToma(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/tomas?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }
    
    // MARK: Pañales
    
    func panales(bebeId: String) async throws -> [Panal] {
        try decoder.decode([Panal].self, from: try await pedir("/api/datos/panales?bebe=\(bebeId)"))
    }
    
    @discardableResult
    func guardarPanal(bebeId: String, panal: Panal, nueva: Bool) async throws -> Panal {
        let data = try await pedir("/api/datos/panales", metodo: "POST", cuerpo: [
            "bebeId": bebeId,
            "id": panal.id,
            "cambiadoEn": iso.string(from: panal.cambiadoEn),
            "tipo": panal.tipo.rawValue,
            "consistencia": panal.consistencia?.rawValue,
            "color": panal.color?.rawValue,
            "mucosidad": panal.mucosidad,
            "nueva": nueva,
        ])
        return try decoder.decode(Panal.self, from: data)
    }
    
    func borrarPanal(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/panales?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }
    
    // MARK: Sueño
    
    func suenos(bebeId: String) async throws -> [Sueno] {
        try decoder.decode([Sueno].self, from: try await pedir("/api/datos/suenos?bebe=\(bebeId)"))
    }
    
    @discardableResult
    func marcarSueno(bebeId: String, accion: String, en: Date) async throws -> Sueno {
        let data = try await pedir("/api/datos/suenos", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "accion": accion, "en": iso.string(from: en),
        ])
        return try decoder.decode(Sueno.self, from: data)
    }
    
    @discardableResult
    func guardarSueno(bebeId: String, id: String?, inicio: Date, fin: Date?) async throws -> Sueno {
        let data = try await pedir("/api/datos/suenos", metodo: "POST", cuerpo: [
            "bebeId": bebeId,
            "accion": "guardar",
            "id": id,
            "inicio": iso.string(from: inicio),
            "fin": fin.map { iso.string(from: $0) as Any } ?? NSNull(),
        ])
        return try decoder.decode(Sueno.self, from: data)
    }
    
    func borrarSueno(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/suenos?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }
    
    // MARK: Suplementos

    func suplementos(bebeId: String) async throws -> [Suplemento] {
        try decoder.decode([Suplemento].self, from: try await pedir("/api/datos/suplementos?bebe=\(bebeId)"))
    }

    func darDosis(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/suplementos", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "accion": "dar",
        ])
    }

    func deshacerDosis(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/suplementos", metodo: "POST", cuerpo: [
            "bebeId": bebeId, "id": id, "accion": "deshacer",
        ])
    }
    
    func guardarSuplemento(bebeId: String, id: String?, nombre: String, dosis: String,
                           horaAviso: String, horaLimite: String, activo: Bool) async throws {
        _ = try await pedir("/api/datos/suplementos", metodo: "PUT", cuerpo: [
            "bebeId": bebeId, "id": id, "nombre": nombre, "dosis": dosis,
            "horaAviso": horaAviso, "horaLimite": horaLimite, "activo": activo,
        ])
    }

    func borrarSuplemento(bebeId: String, id: String) async throws {
        _ = try await pedir("/api/datos/suplementos?bebe=\(bebeId)&id=\(id)", metodo: "DELETE")
    }

    // MARK: Ajustes

    func guardarMeta(bebeId: String, metaMl: Int) async throws {
        _ = try await pedir("/api/datos/bebe", metodo: "PATCH", cuerpo: [
            "bebeId": bebeId, "metaMl": metaMl,
        ])
    }
}
