import Foundation
import Security

/// Token de sesión en el Keychain, en un grupo compartido con el widget.
enum Llavero {
    private static let servicio = "cl.nycko.michi.sesion"
    private static let cuenta = "token"

    private static var grupo: String? {
        guard let prefijo = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
              !prefijo.isEmpty, !prefijo.hasPrefix("$(") else { return nil }
        return prefijo + "cl.nycko.michi.compartido"
    }

    private static func base() -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: cuenta,
        ]
        if let grupo { q[kSecAttrAccessGroup as String] = grupo }
        return q
    }

    static var token: String? {
        var q = base()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func guardar(_ token: String) {
        borrar()
        var q = base()
        q[kSecValueData as String] = Data(token.utf8)
        // Disponible tras el primer desbloqueo, para que el widget pueda leerlo en segundo plano.
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(q as CFDictionary, nil)
    }

    static func borrar() {
        SecItemDelete(base() as CFDictionary)
    }
}
