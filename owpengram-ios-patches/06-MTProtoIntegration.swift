//
//  MTProtoIntegration.swift
//  OwpenGram
//
//  Integration layer between OwpenGram server config and Telegram mtproto-engine
//

import Foundation

/// Protocol for providing server configuration to MTProto engine
public protocol MTProtoServerProvider {
    /// Get the current server configuration for MTProto connection
    func currentServerConfig() -> MTProtoServerConfig?

    /// Get all available server configurations
    func allServerConfigs() -> [MTProtoServerConfig]
}

/// MTProto server configuration (maps to mtproto-engine's ServerConfig)
public struct MTProtoServerConfig: Equatable {
    public let id: String
    public let name: String
    public let host: String
    public let port: Int
    public let rsaPublicKey: Data
    public let rsaKeyFingerprint: String
    public let dcId: Int
    public let multiDc: Bool
    public let isOfficial: Bool
    public let isTelegram: Bool

    public init(
        id: String,
        name: String,
        host: String,
        port: Int,
        rsaPublicKey: Data,
        rsaKeyFingerprint: String,
        dcId: Int,
        multiDc: Bool,
        isOfficial: Bool,
        isTelegram: Bool
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.rsaPublicKey = rsaPublicKey
        self.rsaKeyFingerprint = rsaKeyFingerprint
        self.dcId = dcId
        self.multiDc = multiDc
        self.isOfficial = isOfficial
        self.isTelegram = isTelegram
    }
}

/// Default implementation using OwpenGramServers
@MainActor
public final class OwpenGramMTProtoProvider: MTProtoServerProvider {
    public static let shared = OwpenGramMTProtoProvider()

    private let servers = OwpenGramServers.shared

    private init() {}

    public func currentServerConfig() -> MTProtoServerConfig? {
        guard let server = servers.selectedServer else { return nil }
        return config(from: server)
    }

    public func allServerConfigs() -> [MTProtoServerConfig] {
        servers.allServers.compactMap(config(from:))
    }

    private func config(from server: OwpenGramServer) -> MTProtoServerConfig? {
        // Parse PEM to Data
        guard let rsaData = pemToDER(server.rsaPublicKey) else { return nil }

        return MTProtoServerConfig(
            id: server.id,
            name: server.name,
            host: server.host,
            port: server.port,
            rsaPublicKey: rsaData,
            rsaKeyFingerprint: server.rsaKeyFingerprint,
            dcId: server.effectiveMainDcId,
            multiDc: server.multiDc,
            isOfficial: server.isOfficial,
            isTelegram: server.isTelegram
        )
    }

    /// Convert PEM string to DER Data
    private func pemToDER(_ pem: String) -> Data? {
        let lines = pem.components(separatedBy: .newlines)
        let base64Lines = lines.filter { !$0.hasPrefix("-----") && !$0.isEmpty }
        let base64 = base64Lines.joined()
        return Data(base64Encoded: base64)
    }
}

/// Extension to integrate with mtproto-engine's ConnectionManager
// This would be used in the mtproto-engine C++/ObjC++ layer
// The actual integration happens in the mtproto-engine submodule

/*
 // In mtproto-engine (C++), you would modify:
 // - telegram::ConnectionManager::getDefaultDcConfig()
 // - telegram::ConnectionManager::getDcConfig()
 // - telegram::Td::createClient()
 //
 // Swift/ObjC bridge would call:
 //
 // @objc class MTProtoBridge: NSObject {
 //     @objc static func getServerConfigs() -> [[String: Any]] {
 //         return OwpenGramMTProtoProvider.shared.allServerConfigs().map { config in
 //             [
 //                 "id": config.id,
 //                 "name": config.name,
 //                 "host": config.host,
 //                 "port": config.port,
 //                 "rsaPublicKey": config.rsaPublicKey.base64EncodedString(),
 //                 "rsaKeyFingerprint": config.rsaKeyFingerprint,
 //                 "dcId": config.dcId,
 //                 "multiDc": config.multiDc,
 //                 "isOfficial": config.isOfficial,
 //                 "isTelegram": config.isTelegram
 //             ]
 //         }
 //     }
 //
 //     @objc static func getCurrentServerConfig() -> [String: Any]? {
 //         guard let config = OwpenGramMTProtoProvider.shared.currentServerConfig() else { return nil }
 //         return [
 //             "id": config.id,
 //             "name": config.name,
 //             "host": config.host,
 //             "port": config.port,
 //             "rsaPublicKey": config.rsaPublicKey.base64EncodedString(),
 //             "rsaKeyFingerprint": config.rsaKeyFingerprint,
 //             "dcId": config.dcId,
 //             "multiDc": config.multiDc,
 //             "isOfficial": config.isOfficial,
 //             "isTelegram": config.isTelegram
 //         ]
 //     }
 // }
 */

/// AppDelegate integration for setting up MTProto with custom server
@MainActor
public func configureMTProtoWithOwpenGram() {
    // This would be called from AppDelegate.application(_:didFinishLaunchingWithOptions:)
    // to initialize the MTProto engine with OwpenGram server configuration

    // 1. Get current server config
    guard let config = OwpenGramMTProtoProvider.shared.currentServerConfig() else {
        print("OwpenGram: No server selected, using default Telegram config")
        return
    }

    // 2. Pass to mtproto-engine via bridge
    // MTProtoBridge.setCurrentServerConfig(config)

    print("OwpenGram: Configured MTProto with server: \(config.name) (\(config.host):\(config.port))")
}

/// Handle deep links for adding servers
@MainActor
public func handleOwpenGramDeepLink(_ url: URL) -> Bool {
    guard url.scheme == "owpengram", url.host == "addserver" else { return false }

    if let server = OwpenGramServers.shared.handleAddServerLink(url: url) {
        // Show add server screen pre-filled
        // AddServerViewController(editingServer: server)
        print("OwpenGram: Deep link to add server: \(server.name)")
        return true
    }
    return false
}