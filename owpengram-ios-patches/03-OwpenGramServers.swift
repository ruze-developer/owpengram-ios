//
//  OwpenGramServers.swift
//  OwpenGram
//
//  Manager for OwpenGram custom servers - persistence, fetching, selection
//

import Foundation
import Combine
import CryptoKit

/// Notification names for server list changes
public extension Notification.Name {
    static let owpengramServersChanged = Notification.Name("owpengramServersChanged")
    static let owpengramSelectedServerChanged = Notification.Name("owpengramSelectedServerChanged")
}

/// Manages OwpenGram server configurations
@MainActor
public final class OwpenGramServers: ObservableObject {
    public static let shared = OwpenGramServers()

    // MARK: - Published Properties

    @Published public private(set) var customServers: [OwpenGramServer] = []
    @Published public private(set) var selectedServerId: String?

    // MARK: - Private Properties

    private let userDefaults = UserDefaults.standard
    private let customServersKey = "owpengram_custom_servers"
    private let selectedServerKey = "owpengram_selected_server"
    private let builtinIdentityKey = "owpengram_builtin_identity"

    private var refreshTask: Task<Void, Never>?
    private var fetchTasks: [String: Task<Void, Never>] = [:]

    // MARK: - Initialization

    private init() {
        loadCustomServers()
        loadSelectedServer()
        // Refresh built-in server identities on startup
        refreshBuiltinIdentities()
    }

    // MARK: - Public Methods

    /// All available servers (built-in + custom)
    public var allServers: [OwpenGramServer] {
        OwpenGramServer.builtinServers + customServers
    }

    /// Currently selected server (for active account)
    public var selectedServer: OwpenGramServer? {
        guard let id = selectedServerId else { return nil }
        return allServers.first { $0.id == id }
    }

    /// Get server by ID
    public func server(withId id: String) -> OwpenGramServer? {
        allServers.first { $0.id == id }
    }

    /// Select a server for the current account
    public func selectServer(_ server: OwpenGramServer) {
        selectedServerId = server.id
        userDefaults.set(server.id, forKey: selectedServerKey)
        NotificationCenter.default.post(name: .owpengramSelectedServerChanged, object: server)
    }

    /// Add a new custom server
    public func addCustomServer(_ server: OwpenGramServer) {
        var servers = customServers
        servers.append(server)
        customServers = servers
        saveCustomServers()
        notifyServersChanged()
    }

    /// Update an existing custom server
    public func updateCustomServer(_ server: OwpenGramServer) {
        guard let index = customServers.firstIndex(where: { $0.id == server.id }) else { return }
        customServers[index] = server
        saveCustomServers()
        notifyServersChanged()
    }

    /// Remove a custom server
    public func removeCustomServer(withId id: String) {
        customServers.removeAll { $0.id == id }
        saveCustomServers()
        notifyServersChanged()
    }

