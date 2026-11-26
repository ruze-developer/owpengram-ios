//
//  AddServerViewController.swift
//  OwpenGram
//
//  Add/Edit server screen with auto-fetch from /owpengram/server-info
//

import UIKit
import Combine

/// Delegate for add server
protocol AddServerViewControllerDelegate: AnyObject {
    func addServerViewController(_ controller: AddServerViewController, didSave server: OwpenGramServer)
}

/// Add/Edit server view controller
final class AddServerViewController: UIViewController {
    weak var delegate: AddServerViewControllerDelegate?

    // MARK: - UI Components

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let activityIndicator = UIActivityIndicatorView(style: .medium)

    // Fields
    private let iconImageView = UIImageView()
    private let nameField = UITextField()
    private let descriptionField = UITextField()
    private let addressField = UITextField()
    private let rsaKeyField = UITextView()
    private let mainDcField = UITextField()
    private let multiDcSwitch = UISwitch()

    // Advanced section
    private let advancedHeaderButton = UIButton(type: .system)
    private let advancedStackView = UIStackView()
    private var advancedExpanded = false

    // State
    private var editingServer: OwpenGramServer?
    private var isExistingServer = false
    private var fetchedLogoPath: String?
    private var lastFetchedAddress = ""
    private var fetchTask: Task<Void, Never>?
    private var iconFetchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    init(editingServer: OwpenGramServer? = nil) {
        self.editingServer = editingServer
        self.isExistingServer = editingServer != nil && !(editingServer?.id.isEmpty ?? true)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupFields()
        if isExistingServer {
            populateFields()
            toggleAdvanced(animated: false)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - Setup

    private func setupUI() {
        title = isExistingServer ? "Edit Server" : "New Server"
        view.backgroundColor = .systemGroupedBackground

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .cancel,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .save,
            target: self,
            action: #selector(saveTapped)
        )

        // Scroll view
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive
        view.addSubview(scrollView)

        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)

        // General section
        let generalLabel = sectionHeader("General")
        contentView.addSubview(generalLabel)

        // Icon row
        let iconRow = createIconRow()
        contentView.addSubview(iconRow)

        // Name field
        nameField.placeholder = "Name"
        nameField.borderStyle = .roundedRect
        nameField.returnKeyType = .next
        nameField.delegate = self
        contentView.addSubview(nameField)

        // Description field
        descriptionField.placeholder = "Description (optional)"
        descriptionField.borderStyle = .roundedRect
        descriptionField.returnKeyType = .next
        descriptionField.delegate = self
        contentView.addSubview(descriptionField)

        // Connection section
        let connectionLabel = sectionHeader("Connection")
        contentView.addSubview(connectionLabel)

        // Address field
        addressField.placeholder = "Address (host:port)"
        addressField.borderStyle = .roundedRect
        addressField.returnKeyType = .next
        addressField.keyboardType = .URL
        addressField.autocapitalizationType = .none
        addressField.autocorrectionType = .no
        addressField.delegate = self
        addressField.addTarget(self, action: #selector(addressChanged(_:)), for: .editingChanged)
        contentView.addSubview(addressField)

        // Activity indicator for address fetch
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.hidesWhenStopped = true
        contentView.addSubview(activityIndicator)

        // Advanced section header
        advancedHeaderButton.setTitle("Advanced ▼", for: .normal)
        advancedHeaderButton.setTitleColor(.systemBlue, for: .normal)
        advancedHeaderButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        advancedHeaderButton.addTarget(self, action: #selector(toggleAdvancedTapped), for: .touchUpInside)
        advancedHeaderButton.contentHorizontalAlignment = .leading
        contentView.addSubview(advancedHeaderButton)

        // Advanced stack view
        advancedStackView.translatesAutoresizingMaskIntoConstraints = false
        advancedStackView.axis = .vertical
        advancedStackView.spacing = 0
        advancedStackView.isHidden = true
        contentView.addSubview(advancedStackView)

        // Multi-DC toggle
        let multiDcRow = createToggleRow(title: "Multi-DC Mode", subtitle: "Only for Telegram-compatible servers")
        advancedStackView.addArrangedSubview(multiDcRow)

        // Main DC field
        mainDcField.placeholder = "Main data center (1-5)"
        mainDcField.borderStyle = .roundedRect
        mainDcField.keyboardType = .numberPad
        mainDcField.returnKeyType = .next
        mainDcField.delegate = self
        let mainDcContainer = createFieldContainer(label: "Main Data Center", field: mainDcField, isFirst: true)
        advancedStackView.addArrangedSubview(mainDcContainer)

        // RSA Key field
        rsaKeyField.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        rsaKeyField.layer.borderColor = UIColor.separator.cgColor
        rsaKeyField.layer.borderWidth = 0.5
        rsaKeyField.layer.cornerRadius = 8
        rsaKeyField.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        rsaKeyField.isScrollEnabled = true
        let rsaContainer = createFieldContainer(label: "RSA Public Key (PEM)", field: rsaKeyField, isFirst: false)
        advancedStackView.addArrangedSubview(rsaContainer)

        // Constraints
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            generalLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            generalLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            generalLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            iconRow.topAnchor.constraint(equalTo: generalLabel.bottomAnchor, constant: 8),
            iconRow.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            iconRow.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            iconRow.heightAnchor.constraint(equalToConstant: 72),

            nameField.topAnchor.constraint(equalTo: iconRow.bottomAnchor, constant: 8),
            nameField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            nameField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            nameField.heightAnchor.constraint(equalToConstant: 44),

            descriptionField.topAnchor.constraint(equalTo: nameField.bottomAnchor, constant: 8),
            descriptionField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            descriptionField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            descriptionField.heightAnchor.constraint(equalToConstant: 44),

            connectionLabel.topAnchor.constraint(equalTo: descriptionField.bottomAnchor, constant: 24),
            connectionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            connectionLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            addressField.topAnchor.constraint(equalTo: connectionLabel.bottomAnchor, constant: 8),
            addressField.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            addressField.trailingAnchor.constraint(equalTo: activityIndicator.leadingAnchor, constant: -8),
            addressField.heightAnchor.constraint(equalToConstant: 44),

            activityIndicator.centerYAnchor.constraint(equalTo: addressField.centerYAnchor),
            activityIndicator.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            activityIndicator.widthAnchor.constraint(equalToConstant: 20),
            activityIndicator.heightAnchor.constraint(equalToConstant: 20),

            advancedHeaderButton.topAnchor.constraint(equalTo: addressField.bottomAnchor, constant: 16),
            advancedHeaderButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            advancedHeaderButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            advancedHeaderButton.heightAnchor.constraint(equalToConstant: 32),

            advancedStackView.topAnchor.constraint(equalTo: advancedHeaderButton.bottomAnchor, constant: 8),
            advancedStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            advancedStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            advancedStackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16)
        ])

