#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers

@MainActor
public final class GVSVersionManagerViewController: UIViewController, UIDocumentPickerDelegate, UITableViewDataSource, UITableViewDelegate {
    public typealias LaunchHandler = @Sendable (GVSInstallation) async throws -> Void

    private let manager: GVSVersionManager
    private let launchHandler: LaunchHandler?
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusLabel = UILabel()
    private var installations: [GVSInstallation] = []
    private var activeID: UUID?

    public init(manager: GVSVersionManager, launchHandler: LaunchHandler? = nil) {
        self.manager = manager
        self.launchHandler = launchHandler
        super.init(nibName: nil, bundle: nil)
        title = "GD Versions"
    }

    required init?(coder: NSCoder) {
        fatalError("Use init(manager:launchHandler:) to inject the version manager and optional launch backend.")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(title: "Import IPA", style: .done, target: self, action: #selector(importIPA)),
            UIBarButtonItem(title: "Launch", style: .plain, target: self, action: #selector(launchSelected))
        ]
        statusLabel.numberOfLines = 0
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            statusLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reload()
    }

    private func reload() {
        Task {
            let snapshot = await manager.snapshot()
            installations = snapshot.installations.sorted { $0.importedAt > $1.importedAt }
            activeID = snapshot.activeInstallationID
            statusLabel.text = installations.isEmpty
                ? "Import a legally obtained Geometry Dash IPA to add a version."
                : (launchHandler == nil
                    ? "Select a version. Launching is unavailable until a platform adapter is configured."
                    : "Select a version, then tap Launch.")
            navigationItem.rightBarButtonItems?.last?.isEnabled = activeID != nil
            tableView.reloadData()
        }
    }

    @objc private func importIPA() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }

    @objc private func launchSelected() {
        guard let launchHandler else {
            showMessage("Launch backend not configured", message: "Connect a verified LiveContainer or native runtime adapter before launching.")
            return
        }
        guard let activeID, let selected = installations.first(where: { $0.id == activeID }) else {
            showMessage("No version selected", message: "Import and select a Geometry Dash IPA first.")
            return
        }
        navigationItem.rightBarButtonItems?.last?.isEnabled = false
        statusLabel.text = "Preparing \(selected.displayName)…"
        Task {
            do {
                try await launchHandler(selected)
                statusLabel.text = "The host accepted the launch request."
            } catch {
                statusLabel.text = error.localizedDescription
                showMessage("Unable to launch", message: error.localizedDescription)
            }
            navigationItem.rightBarButtonItems?.last?.isEnabled = true
        }
    }

    private func showMessage(_ title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        Task {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            do {
                _ = try await manager.importIPA(at: url)
                statusLabel.text = "IPA inspected and added. No executable was run."
                reload()
            } catch {
                statusLabel.text = error.localizedDescription
            }
        }
    }

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { installations.count }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = installations[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.textLabel?.text = item.displayName + (item.id == activeID ? "  • Active" : "")
        cell.detailTextLabel?.text = "GD \(item.gameVersion) · \(item.architectures.joined(separator: ", ")) · \(item.state.rawValue)"
        cell.accessoryType = item.id == activeID ? .checkmark : .none
        return cell
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let item = installations[indexPath.row]
        Task {
            do {
                try await manager.select(item.id)
                reload()
            } catch {
                statusLabel.text = error.localizedDescription
            }
        }
        tableView.deselectRow(at: indexPath, animated: true)
    }

    public func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let item = installations[indexPath.row]
        guard item.id != activeID else { return nil }
        let remove = UIContextualAction(style: .destructive, title: "Remove") { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            Task {
                do {
                    try await self.manager.remove(item.id)
                    self.reload()
                    completion(true)
                } catch {
                    self.statusLabel.text = error.localizedDescription
                    completion(false)
                }
            }
        }
        return UISwipeActionsConfiguration(actions: [remove])
    }
}
#endif