    /// Fetch server info from /owpengram/server-info endpoint
    public func fetchServerInfo(for address: String) async -> ServerInfoFetchResult? {
        let parts = parseAddress(address)
        guard let host = parts.host, let port = parts.port else { return nil }

        let urlString = "http://\(host):\(port)/owpengram/server-info"
        guard let url = URL(string: urlString) else { return nil }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else { return nil }

            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let json = json else { return nil }

            let rsaPublicKeyPem = json["rsa_public_key_pem"] as? String ?? ""
            guard !rsaPublicKeyPem.isEmpty else { return nil }

            let dcId = json["dc_id"] as? Int ?? 0
            let name = json["name"] as? String ?? ""
            let description = json["description"] as? String ?? ""
            let hasIcon = json["has_icon"] as? Bool ?? false

            return ServerInfoFetchResult(
                rsaPublicKeyPem: rsaPublicKeyPem,
                dcId: dcId,
                name: name,
                description: description,
                hasIcon: hasIcon
            )
        } catch {
            print("OwpenGramServers: Failed to fetch server info: \(error)")
            return nil
        }
    }

    /// Fetch server icon from /owpengram/server-icon endpoint
    public func fetchServerIcon(for address: String) async -> Data? {
        let parts = parseAddress(address)
        guard let host = parts.host, let port = parts.port else { return nil }

        let urlString = "http://\(host):\(port)/owpengram/server-icon"
        guard let url = URL(string: urlString) else { return nil }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else { return nil }
            return data
        } catch {
            print("OwpenGramServers: Failed to fetch server icon: \(error)")
            return nil
        }
    }

    /// Save fetched icon to app's documents directory
    public func saveFetchedIcon(_ data: Data) -> String? {
        let fileName = "server_\(UUID().uuidString).png"
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let documentsUrl = urls.first else { return nil }

        let logosDir = documentsUrl.appendingPathComponent("OwpenGramServerLogos", isDirectory: true)
        try? FileManager.default.createDirectory(at: logosDir, withIntermediateDirectories: true)

        let fileUrl = logosDir.appendingPathComponent(fileName)
        do {
            try data.write(to: fileUrl)
            return fileUrl.path
        } catch {
            print("OwpenGramServers: Failed to save icon: \(error)")
            return nil
        }
    }

    /// Compute RSA key fingerprint (SHA256)
    public func computeKeyFingerprint(_ pem: String) -> String {
        guard let data = pem.data(using: .utf8) else { return "" }
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    /// Refresh cosmetic info (name, description, icon) for built-in servers
    public func refreshBuiltinIdentities() {
        // Fetch fresh identity for OwpenGram official server
        Task {
            for server in OwpenGramServer.builtinServers where server.isOfficial && !server.isTelegram {
                if let result = await fetchServerInfo(for: server.address) {
                    var updated = server
                    updated.name = result.name.isEmpty ? server.name : result.name
                    updated.description = result.description.isEmpty ? server.description : result.description
                    if result.hasIcon {
                        if let iconData = await fetchServerIcon(for: server.address),
                           let logoPath = saveFetchedIcon(iconData) {
                            updated.logoPath = logoPath
                        }
                    }
                    saveBuiltinIdentity(updated)
                    notifyServersChanged()
                }
            }
        }
    }

    /// Handle owpengram://addserver deep link
    public func handleAddServerLink(url: URL) -> OwpenGramServer? {
        // Expected format: owpengram://addserver?host=example.com&port=2398&name=MyServer&rsaPublicKey=...
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else { return nil }

        var host = ""
        var port = 2398
        var name = ""
        var rsaPublicKey = ""

        for item in queryItems {
            switch item.name {
            case "host": host = item.value ?? ""
            case "port": port = Int(item.value ?? "") ?? 2398
            case "name": name = item.value ?? ""
            case "rsaPublicKey": rsaPublicKey = item.value ?? ""
            default: break
            }
        }

        guard !host.isEmpty else { return nil }

        let server = OwpenGramServer(
            name: name.isEmpty ? host : name,
            host: host,
            port: port,
            rsaPublicKey: rsaPublicKey
        )
        return server
    }

    // MARK: - Private Methods

    private func loadCustomServers() {
        guard let data = userDefaults.data(forKey: customServersKey),
              let array = try? JSONDecoder().decode([OwpenGramServer].self, from: data) else {
            customServers = []
            return
        }
        customServers = array
    }

    private func saveCustomServers() {
        if let data = try? JSONEncoder().encode(customServers) {
            userDefaults.set(data, forKey: customServersKey)
        }
    }

    private func loadSelectedServer() {
        selectedServerId = userDefaults.string(forKey: selectedServerKey)
    }

    private func saveBuiltinIdentity(_ server: OwpenGramServer) {
        var identities = loadBuiltinIdentities()
        identities[server.id] = [
            "name": server.name,
            "description": server.description,
            "logoPath": server.logoPath ?? ""
        ]
        if let data = try? JSONEncoder().encode(identities) {
            userDefaults.set(data, forKey: builtinIdentityKey)
        }
    }

    private func loadBuiltinIdentities() -> [String: [String: String]] {
        guard let data = userDefaults.data(forKey: builtinIdentityKey),
              let dict = try? JSONDecoder().decode([String: [String: String]].self, from: data) else {
            return [:]
        }
        return dict
    }

    private func notifyServersChanged() {
        NotificationCenter.default.post(name: .owpengramServersChanged, object: nil)
    }

    private func parseAddress(_ address: String) -> (host: String?, port: Int?) {
        let parts = address.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let port = Int(parts[1]) else {
            return (address, nil)
        }
        return (parts[0], port)
    }
}