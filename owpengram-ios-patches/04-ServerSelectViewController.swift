//
//  ServerSelectViewController.swift
//  OwpenGram
//
//  Server selection screen - shown at first launch or when switching servers
//

import UIKit
import Combine

/// Delegate for server selection
protocol ServerSelectViewControllerDelegate: AnyObject {
    func serverSelectViewController(_ controller: ServerSelectViewController, didSelect server: OwpenGramServer)
    func serverSelectViewControllerDidRequestAddServer(_ controller: ServerSelectViewController)
}

/// Server selection view controller
final class ServerSelectViewController: UIViewController {
    weak var delegate: ServerSelectViewControllerDelegate?

    // MARK: - UI Components

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Data

    private var servers: [OwpenGramServer] = []
    private var serverStatuses: [String: Bool] = [:] // serverId -> isOnline
    private var statusCheckTasks: [String: Task<Void, Never>] = [:]

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupObservers()
        loadServers()
        checkAllServersOnlineStatus()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - Setup

    private func setupUI() {
        title = "Select Server"
        view.backgroundColor = .systemGroupedBackground

        // Navigation bar
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .add,
            target: self,
            action: #selector(addServerTapped)
        )

        // Table view
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(ServerCell.self, forCellReuseIdentifier: ServerCell.reuseIdentifier)
        tableView.register(AddServerCell.self, forCellReuseIdentifier: AddServerCell.reuseIdentifier)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        view.addSubview(tableView)

        // Activity indicator
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.hidesWhenStopped = true
        view.addSubview(activityIndicator)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func setupObservers() {
        NotificationCenter.default.publisher(for: .owpengramServersChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.loadServers()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .owpengramSelectedServerChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
    }

    // MARK: - Data Loading

    private func loadServers() {
        servers = OwpenGramServers.shared.allServers
        tableView.reloadData()
    }

    private func checkAllServersOnlineStatus() {
        for server in servers {
            checkServerOnlineStatus(server)
        }
    }

    private func checkServerOnlineStatus(_ server: OwpenGramServer) {
        statusCheckTasks[server.id]?.cancel()

        statusCheckTasks[server.id] = Task { [weak self] in
            let isOnline = await self?.performOnlineCheck(for: server) ?? false
            await MainActor.run {
                self?.serverStatuses[server.id] = isOnline
                self?.tableView.reloadRows(at: [IndexPath(row: self?.servers.firstIndex(where: { $0.id == server.id }) ?? 0, section: 0)], with: .none)
            }
        }
    }

    private func performOnlineCheck(for server: OwpenGramServer) async -> Bool {
        // Try to connect to the server's MTProto port
        guard let url = URL(string: "http://\(server.host):\(server.port)") else { return false }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 5

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode ?? 0 < 500
        } catch {
            return false
        }
    }

    // MARK: - Actions

    @objc private func addServerTapped() {
        delegate?.serverSelectViewControllerDidRequestAddServer(self)
    }

    private func showServerDetails(_ server: OwpenGramServer) {
        let detailVC = ServerDetailViewController(server: server)
        detailVC.delegate = self
        let nav = UINavigationController(rootViewController: detailVC)
        present(nav, animated: true)
    }

    private func joinServer(_ server: OwpenGramServer) {
        activityIndicator.startAnimating()
        tableView.isUserInteractionEnabled = false

        // Perform online check first
        Task { [weak self] in
            let isOnline = await self?.performOnlineCheck(for: server) ?? false
            await MainActor.run {
                self?.activityIndicator.stopAnimating()
                self?.tableView.isUserInteractionEnabled = true

                if isOnline {
                    self?.delegate?.serverSelectViewController(self!, didSelect: server)
                } else {
                    self?.showOfflineAlert(for: server)
                }
            }
        }
    }

    private func showOfflineAlert(for server: OwpenGramServer) {
        let alert = UIAlertController(
            title: "Server Offline",
            message: "Unable to connect to \(server.name) (\(server.address)). The server may be offline or unreachable.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Try Anyway", style: .default) { [weak self] _ in
            self?.delegate?.serverSelectViewController(self!, didSelect: server)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource

extension ServerSelectViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        servers.count + 1 // +1 for "Add Server" row
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.row == servers.count {
            // Add Server cell
            let cell = tableView.dequeueReusableCell(withIdentifier: AddServerCell.reuseIdentifier, for: indexPath) as! AddServerCell
            return cell
        }

        let server = servers[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: ServerCell.reuseIdentifier, for: indexPath) as! ServerCell
        let isSelected = server.id == OwpenGramServers.shared.selectedServerId
        let isOnline = serverStatuses[server.id] ?? false
        cell.configure(with: server, isSelected: isSelected, isOnline: isOnline)
        return cell
    }
}

// MARK: - UITableViewDelegate

extension ServerSelectViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if indexPath.row == servers.count {
            delegate?.serverSelectViewControllerDidRequestAddServer(self)
            return
        }