        // Default main DC
        mainDcField.text = "2"
        updateMainDcVisibility()
    }

    private func sectionHeader(_ title: String) -> UILabel {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .systemBlue
        label.textAlignment = .left
        return label
    }

    private func createIconRow() -> UIView {
        let container = UIView()
        container.backgroundColor = .secondarySystemGroupedBackground

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(pickIconTapped))
        container.addGestureRecognizer(tapGesture)
        container.isUserInteractionEnabled = true

        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.contentMode = .scaleAspectFill
        iconImageView.clipsToBounds = true
        iconImageView.layer.cornerRadius = 14
        iconImageView.backgroundColor = .systemGray5
        container.addSubview(iconImageView)

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Choose icon"
        label.font = .systemFont(ofSize: 17)
        label.textColor = .systemBlue
        container.addSubview(label)

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .scaleAspectFit
        container.addSubview(chevron)

        NSLayoutConstraint.activate([
            iconImageView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            iconImageView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 56),
            iconImageView.heightAnchor.constraint(equalToConstant: 56),

            label.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 16),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),

            chevron.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            chevron.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 14),
            chevron.heightAnchor.constraint(equalToConstant: 20)
        ])

        return container
    }

    private func createToggleRow(title: String, subtitle: String) -> UIView {
        let container = UIView()
        container.backgroundColor = .secondarySystemGroupedBackground

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 2
        container.addSubview(stack)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 17)
        titleLabel.textColor = .label
        stack.addArrangedSubview(titleLabel)

        let subLabel = UILabel()
        subLabel.text = subtitle
        subLabel.font = .systemFont(ofSize: 12)
        subLabel.textColor = .secondaryLabel
        stack.addArrangedSubview(subLabel)

        multiDcSwitch.translatesAutoresizingMaskIntoConstraints = false
        multiDcSwitch.addTarget(self, action: #selector(multiDcChanged), for: .valueChanged)
        container.addSubview(multiDcSwitch)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            stack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: multiDcSwitch.leadingAnchor, constant: -8),

            multiDcSwitch.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            multiDcSwitch.centerYAnchor.constraint(equalTo: container.centerYAnchor),

            container.heightAnchor.constraint(equalToConstant: 56)
        ])

        return container
    }

    private func createFieldContainer(label: String, field: UIView, isFirst: Bool) -> UIView {
        let container = UIView()
        container.backgroundColor = .secondarySystemGroupedBackground

        if !isFirst {
            let divider = UIView()
            divider.translatesAutoresizingMaskIntoConstraints = false
            divider.backgroundColor = .separator
            container.addSubview(divider)
            NSLayoutConstraint.activate([
                divider.topAnchor.constraint(equalTo: container.topAnchor),
                divider.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
                divider.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                divider.heightAnchor.constraint(equalToConstant: 0.5)
            ])
        }

        let labelView = UILabel()
        labelView.translatesAutoresizingMaskIntoConstraints = false
        labelView.text = label
        labelView.font = .systemFont(ofSize: 13, weight: .medium)
        labelView.textColor = .secondaryLabel
        container.addSubview(labelView)

        field.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(field)

        let topAnchor = isFirst ? container.topAnchor : container.topAnchor
        let topConstant: CGFloat = isFirst ? 8 : 8

        NSLayoutConstraint.activate([
            labelView.topAnchor.constraint(equalTo: topAnchor, constant: topConstant),
            labelView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            labelView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),

            field.topAnchor.constraint(equalTo: labelView.bottomAnchor, constant: 4),
            field.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            field.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            field.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),

            field.heightAnchor.constraint(equalToConstant: isFirst ? 44 : 100)
        ])

        return container
    }

    // MARK: - Field Population

    private func setupFields() {
        nameField.delegate = self
        descriptionField.delegate = self
        addressField.delegate = self
        mainDcField.delegate = self
    }

    private func populateFields() {
        guard let server = editingServer else { return }
        nameField.text = server.name
        descriptionField.text = server.description
        addressField.text = server.address
        rsaKeyField.text = server.rsaPublicKey
        multiDcSwitch.isOn = server.multiDc
        mainDcField.text = server.mainDcId > 0 ? "\(server.mainDcId)" : "2"
        updateMainDcVisibility()

        if let logoPath = server.logoPath, let image = UIImage(contentsOfFile: logoPath) {
            iconImageView.image = image
            fetchedLogoPath = logoPath
        }
    }

    // MARK: - Actions

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func saveTapped() {
        guard validateAndSave() else { return }
    }

    private func validateAndSave() -> Bool {
        let name = nameField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let address = addressField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !name.isEmpty else {
            showError("Enter a name", field: nameField)
            return false
        }

        let parts = parseAddress(address)
        guard let host = parts.host, !host.isEmpty else {
            showError("Enter host or IP", field: addressField)
            return false
        }

        let port = parts.port ?? 0
        guard port > 0 && port <= 65535 else {
            showError("Invalid address, expected host:port", field: addressField)
            return false
        }

        let description = descriptionField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rsaPublicKey = rsaKeyField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let multiDc = multiDcSwitch.isOn

        var mainDc = 2
        if !multiDc {
            mainDc = Int(mainDcField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 2
            mainDc = max(1, min(5, mainDc))
        }

        let server: OwpenGramServer
        if isExistingServer, var existing = editingServer {
            existing.name = name
            existing.host = host
            existing.port = port
            existing.description = description
            existing.rsaPublicKey = rsaPublicKey
            existing.multiDc = multiDc
            existing.mainDcId = mainDc
            if let logoPath = fetchedLogoPath {
                existing.logoPath = logoPath
            }
            server = existing
            OwpenGramServers.shared.updateCustomServer(server)
        } else {
            server = OwpenGramServer(
                name: name,
                host: host,
                port: port,
                description: description,
                rsaPublicKey: rsaPublicKey,
                multiDc: multiDc,
                mainDcId: mainDc
            )
            if let logoPath = fetchedLogoPath {
                var newServer = server
                newServer.logoPath = logoPath
                OwpenGramServers.shared.addCustomServer(newServer)
            } else {
                OwpenGramServers.shared.addCustomServer(server)
            }
        }

        delegate?.addServerViewController(self, didSave: server)
        dismiss(animated: true)
        return true
    }

    private func showError(_ message: String, field: UIView) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            field.becomeFirstResponder()
        })
        present(alert, animated: true)
    }

    @objc private func addressChanged(_ textField: UITextField) {
        // Debounce fetch
        fetchTask?.cancel()
        fetchTask = Task {
            try? await Task.sleep(nanoseconds: 500_000_000) // 500ms
            await fetchServerInfo()
        }
    }

    @objc private func fetchServerInfo() {
        let address = addressField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !address.isEmpty, address != lastFetchedAddress else { return }

        let parts = parseAddress(address)
        guard let host = parts.host, let port = parts.port else { return }

        lastFetchedAddress = address
        activityIndicator.startAnimating()

        Task { [weak self] in
            guard let self = self else { return }
            let result = await OwpenGramServers.shared.fetchServerInfo(for: address)
            await MainActor.run {
                self.activityIndicator.stopAnimating()
                guard let result = result else { return }

                // Overwrite fields with fetched data
                if !result.rsaPublicKeyPem.isEmpty {
                    self.rsaKeyField.text = result.rsaPublicKeyPem
                }
                if result.dcId > 0 {
                    self.mainDcField.text = "\(result.dcId)"
                }
                if !result.name.isEmpty && self.nameField.text?.isEmpty == true {
                    self.nameField.text = result.name
                }
                if !result.description.isEmpty && self.descriptionField.text?.isEmpty == true {
                    self.descriptionField.text = result.description
                }
                if result.hasIcon {
                    self.fetchServerIcon(for: address)
                }
            }
        }
    }

    private func fetchServerIcon(for address: String) {
        iconFetchTask?.cancel()
        iconFetchTask = Task { [weak self] in
            guard let self = self else { return }
            if let data = await OwpenGramServers.shared.fetchServerIcon(for: address),
               let logoPath = await MainActor.run(body: { OwpenGramServers.shared.saveFetchedIcon(data) }) {
                await MainActor.run {
                    self.fetchedLogoPath = logoPath
                    if let image = UIImage(contentsOfFile: logoPath) {
                        self.iconImageView.image = image
                    }
                }
            }
        }
    }

    @objc private func pickIconTapped() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        picker.allowsEditing = true
        present(picker, animated: true)
    }

    @objc private func toggleAdvancedTapped() {
        toggleAdvanced(animated: true)
    }

    private func toggleAdvanced(animated: Bool) {
        advancedExpanded.toggle()
        advancedHeaderButton.setTitle(advancedExpanded ? "Advanced ▲" : "Advanced ▼", for: .normal)

        if animated {
            UIView.animate(withDuration: 0.25) {
                self.advancedStackView.isHidden = !self.advancedExpanded
                self.advancedStackView.alpha = self.advancedExpanded ? 1 : 0
            }
        } else {
            advancedStackView.isHidden = !advancedExpanded
            advancedStackView.alpha = advancedExpanded ? 1 : 0
        }
        updateMainDcVisibility()
    }

    @objc private func multiDcChanged() {
        updateMainDcVisibility()
    }

    private func updateMainDcVisibility() {
        let hidden = multiDcSwitch.isOn
        // Find mainDcContainer in advancedStackView
        for arranged in advancedStackView.arrangedSubviews {
            if arranged.subviews.contains(where: { $0 === mainDcField }) {
                arranged.isHidden = hidden
                break
            }
        }
    }

    private func parseAddress(_ address: String) -> (host: String?, port: Int?) {
        let parts = address.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let port = Int(parts[1]) else {
            return (address.isEmpty ? nil : address, nil)
        }
        return (parts[0], port)
    }
}

// MARK: - UITextFieldDelegate

extension AddServerViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        switch textField {
        case nameField: descriptionField.becomeFirstResponder()
        case descriptionField: addressField.becomeFirstResponder()
        case addressField: mainDcField.becomeFirstResponder()
        case mainDcField: rsaKeyField.becomeFirstResponder()
        default: textField.resignFirstResponder()
        }
        return true
    }
}

// MARK: - UIImagePickerControllerDelegate

extension AddServerViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        picker.dismiss(animated: true)

        guard let image = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage else { return }

        // Crop to square and resize to 256x256
        let size = min(image.size.width, image.size.height)
        let cropRect = CGRect(
            x: (image.size.width - size) / 2,
            y: (image.size.height - size) / 2,
            width: size,
            height: size
        )
        guard let cgImage = image.cgImage?.cropping(to: cropRect) else { return }
        let croppedImage = UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)

        let resizedSize = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: resizedSize)
        let resizedImage = renderer.image { _ in
            croppedImage.draw(in: CGRect(origin: .zero, size: resizedSize))
        }

        if let data = resizedImage.pngData(),
           let logoPath = OwpenGramServers.shared.saveFetchedIcon(data) {
            fetchedLogoPath = logoPath
            iconImageView.image = resizedImage
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}