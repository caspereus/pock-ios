//
//  PinStore.swift
//  Pock
//

import CryptoKit
import Foundation
import Security

enum PinStore {
    static let length = 4

    private static let service = "com.pock.lock"
    private static let account = "pin"

    static var hasPIN: Bool {
        load() != nil
    }

    static func isValid(_ pin: String) -> Bool {
        pin.count == length && pin.allSatisfy(\.isNumber)
    }

    @discardableResult
    static func save(_ pin: String) -> Bool {
        guard isValid(pin) else { return false }

        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { buffer in
            guard let pointer = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, 16, pointer)
        }
        guard status == errSecSuccess else { return false }

        let record = Record(salt: salt, hash: hash(pin, salt: salt))
        guard let data = try? JSONEncoder().encode(record) else { return false }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else { return false }

        var newItem = query
        attributes.forEach { newItem[$0.key] = $0.value }
        return SecItemAdd(newItem as CFDictionary, nil) == errSecSuccess
    }

    static func verify(_ pin: String) -> Bool {
        guard isValid(pin), let record = load() else { return false }
        return hash(pin, salt: record.salt) == record.hash
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    private static func hash(_ pin: String, salt: Data) -> Data {
        var data = salt
        data.append(Data(pin.utf8))
        return Data(SHA256.hash(data: data))
    }

    private static func load() -> Record? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(Record.self, from: data)
    }

    private struct Record: Codable {
        var salt: Data
        var hash: Data
    }
}