        let server = servers[indexPath.row]
        if server.id == OwpenGramServers.shared.selectedServerId {
            showServerDetails(server)
        } else {
            joinServer(server)
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.row < servers.count else { return nil }
        let server = servers[indexPath.row]

        // Don't allow deleting built-in servers
        guard !server.isOfficial else { return nil }

        let deleteAction = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            self?.confirmDeleteServer(server)
            completion(true)
        }
        deleteAction.backgroundColor = .systemRed

        let editAction = UIContextualAction(style: .normal, title: "Edit") { [weak self] _, _, completion in
            self?.editServer(server)
            completion(true)
        }
        editAction.backgroundColor = .systemBlue

        return UISwipeActionsConfiguration(actions: [deleteAction, editAction])
    }

    private func confirmDeleteServer(_ server: OwpenGramServer) {
        let alert = UIAlertController(
            title: "Delete Server",
            message: "Are you sure you want to delete \"\(server.name)\"?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            OwpenGramServers.shared.removeCustomServer(withId: server.id)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }

    private func editServer(_ server: OwpenGramServer) {
        let addVC = AddServerViewController(editingServer: server)
        addVC.delegate = self
        let nav = UINavigationController(rootViewController: addVC)
        present(nav, animated: true)
    }
}

// MARK: - ServerDetailViewControllerDelegate

extension ServerSelectViewController: ServerDetailViewControllerDelegate {
    func serverDetailViewController(_ controller: ServerDetailViewController, didRequestJoin server: OwpenGramServer) {
        dismiss(animated: true) { [weak self] in
            self?.joinServer(server)
        }
    }

    func serverDetailViewController(_ controller: ServerDetailViewController, didRequestEdit server: OwpenGramServer) {
        dismiss(animated: true) { [weak self] in
            self?.editServer(server)
        }
    }
}

// MARK: - AddServerViewControllerDelegate

extension ServerSelectViewController: AddServerViewControllerDelegate {
    func addServerViewController(_ controller: AddServerViewController, didSave server: OwpenGramServer) {
        dismiss(animated: true)
    }
}

// MARK: - ServerCell

private final class ServerCell: UITableViewCell {
    static let reuseIdentifier = "ServerCell"

    private let iconView = UIImageView()
    private let nameLabel = UILabel()
    private let addressLabel = UILabel()
    private let statusLabel = UILabel()
    private let checkmarkView = UIImageView()
    private let onlineIndicator = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        accessoryType = .disclosureIndicator

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFill
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = 10
        iconView.backgroundColor = .systemGray5
        contentView.addSubview(iconView)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        nameLabel.textColor = .label
        contentView.addSubview(nameLabel)

        addressLabel.translatesAutoresizingMaskIntoConstraints = false
        addressLabel.font = .systemFont(ofSize: 13)
        addressLabel.textColor = .secondaryLabel
        contentView.addSubview(addressLabel)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        contentView.addSubview(statusLabel)

        onlineIndicator.translatesAutoresizingMaskIntoConstraints = false
        onlineIndicator.layer.cornerRadius = 4
        contentView.addSubview(onlineIndicator)

        checkmarkView.translatesAutoresizingMaskIntoConstraints = false
        checkmarkView.image = UIImage(systemName: "checkmark.circle.fill")
        checkmarkView.tintColor = .systemBlue
        checkmarkView.isHidden = true
        contentView.addSubview(checkmarkView)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            iconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 48),
            iconView.heightAnchor.constraint(equalToConstant: 48),

            nameLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            nameLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: checkmarkView.leadingAnchor, constant: -8),

            addressLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            addressLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            addressLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),

            statusLabel.topAnchor.constraint(equalTo: addressLabel.bottomAnchor, constant: 2),
            statusLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            statusLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -12),

            onlineIndicator.leadingAnchor.constraint(equalTo: statusLabel.trailingAnchor, constant: 6),
            onlineIndicator.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            onlineIndicator.widthAnchor.constraint(equalToConstant: 8),
            onlineIndicator.heightAnchor.constraint(equalToConstant: 8),

            checkmarkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            checkmarkView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            checkmarkView.widthAnchor.constraint(equalToConstant: 24),
            checkmarkView.heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    func configure(with server: OwpenGramServer, isSelected: Bool, isOnline: Bool) {
        nameLabel.text = server.name
        addressLabel.text = server.address

        if let logoPath = server.logoPath, let image = UIImage(contentsOfFile: logoPath) {
            iconView.image = image
        } else {
            iconView.image = UIImage(systemName: server.isTelegram ? "paperplane.fill" : "server.rack")
            iconView.tintColor = server.isTelegram ? .systemBlue : .systemPurple
        }

        checkmarkView.isHidden = !isSelected

        if server.isOfficial && !server.isTelegram {
            statusLabel.text = "Official"
            statusLabel.textColor = .systemBlue
        } else if server.isTelegram {
            statusLabel.text = "Official"
            statusLabel.textColor = .systemBlue
        } else {
            statusLabel.text = "Custom"
            statusLabel.textColor = .systemOrange
        }

        onlineIndicator.backgroundColor = isOnline ? .systemGreen : .systemRed
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        iconView.image = nil
        iconView.tintColor = nil
        nameLabel.text = nil
        addressLabel.text = nil
        statusLabel.text = nil
        checkmarkView.isHidden = true
    }
}

