//
//  OwpenGramServer.swift
//  OwpenGram
//
//  Server configuration model for OwpenGram custom servers
//

import Foundation

/// Represents an OwpenGram server configuration
public struct OwpenGramServer: Codable, Equatable, Identifiable {
    public let id: String
    public var name: String
    public var host: String
    public var port: Int
    public var description: String
    public var rsaPublicKey: String
    public var rsaKeyFingerprint: String
    public var logoPath: String?
    public var isOfficial: Bool
    public var isTelegram: Bool
    public var multiDc: Bool
    public var mainDcId: Int

    public init(
        id: String = UUID().uuidString,
        name: String,
        host: String,
        port: Int,
        description: String = "",
        rsaPublicKey: String = "",
        rsaKeyFingerprint: String = "",
        logoPath: String? = nil,
        isOfficial: Bool = false,
        isTelegram: Bool = false,
        multiDc: Bool = false,
        mainDcId: Int = 0
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.description = description
        self.rsaPublicKey = rsaPublicKey
        self.rsaKeyFingerprint = rsaKeyFingerprint
        self.logoPath = logoPath
        self.isOfficial = isOfficial
        self.isTelegram = isTelegram
        self.multiDc = multiDc
        self.mainDcId = mainDcId
    }

    /// Effective main DC ID for connection
    public var effectiveMainDcId: Int {
        if mainDcId > 0 { return mainDcId }
        return multiDc ? 2 : 1
    }

    /// Full address string (host:port)
    public var address: String {
        "\(host):\(port)"
    }

    /// URL for server-info endpoint
    public var serverInfoURL: URL? {
        URL(string: "http://\(host):\(port)/owpengram/server-info")
    }

    /// URL for server-icon endpoint
    public var serverIconURL: URL? {
        URL(string: "http://\(host):\(port)/owpengram/server-icon")
    }

    /// Convert to dictionary for JSON storage
    public func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "id": id,
            "name": name,
            "host": host,
            "port": port,
            "description": description,
            "rsaPublicKey": rsaPublicKey,
            "rsaKeyFingerprint": rsaKeyFingerprint,
            "isOfficial": isOfficial,
            "isTelegram": isTelegram,
            "multiDc": multiDc,
            "mainDcId": mainDcId
        ]
        if let logoPath = logoPath {
            dict["logoPath"] = logoPath
        }
        return dict
    }

    /// Create from dictionary
    public static func fromDictionary(_ dict: [String: Any]) -> OwpenGramServer? {
        guard let id = dict["id"] as? String,
              let name = dict["name"] as? String,
              let host = dict["host"] as? String,
              let port = dict["port"] as? Int else {
            return nil
        }
        return OwpenGramServer(
            id: id,
            name: name,
            host: host,
            port: port,
            description: dict["description"] as? String ?? "",
            rsaPublicKey: dict["rsaPublicKey"] as? String ?? "",
            rsaKeyFingerprint: dict["rsaKeyFingerprint"] as? String ?? "",
            logoPath: dict["logoPath"] as? String,
            isOfficial: dict["isOfficial"] as? Bool ?? false,
            isTelegram: dict["isTelegram"] as? Bool ?? false,
            multiDc: dict["multiDc"] as? Bool ?? false,
            mainDcId: dict["mainDcId"] as? Int ?? 0
        )
    }
}

/// Result of fetching server info from /owpengram/server-info
public struct ServerInfoFetchResult {
    public let rsaPublicKeyPem: String
    public let dcId: Int
    public let name: String
    public let description: String
    public let hasIcon: Bool

    public init(rsaPublicKeyPem: String, dcId: Int, name: String, description: String, hasIcon: Bool) {
        self.rsaPublicKeyPem = rsaPublicKeyPem
        self.dcId = dcId
        self.name = name
        self.description = description
        self.hasIcon = hasIcon
    }
}

/// Built-in servers
public extension OwpenGramServer {
    /// Official OwpenGram demo server
    static let owpengramOfficial = OwpenGramServer(
        id: "owpengram",
        name: "OwpenGram",
        host: "demo.owpengram.org",
        port: 2398,
        description: "Official OwpenGram demo server",
        isOfficial: true
    )

    /// Official Telegram server
    static let telegramOfficial = OwpenGramServer(
        id: "telegram",
        name: "Telegram",
        host: "149.154.167.50",
        port: 443,
        description: "Official Telegram server",
        isOfficial: true,
        isTelegram: true,
        multiDc: true,
        mainDcId: 2
    )

    /// All built-in servers
    static let builtinServers: [OwpenGramServer] = [owpengramOfficial, telegramOfficial]
}