// MARK: - AddServerCell

private final class AddServerCell: UITableViewCell {
    static let reuseIdentifier = "AddServerCell"

    private let plusImageView = UIImageView()
    private let label = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        selectionStyle = .none
        backgroundColor = .clear

        plusImageView.translatesAutoresizingMaskIntoConstraints = false
        plusImageView.image = UIImage(systemName: "plus.circle.fill")
        plusImageView.tintColor = .systemBlue
        plusImageView.contentMode = .scaleAspectFit
        contentView.addSubview(plusImageView)

        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Add Server"
        label.font = .systemFont(ofSize: 17, weight: .medium)
        label.textColor = .systemBlue
        contentView.addSubview(label)

        NSLayoutConstraint.activate([
            plusImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            plusImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            plusImageView.widthAnchor.constraint(equalToConstant: 28),
            plusImageView.heightAnchor.constraint(equalToConstant: 28),

            label.leadingAnchor.constraint(equalTo: plusImageView.trailingAnchor, constant: 12),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }
}

// MARK: - ServerDetailViewController

protocol ServerDetailViewControllerDelegate: AnyObject {
    func serverDetailViewController(_ controller: ServerDetailViewController, didRequestJoin server: OwpenGramServer)
    func serverDetailViewController(_ controller: ServerDetailViewController, didRequestEdit server: OwpenGramServer)
}

final class ServerDetailViewController: UIViewController {
    let server: OwpenGramServer
    weak var delegate: ServerDetailViewControllerDelegate?

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    init(server: OwpenGramServer) {
        self.server = server
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        title = server.name
        view.backgroundColor = .systemGroupedBackground

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(dismissSelf)
        )

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Cell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }
}

extension ServerDetailViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int { 3 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 4 // Info
        case 1: return server.isOfficial ? 0 : 2 // Actions for custom servers
        case 2: return 1 // Danger zone for custom
        default: return 0
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "Information"
        case 1: return "Actions"
        case 2: return nil
        default: return nil
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Cell", for: indexPath)
        var config = cell.defaultContentConfiguration()

        switch indexPath.section {
        case 0:
            switch indexPath.row {
            case 0:
                config.text = "Address"
                config.secondaryText = server.address
            case 1:
                config.text = "Description"
                config.secondaryText = server.description.isEmpty ? "—" : server.description
            case 2:
                config.text = "RSA Key Fingerprint"
                config.secondaryText = server.rsaKeyFingerprint.isEmpty ? "—" : server.rsaKeyFingerprint
            case 3:
                config.text = "Multi-DC Mode"
                config.secondaryText = server.multiDc ? "Enabled (DC \(server.effectiveMainDcId))" : "Disabled"
            default: break
            }
            cell.accessoryType = .none
        case 1:
            switch indexPath.row {
            case 0:
                config.text = "Join Server"
                config.textProperties.color = .systemBlue
            case 1:
                config.text = "Edit Server"
                config.textProperties.color = .systemBlue
            default: break
            }
            cell.accessoryType = .disclosureIndicator
        case 2:
            config.text = "Delete Server"
            config.textProperties.color = .systemRed
            cell.accessoryType = .none
        default: break
        }

        cell.contentConfiguration = config
        return cell
    }
}

extension ServerDetailViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch indexPath.section {
        case 1:
            if indexPath.row == 0 {
                delegate?.serverDetailViewController(self, didRequestJoin: server)
            } else if indexPath.row == 1 {
                delegate?.serverDetailViewController(self, didRequestEdit: server)
            }
        case 2:
            confirmDelete()
        default: break
        }
    }

    private func confirmDelete() {
        let alert = UIAlertController(
            title: "Delete Server",
            message: "Are you sure you want to delete \"\(server.name)\"?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            OwpenGramServers.shared.removeCustomServer(withId: self?.server.id ?? "")
            self?.dismiss(animated: true)
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}